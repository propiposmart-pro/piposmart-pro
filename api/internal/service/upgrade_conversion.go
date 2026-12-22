package service

import (
	"errors"
	"math"
	"time"

	"piposmart/internal/model"

	"gorm.io/gorm"
)

// Urutan tier untuk membedakan upgrade dan downgrade.
var planRank = map[string]int{
	model.PlanBasic:    1,
	model.PlanBusiness: 2,
	model.PlanPro:      3,
}

// ErrDowngradeNotAllowed: paket lebih rendah baru bisa dibeli setelah paket
// sekarang habis.
var ErrDowngradeNotAllowed = errors.New("paket lebih rendah baru bisa dibeli setelah paket sekarang habis")

// UpgradeQuote: hasil konversi sisa paket lama saat pindah ke paket lain.
//
//	Hari tambahan = Σ (sisa hari × tarif harian lama) ÷ tarif harian baru
//
// Tarif harian = harga produk ÷ total hari produk itu (termasuk bonus).
// Masa aktif dari admin/trial tidak dihitung karena tidak dibayar.
type UpgradeQuote struct {
	FromPlan      string `json:"from_plan,omitempty"`
	ToPlan        string `json:"to_plan"`
	RemainingDays int    `json:"remaining_days"`
	ExtraDays     int    `json:"extra_days"`
	Downgrade     bool   `json:"downgrade"`
}

// productDays: jumlah hari nominal satu pembelian produk mulai dari start.
func productDays(start time.Time, months int) float64 {
	return start.AddDate(0, months, 0).Sub(start).Hours() / 24
}

// UpgradeQuote menghitung pratinjau konversi untuk pembelian productID.
func (s *SubscriptionService) UpgradeQuote(outletID, productID string) (UpgradeQuote, error) {
	var outlet model.Outlet
	if err := s.db.Select("ot_id, ot_plan, ot_plan_expires_at").
		Where("ot_id = ?", outletID).First(&outlet).Error; err != nil {
		return UpgradeQuote{}, errors.New("outlet tidak ditemukan")
	}
	var product model.PlanProduct
	if err := s.db.Where("pp_product_id = ?", productID).First(&product).Error; err != nil {
		return UpgradeQuote{}, errors.New("produk langganan tidak dikenal")
	}
	return s.upgradeQuoteTx(s.db, outlet, product.PlanCode, product.ProductID, s.now())
}

func (s *SubscriptionService) upgradeQuoteTx(db *gorm.DB, outlet model.Outlet, toPlan, productID string, now time.Time) (UpgradeQuote, error) {
	q := UpgradeQuote{ToPlan: toPlan}
	if outlet.PlanCode == nil || outlet.PlanExpiresAt == nil || !outlet.PlanExpiresAt.After(now) ||
		*outlet.PlanCode == toPlan {
		return q, nil
	}
	q.FromPlan = *outlet.PlanCode
	q.RemainingDays = int(math.Ceil(outlet.PlanExpiresAt.Sub(now).Hours() / 24))
	if planRank[toPlan] < planRank[q.FromPlan] {
		q.Downgrade = true
		return q, nil
	}

	// Tarif harian paket baru. Pembelian tanpa produk (admin) memakai produk
	// 12 bulan paket itu sebagai acuan.
	newProduct, ok := s.rateProduct(db, toPlan, productID)
	if !ok || newProduct.PriceIDR <= 0 {
		return q, nil
	}
	newRate := float64(newProduct.PriceIDR) / productDays(now, newProduct.TotalMonths())

	var periods []model.SubscriptionPurchase
	if err := db.Where("sp_outlet = ? AND sp_plan = ? AND sp_period_end > ? AND sp_period_end <= ?",
		outlet.ID, q.FromPlan, now, outlet.PlanExpiresAt.Add(time.Minute)).
		Find(&periods).Error; err != nil {
		return q, err
	}
	value := 0.0
	products := map[string]model.PlanProduct{}
	for _, p := range periods {
		if p.ProductID == "" {
			continue // admin/kompensasi: tidak dibayar, tidak dikonversi
		}
		pr, seen := products[p.ProductID]
		if !seen {
			if err := db.Where("pp_product_id = ?", p.ProductID).First(&pr).Error; err != nil {
				pr = model.PlanProduct{}
			}
			products[p.ProductID] = pr
		}
		if pr.PriceIDR <= 0 || pr.TotalMonths() <= 0 {
			continue
		}
		from := p.PeriodStart
		if from.Before(now) {
			from = now
		}
		remaining := p.PeriodEnd.Sub(from).Hours() / 24
		if remaining <= 0 {
			continue
		}
		rate := float64(pr.PriceIDR) / productDays(p.PeriodStart, pr.TotalMonths())
		value += remaining * rate
	}
	q.ExtraDays = int(math.Floor(value / newRate))
	return q, nil
}

func (s *SubscriptionService) rateProduct(db *gorm.DB, plan, productID string) (model.PlanProduct, bool) {
	var pr model.PlanProduct
	if productID != "" && db.Where("pp_product_id = ?", productID).First(&pr).Error == nil {
		return pr, true
	}
	if db.Where("pp_plan = ? AND pp_duration_months = ? AND pp_price_idr > 0", plan, 12).
		First(&pr).Error == nil {
		return pr, true
	}
	return pr, false
}
