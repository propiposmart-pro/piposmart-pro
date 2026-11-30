package catalog

import (
	"piposmart/internal/model"
	"encoding/json"
	"errors"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type Config struct {
	Mode       string              `json:"mode"`
	PackageIDs []uint              `json:"package_ids"`
	Packages   []model.KoinPackage `json:"packages,omitempty"`
}

func Owner(db *gorm.DB, outlet string, actor string, actorType string) (uint, error) {
	if outlet != "" {
		var o model.Outlet
		if err := db.Where("ot_id = ?", outlet).First(&o).Error; err != nil {
			return 0, err
		}
		// Resolve employee sessions through their outlet, never through employee ID.
		return o.UserID, nil
	}
	if actorType != "owner" && actorType != "user" {
		return 0, errors.New("owner context required")
	}
	var u model.User
	if err := db.Where("usr_id = ?", actor).First(&u).Error; err != nil {
		return 0, err
	}
	return u.ID, nil
}

func Read(db *gorm.DB, owner uint) (Config, error) {
	c := Config{Mode: "global", PackageIDs: []uint{}}
	var p model.OwnerCoinCatalog
	err := db.First(&p, "owner_id = ?", owner).Error
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return c, err
	}
	if err == nil {
		c.Mode = p.Mode
	}
	if c.Mode == "custom" {
		if err := db.Model(&model.OwnerCoinCatalogPackage{}).Where("owner_id = ?", owner).Order("package_id").Pluck("package_id", &c.PackageIDs).Error; err != nil {
			return c, err
		}
	}
	return c, nil
}

func Visible(db *gorm.DB, owner uint) ([]model.KoinPackage, error) {
	c, err := Read(db, owner)
	if err != nil {
		return nil, err
	}
	rows := []model.KoinPackage{}
	q := db.Where("pk_status = ?", true)
	if c.Mode == "custom" {
		if len(c.PackageIDs) == 0 {
			return rows, nil
		}
		q = q.Where("id IN ?", c.PackageIDs)
	}
	err = q.Order("pk_jumlah").Find(&rows).Error
	return rows, err
}

func Save(db *gorm.DB, owner uint, actor string, c Config) error {
	if c.Mode != "global" && c.Mode != "custom" {
		return errors.New("mode katalog tidak valid")
	}
	return db.Transaction(func(tx *gorm.DB) error {
		var u model.User
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).First(&u, "usr_id = ?", owner).Error; err != nil {
			return err
		}
		before, err := Read(tx, owner)
		if err != nil {
			return err
		}
		ids := []uint{}
		seen := map[uint]bool{}
		if c.Mode == "custom" {
			for _, id := range c.PackageIDs {
				if !seen[id] {
					seen[id] = true
					ids = append(ids, id)
				}
			}
		}
		if len(ids) > 0 {
			var count int64
			if err := tx.Model(&model.KoinPackage{}).Where("id IN ?", ids).Count(&count).Error; err != nil {
				return err
			}
			if count != int64(len(ids)) {
				return errors.New("paket tidak ditemukan")
			}
		}
		if err := tx.Where("owner_id = ?", owner).Delete(&model.OwnerCoinCatalogPackage{}).Error; err != nil {
			return err
		}
		for _, id := range ids {
			if err := tx.Create(&model.OwnerCoinCatalogPackage{OwnerID: owner, PackageID: id}).Error; err != nil {
				return err
			}
		}
		p := model.OwnerCoinCatalog{OwnerID: owner, Mode: c.Mode, UpdatedBy: actor}
		if err := tx.Clauses(clause.OnConflict{UpdateAll: true}).Create(&p).Error; err != nil {
			return err
		}
		c.PackageIDs = ids
		c.Packages = nil
		b, _ := json.Marshal(before)
		a, _ := json.Marshal(c)
		return tx.Create(&model.OwnerCoinCatalogAudit{OwnerID: owner, ActorID: actor, Before: string(b), After: string(a)}).Error
	})
}

func CheckPurchase(db *gorm.DB, outlet string, amount int, voucher *string) error {
	owner, err := Owner(db, outlet, "", "")
	if err != nil {
		return err
	}
	c, err := Read(db, owner)
	if err != nil {
		return err
	}
	if c.Mode == "global" {
		return nil
	}
	if voucher != nil && *voucher != "" {
		return errors.New("voucher tidak tersedia untuk katalog khusus akun ini")
	}
	packages, err := Visible(db, owner)
	if err != nil {
		return err
	}
	for _, p := range packages {
		if p.JumlahKoin == amount {
			return nil
		}
	}
	return errors.New("paket koin tidak tersedia untuk akun ini; muat ulang katalog")
}
