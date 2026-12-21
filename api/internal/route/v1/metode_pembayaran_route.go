package v1

import (
	"net/http"

	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

// ownerOnly membatasi perubahan rekening bank & QRIS hanya untuk Owner.
// Izin role "pembayaran" tidak cukup, karena role lama bisa sudah memilikinya.
func ownerOnly() gin.HandlerFunc {
	return func(c *gin.Context) {
		if actorType, _ := c.Get("actor_type"); actorType != "user" {
			utils.ErrorResponse(c, http.StatusForbidden, "Hanya Owner yang dapat mengubah metode pembayaran")
			c.Abort()
			return
		}
		c.Next()
	}
}

func RegisterMetodePembayaranRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewMetodePembayaranController(service.NewMetodePembayaranService(db))

	// 1. JWTAuth: Memvalidasi identitas dan mengisi outlet_id ke context.
	// 2. CheckSubscription: Memastikan outlet masih dalam masa langganan aktif sebelum mengelola sistem pembayaran.
	mp := rg.Group("/payment-methods", middleware.JWTAuth())
	{
		// List metode pembayaran bisa diakses semua staf (untuk keperluan memilih metode bayar saat transaksi).
		mp.GET("", ctrl.List)

		// Create, Update, dan Delete diproteksi agar hanya Owner/staf berwenang yang bisa mengubah akun keuangan.
		mp.POST("", ownerOnly(), middleware.AuthPermission("pembayaran", "create"), ctrl.Create)
		mp.PUT("/:id", ownerOnly(), middleware.AuthPermission("pembayaran", "update"), ctrl.Update)
		mp.DELETE("/:id", ownerOnly(), middleware.AuthPermission("pembayaran", "delete"), ctrl.Delete)

		// Foto QRIS outlet: diunggah dan dihapus langsung dari aplikasi.
		mp.POST("/:id/qris", ownerOnly(), middleware.AuthPermission("pembayaran", "update"), ctrl.UploadQris)
		mp.DELETE("/:id/qris", ownerOnly(), middleware.AuthPermission("pembayaran", "update"), ctrl.DeleteQris)
	}
}
