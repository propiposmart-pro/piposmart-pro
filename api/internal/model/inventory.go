package model

import "time"

type InventoryCategory struct {
	ID        string    `gorm:"column:ic_id;primaryKey;size:50" json:"id"`
	OutletID  string    `gorm:"column:ic_outlet;size:20;index" json:"outlet_id"`
	Name      string    `gorm:"column:ic_name;size:100" json:"name"`
	IconKey   string    `gorm:"column:ic_icon_key;size:80" json:"icon_key"`
	SortOrder int       `gorm:"column:ic_sort_order" json:"sort_order"`
	Status    int       `gorm:"column:ic_status;default:1" json:"status"`
	CreatedAt time.Time `gorm:"column:ic_created;autoCreateTime" json:"created_at"`
	UpdatedAt time.Time `gorm:"column:ic_lastupdate;autoUpdateTime" json:"updated_at"`
}

func (InventoryCategory) TableName() string { return "ac_inventory_category" }

type InventoryItem struct {
	ID                   string     `gorm:"column:ii_id;primaryKey;size:60" json:"id"`
	OutletID             string     `gorm:"column:ii_outlet;size:20;index" json:"outlet_id"`
	CategoryID           string     `gorm:"column:ii_category_id;size:50;index" json:"category_id"`
	Name                 string     `gorm:"column:ii_name;size:120" json:"name"`
	Unit                 string     `gorm:"column:ii_unit;size:20" json:"unit"`
	UsageUnit            string     `gorm:"column:ii_usage_unit;size:20" json:"usage_unit"`
	UsageConversion      float64    `gorm:"column:ii_usage_conversion" json:"usage_conversion"`
	Stock                float64    `gorm:"column:ii_stock" json:"stock"`
	MinimumStock         float64    `gorm:"column:ii_minimum_stock" json:"minimum_stock"`
	AverageUnitCost      float64    `gorm:"column:ii_average_unit_cost" json:"average_unit_cost"`
	LastUnitCost         float64    `gorm:"column:ii_last_unit_cost" json:"last_unit_cost"`
	LastPurchaseTotal    float64    `gorm:"column:ii_last_purchase_total" json:"last_purchase_total"`
	Supplier             string     `gorm:"column:ii_supplier;size:120" json:"supplier"`
	Note                 string     `gorm:"column:ii_note;size:255" json:"note"`
	Photo                string     `gorm:"column:ii_photo;size:255" json:"photo"`
	InitialPurchaseTotal *float64   `gorm:"-" json:"purchase_total,omitempty"`
	Status               int        `gorm:"column:ii_status;default:1" json:"status"`
	CreatedAt            time.Time  `gorm:"column:ii_created;autoCreateTime" json:"created_at"`
	UpdatedAt            time.Time  `gorm:"column:ii_lastupdate;autoUpdateTime" json:"updated_at"`
	CategoryName         string     `gorm:"->" json:"category_name,omitempty"`
	CategoryIconKey      string     `gorm:"->" json:"category_icon_key,omitempty"`
	CriticalSince        *time.Time `gorm:"->" json:"critical_since,omitempty"`
	PICName              string     `gorm:"->" json:"pic_name"`
	LastMovementType     string     `gorm:"->" json:"last_movement_type"`
	LastStockBefore      *float64   `gorm:"->" json:"last_stock_before,omitempty"`
	LastStockAfter       *float64   `gorm:"->" json:"last_stock_after,omitempty"`
	LastInputQuantity    *float64   `gorm:"->" json:"last_input_quantity,omitempty"`
	LastInputUnit        string     `gorm:"->" json:"last_input_unit"`
}

func (InventoryItem) TableName() string { return "ac_inventory_item" }

type InventoryStockMovement struct {
	ID            string    `gorm:"column:ism_id;primaryKey;size:70" json:"id"`
	OutletID      string    `gorm:"column:ism_outlet;size:20;index" json:"outlet_id"`
	ItemID        string    `gorm:"column:ism_item_id;size:60;index" json:"item_id"`
	Type          string    `gorm:"column:ism_type;size:20" json:"type"`
	Quantity      float64   `gorm:"column:ism_quantity" json:"quantity"`
	InputQuantity float64   `gorm:"column:ism_input_quantity" json:"input_quantity"`
	InputUnit     string    `gorm:"column:ism_input_unit;size:20" json:"input_unit"`
	StockBefore   float64   `gorm:"column:ism_stock_before" json:"stock_before"`
	StockAfter    float64   `gorm:"column:ism_stock_after" json:"stock_after"`
	Note          string    `gorm:"column:ism_note;size:255" json:"note"`
	ActorID       string    `gorm:"column:ism_actor_id;size:50" json:"actor_id"`
	ActorType     string    `gorm:"column:ism_actor_type;size:20" json:"actor_type"`
	ActorName     string    `gorm:"->" json:"actor_name"`
	Reference     string    `gorm:"column:ism_reference;size:40;index" json:"reference"`
	Supplier      string    `gorm:"column:ism_supplier;size:120" json:"supplier"`
	ExpenseID     string    `gorm:"column:ism_expense_id;size:50" json:"expense_id"`
	PurchaseTotal *float64  `gorm:"column:ism_purchase_total" json:"purchase_total,omitempty"`
	UnitCost      *float64  `gorm:"column:ism_unit_cost" json:"unit_cost,omitempty"`
	CreatedAt     time.Time `gorm:"column:ism_created;autoCreateTime" json:"created_at"`
}

