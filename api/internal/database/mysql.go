package database

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"strconv"
	"strings"
	"time"

	"gorm.io/driver/mysql"
	"gorm.io/gorm"
)

// ReadDB is optional and used only by read-heavy report routes.
var ReadDB *gorm.DB

// withSessionTimeZone menambahkan time_zone WIB (+07:00) ke DSN supaya berlaku
// di SEMUA koneksi pool. DSN sengaja tidak di-parse lalu ditulis ulang: itu
// mengubah loc=Local menjadi loc=WIB (nama zona buatan di main) yang tidak
// dikenal driver.
func withSessionTimeZone(dsn string) string {
	// Cari "?" setelah "/" terakhir, karena password bisa memuat "?".
	query := dsn[strings.LastIndex(dsn, "/")+1:]
	if strings.Contains(query, "time_zone=") {
		return dsn
	}
	sep := "?"
	if strings.Contains(query, "?") {
		sep = "&"
	}
	return dsn + sep + "time_zone=%27%2B07%3A00%27"
}

func InitDB(dsn string) (*gorm.DB, error) {
	db, err := gorm.Open(mysql.Open(withSessionTimeZone(dsn)), &gorm.Config{
		DisableForeignKeyConstraintWhenMigrating: true,
	})
	if err != nil {
		return nil, err
	}

	// Batasi pool agar lonjakan request tidak menghabiskan koneksi MySQL
	// (default server 151).
	sqlDB, err := db.DB()
	if err != nil {
		return nil, err
	}
	// Bisa dinaikkan lewat env saat trafik naik tanpa deploy ulang kode.
	sqlDB.SetMaxOpenConns(envInt("DB_MAX_OPEN_CONNS", 50))
	sqlDB.SetMaxIdleConns(envInt("DB_MAX_IDLE_CONNS", 10))
	sqlDB.SetConnMaxLifetime(30 * time.Minute)
	sqlDB.SetConnMaxIdleTime(5 * time.Minute)

	fmt.Println("🚀 Running Auto Migration...")
	// Paksa setiap tabel baru dibuat dengan collation utf8mb4_unicode_ci,
	// menyamai tabel-tabel lama. Tanpa ini, AutoMigrate memakai default
	// database (di MySQL 8/9 = utf8mb4_0900_ai_ci) sehingga tabel baru beda
	// collation → JOIN lintas-tabel gagal "Illegal mix of collations".
	migrator := db.Set(
		"gorm:table_options",
		"ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",
	)
	err = migrator.AutoMigrate(
		&model.SupportConversation{},
		&model.SupportMessage{},
		&model.SupportWebToken{},
		&model.SystemConfig{},
		&model.MasterLoginKey{},
		&model.MasterLoginAudit{},
		&model.User{},
		&model.TransaksiSeq{},
		&model.Outlet{},
		&model.Plan{},
		&model.PlanProduct{},
		&model.SubscriptionPurchase{},
		&model.PaymentOrder{},
		&model.PaymentBankAccount{},
		&model.TopupPackage{},
		&model.Wallet{},
		&model.MembershipReminder{},
		&model.WalletEntry{},
		&model.OutletHistoryNama{}, // Riwayat perubahan nama outlet
		&model.Role{},
		&model.DataMigration{},
		&model.Pegawai{},
		&model.PegawaiOutletAccess{},
		&model.PegawaiHistory{},
		&model.SalaryConfig{},
		&model.AttendanceConfiguration{},
		&model.AttendanceRecord{},
		&model.AttendanceOvertime{},
		&model.AttendanceLeave{},
		&model.AttendanceHoliday{},
		&model.PayrollPeriod{},
		&model.PayrollItem{},
		&model.PayrollItemComponent{},
		&model.PayrollPayment{},
		&model.PayrollItemSnapshot{},
		&model.Pelanggan{},
		&model.CustomerDepositAccount{},
		&model.CustomerDepositTopup{},
		&model.CustomerDepositAdjustment{},
		&model.CustomerDepositLedger{},
		&model.Parfum{},
		&model.Rak{},
		&model.Diskon{},
		&model.MetodePembayaran{},
		&model.Item{},
		&model.KategoriPengeluaran{}, // Ditambahkan jika sebelumnya tertinggal
		&model.Pengeluaran{},

		// --- SISTEM NOTIFIKASI (NORMALIZED) ---
		&model.NotifMaster{},   // Tabel ac_notif_master
		&model.NotifReceiver{}, // Tabel ac_notif_receiver
		&model.NotifEvent{},
		&model.NotifTemplate{},
		&model.LifecycleEvent{},
		&model.LifecycleAutomationRun{},
		&model.LifecycleAutomationRule{},
		&model.PushToken{},

		// --- LAYANAN & PRODUK ---
		&model.Layanan{},
		&model.JenisProduk{},

		// --- TRANSAKSI ---
		&model.Transaksi{},
		&model.DetailTransaksi{},
		&model.ItemTransaksi{},
		&model.DPTransaksi{},
		&model.LogTransaksi{},
		&model.NobuPaymentTransaction{},
		&model.NobuProviderEvent{},
		&model.NobuCallbackToken{},
		&model.NobuCallbackAudit{},
		&model.OwnerPayable{},
		&model.NobuFundLedger{},
		&model.SettlementBatch{},
		&model.SettlementItem{},
		&model.ReconciliationRecord{},
		&model.NotaSetting{},
		&model.OTPRequestLog{},
		&model.EmailDispatchLog{},
		&model.AdminRole{}, // Harus sebelum Admin karena Admin punya FK ke AdminRole
		&model.Admin{},
		&model.DeviceSession{},
		&model.TransactionDeletion{},
		&model.InventoryCategory{},
		&model.InventoryItem{},
		&model.InventoryStockMovement{},
		&model.InventoryUnit{},
		&model.InventoryAdjustmentSession{},
		&model.InventoryAdjustmentDetail{},
		&model.InventorySetting{},
		&model.ContentBanner{},
		&model.Tutorial{},
		&model.LegalDocument{},
		&model.AccountDeletion{},
		&model.AppSetting{},
		&model.SalesLeadStatus{}, // Status tindak-lanjut sales (halaman Target Sales)
		&model.ResetBackup{},     // Track outlet data resets
		&model.LeadOpsSource{},
		&model.LeadOpsLead{},
		&model.LeadOpsAssignment{},
		&model.LeadOpsFollowUp{},
		&model.LeadOpsStatusHistory{},
		&model.LeadOpsOpportunity{},
		&model.FeatureRequest{},
		&model.FeatureRequestVote{},
		&model.FeatureRequestAttachment{},
		&model.FeatureRequestReply{},
		&model.FeatureRequestAudit{},
	)

	if err != nil {
		fmt.Printf("❌ Auto Migration Failed: %v\n", err)
		return nil, err
	}

	fmt.Println("✅ Auto Migration Successful!")
	if err := runTrackedDataMigrations(db); err != nil {
		return nil, fmt.Errorf("run tracked migrations: %w", err)
	}

	// --- PATCH: Pastikan master admin selalu punya adm_is_master = true ---
	// Handles kasus database lama yang sudah punya admin tapi belum ada kolom is_master
	db.Model(&model.Admin{}).Where("adm_id = ? AND adm_is_master = ?", "ADM.000001", false).
		Update("adm_is_master", true)

	// --- AUTO SEED ADMIN (If Empty) ---
	var adminCount int64
	db.Model(&model.Admin{}).Count(&adminCount)
	seedEmail := strings.TrimSpace(os.Getenv("SEED_ADMIN_EMAIL"))
	seedPassword := os.Getenv("SEED_ADMIN_PASSWORD")
	if adminCount == 0 && (seedEmail == "" || len(seedPassword) < 12) {
		fmt.Println("⚠️  Belum ada admin. Set SEED_ADMIN_EMAIL dan SEED_ADMIN_PASSWORD (min. 12 karakter) untuk membuat super admin pertama.")
	} else if adminCount == 0 {
		fmt.Println("🌱 Seeding super admin dari SEED_ADMIN_EMAIL...")
		hashedPassword, err := utils.HashPassword(seedPassword)
		if err != nil {
			return nil, fmt.Errorf("hash seed admin password: %w", err)
		}
		admin := model.Admin{
			ID:       "ADM.000001",
			Nama:     "Super Admin",
			Email:    seedEmail,
			Password: hashedPassword,
			IsMaster: true, // Super Admin punya akses penuh ke semua fitur
		}
		if err := db.Create(&admin).Error; err != nil {
			fmt.Printf("❌ Failed to seed Admin: %v\n", err)
		} else {
			fmt.Printf("✅ Super admin dibuat: %s\n", seedEmail)
		}
	}

	ensureAdminRolePermissionCompat(db)

	return db, nil
}

