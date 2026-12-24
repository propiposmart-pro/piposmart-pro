package admin

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrDeletionConflict = errors.New("data transaksi berubah; muat ulang pratinjau")

type transactionSnapshot struct {
	Order    model.Transaksi         `json:"order"`
	Details  []model.DetailTransaksi `json:"details"`
	Items    []model.ItemTransaksi   `json:"items"`
	Payments []model.DPTransaksi     `json:"payments"`
	Logs     []model.LogTransaksi    `json:"logs"`
}

type DeletionPreview struct {
	Invoice       string   `json:"invoice"`
	OutletID      string   `json:"outlet_id"`
	OutletName    string   `json:"outlet_name"`
	CustomerName  string   `json:"customer_name"`
	Total         float64  `json:"total"`
	Paid          float64  `json:"paid"`
	OrderStatus   string   `json:"order_status"`
	PaymentStatus string   `json:"payment_status"`
	DetailCount   int      `json:"detail_count"`
	PaymentCount  int      `json:"payment_count"`
	Fingerprint   string   `json:"fingerprint"`
	Blockers      []string `json:"blockers"`
}

func validDeletionReason(reason string) bool {
	n := utf8.RuneCountInString(strings.TrimSpace(reason))
	return n >= 5 && n <= 500
}

func loadTransactionSnapshot(tx *gorm.DB, outlet, invoice string) (transactionSnapshot, error) {
	var s transactionSnapshot
	err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("tr_id = ? AND tr_outlet = ?", invoice, outlet).First(&s.Order).Error
	if err != nil {
		return s, err
	}
	for _, part := range []struct {
		rows          interface{}
		column, order string
	}{
		{&s.Details, "dtr_transaksi", "dtr_id"}, {&s.Items, "itr_transaksi", "itr_id"},
		{&s.Payments, "dptr_transaksi", "dptr_id"}, {&s.Logs, "lr_transaksi", "lr_id"},
	} {
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where(part.column+" = ?", invoice).Order(part.order).Find(part.rows).Error; err != nil {
			return s, err
		}
	}
	return s, nil
}

func snapshotFingerprint(s transactionSnapshot) (string, string, error) {
	b, err := json.Marshal(s)
	if err != nil {
		return "", "", err
	}
	h := sha256.Sum256(b)
	return string(b), hex.EncodeToString(h[:]), nil
}

func deletionBlockers(tx *gorm.DB, invoice string, payments []model.DPTransaksi) ([]string, error) {
	blockers := []string{}
	for _, check := range []struct{ table, column, label string }{
		{"ac_customer_deposit_ledger", "cdl_reference", "Transaksi memakai deposit pelanggan."},
		{"ac_inventory_stock_movement", "ism_reference", "Transaksi memiliki pergerakan stok."},
		{"ac_nobu_payment_transactions", "npt_order_id", "Transaksi memiliki pembayaran gateway/QRIS Nobu."},
		{"ac_owner_payables", "op_order_id", "Transaksi terkait settlement pembayaran."},
	} {
		var count int64
		if err := tx.Table(check.table).Where(check.column+" = ?", invoice).Count(&count).Error; err != nil {
			return nil, err
		}
		if count > 0 {
			blockers = append(blockers, check.label)
		}
	}
	for _, p := range payments {
		if strings.HasPrefix(p.MetodePembayaranID, "DEPOSIT_") {
			blockers = append(blockers, "Pembayaran deposit perlu direkonsiliasi terlebih dahulu.")
			break
		}
	}
	return blockers, nil
}

func deletionPreview(tx *gorm.DB, s transactionSnapshot) (*DeletionPreview, error) {
	var outlet model.Outlet
	if err := tx.First(&outlet, "ot_id = ?", s.Order.OutletID).Error; err != nil {
		return nil, err
	}
	var customer model.Pelanggan
	if err := tx.First(&customer, "pl_id = ?", s.Order.PelangganID).Error; err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, err
	}
	_, hash, err := snapshotFingerprint(s)
	if err != nil {
		return nil, err
	}
	blockers, err := deletionBlockers(tx, s.Order.ID, s.Payments)
	if err != nil {
		return nil, err
	}
	paid := 0.0
	for _, p := range s.Payments {
		paid += p.JumlahDP
	}
	return &DeletionPreview{Invoice: s.Order.ID, OutletID: outlet.ID, OutletName: outlet.Nama, CustomerName: customer.Nama, Total: s.Order.Total, Paid: paid, OrderStatus: s.Order.StatusOrder, PaymentStatus: s.Order.StatusPembayaran, DetailCount: len(s.Details), PaymentCount: len(s.Payments), Fingerprint: hash, Blockers: blockers}, nil
}

