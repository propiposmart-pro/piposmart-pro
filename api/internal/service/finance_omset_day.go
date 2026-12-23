package service

import (
	"fmt"
	"sort"
	"strings"
	"time"
)

// OmsetDayKeuangan: tab "Keuangan" pada ringkasan penjualan harian.
type OmsetDayKeuangan struct {
	TotalPenjualan       float64 `json:"total_penjualan"`
	TotalDeposit         float64 `json:"total_deposit"`
	TotalDP              float64 `json:"total_dp" gorm:"column:total_dp"`
	TotalBatal           float64 `json:"total_batal"`
	TotalDiskon          float64 `json:"total_diskon"`
	TotalPembulatan      float64 `json:"total_pembulatan"`
	TotalBatalLunas      float64 `json:"total_batal_lunas"`
	TotalBatalBelumLunas float64 `json:"total_batal_belum_lunas"`
	TotalLunas           float64 `json:"total_lunas"`
	TotalBelumLunas      float64 `json:"total_belum_lunas"`
	PendapatanKotor      float64 `json:"pendapatan_kotor"`
}

// OmsetDayTransaksi: tab "Transaksi" (jumlah nota per jenis).
type OmsetDayTransaksi struct {
	Total           int64 `json:"total"`
	Lunas           int64 `json:"lunas"`
	BelumLunas      int64 `json:"belum_lunas"`
	DP              int64 `json:"dp" gorm:"column:dp"`
	BayarLangsung   int64 `json:"bayar_langsung"`
	Diskon          int64 `json:"diskon"`
	BatalLunas      int64 `json:"batal_lunas"`
	BatalBelumLunas int64 `json:"batal_belum_lunas"`
	Deposit         int64 `json:"deposit"`
}

type OmsetDayLayanan struct {
	Kategori string  `json:"kategori"`
	Nama     string  `json:"nama"`
	Satuan   string  `json:"satuan"`
	Qty      float64 `json:"qty"`
}

type OmsetDaySummary struct {
	Date      string            `json:"date"`
	EndDate   string            `json:"end_date,omitempty"`
	Keuangan  OmsetDayKeuangan  `json:"keuangan"`
	Transaksi OmsetDayTransaksi `json:"transaksi"`
	Layanan   []OmsetDayLayanan `json:"layanan"`
}

// GetOmsetDaySummary merangkum satu tanggal. Pemilihan nota memakai
// DATE(tr_created), sama dengan GetOmsetDetail agar angkanya cocok dengan
// daftar riwayat.
func (s *FinanceService) GetOmsetDaySummary(outletID, date string) (OmsetDaySummary, error) {
	return cachedReport(fmt.Sprintf("finance:summary:omsetday:v1:%s:%s", outletID, date), 2*time.Minute, func() (OmsetDaySummary, error) {
		return s.getOmsetDaySummaryRaw(outletID, date)
	})
}

func (s *FinanceService) getOmsetDaySummaryRaw(outletID, date string) (OmsetDaySummary, error) {
	return s.GetOmsetRangeSummary(outletID, date, date)
}

// OmsetNotaFilter: filter nota yang sama dengan Riwayat Transaksi
// (GetOmsetDetail), supaya ringkasan dan daftar memakai data yang sama.
type OmsetNotaFilter struct {
	StatusBayar   string
	StatusPesanan string
	Metode        string
	PelangganID   string
}

func (f OmsetNotaFilter) isActive() bool {
	return f != OmsetNotaFilter{}
}

// clause mengembalikan potongan WHERE (alias t = ac_transaksi) dan argumennya.
func (f OmsetNotaFilter) clause() (string, []interface{}) {
	var sb strings.Builder
	var args []interface{}
	sumDP := "COALESCE((SELECT SUM(dptr_jumlah_dp) FROM ac_dp_transaksi WHERE dptr_transaksi = t.tr_id), 0)"
	switch f.StatusBayar {
	case "":
	case "DP":
		sb.WriteString(" AND t.tr_status_pembayaran = 'Belum Lunas' AND " + sumDP + " > 0")
	case "Belum Lunas":
		sb.WriteString(" AND t.tr_status_pembayaran = 'Belum Lunas' AND " + sumDP + " = 0")
	case "Belum Lunas dan DP":
		sb.WriteString(" AND t.tr_status_pembayaran = 'Belum Lunas'")
	default:
		sb.WriteString(" AND t.tr_status_pembayaran = ?")
		args = append(args, f.StatusBayar)
	}
	if f.StatusPesanan != "" {
		sb.WriteString(" AND t.tr_status_order = ?")
		args = append(args, f.StatusPesanan)
	}
	if f.Metode != "" {
		if f.Metode == "Deposit" {
			sb.WriteString(" AND EXISTS (SELECT 1 FROM ac_dp_transaksi dpm WHERE dpm.dptr_transaksi = t.tr_id AND dpm.dptr_metode_pembayaran IN ('DEPOSIT_RUPIAH', 'DEPOSIT_KG'))")
		} else {
			sb.WriteString(" AND EXISTS (SELECT 1 FROM ac_dp_transaksi dpm LEFT JOIN ac_metode_pembayaran mpm ON dpm.dptr_metode_pembayaran = mpm.mp_id WHERE dpm.dptr_transaksi = t.tr_id AND LOWER(COALESCE(mpm.mp_nama_metode, dpm.dptr_metode_pembayaran)) = LOWER(?))")
			args = append(args, f.Metode)
		}
	}
	if f.PelangganID != "" {
		sb.WriteString(" AND t.tr_pelanggan = ?")
		args = append(args, f.PelangganID)
	}
	return sb.String(), args
}

