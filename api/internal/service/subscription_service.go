package service

import (
	"errors"
	"fmt"
	"strings"
	"time"

	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/thirdparty/revenuecat"
	"piposmart/internal/utils"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// PurchaseVerifier memverifikasi transaksi store. Diimplementasi oleh
// revenuecat.Client; di-interface-kan agar bisa diganti di test.
type PurchaseVerifier interface {
	FindTransaction(appUserID, productID, transactionID string) (*revenuecat.Transaction, string, error)
}

type SubscriptionService struct {
	db       *gorm.DB
	verifier PurchaseVerifier
	now      func() time.Time
}

func NewSubscriptionService(db *gorm.DB) *SubscriptionService {
	return &SubscriptionService{db: db, verifier: revenuecat.NewFromEnv(), now: time.Now}
}

func NewSubscriptionServiceWith(db *gorm.DB, v PurchaseVerifier, now func() time.Time) *SubscriptionService {
	return &SubscriptionService{db: db, verifier: v, now: now}
}

// OutletAccess adalah hasil evaluasi akses outlet saat ini.
type OutletAccess struct {
	OutletID    string     `json:"outlet_id"`
	Status      string     `json:"status"`    // TRIAL, ACTIVE, EXPIRED
	PlanCode    string     `json:"plan_code"` // plan efektif; TRIAL = PRO
	PlanNama    string     `json:"plan_nama"`
	Features    []string   `json:"features"`
	MaxPegawai  int        `json:"max_pegawai"` // 0 = tanpa batas
	ExpiresAt   *time.Time `json:"expires_at"`
	DaysLeft    int        `json:"days_left"`
	CanTransact bool       `json:"can_transact"`
}

// HasFeature: trial & PRO membuka semua fitur, selain itu cek daftar plan.
func (a OutletAccess) HasFeature(link string) bool {
	if a.Status == model.SubscriptionStatusExpired {
		return false
	}
	for _, f := range a.Features {
		if f == link {
			return true
		}
	}
	return false
}

func (s *SubscriptionService) loadPlan(db *gorm.DB, code string) (model.Plan, error) {
	var p model.Plan
	err := db.Where("pl_code = ?", code).First(&p).Error
	return p, err
}

// AccessFor mengevaluasi akses outlet. Prioritas: subscription aktif > trial
// > expired. Saat expired, limit pegawai mengikuti Basic (mode baca saja
// untuk transaksi & fitur tier).
func (s *SubscriptionService) AccessFor(outletID string) (OutletAccess, error) {
	return s.accessFor(s.db, outletID)
}

func (s *SubscriptionService) accessFor(db *gorm.DB, outletID string) (OutletAccess, error) {
	var outlet model.Outlet
	if err := db.Select("ot_id, ot_trial_at, ot_plan, ot_plan_expires_at").
		Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return OutletAccess{}, errors.New("outlet tidak ditemukan")
	}
	return s.evaluate(db, outlet)
}

func (s *SubscriptionService) evaluate(db *gorm.DB, outlet model.Outlet) (OutletAccess, error) {
	now := s.now()
	acc := OutletAccess{OutletID: outlet.ID}

	var (
		code    string
		expires *time.Time
	)
	switch {
	case outlet.PlanCode != nil && outlet.PlanExpiresAt != nil && outlet.PlanExpiresAt.After(now):
		acc.Status, code, expires = model.SubscriptionStatusActive, *outlet.PlanCode, outlet.PlanExpiresAt
	case outlet.TrialExpiresAt.After(now):
		t := outlet.TrialExpiresAt
		acc.Status, code, expires = model.SubscriptionStatusTrial, model.PlanPro, &t
	default:
		acc.Status, code = model.SubscriptionStatusExpired, model.PlanBasic
		if outlet.PlanExpiresAt != nil {
			expires = outlet.PlanExpiresAt
		} else {
			t := outlet.TrialExpiresAt
			expires = &t
		}
	}

	plan, err := s.loadPlan(db, code)
	if err != nil {
		return acc, fmt.Errorf("plan %s tidak ditemukan", code)
	}
	acc.PlanCode, acc.PlanNama = plan.Code, plan.Nama
	acc.Features = plan.FeatureList()
	if acc.Features == nil {
		acc.Features = []string{}
	}
	acc.MaxPegawai = plan.MaxPegawai
	acc.ExpiresAt = expires
	acc.CanTransact = acc.Status != model.SubscriptionStatusExpired
	if expires != nil && expires.After(now) {
		acc.DaysLeft = int(expires.Sub(now).Hours()/24) + 1
	}
	return acc, nil
}

