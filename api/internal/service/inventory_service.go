package service

import (
	"fmt"
	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type InventoryService struct{ db *gorm.DB }

type InventoryStockUpdateInput struct {
	ItemID        string   `json:"item_id" binding:"required"`
	Type          string   `json:"type" binding:"required,oneof=in out"`
	Quantity      float64  `json:"quantity" binding:"required,gt=0"`
	Unit          string   `json:"unit"`
	Note          string   `json:"note"`
	PurchaseTotal *float64 `json:"purchase_total" binding:"omitempty,gte=0"`
	// Date: tanggal stok masuk/keluar (YYYY-MM-DD), kosong = sekarang.
	Date     string `json:"date"`
	Supplier string `json:"supplier"`
	// ExpenseCategoryID: bila diisi (stok masuk berharga), pembelian juga
	// dicatat sebagai pengeluaran dengan kategori ini.
	ExpenseCategoryID string `json:"expense_category_id"`
}

type InventoryStockAdjustmentInput struct {
	ItemID        string  `json:"item_id" binding:"required"`
	PhysicalStock float64 `json:"physical_stock" binding:"gte=0"`
	Note          string  `json:"note"`
}

func NewInventoryService(db *gorm.DB) *InventoryService { return &InventoryService{db: db} }

func inventoryQuantityInBaseUnit(item model.InventoryItem, quantity float64, inputUnit string) (float64, string, error) {
	unit := strings.ToLower(strings.TrimSpace(inputUnit))
	baseUnit := strings.ToLower(strings.TrimSpace(item.Unit))
	if unit == "" || unit == baseUnit {
		return quantity, item.Unit, nil
	}
	if baseUnit == "kg" && unit == "gram" {
		return quantity / 1000, "gram", nil
	}
	if (baseUnit == "liter" || baseUnit == "l") && unit == "ml" {
		return quantity / 1000, "ml", nil
	}
	if item.UsageConversion > 0 && unit == strings.ToLower(strings.TrimSpace(item.UsageUnit)) {
		return quantity / item.UsageConversion, item.UsageUnit, nil
	}
	return 0, "", fmt.Errorf("satuan %s tidak tersedia untuk barang ini", inputUnit)
}

func inventoryItemNameConflict(db *gorm.DB, outletID, name, excludeID string) error {
	var existing model.InventoryItem
	query := db.Where("ii_outlet = ? AND LOWER(ii_name) = LOWER(?)", outletID, name)
	if excludeID != "" {
		query = query.Where("ii_id <> ?", excludeID)
	}
	if err := query.First(&existing).Error; err != nil {
		if err == gorm.ErrRecordNotFound {
			return nil
		}
		return err
	}
	if existing.Status == 0 {
		return fmt.Errorf("nama barang sudah ada di arsip; pulihkan barang tersebut atau gunakan nama lain")
	}
	return fmt.Errorf("nama barang sudah digunakan; gunakan nama lain")
}

func friendlyInventoryItemWriteError(err error) error {
	if err == nil {
		return nil
	}
	message := strings.ToLower(err.Error())
	if strings.Contains(message, "duplicate entry") || strings.Contains(message, "error 1062") {
		return fmt.Errorf("nama barang sudah digunakan; gunakan nama lain")
	}
	return err
}

var defaultInventoryCategories = []struct{ Name, Icon string }{
	{"Bahan Pencucian", "category_icon_05.webp"}, {"Pewangi & Pelembut", "category_icon_15.webp"},
	{"Packaging", ""}, {"Perlengkapan", "category_icon_17.webp"},
}

func (s *InventoryService) ensureDefaults(outletID string) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var count int64
		if err := tx.Model(&model.InventoryCategory{}).Where("ic_outlet = ?", outletID).Count(&count).Error; err != nil {
			return err
		}
		if count == 0 {
			for i, category := range defaultInventoryCategories {
				if err := tx.Create(&model.InventoryCategory{ID: "IC." + uuid.NewString(), OutletID: outletID, Name: category.Name, IconKey: category.Icon, SortOrder: i + 1, Status: 1}).Error; err != nil {
					return err
				}
			}
		}
		return tx.Where("is_outlet = ?", outletID).FirstOrCreate(&model.InventorySetting{OutletID: outletID, ReminderFrequency: "mingguan", ReminderDay: "Senin"}).Error
	})
}

func (s *InventoryService) Overview(outletID, query, status string) (map[string]any, error) {
	if err := s.ensureDefaults(outletID); err != nil {
		return nil, err
	}
	items, err := s.ListItems(outletID, query, status)
	if err != nil {
		return nil, err
	}
	var total, low, out int64
	if err := s.db.Model(&model.InventoryItem{}).Where("ii_outlet = ? AND ii_status = 1", outletID).Count(&total).Error; err != nil {
		return nil, err
	}
	s.db.Model(&model.InventoryItem{}).Where("ii_outlet = ? AND ii_status = 1 AND ii_stock <= 0", outletID).Count(&out)
	s.db.Model(&model.InventoryItem{}).Where("ii_outlet = ? AND ii_status = 1 AND ii_stock > 0 AND ii_stock <= ii_minimum_stock", outletID).Count(&low)
	categories, err := s.ListCategories(outletID)
	if err != nil {
		return nil, err
	}
	return map[string]any{"summary": ginMap("total_items", total, "low_stock", low, "out_of_stock", out), "items": items, "categories": categories}, nil
}

func ginMap(values ...any) map[string]any {
	result := map[string]any{}
	for i := 0; i < len(values); i += 2 {
		result[values[i].(string)] = values[i+1]
	}
	return result
}