func (s *AdminTransactionService) PreviewDeletion(outlet, invoice string) (*DeletionPreview, error) {
	var preview *DeletionPreview
	err := s.db.Transaction(func(tx *gorm.DB) error {
		data, err := loadTransactionSnapshot(tx, outlet, invoice)
		if err != nil {
			return err
		}
		preview, err = deletionPreview(tx, data)
		return err
	})
	return preview, err
}

func (s *AdminTransactionService) DeleteTransaction(outlet, invoice, reason, expected, actor string) (*model.TransactionDeletion, error) {
	if !validDeletionReason(reason) || strings.TrimSpace(actor) == "" {
		return nil, errors.New("alasan wajib 5–500 karakter dan admin harus valid")
	}
	var backup model.TransactionDeletion
	err := s.db.Transaction(func(tx *gorm.DB) error {
		data, err := loadTransactionSnapshot(tx, outlet, invoice)
		if err != nil {
			return err
		}
		preview, err := deletionPreview(tx, data)
		if err != nil {
			return err
		}
		if expected == "" || expected != preview.Fingerprint {
			return ErrDeletionConflict
		}
		if len(preview.Blockers) > 0 {
			return errors.New(strings.Join(preview.Blockers, " "))
		}
		snapshot, _, err := snapshotFingerprint(data)
		if err != nil {
			return err
		}
		backup = model.TransactionDeletion{ID: uuid.NewString(), OutletID: outlet, Invoice: invoice, CustomerName: preview.CustomerName, Total: preview.Total, Paid: preview.Paid, OrderStatus: preview.OrderStatus, PaymentStatus: preview.PaymentStatus, Reason: strings.TrimSpace(reason), DeletedBy: actor, CreatedAt: time.Now(), Snapshot: snapshot}
		if err := tx.Create(&backup).Error; err != nil {
			return err
		}
		for _, part := range []struct {
			model  interface{}
			column string
		}{
			{&model.LogTransaksi{}, "lr_transaksi"}, {&model.ItemTransaksi{}, "itr_transaksi"}, {&model.DetailTransaksi{}, "dtr_transaksi"}, {&model.DPTransaksi{}, "dptr_transaksi"},
		} {
			if err := tx.Where(part.column+" = ?", invoice).Delete(part.model).Error; err != nil {
				return err
			}
		}
		// Pengeluaran "Pengembalian pembatalan" dicatat dengan nomor transaksi
		// sebagai sumbernya. Ikut dihapus agar transaksi yang dihapus benar-benar
		// tidak meninggalkan catatan di laporan pengeluaran.
		if err := tx.Where("pg_outlet = ? AND pg_source_type = ? AND pg_source_id = ?", outlet, "transaksi_batal", invoice).
			Delete(&model.Pengeluaran{}).Error; err != nil {
			return err
		}
		result := tx.Where("tr_id = ? AND tr_outlet = ?", invoice, outlet).Delete(&model.Transaksi{})
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected != 1 {
			return ErrDeletionConflict
		}
		return nil
	})
	if err == nil {
		refreshDeletedTransaction(outlet, invoice)
	}
	return &backup, err
}

func (s *AdminTransactionService) DeletionHistory(outlet string) ([]model.TransactionDeletion, error) {
	rows := []model.TransactionDeletion{}
	query := s.db.Omit("Snapshot")
	if outlet != "" {
		query = query.Where("outlet_id = ?", outlet)
	}
	err := query.Order("created_at DESC").Limit(50).Find(&rows).Error
	return rows, err
}

