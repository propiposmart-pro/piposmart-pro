package service

import (
	"fmt"
	"time"
)

// DiskonUsageRow satu nota yang memakai diskon.
type DiskonUsageRow struct {
	TransaksiID string  `json:"transaksi_id"`
	Tanggal     string  `json:"tanggal"`
	PelangganID string  `json:"pelanggan_id"`
	Nama        string  `json:"nama"`
	NoHP        string  `json:"no_hp"`
	DiskonNama  string  `json:"diskon_nama"`
	Potongan    float64 `json:"potongan"`
	Total       float64 `json:"total"`
}

// DiskonUsageSummary ringkasan pemakaian diskon dalam rentang tanggal.
type DiskonUsageSummary struct {
	Date             string           `json:"date"`
	EndDate          string           `json:"end_date,omitempty"`
	TotalNota        int64            `json:"total_nota"`
	NotaBerdiskon    int64            `json:"nota_berdiskon"`
	NasabahBerdiskon int64            `json:"nasabah_berdiskon"`
	TotalPotongan    float64          `json:"total_potongan"`
	Rows             []DiskonUsageRow `json:"rows"`
}

// GetDiskonUsageSummary mengambil nota non-batal yang memakai diskon, beserta
// jumlah nota total untuk menghitung seberapa sering diskon dipakai.
func (s *FinanceService) GetDiskonUsageSummary(outletID, start, end string) (DiskonUsageSummary, error) {
	res := DiskonUsageSummary{Date: start, Rows: []DiskonUsageRow{}}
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

	if err := s.db.Raw(`SELECT COUNT(*) FROM ac_transaksi t
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL AND DATE(t.tr_created) BETWEEN ? AND ?
			AND t.tr_status_order <> 'Batal'`, outletID, start, end).Scan(&res.TotalNota).Error; err != nil {
		return res, err
	}

	var rows []DiskonUsageRow
	err = s.db.Raw(`
		SELECT t.tr_id AS transaksi_id,
			DATE_FORMAT(t.tr_created, '%Y-%m-%d') AS tanggal,
			COALESCE(t.tr_pelanggan, '') AS pelanggan_id,
			COALESCE(p.pl_nama, '-') AS nama,
			COALESCE(p.pl_nohp, '') AS no_hp,
			COALESCE(d.dis_nama, 'Diskon') AS diskon_nama,
			COALESCE(t.tr_potongan_diskon, 0) AS potongan,
			COALESCE(t.tr_total, 0) AS total
		FROM ac_transaksi t
		LEFT JOIN ac_pelanggan p ON p.pl_id = t.tr_pelanggan
		LEFT JOIN ac_diskon d ON d.dis_id = t.tr_diskon
		WHERE t.tr_outlet = ? AND t.tr_hapus_at IS NULL
			AND DATE(t.tr_created) BETWEEN ? AND ?
			AND t.tr_status_order <> 'Batal'
			AND t.tr_diskon IS NOT NULL AND t.tr_diskon <> ''
			AND COALESCE(t.tr_potongan_diskon, 0) > 0
		ORDER BY t.tr_created DESC`,
		outletID, start, end).Scan(&rows).Error
	if err != nil {
		return res, err
	}

	customers := map[string]struct{}{}
	for _, r := range rows {
		res.TotalPotongan += r.Potongan
		if r.PelangganID != "" {
			customers[r.PelangganID] = struct{}{}
		}
	}
	res.NotaBerdiskon = int64(len(rows))
	res.NasabahBerdiskon = int64(len(customers))
	if rows != nil {
		res.Rows = rows
	}
	return res, nil
}
