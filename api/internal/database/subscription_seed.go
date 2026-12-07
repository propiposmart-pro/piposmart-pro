package database

import (
	"encoding/json"
	"fmt"

	"piposmart/internal/model"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const subscriptionPlanSeedMigration = "20261130_subscription_plans_v1"
const subscriptionPlanSeedChecksum = "sha256:subscription-plans-basic-business-pro-v1"

// v2: katalog sesuai price list (Basic 9-24, Business 6-24, Pro 1-24 bulan)
// + bonus bulan. Produk v1 yang tidak lagi dijual dinonaktifkan. Upsert supaya DB yang
// sudah menjalankan v1 ikut mendapat produk & bonus baru.
const planProductsV2Migration = "20261203_plan_products_v2_durations"
const planProductsV2Checksum = "sha256:plan-products-pricelist-2026-12-bonus-v2"

// Feature link mengikuti argumen middleware.RequireAddon di route/v1.
var (
	businessFeatures = []string{
		"INVENTORY",
		"ATTENDANCE",
		"REPORT_DEPOSIT",
		"REPORT_DEBT",
		"REPORT_CUSTOMER_GROWTH",
		"REPORT_SERVICE_SUMMARY",
	}
	proOnlyFeatures = []string{
		"PAYROLL",
		"REPORT_PROFIT_LOSS",
		"KARYAWAN_PERFORMANCE",
	}
)

// DefaultPlans adalah tier awal. Setelah seed, ubah lewat tabel pp_plans.
func DefaultPlans() []model.Plan {
	mustJSON := func(v []string) json.RawMessage {
		b, _ := json.Marshal(v)
		return b
	}
	pro := append(append([]string{}, businessFeatures...), proOnlyFeatures...)
	return []model.Plan{
		{Code: model.PlanBasic, Nama: "Basic", Urutan: 1, IsActive: true, MaxPegawai: 2,
			Deskripsi: "Transaksi tanpa batas, laporan dasar, maksimal 2 pegawai.",
			Features:  mustJSON([]string{})},
		{Code: model.PlanBusiness, Nama: "Business", Urutan: 2, IsActive: true, MaxPegawai: 10,
			Deskripsi: "Semua fitur Basic + inventory, absensi, laporan deposit, hutang, pelanggan & layanan. Maksimal 10 pegawai.",
			Features:  mustJSON(businessFeatures)},
		{Code: model.PlanPro, Nama: "Pro", Urutan: 3, IsActive: true, MaxPegawai: 0,
			Deskripsi: "Semua fitur termasuk payroll, laba-rugi dan performa karyawan. Pegawai tanpa batas.",
			Features:  mustJSON(pro)},
	}
}

// DefaultPlanProducts: product id store (harus sama dengan yang didaftarkan
// di App Store Connect / Play Console dan di-import ke RevenueCat).
// ID memakai durasi dasar; bonus bulan disimpan terpisah supaya promo bisa
// diubah tanpa membuat produk store baru.
func DefaultPlanProducts() []model.PlanProduct {
	type dur struct{ months, bonus int }
	catalog := []struct {
		plan, slug string
		durs       []dur
	}{
		{model.PlanBasic, "basic", []dur{{9, 0}, {12, 1}, {18, 2}, {24, 3}}},
		{model.PlanBusiness, "business", []dur{{6, 0}, {9, 0}, {12, 2}, {18, 2}, {24, 4}}},
		{model.PlanPro, "pro", []dur{{1, 0}, {6, 0}, {9, 0}, {12, 2}, {18, 4}, {24, 6}}},
	}
	var out []model.PlanProduct
	for _, c := range catalog {
		for _, d := range c.durs {
			out = append(out, model.PlanProduct{
				ProductID:      fmt.Sprintf("id.piposmart.pro.%s_%dm", c.slug, d.months),
				PlanCode:       c.plan,
				DurationMonths: d.months,
				BonusMonths:    d.bonus,
				IsActive:       true,
			})
		}
	}
	return out
}

func seedSubscriptionPlans(tx *gorm.DB) (migrationResult, error) {
	plans := DefaultPlans()
	res := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&plans)
	if res.Error != nil {
		return migrationResult{}, res.Error
	}
	products := DefaultPlanProducts()
	res2 := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&products)
	if res2.Error != nil {
		return migrationResult{}, res2.Error
	}
	return migrationResult{RowsAffected: res.RowsAffected + res2.RowsAffected}, nil
}

func seedPlanProductsV2(tx *gorm.DB) (migrationResult, error) {
	products := DefaultPlanProducts()
	res := tx.Clauses(clause.OnConflict{
		DoUpdates: clause.AssignmentColumns([]string{"pp_plan", "pp_duration_months", "pp_bonus_months"}),
	}).Create(&products)
	if res.Error != nil {
		return migrationResult{}, res.Error
	}
	ids := make([]string, 0, len(products))
	for _, p := range products {
		ids = append(ids, p.ProductID)
	}
	res2 := tx.Model(&model.PlanProduct{}).Where("pp_product_id NOT IN ?", ids).Update("pp_is_active", false)
	if res2.Error != nil {
		return migrationResult{}, res2.Error
	}
	return migrationResult{RowsAffected: res.RowsAffected + res2.RowsAffected}, nil
}