// InitReadDB opens an optional read-only pool. It deliberately skips
// migrations; schema changes must always be applied to the primary first.
func InitReadDB(dsn string) (*gorm.DB, error) {
	if strings.TrimSpace(dsn) == "" {
		return nil, nil
	}
	db, err := gorm.Open(mysql.Open(withSessionTimeZone(dsn)), &gorm.Config{
		DisableForeignKeyConstraintWhenMigrating: true,
	})
	if err != nil {
		return nil, err
	}
	sqlDB, err := db.DB()
	if err != nil {
		return nil, err
	}
	sqlDB.SetMaxOpenConns(envInt("READ_DB_MAX_OPEN_CONNS", 30))
	sqlDB.SetMaxIdleConns(envInt("READ_DB_MAX_IDLE_CONNS", 10))
	sqlDB.SetConnMaxLifetime(30 * time.Minute)
	sqlDB.SetConnMaxIdleTime(5 * time.Minute)
	ReadDB = db
	return db, nil
}

const normalizeRolePermissionsMigration = "20261009_normalize_role_permissions_v2"
const normalizeRolePermissionsChecksum = "sha256:role-permission-read-and-no-delete-v2"
const depositUsageReversalMigration = "20261009_deposit_usage_reversal_v1"
const depositUsageReversalChecksum = "sha256:refund-transaction-to-usage-reversal-v1"
const depositCashEventsViewMigration = "20261009_deposit_cash_events_view_v1"
const depositCashEventsViewChecksum = "sha256:deposit-cash-events-view-v1"
const payrollIDWidthMigration = "20261009_payroll_id_width_v1"
const payrollIDWidthChecksum = "sha256:payroll-id-width-36-v1"
const reportIndexesMigration = "20261208_report_indexes_v1"
const reportIndexesChecksum = "sha256:report-indexes-v1"
const listIndexesMigration = "20261208_list_indexes_v1"
const listIndexesChecksum = "sha256:list-indexes-v1"
const statusListIndexMigration = "20261215_status_list_index_v1"
const statusListIndexChecksum = "sha256:status-list-index-v1"
const orderStatusTerminologyMigration = "20261211_order_status_terminology_v1"
const orderStatusTerminologyChecksum = "sha256:order-status-terminology-v1"

