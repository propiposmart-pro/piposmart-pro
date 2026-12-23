package service

import (
	"errors"
	"fmt"
	"strings"
	"time"

	"piposmart/internal/model"

	"gorm.io/gorm"
)

// minDurationGrace: berapa lama setelah paket habis aturan durasi minimal
// masih berlaku. Lewat dari itu owner dianggap pelanggan baru.
const minDurationGrace = 30 * 24 * time.Hour

// ErrBelowMinDuration: durasi yang dibeli lebih pendek dari pembelian
// terakhir outlet.
var ErrBelowMinDuration = errors.New("durasi lebih pendek dari langganan terakhir")

// MinDurationRule: durasi minimal (bulan, tanpa bonus) yang boleh dibeli
// outlet, mengikuti pembelian berbayar terakhirnya.
type MinDurationRule struct {
	MinMonths   int        `json:"min_duration_months"`
	FromPlan    string     `json:"from_plan,omitempty"`
	ActiveUntil *time.Time `json:"applies_until,omitempty"`
}

// MinDuration mengembalikan aturan durasi minimal outlet saat ini.
func (s *SubscriptionService) MinDuration(outletID string) MinDurationRule {
	return s.minDurationTx(s.db, outletID, s.now())
}

// minDurationTx: pembelian berbayar terakhir (bukan admin/trial/sandbox)
// yang periodenya belum lewat 30 hari menentukan durasi minimal.
func (s *SubscriptionService) minDurationTx(db *gorm.DB, outletID string, now time.Time) MinDurationRule {
	var purchases []model.SubscriptionPurchase
	if err := db.Where("sp_outlet = ? AND sp_product_id <> '' AND sp_period_end > ?",
		outletID, now.Add(-minDurationGrace)).
		Order("sp_period_end DESC, sp_id DESC").Limit(20).Find(&purchases).Error; err != nil {
		return MinDurationRule{}
	}
	for _, p := range purchases {
		store := strings.ToUpper(p.Store)
		if store == "ADMIN" || store == "TRIAL" || strings.Contains(store, "SANDBOX") {
			continue
		}
		var product model.PlanProduct
		if err := db.Where("pp_product_id = ?", p.ProductID).First(&product).Error; err != nil ||
			product.DurationMonths <= 0 {
			continue
		}
		until := p.PeriodEnd.Add(minDurationGrace)
		return MinDurationRule{MinMonths: product.DurationMonths, FromPlan: p.PlanCode, ActiveUntil: &until}
	}
	return MinDurationRule{}
}

// checkMinDuration menolak produk yang durasinya di bawah aturan outlet.
func (s *SubscriptionService) checkMinDuration(outletID string, product model.PlanProduct) error {
	rule := s.MinDuration(outletID)
	if rule.MinMonths > 0 && product.DurationMonths < rule.MinMonths {
		return fmt.Errorf("%w: pilih minimal %d bulan", ErrBelowMinDuration, rule.MinMonths)
	}
	return nil
}
