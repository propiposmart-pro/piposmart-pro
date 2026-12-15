package model

import "time"

// Rak adalah lokasi penyimpanan cucian milik satu outlet.
type Rak struct {
	ID             string     `gorm:"column:rk_id;primaryKey;size:40" json:"id"`
	OutletID       string     `gorm:"column:rk_outlet;size:20;index:idx_rak_outlet_name,priority:1" json:"outlet_id"`
	Nama           string     `gorm:"column:rk_nama;size:100;index:idx_rak_outlet_name,priority:2" json:"nama"`
	Keterangan     string     `gorm:"column:rk_keterangan;size:255" json:"keterangan"`
	Status         int        `gorm:"column:rk_status;default:1" json:"status"`
	CreatedAt      time.Time  `gorm:"column:rk_created;autoCreateTime" json:"created_at"`
	UpdatedAt      *time.Time `gorm:"column:rk_lastupdate;autoUpdateTime" json:"updated_at"`
	UserUpdate     string     `gorm:"column:rk_userupdate;size:50" json:"-"`
	UserUpdateType string     `gorm:"column:rk_userupdate_type" json:"-"`
	// Terisi: rak sedang dipakai pesanan yang belum Selesai atau Batal.
	Terisi bool `gorm:"-" json:"terisi"`
}

func (Rak) TableName() string {
	return "ac_rak"
}
