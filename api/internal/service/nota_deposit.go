package service

import (
	"piposmart/internal/model"
)

// NotaDepositInfo: rincian pemakaian deposit satu transaksi untuk nota.
type NotaDepositInfo struct {
	Tipe      string  `json:"tipe"` // RUPIAH | KG
	Awal      float64 `json:"awal"`
	Pemakaian float64 `json:"pemakaian"`
	Sisa      float64 `json:"sisa"`
}

// DepositUsageForNota membaca catatan pemakaian deposit (USAGE) milik transaksi.
// Mengembalikan nil bila transaksi tidak dibayar dengan deposit.
func (s *TransaksiService) DepositUsageForNota(trxID string) *NotaDepositInfo {
	var rows []model.CustomerDepositLedger
	if err := s.db.Where("cdl_reference = ? AND cdl_entry_type = ?", trxID, "USAGE").
		Order("cdl_created ASC").Find(&rows).Error; err != nil || len(rows) == 0 {
		return nil
	}
	info := &NotaDepositInfo{
		Tipe: rows[0].DepositType,
		Awal: rows[0].BalanceBefore,
		Sisa: rows[len(rows)-1].BalanceAfter,
	}
	for _, r := range rows {
		info.Pemakaian += r.Amount
	}
	return info
}
