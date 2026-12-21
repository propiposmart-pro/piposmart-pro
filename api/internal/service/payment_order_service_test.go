package service

import (
	"testing"
	"time"

	"piposmart/internal/model"
)

func TestManualTransferOrderLifecycle(t *testing.T) {
	db := openSubscriptionTestDB(t)
	if err := db.Create(&model.PaymentBankAccount{Bank: "BCA", Number: "1", Name: "PT Test", IsActive: true}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&model.PaymentBankAccount{Bank: "BRI", Number: "2", Name: "Nonaktif", IsActive: false}).Error; err != nil {
		t.Fatal(err)
	}
	now := time.Date(2026, 12, 1, 10, 0, 0, 0, time.Local)
	if err := db.Create(&model.Outlet{ID: "SUBT9", UserID: 9009, Nama: "Test", TrialExpiresAt: now}).Error; err != nil {
		t.Fatal(err)
	}
	svc := NewSubscriptionServiceWith(db, fakeVerifier{}, func() time.Time { return now })

	if _, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: 1, OutletID: "SUBT9", ProductID: "biz_1m", Method: "MANUAL"}); err == nil {
		t.Fatal("owner lain tidak boleh membuat order")
	}
	if _, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: 9009, OutletID: "SUBT9", ProductID: "pro_12m", Method: "MANUAL"}); err == nil {
		t.Fatal("produk tanpa harga IDR tidak boleh dijual langsung")
	}
	res, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: 9009, OutletID: "SUBT9", ProductID: "biz_1m", Method: "MANUAL"})
	if err != nil {
		t.Fatal(err)
	}
	o := res.Order
	if o.UniqueCode < 1 || o.Amount != 100000+int64(o.UniqueCode) || len(res.BankAccounts) != 1 {
		t.Fatalf("order manual salah: %+v", res)
	}

	if _, err := svc.UploadPaymentProof(o.ID, "SUBT9", "https://x/proof.webp", ""); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.AdminRejectPayment(o.ID, "admin:1", "nominal beda"); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.UploadPaymentProof(o.ID, "SUBT9", "https://x/proof2.webp", ""); err != nil {
		t.Fatalf("upload ulang setelah ditolak harus boleh: %v", err)
	}

	paid, err := svc.AdminApprovePayment(o.ID, "admin:1")
	if err != nil || paid.Status != model.PaymentStatusPaid {
		t.Fatalf("approve gagal: %+v %v", paid, err)
	}
	if _, err := svc.AdminApprovePayment(o.ID, "admin:1"); err == nil {
		t.Fatal("approve kedua harus ditolak")
	}
	// markPaid langsung (mis. webhook ganda) tetap satu grant.
	if err := svc.markPaid(o.ID, "x", "", ""); err != nil {
		t.Fatal(err)
	}
	var n int64
	db.Model(&model.SubscriptionPurchase{}).Where("sp_outlet = ?", "SUBT9").Count(&n)
	acc, _ := svc.AccessFor("SUBT9")
	if n != 1 || acc.Status != model.SubscriptionStatusActive || !acc.ExpiresAt.Equal(now.AddDate(0, 1, 0)) {
		t.Fatalf("grant harus tepat sekali: purchases=%d acc=%+v", n, acc)
	}
}
