package service

import (
	"errors"

	"piposmart/internal/model"

	"gorm.io/gorm"
)

// employeeCanAccessOutlet menentukan apakah pegawai boleh bekerja di outlet tertentu:
//   - cabang utama pegawai selalu boleh;
//   - mode "semua cabang" (AllOutletAccess): semua outlet aktif milik owner yang sama;
//   - mode "pilih cabang": hanya cabang yang dicentang di pegawai_outlet_access.
func employeeCanAccessOutlet(db *gorm.DB, p model.Pegawai, outletID string) (bool, error) {
	if outletID == "" {
		return false, nil
	}
	if outletID == p.OutletID {
		return true, nil
	}

	ownedBySameOwner := func() *gorm.DB {
		return db.Table("ac_outlet target").
			Joins("JOIN ac_outlet primary_outlet ON primary_outlet.ot_id = ?", p.OutletID).
			Where("target.ot_id = ? AND target.ot_user = primary_outlet.ot_user AND target.ot_status = 1", outletID)
	}

	var count int64
	if p.AllOutletAccess {
		if err := ownedBySameOwner().Count(&count).Error; err != nil {
			return false, err
		}
		return count > 0, nil
	}

	if err := ownedBySameOwner().
		Where("EXISTS (SELECT 1 FROM ac_pegawai_outlet_access a WHERE a.pa_pegawai = ? AND a.pa_outlet = target.ot_id)", p.ID).
		Count(&count).Error; err != nil {
		return false, err
	}
	return count > 0, nil
}

// loadEmployeeOutletAccess mengisi OutletAccessIDs untuk daftar pegawai dalam satu query.
func loadEmployeeOutletAccess(db *gorm.DB, list []model.Pegawai) error {
	if len(list) == 0 {
		return nil
	}
	ids := make([]string, 0, len(list))
	for _, p := range list {
		ids = append(ids, p.ID)
	}
	var rows []model.PegawaiOutletAccess
	if err := db.Where("pa_pegawai IN ?", ids).Find(&rows).Error; err != nil {
		return err
	}
	byPegawai := map[string][]string{}
	for _, r := range rows {
		byPegawai[r.PegawaiID] = append(byPegawai[r.PegawaiID], r.OutletID)
	}
	for i := range list {
		list[i].OutletAccessIDs = byPegawai[list[i].ID]
		if list[i].OutletAccessIDs == nil {
			list[i].OutletAccessIDs = []string{}
		}
	}
	return nil
}

// replaceEmployeeOutletAccess mengganti daftar cabang tambahan pegawai.
// Setiap cabang harus milik owner yang sama dengan cabang utama dan berstatus aktif.
func replaceEmployeeOutletAccess(tx *gorm.DB, pegawaiID, primaryOutletID string, outletIDs []string) error {
	seen := map[string]bool{}
	ids := make([]string, 0, len(outletIDs))
	for _, id := range outletIDs {
		if id == "" || id == primaryOutletID || seen[id] {
			continue
		}
		seen[id] = true
		ids = append(ids, id)
	}

	if len(ids) > 0 {
		var valid int64
		if err := tx.Table("ac_outlet target").
			Joins("JOIN ac_outlet primary_outlet ON primary_outlet.ot_id = ?", primaryOutletID).
			Where("target.ot_id IN ? AND target.ot_user = primary_outlet.ot_user AND target.ot_status = 1", ids).
			Count(&valid).Error; err != nil {
			return err
		}
		if valid != int64(len(ids)) {
			return errors.New("cabang yang dipilih tidak valid atau tidak aktif")
		}
	}

	if err := tx.Where("pa_pegawai = ?", pegawaiID).Delete(&model.PegawaiOutletAccess{}).Error; err != nil {
		return err
	}
	for _, id := range ids {
		if err := tx.Create(&model.PegawaiOutletAccess{PegawaiID: pegawaiID, OutletID: id}).Error; err != nil {
			return err
		}
	}
	return nil
}
