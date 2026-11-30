package service

import (
	"math"
	"strings"
	"testing"
)

func TestAdminInjectCoinRejectsInvalidPaymentBeforeWriting(t *testing.T) {
	svc := &KoinService{}
	for _, nominal := range []float64{0, -100, 100.5, math.NaN(), math.Inf(1)} {
		if err := svc.AdminInjectCoin("634.001", 5100, "Pembayaran manual", "transfer", nil, "admin", nominal); err == nil {
			t.Errorf("expected invalid payment %v to be rejected", nominal)
		}
	}
}

func TestAdminInjectCoinRejectsLongCustomerMessage(t *testing.T) {
	svc := &KoinService{}
	if err := svc.AdminInjectCoin("634.001", 5100, "Internal", "transfer", nil, "admin", 397800, strings.Repeat("a", 201)); err == nil {
		t.Fatal("expected customer message over 200 characters to be rejected before writing")
	}
}