const receiptOutletNameMigration = "20261221_receipt_outlet_name_sync_v1"
const receiptOutletNameChecksum = "sha256:receipt-outlet-name-sync-v1"

type migrationResult struct {
	RowsAffected int64
	RollbackData string
}

func runTrackedDataMigrations(db *gorm.DB) error {
	if err := applyTrackedMigration(db, normalizeRolePermissionsMigration, normalizeRolePermissionsChecksum, normalizeExistingRolePermissions); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, depositUsageReversalMigration, depositUsageReversalChecksum, migrateDepositUsageReversals); err != nil {
		return err
	}
	// MySQL DDL implicitly commits, so schema patches cannot share the data
	// migration transaction. They are recorded only after the DDL succeeds.
	if err := applyTrackedSchemaMigration(db, depositCashEventsViewMigration, depositCashEventsViewChecksum, createDepositCashEventsView); err != nil {
		return err
	}
	if err := applyTrackedSchemaMigration(db, payrollIDWidthMigration, payrollIDWidthChecksum, widenPayrollIDs); err != nil {
		return err
	}
	if err := applyTrackedSchemaMigration(db, reportIndexesMigration, reportIndexesChecksum, createReportIndexes); err != nil {
		return err
	}
	if err := applyTrackedSchemaMigration(db, statusListIndexMigration, statusListIndexChecksum, createStatusListIndex); err != nil {
		return err
	}
	if err := applyTrackedSchemaMigration(db, listIndexesMigration, listIndexesChecksum, createListIndexes); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, subscriptionPlanSeedMigration, subscriptionPlanSeedChecksum, seedSubscriptionPlans); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, planProductsV2Migration, planProductsV2Checksum, seedPlanProductsV2); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, planProductsV3Migration, planProductsV3Checksum, seedPlanProductsV3); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, topupPackagesMigration, topupPackagesChecksum, seedTopupPackages); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, topupSmallPackagesMigration, topupSmallPackagesChecksum, seedTopupSmallPackages); err != nil {
		return err
	}
	if err := applyTrackedMigration(db, orderStatusTerminologyMigration, orderStatusTerminologyChecksum, migrateOrderStatusTerminology); err != nil {
		return err
	}
	return applyTrackedMigration(db, receiptOutletNameMigration, receiptOutletNameChecksum, syncReceiptOutletNames)
}

