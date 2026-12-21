package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterLayananRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewLayananController(service.NewLayananService(db))

	// 1. JWTAuth: Memvalidasi token dan mengambil outlet_id.
	// CheckSubscription dihapus agar akses tidak terikat status langganan.
	layanan := rg.Group("/layanan", middleware.JWTAuth())
	{
		// List layanan dapat dilihat oleh semua staff yang login.
		layanan.GET("", ctrl.GetByOutlet)

		// Layanan tersering se-outlet (fitur "Tambah Cepat" di app).
		layanan.GET("/popular", ctrl.GetPopular)

		// Create, Update, dan Delete tetap diproteksi dengan AuthPermission (RBAC).
		layanan.POST("", middleware.AuthPermission("layanan", "create"), ctrl.Create)
		// Upload icon kustom untuk produk (izin sama dengan membuat/mengubah layanan).
		layanan.POST("/icon", middleware.AuthAnyPermission("layanan", "create", "update"), ctrl.UploadIcon)
		layanan.PUT("/:id", middleware.AuthPermission("layanan", "update"), ctrl.Update)
		layanan.DELETE("/:id", middleware.AuthPermission("layanan", "delete"), ctrl.Delete)
	}
}
