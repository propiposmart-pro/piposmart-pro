package service

import (
	"errors"
	"fmt"
	"strings"
	"unicode/utf8"

	"piposmart/internal/model"
	"piposmart/internal/utils"

	"gorm.io/gorm"
)

// RakService mengelola rak penyimpanan. Semua query dibatasi per outlet.
type RakService struct {
	db *gorm.DB
}

func NewRakService(db *gorm.DB) *RakService {
	return &RakService{db: db}
}

func (s *RakService) List(outletID string) ([]model.Rak, error) {
	raks := []model.Rak{}
	if err := s.db.Where("rk_outlet = ?", outletID).Order("rk_nama ASC").Find(&raks).Error; err != nil {
		return raks, err
	}
	// Rak dianggap terisi selama masih dipakai pesanan aktif. Setelah pesanan
	// Selesai atau Batal, rak otomatis kembali kosong.
	if len(raks) == 0 {
		return raks, nil
	}
	rakIDs := make([]string, 0, len(raks))
	for _, rak := range raks {
		rakIDs = append(rakIDs, rak.ID)
	}
	// Cari hanya untuk rak milik outlet ini, lewat indeks tr_rak, bukan memindai
	// seluruh transaksi outlet.
	var occupied []string
	if err := s.db.Table("ac_transaksi").
		Where("tr_rak IN ? AND tr_status_order NOT IN ?", rakIDs, []string{"Selesai", "Batal"}).
		Distinct().Pluck("tr_rak", &occupied).Error; err != nil {
		return raks, err
	}
	busy := make(map[string]bool, len(occupied))
	for _, id := range occupied {
		busy[id] = true
	}
	for i := range raks {
		raks[i].Terisi = busy[raks[i].ID]
	}
	return raks, nil
}

func (s *RakService) Create(rak model.Rak) (model.Rak, error) {
	if err := s.validate(&rak, ""); err != nil {
		return rak, err
	}
	rak.ID = utils.GenRakID(s.db, rak.OutletID)
	rak.Status = 1
	err := s.db.Create(&rak).Error
	return rak, err
}

func (s *RakService) Update(rak model.Rak) error {
	if err := s.ensureOwned(rak.ID, rak.OutletID); err != nil {
		return err
	}
	if rak.Status != 0 && rak.Status != 1 {
		return errors.New("status rak tidak valid")
	}
	if err := s.validate(&rak, rak.ID); err != nil {
		return err
	}
	return s.db.Model(&model.Rak{}).
		Where("rk_id = ? AND rk_outlet = ?", rak.ID, rak.OutletID).
		Updates(map[string]interface{}{
			"rk_nama":            rak.Nama,
			"rk_keterangan":      rak.Keterangan,
			"rk_status":          rak.Status,
			"rk_userupdate":      rak.UserUpdate,
			"rk_userupdate_type": rak.UserUpdateType,
		}).Error
}

func (s *RakService) Delete(id, outletID string) error {
	if err := s.ensureOwned(id, outletID); err != nil {
		return err
	}
	return s.db.Where("rk_id = ? AND rk_outlet = ?", id, outletID).Delete(&model.Rak{}).Error
}

func (s *RakService) ensureOwned(id, outletID string) error {
	var count int64
	if err := s.db.Model(&model.Rak{}).Where("rk_id = ? AND rk_outlet = ?", id, outletID).Count(&count).Error; err != nil {
		return err
	}
	if count == 0 {
		return errors.New("data rak tidak ditemukan")
	}
	return nil
}

func (s *RakService) validate(rak *model.Rak, excludeID string) error {
	rak.Nama = strings.TrimSpace(rak.Nama)
	rak.Keterangan = strings.TrimSpace(rak.Keterangan)
	if rak.Nama == "" {
		return errors.New("nama rak wajib diisi")
	}
	if utf8.RuneCountInString(rak.Nama) > 100 || utf8.RuneCountInString(rak.Keterangan) > 255 {
		return errors.New("nama atau keterangan rak terlalu panjang")
	}
	var count int64
	if err := s.db.Model(&model.Rak{}).
		Where("rk_outlet = ? AND LOWER(rk_nama) = LOWER(?) AND rk_id <> ?", rak.OutletID, rak.Nama, excludeID).
		Count(&count).Error; err != nil {
		return err
	}
	if count > 0 {
		return errors.New("nama rak sudah terdaftar di outlet ini")
	}
	return nil
}

// CreateDefaultRaks membuat rak default (1, 2, 3) untuk outlet baru.
// Dipanggil di dalam transaksi registrasi outlet.
func CreateDefaultRaks(tx *gorm.DB, outletID string, ownerID string) error {
	for _, nama := range []string{"1", "2", "3"} {
		rak := model.Rak{
			ID:             utils.GenRakID(tx, outletID),
			OutletID:       outletID,
			Nama:           nama,
			Status:         1,
			UserUpdate:     ownerID,
			UserUpdateType: "user",
		}
		if err := tx.Create(&rak).Error; err != nil {
			return fmt.Errorf("gagal insert rak default: %v", err)
		}
	}
	return nil
}
