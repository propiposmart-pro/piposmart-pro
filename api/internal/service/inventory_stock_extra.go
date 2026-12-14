package service

import (
	"fmt"
	"strings"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/utils"

	"gorm.io/gorm"
)

// inventoryMovementTime: tanggal pilihan pengguna (YYYY-MM-DD) dengan jam
// saat ini; kosong = sekarang. Tanggal di masa depan ditolak.
func inventoryMovementTime(date string) (time.Time, error) {
	now := time.Now()
	date = strings.TrimSpace(date)
	if date == "" {
		return now, nil
	}
	var t time.Time
	if d, err := time.ParseInLocation("2006-01-02 15:04", date, now.Location()); err == nil {
		// Tanggal + jam dari aplikasi.
		t = d
	} else if d, err := time.ParseInLocation("2006-01-02", date, now.Location()); err == nil {
		t = time.Date(d.Year(), d.Month(), d.Day(), now.Hour(), now.Minute(), now.Second(), 0, now.Location())
	} else {
		return now, fmt.Errorf("format tanggal stok tidak valid")
	}
	if t.After(now.Add(time.Minute)) {
		return now, fmt.Errorf("tanggal stok tidak boleh di masa depan")
	}
	return t, nil
}

// createInventoryExpense mencatat pembelian stok sebagai pengeluaran.
func createInventoryExpense(tx *gorm.DB, outletID, categoryID, itemName string, m model.InventoryStockMovement, actorID, actorType string) (string, error) {
	var count int64
	tx.Table("ac_kategori_pengeluaran").Where("kp_id = ? AND kp_outlet = ?", categoryID, outletID).Count(&count)
	if count == 0 {
		return "", fmt.Errorf("kategori pengeluaran tidak valid")
	}
	note := fmt.Sprintf("Pembelian stok %s (%s %s)", itemName, formatInventoryQty(m.InputQuantity), m.InputUnit)
	if m.Supplier != "" {
		note += " - " + m.Supplier
	}
	if m.Note != "" {
		note += ". " + m.Note
	}
	exp := model.Pengeluaran{
		ID:             utils.GenPengeluaranID(tx, outletID),
		KategoriID:     categoryID,
		OutletID:       outletID,
		Tanggal:        m.CreatedAt,
		Total:          *m.PurchaseTotal,
		Keterangan:     note,
		SourceType:     "inventory",
		SourceID:       m.ID,
		UserUpdate:     actorID,
		UserUpdateType: actorType,
	}
	if err := tx.Create(&exp).Error; err != nil {
		return "", err
	}
	return exp.ID, nil
}

func formatInventoryQty(v float64) string {
	return strings.TrimRight(strings.TrimRight(fmt.Sprintf("%.2f", v), "0"), ".")
}
