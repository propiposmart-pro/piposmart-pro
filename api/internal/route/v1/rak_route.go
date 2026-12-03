package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

// RegisterRakRoutes memakai izin modul "layanan" (grup Layanan & Konfigurasi),
// sehingga role lama tidak perlu dimigrasi.
func RegisterRakRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewRakController(service.NewRakService(db))

	rak := rg.Group("/raks", middleware.JWTAuth())
	{
		rak.GET("", ctrl.List)
		rak.POST("", middleware.AuthPermission("layanan", "create"), ctrl.Create)
		rak.PUT("/:id", middleware.AuthPermission("layanan", "update"), ctrl.Update)
		rak.DELETE("/:id", middleware.AuthPermission("layanan", "delete"), ctrl.Delete)
	}
}
