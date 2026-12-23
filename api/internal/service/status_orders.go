package service

import (
	"fmt"
	"piposmart/internal/model"
	"strings"
	"time"
)

// Urutan status pesanan. Batal bisa dari status mana pun selama belum Selesai.
var orderFlow = []string{"Diterima", "Diproses", "Siap Diambil", "Selesai"}

// StatusSemua: tab "Semua" = pesanan yang belum selesai (bukan Batal dan bukan Selesai).
// Pesanan Selesai hanya tampil di tab Selesai.
const StatusSemua = "Semua"

// AllowedNextStatuses: status yang boleh dituju dari `current`. Tidak boleh
// melompat; Batal hanya sebelum Selesai. skipProses = outlet melewati
// Proses & Siap Ambil (Antrian langsung Selesai).
func AllowedNextStatuses(current string, skipProses bool) []string {
	if current == "Selesai" || current == "Batal" {
		return nil
	}
	if skipProses {
		if current == "Diterima" {
			return []string{"Selesai", "Batal"}
		}
		// Pesanan lama yang terlanjur di Proses / Siap Ambil tetap bisa diselesaikan.
		return []string{"Selesai", "Batal"}
	}
	for i, s := range orderFlow {
		if s == current && i+1 < len(orderFlow) {
			return []string{orderFlow[i+1], "Batal"}
		}
	}
	return []string{"Batal"}
}

// IsAllowedTransition memeriksa satu perpindahan status.
func IsAllowedTransition(current, next string, skipProses bool) bool {
	for _, s := range AllowedNextStatuses(current, skipProses) {
		if s == next {
			return true
		}
	}
	return false
}

// OrderListFilter: parameter daftar transaksi (tab Transaksi di app).
type OrderListFilter struct {
	Status   string // "Semua" atau satu status
	Query    string // nama pelanggan, ID transaksi, atau no HP
	DateType string // created | pelunasan | pengambilan
	Start    string // YYYY-MM-DD
	End      string // YYYY-MM-DD
	Sort     string // newest | oldest
	Page     int
	Limit    int
	// Category: kategori ringkasan Status (terlambat | harus_selesai |
	// selesai | baru_masuk). Bila diisi, Status diabaikan.
	Category string
	// batas waktu kategori dalam zona DB, diisi ListOrders/CountOrders.
	nowDB, todayStart, todayEnd string
}

// OrderListItem: kartu transaksi.
type OrderListItem struct {
	ID               string     `json:"tr_id" gorm:"column:tr_id"`
	PelangganNama    string     `json:"pelanggan_nama" gorm:"column:pelanggan_nama"`
	PelangganHP      string     `json:"pelanggan_hp" gorm:"column:pelanggan_hp"`
	PelangganGender  string     `json:"pelanggan_gender" gorm:"column:pelanggan_gender"`
	JumlahLayanan    int64      `json:"jumlah_layanan" gorm:"column:jumlah_layanan"`
	Total            float64    `json:"tr_total" gorm:"column:tr_total"`
	Dibayar          float64    `json:"dibayar" gorm:"column:dibayar"`
	StatusPembayaran string     `json:"tr_status_pembayaran" gorm:"column:tr_status_pembayaran"`
	StatusOrder      string     `json:"tr_status_order" gorm:"column:tr_status_order"`
	TglMasuk         time.Time  `json:"tr_created" gorm:"column:tr_created"`
	TglEstimasi      *time.Time `json:"tr_estimate" gorm:"column:tr_estimate"`
}

func orderDateExpr(dateType string) string {
	switch dateType {
	case "pelunasan":
		// Tanggal pembayaran terakhir pada nota yang sudah lunas.
		return `(SELECT MAX(dp.dptr_tanggal_dp) FROM ac_dp_transaksi dp
			WHERE dp.dptr_transaksi = t.tr_id AND t.tr_status_pembayaran = 'Lunas')`
	case "pengambilan":
		// Waktu status diubah menjadi Selesai; untuk pesanan yang belum selesai
		// memakai estimasi selesai, supaya daftar tidak kosong.
		return `COALESCE((SELECT MAX(l.lr_created) FROM ac_log_transaksi l
			WHERE l.lr_transaksi = t.tr_id AND l.lr_field = 'status_order'
			  AND l.lr_new_value = 'Selesai'), t.tr_estimate, t.tr_created)`
	default:
		return "t.tr_created"
	}
}

