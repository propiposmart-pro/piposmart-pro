package service

import (
	"fmt"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/utils"

	"gorm.io/gorm"
)

// pengeluaranSourcePembatalan menandai pengeluaran yang dibuat otomatis dari
// pengembalian dana pesanan yang dibatalkan.
const pengeluaranSourcePembatalan = "transaksi_batal"

// catatPengeluaranPembatalan mencatat uang yang harus dikembalikan ke pelanggan
// (pembayaran tunai/transfer yang sudah masuk) sebagai pengeluaran. Pembayaran
// lewat deposit tidak dicatat karena saldonya sudah dikembalikan ke deposit.
// Aman dipanggil berulang: satu pesanan hanya dicatat sekali.
func catatPengeluaranPembatalan(tx *gorm.DB, trxID, outletID, actorID, actorType string) error {
	var paid float64
	if err := tx.Raw(
		`SELECT COALESCE(SUM(dptr_jumlah_dp), 0) FROM ac_dp_transaksi
		 WHERE dptr_transaksi = ? AND dptr_metode_pembayaran NOT IN `+depositMethods,
		trxID,
	).Scan(&paid).Error; err != nil {
		return err
	}
	if paid <= 0 {
		return nil
	}

	var exists int64
	if err := tx.Model(&model.Pengeluaran{}).
		Where("pg_source_type = ? AND pg_source_id = ?", pengeluaranSourcePembatalan, trxID).
		Count(&exists).Error; err != nil {
		return err
	}
	if exists > 0 {
		return nil
	}

	var invoice string
	if err := tx.Table("ac_transaksi").Select("tr_invoice").
		Where("tr_id = ?", trxID).Scan(&invoice).Error; err != nil {
		return err
	}
	ref := invoice
	if ref == "" {
		ref = trxID
	}

	kategoriID, err := kategoriLainLainID(tx, outletID)
	if err != nil {
		return err
	}

	exp := model.Pengeluaran{
		ID:             utils.GenPengeluaranID(tx, outletID),
		KategoriID:     kategoriID,
		OutletID:       outletID,
		Tanggal:        time.Now(),
		Total:          paid,
		Judul:          "Pengembalian pembatalan",
		Keterangan:     fmt.Sprintf("Pengembalian dana pesanan dibatalkan %s", ref),
		SourceType:     pengeluaranSourcePembatalan,
		SourceID:       trxID,
		UserUpdate:     actorID,
		UserUpdateType: actorType,
	}
	return tx.Create(&exp).Error
}

// kategoriLainLainID mengambil kategori "Lain-lain" milik outlet. Kategori ini
// dibuat otomatis saat outlet didaftarkan; jika belum ada, dibuat sekarang.
func kategoriLainLainID(tx *gorm.DB, outletID string) (string, error) {
	var kp model.KategoriPengeluaran
	err := tx.Where("kp_outlet = ? AND kp_kategori = ? AND kp_status = ?", outletID, "Lain-lain", 1).
		First(&kp).Error
	if err == nil {
		return kp.ID, nil
	}
	if err != gorm.ErrRecordNotFound {
		return "", err
	}
	kp = model.KategoriPengeluaran{
		ID:       utils.GenKatPengeluaranID(tx, outletID),
		OutletID: outletID,
		Kategori: "Lain-lain",
		Status:   1,
	}
	if err := tx.Create(&kp).Error; err != nil {
		return "", err
	}
	return kp.ID, nil
}
