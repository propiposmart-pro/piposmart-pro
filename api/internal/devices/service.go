package devices

import (
	"errors"
	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
	"piposmart/internal/model"
	"strings"
	"time"
)

type Input struct {
	NewLogin               bool   `json:"new_login"`
	InstallationID         string `json:"installation_id" binding:"required,max=64"`
	SessionID              string `json:"session_id" binding:"max=36"`
	Platform               string `json:"platform" binding:"required,oneof=android ios"`
	DeviceModel            string `json:"device_model" binding:"max=120"`
	OSVersion              string `json:"os_version" binding:"max=60"`
	AppVersion             string `json:"app_version" binding:"max=32"`
	NotificationPermission string `json:"notification_permission" binding:"oneof=authorized provisional denied not_determined unknown"`
}

func Owner(db *gorm.DB, actor, kind, outlet string) (uint, error) {
	if kind == "user" {
		var u model.User
		if err := db.First(&u, "usr_id = ?", actor).Error; err != nil {
			return 0, err
		}
		if outlet != "" {
			var count int64
			if err := db.Model(&model.Outlet{}).Where("ot_id = ? AND ot_user = ?", outlet, u.ID).Count(&count).Error; err != nil {
				return 0, err
			}
			if count == 0 {
				return 0, errors.New("outlet tidak sesuai owner")
			}
		}
		return u.ID, nil
	}
	if kind == "pegawai" {
		var o model.Outlet
		if err := db.First(&o, "ot_id = ?", outlet).Error; err != nil {
			return 0, err
		}
		return o.UserID, nil
	}
	return 0, errors.New("sesi perangkat hanya untuk pengguna aplikasi")
}

func Report(db *gorm.DB, actor, kind, outlet string, expires time.Time, in Input) (model.DeviceSession, error) {
	var result model.DeviceSession
	if _, err := uuid.Parse(in.InstallationID); err != nil {
		return result, errors.New("installation_id tidak valid")
	}
	if in.Platform != "android" && in.Platform != "ios" {
		return result, errors.New("platform tidak valid")
	}
	owner, err := Owner(db, actor, kind, outlet)
	if err != nil {
		return result, err
	}
	now := time.Now()
	err = db.Transaction(func(tx *gorm.DB) error {
		if in.SessionID != "" {
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).First(&result, "id = ? AND actor_id = ? AND actor_type = ? AND installation_id = ? AND owner_id = ?", in.SessionID, actor, kind, in.InstallationID, owner).Error; err != nil {
				return errors.New("sesi perangkat tidak ditemukan")
			}
			if result.LoggedOutAt != nil {
				return errors.New("sesi perangkat sudah berakhir")
			}
		} else {
			var lock model.User
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).First(&lock, "usr_id = ?", owner).Error; err != nil {
				return err
			}
			// A fresh login supersedes only this installation's old session.
			if err := tx.Model(&model.DeviceSession{}).Where("installation_id = ? AND actor_id = ? AND actor_type = ? AND logged_out_at IS NULL", in.InstallationID, actor, kind).Update("logged_out_at", now).Error; err != nil {
				return err
			}
			result = model.DeviceSession{ID: uuid.NewString(), InstallationID: in.InstallationID, OwnerID: owner, ActorID: actor, ActorType: kind, SignedInAt: now, LoginObserved: in.NewLogin}
		}
		result.OutletID = outlet
		result.Platform = in.Platform
		result.DeviceModel = strings.TrimSpace(in.DeviceModel)
		result.OSVersion = strings.TrimSpace(in.OSVersion)
		result.AppVersion = strings.TrimSpace(in.AppVersion)
		result.NotificationPermission = in.NotificationPermission
		result.LastSeenAt = now
		result.ExpiresAt = expires
		return tx.Save(&result).Error
	})
	return result, err
}

