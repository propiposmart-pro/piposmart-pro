package service

import (
	"errors"
	"fmt"
	"math"
	"strings"
	"time"

	"piposmart/internal/model"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// Upgrade sisa masa aktif: paket naik sekarang, tanggal habis tetap, owner
// hanya membayar selisih nilai sisa harinya.
//
//	Biaya = Σ sisa hari × (tarif harian paket baru − tarif harian paket lama)
//
// Tarif lama dari produk yang dibeli; tarif baru dari produk paket tujuan
// dengan durasi dasar setara (atau terdekat di bawahnya). Masa aktif dari
// admin/trial memakai produk 12 bulan paket lama sebagai acuan.

// minRemainderDays: sisa hari minimal agar upgrade sisa masa aktif ditawarkan
// (order transfer bisa diverifikasi sampai 24 jam kemudian).
const minRemainderDays = 3

var (
	ErrNothingToUpgrade = errors.New("tidak ada sisa masa aktif yang bisa di-upgrade")
	ErrUpgradeChanged   = errors.New("paket outlet sudah berubah, buat ulang order upgrade")
)

type RemainderQuote struct {
	Available     bool       `json:"available"`
	FromPlan      string     `json:"from_plan,omitempty"`
	ToPlan        string     `json:"to_plan"`
	RemainingDays int        `json:"remaining_days"`
	Amount        int64      `json:"amount"`
	ExpiresAt     *time.Time `json:"expires_at,omitempty"`
	ProductID     string     `json:"product_id,omitempty"`
}

// RemainderUpgradeQuote menghitung biaya upgrade sisa masa aktif ke toPlan.
func (s *SubscriptionService) RemainderUpgradeQuote(outletID, toPlan string) RemainderQuote {
	var outlet model.Outlet
	if err := s.db.Select("ot_id, ot_plan, ot_plan_expires_at").
		Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return RemainderQuote{ToPlan: toPlan}
	}
	q, _ := s.remainderQuoteTx(s.db, outlet, strings.ToUpper(strings.TrimSpace(toPlan)), s.now())
	return q
}

func (s *SubscriptionService) remainderQuoteTx(db *gorm.DB, outlet model.Outlet, toPlan string, now time.Time) (RemainderQuote, error) {
	q := RemainderQuote{ToPlan: toPlan}
	if outlet.PlanCode == nil || outlet.PlanExpiresAt == nil || !outlet.PlanExpiresAt.After(now) {
		return q, ErrNothingToUpgrade
	}
	q.FromPlan = *outlet.PlanCode
	if planRank[toPlan] <= planRank[q.FromPlan] {
		return q, ErrNothingToUpgrade
	}
	q.RemainingDays = int(math.Ceil(outlet.PlanExpiresAt.Sub(now).Hours() / 24))
	if q.RemainingDays < minRemainderDays {
		return q, ErrNothingToUpgrade
	}

	var periods []model.SubscriptionPurchase
	if err := db.Where("sp_outlet = ? AND sp_plan = ? AND sp_period_end > ? AND sp_period_end <= ?",
		outlet.ID, q.FromPlan, now, outlet.PlanExpiresAt.Add(time.Minute)).
		Order("sp_period_end ASC").Find(&periods).Error; err != nil {
		return q, err
	}
	products := map[string]model.PlanProduct{}
	load := func(id string) model.PlanProduct {
		if pr, ok := products[id]; ok {
			return pr
		}
		var pr model.PlanProduct
		_ = db.Where("pp_product_id = ?", id).First(&pr).Error
		products[id] = pr
		return pr
	}

	cost := 0.0
	covered := 0.0
	for _, p := range periods {
		from := p.PeriodStart
		if from.Before(now) {
			from = now
		}
		days := p.PeriodEnd.Sub(from).Hours() / 24
		if days <= 0 {
			continue
		}
		var old model.PlanProduct
		if p.ProductID != "" {
			old = load(p.ProductID)
		}
		if old.PriceIDR <= 0 || old.TotalMonths() <= 0 {
			var ok bool
			if old, ok = s.rateProduct(db, q.FromPlan, ""); !ok {
				continue
			}
		}
		target, ok := s.equivalentProduct(db, toPlan, old.DurationMonths)
		if !ok {
			return q, errors.New("harga paket tujuan belum tersedia")
		}
		oldRate := float64(old.PriceIDR) / productDays(p.PeriodStart, old.TotalMonths())
		newRate := float64(target.PriceIDR) / productDays(now, target.TotalMonths())
		if newRate > oldRate {
			cost += days * (newRate - oldRate)
		}
		covered += days
		q.ProductID = target.ProductID
	}
	// Sisa hari tanpa catatan pembelian (data lama) dihitung dari produk
	// 12 bulan kedua paket.
	if gap := outlet.PlanExpiresAt.Sub(now).Hours()/24 - covered; gap > 0.5 {
		old, okOld := s.rateProduct(db, q.FromPlan, "")
		target, okNew := s.equivalentProduct(db, toPlan, 12)
		if !okOld || !okNew {
			return q, errors.New("harga paket belum tersedia")
		}
		oldRate := float64(old.PriceIDR) / productDays(now, old.TotalMonths())
		newRate := float64(target.PriceIDR) / productDays(now, target.TotalMonths())
		if newRate > oldRate {
			cost += gap * (newRate - oldRate)
		}
		if q.ProductID == "" {
			q.ProductID = target.ProductID
		}
	}
	q.Amount = int64(math.Ceil(cost/1000)) * 1000
	if q.Amount < 1000 {
		q.Amount = 1000
	}
	exp := *outlet.PlanExpiresAt
	q.ExpiresAt = &exp
	q.Available = true
	return q, nil
}