func (s *AdminTransactionService) RestoreTransaction(outlet, id, reason, actor string) (*model.TransactionDeletion, error) {
	if !validDeletionReason(reason) || strings.TrimSpace(actor) == "" {
		return nil, errors.New("alasan pemulihan wajib 5–500 karakter")
	}
	var backup model.TransactionDeletion
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND outlet_id = ?", id, outlet).First(&backup).Error; err != nil {
			return err
		}
		if backup.RestoredAt != nil {
			return errors.New("transaksi sudah dipulihkan")
		}
		var data transactionSnapshot
		if err := json.Unmarshal([]byte(backup.Snapshot), &data); err != nil {
			return err
		}
		if data.Order.ID != backup.Invoice || data.Order.OutletID != outlet {
			return errors.New("backup transaksi tidak cocok")
		}
		// Lock the outlet while validating recovery; never recreate removed master data.
		var o model.Outlet
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).First(&o, "ot_id = ?", outlet).Error; err != nil {
			return err
		}
		var count int64
		if err := tx.Model(&model.Transaksi{}).Where("tr_id = ?", backup.Invoice).Count(&count).Error; err != nil {
			return err
		}
		if count != 0 {
			return errors.New("invoice sudah ada; pemulihan dibatalkan")
		}
		for _, ref := range []struct{ table, column, value string }{{"ac_pelanggan", "pl_id", data.Order.PelangganID}} {
			if err := tx.Table(ref.table).Where(ref.column+" = ?", ref.value).Count(&count).Error; err != nil {
				return err
			}
			if count != 1 {
				return errors.New("data pelanggan sudah dihapus; backup tidak dapat dipulihkan")
			}
		}
		for _, d := range data.Details {
			if err := tx.Model(&model.JenisProduk{}).Where("jp_id = ?", d.ProductID).Count(&count).Error; err != nil {
				return err
			}
			if count != 1 {
				return errors.New("layanan asal sudah dihapus; backup tidak dapat dipulihkan")
			}
		}
		for _, p := range data.Payments {
			if p.MetodePembayaranID == "" {
				continue
			}
			if err := tx.Model(&model.MetodePembayaran{}).Where("mp_id = ? AND mp_outlet = ?", p.MetodePembayaranID, outlet).Count(&count).Error; err != nil {
				return err
			}
			if count != 1 {
				return errors.New("metode pembayaran asal sudah dihapus; backup tidak dapat dipulihkan")
			}
		}
		blockers, err := deletionBlockers(tx, backup.Invoice, data.Payments)
		if err != nil {
			return err
		}
		if len(blockers) > 0 {
			return errors.New("invoice sudah memiliki relasi keuangan atau stok; pemulihan perlu diperiksa")
		}
		if err := tx.Omit(clause.Associations).Create(&data.Order).Error; err != nil {
			return err
		}
		for _, rows := range []struct {
			n     int
			value interface{}
		}{{len(data.Details), &data.Details}, {len(data.Items), &data.Items}, {len(data.Payments), &data.Payments}, {len(data.Logs), &data.Logs}} {
			if rows.n > 0 {
				if err := tx.Omit(clause.Associations).Create(rows.value).Error; err != nil {
					return err
				}
			}
		}
		now := time.Now()
		backup.RestoredAt = &now
		backup.RestoredBy = actor
		backup.RestoreReason = strings.TrimSpace(reason)
		return tx.Model(&backup).Updates(map[string]interface{}{"restored_at": now, "restored_by": actor, "restore_reason": backup.RestoreReason}).Error
	})
	if err == nil {
		refreshDeletedTransaction(outlet, backup.Invoice)
	}
	return &backup, err
}

func refreshDeletedTransaction(outlet, invoice string) {
	database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outlet), fmt.Sprintf("outlet:profile:%s", outlet), fmt.Sprintf("pelanggan:list:v2:%s", outlet))
	for _, pattern := range []string{"status:counts:%s:*", "status:aggregated:%s:*", "status:list:%s:*", "summary:aggregated*:%s", "finance:*:%s:*"} {
		database.ClearCacheByPattern(fmt.Sprintf(pattern, outlet))
	}
	utils.AppHub.BroadcastToOutlet(outlet, map[string]interface{}{"type": "ORDER_UPDATED", "message": "Daftar transaksi diperbarui oleh admin.", "payload": map[string]interface{}{"id": invoice}})
}
