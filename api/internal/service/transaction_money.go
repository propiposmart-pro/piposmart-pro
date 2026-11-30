package service

import "math"

// transactionMoney removes binary floating-point residue at monetary boundaries.
// Preserve cents; outlet rounding (e.g. Rp500) remains a separate operation.
func transactionMoney(value float64) float64 {
	return math.Round(value*100) / 100
}
