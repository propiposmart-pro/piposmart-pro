package duitku

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"
)

func testClient() *Client {
	return &Client{merchantCode: "DTEST", apiKey: "secret-key", callbackURL: "https://x/cb", returnURL: "https://x/ret",
		http: http.DefaultClient, now: func() time.Time { return time.UnixMilli(1773728479616) }}
}

func sign(key, s string) string {
	m := hmac.New(sha256.New, []byte(key))
	m.Write([]byte(s))
	return hex.EncodeToString(m.Sum(nil))
}

func TestVerifyCallback(t *testing.T) {
	c := testClient()
	cb := Callback{MerchantCode: "DTEST", Amount: "100123", MerchantOrderID: "PPM1", PaymentCode: "SP",
		ResultCode: "00", Reference: "DREF", PublisherOrderID: "PUB1"}
	cb.Signature = sign("secret-key", "DTEST100123PPM1DREFSP00PUB1")
	if !c.VerifyCallback(cb) {
		t.Fatal("signature valid ditolak")
	}
	tampered := cb
	tampered.Amount = "1"
	if c.VerifyCallback(tampered) {
		t.Fatal("nominal diubah diterima")
	}
	other := cb
	other.MerchantCode = "DOTHER"
	if c.VerifyCallback(other) {
		t.Fatal("merchant lain diterima")
	}
	if (&Client{}).VerifyCallback(cb) {
		t.Fatal("client belum dikonfigurasi tidak boleh memverifikasi")
	}
}

func TestCreateInvoiceSignsBody(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		h := sha256.Sum256(body)
		want := sign("secret-key", "DTEST"+r.Header.Get("x-duitku-timestamp")+hex.EncodeToString(h[:]))
		if r.Header.Get("x-duitku-signature") != want || r.Header.Get("x-duitku-signature-version") != "2" ||
			r.Header.Get("x-duitku-timestamp") != "1773728479616" || r.Header.Get("x-duitku-merchantcode") != "DTEST" {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		var got map[string]interface{}
		_ = json.Unmarshal(body, &got)
		if got["merchantOrderId"] != "PPM1" || got["paymentAmount"].(float64) != 100000 || got["callbackUrl"] != "https://x/cb" {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		_, _ = w.Write([]byte(`{"merchantCode":"DTEST","reference":"DREF","paymentUrl":"https://pay/ref","statusCode":"00","statusMessage":"SUCCESS"}`))
	}))
	defer srv.Close()
	c := testClient()
	c.invoiceURL = srv.URL
	res, err := c.CreateInvoice(InvoiceRequest{OrderID: "PPM1", Amount: 100000, ProductDetail: "Membership <Pro> & co",
		Email: "a@b.c", CustomerName: "Toko", Items: []Item{{Name: "Pro", Price: 100000, Quantity: 1}}, ExpiryMinutes: 1440})
	if err != nil || res.Reference != "DREF" || res.PaymentURL != "https://pay/ref" {
		t.Fatalf("invoice gagal: %v %+v", err, res)
	}
}

func TestStatusMapping(t *testing.T) {
	if !(Status{StatusCode: "00"}).IsPaid() || (Status{StatusCode: "01"}).IsPaid() || (Status{StatusCode: "01"}).IsFailed() || !(Status{StatusCode: "02"}).IsFailed() {
		t.Fatal("pemetaan status salah")
	}
	if n, ok := (Status{Amount: "100123.00"}).AmountInt(); !ok || n != 100123 {
		t.Fatal("nominal salah")
	}
}