func (s *InventoryService) ListItems(outletID, query, status string) ([]model.InventoryItem, error) {
	var results []model.InventoryItem
	db := s.db.Table("ac_inventory_item ii").
		Select("ii.*, ic.ic_name AS category_name, ic.ic_icon_key AS category_icon_key, COALESCE(pic_user.usr_nama, pic_pegawai.pg_nama, 'Sistem') AS pic_name, latest_movement.ism_type AS last_movement_type, latest_movement.ism_stock_before AS last_stock_before, latest_movement.ism_stock_after AS last_stock_after, latest_movement.ism_input_quantity AS last_input_quantity, latest_movement.ism_input_unit AS last_input_unit").
		Joins("JOIN ac_inventory_category ic ON ic.ic_id = ii.ii_category_id AND ic.ic_status = 1").
		Joins("LEFT JOIN ac_inventory_stock_movement latest_movement ON latest_movement.ism_id = (SELECT latest_lookup.ism_id FROM ac_inventory_stock_movement latest_lookup WHERE latest_lookup.ism_outlet = ii.ii_outlet AND latest_lookup.ism_item_id = ii.ii_id ORDER BY latest_lookup.ism_created DESC, latest_lookup.ism_id DESC LIMIT 1)").
		Joins("LEFT JOIN ac_user pic_user ON latest_movement.ism_actor_type = 'user' AND BINARY latest_movement.ism_actor_id = BINARY CAST(pic_user.usr_id AS CHAR)").
		Joins("LEFT JOIN ac_pegawai pic_pegawai ON latest_movement.ism_actor_type = 'pegawai' AND BINARY latest_movement.ism_actor_id = BINARY pic_pegawai.pg_id").
		Where("ii.ii_outlet = ? AND ii.ii_status = 1", outletID)
	if query = strings.TrimSpace(query); query != "" {
		db = db.Where("LOWER(ii.ii_name) LIKE ? OR LOWER(ic.ic_name) LIKE ?", "%"+strings.ToLower(query)+"%", "%"+strings.ToLower(query)+"%")
	}
	switch status {
	case "low":
		db = db.Where("ii.ii_stock > 0 AND ii.ii_stock <= ii.ii_minimum_stock")
	case "out":
		db = db.Where("ii.ii_stock <= 0")
	}
	if err := db.Order("ii.ii_stock ASC, ii.ii_name ASC").Scan(&results).Error; err != nil {
		return nil, err
	}
	if err := s.attachInventoryCriticalSince(outletID, results); err != nil {
		return nil, err
	}
	return results, nil
}

func (s *InventoryService) attachInventoryCriticalSince(outletID string, items []model.InventoryItem) error {
	criticalItems := make(map[string]*model.InventoryItem)
	criticalIDs := make([]string, 0)
	for i := range items {
		if items[i].Stock > items[i].MinimumStock {
			continue
		}
		criticalItems[items[i].ID] = &items[i]
		criticalIDs = append(criticalIDs, items[i].ID)
	}
	if len(criticalIDs) == 0 {
		return nil
	}

	var movements []model.InventoryStockMovement
	if err := s.db.Where("ism_outlet = ? AND ism_item_id IN ?", outletID, criticalIDs).
		Order("ism_created DESC").Find(&movements).Error; err != nil {
		return err
	}
	for i := range movements {
		item := criticalItems[movements[i].ItemID]
		if item == nil || item.CriticalSince != nil {
			continue
		}
		if inventoryMovementEnteredCurrentCriticalState(*item, movements[i]) {
			occurredAt := movements[i].CreatedAt
			item.CriticalSince = &occurredAt
		}
	}
	for _, item := range criticalItems {
		if item.CriticalSince == nil {
			createdAt := item.CreatedAt
			item.CriticalSince = &createdAt
		}
	}
	return nil
}

func inventoryMovementEnteredCurrentCriticalState(item model.InventoryItem, movement model.InventoryStockMovement) bool {
	if item.Stock <= 0 {
		return movement.StockAfter <= 0 && movement.StockBefore > 0
	}
	if item.Stock <= item.MinimumStock {
		afterIsLow := movement.StockAfter > 0 && movement.StockAfter <= item.MinimumStock
		beforeWasLow := movement.StockBefore > 0 && movement.StockBefore <= item.MinimumStock
		return afterIsLow && !beforeWasLow
	}
	return false
}

func (s *InventoryService) ListArchivedItems(outletID, query string) ([]model.InventoryItem, error) {
	var results []model.InventoryItem
	db := s.db.Table("ac_inventory_item ii").
		Select("ii.*, ic.ic_name AS category_name, ic.ic_icon_key AS category_icon_key").
		Joins("LEFT JOIN ac_inventory_category ic ON ic.ic_id = ii.ii_category_id").
		Where("ii.ii_outlet = ? AND ii.ii_status = 0", outletID)
	if query = strings.TrimSpace(query); query != "" {
		needle := "%" + strings.ToLower(query) + "%"
		db = db.Where("LOWER(ii.ii_name) LIKE ? OR LOWER(COALESCE(ic.ic_name, '')) LIKE ?", needle, needle)
	}
	return results, db.Order("ii.ii_name ASC").Scan(&results).Error
}

func (s *InventoryService) ListCategories(outletID string) ([]model.InventoryCategory, error) {
	if err := s.ensureDefaults(outletID); err != nil {
		return nil, err
	}
	var results []model.InventoryCategory
	return results, s.db.Where("ic_outlet = ? AND ic_status = 1", outletID).Order("ic_sort_order, ic_name").Find(&results).Error
}

func (s *InventoryService) CreateCategory(outletID, name, icon string) (model.InventoryCategory, error) {
	name = strings.TrimSpace(name)
	if name == "" {
		return model.InventoryCategory{}, fmt.Errorf("nama kategori wajib diisi")
	}
	var count int64
	s.db.Model(&model.InventoryCategory{}).Where("ic_outlet = ? AND LOWER(ic_name) = LOWER(?) AND ic_status = 1", outletID, name).Count(&count)
	if count > 0 {
		return model.InventoryCategory{}, fmt.Errorf("nama kategori sudah ada")
	}
	var last int
	s.db.Model(&model.InventoryCategory{}).Where("ic_outlet = ?", outletID).Select("COALESCE(MAX(ic_sort_order), 0)").Scan(&last)
	category := model.InventoryCategory{ID: "IC." + uuid.NewString(), OutletID: outletID, Name: name, IconKey: icon, SortOrder: last + 1, Status: 1}
	return category, s.db.Create(&category).Error
}

