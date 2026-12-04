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
		{"Antrian", false, []string{"Proses", "Batal"}},
		{"Proses", false, []string{"Siap Ambil", "Batal"}},
		{"Siap Ambil", false, []string{"Selesai", "Batal"}},
		{"Selesai", false, nil},
		{"Batal", false, nil},
		{"Antrian", true, []string{"Selesai", "Batal"}},
	}
	for _, c := range cases {
		got := AllowedNextStatuses(c.current, c.skip)
		if !reflect.DeepEqual(got, c.want) {
			t.Errorf("%s skip=%v: got %v want %v", c.current, c.skip, got, c.want)
		}
	}
}

func TestIsAllowedTransitionNoSkip(t *testing.T) {
	if IsAllowedTransition("Antrian", "Selesai", false) {
		t.Fatal("Antrian -> Selesai must not skip")
	}
	if IsAllowedTransition("Selesai", "Batal", false) {
		t.Fatal("Selesai cannot be cancelled")
	}
	if !IsAllowedTransition("Proses", "Batal", false) {
		t.Fatal("Proses can be cancelled")
	}
}
