package admin

import "testing"

func TestValidateKoinPackage(t *testing.T) {
	tests := []struct {
		name      string
		jumlah    int
		discount  int
		productID string
		wantID    string
		wantErr   bool
	}{
		{name: "valid Apple SKU", jumlah: 2500, discount: 0, productID: " id.piposmart.pro.coin_2500 ", wantID: "id.piposmart.pro.coin_2500"},
		{name: "package without Apple SKU", jumlah: 500, discount: 5},
		{name: "invalid amount", jumlah: 0, discount: 0, wantErr: true},
		{name: "invalid discount", jumlah: 100, discount: 101, wantErr: true},
		{name: "wrong bundle prefix", jumlah: 100, productID: "com.example.coin_100", wantErr: true},
		{name: "non coin SKU", jumlah: 100, productID: "id.piposmart.pro.outlet_pro_activation", wantErr: true},
		{name: "amount does not match SKU", jumlah: 2500, productID: "id.piposmart.pro.coin_5000", wantErr: true},
		{name: "non numeric suffix", jumlah: 2500, productID: "id.piposmart.pro.coin_promo", wantErr: true},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := validateKoinPackage(tt.jumlah, tt.discount, tt.productID)
			if (err != nil) != tt.wantErr {
				t.Fatalf("validateKoinPackage() error = %v, wantErr %v", err, tt.wantErr)
			}
			if tt.wantErr {
				return
			}
			if tt.wantID == "" {
				if got != nil {
					t.Fatalf("validateKoinPackage() = %q, want nil", *got)
				}
				return
			}
			if got == nil || *got != tt.wantID {
				t.Fatalf("validateKoinPackage() = %v, want %q", got, tt.wantID)
			}
		})
	}
}
