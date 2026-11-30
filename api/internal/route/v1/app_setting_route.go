package v1

import (
	"piposmart/internal/controller"
	adminCtrl "piposmart/internal/controller/admin"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func SetupAppSettingRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	svc := service.NewAppSettingService(db)
	ctrl := controller.NewAppSettingController(svc)
	rg.GET("/app-settings", ctrl.GetSettings)
}

func SetupAdminAppSettingRoutes(adminGroup *gin.RouterGroup, db *gorm.DB) {
	svc := service.NewAppSettingService(db)
	ctrl := adminCtrl.NewAdminAppSettingController(svc)
	settings := adminGroup.Group("/app-settings")
	settings.Use(middleware.AdminPermission("settings", "read"))
	{
		settings.GET("", ctrl.GetSettings)
		settings.PUT("", middleware.AdminPermission("settings", "update"), ctrl.UpdateSettings)
	}
}