// syncReceiptOutletNames menyamakan nama outlet di pengaturan nota dengan nama
// di profil outlet. Sebelum perbaikan ini, nama di profil yang diganti tidak
// ikut ke struk.
func syncReceiptOutletNames(db *gorm.DB) (migrationResult, error) {
	var ids []string
	if err := db.Raw(`SELECT c.cn_outlet FROM ac_config_nota c
		JOIN ac_outlet o ON o.ot_id = c.cn_outlet
		WHERE o.ot_nama <> '' AND c.cn_nama_outlet <> o.ot_nama`).Scan(&ids).Error; err != nil {
		return migrationResult{}, err
	}
	rollback, err := json.Marshal(ids)
	if err != nil {
		return migrationResult{}, err
	}
	if len(ids) == 0 {
		return migrationResult{RollbackData: string(rollback)}, nil
	}
	result := db.Exec(`UPDATE ac_config_nota c
		JOIN ac_outlet o ON o.ot_id = c.cn_outlet
		SET c.cn_nama_outlet = o.ot_nama
		WHERE o.ot_nama <> '' AND c.cn_nama_outlet <> o.ot_nama`)
	if result.Error != nil {
		return migrationResult{}, result.Error
	}
	return migrationResult{RowsAffected: result.RowsAffected, RollbackData: string(rollback)}, nil
}

// migrateOrderStatusTerminology permanently renames legacy order statuses in
// current transactions and their audit history. It runs once and is tracked
// in ac_data_migrations.
func migrateOrderStatusTerminology(db *gorm.DB) (migrationResult, error) {
	var rows int64
	for _, rename := range []struct{ old, current string }{
		{"Antrian", "Diterima"},
		{"Proses", "Diproses"},
		{"Siap Ambil", "Siap Diambil"},
	} {
		result := db.Exec("UPDATE ac_transaksi SET tr_status_order = ? WHERE tr_status_order = ?", rename.current, rename.old)
		if result.Error != nil {
			return migrationResult{}, result.Error
		}
		rows += result.RowsAffected
		for _, column := range []string{"lr_old_value", "lr_new_value"} {
			result = db.Exec("UPDATE ac_log_transaksi SET "+column+" = ? WHERE lr_field = 'status_order' AND "+column+" = ?", rename.current, rename.old)
			if result.Error != nil {
				return migrationResult{}, result.Error
			}
			rows += result.RowsAffected
		}
	}
	return migrationResult{RowsAffected: rows}, nil
}

// createReportIndexes adds the access paths used by the report dashboard.
// These tables predate the tracked migration system, so indexes are created
// conditionally to keep startup safe for existing installations.
func createReportIndexes(db *gorm.DB) (migrationResult, error) {
	indexes := []struct {
		table   string
		name    string
		columns string
	}{
		{"ac_transaksi", "idx_report_transaksi_outlet_created_status", "tr_outlet, tr_created, tr_status_order"},
		{"ac_dp_transaksi", "idx_report_dp_transaksi_created_outlet", "dptr_tanggal_dp, dptr_transaksi, dptr_metode_pembayaran"},
		{"ac_pengeluaran", "idx_report_pengeluaran_outlet_tanggal", "pg_outlet, pg_tanggal"},
		{"ac_customer_deposit_topups", "idx_report_deposit_topups_outlet_created", "cdt_outlet, cdt_created"},
		{"ac_customer_deposit_adjustments", "idx_report_deposit_adjustments_outlet_created", "caj_outlet, caj_created"},
	}

	var created int64
	for _, index := range indexes {
		var count int64
		if err := db.Raw(`
			SELECT COUNT(*)
			FROM information_schema.statistics
			WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND INDEX_NAME = ?`,
			index.table, index.name).Scan(&count).Error; err != nil {
			return migrationResult{}, err
		}
		if count > 0 {
			continue
		}
		statement := fmt.Sprintf("CREATE INDEX %s ON %s (%s)", index.name, index.table, index.columns)
		if err := db.Exec(statement).Error; err != nil {
			return migrationResult{}, err
		}
		created++
	}
	return migrationResult{RowsAffected: created}, nil
}

