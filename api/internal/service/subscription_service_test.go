package service

import (
	"errors"
	"os"
	"testing"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/thirdparty/revenuecat"

	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func TestOutletAccessHasFeature(t *testing.T) {
	acc := OutletAccess{Status: model.SubscriptionStatusActive, Features: []string{"INVENTORY"}}
	if !acc.HasFeature("INVENTORY") || acc.HasFeature("PAYROLL") {
		t.Fatalf("feature check salah: %+v", acc)
	}
	acc.Status = model.SubscriptionStatusExpired
	if acc.HasFeature("INVENTORY") {
		t.Fatal("outlet expired tidak boleh punya akses fitur")
	}
}

type fakeVerifier struct {
	tx  *revenuecat.Transaction
	err error
}

func (f fakeVerifier) FindTransaction(_, productID, _ string) (*revenuecat.Transaction, string, error) {
	if f.err != nil {
		return nil, "", f.err
	}
	t := *f.tx
	t.ProductID = productID
	return &t, "{}", nil
}

// Butuh MySQL kosong: SUBSCRIPTION_TEST_DSN="user:pass@tcp(127.0.0.1:3306)/piposmart_test?parseTime=true"
func openSubscriptionTestDB(t *testing.T) *gorm.DB {
	dsn := os.Getenv("SUBSCRIPTION_TEST_DSN")
	if dsn == "" {
		t.Skip("SUBSCRIPTION_TEST_DSN not set")
	}
	db, err := gorm.Open(mysql.Open(dsn), &gorm.Config{IgnoreRelationshipsWhenMigrating: true, Logger: logger.Default.LogMode(logger.Silent)})
	if err != nil {
		t.Fatal(err)
	}
	if err := db.AutoMigrate(&model.User{}, &model.Outlet{}, &model.Plan{}, &model.PlanProduct{}, &model.SubscriptionPurchase{}, &model.PaymentOrder{}, &model.PaymentBankAccount{}, &model.TopupPackage{}, &model.Wallet{}, &model.WalletEntry{}, &model.Transaksi{}); err != nil {
		t.Fatal(err)
	}
	for _, tbl := range []string{"pp_wallet_entries", "pp_wallets", "pp_topup_packages", "pp_bank_accounts", "pp_payment_orders", "pp_subscription_purchases", "pp_plan_products", "pp_plans"} {
		db.Exec("DELETE FROM " + tbl)
	}
	db.Exec("DELETE FROM ac_outlet WHERE ot_id LIKE 'SUBT%'")
	plans := []model.Plan{
		{Code: model.PlanBasic, Nama: "Basic", MaxPegawai: 2, Features: []byte(`[]`), IsActive: true},
		{Code: model.PlanBusiness, Nama: "Business", MaxPegawai: 10, Features: []byte(`["INVENTORY"]`), IsActive: true},
		{Code: model.PlanPro, Nama: "Pro", Features: []byte(`["INVENTORY","PAYROLL"]`), IsActive: true},
	}
	products := []model.PlanProduct{
		{ProductID: "biz_1m", PlanCode: model.PlanBusiness, DurationMonths: 1, PriceIDR: 100000, IsActive: true},
		{ProductID: "pro_12m", PlanCode: model.PlanPro, DurationMonths: 12, BonusMonths: 2, IsActive: true},
	}
	if err := db.Create(&plans).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&products).Error; err != nil {
		t.Fatal(err)
	}
	return db
}

func TestSubscriptionLifecycle(t *testing.T) {
	db := openSubscriptionTestDB(t)
	now := time.Date(2026, 12, 1, 10, 0, 0, 0, time.Local)
	outlet := model.Outlet{ID: "SUBT1", UserID: 9001, Nama: "Test", TrialExpiresAt: now.AddDate(0, 0, 3)}
	if err := db.Create(&outlet).Error; err != nil {
		t.Fatal(err)
	}
	v := fakeVerifier{tx: &revenuecat.Transaction{ID: "rc1", Store: "APP_STORE", PurchaseDate: now}}
	svc := NewSubscriptionServiceWith(db, v, func() time.Time { return now })

	acc, err := svc.AccessFor("SUBT1")
	if err != nil || acc.Status != model.SubscriptionStatusTrial || !acc.HasFeature("PAYROLL") {
		t.Fatalf("trial harus akses PRO: %+v %v", acc, err)
	}

	res, err := svc.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9001, OutletID: "SUBT1", ProductID: "biz_1m", TransactionID: "T1"})
	if err != nil {
		t.Fatal(err)
	}
	if res.Access.PlanCode != model.PlanBusiness || res.Access.HasFeature("PAYROLL") || !res.Access.HasFeature("INVENTORY") {
		t.Fatalf("business salah: %+v", res.Access)
	}
	if !res.PeriodEnd.Equal(now.AddDate(0, 1, 0)) {
		t.Fatalf("periode salah: %v", res.PeriodEnd)
	}

	// Klaim ulang transaksi yang sama: idempoten, tidak menambah masa aktif.
	again, err := svc.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9001, OutletID: "SUBT1", ProductID: "biz_1m", TransactionID: "T1"})
	if err != nil || !again.AlreadyClaimed || !again.PeriodEnd.Equal(res.PeriodEnd) {
		t.Fatalf("klaim ulang harus idempoten: %+v %v", again, err)
	}

	// Plan sama diperpanjang dari tanggal habis.
	ext, err := svc.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9001, OutletID: "SUBT1", ProductID: "biz_1m", TransactionID: "T2"})
	if err != nil || !ext.PeriodEnd.Equal(now.AddDate(0, 2, 0)) {
		t.Fatalf("perpanjangan salah: %+v %v", ext, err)
	}

	// Outlet bukan milik owner ditolak.
	if _, err := svc.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 1, OutletID: "SUBT1", ProductID: "biz_1m", TransactionID: "T3"}); err == nil {
		t.Fatal("owner lain tidak boleh klaim")
	}

	// Setelah habis: expired, tidak bisa transaksi, limit pegawai Basic.
	later := NewSubscriptionServiceWith(db, v, func() time.Time { return now.AddDate(0, 3, 0) })
	acc, _ = later.AccessFor("SUBT1")
	if acc.Status != model.SubscriptionStatusExpired || acc.CanTransact || acc.MaxPegawai != 2 {
		t.Fatalf("expired salah: %+v", acc)
	}
	// Expired tanpa transaksi hari ini: masih boleh (batas 3/hari).
	if acc.DailyTxLimit != ExpiredDailyTxLimit {
		t.Fatalf("expired harus punya batas harian: %+v", acc)
	}
	if err := later.EnsureCanTransact(db, "SUBT1"); err != nil {
		t.Fatalf("expired tanpa transaksi hari ini harus boleh: %v", err)
	}

	// Verifikasi gagal tidak mengubah apa pun.
	bad := NewSubscriptionServiceWith(db, fakeVerifier{err: errors.New("x")}, func() time.Time { return now })
	if _, err := bad.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9001, OutletID: "SUBT1", ProductID: "pro_12m", TransactionID: "T9"}); err == nil {
		t.Fatal("verifikasi gagal harus error")
	}

	// Bonus bulan ikut ditambahkan: 12 + 2 = 14 bulan.
	bonus, err := svc.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9001, OutletID: "SUBT1", ProductID: "pro_12m", TransactionID: "T10"})
	if err != nil || bonus.Access.PlanCode != model.PlanPro || !bonus.PeriodEnd.Equal(now.AddDate(0, 14, 0)) {
		t.Fatalf("bonus bulan salah: %+v %v", bonus, err)
	}
}