func (s *InventoryService) UpdateCategory(outletID, id, name, icon string) error {
	name = strings.TrimSpace(name)
	if name == "" {
		return fmt.Errorf("nama kategori wajib diisi")
	}
	var duplicate int64
	if err := s.db.Model(&model.InventoryCategory{}).
		Where("ic_outlet = ? AND LOWER(ic_name) = LOWER(?) AND ic_id <> ? AND ic_status = 1", outletID, name, id).
		Count(&duplicate).Error; err != nil {
		return err
	}
	if duplicate > 0 {
		return fmt.Errorf("nama kategori sudah ada")
	}
	return s.db.Model(&model.InventoryCategory{}).Where("ic_id = ? AND ic_outlet = ? AND ic_status = 1", id, outletID).Updates(map[string]any{"ic_name": name, "ic_icon_key": icon}).Error
}
func (s *InventoryService) DeleteCategory(outletID, id string) error {
	var activeItems int64
	if err := s.db.Model(&model.InventoryItem{}).
		Where("ii_outlet = ? AND ii_category_id = ? AND ii_status = 1", outletID, id).
		Count(&activeItems).Error; err != nil {
		return err
	}
	if activeItems > 0 {
		return fmt.Errorf("kategori masih digunakan oleh %d barang aktif", activeItems)
	}
	var archivedItems int64
	if err := s.db.Model(&model.InventoryItem{}).
		Where("ii_outlet = ? AND ii_category_id = ? AND ii_status = 0", outletID, id).
		Count(&archivedItems).Error; err != nil {
		return err
	}
	if archivedItems > 0 {
		return fmt.Errorf("kategori masih digunakan oleh %d barang arsip; pulihkan dan pindahkan kategorinya atau hapus barang secara permanen", archivedItems)
	}
	result := s.db.Model(&model.InventoryCategory{}).Where("ic_id = ? AND ic_outlet = ?", id, outletID).Update("ic_status", 0)
	if result.RowsAffected == 0 {
		return fmt.Errorf("kategori tidak ditemukan")
	}
	return result.Error
}

func (s *InventoryService) CreateItem(item model.InventoryItem, actorID, actorType string) (model.InventoryItem, error) {
	item.Name = strings.TrimSpace(item.Name)
	item.Unit = strings.TrimSpace(item.Unit)
	item.UsageUnit = strings.TrimSpace(item.UsageUnit)
	item.Supplier, item.Note, item.Photo = strings.TrimSpace(item.Supplier), strings.TrimSpace(item.Note), ""
	if item.Name == "" || item.CategoryID == "" || item.Unit == "" {
		return item, fmt.Errorf("nama, kategori, dan satuan wajib diisi")
	}
	if item.Stock < 0 || item.MinimumStock < 0 {
		return item, fmt.Errorf("stok tidak boleh negatif")
	}
	if item.InitialPurchaseTotal != nil && *item.InitialPurchaseTotal < 0 {
		return item, fmt.Errorf("harga pembelian tidak boleh negatif")
	}
	if item.InitialPurchaseTotal != nil && *item.InitialPurchaseTotal > 0 && item.Stock <= 0 {
		return item, fmt.Errorf("stok awal harus lebih dari 0 jika harga pembelian diisi")
	}
	var unitCost *float64
	if item.InitialPurchaseTotal != nil && *item.InitialPurchaseTotal > 0 {
		value := *item.InitialPurchaseTotal / item.Stock
		unitCost = &value
		item.AverageUnitCost, item.LastUnitCost, item.LastPurchaseTotal = value, value, *item.InitialPurchaseTotal
	}
	if (item.UsageUnit == "") != (item.UsageConversion == 0) || item.UsageConversion < 0 {
		return item, fmt.Errorf("satuan pemakaian dan konversi harus diisi bersama")
	}
	item.ID, item.Status = "II."+uuid.NewString(), 1
	err := s.db.Transaction(func(tx *gorm.DB) error {
		var count int64
		tx.Model(&model.InventoryCategory{}).Where("ic_id = ? AND ic_outlet = ? AND ic_status = 1", item.CategoryID, item.OutletID).Count(&count)
		if count == 0 {
			return fmt.Errorf("kategori tidak ditemukan")
		}
		if err := inventoryItemNameConflict(tx, item.OutletID, item.Name, ""); err != nil {
			return err
		}
		if err := tx.Create(&item).Error; err != nil {
			return friendlyInventoryItemWriteError(err)
		}
		// Barang tanpa stok awal tidak dicatat sebagai movement "Stok awal 0";
		// stok masuk berikutnya dicatat sendiri oleh editor sebagai "in".
		if item.Stock <= 0 {
			return nil
		}
		return tx.Create(&model.InventoryStockMovement{ID: "ISM." + uuid.NewString(), OutletID: item.OutletID, ItemID: item.ID, Type: "initial", Quantity: item.Stock, InputQuantity: item.Stock, InputUnit: item.Unit, StockBefore: 0, StockAfter: item.Stock, Note: "Stok awal", PurchaseTotal: item.InitialPurchaseTotal, UnitCost: unitCost, ActorID: actorID, ActorType: actorType, CreatedAt: time.Now()}).Error
	})
	return item, err
}

