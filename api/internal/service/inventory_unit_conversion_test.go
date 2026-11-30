package service

import (
	"piposmart/internal/model"
	"testing"
)

func TestInventoryQuantityInBaseUnit(t *testing.T) {
	item := model.InventoryItem{Name: "Plastik", Unit: "kg", UsageUnit: "pcs", UsageConversion: 100}
	for _, test := range []struct {
		unit string
		qty  float64
		want float64
	}{
		{unit: "kg", qty: 2, want: 2},
		{unit: "gram", qty: 250, want: .25},
		{unit: "pcs", qty: 1, want: .01},
	} {
		got, _, err := inventoryQuantityInBaseUnit(item, test.qty, test.unit)
		if err != nil || got != test.want {
			t.Fatalf("unit %s: got %v, err %v; want %v", test.unit, got, err, test.want)
		}
	}
}
