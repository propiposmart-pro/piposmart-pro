package database

import (
	"testing"

	"piposmart/internal/model"
)

func TestDefaultPlanProductsCatalog(t *testing.T) {
	got := map[string]model.PlanProduct{}
	for _, p := range DefaultPlanProducts() {
		got[p.ProductID] = p
	}
	if len(got) != 14 {
		t.Fatalf("want 14 products, got %d", len(got))
	}
	type want struct {
		months, bonus  int
		price, compare int64
		badge          string
	}
	cases := map[string]want{
		"id.piposmart.pro.basic_9m":     {9, 0, 678_000, 702_000, ""},
		"id.piposmart.pro.basic_12m":    {12, 1, 798_000, 1_014_000, model.ProductBadgeBestSeller},
		"id.piposmart.pro.basic_18m":    {18, 2, 1_398_000, 1_560_000, model.ProductBadgeRecommended},
		"id.piposmart.pro.business_6m":  {6, 0, 708_000, 0, ""},
		"id.piposmart.pro.business_24m": {24, 4, 2_558_000, 3_304_000, ""},
		"id.piposmart.pro.pro_1m":       {1, 0, 168_000, 0, ""},
		"id.piposmart.pro.pro_12m":      {12, 6, 1_688_000, 3_024_000, model.ProductBadgeBestSeller},
		"id.piposmart.pro.pro_24m":      {24, 12, 3_368_000, 6_048_000, model.ProductBadgeRecommended},
	}
	for id, w := range cases {
		p, ok := got[id]
		if !ok {
			t.Errorf("%s hilang", id)
			continue
		}
		g := want{p.DurationMonths, p.BonusMonths, p.PriceIDR, p.CompareIDR, p.Badge}
		if g != w {
			t.Errorf("%s = %+v, want %+v", id, g, w)
		}
	}
	for _, gone := range []string{"id.piposmart.pro.basic_1m", "id.piposmart.pro.business_1m", "id.piposmart.pro.pro_18m"} {
		if _, ok := got[gone]; ok {
			t.Errorf("%s tidak ada di price list", gone)
		}
	}
	// Tiap paket punya tepat satu Rekomendasi dan satu Terlaris.
	badges := map[string]map[string]int{}
	for _, p := range got {
		if badges[p.PlanCode] == nil {
			badges[p.PlanCode] = map[string]int{}
		}
		badges[p.PlanCode][p.Badge]++
	}
	for plan, b := range badges {
		if b[model.ProductBadgeRecommended] != 1 || b[model.ProductBadgeBestSeller] != 1 {
			t.Errorf("%s badges = %v", plan, b)
		}
	}
}