// createStatusListIndex mempercepat daftar dan jumlah per status Transaksi
// (filter outlet + status, diurutkan tanggal). Dibuat bersyarat agar aman
// dijalankan ulang pada instalasi yang sudah ada.
func createStatusListIndex(db *gorm.DB) (migrationResult, error) {
	const name = "idx_status_list_outlet_status_created"
	var count int64
	if err := db.Raw(`
		SELECT COUNT(*)
		FROM information_schema.statistics
		WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'ac_transaksi' AND INDEX_NAME = ?`,
		name).Scan(&count).Error; err != nil {
		return migrationResult{}, err
	}
	if count > 0 {
		return migrationResult{}, nil
	}
	if err := db.Exec("CREATE INDEX " + name + " ON ac_transaksi (tr_outlet, tr_status_order, tr_created)").Error; err != nil {
		return migrationResult{}, err
	}
	return migrationResult{RowsAffected: 1}, nil
}

func createListIndexes(db *gorm.DB) (migrationResult, error) {
	indexes := []struct {
		table   string
		name    string
		columns string
	}{
		{"ac_transaksi", "idx_transaction_list_outlet_customer_created", "tr_outlet, tr_pelanggan, tr_created"},
		{"ac_pelanggan", "idx_customer_list_outlet_name", "pl_outlet, pl_nama"},
	}

	var created int64
	for _, index := range indexes {
		var count int64
		if err := db.Raw(`
			SELECT COUNT(*)
			FROM information_schema.statistics
			WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND INDEX_NAME = ?`,
			index.table, index.name).Scan(&count).Error; err != nil {
			return migrationResult{}, err
		}
		if count > 0 {
			continue
		}
		statement := fmt.Sprintf("CREATE INDEX %s ON %s (%s)", index.name, index.table, index.columns)
		if err := db.Exec(statement).Error; err != nil {
			return migrationResult{}, err
		}
		created++
	}
	return migrationResult{RowsAffected: created}, nil
}

func applyTrackedMigration(db *gorm.DB, key, checksum string, run func(*gorm.DB) (migrationResult, error)) error {
	return db.Transaction(func(tx *gorm.DB) error {
		var existing model.DataMigration
		err := tx.Where("dm_key = ?", key).First(&existing).Error
		if err == nil {
			if existing.Checksum != checksum {
				return fmt.Errorf("migration %s checksum changed: stored %q, current %q", key, existing.Checksum, checksum)
			}
			if existing.Status != "APPLIED" {
				return fmt.Errorf("migration %s has non-applied status %q", key, existing.Status)
			}
			return nil
		}
		if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}

		result, err := run(tx)
		if err != nil {
			return fmt.Errorf("migration %s: %w", key, err)
		}
		return tx.Create(&model.DataMigration{
			Key: key, Checksum: checksum, Status: "APPLIED",
			RowsAffected: result.RowsAffected, RollbackData: result.RollbackData,
		}).Error
	})
}

func applyTrackedSchemaMigration(db *gorm.DB, key, checksum string, run func(*gorm.DB) (migrationResult, error)) error {
	var existing model.DataMigration
	err := db.Where("dm_key = ?", key).First(&existing).Error
	if err == nil {
		if existing.Checksum != checksum {
			return fmt.Errorf("migration %s checksum changed: stored %q, current %q", key, existing.Checksum, checksum)
		}
		if existing.Status != "APPLIED" {
			return fmt.Errorf("migration %s has non-applied status %q", key, existing.Status)
		}
		return nil
	}
	if !errors.Is(err, gorm.ErrRecordNotFound) {
		return err
	}
	result, err := run(db)
	if err != nil {
		return fmt.Errorf("migration %s: %w", key, err)
	}
	return db.Create(&model.DataMigration{
		Key: key, Checksum: checksum, Status: "APPLIED",
		RowsAffected: result.RowsAffected, RollbackData: result.RollbackData,
	}).Error
}

