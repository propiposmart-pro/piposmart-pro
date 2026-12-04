package database

import "testing"

func TestDefaultPlanProductsCatalog(t *testing.T) {
	got := map[string][2]int{}
	for _, p := range DefaultPlanProducts() {
		got[p.ProductID] = [2]int{p.DurationMonths, p.BonusMonths}
	}
	if len(got) != 15 {
		t.Fatalf("want 15 products, got %d", len(got))
	}
	want := map[string][2]int{
		"id.piposmart.pro.basic_9m":     {9, 0},
		"id.piposmart.pro.pro_1m":       {1, 0},
		"id.piposmart.pro.basic_12m":    {12, 1},
		"id.piposmart.pro.business_24m": {24, 4},
		"id.piposmart.pro.pro_18m":      {18, 4},
		"id.piposmart.pro.pro_24m":      {24, 6},
	}
	for _, gone := range []string{"id.piposmart.pro.basic_1m", "id.piposmart.pro.basic_6m", "id.piposmart.pro.business_1m"} {
		if _, ok := got[gone]; ok {
			t.Errorf("%s tidak ada di price list", gone)
		}
	}
	for id, w := range want {
		if got[id] != w {
			t.Errorf("%s = %v, want %v", id, got[id], w)
		}
	}
}
