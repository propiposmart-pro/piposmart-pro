package model

// PegawaiOutletAccess menyimpan cabang tambahan yang boleh diakses pegawai
// (mode "pilih cabang"). Cabang utama pegawai (pg_outlet) selalu boleh diakses
// dan tidak perlu disimpan di tabel ini.
type PegawaiOutletAccess struct {
	PegawaiID string `gorm:"column:pa_pegawai;size:30;primaryKey" json:"pegawai_id"`
	OutletID  string `gorm:"column:pa_outlet;size:20;primaryKey;index" json:"outlet_id"`
}

func (PegawaiOutletAccess) TableName() string {
	return "ac_pegawai_outlet_access"
}