func (s *InventoryService) UpdateItem(outletID, itemID string, input model.InventoryItem) (model.InventoryItem, error) {
	input.Name = strings.TrimSpace(input.Name)
	input.Unit = strings.TrimSpace(input.Unit)
	input.UsageUnit = strings.TrimSpace(input.UsageUnit)
	if input.Name == "" || input.CategoryID == "" || input.Unit == "" {
		return model.InventoryItem{}, fmt.Errorf("nama, kategori, dan satuan wajib diisi")
	}
	if input.MinimumStock < 0 {
		return model.InventoryItem{}, fmt.Errorf("stok minimum tidak boleh negatif")
	}
	if (input.UsageUnit == "") != (input.UsageConversion == 0) || input.UsageConversion < 0 {
		return model.InventoryItem{}, fmt.Errorf("satuan pemakaian dan konversi harus diisi bersama")
	}
	var item model.InventoryItem
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("ii_id = ? AND ii_outlet = ? AND ii_status = 1", itemID, outletID).First(&item).Error; err != nil {
			return fmt.Errorf("barang tidak ditemukan")
		}
		var categoryCount int64
		if err := tx.Model(&model.InventoryCategory{}).Where("ic_id = ? AND ic_outlet = ? AND ic_status = 1", input.CategoryID, outletID).Count(&categoryCount).Error; err != nil {
			return err
		}
		if categoryCount == 0 {
			return fmt.Errorf("kategori tidak ditemukan")
		}
		if err := inventoryItemNameConflict(tx, outletID, input.Name, itemID); err != nil {
			return err
		}
		if err := tx.Model(&item).Updates(map[string]any{"ii_name": input.Name, "ii_category_id": input.CategoryID, "ii_unit": input.Unit, "ii_usage_unit": input.UsageUnit, "ii_usage_conversion": input.UsageConversion, "ii_minimum_stock": input.MinimumStock, "ii_supplier": strings.TrimSpace(input.Supplier), "ii_note": strings.TrimSpace(input.Note)}).Error; err != nil {
			return friendlyInventoryItemWriteError(err)
		}
		item.Name, item.CategoryID, item.Unit, item.UsageUnit, item.UsageConversion, item.MinimumStock = input.Name, input.CategoryID, input.Unit, input.UsageUnit, input.UsageConversion, input.MinimumStock
		item.Supplier, item.Note = strings.TrimSpace(input.Supplier), strings.TrimSpace(input.Note)
		return nil
	})
	return item, err
}

func (s *InventoryService) DeleteItem(outletID, itemID string) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var item model.InventoryItem
		if err := tx.Where("ii_id = ? AND ii_outlet = ? AND ii_status = 1", itemID, outletID).First(&item).Error; err != nil {
			return fmt.Errorf("barang tidak ditemukan")
		}
		if err := tx.Model(&item).Update("ii_status", 0).Error; err != nil {
			return err
		}
		// Pembelian stok yang sudah tercatat sebagai pengeluaran tetap dibiarkan
		// (uangnya sudah keluar). Di sini hanya dicatat riwayat pengarsipannya,
		// tanpa mengubah total pengeluaran. Satu barang hanya dicatat sekali.
		return catatRiwayatBarangInventory(tx, outletID, itemID, item.Name,
			"Barang diarsipkan: ",
			"Barang dipindahkan ke arsip inventory. Pembelian stok sebelumnya tetap tercatat di pengeluaran.",
			pengeluaranSourceArsipBarang, true)
	})
}

// catatRiwayatBarangInventory menulis baris riwayat (nominal Rp0) ke pengeluaran
// untuk satu barang inventory. Jika sekaliSaja, satu barang hanya dicatat sekali
// untuk jenis yang sama.
func catatRiwayatBarangInventory(tx *gorm.DB, outletID, itemID, itemName, judulPrefix, keterangan, sourceType string, sekaliSaja bool) error {
	if sekaliSaja {
		var exists int64
		if err := tx.Model(&model.Pengeluaran{}).
			Where("pg_source_type = ? AND pg_source_id = ?", sourceType, itemID).
			Count(&exists).Error; err != nil {
			return err
		}
		if exists > 0 {
			return nil
		}
	}
	kategoriID, err := kategoriLainLainID(tx, outletID)
	if err != nil {
		return err
	}
	return tx.Create(&model.Pengeluaran{
		ID:         utils.GenPengeluaranID(tx, outletID),
		KategoriID: kategoriID,
		OutletID:   outletID,
		Tanggal:    time.Now(),
		Total:      0,
		Judul:      judulPrefix + itemName,
		Keterangan: keterangan,
		SourceType: sourceType,
		SourceID:   itemID,
	}).Error
}

// Jenis riwayat barang inventory di pengeluaran (tanpa mengubah nominal).
const (
	// Barang dipindahkan ke arsip (masih bisa dipulihkan).
	pengeluaranSourceArsipBarang = "inventory_arsip"
	// Barang dihapus permanen dari arsip.
	pengeluaranSourceHapusBarang = "inventory_hapus"
)

func (s *InventoryService) RestoreItem(outletID, itemID string) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var item model.InventoryItem
		if err := tx.Where("ii_id = ? AND ii_outlet = ? AND ii_status = 0", itemID, outletID).First(&item).Error; err != nil {
			return fmt.Errorf("barang arsip tidak ditemukan")
		}
		var categoryCount int64
		if err := tx.Model(&model.InventoryCategory{}).
			Where("ic_id = ? AND ic_outlet = ? AND ic_status = 1", item.CategoryID, outletID).
			Count(&categoryCount).Error; err != nil {
			return err
		}
		if categoryCount == 0 {
			return fmt.Errorf("kategori barang sudah tidak aktif")
		}
		if err := inventoryItemNameConflict(tx, outletID, item.Name, item.ID); err != nil {
			return err
		}
		return tx.Model(&item).Update("ii_status", 1).Error
	})
}

func (s *InventoryService) PermanentlyDeleteItem(outletID, itemID string) error {
	err := s.db.Transaction(func(tx *gorm.DB) error {
		var item model.InventoryItem
		if err := tx.Where("ii_id = ? AND ii_outlet = ? AND ii_status = 0", itemID, outletID).First(&item).Error; err != nil {
			return fmt.Errorf("barang arsip tidak ditemukan")
		}
		// Pengeluaran dari pembelian stok barang ini ikut dihapus, supaya
		// Total Pengeluaran dan laporan terkait tidak lagi memuat nominalnya.
		var movementIDs []string
		if err := tx.Model(&model.InventoryStockMovement{}).
			Where("ism_outlet = ? AND ism_item_id = ?", outletID, itemID).
			Pluck("ism_id", &movementIDs).Error; err != nil {
			return err
		}
		if len(movementIDs) > 0 {
			if err := tx.Where("pg_outlet = ? AND pg_source_type = ? AND pg_source_id IN ?", outletID, "inventory", movementIDs).
				Delete(&model.Pengeluaran{}).Error; err != nil {
				return err
			}
		}
		if err := tx.Where("ism_outlet = ? AND ism_item_id = ?", outletID, itemID).
			Delete(&model.InventoryStockMovement{}).Error; err != nil {
			return err
		}
		if err := tx.Delete(&item).Error; err != nil {
			return err
		}
		// Barang yang dihapus permanen hanya bisa dihapus sekali (barisnya sudah
		// hilang), jadi tidak perlu cek duplikat. Riwayat arsip lama dengan jenis
		// hapus tidak boleh menghalangi catatan ini.
		return catatRiwayatBarangInventory(tx, outletID, itemID, item.Name,
			"Barang dihapus: ",
			"Barang dihapus permanen dari arsip inventory. Pembelian stok sebelumnya tetap tercatat di pengeluaran.",
			pengeluaranSourceHapusBarang, false)
	})
	if err != nil {
		return err
	}
	// Total pengeluaran berubah: hapus cache laporan agar langsung terhitung ulang.
	database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outletID))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID))
	return nil
}

