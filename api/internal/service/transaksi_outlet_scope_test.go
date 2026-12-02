package service

import (
	"strings"
	"testing"

	"piposmart/internal/model"

	"gorm.io/driver/mysql"
	"gorm.io/gorm"
)

// Tes tanpa database: DryRun hanya menyusun SQL, tidak menjalankannya.
func TestTransaksiLookupIsScopedToOutlet(t *testing.T) {
	db, err := gorm.Open(mysql.New(mysql.Config{
		DSN:                       "u:p@tcp(127.0.0.1:1)/x?parseTime=true",
		SkipInitializeWithVersion: true,
	}), &gorm.Config{DryRun: true, DisableAutomaticPing: true})
	if err != nil {
		t.Fatal(err)
	}

	var trx model.Transaksi
	stmt := transaksiByIDInOutlet(db, "TRX-1", "OUTLET-A").First(&trx).Statement
	sql := stmt.SQL.String()

	if !strings.Contains(sql, "tr_outlet") {
		t.Fatalf("query transaksi harus memfilter tr_outlet: %s", sql)
	}
	found := false
	for _, v := range stmt.Vars {
		if v == "OUTLET-A" {
			found = true
		}
	}
	if !found {
		t.Fatalf("outlet dari token harus ikut sebagai parameter: %v", stmt.Vars)
	}
}
