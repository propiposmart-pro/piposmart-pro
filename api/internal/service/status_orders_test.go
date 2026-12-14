package service

import (
	"reflect"
	"testing"
)

func TestAllowedNextStatuses(t *testing.T) {
	cases := []struct {
		current string
		skip    bool
		want    []string
	}{
		{"Diterima", false, []string{"Diproses", "Batal"}},
		{"Diproses", false, []string{"Siap Diambil", "Batal"}},
		{"Siap Diambil", false, []string{"Selesai", "Batal"}},
		{"Selesai", false, nil},
		{"Batal", false, nil},
		{"Diterima", true, []string{"Selesai", "Batal"}},
	}
	for _, c := range cases {
		got := AllowedNextStatuses(c.current, c.skip)
		if !reflect.DeepEqual(got, c.want) {
			t.Errorf("%s skip=%v: got %v want %v", c.current, c.skip, got, c.want)
		}
	}
}

func TestIsAllowedTransitionNoSkip(t *testing.T) {
	if IsAllowedTransition("Diterima", "Selesai", false) {
		t.Fatal("Antrian -> Selesai must not skip")
	}
	if IsAllowedTransition("Selesai", "Batal", false) {
		t.Fatal("Selesai cannot be cancelled")
	}
	if !IsAllowedTransition("Diproses", "Batal", false) {
		t.Fatal("Proses can be cancelled")
	}
}
