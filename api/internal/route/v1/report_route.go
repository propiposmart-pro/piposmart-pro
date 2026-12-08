package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/database"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterReportRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	if database.ReadDB != nil {
		db = database.ReadDB
	}
	reportSvc := service.NewReportService(db)
	ctrl := controller.NewReportController(reportSvc)

	report := rg.Group("/report", middleware.JWTAuth())
	{
		// Screen 1: Semua Data Transaksi
		report.GET(
			"/transactions",
			middleware.AuthPermission("laporan", "read_transaction"),
			ctrl.GetTransactionReport,
		)

		// Bottom Sheet Ringkasan di Screen 1
		report.GET(
			"/transactions/summary",
			middleware.AuthPermission("laporan", "read_transaction"),
			ctrl.GetOperationalSummary,
		)

		// Screen 2: Transaksi Per Layanan
		report.GET(
			"/services",
			middleware.AuthPermission("laporan", "read_service_summary"),
			ctrl.GetServiceReport,
		)
	}
}
