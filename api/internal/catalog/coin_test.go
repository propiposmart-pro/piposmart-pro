package catalog

import (
	"piposmart/internal/model"
	"fmt"
	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"os"
	"testing"
	"time"
)

// Run against staging only. Every fixture and configuration is rolled back.
func TestOwnerCatalogIntegration(t *testing.T) {
	dsn := os.Getenv("CATALOG_TEST_DSN")
	if dsn == "" {
		t.Skip("CATALOG_TEST_DSN not set")
	}
	db, err := gorm.Open(mysql.Open(dsn), &gorm.Config{})
	if err != nil {
		t.Fatal(err)
	}
	var name string
	db.Raw("SELECT DATABASE()").Scan(&name)
	if name != "piposmart_dev_db" {
		t.Fatal("catalog integration test requires staging database")
	}
	tx := db.Begin()
	defer tx.Rollback()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	u := model.User{Nama: "Catalog test", Email: fmt.Sprintf("catalog-%d@example.invalid", time.Now().UnixNano()), ReferralCode: fmt.Sprintf("CT1%d", time.Now().UnixNano()%1000000000), Status: 1}
	must(tx.Create(&u).Error)
	second := model.User{Nama: "Catalog control", Email: fmt.Sprintf("control-%d@example.invalid", time.Now().UnixNano()), ReferralCode: fmt.Sprintf("CT2%d", time.Now().UnixNano()%1000000000), Status: 1}
	must(tx.Create(&second).Error)
	outlet := model.Outlet{ID: fmt.Sprintf("CT%d", time.Now().UnixNano()%1000000000000), UserID: u.ID, Nama: "Catalog test", TrialExpiresAt: time.Now()}
	must(tx.Create(&outlet).Error)
	active := model.KoinPackage{JumlahKoin: 123456, IsActive: true}
	must(tx.Create(&active).Error)
	hidden := model.KoinPackage{JumlahKoin: 123457, IsActive: true}
	must(tx.Create(&hidden).Error)
	must(tx.Model(&hidden).Update("pk_status", false).Error)
	resolved, err := Owner(tx, outlet.ID, "employee-id", "pegawai")
	must(err)
	if resolved != u.ID {
		t.Fatal("employee must resolve outlet owner")
	}
	config, err := Read(tx, u.ID)
	must(err)
	if config.Mode != "global" {
		t.Fatal("new owner should follow global")
	}
	must(Save(tx, u.ID, "test-admin", Config{Mode: "custom", PackageIDs: []uint{active.ID, hidden.ID, active.ID}}))
	rows, err := Visible(tx, u.ID)
	must(err)
	if len(rows) != 1 || rows[0].ID != active.ID {
		t.Fatal("custom should include only selected globally active packages")
	}
	control, err := Read(tx, second.ID)
	must(err)
	if control.Mode != "global" {
		t.Fatal("targeting leaked to another owner")
	}
	must(CheckPurchase(tx, outlet.ID, active.JumlahKoin, nil))
	if CheckPurchase(tx, outlet.ID, hidden.JumlahKoin, nil) == nil {
		t.Fatal("globally inactive purchase allowed")
	}
	voucher := "PROMO"
	if CheckPurchase(tx, outlet.ID, active.JumlahKoin, &voucher) == nil {
		t.Fatal("voucher bypass allowed")
	}
	newer := model.KoinPackage{JumlahKoin: 123458, IsActive: true}
	must(tx.Create(&newer).Error)
	rows, err = Visible(tx, u.ID)
	must(err)
	if len(rows) != 1 {
		t.Fatal("new package should default OFF for custom owner")
	}
	must(Save(tx, u.ID, "test-admin", Config{Mode: "custom"}))
	rows, err = Visible(tx, u.ID)
	must(err)
	if len(rows) != 0 {
		t.Fatal("empty custom should remain empty")
	}
	must(Save(tx, u.ID, "test-admin", Config{Mode: "global"}))
	must(CheckPurchase(tx, outlet.ID, 99999, nil)) // Existing global custom-nominal behavior stays unchanged.
	config, err = Read(tx, u.ID)
	must(err)
	if config.Mode != "global" || len(config.PackageIDs) != 0 {
		t.Fatal("reset failed")
	}
	var auditCount int64
	must(tx.Model(&model.OwnerCoinCatalogAudit{}).Where("owner_id = ?", u.ID).Count(&auditCount).Error)
	if auditCount != 3 {
		t.Fatal("expected three audited saves")
	}
	if Save(tx, u.ID, "test-admin", Config{Mode: "invalid"}) == nil {
		t.Fatal("invalid mode accepted")
	}
	if Save(tx, u.ID, "test-admin", Config{Mode: "custom", PackageIDs: []uint{999999999}}) == nil {
		t.Fatal("unknown package accepted")
	}
}
