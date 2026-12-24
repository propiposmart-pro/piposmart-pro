package service

import (
	"encoding/json"
	"errors"
	"fmt"
	"piposmart/internal/notifier"
	"strings"
	"time"

	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/thirdparty/duitku"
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
	duitku   *duitku.Client
	now      func() time.Time
}

func NewSubscriptionService(db *gorm.DB) *SubscriptionService {
	return &SubscriptionService{db: db, verifier: revenuecat.NewFromEnv(), duitku: duitku.NewFromEnv(), now: time.Now}
}

func NewSubscriptionServiceWith(db *gorm.DB, v PurchaseVerifier, now func() time.Time) *SubscriptionService {
	return &SubscriptionService{db: db, verifier: v, now: now}
}

// WithDuitku mengganti client Duitku (dipakai test end-to-end).
func (s *SubscriptionService) WithDuitku(c *duitku.Client) *SubscriptionService {
	s.duitku = c
	return s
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
	// Saat langganan habis: batas transaksi per hari (0 = tanpa batas) dan
	// jumlah transaksi yang sudah dibuat hari ini (WIB).
	DailyTxLimit int `json:"daily_tx_limit"`
	TxToday      int `json:"tx_today"`
}

// ExpiredDailyTxLimit: transaksi per hari yang masih boleh dibuat outlet
// setelah trial/paket habis.
const ExpiredDailyTxLimit = 3

// ErrDailyTxLimit dikembalikan saat batas transaksi harian tercapai.
var ErrDailyTxLimit = errors.New("batas 3 transaksi per hari tercapai karena masa langganan sudah habis. perpanjang paket untuk transaksi tanpa batas")

var wibZone = func() *time.Location {
	if loc, err := time.LoadLocation("Asia/Jakarta"); err == nil {
		return loc
	}
	return time.FixedZone("WIB", 7*3600)
}()

func startOfDayWIB(t time.Time) time.Time {
	w := t.In(wibZone)
	return time.Date(w.Year(), w.Month(), w.Day(), 0, 0, 0, 0, wibZone)
}

