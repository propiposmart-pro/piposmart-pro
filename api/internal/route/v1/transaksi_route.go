package v1

import (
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
	addonSvc := service.NewSubscriptionService(db)
	ctrl := controller.NewTransaksiController(trxSvc, notaSvc)

	// Grouping dengan Middleware Stack
	trx := rg.Group("/transactions",
		middleware.JWTAuth(),
	)
	{
		// CRUD & Finance
		trx.POST("", ctrl.Create)
		trx.GET("", ctrl.GetAll)
		trx.GET("/performance", middleware.RequireAddon("KARYAWAN_PERFORMANCE", addonSvc), ctrl.GetAll)
		trx.GET("/detail", ctrl.GetByID)
		trx.GET("/nota-token", ctrl.NotaToken)
		trx.POST("/payment", Idempotency(), ctrl.ProcessPayment)
		trx.POST("/qris/nobu", controller.NewNobuController(service.NewNobuPaymentService(db)).GenerateQR)
		trx.GET("/qris/nobu", controller.NewNobuController(service.NewNobuPaymentService(db)).QRStatus)
		trx.PUT("/update", ctrl.Update)
		trx.PATCH("/status/update", ctrl.UpdateStatus)
		trx.POST("/photo", ctrl.UploadPhoto)
		trx.DELETE("/photo", ctrl.DeletePhoto)
		// Catatan:  bisa ditambahkan jika Service Update tersedia
	}
}
