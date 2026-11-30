package service

import (
	"piposmart/internal/model"
	"testing"
)

func TestOwnerIosCatalogFiltersOnlyCoinProducts(t *testing.T) {
	cheap, expensive := "id.piposmart.pro.coin_200", "id.piposmart.pro.coin_5100"
	products := []AppleProductSpec{{ProductID: cheap, ProductType: "COIN", CoinAmount: 200}, {ProductID: expensive, ProductType: "COIN", CoinAmount: 5100}, {ProductID: "pro", ProductType: "OUTLET_PRO"}}
	selected := []model.KoinPackage{{AppleProductID: &expensive, JumlahKoin: 5100}}
	result := filterOwnerIosProducts(products, selected)
	if len(result) != 2 || result[0].ProductID != expensive || result[1].ProductType != "OUTLET_PRO" {
		t.Fatal("owner selection must filter coins while preserving PRO")
	}
	empty := filterOwnerIosProducts(products, nil)
	if len(empty) != 1 || empty[0].ProductType != "OUTLET_PRO" {
		t.Fatal("empty custom catalog must hide all coins but preserve PRO")
	}
	// An allowed master SKU cannot appear until it is in the iOS product catalog.
	unknown := "id.piposmart.pro.coin_999"
	result = filterOwnerIosProducts(products, []model.KoinPackage{{AppleProductID: &unknown}})
	if len(result) != 1 {
		t.Fatal("unknown product appeared in iOS catalog")
	}
}