// orderWhere menyusun klausa WHERE bersama untuk daftar & hitungan.
// includeStatus=false dipakai hitungan per tab (status dihitung terpisah).
func orderWhere(outletID string, f OrderListFilter, includeStatus bool) (string, []interface{}) {
	where := []string{"t.tr_outlet = ?", "t.tr_hapus_at IS NULL"}
	args := []interface{}{outletID}

	if f.Category != "" {
		est := "COALESCE(t.tr_estimate, (SELECT MAX(dx.dtr_ready_at) FROM ac_detail_transaksi dx WHERE dx.dtr_transaksi = t.tr_id))"
		active := "t.tr_status_order NOT IN ('Selesai','Batal')"
		switch f.Category {
		case "terlambat":
			where = append(where, active+" AND "+est+" < ?")
			args = append(args, f.nowDB)
		case "harus_selesai":
			where = append(where, active+" AND "+est+" >= ? AND "+est+" <= ?")
			args = append(args, f.nowDB, f.todayEnd)
		case "baru_masuk":
			where = append(where, active+" AND t.tr_created BETWEEN ? AND ? AND ("+est+" IS NULL OR "+est+" > ?)")
			args = append(args, f.todayStart, f.todayEnd, f.todayEnd)
		case "selesai":
			where = append(where, "t.tr_status_order = 'Selesai' AND t.tr_lastupdate BETWEEN ? AND ?")
			args = append(args, f.todayStart, f.todayEnd)
		}
	} else if includeStatus {
		if f.Status == "" || f.Status == StatusSemua {
			where = append(where, "t.tr_status_order NOT IN ('Batal','Selesai')")
		} else {
			where = append(where, "t.tr_status_order = ?")
			args = append(args, f.Status)
		}
	}

	if q := strings.TrimSpace(f.Query); q != "" {
		shortNo := strings.TrimPrefix(q, "#")
		if isDigits(shortNo) {
			// Nomor pendek kasir (mis. "2" / "#2") cocok persis ke TRX/{outlet}/2,
			// bukan substring, supaya "2" tidak ikut menangkap "12", "22", dst.
			like := "%" + q + "%"
			where = append(where, "(p.pl_nama LIKE ? OR p.pl_nohp LIKE ? OR t.tr_id = ?)")
			args = append(args, like, like, fmt.Sprintf("TRX/%s/%s", outletID, shortNo))
		} else {
			like := "%" + q + "%"
			where = append(where, "(p.pl_nama LIKE ? OR t.tr_id LIKE ? OR p.pl_nohp LIKE ?)")
			args = append(args, like, like, like)
		}
	}

	if f.Start != "" && f.End != "" {
		where = append(where, fmt.Sprintf("%s BETWEEN ? AND ?", orderDateExpr(f.DateType)))
		args = append(args, f.Start+" 00:00:00", f.End+" 23:59:59")
	}
	return strings.Join(where, " AND "), args
}

// ListOrders: daftar transaksi untuk tab Transaksi (filter status, cari,
// jenis tanggal), terbaru dulu.
func (s *StatusService) ListOrders(outletID string, f OrderListFilter) ([]OrderListItem, error) {
	if f.Limit <= 0 || f.Limit > 100 {
		f.Limit = 20
	}
	if f.Page <= 0 {
		f.Page = 1
	}
	order := "t.tr_created DESC"
	if f.Sort == "oldest" {
		order = "t.tr_created ASC"
	}
	if f.DateType == "pengambilan" {
		// Yang paling dulu diambil tampil lebih dulu.
		order = "COALESCE(t.tr_estimate, t.tr_created) ASC"
	}
	s.fillCategoryBounds(outletID, &f)
	where, args := orderWhere(outletID, f, true)
	// Dua langkah: ambil ID halaman lebih dulu (ringan), lalu hitung kolom
	// turunan hanya untuk ID tersebut. Subquery per baris tidak lagi dijalankan
	// untuk seluruh riwayat outlet.
	idSQL := `
		SELECT t.tr_id
		FROM ac_transaksi t
		LEFT JOIN ac_pelanggan p ON t.tr_pelanggan = p.pl_id
		WHERE ` + where + `
		ORDER BY ` + order + `
		LIMIT ? OFFSET ?`
	args = append(args, f.Limit, (f.Page-1)*f.Limit)

	ids := []string{}
	if err := s.db.Raw(idSQL, args...).Pluck("tr_id", &ids).Error; err != nil {
		return nil, err
	}
	items := []OrderListItem{}
	if len(ids) == 0 {
		return items, nil
	}

	detailSQL := `
		SELECT t.tr_id, COALESCE(p.pl_nama, 'Tanpa Nama') AS pelanggan_nama,
			COALESCE(p.pl_nohp, '') AS pelanggan_hp,
			COALESCE(p.pl_jenis_kelamin, '') AS pelanggan_gender,
			(SELECT COUNT(*) FROM ac_detail_transaksi d WHERE d.dtr_transaksi = t.tr_id) AS jumlah_layanan,
			t.tr_total,
			COALESCE((SELECT SUM(dp.dptr_jumlah_dp) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id), 0) AS dibayar,
			t.tr_status_pembayaran, t.tr_status_order, t.tr_created,
			COALESCE(t.tr_estimate, (SELECT MAX(d2.dtr_ready_at) FROM ac_detail_transaksi d2 WHERE d2.dtr_transaksi = t.tr_id)) AS tr_estimate
		FROM ac_transaksi t
		LEFT JOIN ac_pelanggan p ON t.tr_pelanggan = p.pl_id
		WHERE t.tr_id IN ?
		ORDER BY ` + order

	err := s.db.Raw(detailSQL, ids).Scan(&items).Error
	return items, err
}

