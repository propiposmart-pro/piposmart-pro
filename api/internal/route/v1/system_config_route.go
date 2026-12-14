package v1

import (
	"net/http"
	"strings"

	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/sysconfig"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

// SetupAdminSystemConfigRoutes: pengaturan sistem, hanya untuk Master Admin.
func SetupAdminSystemConfigRoutes(adminGroup *gin.RouterGroup, db *gorm.DB) {
	sysconfig.Init(db)
	r := adminGroup.Group("/system-config", middleware.MasterAdminOnly())
	r.GET("", func(c *gin.Context) {
		var rows []model.SystemConfig
		if err := db.WithContext(c.Request.Context()).Find(&rows).Error; err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"status": false, "message": "Pengaturan gagal dimuat"})
			return
		}
		saved := map[string]model.SystemConfig{}
		for _, row := range rows {
			saved[row.Key] = row
		}
		items := make([]gin.H, 0, len(sysconfig.Definitions))
		for _, def := range sysconfig.Definitions {
			value := sysconfig.Get(def.Key, "")
			if def.Secret {
				value = sysconfig.Mask(value)
			}
			item := gin.H{"definition": def, "value": value, "source": sysconfig.Source(def.Key)}
			if row, ok := saved[def.Key]; ok {
				item["updated_by"] = row.UpdatedBy
				item["updated_at"] = row.UpdatedAt
			}
			items = append(items, item)
		}
		c.JSON(http.StatusOK, gin.H{"status": true, "data": items})
	})
	r.PUT("", func(c *gin.Context) {
		var input struct {
			Values map[string]string `json:"values"`
		}
		if err := c.ShouldBindJSON(&input); err != nil || len(input.Values) == 0 {
			c.JSON(http.StatusBadRequest, gin.H{"status": false, "message": "Tidak ada perubahan"})
			return
		}
		allowed := map[string]bool{}
		for _, def := range sysconfig.Definitions {
			allowed[def.Key] = true
		}
		for key, value := range input.Values {
			if !allowed[key] {
				c.JSON(http.StatusBadRequest, gin.H{"status": false, "message": "Pengaturan tidak dikenal: " + key})
				return
			}
			if len(value) > 4000 || strings.ContainsAny(value, "\r\n") {
				c.JSON(http.StatusBadRequest, gin.H{"status": false, "message": "Nilai tidak valid untuk " + key})
				return
			}
		}
		actor := c.GetString("actor_id")
		err := db.WithContext(c.Request.Context()).Transaction(func(tx *gorm.DB) error {
			for key, value := range input.Values {
				if err := sysconfig.Set(tx, key, value, actor); err != nil {
					return err
				}
			}
			return nil
		})
		sysconfig.Invalidate()
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"status": false, "message": "Pengaturan gagal disimpan"})
			return
		}
		c.JSON(http.StatusOK, gin.H{"status": true, "message": "Pengaturan disimpan"})
	})
}