func (s *InventoryService) AdjustStock(outletID, itemID, movementType string, quantity float64, note, actorID, actorType string) (model.InventoryItem, error) {
	if quantity <= 0 {
		return model.InventoryItem{}, fmt.Errorf("jumlah penyesuaian harus lebih dari 0")
	}
	var item model.InventoryItem
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("ii_id = ? AND ii_outlet = ? AND ii_status = 1", itemID, outletID).First(&item).Error; err != nil {
			return fmt.Errorf("barang tidak ditemukan")
		}
		before := item.Stock
		after := before
		switch movementType {
		case "in":
			after += quantity
		case "out":
			after -= quantity
		case "set":
			after = quantity
		default:
			return fmt.Errorf("tipe stok harus in, out, atau set")
		}
		if after < 0 {
			return fmt.Errorf("stok tidak mencukupi")
		}
		if err := tx.Model(&item).Update("ii_stock", after).Error; err != nil {
			return err
		}
		item.Stock = after
		return tx.Create(&model.InventoryStockMovement{ID: "ISM." + uuid.NewString(), OutletID: outletID, ItemID: itemID, Type: movementType, Quantity: quantity, StockBefore: before, StockAfter: after, Note: strings.TrimSpace(note), ActorID: actorID, ActorType: actorType, CreatedAt: time.Now()}).Error
	})
	return item, err
}

func (s *InventoryService) BatchUpdateStock(outletID string, inputs []InventoryStockUpdateInput, actorID, actorType string) (map[string]any, error) {
	if len(inputs) == 0 {
		return nil, fmt.Errorf("minimal satu perubahan stok")
	}
	reference := "INV-STK-" + time.Now().Format("20060102-150405") + "-" + strings.ToUpper(uuid.NewString()[:6])
	results := make([]map[string]any, 0, len(inputs))
	expenseCreated := false
	err := s.db.Transaction(func(tx *gorm.DB) error {
		seen := map[string]bool{}
		for _, input := range inputs {
			if seen[input.ItemID] {
				return fmt.Errorf("barang tidak boleh diubah dua kali dalam satu transaksi")
			}
			seen[input.ItemID] = true
			if input.Quantity <= 0 || (input.Type != "in" && input.Type != "out") {
				return fmt.Errorf("perubahan stok tidak valid")
			}
			if input.Type != "in" && input.PurchaseTotal != nil {
				return fmt.Errorf("harga pembelian hanya dapat diisi untuk stok masuk")
			}
			var item model.InventoryItem
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("ii_id = ? AND ii_outlet = ? AND ii_status = 1", input.ItemID, outletID).First(&item).Error; err != nil {
				return fmt.Errorf("barang tidak ditemukan")
			}
			baseQuantity, inputUnit, err := inventoryQuantityInBaseUnit(item, input.Quantity, input.Unit)
			if err != nil {
				return err
			}
			before, after := item.Stock, item.Stock
			if input.Type == "in" {
				after += baseQuantity
			} else {
				after -= baseQuantity
			}
			if after < 0 {
				return fmt.Errorf("stok %s tidak mencukupi", item.Name)
			}
			updates := map[string]any{"ii_stock": after}
			var unitCost *float64
			if input.Type == "in" && input.PurchaseTotal != nil && *input.PurchaseTotal > 0 {
				value := *input.PurchaseTotal / baseQuantity
				unitCost = &value
				average := value
				if before > 0 && item.AverageUnitCost > 0 {
					average = ((before * item.AverageUnitCost) + *input.PurchaseTotal) / after
				}
				updates["ii_average_unit_cost"], updates["ii_last_unit_cost"], updates["ii_last_purchase_total"] = average, value, *input.PurchaseTotal
			}
			if err := tx.Model(&item).Updates(updates).Error; err != nil {
				return err
			}
			movedAt, err := inventoryMovementTime(input.Date)
			if err != nil {
				return err
			}
			movement := model.InventoryStockMovement{ID: "ISM." + uuid.NewString(), OutletID: outletID, ItemID: item.ID, Type: input.Type, Quantity: baseQuantity, InputQuantity: input.Quantity, InputUnit: inputUnit, StockBefore: before, StockAfter: after, Note: strings.TrimSpace(input.Note), Supplier: strings.TrimSpace(input.Supplier), PurchaseTotal: input.PurchaseTotal, UnitCost: unitCost, ActorID: actorID, ActorType: actorType, Reference: reference, CreatedAt: movedAt}
			if input.Type == "in" && input.ExpenseCategoryID != "" {
				if input.PurchaseTotal == nil || *input.PurchaseTotal <= 0 {
					return fmt.Errorf("isi harga beli untuk mencatat pengeluaran")
				}
				expenseID, err := createInventoryExpense(tx, outletID, input.ExpenseCategoryID, item.Name, movement, actorID, actorType)
				if err != nil {
					return err
				}
				movement.ExpenseID = expenseID
				expenseCreated = true
			}
			if err := tx.Create(&movement).Error; err != nil {
				return err
			}
			results = append(results, ginMap("item_id", item.ID, "name", item.Name, "unit", item.Unit, "type", input.Type, "quantity", baseQuantity, "input_quantity", input.Quantity, "input_unit", inputUnit, "stock_before", before, "stock_after", after, "purchase_total", input.PurchaseTotal, "unit_cost", unitCost))
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	if expenseCreated {
		database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outletID))
		database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID))
	}
	return ginMap("reference", reference, "actor_id", actorID, "actor_type", actorType, "created_at", time.Now(), "items", results), nil
}

