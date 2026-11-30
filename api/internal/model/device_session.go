package model

import "time"

// DeviceSession is activity telemetry, not a replacement for JWT authentication.
type DeviceSession struct {
	ID                     string     `gorm:"primaryKey;size:36" json:"id"`
	InstallationID         string     `gorm:"size:64;index" json:"installation_id"`
	OwnerID                uint       `gorm:"index" json:"owner_id"`
	ActorID                string     `gorm:"size:40;index" json:"actor_id"`
	ActorType              string     `gorm:"size:20" json:"actor_type"`
	OutletID               string     `gorm:"size:20;index" json:"outlet_id"`
	Platform               string     `gorm:"size:20" json:"platform"`
	DeviceModel            string     `gorm:"size:120" json:"device_model"`
	OSVersion              string     `gorm:"size:60" json:"os_version"`
	AppVersion             string     `gorm:"size:32" json:"app_version"`
	NotificationPermission string     `gorm:"size:24" json:"notification_permission"`
	SignedInAt             time.Time  `json:"signed_in_at"`
	LoginObserved          bool       `json:"login_observed"`
	LastSeenAt             time.Time  `gorm:"index" json:"last_seen_at"`
	ExpiresAt              time.Time  `json:"expires_at"`
	LoggedOutAt            *time.Time `json:"logged_out_at"`
}

func (DeviceSession) TableName() string { return "ac_device_sessions" }
