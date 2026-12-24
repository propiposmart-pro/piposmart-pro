package model

import "time"

// Jenis order pembayaran langsung.
const (
	PaymentKindMembership = "MEMBERSHIP" // beli paket untuk satu outlet
	PaymentKindTopup      = "TOPUP"      // isi saldo owner
	PaymentKindUpgrade    = "UPGRADE"    // upgrade sisa masa aktif (bayar selisih)
)

// Jenis mutasi saldo owner.
const (
	WalletEntryTopup    = "TOPUP"    // isi saldo (Duitku / transfer / App Store)
	WalletEntryBonus    = "BONUS"    // bonus paket top up
	WalletEntryPurchase = "PURCHASE" // bayar membership outlet dari saldo
	WalletEntryAdjust   = "ADJUST"   // koreksi admin (+/-), wajib alasan
	WalletEntryRefund   = "REFUND"   // top up App Store yang di-refund Apple
)

// TopupPackage adalah nominal top up saldo yang dijual. Satu katalog untuk
// semua platform: Duitku/transfer membayar Amount, iOS membeli produk
// consumable IOSProductID. Saldo yang masuk selalu Amount + Bonus.
type TopupPackage struct {
	ID           string    `gorm:"column:tp_id;primaryKey;size:50" json:"id"`
	Amount       int64     `gorm:"column:tp_amount;not null" json:"amount"`
	Bonus        int64     `gorm:"column:tp_bonus;not null;default:0" json:"bonus"`
	IOSProductID string    `gorm:"column:tp_ios_product_id;size:100;uniqueIndex" json:"ios_product_id"`
	IsActive     bool      `gorm:"column:tp_is_active;not null" json:"is_active"`
	SortOrder    int       `gorm:"column:tp_sort;not null;default:0" json:"sort_order"`
	CreatedAt    time.Time `gorm:"column:created" json:"created_at"`
	UpdatedAt    time.Time `gorm:"column:updated" json:"updated_at"`
}

func (TopupPackage) TableName() string { return "pp_topup_packages" }

// Credit: saldo yang diterima owner untuk paket ini.
func (p TopupPackage) Credit() int64 { return p.Amount + p.Bonus }

// Wallet menyimpan saldo terkini per owner; baris ini dikunci (FOR UPDATE)
// setiap kali saldo berubah sehingga mutasi paralel tidak bisa membuat minus.
type Wallet struct {
	OwnerUserID uint      `gorm:"column:wl_owner;primaryKey;autoIncrement:false" json:"owner_user_id"`
	Balance     int64     `gorm:"column:wl_balance;not null;default:0" json:"balance"`
	UpdatedAt   time.Time `gorm:"column:wl_updated" json:"updated_at"`
}

func (Wallet) TableName() string { return "pp_wallets" }

// WalletEntry adalah satu mutasi saldo. Ref unik membuat setiap sumber
// (order, transaksi App Store, pembelian) hanya bisa dicatat sekali.
type WalletEntry struct {
	ID           uint      `gorm:"column:we_id;primaryKey;autoIncrement" json:"id"`
	OwnerUserID  uint      `gorm:"column:we_owner;not null;index" json:"owner_user_id"`
	Type         string    `gorm:"column:we_type;size:20;not null" json:"type"`
	Amount       int64     `gorm:"column:we_amount;not null" json:"amount"` // + masuk, - keluar
	BalanceAfter int64     `gorm:"column:we_balance_after;not null" json:"balance_after"`
	Ref          string    `gorm:"column:we_ref;size:120;not null;uniqueIndex" json:"ref"`
	OutletID     string    `gorm:"column:we_outlet;size:20" json:"outlet_id,omitempty"`
	Note         string    `gorm:"column:we_note;size:255" json:"note,omitempty"`
	Actor        string    `gorm:"column:we_actor;size:50" json:"actor"`
	CreatedAt    time.Time `gorm:"column:we_created;autoCreateTime" json:"created_at"`
}

func (WalletEntry) TableName() string { return "pp_wallet_entries" }