func End(db *gorm.DB, actor, kind, id string) error {
	now := time.Now()
	return db.Transaction(func(tx *gorm.DB) error {
		var row model.DeviceSession
		result := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND actor_id = ? AND actor_type = ?", id, actor, kind).Limit(1).Find(&row)
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected == 0 {
			return nil
		}
		if row.LoggedOutAt == nil {
			if err := tx.Model(&row).Update("logged_out_at", now).Error; err != nil {
				return err
			}
		}
		return tx.Model(&model.PushToken{}).Where("pt_installation_id = ? AND pt_actor_id = ? AND pt_actor_type = ?", row.InstallationID, actor, kind).UpdateColumns(map[string]interface{}{"pt_is_active": false, "pt_updated": now}).Error
	})
}

type Row struct {
	model.DeviceSession
	ActorName  string `json:"actor_name"`
	OutletName string `json:"outlet_name"`
}
type Legacy struct {
	ID           uint      `json:"id"`
	Platform     string    `json:"platform"`
	AppVersion   string    `json:"app_version"`
	ActorType    string    `json:"actor_type"`
	OutletID     string    `json:"outlet_id"`
	LastSyncedAt time.Time `json:"last_synced_at"`
	IsActive     bool      `json:"push_active"`
}
type Result struct {
	Sessions []Row    `json:"sessions"`
	Legacy   []Legacy `json:"legacy_push_registrations"`
	HasMore  bool     `json:"has_more"`
}

func List(db *gorm.DB, owner uint, outlet string) (Result, error) {
	r := Result{Sessions: []Row{}, Legacy: []Legacy{}}
	q := db.Table("ac_device_sessions s").Select("s.*, CASE WHEN s.actor_type = 'user' THEN u.usr_nama ELSE p.pg_nama END AS actor_name, o.ot_nama AS outlet_name").Joins("LEFT JOIN ac_user u ON u.usr_id = s.owner_id").Joins("LEFT JOIN ac_pegawai p ON s.actor_type = 'pegawai' AND p.pg_id COLLATE utf8mb4_unicode_ci = s.actor_id COLLATE utf8mb4_unicode_ci").Joins("LEFT JOIN ac_outlet o ON o.ot_id COLLATE utf8mb4_unicode_ci = s.outlet_id COLLATE utf8mb4_unicode_ci").Where("s.owner_id = ?", owner)
	if outlet != "" {
		q = q.Where("s.outlet_id = ?", outlet)
	}
	if err := q.Order("s.last_seen_at DESC").Limit(201).Scan(&r.Sessions).Error; err != nil {
		return r, err
	}
	if len(r.Sessions) > 200 {
		r.Sessions = r.Sessions[:200]
		r.HasMore = true
	}
	legacy := db.Table("ac_push_tokens t").Select("t.pt_id AS id, t.pt_platform AS platform, t.pt_app_version AS app_version, t.pt_actor_type AS actor_type, t.pt_outlet AS outlet_id, t.pt_last_seen_at AS last_synced_at, t.pt_is_active AS is_active").Joins("JOIN ac_outlet o ON o.ot_id COLLATE utf8mb4_unicode_ci = t.pt_outlet COLLATE utf8mb4_unicode_ci").Where("o.ot_user = ?", owner).Where("NOT EXISTS (SELECT 1 FROM ac_device_sessions s WHERE s.owner_id = ? AND s.actor_id COLLATE utf8mb4_unicode_ci = t.pt_actor_id COLLATE utf8mb4_unicode_ci AND s.actor_type COLLATE utf8mb4_unicode_ci = t.pt_actor_type COLLATE utf8mb4_unicode_ci AND s.installation_id COLLATE utf8mb4_unicode_ci = t.pt_installation_id COLLATE utf8mb4_unicode_ci)", owner)
	if outlet != "" {
		legacy = legacy.Where("t.pt_outlet = ?", outlet)
	}
	err := legacy.Order("t.pt_last_seen_at DESC").Limit(100).Scan(&r.Legacy).Error
	return r, err
}
