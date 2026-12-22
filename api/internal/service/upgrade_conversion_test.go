package service

import (
	"math"
	"testing"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/thirdparty/revenuecat"
)

func TestUpgradeConversion(t *testing.T) {
	db := openSubscriptionTestDB(t)
	extra := []model.PlanProduct{
		{ProductID: "basic_12m", PlanCode: model.PlanBasic, DurationMonths: 12, BonusMonths: 1, PriceIDR: 798000, IsActive: true},
		{ProductID: "biz_12m", PlanCode: model.PlanBusiness, DurationMonths: 12, BonusMonths: 2, PriceIDR: 1279000, IsActive: true},
	}
	if err := db.Create(&extra).Error; err != nil {
		t.Fatal(err)
	}
	start := time.Date(2026, 1, 1, 10, 0, 0, 0, time.Local)
	if err := db.Create(&model.Outlet{ID: "SUBT5", UserID: 9005, Nama: "Upgrade", TrialExpiresAt: start}).Error; err != nil {
		t.Fatal(err)
	}
	v := fakeVerifier{tx: &revenuecat.Transaction{ID: "rc", Store: "PLAY_STORE", PurchaseDate: start}}
	svc := NewSubscriptionServiceWith(db, v, func() time.Time { return start })

	// Dua pembelian Basic 12+1 bertumpuk.
	for _, id := range []string{"U1", "U2"} {
		if _, err := svc.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9005, OutletID: "SUBT5", ProductID: "basic_12m", TransactionID: id}); err != nil {
			t.Fatal(err)
		}
	}

	// 200 hari kemudian upgrade ke Business 12+2.
	now := start.AddDate(0, 0, 200)
	later := NewSubscriptionServiceWith(db, v, func() time.Time { return now })

	p1End := start.AddDate(0, 13, 0)
	p2End := p1End.AddDate(0, 13, 0)
	oldRate1 := 798000 / productDays(start, 13)
	oldRate2 := 798000 / productDays(p1End, 13)
	value := p1End.Sub(now).Hours()/24*oldRate1 + p2End.Sub(p1End).Hours()/24*oldRate2
	newRate := 1279000 / productDays(now, 14)
	want := int(math.Floor(value / newRate))

	q, err := later.UpgradeQuote("SUBT5", "biz_12m")
	if err != nil || q.Downgrade || q.FromPlan != model.PlanBasic || q.ExtraDays != want {
		t.Fatalf("quote salah: %+v %v (mau %d)", q, err, want)
	}
	if want < 380 || want > 410 { // ±585 hari × 2.046 ÷ 3.045 ≈ 393
		t.Fatalf("hari tambahan tidak masuk akal: %d", want)
	}

	res, err := later.ClaimPurchase(ClaimPurchaseInput{OwnerUserID: 9005, OutletID: "SUBT5", ProductID: "biz_12m", TransactionID: "U3"})
	if err != nil {
		t.Fatal(err)
	}
	if res.Access.PlanCode != model.PlanBusiness || !res.PeriodEnd.Equal(now.AddDate(0, 14, want)) {
		t.Fatalf("periode upgrade salah: %v %+v (mau +%d hari)", res.PeriodEnd, res.Access, want)
	}
	var stored model.SubscriptionPurchase
	db.Where("sp_transaction_id = ?", "U3").First(&stored)
	if stored.ConvertedDays != want {
		t.Fatalf("converted_days tidak tersimpan: %d", stored.ConvertedDays)
	}

	// Kembali ke Basic = downgrade.
	if q, _ := later.UpgradeQuote("SUBT5", "basic_12m"); !q.Downgrade {
		t.Fatalf("Business → Basic harus downgrade: %+v", q)
	}
	// Perpanjang Business: tanpa konversi.
	if q, _ := later.UpgradeQuote("SUBT5", "biz_12m"); q.ExtraDays != 0 || q.FromPlan != "" {
		t.Fatalf("plan sama tidak dikonversi: %+v", q)
	}
}
