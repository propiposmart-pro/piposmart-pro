package model

// TransaksiSeq menyimpan nomor urut transaksi terakhir per outlet.
// Dipakai untuk membuat nomor transaksi berformat TRX/{KODE_OUTLET}/{N}.
type TransaksiSeq struct {
	OutletID string `gorm:"column:ts_outlet;primaryKey;size:20"`
	LastSeq  int64  `gorm:"column:ts_last_seq;not null;default:0"`
}

func (TransaksiSeq) TableName() string { return "ac_transaksi_seq" }
