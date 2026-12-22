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

// v3: price list 2026-12-22 — harga langsung, harga coret dan label untuk
// semua paket; Pro 12+6 dan 24+12, Pro 18 bulan tidak dijual lagi. Berjalan
// sekali; perubahan harga dari admin-web sesudahnya tidak ditimpa.
const planProductsV3Migration = "20261222_plan_products_v3_prices"
const planProductsV3Checksum = "sha256:plan-products-pricelist-2026-12-22-v3"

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
// di App Store Connect dan di-import ke RevenueCat).
// ID memakai durasi dasar; bonus bulan disimpan terpisah supaya promo bisa
// diubah tanpa membuat produk store baru.
//
// Harga (price list 2026-12-22): PriceIDR dipakai Duitku / transfer manual;
// CompareIDR = harga 1 bulan paket x total bulan (harga coret).
func DefaultPlanProducts() []model.PlanProduct {
	type dur struct {
		months, bonus int
		price         int64
		badge         string
	}
	const rec, best = model.ProductBadgeRecommended, model.ProductBadgeBestSeller
	catalog := []struct {
		plan, slug string
		monthly    int64 // harga 1 bulan, dasar harga coret
		durs       []dur
	}{
		{model.PlanBasic, "basic", 78_000, []dur{
			{9, 0, 678_000, ""},
			{12, 1, 798_000, best},
			{18, 2, 1_398_000, rec},
			{24, 3, 1_596_000, ""},
		}},
		{model.PlanBusiness, "business", 118_000, []dur{
			{6, 0, 708_000, ""},
			{9, 0, 989_000, ""},
			{12, 2, 1_279_000, best},
			{18, 2, 1_949_000, rec},
			{24, 4, 2_558_000, ""},
		}},
		{model.PlanPro, "pro", 168_000, []dur{
			{1, 0, 168_000, ""},
			{6, 0, 1_008_000, ""},
			{9, 0, 1_488_000, ""},
			{12, 6, 1_688_000, best},
			{24, 12, 3_368_000, rec},
		}},
	}
	var out []model.PlanProduct
	for _, c := range catalog {
		for _, d := range c.durs {
			compare := c.monthly * int64(d.months+d.bonus)
			if compare <= d.price {
				compare = 0
			}
			out = append(out, model.PlanProduct{
				ProductID:      fmt.Sprintf("id.piposmart.pro.%s_%dm", c.slug, d.months),
				PlanCode:       c.plan,
				DurationMonths: d.months,
				BonusMonths:    d.bonus,
				PriceIDR:       d.price,
				CompareIDR:     compare,
				Badge:          d.badge,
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

func seedPlanProductsV3(tx *gorm.DB) (migrationResult, error) {
	products := DefaultPlanProducts()
	res := tx.Clauses(clause.OnConflict{
		DoUpdates: clause.AssignmentColumns([]string{
			"pp_plan", "pp_duration_months", "pp_bonus_months",
			"pp_price_idr", "pp_compare_price_idr", "pp_badge", "pp_is_active",
		}),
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