func (s *InventoryService) ReconcileStock(outletID, defaultReason string, inputs []InventoryStockAdjustmentInput, actorID, actorType string) (map[string]any, error) {
	if len(inputs) == 0 {
		return nil, fmt.Errorf("minimal satu barang harus diperiksa")
	}
	defaultReason = strings.TrimSpace(defaultReason)
	reference := "INV-ADJ-" + time.Now().Format("20060102-150405") + "-" + strings.ToUpper(uuid.NewString()[:6])
	results := make([]map[string]any, 0, len(inputs))
	createdAt := time.Now()
	err := s.db.Transaction(func(tx *gorm.DB) error {
		var setting model.InventorySetting
		if err := tx.Where("is_outlet = ?", outletID).First(&setting).Error; err != nil || !setting.ReminderEnabled {
			return fmt.Errorf("atur dan aktifkan jadwal Sesuaikan Stok terlebih dahulu")
		}
		seen := map[string]bool{}
		ids := make([]string, 0, len(inputs))
		for _, input := range inputs {
			if seen[input.ItemID] {
				return fmt.Errorf("barang tidak boleh disesuaikan dua kali")
			}
			seen[input.ItemID] = true
			if input.PhysicalStock < 0 {
				return fmt.Errorf("stok fisik tidak boleh negatif")
			}
			ids = append(ids, input.ItemID)
		}
		var items []model.InventoryItem
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("ii_id IN ? AND ii_outlet = ? AND ii_status = 1", ids, outletID).Find(&items).Error; err != nil {
			return err
		}
		if len(items) != len(inputs) {
			return fmt.Errorf("satu atau beberapa barang tidak ditemukan")
		}
		byID := make(map[string]model.InventoryItem, len(items))
		for _, item := range items {
			byID[item.ID] = item
		}
		movements := make([]model.InventoryStockMovement, 0, len(inputs))
		details := make([]model.InventoryAdjustmentDetail, 0, len(inputs))
		updates := make([]model.InventoryItem, 0, len(inputs))
		adjustedCount := 0
		for _, input := range inputs {
			item := byID[input.ItemID]
			before, after := item.Stock, input.PhysicalStock
			if before != after {
				adjustedCount++
			}
			updates = append(updates, model.InventoryItem{ID: item.ID, Stock: after, UpdatedAt: createdAt})
			difference := after - before
			quantity := difference
			if quantity < 0 {
				quantity = -quantity
			}
			specificReason := strings.TrimSpace(input.Note)
			movements = append(movements, model.InventoryStockMovement{ID: "ISM." + uuid.NewString(), OutletID: outletID, ItemID: item.ID, Type: "opname", Quantity: quantity, StockBefore: before, StockAfter: after, Note: specificReason, ActorID: actorID, ActorType: actorType, Reference: reference, CreatedAt: createdAt})
			details = append(details, model.InventoryAdjustmentDetail{ID: "IAD." + uuid.NewString(), Reference: reference, ItemID: item.ID, StockBefore: before, StockAfter: after, SpecificReason: specificReason})
			results = append(results, ginMap("item_id", item.ID, "name", item.Name, "unit", item.Unit, "stock_before", before, "stock_after", after, "difference", difference))
		}
		session := model.InventoryAdjustmentSession{Reference: reference, OutletID: outletID, ActorID: actorID, ActorType: actorType, DefaultReason: defaultReason, InspectedCount: len(inputs), AdjustedCount: adjustedCount, CreatedAt: createdAt}
		if err := tx.Create(&session).Error; err != nil {
			return err
		}
		if err := tx.CreateInBatches(&details, 100).Error; err != nil {
			return err
		}
		if err := tx.CreateInBatches(&movements, 100).Error; err != nil {
			return err
		}
		if err := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "ii_id"}}, DoUpdates: clause.AssignmentColumns([]string{"ii_stock", "ii_lastupdate"})}).CreateInBatches(&updates, 100).Error; err != nil {
			return err
		}
		return tx.Model(&setting).Update("is_last_adjusted_at", createdAt).Error
	})
	if err != nil {
		return nil, err
	}
	return ginMap("reference", reference, "actor_id", actorID, "actor_type", actorType, "created_at", createdAt, "items", results), nil
}

func (s *InventoryService) ListAdjustmentSessions(outletID string) ([]map[string]any, error) {
	type sessionRow struct {
		Reference      string
		DefaultReason  string
		InspectedCount int
		AdjustedCount  int
		ActorName      string
		CreatedAt      time.Time
	}
	var sessions []sessionRow
	if err := s.db.Table("ac_inventory_adjustment_session ias").
		Select("ias.ias_reference AS reference, ias.ias_default_reason AS default_reason, ias.ias_inspected_count AS inspected_count, ias.ias_adjusted_count AS adjusted_count, COALESCE(u.usr_nama, pg.pg_nama, 'Sistem') AS actor_name, ias.ias_created AS created_at").
		Joins("LEFT JOIN ac_user u ON ias.ias_actor_type = 'user' AND BINARY ias.ias_actor_id = BINARY CAST(u.usr_id AS CHAR)").
		Joins("LEFT JOIN ac_pegawai pg ON ias.ias_actor_type = 'pegawai' AND BINARY ias.ias_actor_id = BINARY pg.pg_id").
		Where("ias.ias_outlet = ?", outletID).Order("ias.ias_created DESC").Limit(100).Scan(&sessions).Error; err != nil {
		return nil, err
	}
	references := make([]string, 0, len(sessions))
	for _, session := range sessions {
		references = append(references, session.Reference)
	}
	var allDetails []map[string]any
	if len(references) > 0 {
		if err := s.db.Table("ac_inventory_adjustment_detail iad").
			Select("iad.iad_reference AS reference, iad.iad_item_id AS item_id, ii.ii_name AS item_name, ii.ii_unit AS item_unit, iad.iad_stock_before AS stock_before, iad.iad_stock_after AS stock_after, iad.iad_specific_reason AS specific_reason").
			Joins("JOIN ac_inventory_item ii ON BINARY ii.ii_id = BINARY iad.iad_item_id").
			Where("iad.iad_reference IN ?", references).Scan(&allDetails).Error; err != nil {
			return nil, err
		}
	}
	detailsByReference := make(map[string][]map[string]any, len(sessions))
	for _, detail := range allDetails {
		reference, _ := detail["reference"].(string)
		detailsByReference[reference] = append(detailsByReference[reference], detail)
	}
	result := make([]map[string]any, 0, len(sessions))
	for _, session := range sessions {
		result = append(result, ginMap("reference", session.Reference, "default_reason", session.DefaultReason, "inspected_count", session.InspectedCount, "adjusted_count", session.AdjustedCount, "actor_name", session.ActorName, "created_at", session.CreatedAt, "items", detailsByReference[session.Reference]))
	}
	return result, nil
}

