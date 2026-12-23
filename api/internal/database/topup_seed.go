package database

import (
	"piposmart/internal/model"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const topupPackagesMigration = "20261223_topup_packages_v1"
const topupPackagesChecksum = "sha256:topup-packages-2026-12-23-v1"

// DefaultTopupPackages: nominal top up awal. Dipilih agar tiap nominal
// menutup pembelian nyata tanpa sisa besar:
//   - 500rb  : Basic 1 cabang 6–9 bln / Pro 1 bln
//   - 1jt    : Basic 12+1 (798rb) atau Business 6–9 bln
//   - 2jt    : Business 12+2 (1,279jt) / Pro 12+6 (1,688jt)
//   - 5jt    : 3–4 cabang Business 12+2
//   - 10jt   : 6+ cabang, atau Pro 24+12 beberapa cabang
//
// Bonus 0; diatur dari admin-web. Nominal hanya di-seed sekali (perubahan
// admin tidak ditimpa deploy berikutnya).
func DefaultTopupPackages() []model.TopupPackage {
	mk := func(id string, amount int64, sort int) model.TopupPackage {
		return model.TopupPackage{
			ID: id, Amount: amount, IsActive: true, SortOrder: sort,
			IOSProductID: "id.piposmart.pro." + id,
		}
	}
	return []model.TopupPackage{
		mk("topup_500k", 500_000, 1),
		mk("topup_1000k", 1_000_000, 2),
		mk("topup_2000k", 2_000_000, 3),
		mk("topup_5000k", 5_000_000, 4),
		mk("topup_10000k", 10_000_000, 5),
	}
}

func seedTopupPackages(tx *gorm.DB) (migrationResult, error) {
	pkgs := DefaultTopupPackages()
	res := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&pkgs)
	if res.Error != nil {
		return migrationResult{}, res.Error
	}
	return migrationResult{RowsAffected: res.RowsAffected}, nil
}
