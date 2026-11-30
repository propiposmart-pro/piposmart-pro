package model

import "time"

// TransactionDeletion keeps a durable recovery snapshot and immutable deletion audit.
// The snapshot is never returned through the admin API.
type TransactionDeletion struct {
	ID            string     `gorm:"primaryKey;size:36" json:"id"`
	OutletID      string     `gorm:"size:20;index" json:"outlet_id"`
	Invoice       string     `gorm:"size:60;index" json:"invoice"`
	CustomerName  string     `gorm:"size:200" json:"customer_name"`
	Total         float64    `json:"total"`
	Paid          float64    `json:"paid"`
	OrderStatus   string     `gorm:"size:30" json:"order_status"`
	PaymentStatus string     `gorm:"size:30" json:"payment_status"`
	Reason        string     `gorm:"size:500" json:"reason"`
	DeletedBy     string     `gorm:"size:50" json:"deleted_by"`
	CreatedAt     time.Time  `json:"created_at"`
	Snapshot      string     `gorm:"type:longtext;not null" json:"-"`
	RestoredAt    *time.Time `json:"restored_at"`
	RestoredBy    string     `gorm:"size:50" json:"restored_by"`
	RestoreReason string     `gorm:"size:500" json:"restore_reason"`
}

func (TransactionDeletion) TableName() string { return "ac_transaction_deletions" }