// equivalentProduct: produk aktif berharga di plan dengan durasi dasar sama,
// atau terdekat di bawahnya; jika tidak ada, terdekat di atasnya.
func (s *SubscriptionService) equivalentProduct(db *gorm.DB, plan string, months int) (model.PlanProduct, bool) {
	var pr model.PlanProduct
	base := db.Where("pp_plan = ? AND pp_is_active = ? AND pp_price_idr > 0", plan, true)
	if base.Session(&gorm.Session{}).Where("pp_duration_months <= ?", months).
		Order("pp_duration_months DESC").First(&pr).Error == nil {
		return pr, true
	}
	if base.Session(&gorm.Session{}).Order("pp_duration_months ASC").First(&pr).Error == nil {
		return pr, true
	}
	return pr, false
}

// applyRemainderUpgradeTx menaikkan paket outlet sampai tanggal habis yang
// sama dan mencatatnya di ledger. Idempoten per transactionID.
func (s *SubscriptionService) applyRemainderUpgradeTx(tx *gorm.DB, outletID, toPlan, productID string, p *model.SubscriptionPurchase) error {
	var exists int64
	tx.Model(&model.SubscriptionPurchase{}).Where("sp_transaction_id = ?", p.TransactionID).Count(&exists)
	if exists > 0 {
		return errPurchaseRecorded
	}
	var outlet model.Outlet
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
		Select("ot_id, ot_plan, ot_plan_expires_at").
		Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return errors.New("outlet tidak ditemukan")
	}
	now := s.now()
	if outlet.PlanCode == nil || outlet.PlanExpiresAt == nil || !outlet.PlanExpiresAt.After(now) ||
		planRank[toPlan] <= planRank[*outlet.PlanCode] {
		return ErrUpgradeChanged
	}
	p.OutletID = outletID
	p.PlanCode = toPlan
	p.ProductID = productID
	p.DurationMonths = 0
	p.PeriodStart = now
	p.PeriodEnd = *outlet.PlanExpiresAt
	if err := tx.Create(p).Error; err != nil {
		return err
	}
	return tx.Model(&model.Outlet{}).Where("ot_id = ?", outletID).
		Update("ot_plan", toPlan).Error
}

