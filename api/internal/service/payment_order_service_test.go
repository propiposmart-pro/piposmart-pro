package service

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/thirdparty/duitku"
)

func TestManualTransferOrderLifecycle(t *testing.T) {
	db := openSubscriptionTestDB(t)
	// Lewat service admin, supaya rekening nonaktif benar-benar tersimpan nonaktif.
	seed := NewSubscriptionServiceWith(db, fakeVerifier{}, time.Now)
	inactive := false
	if _, err := seed.AdminCreateBankAccount(BankAccountInput{Bank: "BCA", Number: "1", Name: "PT Test"}); err != nil {
		t.Fatal(err)
	}
	if _, err := seed.AdminCreateBankAccount(BankAccountInput{Bank: "BRI", Number: "2", Name: "Nonaktif", IsActive: &inactive}); err != nil {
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

// TestDuitkuOrderLifecycle mensimulasikan alur Duitku end-to-end dengan server
// Duitku tiruan: invoice bertanda tangan, callback bertanda tangan, cek status
// ulang, lalu masa aktif diberikan tepat sekali.
func TestDuitkuOrderLifecycle(t *testing.T) {
	db := openSubscriptionTestDB(t)
	now := time.Date(2026, 12, 1, 10, 0, 0, 0, time.Local)
	if err := db.Create(&model.Outlet{ID: "SUBT8", UserID: 9008, Nama: "Laundry Test", TrialExpiresAt: now}).Error; err != nil {
		t.Fatal(err)
	}

	const merchant, apiKey = "DTEST", "sandbox-key"
	sign := func(s string) string {
		m := hmac.New(sha256.New, []byte(apiKey))
		m.Write([]byte(s))
		return hex.EncodeToString(m.Sum(nil))
	}
	var mu sync.Mutex
	status := map[string][2]string{} // order id -> {statusCode, amount}
	setStatus := func(id, code, amount string) { mu.Lock(); status[id] = [2]string{code, amount}; mu.Unlock() }

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		switch r.URL.Path {
		case "/invoice":
			h := sha256.Sum256(body)
			if r.Header.Get("x-duitku-signature") != sign(merchant+r.Header.Get("x-duitku-timestamp")+hex.EncodeToString(h[:])) {
				w.WriteHeader(http.StatusUnauthorized)
				return
			}
			var req map[string]interface{}
			_ = json.Unmarshal(body, &req)
			id := req["merchantOrderId"].(string)
			setStatus(id, "01", fmt.Sprint(int64(req["paymentAmount"].(float64))))
			fmt.Fprintf(w, `{"merchantCode":%q,"reference":"REF-%s","paymentUrl":"https://pay.test/%s","statusCode":"00","statusMessage":"SUCCESS"}`, merchant, id, id)
		case "/status":
			var req map[string]string
			_ = json.Unmarshal(body, &req)
			if req["signature"] != sign(merchant+req["merchantOrderId"]) {
				w.WriteHeader(http.StatusUnauthorized)
				return
			}
			mu.Lock()
			st := status[req["merchantOrderId"]]
			mu.Unlock()
			fmt.Fprintf(w, `{"merchantOrderId":%q,"reference":"REF-%s","amount":%q,"fee":"0.00","statusCode":%q,"statusMessage":"x"}`,
				req["merchantOrderId"], req["merchantOrderId"], st[1], st[0])
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer srv.Close()

	svc := NewSubscriptionServiceWith(db, fakeVerifier{}, func() time.Time { return now }).WithDuitku(duitku.New(duitku.Config{
		MerchantCode: merchant, APIKey: apiKey, CallbackURL: "https://api.test/cb", ReturnURL: "https://app.test",
		InvoiceURL: srv.URL + "/invoice", StatusURL: srv.URL + "/status",
	}))
	callback := func(orderID, amount, result string) duitku.Callback {
		cb := duitku.Callback{MerchantCode: merchant, Amount: amount, MerchantOrderID: orderID, PaymentCode: "SP",
			ResultCode: result, Reference: "REF-" + orderID, PublisherOrderID: "PUB1"}
		cb.Signature = sign(cb.MerchantCode + cb.Amount + cb.MerchantOrderID + cb.Reference + cb.PaymentCode + cb.ResultCode + cb.PublisherOrderID)
		return cb
	}
	purchases := func() int64 {
		var n int64
		db.Model(&model.SubscriptionPurchase{}).Where("sp_outlet = ?", "SUBT8").Count(&n)
		return n
	}

	if !svc.PaymentOptionsInfo().DuitkuEnabled {
		t.Fatal("Duitku harus terbaca aktif")
	}

	// 1. Buat order: invoice diterima, reference + URL bayar tersimpan.
	res, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: 9008, OutletID: "SUBT8", ProductID: "biz_1m", Method: model.PaymentMethodDuitku})
	if err != nil {
		t.Fatal(err)
	}
	o := res.Order
	if o.Amount != 100000 || o.UniqueCode != 0 || o.RedirectURL != "https://pay.test/"+o.ID || o.GatewayRef != "REF-"+o.ID {
		t.Fatalf("order Duitku salah: %+v", o)
	}

	// 2. Pembeli kembali ke app sebelum bayar: tetap pending.
	got, err := svc.GetPaymentOrder(o.ID, "SUBT8")
	if err != nil || got.Status != model.PaymentStatusPending {
		t.Fatalf("harus masih pending: %+v %v", got, err)
	}

	// 3. Callback palsu ditolak, tidak ada grant.
	bad := callback(o.ID, "100000", "00")
	bad.Signature = sign("palsu")
	if err := svc.HandleDuitkuCallback(bad); err == nil || purchases() != 0 {
		t.Fatal("callback dengan signature salah harus ditolak")
	}

	// 4. Callback sukses yang bertanda tangan benar, tapi Duitku bilang belum
	//    lunas: tidak ada grant (status diambil ulang dari Duitku).
	if err := svc.HandleDuitkuCallback(callback(o.ID, "100000", "00")); err != nil || purchases() != 0 {
		t.Fatalf("callback tanpa pelunasan di Duitku tidak boleh memberi akses: %v", err)
	}

	// 5. Dibayar: callback sukses → order lunas, masa aktif diberikan.
	setStatus(o.ID, "00", "100000")
	if err := svc.HandleDuitkuCallback(callback(o.ID, "100000", "00")); err != nil {
		t.Fatal(err)
	}
	got, _ = svc.GetPaymentOrder(o.ID, "SUBT8")
	acc, _ := svc.AccessFor("SUBT8")
	if got.Status != model.PaymentStatusPaid || purchases() != 1 || acc.Status != model.SubscriptionStatusActive ||
		acc.PlanCode != model.PlanBusiness || !acc.ExpiresAt.Equal(now.AddDate(0, 1, 0)) {
		t.Fatalf("pembayaran Duitku harus mengaktifkan Business 1 bulan: order=%+v purchases=%d acc=%+v", got, purchases(), acc)
	}

	// 6. Callback ganda (Duitku mengulang sampai 5x): tetap satu grant.
	if err := svc.HandleDuitkuCallback(callback(o.ID, "100000", "00")); err != nil || purchases() != 1 {
		t.Fatalf("callback ganda harus idempoten: %v purchases=%d", err, purchases())
	}

	// 7. Nominal di Duitku tidak sama dengan order: ditolak.
	res2, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: 9008, OutletID: "SUBT8", ProductID: "biz_1m", Method: model.PaymentMethodDuitku})
	if err != nil {
		t.Fatal(err)
	}
	setStatus(res2.Order.ID, "00", "1000")
	if err := svc.HandleDuitkuCallback(callback(res2.Order.ID, "1000", "00")); err == nil || purchases() != 1 {
		t.Fatal("nominal yang tidak cocok tidak boleh memberi akses")
	}

	// 8. Gagal / kedaluwarsa di Duitku: order ditutup.
	res3, err := svc.CreatePaymentOrder(CreatePaymentOrderInput{OwnerUserID: 9008, OutletID: "SUBT8", ProductID: "biz_1m", Method: model.PaymentMethodDuitku})
	if err != nil {
		t.Fatal(err)
	}
	setStatus(res3.Order.ID, "02", "100000")
	if err := svc.HandleDuitkuCallback(callback(res3.Order.ID, "100000", "01")); err != nil {
		t.Fatal(err)
	}
	got, _ = svc.GetPaymentOrder(res3.Order.ID, "SUBT8")
	if got.Status != model.PaymentStatusExpired || purchases() != 1 {
		t.Fatalf("order gagal harus EXPIRED tanpa grant: %+v", got)
	}
}