func (s *InventoryService) ListMovements(outletID, itemID string, limit int) ([]model.InventoryStockMovement, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	var rows []model.InventoryStockMovement
	err := s.db.Table("ac_inventory_stock_movement ism").
		Select("ism.*, COALESCE(u.usr_nama, pg.pg_nama, 'Sistem') AS actor_name").
		Joins("LEFT JOIN ac_user u ON ism.ism_actor_type = 'user' AND BINARY ism.ism_actor_id = BINARY CAST(u.usr_id AS CHAR)").
		Joins("LEFT JOIN ac_pegawai pg ON ism.ism_actor_type = 'pegawai' AND BINARY ism.ism_actor_id = BINARY pg.pg_id").
		Where("ism.ism_outlet = ? AND ism.ism_item_id = ?", outletID, itemID).
		Order("ism.ism_created DESC").Limit(limit).Scan(&rows).Error
	return rows, err
}

func (s *InventoryService) ListAllMovements(outletID, movementType, startDate, endDate string, limit int) ([]map[string]any, error) {
	if limit <= 0 || limit > 500 {
		limit = 300
	}
	db := s.db.Table("ac_inventory_stock_movement ism").
		Select("ism.ism_id AS id, ism.ism_item_id AS item_id, ism.ism_type AS type, ism.ism_quantity AS quantity, ism.ism_input_quantity AS input_quantity, ism.ism_input_unit AS input_unit, ism.ism_stock_before AS stock_before, ism.ism_stock_after AS stock_after, ism.ism_note AS note, ism.ism_purchase_total AS purchase_total, ism.ism_unit_cost AS unit_cost, ism.ism_actor_id AS actor_id, ism.ism_actor_type AS actor_type, COALESCE(u.usr_nama, pg.pg_nama, 'Sistem') AS actor_name, ism.ism_reference AS reference, ism.ism_supplier AS supplier, ism.ism_expense_id AS expense_id, ism.ism_created AS created_at, ii.ii_name AS item_name, ii.ii_unit AS item_unit, ii.ii_category_id AS category_id, ic.ic_name AS category_name").
		Joins("JOIN ac_inventory_item ii ON ii.ii_id = ism.ism_item_id").
		Joins("LEFT JOIN ac_inventory_category ic ON ic.ic_id = ii.ii_category_id").
		Joins("LEFT JOIN ac_user u ON ism.ism_actor_type = 'user' AND BINARY ism.ism_actor_id = BINARY CAST(u.usr_id AS CHAR)").
		Joins("LEFT JOIN ac_pegawai pg ON ism.ism_actor_type = 'pegawai' AND BINARY ism.ism_actor_id = BINARY pg.pg_id").
		Where("ism.ism_outlet = ?", outletID)
	if movementType != "" {
		if movementType == "adjustment" {
			db = db.Where("ism.ism_type IN ?", []string{"set", "opname"})
		} else if movementType == "in" {
			// Stok awal dihitung sebagai stok masuk (sama dengan laporan PDF).
			db = db.Where("ism.ism_type IN ?", []string{"in", "initial"})
		} else if movementType == "out" {
			db = db.Where("ism.ism_type = ?", movementType)
		} else {
			return nil, fmt.Errorf("tipe riwayat tidak valid")
		}
	}
	if startDate != "" {
		start, err := time.Parse("2006-01-02", startDate)
		if err != nil {
			return nil, fmt.Errorf("tanggal mulai tidak valid")
		}
		db = db.Where("ism.ism_created >= ?", start)
	}
	if endDate != "" {
		end, err := time.Parse("2006-01-02", endDate)
		if err != nil {
			return nil, fmt.Errorf("tanggal selesai tidak valid")
		}
		db = db.Where("ism.ism_created < ?", end.AddDate(0, 0, 1))
	}
	var rows []map[string]any
	return rows, db.Order("ism.ism_created DESC").Limit(limit).Find(&rows).Error
}

