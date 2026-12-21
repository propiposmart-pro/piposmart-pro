package service

import (
	"fmt"
	"time"
)

// InactiveCustomerRow pelanggan yang tidak punya transaksi aktif dalam periode.
type InactiveCustomerRow struct {
	PelangganID   string  `json:"pelanggan_id"`
	Nama          string  `json:"nama"`
	NoHP          string  `json:"no_hp"`
	LastTransaksi *string `json:"last_transaksi"`
	TotalNilai    float64 `json:"total_nilai_semua"`
}

// InactiveCustomersReport daftar pelanggan yang belum pernah transaksi dalam periode.
type InactiveCustomersReport struct {
	Start string                `json:"start_date"`
	End   string                `json:"end_date"`
	Total int                   `json:"total"`
	Rows  []InactiveCustomerRow `json:"rows"`
}

// GetInactiveCustomers mengembalikan pelanggan outlet yang tidak punya nota
// non-batal pada rentang tanggal. Diurutkan dari yang paling lama tidak datang.
func (s *CustomerReportService) GetInactiveCustomers(outletID, start, end string) (InactiveCustomersReport, error) {
	res := InactiveCustomersReport{Start: start, End: end, Rows: []InactiveCustomerRow{}}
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

	var rows []InactiveCustomerRow
	err = s.db.Raw(`
		SELECT p.pl_id AS pelanggan_id,
			p.pl_nama AS nama,
			COALESCE(p.pl_nohp, '') AS no_hp,
			(SELECT DATE_FORMAT(MAX(t.tr_created), '%Y-%m-%d')
				FROM ac_transaksi t
				WHERE t.tr_outlet = p.pl_outlet AND t.tr_pelanggan = p.pl_id
					AND t.tr_status_order <> 'Batal') AS last_transaksi,
			COALESCE((SELECT SUM(t.tr_total) FROM ac_transaksi t
				WHERE t.tr_outlet = p.pl_outlet AND t.tr_pelanggan = p.pl_id
					AND t.tr_status_order <> 'Batal'), 0) AS total_nilai_semua
		FROM ac_pelanggan p
		WHERE p.pl_outlet = ?
			AND NOT EXISTS (
				SELECT 1 FROM ac_transaksi t
				WHERE t.tr_outlet = p.pl_outlet AND t.tr_pelanggan = p.pl_id
					AND t.tr_status_order <> 'Batal'
					AND DATE(t.tr_created) BETWEEN ? AND ?
			)
		ORDER BY last_transaksi IS NULL, last_transaksi ASC, p.pl_nama ASC`,
		outletID, start, end).Scan(&rows).Error
	if err != nil {
		return res, err
	}
	if rows != nil {
		res.Rows = rows
	}
	res.Total = len(res.Rows)
	return res, nil
}
