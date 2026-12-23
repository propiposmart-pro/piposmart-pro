package service

import (
	"fmt"
	"time"

	"piposmart/internal/database"
	"piposmart/internal/model"
)

// Metode pembayaran yang memakai saldo deposit: bukan uang masuk baru, karena
// uangnya sudah dihitung saat top up.
const depositMethods = "('DEPOSIT_RUPIAH', 'DEPOSIT_KG')"

// RingkasanKeuangan: rincian uang untuk halaman Ringkasan di app.
type RingkasanKeuangan struct {
	Penjualan float64 `json:"penjualan"`

	LunasLangsung       float64 `json:"lunas_langsung"`
	Pelunasan           float64 `json:"pelunasan"`
	DP                  float64 `json:"dp"`
	TopUpDeposit        float64 `json:"top_up_deposit"`
	KoreksiDeposit      float64 `json:"koreksi_deposit"`
	PendapatanTransaksi float64 `json:"pendapatan_transaksi"`
	PendapatanKotor     float64 `json:"pendapatan_kotor"`

	PiutangBelumLunas float64 `json:"piutang_belum_lunas"`
	PiutangTagihan    float64 `json:"piutang_tagihan"`
	PiutangDeposit    float64 `json:"piutang_deposit"`
	AkanDidapat       float64 `json:"akan_didapat"`

	Pengeluaran      float64 `json:"pengeluaran"`
	Pembatalan       float64 `json:"pembatalan"`
	TotalPengeluaran float64 `json:"total_pengeluaran"`
	PendapatanBersih float64 `json:"pendapatan_bersih"`
}

// RingkasanTransaksi: jumlah transaksi per jenis dan pelanggan.
type RingkasanTransaksi struct {
	Reguler         int64 `json:"reguler"`
	LunasDibatalkan int64 `json:"lunas_dibatalkan"`
	TidakLunas      int64 `json:"tidak_lunas"`
	DP              int64 `json:"dp"`
	DepositSatuan   int64 `json:"deposit_satuan"`
	DepositNominal  int64 `json:"deposit_nominal"`
	Total           int64 `json:"total"`
	TopUpDeposit    int64 `json:"top_up_deposit"`
	KonsumenBaru    int64 `json:"konsumen_baru"`
	KonsumenLama    int64 `json:"konsumen_lama"`
}

type RingkasanResponse struct {
	StartDate string                 `json:"start_date"`
	EndDate   string                 `json:"end_date"`
	Chart     []model.DailyChartData `json:"chart"`
	Keuangan  RingkasanKeuangan      `json:"keuangan"`
	Transaksi RingkasanTransaksi     `json:"transaksi"`
}

// FinalizeKeuangan menghitung baris total dari komponennya. Dipisah supaya
// rumusnya bisa diuji tanpa database.
//
//   - Pendapatan kotor = pembayaran transaksi + top up deposit (uang masuk
//     kotor, koreksi dan refund deposit tidak mengurangi pendapatan kotor).
//   - Pendapatan bersih = pendapatan kotor + koreksi/refund deposit (netto
//     kas, nilainya negatif bila uang keluar) - pengeluaran. Nota batal sudah
//     tidak ikut pendapatan kotor, jadi pembatalan tidak dikurangkan lagi.
//   - Akan didapat = sisa tagihan yang belum dibayar (pemakaian deposit tidak
//     dihitung karena uangnya sudah masuk saat top up).
func FinalizeKeuangan(k *RingkasanKeuangan) {
	k.PendapatanTransaksi = k.LunasLangsung + k.Pelunasan + k.DP
	k.PendapatanKotor = k.PendapatanTransaksi + k.TopUpDeposit
	k.AkanDidapat = k.PiutangBelumLunas + k.PiutangTagihan
	k.TotalPengeluaran = k.Pengeluaran
	k.PendapatanBersih = k.PendapatanKotor + k.KoreksiDeposit - k.TotalPengeluaran
}

