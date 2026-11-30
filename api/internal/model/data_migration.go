package model

import "time"

// DataMigration mencatat patch data satu kali. Berbeda dari AutoMigrate yang
// aman dijalankan berulang, patch permission default tidak boleh menghapus
// keputusan owner setelah owner mengubah role secara manual.
type DataMigration struct {
	Key          string    `gorm:"column:dm_key;primaryKey;size:100" json:"key"`
	Checksum     string    `gorm:"column:dm_checksum;size:64;not null;default:''" json:"checksum"`
	Status       string    `gorm:"column:dm_status;size:20;not null;default:APPLIED" json:"status"`
	RowsAffected int64     `gorm:"column:dm_rows_affected;not null;default:0" json:"rows_affected"`
	RollbackData string    `gorm:"column:dm_rollback_data;type:longtext" json:"-"`
	AppliedAt    time.Time `gorm:"column:dm_applied_at;autoCreateTime" json:"applied_at"`
}

func (DataMigration) TableName() string {
	return "ac_data_migrations"
}