// GetOmsetRangeSummary merangkum satu rentang tanggal (inklusif). Untuk satu
// hari, start == end.
func (s *FinanceService) GetOmsetRangeSummary(outletID, start, end string) (OmsetDaySummary, error) {
	return s.GetOmsetRangeSummaryFiltered(outletID, start, end, OmsetNotaFilter{})
}

// GetOmsetRangeSummaryFiltered sama seperti GetOmsetRangeSummary, tetapi hanya
// menghitung nota yang lolos filter. Top up deposit tidak terkait nota, jadi
// ikut dikosongkan saat filter aktif.
func (s *FinanceService) GetOmsetRangeSummaryFiltered(outletID, start, end string, f OmsetNotaFilter) (OmsetDaySummary, error) {
	return cachedReport(fmt.Sprintf("finance:summary:omsetrange:v1:%s:%s:%s:%+v", outletID, start, end, f), 2*time.Minute, func() (OmsetDaySummary, error) {
		return s.getOmsetRangeSummaryFilteredRaw(outletID, start, end, f)
	})
}

func (s *FinanceService) getOmsetRangeSummaryFilteredRaw(outletID, start, end string, f OmsetNotaFilter) (OmsetDaySummary, error) {
	res := OmsetDaySummary{Date: start, Layanan: []OmsetDayLayanan{}}
	if start != end {
		res.EndDate = end
	}
	from, err := time.Parse("2006-01-02", start)
	if err != nil {
		return res, fmt.Errorf("start_date tidak valid")
	}
	to, err := time.Parse("2006-01-02", end)
	if err != nil {
		return res, fmt.Errorf("end_date tidak valid")
	}
	if to.Before(from) {
		return res, fmt.Errorf("end_date harus sama atau setelah start_date")
	}

	fsql, fargs := f.clause()
	notesArgs := append([]interface{}{outletID, start, end}, fargs...)

	// Satu baris per nota beserta jumlah yang sudah dibayar.
	notes := `
		SELECT t.tr_status_order AS status, t.tr_status_pembayaran AS bayar,
			t.tr_total AS total, COALESCE(t.tr_potongan_diskon, 0) AS diskon,
			COALESCE(t.tr_rounding, 0) AS pembulatan,
			COALESCE((SELECT SUM(dp.dptr_jumlah_dp) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id), 0) AS paid,
			COALESCE((SELECT dp.dptr_jumlah_dp FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id ORDER BY dp.dptr_tanggal_dp LIMIT 1), 0) AS first_paid,
			(SELECT COUNT(*) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id
				AND dp.dptr_metode_pembayaran IN ` + depositMethods + `) AS deposit_count
		FROM ac_transaksi t
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND DATE(t.tr_created) BETWEEN ? AND ?`

	if err := s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN total ELSE 0 END), 0) AS total_penjualan,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND paid > 0 AND paid < total THEN paid ELSE 0 END), 0) AS total_dp,
			COALESCE(SUM(CASE WHEN status = 'Batal' THEN total ELSE 0 END), 0) AS total_batal,
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN diskon ELSE 0 END), 0) AS total_diskon,
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN pembulatan ELSE 0 END), 0) AS total_pembulatan,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar = 'Lunas' THEN total ELSE 0 END), 0) AS total_batal_lunas,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar != 'Lunas' THEN total ELSE 0 END), 0) AS total_batal_belum_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar = 'Lunas' THEN total ELSE 0 END), 0) AS total_lunas,
			-- Sisa tagihan (total - DP), supaya DP tidak terhitung dua kali
			-- bersama total_dp.
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar != 'Lunas' THEN GREATEST(total - paid, 0) ELSE 0 END), 0) AS total_belum_lunas
		FROM (`+notes+`) x`, notesArgs...).Scan(&res.Keuangan).Error; err != nil {
		return res, err
	}

	if err := s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN 1 ELSE 0 END), 0) AS total,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar = 'Lunas' THEN 1 ELSE 0 END), 0) AS lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar != 'Lunas' THEN 1 ELSE 0 END), 0) AS belum_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND paid > 0 AND paid < total THEN 1 ELSE 0 END), 0) AS dp,
			-- Bayar langsung: pembayaran pertama sudah lunas, atau deposit sebagian
			-- ditambah sisa tunai di transaksi yang sama.
			COALESCE(SUM(CASE WHEN status != 'Batal' AND ((first_paid > 0 AND first_paid >= total) OR (deposit_count > 0 AND paid >= total)) THEN 1 ELSE 0 END), 0) AS bayar_langsung,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND diskon > 0 THEN 1 ELSE 0 END), 0) AS diskon,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar = 'Lunas' THEN 1 ELSE 0 END), 0) AS batal_lunas,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar != 'Lunas' THEN 1 ELSE 0 END), 0) AS batal_belum_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND deposit_count > 0 THEN 1 ELSE 0 END), 0) AS deposit
		FROM (`+notes+`) x`, notesArgs...).Scan(&res.Transaksi).Error; err != nil {
		return res, err
	}

	if !f.isActive() {
		// Top up deposit tidak terkait nota, jadi dikosongkan saat filter aktif.
		if err := s.db.Raw(`SELECT COALESCE(SUM(cdt_total_paid), 0) FROM ac_customer_deposit_cash_events
		WHERE cdt_outlet = ? AND DATE(cdt_created) BETWEEN ? AND ?`,
			outletID, start, end).Row().Scan(&res.Keuangan.TotalDeposit); err != nil {
			return res, err
		}
	}

	// Uang masuk hari itu: pembayaran non-deposit + top up deposit.
	var payments float64
	if err := s.db.Raw(`SELECT COALESCE(SUM(dp.dptr_jumlah_dp), 0)
		FROM ac_dp_transaksi dp
		JOIN ac_transaksi t ON t.tr_id = dp.dptr_transaksi
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order != 'Batal' AND DATE(dp.dptr_tanggal_dp) BETWEEN ? AND ?`+fsql+`
		  AND dp.dptr_metode_pembayaran NOT IN `+depositMethods,
		notesArgs...).Row().Scan(&payments); err != nil {
		return res, err
	}
	res.Keuangan.PendapatanKotor = payments + res.Keuangan.TotalDeposit

	err = s.db.Raw(`
		SELECT COALESCE(l.ly_nama, 'Lainnya') AS kategori, d.dtr_nama_layanan AS nama,
			d.dtr_satuan AS satuan, SUM(d.dtr_qty) AS qty
		FROM ac_detail_transaksi d
		JOIN ac_transaksi t ON t.tr_id = d.dtr_transaksi
		LEFT JOIN ac_jenis_produk jp ON jp.jp_id = d.dtr_layanan
		LEFT JOIN ac_layanan l ON l.ly_id = jp.jp_layanan
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order != 'Batal' AND DATE(t.tr_created) BETWEEN ? AND ?`+fsql+`
		GROUP BY kategori, d.dtr_nama_layanan, d.dtr_satuan
		ORDER BY kategori, nama`, notesArgs...).Scan(&res.Layanan).Error
	return res, err
}

