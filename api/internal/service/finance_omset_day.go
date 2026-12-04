package service

import (
	"fmt"
	"sort"
	"time"
)

// OmsetDayKeuangan: tab "Keuangan" pada ringkasan penjualan harian.
type OmsetDayKeuangan struct {
	TotalPenjualan       float64 `json:"total_penjualan"`
	TotalDeposit         float64 `json:"total_deposit"`
	TotalDP              float64 `json:"total_dp" gorm:"column:total_dp"`
	TotalBatal           float64 `json:"total_batal"`
	TotalDiskon          float64 `json:"total_diskon"`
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
	return s.GetOmsetRangeSummary(outletID, date, date)
}

// GetOmsetRangeSummary merangkum satu rentang tanggal (inklusif). Untuk satu
// hari, start == end.
func (s *FinanceService) GetOmsetRangeSummary(outletID, start, end string) (OmsetDaySummary, error) {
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

	// Satu baris per nota beserta jumlah yang sudah dibayar.
	const notes = `
		SELECT t.tr_status_order AS status, t.tr_status_pembayaran AS bayar,
			t.tr_total AS total, COALESCE(t.tr_potongan_diskon, 0) AS diskon,
			COALESCE((SELECT SUM(dp.dptr_jumlah_dp) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id), 0) AS paid,
			COALESCE((SELECT dp.dptr_jumlah_dp FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id ORDER BY dp.dptr_tanggal_dp LIMIT 1), 0) AS first_paid,
			(SELECT COUNT(*) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id
				AND dp.dptr_metode_pembayaran IN ` + depositMethods + `) AS deposit_count
		FROM ac_transaksi t
		WHERE t.tr_outlet = ? AND DATE(t.tr_created) BETWEEN ? AND ?`

	if err := s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN total ELSE 0 END), 0) AS total_penjualan,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND paid > 0 AND paid < total THEN paid ELSE 0 END), 0) AS total_dp,
			COALESCE(SUM(CASE WHEN status = 'Batal' THEN total ELSE 0 END), 0) AS total_batal,
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN diskon ELSE 0 END), 0) AS total_diskon,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar = 'Lunas' THEN total ELSE 0 END), 0) AS total_batal_lunas,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar != 'Lunas' THEN total ELSE 0 END), 0) AS total_batal_belum_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar = 'Lunas' THEN total ELSE 0 END), 0) AS total_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar != 'Lunas' THEN total ELSE 0 END), 0) AS total_belum_lunas
		FROM (`+notes+`) x`, outletID, start, end).Scan(&res.Keuangan).Error; err != nil {
		return res, err
	}

	if err := s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN 1 ELSE 0 END), 0) AS total,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar = 'Lunas' THEN 1 ELSE 0 END), 0) AS lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND bayar != 'Lunas' AND paid = 0 THEN 1 ELSE 0 END), 0) AS belum_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND paid > 0 AND paid < total THEN 1 ELSE 0 END), 0) AS dp,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND first_paid > 0 AND first_paid >= total THEN 1 ELSE 0 END), 0) AS bayar_langsung,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND diskon > 0 THEN 1 ELSE 0 END), 0) AS diskon,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar = 'Lunas' THEN 1 ELSE 0 END), 0) AS batal_lunas,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar != 'Lunas' THEN 1 ELSE 0 END), 0) AS batal_belum_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND deposit_count > 0 THEN 1 ELSE 0 END), 0) AS deposit
		FROM (`+notes+`) x`, outletID, start, end).Scan(&res.Transaksi).Error; err != nil {
		return res, err
	}

	if err := s.db.Raw(`SELECT COALESCE(SUM(cdt_total_paid), 0) FROM ac_customer_deposit_cash_events
		WHERE cdt_outlet = ? AND cdt_event_type = 'TOP_UP' AND DATE(cdt_created) BETWEEN ? AND ?`,
		outletID, start, end).Row().Scan(&res.Keuangan.TotalDeposit); err != nil {
		return res, err
	}

	// Uang masuk hari itu: pembayaran non-deposit + top up deposit.
	var payments float64
	if err := s.db.Raw(`SELECT COALESCE(SUM(dp.dptr_jumlah_dp), 0)
		FROM ac_dp_transaksi dp
		JOIN ac_transaksi t ON t.tr_id = dp.dptr_transaksi
		WHERE t.tr_outlet = ? AND t.tr_status_order != 'Batal' AND DATE(dp.dptr_tanggal_dp) BETWEEN ? AND ?
		  AND dp.dptr_metode_pembayaran NOT IN `+depositMethods,
		outletID, start, end).Row().Scan(&payments); err != nil {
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
		WHERE t.tr_outlet = ? AND t.tr_status_order != 'Batal' AND DATE(t.tr_created) BETWEEN ? AND ?
		GROUP BY kategori, d.dtr_nama_layanan, d.dtr_satuan
		ORDER BY kategori, nama`, outletID, start, end).Scan(&res.Layanan).Error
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
		WHERE t.tr_outlet = ?`, outletID).Scan(&rows).Error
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