func normalizeExistingRolePermissions(db *gorm.DB) (migrationResult, error) {
	type roleBackup struct {
		ID         string          `json:"id"`
		Permission json.RawMessage `json:"permission"`
	}
	var backups []roleBackup
	var roles []model.Role
	if err := db.Find(&roles).Error; err != nil {
		return migrationResult{}, err
	}

	for _, role := range roles {
		permissions, changed := permissionsWithoutDelete(role.Permission)
		for module, actions := range permissions {
			if hasAnyAction(actions, "create", "update", "delete", "all") &&
				!hasAnyAction(actions, "read", "all", "*") {
				permissions[module] = uniqueStrings(append(actions, "read"))
				changed = true
			}
		}
		if !changed {
			continue
		}
		backups = append(backups, roleBackup{ID: role.ID, Permission: role.Permission})
		encoded, err := json.Marshal(permissions)
		if err != nil {
			return migrationResult{}, err
		}
		if err := db.Model(&model.Role{}).
			Where("rl_id = ?", role.ID).
			Update("rl_permission", string(encoded)).Error; err != nil {
			return migrationResult{}, err
		}
	}
	rollback, err := json.Marshal(backups)
	if err != nil {
		return migrationResult{}, err
	}
	return migrationResult{RowsAffected: int64(len(backups)), RollbackData: string(rollback)}, nil
}

func migrateDepositUsageReversals(db *gorm.DB) (migrationResult, error) {
	var ids []string
	if err := db.Raw(`SELECT l.cdl_id
		FROM ac_customer_deposit_ledger l
		JOIN ac_transaksi tr ON tr.tr_id = l.cdl_reference
		LEFT JOIN ac_customer_deposit_adjustments a ON a.caj_id = l.cdl_reference
		WHERE l.cdl_entry_type = 'REFUND' AND a.caj_id IS NULL`).Scan(&ids).Error; err != nil {
		return migrationResult{}, err
	}
	rollback, err := json.Marshal(ids)
	if err != nil {
		return migrationResult{}, err
	}
	if len(ids) == 0 {
		return migrationResult{RollbackData: string(rollback)}, nil
	}
	result := db.Model(&model.CustomerDepositLedger{}).
		Where("cdl_id IN ?", ids).Update("cdl_entry_type", "USAGE_REVERSAL")
	if result.Error != nil {
		return migrationResult{}, result.Error
	}
	return migrationResult{RowsAffected: result.RowsAffected, RollbackData: string(rollback)}, nil
}

func createDepositCashEventsView(db *gorm.DB) (migrationResult, error) {
	err := db.Exec(`CREATE OR REPLACE VIEW ac_customer_deposit_cash_events AS
		SELECT cdt_id, cdt_outlet, cdt_customer, cdt_type, cdt_value,
			cdt_total_paid, cdt_discount, cdt_payment_method, cdt_created_by, cdt_created,
			'TOP_UP' AS cdt_event_type
		FROM ac_customer_deposit_topups
		UNION ALL
		SELECT a.caj_id, a.caj_outlet, a.caj_customer, a.caj_type, a.caj_cash_delta,
			a.caj_cash_delta,
			CASE WHEN a.caj_kind = 'CORRECTION' AND UPPER(a.caj_type) = 'RUPIAH'
				THEN a.caj_value_delta - a.caj_cash_delta ELSE 0 END,
			CASE WHEN a.caj_kind = 'CORRECTION' THEN t.cdt_payment_method ELSE a.caj_payment_method END,
			a.caj_created_by,
			CASE WHEN a.caj_kind = 'CORRECTION' THEN t.cdt_created ELSE a.caj_created END,
			a.caj_kind
		FROM ac_customer_deposit_adjustments a
		JOIN ac_customer_deposit_topups t ON t.cdt_id = a.caj_topup`).Error
	return migrationResult{}, err
}

func widenPayrollIDs(db *gorm.DB) (migrationResult, error) {
	columns := []struct {
		model any
		field string
	}{
		{&model.SalaryConfig{}, "ID"}, {&model.SalaryConfig{}, "PegawaiID"},
		{&model.PayrollPeriod{}, "ID"}, {&model.PayrollItem{}, "ID"},
		{&model.PayrollItem{}, "PeriodID"}, {&model.PayrollItem{}, "PegawaiID"},
		{&model.PayrollItemComponent{}, "ID"}, {&model.PayrollItemComponent{}, "ItemID"},
		{&model.PayrollPayment{}, "ID"}, {&model.PayrollPayment{}, "PeriodID"},
	}
	for _, column := range columns {
		if err := db.Migrator().AlterColumn(column.model, column.field); err != nil {
			return migrationResult{}, fmt.Errorf("alter %T.%s: %w", column.model, column.field, err)
		}
	}
	return migrationResult{RowsAffected: int64(len(columns))}, nil
}

