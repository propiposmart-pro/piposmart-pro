package admin

import (
	"piposmart/internal/catalog"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"strconv"
)

func OwnerCoinCatalogGet(db *gorm.DB) gin.HandlerFunc {
	return func(c *gin.Context) {
		id, err := strconv.ParseUint(c.Param("id"), 10, 64)
		if err != nil || id == 0 {
			utils.ErrorResponse(c, 400, "Owner tidak valid")
			return
		}
		var owner model.User
		if err := db.First(&owner, "usr_id = ?", id).Error; err != nil {
			utils.ErrorResponse(c, 404, "Owner tidak ditemukan")
			return
		}
		config, err := catalog.Read(db, uint(id))
		if err != nil {
			utils.ErrorResponse(c, 500, "Gagal membaca katalog owner")
			return
		}
		if err := db.Order("pk_jumlah").Find(&config.Packages).Error; err != nil {
			utils.ErrorResponse(c, 500, "Gagal membaca paket")
			return
		}
		utils.JSONResponse(c, 200, "Success", config)
	}
}
func OwnerCoinCatalogPut(db *gorm.DB) gin.HandlerFunc {
	return func(c *gin.Context) {
		id, err := strconv.ParseUint(c.Param("id"), 10, 64)
		if err != nil || id == 0 {
			utils.ErrorResponse(c, 400, "Owner tidak valid")
			return
		}
		var config catalog.Config
		if err := c.ShouldBindJSON(&config); err != nil {
			utils.ErrorResponse(c, 400, "Konfigurasi tidak valid")
			return
		}
		if err := catalog.Save(db, uint(id), c.GetString("actor_id"), config); err != nil {
			utils.ErrorResponse(c, 400, err.Error())
			return
		}
		var outlets []string
		if err := db.Model(&model.Outlet{}).Where("ot_user = ?", id).Pluck("ot_id", &outlets).Error; err == nil {
			for _, outlet := range outlets {
				utils.AppHub.BroadcastToOutlet(outlet, map[string]interface{}{"type": "COIN_CATALOG_UPDATED"})
			}
		}
		utils.JSONResponse(c, 200, "Katalog owner disimpan", nil)
	}
}
