package model

import "time"

type User struct {
	ID       uint    `gorm:"column:usr_id;primaryKey;autoIncrement" json:"usr_id"`
	Nama     string  `gorm:"column:usr_nama;not null" json:"usr_nama"`
	Email    string  `gorm:"column:usr_email;unique;not null" json:"usr_email"`
	Password *string `json:"-" gorm:"column:usr_password"`
	// SessionVersion dinaikkan setiap login; token lama dengan versi berbeda ditolak.
	SessionVersion int     `gorm:"column:usr_session_version;default:0" json:"-"`
	NoHP           *string `gorm:"column:usr_nohp" json:"usr_nohp"`
	Foto           *string `gorm:"column:usr_foto" json:"usr_foto"`
	GoogleID       *string `gorm:"column:usr_google_id" json:"usr_google_id"`
	AppleID        *string `gorm:"column:usr_apple_id" json:"usr_apple_id"`
	LeadSource     *string `gorm:"column:usr_lead_source;size:100" json:"usr_lead_source"`

	// Field untuk Fitur Ingat Outlet Terakhir
	LastOutletID *string `gorm:"column:usr_last_outlet;size:20" json:"usr_last_outlet"`

	Status    int        `gorm:"column:usr_status;default:1" json:"usr_status"`
	CreatedAt time.Time  `gorm:"column:usr_created;autoCreateTime" json:"usr_created"`
	UpdatedAt *time.Time `gorm:"column:usr_lastupdate;autoUpdateTime" json:"usr_lastupdate"`

	// Relasi ke Outlet
	Outlets []Outlet `gorm:"foreignKey:UserID;references:ID" json:"outlets,omitempty"`
}

func (User) TableName() string {
	return "ac_user"
}