func countTxToday(db *gorm.DB, outletID string, now time.Time) (int, error) {
	var n int64
	err := db.Model(&model.Transaksi{}).
		Where("tr_outlet = ? AND tr_created >= ?", outletID, startOfDayWIB(now)).
		Count(&n).Error
	return int(n), err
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
	if !acc.CanTransact {
		acc.DailyTxLimit = ExpiredDailyTxLimit
		if n, err := countTxToday(db, outlet.ID, now); err == nil {
			acc.TxToday = n
		}
	}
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

// EnsureCanTransact dipakai di dalam transaksi DB pembuatan order. Saat
// langganan habis, outlet masih boleh membuat [ExpiredDailyTxLimit]
// transaksi per hari. Baris outlet dikunci supaya order bersamaan tidak
// melewati batas.
func (s *SubscriptionService) EnsureCanTransact(tx *gorm.DB, outletID string) error {
	if err := tx.Exec("SELECT ot_id FROM ac_outlet WHERE ot_id = ? FOR UPDATE", outletID).Error; err != nil {
		return err
	}
	acc, err := s.accessFor(tx, outletID)
	if err != nil {
		return err
	}
	if acc.DailyTxLimit > 0 && acc.TxToday >= acc.DailyTxLimit {
		return ErrDailyTxLimit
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
	if tx.IsSandbox && !sandboxPurchasesAllowed() {
		return ClaimPurchaseResult{}, errors.New("pembelian sandbox tidak berlaku di server produksi")
	}
	if tx.IsSandbox {
		store += "_SANDBOX"
	}

	purchase := model.SubscriptionPurchase{
		TransactionID:  in.TransactionID,
		OwnerUserID:    in.OwnerUserID,
		ProductID:      in.ProductID,
		DurationMonths: product.TotalMonths(),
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
// Plan sama → diperpanjang dari tanggal habis. Plan beda → mulai sekarang,
// dan sisa paket lama dikonversi jadi hari tambahan (lihat upgradeQuoteTx).
func (s *SubscriptionService) grant(outletID string, p *model.SubscriptionPurchase) error {
	if err := s.db.Transaction(func(tx *gorm.DB) error {
		return s.grantTx(tx, outletID, p)
	}); err != nil {
		return err
	}
	s.afterGrant(outletID, p)
	return nil
}

// grantTx menjalankan grant di dalam transaksi milik pemanggil. Pemanggil
// wajib memanggil afterGrant setelah transaksinya commit.
func (s *SubscriptionService) grantTx(tx *gorm.DB, outletID string, p *model.SubscriptionPurchase) error {
	var outlet model.Outlet
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
		Select("ot_id, ot_plan, ot_plan_expires_at").
		Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return errors.New("outlet tidak ditemukan")
	}
	now := s.now()
	start := now
	extraDays := 0
	if outlet.PlanCode != nil && *outlet.PlanCode == p.PlanCode &&
		outlet.PlanExpiresAt != nil && outlet.PlanExpiresAt.After(now) {
		start = *outlet.PlanExpiresAt
	} else {
		// Plan beda: sisa paket lama dikonversi jadi hari tambahan (upgrade).
		q, err := s.upgradeQuoteTx(tx, outlet, p.PlanCode, p.ProductID, now)
		if err != nil {
			return err
		}
		if !q.Downgrade {
			extraDays = q.ExtraDays
		}
	}
	p.OutletID = outletID
	p.PeriodStart = start
	p.ConvertedDays = extraDays
	p.PeriodEnd = start.AddDate(0, p.DurationMonths, extraDays)

	if err := tx.Create(p).Error; err != nil {
		return err
	}
	return tx.Model(&model.Outlet{}).Where("ot_id = ?", outletID).Updates(map[string]interface{}{
		"ot_plan":            p.PlanCode,
		"ot_plan_expires_at": p.PeriodEnd,
	}).Error
}

// afterGrant: invalidasi cache, notifikasi, dan broadcast setelah commit.
func (s *SubscriptionService) afterGrant(outletID string, p *model.SubscriptionPurchase) {
	database.InvalidateCache(fmt.Sprintf("outlet:profile:%s", outletID))
	database.InvalidateCache("outlet:access:" + outletID)
	s.notifyMembership(outletID, p)
	if utils.AppHub != nil {
		utils.AppHub.BroadcastToOutlet(outletID, map[string]interface{}{"type": "SUBSCRIPTION_UPDATED"})
	}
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
// OutletOwnerID mengembalikan user owner dari sebuah outlet. Dipakai saat
// pegawai (role membership) membeli langganan atas nama owner outlet-nya.
func (s *SubscriptionService) OutletOwnerID(outletID string) (uint, error) {
	var outlet model.Outlet
	if err := s.db.Select("ot_user").Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return 0, err
	}
	return outlet.UserID, nil
}

func (s *SubscriptionService) OwnsOutlet(ownerUserID uint, outletID string) bool {
	var count int64
	s.db.Model(&model.Outlet{}).Where("ot_id = ? AND ot_user = ?", outletID, ownerUserID).Count(&count)
	return count > 0
}

// ===== ADMIN =====

type AdminSubscriberRow struct {
	OutletID      string     `json:"outlet_id"`
	OutletNama    string     `json:"outlet_nama"`
	OwnerID       uint       `json:"owner_id"`
	OwnerNama     string     `json:"owner_nama"`
	OwnerEmail    string     `json:"owner_email"`
	PlanCode      *string    `json:"plan_code"`
	PlanExpiresAt *time.Time `json:"plan_expires_at"`
	TrialExpires  time.Time  `json:"trial_expires_at"`
	Status        string     `json:"status"`
	CreatedAt     time.Time  `json:"created_at"`
}

type AdminSubscriberQuery struct {
	Status string // TRIAL, ACTIVE, EXPIRED, EXPIRING (aktif <= 7 hari)
	Plan   string
	Search string
	Page   int
	Limit  int
}

// AdminListSubscribers: daftar outlet beserta status membership.
func (s *SubscriptionService) AdminListSubscribers(q AdminSubscriberQuery) ([]AdminSubscriberRow, int64, error) {
	if q.Page < 1 {
		q.Page = 1
	}
	if q.Limit < 1 || q.Limit > 100 {
		q.Limit = 20
	}
	now := s.now()
	active := "(o.ot_plan IS NOT NULL AND o.ot_plan_expires_at > ?)"
	trial := "(NOT " + active + " AND o.ot_trial_at > ?)"

	base := s.db.Table("ac_outlet o").
		Joins("LEFT JOIN ac_user u ON u.usr_id = o.ot_user").
		Where("o.ot_status = 1")
	switch strings.ToUpper(q.Status) {
	case model.SubscriptionStatusActive:
		base = base.Where(active, now)
	case "EXPIRING":
		base = base.Where(active, now).Where("o.ot_plan_expires_at <= ?", now.AddDate(0, 0, 7))
	case model.SubscriptionStatusTrial:
		base = base.Where(trial, now, now)
	case model.SubscriptionStatusExpired:
		base = base.Where("NOT "+active+" AND o.ot_trial_at <= ?", now, now)
	}
	if q.Plan != "" {
		base = base.Where("o.ot_plan = ?", strings.ToUpper(q.Plan))
	}
	if s := strings.TrimSpace(q.Search); s != "" {
		like := "%" + s + "%"
		base = base.Where("(o.ot_id LIKE ? OR o.ot_nama LIKE ? OR u.usr_nama LIKE ? OR u.usr_email LIKE ?)", like, like, like, like)
	}

	var total int64
	if err := base.Session(&gorm.Session{}).Count(&total).Error; err != nil {
		return nil, 0, err
	}
	var rows []AdminSubscriberRow
	err := base.Select(`o.ot_id AS outlet_id, o.ot_nama AS outlet_nama, o.ot_user AS owner_id,
			u.usr_nama AS owner_nama, u.usr_email AS owner_email, o.ot_plan AS plan_code,
			o.ot_plan_expires_at AS plan_expires_at, o.ot_trial_at AS trial_expires,
			o.ot_created AS created_at`).
		Order("o.ot_created DESC").
		Offset((q.Page - 1) * q.Limit).Limit(q.Limit).
		Scan(&rows).Error
	for i := range rows {
		r := &rows[i]
		switch {
		case r.PlanCode != nil && r.PlanExpiresAt != nil && r.PlanExpiresAt.After(now):
			r.Status = model.SubscriptionStatusActive
		case r.TrialExpires.After(now):
			r.Status = model.SubscriptionStatusTrial
		default:
			r.Status = model.SubscriptionStatusExpired
		}
	}
	return rows, total, err
}

// AdminPlans: semua plan (termasuk nonaktif) beserta produknya.
func (s *SubscriptionService) AdminPlans() ([]model.Plan, error) {
	var plans []model.Plan
	err := s.db.Preload("Products").Order("pl_urutan ASC").Find(&plans).Error
	return plans, err
}

type AdminPlanUpdate struct {
	Nama       string   `json:"nama"`
	Deskripsi  string   `json:"deskripsi"`
	Features   []string `json:"features"`
	MaxPegawai int      `json:"max_pegawai"`
	IsActive   bool     `json:"is_active"`
}

func (s *SubscriptionService) AdminUpdatePlan(code string, in AdminPlanUpdate) (model.Plan, error) {
	if strings.TrimSpace(in.Nama) == "" {
		return model.Plan{}, errors.New("nama paket wajib diisi")
	}
	if in.MaxPegawai < 0 {
		return model.Plan{}, errors.New("maksimal pegawai tidak boleh negatif")
	}
	if in.Features == nil {
		in.Features = []string{}
	}
	feat, _ := json.Marshal(in.Features)
	res := s.db.Model(&model.Plan{}).Where("pl_code = ?", code).Updates(map[string]interface{}{
		"pl_nama":        strings.TrimSpace(in.Nama),
		"pl_deskripsi":   in.Deskripsi,
		"pl_features":    string(feat),
		"pl_max_pegawai": in.MaxPegawai,
		"pl_is_active":   in.IsActive,
	})
	if res.Error != nil {
		return model.Plan{}, res.Error
	}
	if res.RowsAffected == 0 {
		if _, err := s.loadPlan(s.db, code); err != nil {
			return model.Plan{}, errors.New("paket tidak ditemukan")
		}
	}
	var p model.Plan
	err := s.db.Preload("Products").Where("pl_code = ?", code).First(&p).Error
	return p, err
}

func (s *SubscriptionService) AdminSetProductActive(productID string, active bool) error {
	return s.AdminUpdateProduct(productID, ProductUpdate{IsActive: &active})
}

// ProductUpdate: field nil tidak diubah.
type ProductUpdate struct {
	IsActive   *bool   `json:"is_active"`
	PriceIDR   *int64  `json:"price_idr"`
	CompareIDR *int64  `json:"compare_price_idr"`
	Badge      *string `json:"badge"`
}

// AdminUpdateProduct mengubah status aktif, harga langsung, harga coret
// dan/atau label produk.
func (s *SubscriptionService) AdminUpdateProduct(productID string, u ProductUpdate) error {
	updates := map[string]interface{}{}
	if u.IsActive != nil {
		updates["pp_is_active"] = *u.IsActive
	}
	for col, v := range map[string]*int64{"pp_price_idr": u.PriceIDR, "pp_compare_price_idr": u.CompareIDR} {
		if v == nil {
			continue
		}
		if *v < 0 || *v > 100_000_000 {
			return errors.New("harga tidak valid")
		}
		updates[col] = *v
	}
	if u.Badge != nil {
		switch *u.Badge {
		case "", model.ProductBadgeRecommended, model.ProductBadgeBestSeller:
			updates["pp_badge"] = *u.Badge
		default:
			return errors.New("label tidak valid")
		}
	}
	if len(updates) == 0 {
		return nil
	}
	var n int64
	s.db.Model(&model.PlanProduct{}).Where("pp_product_id = ?", productID).Count(&n)
	if n == 0 {
		return errors.New("produk tidak ditemukan")
	}
	return s.db.Model(&model.PlanProduct{}).Where("pp_product_id = ?", productID).Updates(updates).Error
}

// notifyMembership mengirim notifikasi kategori MEMBERSHIP (tab Langganan
// di app) ke owner. Gagal kirim tidak membatalkan pembelian.
func (s *SubscriptionService) notifyMembership(outletID string, p *model.SubscriptionPurchase) {
	defer func() { _ = recover() }()
	var outlet model.Outlet
	if err := s.db.Select("ot_id, ot_user").Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return
	}
	planName := p.PlanCode
	var plan model.Plan
	if err := s.db.Select("pl_code, pl_nama").Where("pl_code = ?", p.PlanCode).First(&plan).Error; err == nil && plan.Nama != "" {
		planName = plan.Nama
	}
	until := p.PeriodEnd.Format("02-01-2006")
	title := "Membership"
	msg := fmt.Sprintf("Pembelian membership Paket %s %d bulan sukses. Aktif sampai %s.", planName, p.DurationMonths, until)
	if p.Store == "ADMIN" {
		msg = fmt.Sprintf("Membership Paket %s %d bulan telah ditambahkan. Aktif sampai %s.", planName, p.DurationMonths, until)
	}
	if p.DurationMonths == 0 {
		msg = fmt.Sprintf("Upgrade ke Paket %s berhasil. Aktif sampai %s.", planName, until)
	}
	_ = notifier.CreateOwnerNotification(s.db, outlet, "MEMBERSHIP", title, msg, map[string]interface{}{
		"action": "membership",
	})
}
