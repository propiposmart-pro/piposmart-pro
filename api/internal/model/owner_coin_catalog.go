package model

import "time"

type OwnerCoinCatalog struct {
	OwnerID   uint      `gorm:"primaryKey;autoIncrement:false" json:"owner_id"`
	Mode      string    `gorm:"size:10;not null" json:"mode"`
	UpdatedBy string    `json:"updated_by"`
	UpdatedAt time.Time `json:"updated_at"`
}

func (OwnerCoinCatalog) TableName() string { return "ac_owner_coin_catalog" }

type OwnerCoinCatalogPackage struct {
	OwnerID   uint `gorm:"primaryKey;autoIncrement:false"`
	PackageID uint `gorm:"primaryKey;autoIncrement:false"`
}

func (OwnerCoinCatalogPackage) TableName() string { return "ac_owner_coin_catalog_packages" }

type OwnerCoinCatalogAudit struct {
	ID        uint `gorm:"primaryKey"`
	OwnerID   uint `gorm:"index"`
	ActorID   string
	Before    string `gorm:"type:longtext"`
	After     string `gorm:"type:longtext"`
	CreatedAt time.Time
}

func (OwnerCoinCatalogAudit) TableName() string { return "ac_owner_coin_catalog_audit" }