// FillChartDays memastikan setiap tanggal dari start..end (YYYY-MM-DD) ada di
// grafik, hari tanpa aktivitas diisi 0.
func FillChartDays(rows []model.DailyChartData, startDate, endDate string) []model.DailyChartData {
	byDate := make(map[string]model.DailyChartData, len(rows))
	for _, r := range rows {
		if len(r.Date) >= 10 {
			byDate[r.Date[:10]] = r
		}
	}
	s, err1 := time.Parse("2006-01-02", startDate)
	e, err2 := time.Parse("2006-01-02", endDate)
	if err1 != nil || err2 != nil || e.Before(s) {
		return rows
	}
	out := []model.DailyChartData{}
	for d := s; !d.After(e); d = d.AddDate(0, 0, 1) {
		key := d.Format("2006-01-02")
		if r, ok := byDate[key]; ok {
			r.Date = key
			out = append(out, r)
		} else {
			out = append(out, model.DailyChartData{Date: key})
		}
	}
	return out
}

// GetRingkasan merangkum keuangan & transaksi outlet untuk rentang tanggal
// lokal outlet [startDate, endDate] (format YYYY-MM-DD). Grafik minimal
// mencakup 7 hari supaya tren tetap terlihat saat rentangnya satu hari.
func (s *FinanceService) GetRingkasan(outletID, startDate, endDate string) (RingkasanResponse, error) {
	cacheKey := fmt.Sprintf("finance:ringkasan:v1:%s:%s:%s", outletID, startDate, endDate)
	var res RingkasanResponse
	if database.GetCache(cacheKey, &res) {
		return res, nil
	}

	loc := s.GetOutletLocation(outletID)
	dbLoc := time.FixedZone("WIB", 7*3600)
	layout := "2006-01-02 15:04:05"
	sTime, err := time.ParseInLocation(layout, startDate+" 00:00:00", loc)
	if err != nil {
		return res, fmt.Errorf("start_date tidak valid")
	}
	eTime, err := time.ParseInLocation(layout, endDate+" 23:59:59", loc)
	if err != nil || eTime.Before(sTime) {
		return res, fmt.Errorf("end_date tidak valid")
	}
	if eTime.Sub(sTime) > 366*24*time.Hour {
		return res, fmt.Errorf("rentang maksimal 1 tahun")
	}
	start := sTime.In(dbLoc).Format(layout)
	end := eTime.In(dbLoc).Format(layout)

	var k RingkasanKeuangan
	var t RingkasanTransaksi

	// Penjualan: nilai nota yang dibuat dalam periode.
	s.db.Raw(`SELECT COALESCE(SUM(tr_total), 0) FROM ac_transaksi
		WHERE tr_outlet = ? AND tr_hapus_at IS NULL AND tr_status_order != 'Batal' AND tr_created BETWEEN ? AND ?`,
		outletID, start, end).Scan(&k.Penjualan)

	// Pembayaran transaksi dalam periode, dikelompokkan seperti laporan
	// pendapatan: pembayaran ke-2 dst = pelunasan, pembayaran pertama penuh =
	// lunas langsung, selain itu DP.
	var pay struct {
		LunasLangsung float64
		Pelunasan     float64
		DP            float64
	}
	s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN payment_index > 0 THEN amount ELSE 0 END), 0) AS pelunasan,
			COALESCE(SUM(CASE WHEN payment_index = 0 AND amount >= total THEN amount ELSE 0 END), 0) AS lunas_langsung,
			COALESCE(SUM(CASE WHEN payment_index = 0 AND amount < total THEN amount ELSE 0 END), 0) AS dp
		FROM (
			SELECT dp.dptr_jumlah_dp AS amount, t.tr_total AS total,
				(SELECT COUNT(*) FROM ac_dp_transaksi dp2
				 WHERE dp2.dptr_transaksi = dp.dptr_transaksi
				   AND dp2.dptr_tanggal_dp < dp.dptr_tanggal_dp) AS payment_index
			FROM ac_dp_transaksi dp
			JOIN ac_transaksi t ON t.tr_id = dp.dptr_transaksi
			WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order != 'Batal'
			  AND dp.dptr_tanggal_dp BETWEEN ? AND ?
			  AND dp.dptr_metode_pembayaran NOT IN `+depositMethods+`
		) p`, outletID, start, end).Scan(&pay)
	k.LunasLangsung, k.Pelunasan, k.DP = pay.LunasLangsung, pay.Pelunasan, pay.DP

	// Top up deposit dihitung kotor (uang masuk). Koreksi dan refund dipisah:
	// hanya memengaruhi pendapatan bersih, bukan pendapatan kotor.
	s.db.Raw(`SELECT
			COALESCE(SUM(CASE WHEN cdt_event_type = 'TOP_UP' THEN cdt_total_paid ELSE 0 END), 0),
			COALESCE(SUM(CASE WHEN cdt_event_type <> 'TOP_UP' THEN cdt_total_paid ELSE 0 END), 0),
			COALESCE(SUM(CASE WHEN cdt_event_type = 'TOP_UP' THEN 1 ELSE 0 END), 0)
		FROM ac_customer_deposit_cash_events
		WHERE cdt_outlet = ? AND cdt_created BETWEEN ? AND ?`,
		outletID, start, end).Row().Scan(&k.TopUpDeposit, &k.KoreksiDeposit, &t.TopUpDeposit)

	// Piutang dari nota periode ini: sisa yang belum dibayar.
	var piutang struct {
		BelumLunas float64
		Tagihan    float64
		Deposit    float64
	}
	s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN paid = 0 THEN total ELSE 0 END), 0) AS belum_lunas,
			COALESCE(SUM(CASE WHEN paid > 0 AND paid < total THEN total - paid ELSE 0 END), 0) AS tagihan,
			COALESCE(SUM(deposit_paid), 0) AS deposit
		FROM (
			SELECT t.tr_total AS total,
				COALESCE((SELECT SUM(dp.dptr_jumlah_dp) FROM ac_dp_transaksi dp
				          WHERE dp.dptr_transaksi = t.tr_id), 0) AS paid,
				COALESCE((SELECT SUM(dp.dptr_jumlah_dp) FROM ac_dp_transaksi dp
				          WHERE dp.dptr_transaksi = t.tr_id
				            AND dp.dptr_metode_pembayaran IN `+depositMethods+`), 0) AS deposit_paid
			FROM ac_transaksi t
			WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order != 'Batal'
			  AND t.tr_created BETWEEN ? AND ?
		) x`, outletID, start, end).Scan(&piutang)
	k.PiutangBelumLunas, k.PiutangTagihan, k.PiutangDeposit = piutang.BelumLunas, piutang.Tagihan, piutang.Deposit

	s.db.Raw(`SELECT COALESCE(SUM(pg_total), 0) FROM ac_pengeluaran
		WHERE pg_outlet = ? AND pg_tanggal BETWEEN ? AND ?`, outletID, start, end).Scan(&k.Pengeluaran)

	// Belum ada pencatatan refund: uang yang sudah dibayar pada nota yang
	// dibatalkan dalam periode dianggap dikembalikan ke pelanggan.
	s.db.Raw(`
		SELECT COALESCE(SUM(dp.dptr_jumlah_dp), 0)
		FROM ac_dp_transaksi dp
		JOIN ac_transaksi t ON t.tr_id = dp.dptr_transaksi
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order = 'Batal'
		  AND COALESCE(t.tr_lastupdate, t.tr_created) BETWEEN ? AND ?
		  AND dp.dptr_metode_pembayaran NOT IN `+depositMethods,
		outletID, start, end).Scan(&k.Pembatalan)

	FinalizeKeuangan(&k)

	// Jumlah transaksi per jenis untuk nota dalam periode.
	var counts RingkasanTransaksi
	s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN status != 'Batal' AND deposit_kg = 0 AND deposit_rp = 0 THEN 1 ELSE 0 END), 0) AS reguler,
			COALESCE(SUM(CASE WHEN status = 'Batal' AND bayar = 'Lunas' THEN 1 ELSE 0 END), 0) AS lunas_dibatalkan,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND paid = 0 AND bayar != 'Lunas' THEN 1 ELSE 0 END), 0) AS tidak_lunas,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND paid > 0 AND paid < total THEN 1 ELSE 0 END), 0) AS dp,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND deposit_kg > 0 THEN 1 ELSE 0 END), 0) AS deposit_satuan,
			COALESCE(SUM(CASE WHEN status != 'Batal' AND deposit_rp > 0 THEN 1 ELSE 0 END), 0) AS deposit_nominal,
			COALESCE(SUM(CASE WHEN status != 'Batal' THEN 1 ELSE 0 END), 0) AS total
		FROM (
			SELECT t.tr_status_order AS status, t.tr_status_pembayaran AS bayar, t.tr_total AS total,
				COALESCE((SELECT SUM(dp.dptr_jumlah_dp) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id), 0) AS paid,
				(SELECT COUNT(*) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id AND dp.dptr_metode_pembayaran = 'DEPOSIT_KG') AS deposit_kg,
				(SELECT COUNT(*) FROM ac_dp_transaksi dp WHERE dp.dptr_transaksi = t.tr_id AND dp.dptr_metode_pembayaran = 'DEPOSIT_RUPIAH') AS deposit_rp
			FROM ac_transaksi t
			WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_created BETWEEN ? AND ?
		) x`, outletID, start, end).Scan(&counts)
	topUpCount := t.TopUpDeposit
	t = counts
	t.TopUpDeposit = topUpCount

	// Konsumen baru = pelanggan yang nota pertamanya di outlet ini jatuh dalam periode.
	var konsumen struct {
		KonsumenBaru int64
		KonsumenLama int64
	}
	s.db.Raw(`
		SELECT
			COALESCE(SUM(CASE WHEN first_trx >= ? THEN 1 ELSE 0 END), 0) AS konsumen_baru,
			COALESCE(SUM(CASE WHEN first_trx < ? THEN 1 ELSE 0 END), 0) AS konsumen_lama
		FROM (
			SELECT t.tr_pelanggan,
				(SELECT MIN(t2.tr_created) FROM ac_transaksi t2
				 WHERE t2.tr_outlet = t.tr_outlet AND t2.tr_pelanggan = t.tr_pelanggan
				   AND t2.tr_status_order != 'Batal') AS first_trx
			FROM ac_transaksi t
			WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order != 'Batal'
			  AND t.tr_created BETWEEN ? AND ?
			  AND t.tr_pelanggan IS NOT NULL AND t.tr_pelanggan != ''
			GROUP BY t.tr_pelanggan, t.tr_outlet
		) c`, start, start, outletID, start, end).Scan(&konsumen)
	t.KonsumenBaru, t.KonsumenLama = konsumen.KonsumenBaru, konsumen.KonsumenLama

	// Grafik: minimal 7 hari terakhir sampai endDate.
	chartStart := sTime
	if eTime.Sub(sTime) < 6*24*time.Hour {
		chartStart = time.Date(eTime.Year(), eTime.Month(), eTime.Day(), 0, 0, 0, 0, loc).AddDate(0, 0, -6)
	}
	chartRows, err := s.GetFinanceChart(outletID, chartStart.Format(layout), endDate+" 23:59:59")
	if err != nil {
		return res, err
	}

	res = RingkasanResponse{
		StartDate: startDate,
		EndDate:   endDate,
		Chart:     FillChartDays(chartRows, chartStart.Format("2006-01-02"), endDate),
		Keuangan:  k,
		Transaksi: t,
	}
	database.SetCache(cacheKey, res, 2*time.Minute)
	return res, nil
}
