package middleware

import "testing"

func TestHasPermissionLegacyModules(t *testing.T) {
	legacy := `{"pegawai":["read"],"transaksi":["all"]}`
	cases := []struct {
		perms, module, action string
		want                  bool
	}{
		{legacy, "inventory", "read", false}, // inventory harus diberi izin
		{legacy, "payroll", "read", true},    // ikut izin pegawai
		{legacy, "payroll", "update", false}, // pegawai tidak punya update
		{legacy, "absensi", "read", true},
		{`{"inventory":[]}`, "inventory", "read", false}, // role baru tanpa izin
		{`{"inventory":["read"]}`, "inventory", "update", false},
		{`{"payroll":[],"pegawai":["all"]}`, "payroll", "read", false},
		{`{"absensi":["all"]}`, "absensi", "update", true},
	}
	for _, tc := range cases {
		if got := HasPermission(tc.perms, tc.module, tc.action); got != tc.want {
			t.Errorf("HasPermission(%s, %s, %s) = %v, want %v", tc.perms, tc.module, tc.action, got, tc.want)
		}
	}
}
