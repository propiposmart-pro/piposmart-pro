package database

import (
	"encoding/json"

	"piposmart/internal/model"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const subscriptionPlanSeedMigration = "20261130_subscription_plans_v1"
const subscriptionPlanSeedChecksum = "sha256:subscription-plans-basic-business-pro-v1"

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
func DefaultPlanProducts() []model.PlanProduct {
	return []model.PlanProduct{
		{ProductID: "id.piposmart.pro.basic_1m", PlanCode: model.PlanBasic, DurationMonths: 1, IsActive: true},
		{ProductID: "id.piposmart.pro.basic_12m", PlanCode: model.PlanBasic, DurationMonths: 12, IsActive: true},
		{ProductID: "id.piposmart.pro.business_1m", PlanCode: model.PlanBusiness, DurationMonths: 1, IsActive: true},
		{ProductID: "id.piposmart.pro.business_12m", PlanCode: model.PlanBusiness, DurationMonths: 12, IsActive: true},
		{ProductID: "id.piposmart.pro.pro_1m", PlanCode: model.PlanPro, DurationMonths: 1, IsActive: true},
		{ProductID: "id.piposmart.pro.pro_12m", PlanCode: model.PlanPro, DurationMonths: 12, IsActive: true},
	}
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