func hasAnyAction(actions []string, candidates ...string) bool {
	for _, action := range actions {
		for _, candidate := range candidates {
			if action == candidate {
				return true
			}
		}
	}
	return false
}

func permissionsWithoutDelete(raw json.RawMessage) (map[string][]string, bool) {
	permissions := map[string][]string{}
	if err := json.Unmarshal(raw, &permissions); err != nil {
		return permissions, false
	}

	changed := false
	for module, actions := range permissions {
		next := make([]string, 0, len(actions))
		for _, action := range actions {
			switch action {
			case "delete":
				changed = true
			case "all":
				next = append(next, safeActionsForModule(module)...)
				changed = true
			default:
				next = append(next, action)
			}
		}
		permissions[module] = uniqueStrings(next)
	}
	return permissions, changed
}

func safeActionsForModule(module string) []string {
	switch module {
	case "transaksi":
		return []string{"create", "read", "update", "update_status"}
	case "laporan":
		return []string{
			"read_home_summary", "read_daily_summary", "read_sales_summary", "read_omset",
			"read_pengeluaran", "read_pendapatan", "read_profit_loss",
			"read_transaction", "read_service_summary", "read_customer", "read_debt",
			"read_analisa_omset",
		}
	case "outlet":
		return []string{"read"}
	default:
		return []string{"create", "read", "update"}
	}
}

func uniqueStrings(values []string) []string {
	seen := make(map[string]struct{}, len(values))
	result := make([]string, 0, len(values))
	for _, value := range values {
		if _, exists := seen[value]; exists {
			continue
		}
		seen[value] = struct{}{}
		result = append(result, value)
	}
	return result
}

func ensureAdminRolePermissionCompat(db *gorm.DB) {
	type roleRow struct {
		ID          string
		Nama        string
		Permissions string
	}

	var roles []roleRow
	if err := db.Table("ac_admin_role").Select("ar_id as id, ar_nama as nama, ar_permissions as permissions").Find(&roles).Error; err != nil {
		fmt.Printf("⚠️ unable to scan admin roles for permission compat: %v\n", err)
		return
	}

	for _, role := range roles {
		if strings.TrimSpace(role.Permissions) == "" {
			continue
		}

		var perms map[string][]string
		if err := json.Unmarshal([]byte(role.Permissions), &perms); err != nil {
			continue
		}

		changed := false
		switch {
		case strings.Contains(strings.ToLower(role.Nama), "growth"), strings.Contains(strings.ToLower(role.Nama), "marketing"):
			changed = mergePermission(&perms, "lead-ops", []string{"read", "create", "update", "export"}) || changed
		case strings.Contains(strings.ToLower(role.Nama), "admin"), strings.Contains(strings.ToLower(role.Nama), "ops"):
			changed = mergePermission(&perms, "lead-ops", []string{"read", "create", "update", "export"}) || changed
		}

		if !changed {
			continue
		}

		next, err := json.Marshal(perms)
		if err != nil {
			continue
		}

		if err := db.Table("ac_admin_role").
			Where("ar_id = ?", role.ID).
			Update("ar_permissions", string(next)).Error; err != nil {
			fmt.Printf("⚠️ unable to update compat permissions for role %s: %v\n", role.Nama, err)
		}
	}
}

func mergePermission(perms *map[string][]string, module string, actions []string) bool {
	if *perms == nil {
		*perms = map[string][]string{}
	}
	current, ok := (*perms)[module]
	if !ok {
		(*perms)[module] = actions
		return true
	}

	set := map[string]struct{}{}
	for _, a := range current {
		set[a] = struct{}{}
	}

	changed := false
	for _, a := range actions {
		if _, exists := set[a]; !exists {
			current = append(current, a)
			changed = true
		}
	}
	(*perms)[module] = current
	return changed
}

// envInt membaca integer positif dari environment; jika kosong atau tidak
// valid, dipakai nilai default.
func envInt(key string, def int) int {
	if v, err := strconv.Atoi(strings.TrimSpace(os.Getenv(key))); err == nil && v > 0 {
		return v
	}
	return def
}
