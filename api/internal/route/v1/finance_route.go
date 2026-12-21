package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/database"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterFinanceRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	if database.ReadDB != nil {
		db = database.ReadDB
	}
	// 1. Inisialisasi Service & Dependency

	financeSvc := service.NewFinanceService(db)
	ctrl := controller.NewFinanceController(financeSvc)
	depositReportCtrl := controller.NewDepositReportController(service.NewDepositReportService(db))

	// 2. Group route finance dengan proteksi JWT
	finance := rg.Group("/finance", middleware.JWTAuth())
	{
		// --- AKSES BASE (Gratis/Trial) ---

		// Dashboard & Analytics
		finance.GET(
			"/dashboard/summary",
			middleware.AuthAnyPermission(
				"laporan",
				"read_daily_summary",
				"read_omset",
				"read_pengeluaran",
				"read_pendapatan",
				"read_profit_loss",
				"read_transaction",
			),
			ctrl.GetDashboardSummary,
		)
		// Halaman Ringkasan di app (semua paket, butuh izin laporan).
		finance.GET(
			"/ringkasan",
			middleware.AuthAnyPermission(
				"laporan",
				"read_sales_summary",
				"read_daily_summary",
				"read_omset",
				"read_pengeluaran",
				"read_pendapatan",
				"read_profit_loss",
				"read_transaction",
			),
			ctrl.GetRingkasan,
		)
		finance.GET(
			"/dashboard/chart",
			middleware.AuthPermission("laporan", "read_omset"),
			middleware.AuthPermission("laporan", "read_pengeluaran"),
			middleware.AuthPermission("laporan", "read_pendapatan"),
			middleware.AuthPermission("laporan", "read_profit_loss"),
			ctrl.GetDashboardChart,
		)

		// Laporan Omset (Nilai Nota)
		finance.GET(
			"/report-omset",
			middleware.AuthPermission("laporan", "read_omset"),
			ctrl.GetOmsetReport,
		)
		finance.GET(
			"/antar-jemput",
			middleware.AuthPermission("laporan", "read_omset"),
			ctrl.GetAntarJemputReport,
		)
		finance.GET(
			"/diskon-usage",
			middleware.AuthPermission("laporan", "read_omset"),
			ctrl.GetDiskonUsageReport,
		)
		finance.GET(
			"/omset-growth",
			middleware.AuthAnyPermission("laporan", "read_omset", "read_analisa_omset"),
			ctrl.GetOmsetGrowth,
		)
		finance.GET(
			"/report-omset/detail",
			middleware.AuthPermission("laporan", "read_omset"),
			ctrl.GetOmsetDetail,
		)
		finance.GET(
			"/report-omset/metode",
			middleware.AuthPermission("laporan", "read_omset"),
			ctrl.GetOmsetMetodeUsed,
		)
		finance.GET(
			"/report-omset/summary",
			middleware.AuthPermission("laporan", "read_omset"),
			ctrl.GetOmsetDaySummary,
		)
		finance.GET(
			"/report-omset/period-summary",
			middleware.AuthAnyPermission("laporan", "read_omset", "read_keuntungan"),
			ctrl.GetOmsetPeriodSummary,
		)

		// Laporan Pendapatan (Uang Masuk)
		finance.GET(
			"/report-income",
			middleware.AuthPermission("laporan", "read_pendapatan"),
			ctrl.GetIncomeReport,
		)
		finance.GET(
			"/report-income/methods",
			middleware.AuthPermission("laporan", "read_pendapatan"),
			ctrl.GetIncomeMethods,
		)
		finance.GET(
			"/report-income/detail",
			middleware.AuthAnyPermission("laporan", "read_pendapatan", "read_profit_loss"),
			ctrl.GetIncomeDetail,
		)
		finance.GET(
			"/report-deposit",
			middleware.AuthPermission("laporan", "read_pendapatan"),
			depositReportCtrl.GetReport,
		)
		finance.GET(
			"/report-deposit/analytics",
			middleware.AuthPermission("laporan", "read_pendapatan"),
			depositReportCtrl.GetAnalytics,
		)

		// Laporan Pengeluaran (Analisa Biaya)
		finance.GET(
			"/report-expense",
			middleware.AuthPermission("laporan", "read_pengeluaran"),
			ctrl.GetExpenseAnalisa,
		)
		finance.GET(
			"/report-expense/category",
			middleware.AuthPermission("laporan", "read_pengeluaran"),
			ctrl.GetExpenseByCategory,
		)
		finance.GET(
			"/report-expense/detail",
			middleware.AuthPermission("laporan", "read_pengeluaran"),
			ctrl.GetExpenseDetail,
		)

		// --- AKSES PRO (Eceran - Membutuhkan Add-on) ---

		// 5. LAPORAN PIUTANG PELANGGAN
		finance.GET(
			"/report-piutang",
			middleware.AuthPermission("laporan", "read_debt"),
			ctrl.GetPiutangReport,
		)

		// 6. LAPORAN LABA / RUGI (P&L Statement)
		finance.GET(
			"/report-profit-loss",
			middleware.AuthAnyPermission("laporan", "read_profit_loss", "read_keuntungan"),
			ctrl.GetProfitLossReport,
		)

		// Detail Bottom Sheet untuk Laba/Rugi (Ikut proteksi Laba Rugi)
		finance.GET(
			"/report-profit-loss/detail-metode",
			middleware.AuthPermission("laporan", "read_profit_loss"),
			ctrl.GetProfitLossDetailMetode,
		)

		finance.GET(
			"/report-profit-loss/detail-expense",
			middleware.AuthPermission("laporan", "read_profit_loss"),
			ctrl.GetProfitLossDetailPengeluaran,
		)
	}
}
