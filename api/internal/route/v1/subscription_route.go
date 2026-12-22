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

		// Pembayaran langsung: Duitku & transfer manual (Android / web).
		sub.GET("/payment-options", ctrl.PaymentOptions)
		sub.GET("/upgrade-quote", middleware.AuthPermission("membership", "read"), ctrl.UpgradeQuote)
		sub.GET("/orders", middleware.AuthPermission("membership", "read"), ctrl.ListOrders)
		sub.GET("/orders/:id", middleware.AuthPermission("membership", "read"), ctrl.GetOrder)
		sub.POST("/orders", middleware.AuthPermission("membership", "update"), ctrl.CreateOrder)
		sub.POST("/orders/:id/proof", middleware.AuthPermission("membership", "update"), ctrl.UploadProof)
		sub.POST("/orders/:id/cancel", middleware.AuthPermission("membership", "update"), ctrl.CancelOrder)
	}

	// Webhook Duitku: tanpa JWT, diverifikasi signature + cek status ulang.
	rg.POST("/callback/duitku/membership", ctrl.DuitkuCallback)
}
