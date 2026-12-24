package service

import (
	"fmt"
	"time"
)

// CoverageCustomerRow pelanggan dengan ringkasan transaksi pada periode.
type CoverageCustomerRow struct {
	PelangganID   string  `json:"pelanggan_id"`
	Nama          string  `json:"nama"`
	NoHP          string  `json:"no_hp"`
	Kode          string  `json:"kode"`
	JumlahNota    int64   `json:"jumlah_nota"`
	TotalNilai    float64 `json:"total_nilai"`
	LastPeriode   *string `json:"last_periode"`
	LastTransaksi *string `json:"last_transaksi"`
}

// CustomerCoverageReport membagi pelanggan outlet menjadi sudah dan belum
// bertransaksi pada periode yang dipilih.
type CustomerCoverageReport struct {
	Start          string                `json:"start_date"`
	End            string                `json:"end_date"`
	TotalPelanggan int                   `json:"total_pelanggan"`
	SudahCount     int                   `json:"sudah_count"`
	BelumCount     int                   `json:"belum_count"`
	TotalNota      int64                 `json:"total_nota"`
	TotalNilai     float64               `json:"total_nilai"`
	Sudah          []CoverageCustomerRow `json:"sudah"`
	Belum          []CoverageCustomerRow `json:"belum"`
}

// GetCustomerCoverage: semua pelanggan outlet, dipisah sudah/belum transaksi
// pada rentang tanggal. Transaksi Batal tidak dihitung.
func (s *CustomerReportService) GetCustomerCoverage(outletID, start, end string) (CustomerCoverageReport, error) {
	res := CustomerCoverageReport{Start: start, End: end, Sudah: []CoverageCustomerRow{}, Belum: []CoverageCustomerRow{}}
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

	var rows []struct {
		PelangganID   string
		Nama          string
		NoHP          string
		JumlahNota    int64
		TotalNilai    float64
		LastPeriode   *string
		LastTransaksi *string
	}
	err = s.db.Raw(`
		SELECT p.pl_id AS pelanggan_id,
			COALESCE(p.pl_nama, '') AS nama,
			COALESCE(p.pl_nohp, '') AS no_hp,
			COALESCE(p.pl_kode, '') AS kode,
			COALESCE(a.jumlah_nota, 0) AS jumlah_nota,
			COALESCE(a.total_nilai, 0) AS total_nilai,
			a.last_periode AS last_periode,
			(SELECT DATE_FORMAT(MAX(t2.tr_created), '%Y-%m-%d')
				FROM ac_transaksi t2
				WHERE t2.tr_outlet = p.pl_outlet AND t2.tr_pelanggan = p.pl_id
					AND t2.tr_status_order <> 'Batal') AS last_transaksi
		FROM ac_pelanggan p
		LEFT JOIN (
			SELECT t.tr_pelanggan AS pid,
				COUNT(*) AS jumlah_nota,
				SUM(t.tr_total) AS total_nilai,
				DATE_FORMAT(MAX(t.tr_created), '%Y-%m-%d') AS last_periode
			FROM ac_transaksi t
			WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND t.tr_status_order <> 'Batal'
				AND DATE(t.tr_created) BETWEEN ? AND ?
			GROUP BY t.tr_pelanggan
		) a ON a.pid = p.pl_id
		WHERE p.pl_outlet = ?
		ORDER BY (a.jumlah_nota IS NULL), a.total_nilai DESC, p.pl_nama ASC`,
		outletID, start, end, outletID).Scan(&rows).Error
	if err != nil {
		return res, err
	}

	for _, r := range rows {
		row := CoverageCustomerRow{
			PelangganID:   r.PelangganID,
			Nama:          r.Nama,
			NoHP:          r.NoHP,
			JumlahNota:    r.JumlahNota,
			TotalNilai:    r.TotalNilai,
			LastPeriode:   r.LastPeriode,
			LastTransaksi: r.LastTransaksi,
		}
		res.TotalPelanggan++
		if r.JumlahNota > 0 {
			res.SudahCount++
			res.TotalNota += r.JumlahNota
			res.TotalNilai += r.TotalNilai
			res.Sudah = append(res.Sudah, row)
		} else {
			res.BelumCount++
			res.Belum = append(res.Belum, row)
		}
	}
	return res, nil
}
