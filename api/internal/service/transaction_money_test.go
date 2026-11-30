package service

import (
	"math"
	"testing"
)

func TestTransactionMoneyFractionalWeight(t *testing.T) {
	price, weight := 5500.0, 2.8
	total := transactionMoney(price * weight)
	if total != 15400 {
		t.Fatalf("fractional weight total = %.18f", total)
	}
	// Residue must not make an exact Rp500 boundary round down a full step.
	price, weight = 5000, 2.8
	total = transactionMoney(price * weight)
	if math.Floor(total/500)*500 != 14000 || math.Ceil(total/500)*500 != 14000 {
		t.Fatalf("outlet rounding boundary changed: %.18f", total)
	}
	// Preserve real fractions from discounts instead of rounding all money to rupiah.
	discount := transactionMoney(15405 * 0.025)
	if discount != 385.13 || transactionMoney(15405-discount) != 15019.87 {
		t.Fatalf("discount precision changed: %v", discount)
	}
}