// CheckFeatureAccess memenuhi middleware.FeatureChecker.
func (s *SubscriptionService) CheckFeatureAccess(outletID, featureLink string) (bool, error) {
	acc, err := s.AccessFor(outletID)
	if err != nil {
		return false, err
	}
	return acc.HasFeature(featureLink), nil
}

// EnsureCanTransact dipakai di dalam transaksi DB pembuatan order.
func (s *SubscriptionService) EnsureCanTransact(tx *gorm.DB, outletID string) error {
	acc, err := s.accessFor(tx, outletID)
	if err != nil {
		return err
	}
	if !acc.CanTransact {
		return errors.New("masa aktif outlet sudah habis. silakan perpanjang langganan terlebih dahulu")
	}
	return nil
}

// MaxPegawai mengembalikan batas pegawai efektif (0 = tanpa batas).
func (s *SubscriptionService) MaxPegawai(tx *gorm.DB, outletID string) (int, error) {
	acc, err := s.accessFor(tx, outletID)
	if err != nil {
		return 0, err
	}
	return acc.MaxPegawai, nil
}

// PlanCatalog: daftar plan aktif + produk store-nya untuk paywall app.
func (s *SubscriptionService) PlanCatalog() ([]model.Plan, error) {
	var plans []model.Plan
	err := s.db.Where("pl_is_active = ?", true).
		Preload("Products", "pp_is_active = ?", true).
		Order("pl_urutan ASC").Find(&plans).Error
	return plans, err
}

type ClaimPurchaseInput struct {
	OwnerUserID   uint
	OutletID      string
	ProductID     string
	TransactionID string
}

type ClaimPurchaseResult struct {
	Access         OutletAccess `json:"access"`
	AlreadyClaimed bool         `json:"already_claimed"`
	PeriodStart    time.Time    `json:"period_start"`
	PeriodEnd      time.Time    `json:"period_end"`
}

// ClaimPurchase memverifikasi pembelian ke RevenueCat lalu memperpanjang
// masa aktif outlet. Idempoten per TransactionID.
func (s *SubscriptionService) ClaimPurchase(in ClaimPurchaseInput) (ClaimPurchaseResult, error) {
	in.ProductID = strings.TrimSpace(in.ProductID)
	in.TransactionID = strings.TrimSpace(in.TransactionID)
	if in.OutletID == "" || in.ProductID == "" || in.TransactionID == "" {
		return ClaimPurchaseResult{}, errors.New("outlet_id, product_id dan transaction_id wajib diisi")
	}

	var outlet model.Outlet
	if err := s.db.Select("ot_id, ot_user").
		Where("ot_id = ? AND ot_user = ?", in.OutletID, in.OwnerUserID).First(&outlet).Error; err != nil {
		return ClaimPurchaseResult{}, errors.New("outlet tidak ditemukan atau bukan milik akun ini")
	}

	var product model.PlanProduct
	if err := s.db.Where("pp_product_id = ?", in.ProductID).First(&product).Error; err != nil {
		return ClaimPurchaseResult{}, errors.New("produk langganan tidak dikenal")
	}

	// Sudah pernah diklaim? Kembalikan hasil lama (aman untuk retry app).
	if existing, ok := s.findPurchase(in.TransactionID); ok {
		if existing.OutletID != in.OutletID || existing.OwnerUserID != in.OwnerUserID {
			return ClaimPurchaseResult{}, errors.New("transaksi ini sudah dipakai untuk outlet lain")
		}
		acc, err := s.AccessFor(in.OutletID)
		return ClaimPurchaseResult{Access: acc, AlreadyClaimed: true, PeriodStart: existing.PeriodStart, PeriodEnd: existing.PeriodEnd}, err
	}

	tx, raw, err := s.verifier.FindTransaction(revenuecat.AppUserIDForOwner(in.OwnerUserID), in.ProductID, in.TransactionID)
	if err != nil {
		return ClaimPurchaseResult{}, err
	}
	store := tx.Store
	if tx.IsSandbox {
		store += "_SANDBOX"
	}

	purchase := model.SubscriptionPurchase{
		TransactionID:  in.TransactionID,
		OwnerUserID:    in.OwnerUserID,
		ProductID:      in.ProductID,
		DurationMonths: product.DurationMonths,
		PlanCode:       product.PlanCode,
		Store:          store,
		PurchasedAt:    tx.PurchaseDate,
		Actor:          fmt.Sprintf("owner:%d", in.OwnerUserID),
		RawPayload:     raw,
	}
	if err := s.grant(in.OutletID, &purchase); err != nil {
		if isDuplicateKey(err) {
			return s.ClaimPurchase(in) // diklaim paralel; kembalikan hasil idempoten
		}
		return ClaimPurchaseResult{}, err
	}

	acc, err := s.AccessFor(in.OutletID)
	return ClaimPurchaseResult{Access: acc, PeriodStart: purchase.PeriodStart, PeriodEnd: purchase.PeriodEnd}, err
}

