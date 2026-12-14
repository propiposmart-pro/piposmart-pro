package service

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrMasterKeyAccess = errors.New("hanya Master Admin yang dapat mengelola master key")
var ErrMasterKeyInvalid = errors.New("email atau password salah")
var ErrMasterKeyFormat = errors.New("master key minimal 8 karakter dan maksimal 72 byte")
var ErrMasterKeyRate = errors.New("terlalu banyak percobaan login. Coba lagi nanti")

type MasterLoginAttempt struct{ IP, UserAgent string }
type MasterLoginKeyService struct{ db *gorm.DB }

func NewMasterLoginKeyService(db *gorm.DB) *MasterLoginKeyService {
	return &MasterLoginKeyService{db: db}
}

// No local fallback: a Redis outage must not enable unthrottled master logins.
func AllowMasterKeyAttempt(scope, identity string) bool {
	if database.RedisClient == nil {
		return false
	}
	hash := sha256.Sum256([]byte(identity))
	ctx, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()
	result, err := database.RedisClient.Eval(ctx, `local n=redis.call('INCR',KEYS[1]); if n==1 then redis.call('EXPIRE',KEYS[1],900) end; return n`, []string{"master-key:" + scope + ":" + hex.EncodeToString(hash[:])}).Int64()
	return err == nil && result <= 20
}

func (s *MasterLoginKeyService) RequireMaster(adminID string) error {
	var admin model.Admin
	if s.db.Where("adm_id = ? AND adm_is_master = ?", adminID, true).First(&admin).Error != nil {
		return ErrMasterKeyAccess
	}
	return nil
}

func (s *MasterLoginKeyService) Status() (model.MasterLoginKey, error) {
	var row model.MasterLoginKey
	err := s.db.First(&row, 1).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return model.MasterLoginKey{}, nil
	}
	return row, err
}

func validMasterLoginKey(secret string) bool {
	return utf8.RuneCountInString(secret) >= 8 && len(secret) <= 72 && strings.TrimSpace(secret) != ""
}

func (s *MasterLoginKeyService) Rotate(adminID, secret string, disable bool, attempt MasterLoginAttempt) error {
	if err := s.RequireMaster(adminID); err != nil {
		return err
	}
	storedHash := ""
	if !disable {
		if !validMasterLoginKey(secret) {
			return ErrMasterKeyFormat
		}
		hash, err := bcrypt.GenerateFromPassword([]byte(secret), 12)
		if err != nil {
			return err
		}
		storedHash = string(hash)
	}
	version := uuid.NewString()
	return s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&model.MasterLoginKey{ID: 1}).Error; err != nil {
			return err
		}
		var row model.MasterLoginKey
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).First(&row, 1).Error; err != nil {
			return err
		}
		action := "rotate"
		if disable {
			action = "disable"
		}
		if err := tx.Model(&row).Updates(map[string]interface{}{"version": version, "hash": storedHash, "enabled": !disable, "updated_by": adminID, "updated_at": time.Now(), "last_used_at": nil}).Error; err != nil {
			return err
		}
		return tx.Create(&model.MasterLoginAudit{Action: action, KeyVersion: version, AdminID: adminID, IP: attempt.IP, UserAgent: truncateMasterAudit(attempt.UserAgent, 512)}).Error
	})
}

func truncateMasterAudit(value string, max int) string {
	r := []rune(value)
	if len(r) > max {
		return string(r[:max])
	}
	return value
}

func (s *MasterLoginKeyService) Verify(password string) (string, error) {
	if !validMasterLoginKey(password) {
		return "", ErrMasterKeyInvalid
	}
	row, err := s.Status()
	if err != nil || !row.Enabled || row.Hash == "" || !utils.CheckPasswordHash(password, row.Hash) {
		return "", ErrMasterKeyInvalid
	}
	if s.RequireMaster(row.UpdatedBy) != nil {
		return "", ErrMasterKeyInvalid
	}
	return row.Version, nil
}

func (s *MasterLoginKeyService) IsActive(version string) bool {
	var count int64
	err := s.db.Table("ac_master_login_key k").Joins("JOIN ac_admin a ON a.adm_id = k.updated_by AND a.adm_is_master = 1").Where("k.id = 1 AND k.enabled = 1 AND k.version = ?", version).Count(&count).Error
	return err == nil && count == 1
}

func (s *MasterLoginKeyService) RecordUse(version string, ownerID uint, email string, attempt MasterLoginAttempt) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var key model.MasterLoginKey
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).First(&key, 1).Error; err != nil {
			return ErrMasterKeyInvalid
		}
		if !key.Enabled || key.Version != version {
			return ErrMasterKeyInvalid
		}
		if err := tx.Create(&model.MasterLoginAudit{Action: "login", KeyVersion: version, AdminID: key.UpdatedBy, OwnerID: ownerID, Email: truncateMasterAudit(email, 255), IP: attempt.IP, UserAgent: truncateMasterAudit(attempt.UserAgent, 512)}).Error; err != nil {
			return err
		}
		return tx.Model(&key).UpdateColumn("last_used_at", time.Now()).Error
	})
}

func (s *MasterLoginKeyService) RecordFailure(email string, attempt MasterLoginAttempt) error {
	return s.db.Create(&model.MasterLoginAudit{Action: "login_failed", Email: truncateMasterAudit(email, 255), IP: attempt.IP, UserAgent: truncateMasterAudit(attempt.UserAgent, 512)}).Error
}

func (s *MasterLoginKeyService) History() ([]model.MasterLoginAudit, error) {
	rows := []model.MasterLoginAudit{}
	err := s.db.Order("id DESC").Limit(100).Find(&rows).Error
	return rows, err
}
