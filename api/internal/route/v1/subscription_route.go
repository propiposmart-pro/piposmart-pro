package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterSubscriptionRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewSubscriptionController(service.NewSubscriptionService(db))

	sub := rg.Group("/subscriptions", middleware.JWTAuth())
	{
		sub.GET("/plans", ctrl.Plans)
		// Status dibaca semua pengguna (akses outlet untuk laporan/transaksi).
		// Identitas RevenueCat hanya dikirim bila punya izin membership.
		sub.GET("/status", ctrl.Status)
		sub.GET("/history", middleware.AuthPermission("membership", "read"), ctrl.History)
		sub.POST("/claim", middleware.AuthPermission("membership", "update"), ctrl.Claim)
	}
}