func (s *InventoryService) Analytics(outletID, startDate, endDate string) (map[string]any, error) {
	base := s.db.Table("ac_inventory_stock_movement ism").
		Joins("JOIN ac_inventory_item ii ON ii.ii_id = ism.ism_item_id").
		Joins("LEFT JOIN ac_inventory_category ic ON ic.ic_id = ii.ii_category_id").
		Where("ism.ism_outlet = ?", outletID)
	if startDate != "" {
		start, err := time.Parse("2006-01-02", startDate)
		if err != nil {
			return nil, fmt.Errorf("tanggal mulai tidak valid")
		}
		base = base.Where("ism.ism_created >= ?", start)
	}
	if endDate != "" {
		end, err := time.Parse("2006-01-02", endDate)
		if err != nil {
			return nil, fmt.Errorf("tanggal selesai tidak valid")
		}
		base = base.Where("ism.ism_created < ?", end.AddDate(0, 0, 1))
	}

	type summaryRow struct {
		Total         int64   `json:"total"`
		Incoming      int64   `json:"incoming"`
		Outgoing      int64   `json:"outgoing"`
		Adjustments   int64   `json:"adjustments"`
		PurchaseTotal float64 `json:"purchase_total"`
	}
	var summary summaryRow
	if err := base.Session(&gorm.Session{}).
		Select("COUNT(*) AS total, COALESCE(SUM(CASE WHEN ism.ism_type IN ('initial','in') THEN 1 ELSE 0 END), 0) AS incoming, COALESCE(SUM(CASE WHEN ism.ism_type = 'out' THEN 1 ELSE 0 END), 0) AS outgoing, COALESCE(SUM(CASE WHEN ism.ism_type IN ('set','opname') THEN 1 ELSE 0 END), 0) AS adjustments, COALESCE(SUM(CASE WHEN ism.ism_type IN ('initial','in') THEN ism.ism_purchase_total ELSE 0 END), 0) AS purchase_total").
		Scan(&summary).Error; err != nil {
		return nil, err
	}

	type categoryUnitRow struct {
		CategoryID      string  `json:"category_id"`
		CategoryName    string  `json:"category_name"`
		Unit            string  `json:"unit"`
		ActivityCount   int64   `json:"activity_count"`
		IncomingCount   int64   `json:"incoming_count"`
		OutgoingCount   int64   `json:"outgoing_count"`
		AdjustmentCount int64   `json:"adjustment_count"`
		IncomingQty     float64 `json:"incoming_quantity"`
		OutgoingQty     float64 `json:"outgoing_quantity"`
	}
	var categoryUnits []categoryUnitRow
	if err := base.Session(&gorm.Session{}).
		Select("ii.ii_category_id AS category_id, COALESCE(ic.ic_name, 'Tanpa kategori') AS category_name, ii.ii_unit AS unit, COUNT(*) AS activity_count, SUM(CASE WHEN ism.ism_type IN ('initial','in') THEN 1 ELSE 0 END) AS incoming_count, SUM(CASE WHEN ism.ism_type = 'out' THEN 1 ELSE 0 END) AS outgoing_count, SUM(CASE WHEN ism.ism_type IN ('set','opname') THEN 1 ELSE 0 END) AS adjustment_count, COALESCE(SUM(CASE WHEN ism.ism_type IN ('initial','in') THEN ism.ism_quantity ELSE 0 END), 0) AS incoming_quantity, COALESCE(SUM(CASE WHEN ism.ism_type = 'out' THEN ism.ism_quantity ELSE 0 END), 0) AS outgoing_quantity").
		Group("ii.ii_category_id, ic.ic_name, ii.ii_unit").
		Order("activity_count DESC, category_name ASC").Scan(&categoryUnits).Error; err != nil {
		return nil, err
	}

	type itemRow struct {
		ItemID           string  `json:"item_id"`
		ItemName         string  `json:"item_name"`
		ItemStatus       int64   `json:"item_status"`
		CategoryName     string  `json:"category_name"`
		Unit             string  `json:"unit"`
		OutgoingCount    int64   `json:"outgoing_count"`
		OutgoingQuantity float64 `json:"outgoing_quantity"`
	}
	var topItems []itemRow
	if err := base.Session(&gorm.Session{}).
		Select("ii.ii_id AS item_id, ii.ii_name AS item_name, ii.ii_status AS item_status, COALESCE(ic.ic_name, 'Tanpa kategori') AS category_name, ii.ii_unit AS unit, SUM(CASE WHEN ism.ism_type = 'out' THEN 1 ELSE 0 END) AS outgoing_count, COALESCE(SUM(CASE WHEN ism.ism_type = 'out' THEN ism.ism_quantity ELSE 0 END), 0) AS outgoing_quantity").
		Group("ii.ii_id, ii.ii_name, ii.ii_status, ic.ic_name, ii.ii_unit").
		Having("SUM(CASE WHEN ism.ism_type = 'out' THEN 1 ELSE 0 END) > 0").
		Order("outgoing_count DESC, outgoing_quantity DESC").Limit(10).Scan(&topItems).Error; err != nil {
		return nil, err
	}

	var inventoryValue float64
	if err := s.db.Model(&model.InventoryItem{}).Select("COALESCE(SUM(ii_stock * ii_average_unit_cost),0)").Where("ii_outlet = ? AND ii_status = 1", outletID).Scan(&inventoryValue).Error; err != nil {
		return nil, err
	}
	return map[string]any{
		"summary":         summary,
		"inventory_value": inventoryValue,
		"category_units":  categoryUnits,
		"top_items":       topItems,
	}, nil
}
func (s *InventoryService) GetSetting(outletID string) (model.InventorySetting, error) {
	if err := s.ensureDefaults(outletID); err != nil {
		return model.InventorySetting{}, err
	}
	var setting model.InventorySetting
	return setting, s.db.Where("is_outlet = ?", outletID).First(&setting).Error
}
func (s *InventoryService) SaveSetting(setting model.InventorySetting) error {
	if err := s.ensureDefaults(setting.OutletID); err != nil {
		return err
	}
	if setting.ReminderHour < 0 || setting.ReminderHour > 23 || setting.ReminderMinute < 0 || setting.ReminderMinute > 59 {
		return fmt.Errorf("jam pengingat tidak valid")
	}
	setting.ReminderFrequency = strings.ToLower(strings.TrimSpace(setting.ReminderFrequency))
	if setting.ReminderFrequency != "harian" && setting.ReminderFrequency != "mingguan" && setting.ReminderFrequency != "bulanan" {
		return fmt.Errorf("frekuensi pengingat tidak valid")
	}
	return s.db.Transaction(func(tx *gorm.DB) error {
		var outlet model.Outlet
		if err := tx.Where("ot_id = ?", setting.OutletID).First(&outlet).Error; err != nil {
			return fmt.Errorf("outlet tidak ditemukan")
		}
		_, _, next := inventoryReminderSchedule(time.Now().In(outlet.GetLocation()), setting)
		updates := map[string]any{
			"is_reminder_enabled":   setting.ReminderEnabled,
			"is_reminder_frequency": setting.ReminderFrequency,
			"is_reminder_day":       setting.ReminderDay,
			"is_reminder_hour":      setting.ReminderHour,
			"is_reminder_minute":    setting.ReminderMinute,
			"is_next_reminder_at":   next,
		}
		return tx.Model(&model.InventorySetting{}).Where("is_outlet = ?", setting.OutletID).Updates(updates).Error
	})
}

// SetItemPhoto menyimpan path foto barang.
func (s *InventoryService) SetItemPhoto(outletID, itemID, photo string) error {
	result := s.db.Model(&model.InventoryItem{}).Where("ii_id = ? AND ii_outlet = ?", itemID, outletID).Update("ii_photo", photo)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return fmt.Errorf("barang tidak ditemukan")
	}
	return nil
}