// GetOmsetMetodeUsed mengembalikan metode pembayaran yang pernah dipakai
// outlet ini (untuk pilihan filter). Kode deposit digabung menjadi "Deposit".
func (s *FinanceService) GetOmsetMetodeUsed(outletID string) ([]string, error) {
	var rows []struct {
		Nama string `gorm:"column:nama"`
		Kode string `gorm:"column:kode"`
	}
	err := s.db.Raw(`
		SELECT DISTINCT COALESCE(mp.mp_nama_metode, dp.dptr_metode_pembayaran) AS nama,
			dp.dptr_metode_pembayaran AS kode
		FROM ac_dp_transaksi dp
		JOIN ac_transaksi t ON t.tr_id = dp.dptr_transaksi
		LEFT JOIN ac_metode_pembayaran mp ON dp.dptr_metode_pembayaran = mp.mp_id
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL`, outletID).Scan(&rows).Error
	if err != nil {
		return nil, err
	}

	seen := map[string]bool{}
	var out []string
	for _, r := range rows {
		name := r.Nama
		if r.Kode == "DEPOSIT_RUPIAH" || r.Kode == "DEPOSIT_KG" {
			name = "Deposit"
		}
		if name == "" || seen[name] {
			continue
		}
		seen[name] = true
		out = append(out, name)
	}
	sort.Strings(out)
	return out, nil
}
