package model

import (
	"encoding/json"
	"time"
)

// Kode tier subscription per outlet.
const (
	PlanBasic    = "BASIC"
	PlanBusiness = "BUSINESS"
	PlanPro      = "PRO"
)

// Status akses outlet hasil evaluasi subscription.
const (
	SubscriptionStatusTrial   = "TRIAL"
	SubscriptionStatusActive  = "ACTIVE"
	SubscriptionStatusExpired = "EXPIRED"
)

// TrialDays adalah lama trial gratis outlet baru (akses penuh setara PRO).
const TrialDays = 14

// Plan adalah katalog tier. Features berisi daftar feature link (sama dengan
// argumen middleware.RequireAddon) yang terbuka untuk tier ini. MaxPegawai 0
// berarti tanpa batas. Bisa diubah dari admin tanpa deploy ulang.
type Plan struct {
	Code       string          `gorm:"column:pl_code;primaryKey;size:20" json:"code"`
	Nama       string          `gorm:"column:pl_nama;size:50;not null" json:"nama"`
	Deskripsi  string          `gorm:"column:pl_deskripsi;type:text" json:"deskripsi"`
	Features   json.RawMessage `gorm:"column:pl_features;type:json" json:"features"`
	MaxPegawai int             `gorm:"column:pl_max_pegawai;not null;default:0" json:"max_pegawai"`
	Urutan     int             `gorm:"column:pl_urutan;not null;default:0" json:"urutan"`
	IsActive   bool            `gorm:"column:pl_is_active;not null;default:true" json:"is_active"`
	CreatedAt  time.Time       `gorm:"column:pl_created;autoCreateTime" json:"created_at"`
	UpdatedAt  time.Time       `gorm:"column:pl_updated;autoUpdateTime" json:"updated_at"`

	Products []PlanProduct `gorm:"foreignKey:PlanCode;references:Code" json:"products,omitempty"`
}

func (Plan) TableName() string { return "pp_plans" }

// FeatureList mengembalikan Features sebagai slice.
func (p Plan) FeatureList() []string {
	var out []string
	if len(p.Features) > 0 {
		_ = json.Unmarshal(p.Features, &out)
	}
	return out
}

// PlanProduct memetakan product id store (App Store / Play, dikelola lewat
// RevenueCat) ke tier + durasi. Produk dibuat sebagai consumable /
// non-renewing supaya satu akun store bisa membeli untuk banyak outlet.
type PlanProduct struct {
	ProductID      string `gorm:"column:pp_product_id;primaryKey;size:100" json:"product_id"`
	PlanCode       string `gorm:"column:pp_plan;size:20;not null;index" json:"plan_code"`
	DurationMonths int    `gorm:"column:pp_duration_months;not null" json:"duration_months"`
	// BonusMonths ditambahkan di atas DurationMonths saat klaim (promo 12+2 dst).
	BonusMonths int `gorm:"column:pp_bonus_months;not null;default:0" json:"bonus_months"`
	// PriceIDR adalah harga untuk pembayaran langsung (Duitku / transfer
	// manual), terpisah dari harga store. 0 = produk tidak dijual langsung.
	PriceIDR int64 `gorm:"column:pp_price_idr;not null;default:0" json:"price_idr"`
	// CompareIDR adalah harga coret (harga 1 bulan x total bulan). Selisihnya
	// dengan PriceIDR ditampilkan sebagai "Hemat". 0 = tanpa harga coret.
	CompareIDR int64 `gorm:"column:pp_compare_price_idr;not null;default:0" json:"compare_price_idr"`
	// Badge: label promosi di app, ProductBadgeRecommended / ProductBadgeBestSeller.
	Badge     string    `gorm:"column:pp_badge;size:20;not null;default:''" json:"badge"`
	IsActive  bool      `gorm:"column:pp_is_active;not null;default:true" json:"is_active"`
	CreatedAt time.Time `gorm:"column:pp_created;autoCreateTime" json:"created_at"`
}

func (PlanProduct) TableName() string { return "pp_plan_products" }

const (
	ProductBadgeRecommended = "RECOMMENDED"
	ProductBadgeBestSeller  = "BEST_SELLER"
)

// TotalMonths adalah masa aktif yang diberikan satu pembelian produk ini.
func (p PlanProduct) TotalMonths() int { return p.DurationMonths + p.BonusMonths }

// SubscriptionPurchase adalah ledger setiap pembelian/pemberian masa aktif.
// TransactionID unik mencegah satu transaksi store diklaim dua kali.
type SubscriptionPurchase struct {
	ID             uint   `gorm:"column:sp_id;primaryKey;autoIncrement" json:"id"`
	TransactionID  string `gorm:"column:sp_transaction_id;size:191;not null;uniqueIndex" json:"transaction_id"`
	OutletID       string `gorm:"column:sp_outlet;size:20;not null;index" json:"outlet_id"`
	OwnerUserID    uint   `gorm:"column:sp_owner;not null;index" json:"owner_user_id"`
	ProductID      string `gorm:"column:sp_product_id;size:100" json:"product_id"`
	PlanCode       string `gorm:"column:sp_plan;size:20;not null" json:"plan_code"`
	DurationMonths int    `gorm:"column:sp_duration_months;not null" json:"duration_months"`
	Store          string `gorm:"column:sp_store;size:30" json:"store"` // APP_STORE, PLAY_STORE, ADMIN, ...
	// ConvertedDays: hari tambahan hasil konversi sisa paket lama saat upgrade.
	ConvertedDays int       `gorm:"column:sp_converted_days;not null;default:0" json:"converted_days"`
	PeriodStart   time.Time `gorm:"column:sp_period_start;not null" json:"period_start"`
	PeriodEnd     time.Time `gorm:"column:sp_period_end;not null" json:"period_end"`
	PurchasedAt   time.Time `gorm:"column:sp_purchased_at" json:"purchased_at"`
	Actor         string    `gorm:"column:sp_actor;size:50" json:"actor"`
	RawPayload    string    `gorm:"column:sp_raw;type:longtext" json:"-"`
	CreatedAt     time.Time `gorm:"column:sp_created;autoCreateTime" json:"created_at"`
}

func (SubscriptionPurchase) TableName() string { return "pp_subscription_purchases" }
