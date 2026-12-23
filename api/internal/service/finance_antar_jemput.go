package service

import (
	"fmt"
	"time"
)

// AntarJemputRow satu nota yang punya biaya jemput atau antar.
type AntarJemputRow struct {
	TransaksiID string  `json:"transaksi_id"`
	Tanggal     string  `json:"tanggal"`
	PelangganID string  `json:"pelanggan_id"`
	Nama        string  `json:"nama"`
	NoHP        string  `json:"no_hp"`
	Jemput      float64 `json:"jemput"`
	Antar       float64 `json:"antar"`
	Total       float64 `json:"total"`
}

// AntarJemputSummary daftar pendapatan antar jemput per nasabah dalam rentang tanggal.
type AntarJemputSummary struct {
	Date    string           `json:"date"`
	EndDate string           `json:"end_date,omitempty"`
	Total   float64          `json:"total"`
	Jemput  float64          `json:"jemput"`
	Antar   float64          `json:"antar"`
	Rows    []AntarJemputRow `json:"rows"`
}

// GetAntarJemputSummary mengambil nota non-batal yang memiliki biaya jemput/antar.
// Tanggal dihitung dengan cara yang sama seperti ringkasan omset.
func (s *FinanceService) GetAntarJemputSummary(outletID, start, end string) (AntarJemputSummary, error) {
	res := AntarJemputSummary{Date: start, Rows: []AntarJemputRow{}}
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

	var rows []AntarJemputRow
	err = s.db.Raw(`
		SELECT t.tr_id AS transaksi_id,
			DATE_FORMAT(t.tr_created, '%Y-%m-%d') AS tanggal,
			COALESCE(t.tr_pelanggan, '') AS pelanggan_id,
			COALESCE(p.pl_nama, '-') AS nama,
			COALESCE(p.pl_nohp, '') AS no_hp,
			COALESCE(t.tr_jemput_biaya, 0) AS jemput,
			COALESCE(t.tr_antar_biaya, 0) AS antar,
			COALESCE(t.tr_jemput_biaya, 0) + COALESCE(t.tr_antar_biaya, 0) AS total
		FROM ac_transaksi t
		LEFT JOIN ac_pelanggan p ON p.pl_id = t.tr_pelanggan
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL
			AND DATE(t.tr_created) BETWEEN ? AND ?
			AND t.tr_status_order <> 'Batal'
			AND (COALESCE(t.tr_jemput_biaya, 0) + COALESCE(t.tr_antar_biaya, 0)) > 0
		ORDER BY t.tr_created DESC`,
		outletID, start, end).Scan(&rows).Error
	if err != nil {
		return res, err
	}
	for _, r := range rows {
		res.Jemput += r.Jemput
		res.Antar += r.Antar
		res.Total += r.Total
	}
	if rows != nil {
		res.Rows = rows
	}
	return res, nil
}