var errPurchaseRecorded = errors.New("upgrade sudah tercatat")

// upgradeOrder menyiapkan order Duitku/transfer untuk upgrade sisa masa aktif.
func (s *SubscriptionService) upgradeOrder(in CreatePaymentOrderInput, outlet model.Outlet, now time.Time) (model.PaymentOrder, string, error) {
	toPlan := strings.ToUpper(in.ProductID)
	var full model.Outlet
	if err := s.db.Select("ot_id, ot_plan, ot_plan_expires_at").
		Where("ot_id = ?", outlet.ID).First(&full).Error; err != nil {
		return model.PaymentOrder{}, "", errors.New("outlet tidak ditemukan")
	}
	q, err := s.remainderQuoteTx(s.db, full, toPlan, now)
	if err != nil {
		return model.PaymentOrder{}, "", err
	}
	if in.Method == model.PaymentMethodDuitku && q.Amount < 10000 {
		return model.PaymentOrder{}, "", errors.New("nominal upgrade di bawah minimum pembayaran online, bayar dengan saldo atau transfer")
	}
	plan, err := s.loadPlan(s.db, toPlan)
	if err != nil || !plan.IsActive {
		return model.PaymentOrder{}, "", errors.New("paket tidak tersedia")
	}
	order := model.PaymentOrder{
		ID:          newPaymentOrderID(now),
		Kind:        model.PaymentKindUpgrade,
		OutletID:    outlet.ID,
		OwnerUserID: in.OwnerUserID,
		ProductID:   q.ProductID,
		PlanCode:    toPlan,
		BaseAmount:  q.Amount,
		Amount:      q.Amount,
	}
	return order, fmt.Sprintf("Upgrade ke %s (%d hari)", plan.Nama, q.RemainingDays), nil
}

// PayUpgradeWithWallet: upgrade sisa masa aktif dibayar dari saldo owner.
func (s *SubscriptionService) PayUpgradeWithWallet(owner uint, outletID, toPlan, actor string) (ClaimPurchaseResult, error) {
	toPlan = strings.ToUpper(strings.TrimSpace(toPlan))
	if !s.OwnsOutlet(owner, outletID) {
		return ClaimPurchaseResult{}, errors.New("outlet tidak ditemukan atau bukan milik akun ini")
	}
	plan, err := s.loadPlan(s.db, toPlan)
	if err != nil || !plan.IsActive {
		return ClaimPurchaseResult{}, errors.New("paket tidak tersedia")
	}
	now := s.now()
	txID := "WALLET-" + newPaymentOrderID(now)
	purchase := model.SubscriptionPurchase{
		TransactionID: txID, OwnerUserID: owner, Store: "WALLET",
		PurchasedAt: now, Actor: actor,
	}
	err = s.db.Transaction(func(tx *gorm.DB) error {
		var outlet model.Outlet
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Select("ot_id, ot_plan, ot_plan_expires_at").
			Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
			return errors.New("outlet tidak ditemukan")
		}
		q, err := s.remainderQuoteTx(tx, outlet, toPlan, now)
		if err != nil {
			return err
		}
		if err := s.walletMutateTx(tx, &model.WalletEntry{
			OwnerUserID: owner, Type: model.WalletEntryPurchase, Amount: -q.Amount,
			Ref: txID, OutletID: outletID, Actor: actor,
			Note: truncateRunes(fmt.Sprintf("Upgrade ke %s (%d hari)", plan.Nama, q.RemainingDays), 255),
		}); err != nil {
			return err
		}
		return s.applyRemainderUpgradeTx(tx, outletID, toPlan, q.ProductID, &purchase)
	})
	if err != nil {
		return ClaimPurchaseResult{}, err
	}
	s.afterGrant(outletID, &purchase)
	acc, err := s.AccessFor(outletID)
	return ClaimPurchaseResult{Access: acc, PeriodStart: purchase.PeriodStart, PeriodEnd: purchase.PeriodEnd}, err
}
