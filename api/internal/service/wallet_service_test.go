package service

import (
	"errors"
	"sync"
	"testing"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/thirdparty/revenuecat"
)

func TestWalletTopupAndPay(t *testing.T) {
	db := openSubscriptionTestDB(t)
	now := time.Date(2026, 12, 1, 10, 0, 0, 0, time.Local)
	clock := func() time.Time { return now }
	seed := NewSubscriptionServiceWith(db, fakeVerifier{}, clock)
	if _, err := seed.AdminCreateBankAccount(BankAccountInput{Bank: "BCA", Number: "1", Name: "PT Test"}); err != nil {
		t.Fatal(err)
	}
	bonus := int64(20_000)
	if _, err := seed.AdminCreateTopupPackage(TopupPackageInput{ID: "topup_t200", Amount: ptr64(200_000), Bonus: &bonus}); err != nil {
		t.Fatal(err)
	}
	const owner = 9100
	db.Exec("DELETE FROM ac_user WHERE usr_id = ?", owner)
	if err := db.Create(&model.User{ID: owner, Nama: "Owner Wallet", Email: "wallet-test@example.com"}).Error; err != nil {
		t.Fatal(err)
	}
	for _, id := range []string{"SUBTW1", "SUBTW2"} {
		if err := db.Create(&model.Outlet{ID: id, UserID: owner, Nama: id, TrialExpiresAt: now}).Error; err != nil {
			t.Fatal(err)
		}
	}
	svc := NewSubscriptionServiceWith(db, fakeVerifier{tx: &revenuecat.Transaction{ID: "ios-1", PurchaseDate: now}}, clock)

	// Saldo kosong: bayar ditolak, tidak ada grant.
	if _, err := svc.PayMembershipWithWallet(owner, "SUBTW1", "biz_1m", "user:1"); !errors.Is(err, ErrInsufficientBalance) {
		t.Fatalf("saldo kosong harus ditolak: %v", err)
	}

	// Top up via transfer manual: saldo = nominal + bonus (kode unik tidak ikut).
	res, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: owner, OutletID: "SUBTW1", ProductID: "topup_t200", Method: "MANUAL", Kind: "TOPUP"})
	if err != nil {
		t.Fatal(err)
	}
	if res.Order.Kind != model.PaymentKindTopup || res.Order.Bonus != bonus || res.Order.Amount != 200_000+int64(res.Order.UniqueCode) {
		t.Fatalf("order top up salah: %+v", res.Order)
	}
	if _, err := svc.UploadPaymentProof(res.Order.ID, "SUBTW1", "https://x/p.webp", ""); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.AdminApprovePayment(res.Order.ID, "admin:1"); err != nil {
		t.Fatal(err)
	}
	if err := svc.markPaid(res.Order.ID, "x", "", ""); err != nil { // webhook / approve ganda
		t.Fatal(err)
	}
	if b := svc.WalletBalance(owner); b != 220_000 {
		t.Fatalf("saldo setelah top up = %d, mau 220000", b)
	}
	var purchases int64
	db.Model(&model.SubscriptionPurchase{}).Where("sp_owner = ?", owner).Count(&purchases)
	if purchases != 0 {
		t.Fatal("top up tidak boleh memberi masa aktif")
	}

	// Dua outlet membeli bersamaan Rp100rb dari saldo 220rb: dua-duanya lolos,
	// saldo 20rb; pembelian ketiga ditolak.
	var wg sync.WaitGroup
	errs := make([]error, 2)
	for i, id := range []string{"SUBTW1", "SUBTW2"} {
		wg.Add(1)
		go func(i int, id string) {
			defer wg.Done()
			_, errs[i] = svc.PayMembershipWithWallet(owner, id, "biz_1m", "user:1")
		}(i, id)
	}
	wg.Wait()
	for _, e := range errs {
		if e != nil {
			t.Fatalf("bayar saldo gagal: %v", e)
		}
	}
	if b := svc.WalletBalance(owner); b != 20_000 {
		t.Fatalf("saldo setelah 2 pembelian = %d, mau 20000", b)
	}
	if _, err := svc.PayMembershipWithWallet(owner, "SUBTW1", "biz_1m", "user:1"); !errors.Is(err, ErrInsufficientBalance) {
		t.Fatalf("saldo kurang harus ditolak: %v", err)
	}
	for _, id := range []string{"SUBTW1", "SUBTW2"} {
		acc, _ := svc.AccessFor(id)
		if acc.Status != model.SubscriptionStatusActive || acc.PlanCode != model.PlanBusiness {
			t.Fatalf("outlet %s harus aktif Business: %+v", id, acc)
		}
	}
	if _, err := svc.PayMembershipWithWallet(owner+1, "SUBTW1", "biz_1m", "user:1"); err == nil {
		t.Fatal("owner lain tidak boleh memakai outlet ini")
	}

	// Top up App Store: idempoten per transaksi.
	if _, already, err := svc.ClaimTopupIAP(owner, "SUBTW1", "id.piposmart.pro.topup_t200", "ios-1"); err != nil || already {
		t.Fatalf("klaim IAP gagal: %v %v", already, err)
	}
	if _, already, err := svc.ClaimTopupIAP(owner, "SUBTW1", "id.piposmart.pro.topup_t200", "ios-1"); err != nil || !already {
		t.Fatalf("klaim IAP kedua harus idempoten: %v %v", already, err)
	}
	if _, _, err := svc.ClaimTopupIAP(owner+1, "SUBTW1", "id.piposmart.pro.topup_t200", "ios-1"); err == nil {
		t.Fatal("transaksi IAP tidak boleh dipakai akun lain")
	}
	if b := svc.WalletBalance(owner); b != 240_000 {
		t.Fatalf("saldo setelah IAP = %d, mau 240000", b)
	}

	// Koreksi admin: tidak boleh membuat saldo minus, alasan wajib.
	if _, err := svc.AdminAdjustWallet(owner, -1_000_000, "salah", "admin:1"); !errors.Is(err, ErrInsufficientBalance) {
		t.Fatalf("koreksi minus melebihi saldo harus ditolak: %v", err)
	}
	if _, err := svc.AdminAdjustWallet(owner, -40_000, "", "admin:1"); err == nil {
		t.Fatal("koreksi tanpa alasan harus ditolak")
	}
	if _, err := svc.AdminAdjustWallet(owner, -40_000, "koreksi tes", "admin:1"); err != nil {
		t.Fatal(err)
	}

	// Buku besar konsisten: jumlah mutasi = saldo, saldo akhir tiap baris berurutan.
	var entries []model.WalletEntry
	db.Where("we_owner = ?", owner).Order("we_id").Find(&entries)
	var sum int64
	for _, e := range entries {
		sum += e.Amount
		if e.BalanceAfter != sum {
			t.Fatalf("balance_after tidak berurutan di %+v (sum %d)", e, sum)
		}
	}
	if sum != svc.WalletBalance(owner) || sum != 200_000 {
		t.Fatalf("jumlah mutasi %d ≠ saldo %d", sum, svc.WalletBalance(owner))
	}
}

func ptr64(v int64) *int64 { return &v }
