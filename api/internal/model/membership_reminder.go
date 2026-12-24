package model

import "time"

// MembershipReminder mencatat pengingat masa aktif yang sudah dikirim supaya
// tiap tahap (H-7, H-3, H-1, hari H) hanya terkirim sekali per masa aktif.
type MembershipReminder struct {
	ID        uint      `gorm:"column:mr_id;primaryKey;autoIncrement"`
	OutletID  string    `gorm:"column:mr_outlet;size:20;not null;uniqueIndex:uq_membership_reminder,priority:1"`
	ExpiresOn string    `gorm:"column:mr_expires_on;size:10;not null;uniqueIndex:uq_membership_reminder,priority:2"` // YYYY-MM-DD
	Stage     int       `gorm:"column:mr_stage;not null;uniqueIndex:uq_membership_reminder,priority:3"`              // sisa hari
	CreatedAt time.Time `gorm:"column:mr_created;autoCreateTime"`
}

func (MembershipReminder) TableName() string { return "pp_membership_reminders" }
