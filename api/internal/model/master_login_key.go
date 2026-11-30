package model

import "time"

// Kept separate from public app settings; neither hash nor key is serialized.
type MasterLoginKey struct {
	ID         uint       `gorm:"primaryKey" json:"-"`
	Version    string     `gorm:"size:36" json:"version"`
	Hash       string     `gorm:"size:100" json:"-"`
	Enabled    bool       `json:"enabled"`
	UpdatedBy  string     `gorm:"size:12" json:"updated_by"`
	UpdatedAt  time.Time  `json:"updated_at"`
	LastUsedAt *time.Time `json:"last_used_at"`
}

func (MasterLoginKey) TableName() string { return "ac_master_login_key" }

type MasterLoginAudit struct {
	ID         uint64    `gorm:"primaryKey" json:"id"`
	Action     string    `gorm:"size:30;index" json:"action"`
	KeyVersion string    `gorm:"size:36" json:"key_version"`
	AdminID    string    `gorm:"size:12" json:"admin_id"`
	OwnerID    uint      `gorm:"index" json:"owner_id"`
	Email      string    `gorm:"size:255" json:"email"`
	IP         string    `gorm:"size:64" json:"ip"`
	UserAgent  string    `gorm:"size:512" json:"user_agent"`
	CreatedAt  time.Time `gorm:"index" json:"created_at"`
}

func (MasterLoginAudit) TableName() string { return "ac_master_login_audit" }
