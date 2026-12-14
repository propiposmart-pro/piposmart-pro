package service

import (
	"fmt"
	"strings"

	"piposmart/internal/model"

	"github.com/google/uuid"
	"gorm.io/gorm"
)

var defaultInventoryUnits = []string{"pcs", "pack", "box", "roll", "kg", "gram", "liter", "ml", "botol", "lembar"}

// ListUnits: satuan aktif outlet. Outlet baru diisi satuan bawaan sekali,
// ditambah satuan yang sudah dipakai barangnya.
func (s *InventoryService) ListUnits(outletID string) ([]model.InventoryUnit, error) {
	var total int64
	if err := s.db.Model(&model.InventoryUnit{}).Where("iu_outlet = ?", outletID).Count(&total).Error; err != nil {
		return nil, err
	}
	if total == 0 {
		names := append([]string{}, defaultInventoryUnits...)
		var used []string
		s.db.Model(&model.InventoryItem{}).Where("ii_outlet = ? AND ii_status = 1", outletID).
			Distinct().Pluck("ii_unit", &used)
		seen := map[string]bool{}
		for _, n := range names {
			seen[strings.ToLower(n)] = true
		}
		for _, u := range used {
			u = strings.TrimSpace(u)
			if u != "" && !seen[strings.ToLower(u)] {
				seen[strings.ToLower(u)] = true
				names = append(names, u)
			}
		}
		rows := make([]model.InventoryUnit, 0, len(names))
		for _, n := range names {
			rows = append(rows, model.InventoryUnit{ID: "IU." + uuid.NewString(), OutletID: outletID, Name: n, Status: 1})
		}
		if err := s.db.Create(&rows).Error; err != nil {
			return nil, err
		}
	}
	var results []model.InventoryUnit
	return results, s.db.Where("iu_outlet = ? AND iu_status = 1", outletID).Order("iu_created, iu_name").Find(&results).Error
}

func (s *InventoryService) unitExists(outletID, name, exceptID string) bool {
	var n int64
	q := s.db.Model(&model.InventoryUnit{}).Where("iu_outlet = ? AND LOWER(iu_name) = LOWER(?) AND iu_status = 1", outletID, name)
	if exceptID != "" {
		q = q.Where("iu_id <> ?", exceptID)
	}
	q.Count(&n)
	return n > 0
}

func cleanUnitName(name string) (string, error) {
	name = strings.TrimSpace(name)
	if name == "" {
		return "", fmt.Errorf("nama satuan wajib diisi")
	}
	if len([]rune(name)) > 20 {
		return "", fmt.Errorf("nama satuan maksimal 20 karakter")
	}
	return name, nil
}

func (s *InventoryService) CreateUnit(outletID, name string) (model.InventoryUnit, error) {
	name, err := cleanUnitName(name)
	if err != nil {
		return model.InventoryUnit{}, err
	}
	if s.unitExists(outletID, name, "") {
		return model.InventoryUnit{}, fmt.Errorf("satuan sudah ada")
	}
	unit := model.InventoryUnit{ID: "IU." + uuid.NewString(), OutletID: outletID, Name: name, Status: 1}
	return unit, s.db.Create(&unit).Error
}

// UpdateUnit mengganti nama satuan sekaligus pada barang yang memakainya.
func (s *InventoryService) UpdateUnit(outletID, id, name string) error {
	name, err := cleanUnitName(name)
	if err != nil {
		return err
	}
	if s.unitExists(outletID, name, id) {
		return fmt.Errorf("satuan sudah ada")
	}
	return s.db.Transaction(func(tx *gorm.DB) error {
		var unit model.InventoryUnit
		if err := tx.Where("iu_id = ? AND iu_outlet = ? AND iu_status = 1", id, outletID).First(&unit).Error; err != nil {
			return fmt.Errorf("satuan tidak ditemukan")
		}
		if err := tx.Model(&model.InventoryItem{}).Where("ii_outlet = ? AND ii_unit = ?", outletID, unit.Name).Update("ii_unit", name).Error; err != nil {
			return err
		}
		if err := tx.Model(&model.InventoryItem{}).Where("ii_outlet = ? AND ii_usage_unit = ?", outletID, unit.Name).Update("ii_usage_unit", name).Error; err != nil {
			return err
		}
		return tx.Model(&unit).Update("iu_name", name).Error
	})
}

// DeleteUnit ditolak bila satuan masih dipakai barang aktif.
func (s *InventoryService) DeleteUnit(outletID, id string) error {
	var unit model.InventoryUnit
	if err := s.db.Where("iu_id = ? AND iu_outlet = ? AND iu_status = 1", id, outletID).First(&unit).Error; err != nil {
		return fmt.Errorf("satuan tidak ditemukan")
	}
	var used int64
	s.db.Model(&model.InventoryItem{}).
		Where("ii_outlet = ? AND ii_status = 1 AND (ii_unit = ? OR ii_usage_unit = ?)", outletID, unit.Name, unit.Name).
		Count(&used)
	if used > 0 {
		return fmt.Errorf("satuan masih dipakai %d barang", used)
	}
	return s.db.Model(&unit).Update("iu_status", 0).Error
}
