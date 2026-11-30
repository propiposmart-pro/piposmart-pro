package admin

import (
	"piposmart/internal/model"
	"encoding/json"
	"errors"
	"fmt"
	"github.com/google/uuid"
	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
	"os"
	"strings"
	"testing"
	"time"
)

func TestTransactionDeletionReason(t *testing.T) {
	for _, value := range []string{"", "   ", "abcd", strings.Repeat("a", 501)} {
		if validDeletionReason(value) {
			t.Fatalf("invalid reason accepted: %d", len(value))
		}
	}
	if !validDeletionReason("Permintaan owner: transaksi duplikat") {
		t.Fatal("valid audit reason rejected")
	}
}

func TestTransactionDeletionRecoveryIntegration(t *testing.T) {
	dsn := os.Getenv("DELETION_TEST_DSN")
	if dsn == "" {
		t.Skip("DELETION_TEST_DSN not set")
	}
	db, err := gorm.Open(mysql.Open(dsn), &gorm.Config{Logger: logger.Default.LogMode(logger.Silent)})
	if err != nil {
		t.Fatal(err)
	}
	var databaseName string
	if err := db.Raw("SELECT DATABASE()").Scan(&databaseName).Error; err != nil || databaseName != "piposmart_dev_db" {
		t.Fatal("staging database required")
	}
	if err := db.Set("gorm:table_options", "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci").AutoMigrate(&model.TransactionDeletion{}); err != nil {
		t.Fatal(err)
	}
	tx := db.Begin()
	if tx.Error != nil {
		t.Fatal(tx.Error)
	}
	defer tx.Rollback()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	suffix := fmt.Sprint(time.Now().UnixNano() % 1000000000)
	outlet := model.Outlet{ID: "DEL" + suffix, UserID: 54, Nama: "Deletion fixture", Koin: 42, TrialExpiresAt: time.Now()}
	must(tx.Create(&outlet).Error)
	customer := model.Pelanggan{ID: "PC" + suffix, OutletID: outlet.ID, Nama: "Recovery test"}
	must(tx.Create(&customer).Error)
	product := model.JenisProduk{ID: "JP" + suffix, Nama: "Laundry fixture", Harga: 5500}
	must(tx.Create(&product).Error)
	order := model.Transaksi{ID: "TRX/" + outlet.ID + "/0001", OutletID: outlet.ID, PelangganID: customer.ID, Total: 15400, TotalKotor: 15400, StatusOrder: "Selesai", StatusPembayaran: "Lunas"}
	must(tx.Create(&order).Error)
	detail := model.DetailTransaksi{ID: "D" + suffix, TransaksiID: order.ID, ProductID: product.ID, NamaLayanan: product.Nama, Harga: 5500, Qty: 2.8, Subtotal: 15400}
	must(tx.Create(&detail).Error)
	payment := model.DPTransaksi{ID: "P" + suffix, TransaksiID: order.ID, JumlahDP: 15400, TanggalDP: time.Now()}
	must(tx.Create(&payment).Error)
	item := model.ItemTransaksi{ID: "I" + suffix, TransaksiID: order.ID, ItemID: "legacy", Qty: 1}
	must(tx.Create(&item).Error)
	log := model.LogTransaksi{ID: "L" + suffix, TransaksiID: order.ID, Scope: "header", Field: "payment"}
	must(tx.Create(&log).Error)
	svc := NewAdminTransactionService(tx)
	preview, err := svc.PreviewDeletion(outlet.ID, order.ID)
	must(err)
	if preview.Paid != 15400 || preview.CustomerName != customer.Nama || len(preview.Blockers) != 0 {
		t.Fatal("incorrect preview", preview)
	}
	if _, err := svc.PreviewDeletion("other-outlet", order.ID); !errors.Is(err, gorm.ErrRecordNotFound) {
		t.Fatal("outlet isolation failed", err)
	}
	if _, err := svc.DeleteTransaction(outlet.ID, order.ID, "  ", preview.Fingerprint, "admin-test"); err == nil {
		t.Fatal("missing reason accepted")
	}
	// A payment or status change after preview must invalidate confirmation.
	must(tx.Model(&order).Update("tr_total", 15500).Error)
	if _, err := svc.DeleteTransaction(outlet.ID, order.ID, "Customer request", preview.Fingerprint, "admin-test"); !errors.Is(err, ErrDeletionConflict) {
		t.Fatal("stale preview accepted", err)
	}
	must(tx.Model(&order).Update("tr_total", 15400).Error)
	preview, err = svc.PreviewDeletion(outlet.ID, order.ID)
	must(err)
	// External accounting links always block deletion.
	for _, ref := range []struct{ table, pk, column string }{
		{"ac_nobu_payment_transactions", "npt_id", "npt_order_id"},
		{"ac_owner_payables", "op_id", "op_order_id"},
		{"ac_customer_deposit_ledger", "cdl_id", "cdl_reference"},
		{"ac_inventory_stock_movement", "ism_id", "ism_reference"},
	} {
		id := uuid.NewString()
		fields := map[string]interface{}{ref.pk: id, ref.column: order.ID}
		if ref.table == "ac_nobu_payment_transactions" {
			fields["npt_partner_reference_no"] = "D" + suffix
		}
		if ref.table == "ac_owner_payables" {
			fields["op_payment_id"] = "D" + suffix
		}
		must(tx.Table(ref.table).Create(fields).Error)
		p, err := svc.PreviewDeletion(outlet.ID, order.ID)
		must(err)
		if len(p.Blockers) == 0 {
			t.Fatal("missing blocker", ref.table)
		}
		if _, err := svc.DeleteTransaction(outlet.ID, order.ID, "Customer request", p.Fingerprint, "admin-test"); err == nil {
			t.Fatal("linked transaction deleted", ref.table)
		}
		must(tx.Table(ref.table).Where(ref.pk+" = ?", id).Delete(map[string]interface{}{}).Error)
	}
	// A failure persisting backup must not delete the order.
	must(tx.Callback().Create().Before("gorm:create").Register("test:backup_failure", func(db *gorm.DB) {
		if db.Statement.Table == "ac_transaction_deletions" {
			db.AddError(errors.New("simulated backup failure"))
		}
	}))
	_, failure := svc.DeleteTransaction(outlet.ID, order.ID, "Customer request", preview.Fingerprint, "admin-test")
	must(tx.Callback().Create().Remove("test:backup_failure"))
	if failure == nil {
		t.Fatal("backup failure ignored")
	}
	var count int64
	must(tx.Model(&model.Transaksi{}).Where("tr_id = ?", order.ID).Count(&count).Error)
	if count != 1 {
		t.Fatal("order lost on backup failure")
	}
	backup, err := svc.DeleteTransaction(outlet.ID, order.ID, "Customer request", preview.Fingerprint, "admin-test")
	must(err)
	for _, part := range []struct {
		m   interface{}
		col string
	}{{&model.Transaksi{}, "tr_id"}, {&model.DetailTransaksi{}, "dtr_transaksi"}, {&model.ItemTransaksi{}, "itr_transaksi"}, {&model.DPTransaksi{}, "dptr_transaksi"}, {&model.LogTransaksi{}, "lr_transaksi"}} {
		must(tx.Model(part.m).Where(part.col+" = ?", order.ID).Count(&count).Error)
		if count != 0 {
			t.Fatal("orphan remains", part.col)
		}
	}
	history, err := svc.DeletionHistory(outlet.ID)
	must(err)
	if len(history) != 1 || history[0].Snapshot != "" {
		t.Fatal("history leaked snapshot or lost audit")
	}
	b, err := json.Marshal(backup)
	must(err)
	if strings.Contains(string(b), "snapshot") || strings.Contains(string(b), "dtr_transaksi") {
		t.Fatal("backup data leaked to client")
	}
	if _, err := svc.RestoreTransaction("other-outlet", backup.ID, "Restore request", "admin-test"); !errors.Is(err, gorm.ErrRecordNotFound) {
		t.Fatal("cross-outlet restore accepted")
	}
	// An invoice collision must not overwrite another order.
	must(tx.Create(&order).Error)
	if _, err := svc.RestoreTransaction(outlet.ID, backup.ID, "Restore request", "admin-test"); err == nil {
		t.Fatal("restore overwrote existing invoice")
	}
	must(tx.Where("tr_id = ?", order.ID).Delete(&model.Transaksi{}).Error)
	restored, err := svc.RestoreTransaction(outlet.ID, backup.ID, "Owner corrected request", "admin-restore")
	must(err)
	if restored.RestoredAt == nil || restored.RestoredBy != "admin-restore" {
		t.Fatal("restore audit missing")
	}
	var got model.Transaksi
	must(tx.First(&got, "tr_id = ?", order.ID).Error)
	if got.Total != 15400 || got.StatusPembayaran != "Lunas" {
		t.Fatal("order was not restored exactly")
	}
	var dp model.DPTransaksi
	must(tx.First(&dp, "dptr_id = ?", payment.ID).Error)
	if dp.JumlahDP != 15400 {
		t.Fatal("payment lost")
	}
	var unchanged model.Outlet
	must(tx.First(&unchanged, "ot_id = ?", outlet.ID).Error)
	if unchanged.Koin != 42 {
		t.Fatal("coin balance changed")
	}
	if _, err := svc.RestoreTransaction(outlet.ID, backup.ID, "Duplicate restore", "admin-test"); err == nil {
		t.Fatal("duplicate restore accepted")
	}
}
