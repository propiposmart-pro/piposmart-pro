package v1

import (
	"time"

	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterTransaksiRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	// Inisialisasi Service & Controller khusus Transaksi
	trxSvc := service.NewTransaksiService(db)
	notaSvc := service.NewNotaService(db)
	ctrl := controller.NewTransaksiController(trxSvc, notaSvc)

	// Grouping dengan Middleware Stack
	trx := rg.Group("/transactions",
		middleware.JWTAuth(),
	)
	{
		// CRUD & Finance
		trx.POST("", middleware.AuthPermission("transaksi", "create"), ctrl.Create)
		trx.GET("", middleware.AuthPermission("transaksi", "read"), ctrl.GetAll)
		trx.GET("/performance", middleware.AuthPermission("transaksi", "read"), ctrl.GetAll)
		trx.GET("/detail", middleware.AuthPermission("transaksi", "read"), ctrl.GetByID)
		trx.GET("/nota-token", middleware.AuthPermission("transaksi", "read"), ctrl.NotaToken)
		trx.GET("/deletions", middleware.AuthPermission("transaksi", "read"), ctrl.ListDeletions)
		trx.POST("/payment", middleware.AuthPermission("transaksi", "create"), Idempotency(), ctrl.ProcessPayment)
		trx.POST("/qris/nobu", middleware.AuthPermission("transaksi", "create"), controller.NewNobuController(service.NewNobuPaymentService(db)).GenerateQR)
		trx.GET("/qris/nobu", middleware.AuthPermission("transaksi", "read"), controller.NewNobuController(service.NewNobuPaymentService(db)).QRStatus)
		trx.PUT("/update", middleware.AuthPermission("transaksi", "update"), ctrl.Update)
		trx.PATCH("/status/update", middleware.AuthPermission("transaksi", "update_status"), ctrl.UpdateStatus)
		trx.PATCH("/tanggal", middleware.AuthPermission("transaksi", "update_tanggal"), ctrl.UpdateTanggal)
		trx.POST("/hapus", middleware.AuthPermission("transaksi", "delete"), ctrl.HapusPesanan)
		trx.POST("/photo", middleware.AuthAnyPermission("transaksi", "create", "update"), middleware.RateLimit("transaction-photo-upload", 30, time.Minute), ctrl.UploadPhoto)
		trx.DELETE("/photo", middleware.AuthPermission("transaksi", "update"), ctrl.DeletePhoto)
		// Catatan:  bisa ditambahkan jika Service Update tersedia
	}
}