func (InventoryStockMovement) TableName() string { return "ac_inventory_stock_movement" }

type InventoryAdjustmentSession struct {
	Reference      string    `gorm:"column:ias_reference;primaryKey;size:50" json:"reference"`
	OutletID       string    `gorm:"column:ias_outlet;size:20;index" json:"outlet_id"`
	ActorID        string    `gorm:"column:ias_actor_id;size:50" json:"actor_id"`
	ActorType      string    `gorm:"column:ias_actor_type;size:20" json:"actor_type"`
	DefaultReason  string    `gorm:"column:ias_default_reason;size:255" json:"default_reason"`
	InspectedCount int       `gorm:"column:ias_inspected_count" json:"inspected_count"`
	AdjustedCount  int       `gorm:"column:ias_adjusted_count" json:"adjusted_count"`
	CreatedAt      time.Time `gorm:"column:ias_created" json:"created_at"`
}

func (InventoryAdjustmentSession) TableName() string {
	return "ac_inventory_adjustment_session"
}

type InventoryAdjustmentDetail struct {
	ID             string  `gorm:"column:iad_id;primaryKey;size:70" json:"id"`
	Reference      string  `gorm:"column:iad_reference;size:50;index" json:"reference"`
	ItemID         string  `gorm:"column:iad_item_id;size:60;index" json:"item_id"`
	StockBefore    float64 `gorm:"column:iad_stock_before" json:"stock_before"`
	StockAfter     float64 `gorm:"column:iad_stock_after" json:"stock_after"`
	SpecificReason string  `gorm:"column:iad_specific_reason;size:255" json:"specific_reason,omitempty"`
}

func (InventoryAdjustmentDetail) TableName() string {
	return "ac_inventory_adjustment_detail"
}

type InventorySetting struct {
	OutletID           string     `gorm:"column:is_outlet;primaryKey;size:20" json:"outlet_id"`
	ReminderEnabled    bool       `gorm:"column:is_reminder_enabled" json:"reminder_enabled"`
	ReminderFrequency  string     `gorm:"column:is_reminder_frequency;size:20" json:"reminder_frequency"`
	ReminderDay        string     `gorm:"column:is_reminder_day;size:15" json:"reminder_day"`
	ReminderHour       int        `gorm:"column:is_reminder_hour" json:"reminder_hour"`
	ReminderMinute     int        `gorm:"column:is_reminder_minute" json:"reminder_minute"`
	LastReminderAt     *time.Time `gorm:"column:is_last_reminder_at" json:"last_reminder_at,omitempty"`
	NextReminderAt     *time.Time `gorm:"column:is_next_reminder_at" json:"next_reminder_at,omitempty"`
	LastReminderPeriod string     `gorm:"column:is_last_reminder_period;size:20" json:"-"`
	LastAdjustedAt     *time.Time `gorm:"column:is_last_adjusted_at" json:"last_adjusted_at,omitempty"`
	UpdatedAt          time.Time  `gorm:"column:is_lastupdate;autoUpdateTime" json:"updated_at"`
}

func (InventorySetting) TableName() string { return "ac_inventory_setting" }

// InventoryUnit: daftar satuan inventory per outlet (Kelola Satuan).
type InventoryUnit struct {
	ID        string    `gorm:"column:iu_id;primaryKey;size:50" json:"id"`
	OutletID  string    `gorm:"column:iu_outlet;size:20;index" json:"outlet_id"`
	Name      string    `gorm:"column:iu_name;size:20" json:"name"`
	Status    int       `gorm:"column:iu_status;default:1" json:"status"`
	CreatedAt time.Time `gorm:"column:iu_created;autoCreateTime" json:"created_at"`
}

func (InventoryUnit) TableName() string { return "ac_inventory_unit" }
