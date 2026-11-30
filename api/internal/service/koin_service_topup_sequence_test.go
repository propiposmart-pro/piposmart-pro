package service

import "testing"

func TestCustomerTopupTypeUsesPaidSequence(t *testing.T) {
	tests := []struct {
		sequence int
		want     string
	}{
		{sequence: 0, want: ""},
		{sequence: 1, want: "nasabah_baru"},
		{sequence: 2, want: "repeat_topup"},
		{sequence: 5, want: "repeat_topup"},
	}

	for _, tt := range tests {
		if got := customerTopupType(tt.sequence); got != tt.want {
			t.Fatalf("customerTopupType(%d) = %q, want %q", tt.sequence, got, tt.want)
		}
	}
}
