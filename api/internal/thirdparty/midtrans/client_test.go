package midtrans

import (
	"crypto/sha512"
	"encoding/hex"
	"testing"
)

func TestVerifySignature(t *testing.T) {
	c := &Client{serverKey: "SB-Mid-server-test"}
	st := Status{OrderID: "PPM1", StatusCode: "200", GrossAmount: "150000.00"}
	sum := sha512.Sum512([]byte(st.OrderID + st.StatusCode + st.GrossAmount + c.serverKey))
	st.SignatureKey = hex.EncodeToString(sum[:])
	if !c.VerifySignature(st) {
		t.Fatal("signature valid ditolak")
	}
	st.GrossAmount = "1.00"
	if c.VerifySignature(st) {
		t.Fatal("signature dengan nominal diubah diterima")
	}
	if (&Client{}).VerifySignature(st) {
		t.Fatal("client tanpa server key tidak boleh memverifikasi")
	}
}

func TestStatusMapping(t *testing.T) {
	cases := []struct {
		st           Status
		paid, failed bool
	}{
		{Status{TransactionStatus: "settlement"}, true, false},
		{Status{TransactionStatus: "capture", FraudStatus: "accept"}, true, false},
		{Status{TransactionStatus: "capture", FraudStatus: "challenge"}, false, false},
		{Status{TransactionStatus: "pending"}, false, false},
		{Status{TransactionStatus: "expire"}, false, true},
		{Status{TransactionStatus: "deny"}, false, true},
	}
	for _, tc := range cases {
		if tc.st.IsPaid() != tc.paid || tc.st.IsFailed() != tc.failed {
			t.Errorf("%+v: paid=%v failed=%v", tc.st, tc.st.IsPaid(), tc.st.IsFailed())
		}
	}
}