// AdminGrant memberi masa aktif manual (kompensasi, promo, dsb).
func (s *SubscriptionService) AdminGrant(outletID, planCode string, months int, actor, note string) (OutletAccess, error) {
	if months <= 0 || months > 36 {
		return OutletAccess{}, errors.New("durasi harus 1-36 bulan")
	}
	if _, err := s.loadPlan(s.db, planCode); err != nil {
		return OutletAccess{}, errors.New("plan tidak dikenal")
	}
	purchase := model.SubscriptionPurchase{
		TransactionID:  fmt.Sprintf("ADMIN-%s-%d", outletID, s.now().UnixNano()),
		PlanCode:       planCode,
		DurationMonths: months,
		Store:          "ADMIN",
		PurchasedAt:    s.now(),
		Actor:          actor,
		RawPayload:     note,
	}
	var owner model.Outlet
	if err := s.db.Select("ot_id, ot_user").Where("ot_id = ?", outletID).First(&owner).Error; err != nil {
		return OutletAccess{}, errors.New("outlet tidak ditemukan")
	}
	purchase.OwnerUserID = owner.UserID
	if err := s.grant(outletID, &purchase); err != nil {
		return OutletAccess{}, err
	}
	return s.AccessFor(outletID)
}

// grant menghitung periode & menyimpan ledger + outlet dalam satu transaksi.
// Plan sama → diperpanjang dari tanggal habis. Plan beda → mulai sekarang
// (sisa masa plan lama tidak dikonversi; app wajib memberi peringatan).
func (s *SubscriptionService) grant(outletID string, p *model.SubscriptionPurchase) error {
	err := s.db.Transaction(func(tx *gorm.DB) error {
		var outlet model.Outlet
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Select("ot_id, ot_plan, ot_plan_expires_at").
			Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
			return errors.New("outlet tidak ditemukan")
		}
		now := s.now()
		start := now
		if outlet.PlanCode != nil && *outlet.PlanCode == p.PlanCode &&
			outlet.PlanExpiresAt != nil && outlet.PlanExpiresAt.After(now) {
			start = *outlet.PlanExpiresAt
		}
		p.OutletID = outletID
		p.PeriodStart = start
		p.PeriodEnd = start.AddDate(0, p.DurationMonths, 0)

		if err := tx.Create(p).Error; err != nil {
			return err
		}
		return tx.Model(&model.Outlet{}).Where("ot_id = ?", outletID).Updates(map[string]interface{}{
			"ot_plan":            p.PlanCode,
			"ot_plan_expires_at": p.PeriodEnd,
		}).Error
	})
	if err != nil {
		return err
	}
	database.InvalidateCache(fmt.Sprintf("outlet:profile:%s", outletID))
	if utils.AppHub != nil {
		utils.AppHub.BroadcastToOutlet(outletID, map[string]interface{}{"type": "SUBSCRIPTION_UPDATED"})
	}
	return nil
}

func (s *SubscriptionService) findPurchase(transactionID string) (model.SubscriptionPurchase, bool) {
	var p model.SubscriptionPurchase
	err := s.db.Where("sp_transaction_id = ?", transactionID).First(&p).Error
	return p, err == nil
}

// History: riwayat pembelian outlet, terbaru dulu.
func (s *SubscriptionService) History(outletID string) ([]model.SubscriptionPurchase, error) {
	var list []model.SubscriptionPurchase
	err := s.db.Where("sp_outlet = ?", outletID).Order("sp_created DESC").Limit(100).Find(&list).Error
	return list, err
}

func isDuplicateKey(err error) bool {
	if err == nil {
		return false
	}
	if errors.Is(err, gorm.ErrDuplicatedKey) {
		return true
	}
	msg := strings.ToLower(err.Error())
	return strings.Contains(msg, "duplicate") || strings.Contains(msg, "unique constraint")
}

// OwnsOutlet memastikan outlet milik owner tersebut.
func (s *SubscriptionService) OwnsOutlet(ownerUserID uint, outletID string) bool {
	var count int64
	s.db.Model(&model.Outlet{}).Where("ot_id = ? AND ot_user = ?", outletID, ownerUserID).Count(&count)
	return count > 0
}
