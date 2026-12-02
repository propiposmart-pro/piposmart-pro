package database

import (
	"testing"
	"time"

	mysqldriver "github.com/go-sql-driver/mysql"
)

func TestWithSessionTimeZoneKeepsLocLocal(t *testing.T) {
	old := time.Local
	time.Local = time.FixedZone("WIB", 7*3600) // sama seperti di main
	defer func() { time.Local = old }()

	for _, dsn := range []string{
		"u:p@tcp(db:3306)/app?charset=utf8mb4&parseTime=True&loc=Local",
		"u:p?x@tcp(db:3306)/app",
		"u:p@tcp(db:3306)/app?loc=Asia%2FJakarta",
	} {
		cfg, err := mysqldriver.ParseDSN(withSessionTimeZone(dsn))
		if err != nil {
			t.Fatalf("%s: %v", dsn, err)
		}
		if got := cfg.Params["time_zone"]; got != "'+07:00'" {
			t.Fatalf("%s: time_zone = %q", dsn, got)
		}
	}
}
