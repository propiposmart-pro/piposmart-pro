package service

import (
	"errors"
	"math"
	"testing"
	"time"

	"piposmart/internal/model"
)

func TestRemainderUpgrade(t *testing.T) {
	db := openSubscriptionTestDB(t)
	now := time.Date(2026, 12, 1, 10, 0, 0, 0, time.Local)
	clock := func() time.Time { return now }
	svc := NewSubscriptionServiceWith(db, fakeVerifier{}, clock)
	extra := []model.PlanProduct{
		{ProductID: "bas_12u", PlanCode: model.PlanBasic, DurationMonths: 12, BonusMonths: 1, PriceIDR: 798_000, IsActive: true},
		{ProductID: "biz_12u", PlanCode: model.PlanBusiness, DurationMonths: 12, BonusMonths: 2, PriceIDR: 1_279_000, IsActive: true},
		{ProductID: "pro_12u", PlanCode: model.PlanPro, DurationMonths: 12, BonusMonths: 6, PriceIDR: 1_688_000, IsActive: true},
	}
	if err := db.Create(&extra).Error; err != nil {
		t.Fatal(err)
	}
	const owner = uint(9300)
	if err := db.Create(&model.User{ID: owner, Nama: "Owner RU", Email: "ru@test.invalid", Status: 1}).Error; err != nil {
		t.Fatal(err)
	}
	mk := func(id, plan, product string, end time.Time) {
		t.Helper()
		if err := db.Create(&model.Outlet{ID: id, UserID: owner, Nama: id, TrialExpiresAt: now}).Error; err != nil {
			t.Fatal(err)
		}
		db.Model(&model.Outlet{}).Where("ot_id = ?", id).Updates(map[string]interface{}{"ot_plan": plan, "ot_plan_expires_at": end})
		p := model.SubscriptionPurchase{TransactionID: "DUITKU-" + id, OutletID: id, OwnerUserID: owner, ProductID: product,
			PlanCode: plan, DurationMonths: 13, Store: "DUITKU", PeriodStart: end.AddDate(0, -13, 0), PeriodEnd: end, PurchasedAt: now}
		if err := db.Create(&p).Error; err != nil {
			t.Fatal(err)
		}
	}

	// Basic 12+1, sisa 335 hari → Pro: bayar selisih saja.
	end := now.AddDate(0, 0, 335)
	mk("SUBRU1", model.PlanBasic, "bas_12u", end)
	q := svc.RemainderUpgradeQuote("SUBRU1", model.PlanPro)
	oldRate := 798_000 / productDays(end.AddDate(0, -13, 0), 13)
	newRate := 1_688_000 / productDays(now, 18)
	want := int64(math.Ceil(335*(newRate-oldRate)/1000)) * 1000
	if !q.Available || q.Amount != want || q.RemainingDays != 335 || q.ProductID != "pro_12u" {
		t.Fatalf("quote salah: %+v, mau %d", q, want)
	}
	if q.Amount < 300_000 || q.Amount > 400_000 {
		t.Fatalf("biaya di luar perkiraan ±355rb: %d", q.Amount)
	}
	if d := svc.RemainderUpgradeQuote("SUBRU1", model.PlanBasic); d.Available {
		t.Fatalf("paket sama/lebih rendah tidak boleh: %+v", d)
	}

	// Saldo kurang → ditolak, tidak ada perubahan.
	if _, err := svc.PayUpgradeWithWallet(owner, "SUBRU1", model.PlanPro, "user:1"); !errors.Is(err, ErrInsufficientBalance) {
		t.Fatalf("saldo kurang harus ditolak: %v", err)
	}
	if _, err := svc.AdminAdjustWallet(owner, 1_000_000, "uji", "admin:1"); err != nil {
		t.Fatal(err)
	}
	res, err := svc.PayUpgradeWithWallet(owner, "SUBRU1", model.PlanPro, "user:1")
	if err != nil {
		t.Fatal(err)
	}
	var o model.Outlet
	db.Where("ot_id = ?", "SUBRU1").First(&o)
	if o.PlanCode == nil || *o.PlanCode != model.PlanPro || !o.PlanExpiresAt.Equal(end) || !res.PeriodEnd.Equal(end) {
		t.Fatalf("outlet harus Pro dengan tanggal habis tetap: %+v %+v", o, res)
	}
	if b := svc.WalletBalance(owner); b != 1_000_000-want {
		t.Fatalf("saldo harus terpotong %d: %d", want, b)
	}
	var rec model.SubscriptionPurchase
	db.Where("sp_outlet = ? AND sp_store = ?", "SUBRU1", "WALLET").First(&rec)
	if rec.DurationMonths != 0 || rec.PlanCode != model.PlanPro || !rec.PeriodEnd.Equal(end) {
		t.Fatalf("ledger upgrade salah: %+v", rec)
	}
	if again := svc.RemainderUpgradeQuote("SUBRU1", model.PlanPro); again.Available {
		t.Fatalf("sudah Pro, tidak bisa upgrade lagi: %+v", again)
	}
	// Durasi minimal tetap mengikuti 12 bulan.
	if r := svc.MinDuration("SUBRU1"); r.MinMonths != 12 {
		t.Fatalf("durasi minimal harus 12: %+v", r)
	}

	// Order transfer upgrade dibayar → paket naik.
	mk("SUBRU2", model.PlanBusiness, "biz_12u", now.AddDate(0, 0, 200))
	q2 := svc.RemainderUpgradeQuote("SUBRU2", model.PlanPro)
	order := model.PaymentOrder{ID: "PPMUPG1", Kind: model.PaymentKindUpgrade, OutletID: "SUBRU2", OwnerUserID: owner,
		ProductID: q2.ProductID, PlanCode: model.PlanPro, BaseAmount: q2.Amount, Amount: q2.Amount,
		Method: model.PaymentMethodManual, Status: model.PaymentStatusWaitingReview, ExpiresAt: now.Add(24 * time.Hour)}
	if err := db.Create(&order).Error; err != nil {
		t.Fatal(err)
	}
	if err := svc.markPaid("PPMUPG1", "admin:1", "", ""); err != nil {
		t.Fatal(err)
	}
	if err := svc.markPaid("PPMUPG1", "admin:1", "", ""); err != nil {
		t.Fatalf("markPaid ulang harus idempoten: %v", err)
	}
	db.Where("ot_id = ?", "SUBRU2").First(&o)
	if *o.PlanCode != model.PlanPro {
		t.Fatalf("SUBRU2 harus Pro: %+v", o)
	}

	// Paket habis sebelum transfer diverifikasi → uang masuk saldo.
	mk("SUBRU3", model.PlanBasic, "bas_12u", now.AddDate(0, 0, 10))
	order3 := order
	order3.ID, order3.OutletID, order3.BaseAmount, order3.Amount, order3.PaidAt = "PPMUPG3", "SUBRU3", 50_000, 50_000, nil
	if err := db.Create(&order3).Error; err != nil {
		t.Fatal(err)
	}
	before := svc.WalletBalance(owner)
	now = now.AddDate(0, 0, 11)
	if err := svc.markPaid("PPMUPG3", "admin:1", "", ""); err != nil {
		t.Fatal(err)
	}
	if b := svc.WalletBalance(owner); b != before+50_000 {
		t.Fatalf("upgrade gagal harus jadi saldo: %d → %d", before, b)
	}
}
