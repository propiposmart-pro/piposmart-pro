package model

import "time"

// Metode pembayaran membership langsung (di luar in-app purchase store).
const (
	PaymentMethodDuitku = "DUITKU"
	PaymentMethodManual = "MANUAL"
)

// Status order pembayaran membership.
const (
	PaymentStatusPending       = "PENDING"        // menunggu dibayar / upload bukti
	PaymentStatusWaitingReview = "WAITING_REVIEW" // bukti transfer diunggah, menunggu admin
	PaymentStatusPaid          = "PAID"           // lunas, masa aktif sudah diberikan
	PaymentStatusRejected      = "REJECTED"       // bukti ditolak admin
	PaymentStatusExpired       = "EXPIRED"        // lewat batas waktu / gagal di Duitku
	PaymentStatusCancelled     = "CANCELLED"      // dibatalkan pembeli
)

// PaymentOrder adalah order pembelian membership (Kind MEMBERSHIP) atau top up
// saldo owner (Kind TOPUP, ProductID = id paket top up) lewat Duitku atau transfer
// manual. Pembelian via App Store / Play Store tetap lewat /subscriptions/claim.
// Saat lunas, masa aktif dicatat ke SubscriptionPurchase dengan TransactionID
// "<METHOD>-<order id>" sehingga satu order tidak bisa diberikan dua kali.
type PaymentOrder struct {
	ID             string     `gorm:"column:po_id;primaryKey;size:40" json:"id"`
	OutletID       string     `gorm:"column:po_outlet;size:20;not null;index" json:"outlet_id"`
	OwnerUserID    uint       `gorm:"column:po_owner;not null;index" json:"owner_user_id"`
	ProductID      string     `gorm:"column:po_product_id;size:100;not null" json:"product_id"`
	PlanCode       string     `gorm:"column:po_plan;size:20;not null" json:"plan_code"`
	DurationMonths int        `gorm:"column:po_duration_months;not null" json:"duration_months"`
	BaseAmount     int64      `gorm:"column:po_base_amount;not null" json:"base_amount"`
	UniqueCode     int        `gorm:"column:po_unique_code;not null;default:0" json:"unique_code"`
	Bonus          int64      `gorm:"column:po_bonus;not null;default:0" json:"bonus"` // top up: bonus saldo dikunci saat order dibuat
	Amount         int64      `gorm:"column:po_amount;not null" json:"amount"`
	Kind           string     `gorm:"column:po_kind;size:20;not null;default:MEMBERSHIP;index" json:"kind"`
	Method         string     `gorm:"column:po_method;size:20;not null;index" json:"method"`
	Status         string     `gorm:"column:po_status;size:20;not null;index" json:"status"`
	RedirectURL    string     `gorm:"column:po_redirect_url;size:255" json:"redirect_url,omitempty"`
	ProofURL       string     `gorm:"column:po_proof_url;size:500" json:"proof_url,omitempty"`
	ProofNote      string     `gorm:"column:po_proof_note;size:255" json:"proof_note,omitempty"`
	RejectReason   string     `gorm:"column:po_reject_reason;size:255" json:"reject_reason,omitempty"`
	ExpiresAt      time.Time  `gorm:"column:po_expires_at;not null" json:"expires_at"`
	PaidAt         *time.Time `gorm:"column:po_paid_at" json:"paid_at,omitempty"`
	ReviewedBy     string     `gorm:"column:po_reviewed_by;size:50" json:"reviewed_by,omitempty"`
	Actor          string     `gorm:"column:po_actor;size:50" json:"actor"`
	GatewayRef     string     `gorm:"column:po_gateway_ref;size:100" json:"-"`
	RawPayload     string     `gorm:"column:po_raw;type:longtext" json:"-"`
	CreatedAt      time.Time  `gorm:"column:po_created;autoCreateTime" json:"created_at"`
	UpdatedAt      time.Time  `gorm:"column:po_updated;autoUpdateTime" json:"updated_at"`
}

func (PaymentOrder) TableName() string { return "pp_payment_orders" }

// PaymentBankAccount: rekening tujuan transfer manual membership, dikelola
// dari admin-web. Hanya yang aktif ditampilkan ke pembeli.
type PaymentBankAccount struct {
	ID        uint      `gorm:"column:pba_id;primaryKey;autoIncrement" json:"id"`
	Bank      string    `gorm:"column:pba_bank;size:50;not null" json:"bank"`
	Number    string    `gorm:"column:pba_number;size:50;not null" json:"number"`
	Name      string    `gorm:"column:pba_name;size:100;not null" json:"name"`
	IsActive  bool      `gorm:"column:pba_is_active;not null" json:"is_active"` // tanpa default: false harus ikut tersimpan
	SortOrder int       `gorm:"column:pba_sort;not null;default:0" json:"sort_order"`
	CreatedAt time.Time `gorm:"column:created" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:updated" json:"updated_at"`
}

func (PaymentBankAccount) TableName() string { return "pp_bank_accounts" }
