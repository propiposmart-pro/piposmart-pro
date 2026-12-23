package service

import (
	"errors"
	"testing"
	"time"

	"piposmart/internal/model"
)

func TestMinDurationRule(t *testing.T) {
	db := openSubscriptionTestDB(t)
	now := time.Date(2026, 12, 1, 10, 0, 0, 0, time.Local)
	clock := func() time.Time { return now }
	svc := NewSubscriptionServiceWith(db, fakeVerifier{}, clock)
	extra := []model.PlanProduct{
		{ProductID: "biz_12m", PlanCode: model.PlanBusiness, DurationMonths: 12, BonusMonths: 2, PriceIDR: 1_279_000, IsActive: true},
		{ProductID: "biz_18m", PlanCode: model.PlanBusiness, DurationMonths: 18, BonusMonths: 2, PriceIDR: 1_949_000, IsActive: true},
		{ProductID: "pro_1m", PlanCode: model.PlanPro, DurationMonths: 1, PriceIDR: 168_000, IsActive: true},
	}
	if err := db.Create(&extra).Error; err != nil {
		t.Fatal(err)
	}
	const outlet = "SUBTMD"
	if err := db.Create(&model.Outlet{ID: outlet, UserID: 9200, Nama: outlet, TrialExpiresAt: now}).Error; err != nil {
		t.Fatal(err)
	}
	add := func(tx, product, store string, months int, end time.Time) {
		t.Helper()
		p := model.SubscriptionPurchase{TransactionID: tx, OutletID: outlet, OwnerUserID: 9200, ProductID: product,
			PlanCode: model.PlanBusiness, DurationMonths: months, Store: store,
			PeriodStart: end.AddDate(0, -months, 0), PeriodEnd: end, PurchasedAt: now}
		if err := db.Create(&p).Error; err != nil {
			t.Fatal(err)
		}
	}

	if r := svc.MinDuration(outlet); r.MinMonths != 0 {
		t.Fatalf("pelanggan baru tanpa batas: %+v", r)
	}

	// Pembelian admin / sandbox tidak menetapkan batas.
	add("ADM-1", "biz_12m", "ADMIN", 14, now.AddDate(0, 6, 0))
	add("SB-1", "biz_12m", "play_store_SANDBOX", 14, now.AddDate(0, 6, 0))
	if r := svc.MinDuration(outlet); r.MinMonths != 0 {
		t.Fatalf("admin/sandbox tidak boleh menetapkan batas: %+v", r)
	}

	// Business 12 bulan berbayar aktif: minimal 12 bulan, paket lain juga.
	add("DUITKU-1", "biz_12m", "DUITKU", 14, now.AddDate(0, 6, 0))
	if r := svc.MinDuration(outlet); r.MinMonths != 12 {
		t.Fatalf("minimal harus 12: %+v", r)
	}
	if err := svc.checkMinDuration(outlet, extra[2]); !errors.Is(err, ErrBelowMinDuration) {
		t.Fatalf("Pro 1 bulan harus ditolak: %v", err)
	}
	if err := svc.checkMinDuration(outlet, extra[0]); err != nil {
		t.Fatalf("12 bulan harus boleh: %v", err)
	}
	if err := svc.checkMinDuration(outlet, extra[1]); err != nil {
		t.Fatalf("18 bulan harus boleh: %v", err)
	}
	if _, err := svc.PayMembershipWithWallet(9200, outlet, "pro_1m", "user:1"); !errors.Is(err, ErrBelowMinDuration) {
		t.Fatalf("bayar saldo di bawah minimal harus ditolak: %v", err)
	}

	// 20 hari setelah habis: masih berlaku. 31 hari: bebas lagi.
	expiry := now.AddDate(0, 6, 0)
	now = expiry.Add(20 * 24 * time.Hour)
	if r := svc.MinDuration(outlet); r.MinMonths != 12 {
		t.Fatalf("masa tenggang 30 hari: %+v", r)
	}
	now = expiry.Add(31 * 24 * time.Hour)
	if r := svc.MinDuration(outlet); r.MinMonths != 0 {
		t.Fatalf("lewat 30 hari harus bebas: %+v", r)
	}
}