// CountOrders: jumlah per tab (Semua + tiap status) dengan filter yang sama.
func (s *StatusService) CountOrders(outletID string, f OrderListFilter) (map[string]int64, error) {
	s.fillCategoryBounds(outletID, &f)
	where, args := orderWhere(outletID, f, false)
	rows := []struct {
		Status string
		Total  int64
	}{}
	err := s.db.Raw(`
		SELECT t.tr_status_order AS status, COUNT(*) AS total
		FROM ac_transaksi t
		LEFT JOIN ac_pelanggan p ON t.tr_pelanggan = p.pl_id
		WHERE `+where+`
		GROUP BY t.tr_status_order`, args...).Scan(&rows).Error
	if err != nil {
		return nil, err
	}
	counts := map[string]int64{StatusSemua: 0, "Diterima": 0, "Diproses": 0, "Siap Diambil": 0, "Selesai": 0, "Batal": 0}
	for _, r := range rows {
		counts[r.Status] = r.Total
		if r.Status != "Batal" && r.Status != "Selesai" {
			counts[StatusSemua] += r.Total
		}
	}
	return counts, nil
}

// outletSkipsProses membaca pengaturan outlet.
func (s *StatusService) outletSkipsProses(outletID string) bool {
	var skip int
	s.db.Raw("SELECT COALESCE(ot_skip_proses, 0) FROM ac_outlet WHERE ot_id = ?", outletID).Scan(&skip)
	return skip == 1
}

// ValidateTransitions memastikan setiap pesanan boleh pindah ke newStatus.
// Mengembalikan pesan untuk pengguna bila ada yang tidak boleh.
func (s *StatusService) ValidateTransitions(ids []string, outletID, newStatus string) error {
	rows := []struct {
		ID     string
		Status string
	}{}
	if err := s.db.Raw(`SELECT tr_id AS id, tr_status_order AS status FROM ac_transaksi
		WHERE tr_id IN ? AND tr_outlet = ?`, ids, outletID).Scan(&rows).Error; err != nil {
		return err
	}
	if len(rows) != len(ids) {
		return fmt.Errorf("sebagian pesanan tidak ditemukan")
	}
	// Pesan alasan dikirim sebagai 422 agar aplikasi menampilkannya ke kasir,
	// bukan pesan server umum (500).
	if newStatus == "Selesai" {
		var belumLunas int64
		if err := s.db.Table("ac_transaksi").
			Where("tr_id IN ? AND tr_outlet = ? AND tr_status_pembayaran <> ?", ids, outletID, "Lunas").
			Count(&belumLunas).Error; err != nil {
			return err
		}
		if belumLunas > 0 {
			return fmt.Errorf("Ada pesanan yang belum lunas. Lunasi pembayaran dulu sebelum mengubah status ke Selesai")
		}
	}
	skip := s.outletSkipsProses(outletID)
	for _, r := range rows {
		if !IsAllowedTransition(r.Status, newStatus, skip) {
			return fmt.Errorf("pesanan %s berstatus %s tidak bisa diubah ke %s", r.ID, r.Status, newStatus)
		}
	}
	return nil
}

// fillCategoryBounds menghitung "sekarang" & hari ini menurut zona outlet,
// lalu dikonversi ke zona DB (WIB) — sama dengan ringkasan Status.
func (s *StatusService) fillCategoryBounds(outletID string, f *OrderListFilter) {
	if f.Category == "" {
		return
	}
	loc := time.FixedZone("WIB", 7*3600)
	var ot model.Outlet
	if err := s.db.Select("ot_timezone").Where("ot_id = ?", outletID).First(&ot).Error; err == nil {
		loc = ot.GetLocation()
	}
	dbLoc := time.FixedZone("WIB", 7*3600)
	now := time.Now().In(loc)
	start := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, loc)
	end := time.Date(now.Year(), now.Month(), now.Day(), 23, 59, 59, 0, loc)
	layout := "2006-01-02 15:04:05"
	f.nowDB = now.In(dbLoc).Format(layout)
	f.todayStart = start.In(dbLoc).Format(layout)
	f.todayEnd = end.In(dbLoc).Format(layout)
}
