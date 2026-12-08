package v1

import (
	"time"

	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterNotaRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	svc := service.NewNotaService(db)
	ctrl := controller.NewNotaController(svc)

	nota := rg.Group("/nota-setting", middleware.JWTAuth())
	{
		nota.GET("", ctrl.GetSetting)
		nota.PUT("", ctrl.UpdateSetting)
		nota.POST("/logo", middleware.RateLimit("nota-logo-upload", 10, time.Minute), ctrl.UploadLogo)
		nota.DELETE("/logo", ctrl.DeleteLogo)
	}

	// Public route — tanpa auth
	notaPublicCtrl := controller.NewNotaPublicController(
		service.NewTransaksiService(db),
		service.NewNotaService(db),
	)
	rg.GET("/nota/public/:encodedId", notaPublicCtrl.GetNotaJSON)
}
