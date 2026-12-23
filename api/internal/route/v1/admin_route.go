package v1

import (
	"net/http"
	"piposmart/internal/controller"
	adminCtrl "piposmart/internal/controller/admin"
	"piposmart/internal/middleware"
	"piposmart/internal/service"
	adminSvc "piposmart/internal/service/admin"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func SetupAdminRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	// 1. Initialize Services
	summarySvc := adminSvc.NewAdminSummaryService(db)
	tenantSvc := adminSvc.NewAdminTenantService(db)
	userSvc := adminSvc.NewAdminUserService(db)
	customerSvc := adminSvc.NewAdminCustomerService(db)
	notifSvc := adminSvc.NewAdminNotificationService(db)
	otpLogSvc := adminSvc.NewAdminOTPLogService(db)
	roleSvc := service.NewRoleService(db)
	parfumSvc := service.NewParfumService(db)
	layananSvc := service.NewLayananService(db)
	katExpSvc := service.NewKategoriPengeluaranService(db)
	paySvc := service.NewMetodePembayaranService(db)
	itemSvc := service.NewItemService(db)
	pgwSvc := service.NewPegawaiService(db)
	acctSvc := adminSvc.NewAdminAccountService(db)
	analyticsSvc := adminSvc.NewAdminAnalyticsService(db)
	salesTargetSvc := adminSvc.NewAdminSalesTargetService(db)
	trxAdminSvc := adminSvc.NewAdminTransactionService(db)
	resetDataSvc := adminSvc.NewResetDataService(db, roleSvc, parfumSvc, layananSvc, katExpSvc, paySvc, itemSvc)
	accountDeletionSvc := adminSvc.NewAdminAccountDeletionService(db)
	featureRequestSvc := service.NewFeatureRequestService(db)

	// 2. Initialize Controllers
	summaryCtrl := adminCtrl.NewAdminSummaryController(summarySvc)
	tenantCtrl := adminCtrl.NewAdminTenantController(tenantSvc)
	userCtrl := adminCtrl.NewAdminUserController(userSvc)
	customerCtrl := adminCtrl.NewAdminCustomerController(customerSvc)
	notifCtrl := adminCtrl.NewAdminNotificationController(notifSvc)
	otpLogCtrl := adminCtrl.NewOTPLogController(otpLogSvc)
	acctCtrl := adminCtrl.NewAdminAccountController(acctSvc)
	analyticsCtrl := adminCtrl.NewAdminAnalyticsController(analyticsSvc)
	salesTargetCtrl := adminCtrl.NewAdminSalesTargetController(salesTargetSvc)
	trxAdminCtrl := adminCtrl.NewAdminTransactionController(trxAdminSvc)
	resetDataCtrl := adminCtrl.NewResetDataController(resetDataSvc)
	accountDeletionCtrl := adminCtrl.NewAccountDeletionController(accountDeletionSvc)
	staffAccountCtrl := adminCtrl.NewAdminStaffAccountController(pgwSvc)
	nobuFinanceCtrl := adminCtrl.NewNobuFinanceController(db)
	featureRequestCtrl := adminCtrl.NewAdminFeatureRequestController(featureRequestSvc)

	// AI Analyst (Gemini + tool run_sql read-only). Bila env belum siap,
	// controller mengembalikan 503 dengan pesan jelas (tidak crash boot).
	aiAnalystSvc, aiAnalystErr := service.NewAIAnalystService()
	aiAnalystCtrl := controller.NewAIAnalystController(aiAnalystSvc, aiAnalystErr)

	// --- PRIVATE ENDPOINT (Admin Panel) ---
	adminGroup := rg.Group("/admin")

	// Middleware Proteksi Dasar: wajib admin account
	adminGroup.Use(middleware.JWTAuth(), func(c *gin.Context) {
		actorType, _ := c.Get("actor_type")
		if actorType != "admin" {
			c.JSON(http.StatusForbidden, gin.H{
				"status":  false,
				"message": "Forbidden: Admin access required",
			})
			c.Abort()
			return
		}
		c.Next()
	})
	masterKeyCtrl := adminCtrl.NewMasterLoginKeyController(service.NewMasterLoginKeyService(db))
	registerSupportAdminRoutes(adminGroup, db)
	masterKeyRoutes := adminGroup.Group("/master-login-key", middleware.MasterAdminOnly())
	masterKeyRoutes.GET("", masterKeyCtrl.Status)
	masterKeyRoutes.POST("", masterKeyCtrl.Change)
	masterKeyRoutes.DELETE("", masterKeyCtrl.Change)

	{
		// 0. AI Analyst (chat data). Gated: butuh izin baca dashboard.
		adminGroup.POST("/ai-analyst/ask", middleware.AdminPermission("dashboard", "read"), aiAnalystCtrl.Ask)
		adminGroup.POST("/ai-analyst/ask-stream", middleware.AdminPermission("dashboard", "read"), aiAnalystCtrl.AskStream)

		// 1. Dashboard & Global Overview
		adminGroup.GET("/summary", middleware.AdminPermission("dashboard", "read"), summaryCtrl.GetDashboard)
		adminGroup.GET("/feature-requests", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.List)
		adminGroup.GET("/feature-requests/:id", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Get)
		adminGroup.PATCH("/feature-requests/:id/status", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.UpdateStatus)
		adminGroup.PATCH("/feature-requests/:id/moderation", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Moderate)
		adminGroup.POST("/feature-requests/:id/replies", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Reply)
		adminGroup.DELETE("/feature-requests/:id", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Delete)
		adminGroup.POST("/feature-requests/:id/restore", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Restore)
		adminGroup.POST("/feature-requests/:id/merge", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Merge)
		adminGroup.POST("/feature-requests/bulk-actions", middleware.AdminPermission("dashboard", "read"), featureRequestCtrl.Bulk)

		// 1.1. Target Sales (peluang closing) — auto-scored dari aktivitas live
		adminGroup.GET("/sales-targets", middleware.AdminPermission("dashboard", "read"), salesTargetCtrl.List)
		adminGroup.PATCH("/sales-targets/:id/contact", middleware.AdminPermission("dashboard", "read"), salesTargetCtrl.SetContact)

		// 2. Management Tenants (Outlets)
		adminGroup.GET("/tenants", middleware.AdminPermission("tenants", "read"), tenantCtrl.ListTenants)
		adminGroup.GET("/tenants/:id", middleware.AdminPermission("tenants", "read"), tenantCtrl.GetDetail)
		adminGroup.GET("/tenants/:id/name-history", middleware.AdminPermission("tenants", "read"), tenantCtrl.GetNameHistory)
		adminGroup.PATCH("/tenants/:id/status", middleware.AdminPermission("tenants", "suspend"), tenantCtrl.UpdateStatus)
		adminGroup.DELETE("/tenants/:id", middleware.AdminPermission("tenants", "delete"), tenantCtrl.DeleteTenant)
		adminGroup.POST("/tenants/:id/staff-accounts", middleware.AdminPermission("staff-accounts", "create"), staffAccountCtrl.Create)
		adminGroup.PUT("/tenants/:id/staff-accounts/:staff_id", middleware.AdminPermission("staff-accounts", "update"), staffAccountCtrl.Update)
		adminGroup.DELETE("/tenants/:id/staff-accounts/:staff_id", middleware.AdminPermission("staff-accounts", "delete"), staffAccountCtrl.Delete)

		// 2.1. Outlet Data Management & Reset
		adminGroup.POST("/tenants/:id/data/reset", middleware.AdminPermission("tenants", "reset_data"), resetDataCtrl.ResetOutletData)
		adminGroup.GET("/tenants/:id/data/reset-history", middleware.AdminPermission("tenants", "read"), resetDataCtrl.GetResetHistory)
		adminGroup.GET("/tenants/:id/data/reset-history/:reset_id", middleware.AdminPermission("tenants", "read"), resetDataCtrl.GetResetDetail)
		adminGroup.GET("/account-deletions", middleware.AdminPermission("account-deletions", "read"), accountDeletionCtrl.List)

		// 3. Management Users (Owners)
		adminGroup.GET("/users", middleware.AdminPermission("users", "read"), userCtrl.ListOwners)
		adminGroup.GET("/users/:id", middleware.AdminPermission("users", "read"), userCtrl.GetOwnerDetail)
		adminGroup.GET("/users/:id/devices", middleware.AdminPermission("users", "read"), controller.AdminDeviceSessions(db, false))
		adminGroup.GET("/tenants/:id/devices", middleware.AdminPermission("tenants", "read"), controller.AdminDeviceSessions(db, true))
		adminGroup.PATCH("/users/:id", middleware.AdminPermission("users", "update"), userCtrl.UpdateOwnerProfile)
		adminGroup.DELETE("/users/:id", middleware.AdminPermission("users", "delete"), userCtrl.DeleteOwner)

		// 4. Management Customers (Lintas Platform)
		adminGroup.GET("/customers", middleware.AdminPermission("customers", "read"), customerCtrl.ListCustomers)

		// 4.1. Transactions History
		adminGroup.GET("/transactions", middleware.AdminPermission("dashboard", "read"), trxAdminCtrl.ListTransactions)
		adminGroup.GET("/fixer/transaction-deletions", middleware.AdminPermission("fixer", "read"), trxAdminCtrl.DeletionHistory)
		adminGroup.GET("/tenants/:id/transactions/deletion-preview", middleware.AdminPermission("fixer", "read"), trxAdminCtrl.PreviewDeletion)
		adminGroup.GET("/tenants/:id/transaction-deletions", middleware.AdminPermission("fixer", "read"), trxAdminCtrl.DeletionHistory)
		adminGroup.POST("/tenants/:id/transactions/delete", middleware.AdminPermission("fixer", "delete_transaction"), trxAdminCtrl.DeleteTransaction)
		adminGroup.POST("/tenants/:id/transaction-deletions/:deletion_id/restore", middleware.AdminPermission("fixer", "restore_transaction"), trxAdminCtrl.RestoreTransaction)
		adminGroup.GET("/nobu/payments", middleware.AdminPermission("dashboard", "read"), nobuFinanceCtrl.Payments)
		adminGroup.GET("/nobu/payables", middleware.AdminPermission("finance", "read"), nobuFinanceCtrl.Payables)
		adminGroup.GET("/nobu/audits", middleware.AdminPermission("finance", "read"), nobuFinanceCtrl.Audits)
		adminGroup.GET("/nobu/reconciliation", middleware.AdminPermission("finance", "read"), nobuFinanceCtrl.Reconcile)
		adminGroup.GET("/nobu/settlements", middleware.AdminPermission("finance", "read"), nobuFinanceCtrl.Settlements)
		adminGroup.POST("/nobu/settlements", middleware.AdminPermission("finance", "update"), nobuFinanceCtrl.CreateSettlement)
		adminGroup.PATCH("/nobu/settlements/:id", middleware.AdminPermission("finance", "update"), nobuFinanceCtrl.UpdateSettlement)

		// 5. Subscription per outlet (membership)
		subAdminCtrl := controller.NewSubscriptionController(service.NewSubscriptionService(db))
		adminGroup.GET("/subscriptions/outlets", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminListSubscribers)
		adminGroup.GET("/subscriptions/outlets/:id", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminOutletStatus)
		adminGroup.GET("/subscriptions/orders", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminListOrders)
		adminGroup.POST("/subscriptions/orders/:id/approve", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminApproveOrder)
		adminGroup.POST("/subscriptions/orders/:id/reject", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminRejectOrder)
		adminGroup.GET("/subscriptions/bank-accounts", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminListBankAccounts)
		adminGroup.POST("/subscriptions/bank-accounts", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminCreateBankAccount)
		adminGroup.PUT("/subscriptions/bank-accounts/:id", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminUpdateBankAccount)
		adminGroup.DELETE("/subscriptions/bank-accounts/:id", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminDeleteBankAccount)
		adminGroup.GET("/subscriptions/topup-packages", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminListTopupPackages)
		adminGroup.GET("/subscriptions/revenue", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminRevenue)
		adminGroup.POST("/subscriptions/topup-packages", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminCreateTopupPackage)
		adminGroup.PUT("/subscriptions/topup-packages/:id", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminUpdateTopupPackage)
		adminGroup.GET("/subscriptions/wallets", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminListWallets)
		adminGroup.GET("/subscriptions/wallets/:owner/entries", middleware.AdminPermission("subscriptions", "read"), subAdminCtrl.AdminWalletEntries)
		adminGroup.POST("/subscriptions/wallets/:owner/adjust", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminAdjustWallet)
		adminGroup.POST("/subscriptions/grant", middleware.AdminPermission("subscriptions", "update"), subAdminCtrl.AdminGrant)
		adminGroup.GET("/subscriptions/plans", middleware.AdminPermission("packages", "read"), subAdminCtrl.AdminPlans)
		adminGroup.PUT("/subscriptions/plans/:code", middleware.AdminPermission("packages", "update"), subAdminCtrl.AdminUpdatePlan)
		adminGroup.PATCH("/subscriptions/products/:id", middleware.AdminPermission("packages", "update"), subAdminCtrl.AdminSetProductActive)

		// 9. Notifications & Broadcast Logs
		adminGroup.POST("/notifications/broadcast", middleware.AdminPermission("notifications", "broadcast"), notifCtrl.SendBroadcast)
		adminGroup.GET("/notifications/templates", middleware.AdminPermission("notifications", "read"), notifCtrl.ListTemplates)
		adminGroup.GET("/notifications/lifecycle", middleware.AdminPermission("notifications", "read"), notifCtrl.LifecycleOverview)
		adminGroup.PUT("/notifications/lifecycle/rules/:key", middleware.AdminPermission("notifications", "update"), notifCtrl.UpdateLifecycleRule)
		adminGroup.POST("/notifications/templates", middleware.AdminPermission("notifications", "broadcast"), notifCtrl.CreateTemplate)
		adminGroup.PUT("/notifications/templates/:id", middleware.AdminPermission("notifications", "broadcast"), notifCtrl.UpdateTemplate)
		adminGroup.DELETE("/notifications/templates/:id", middleware.AdminPermission("notifications", "delete"), notifCtrl.DeleteTemplate)
		adminGroup.GET("/notifications/entity-options", middleware.AdminPermission("notifications", "read"), notifCtrl.GetEntityOptions)
		adminGroup.GET("/notifications/outlet-options", middleware.AdminPermission("notifications", "read"), notifCtrl.GetOutletOptions)
		adminGroup.GET("/notifications/logs", middleware.AdminPermission("notifications", "read"), notifCtrl.GetLogs)
		adminGroup.GET("/notifications/logs/:id", middleware.AdminPermission("notifications", "read"), notifCtrl.GetDetail)
		adminGroup.GET("/notifications/logs/:id/push-tokens", middleware.AdminPermission("notifications", "read"), notifCtrl.GetPushTokens)
		adminGroup.PATCH("/notifications/push-tokens/deactivate", middleware.AdminPermission("notifications", "delete"), notifCtrl.DeactivatePushToken)
		adminGroup.DELETE("/notifications/logs/:id", middleware.AdminPermission("notifications", "delete"), notifCtrl.DeleteBroadcast)

		adminGroup.GET("/otp-logs", middleware.AdminPermission("notifications", "read"), otpLogCtrl.List)

		SetupAdminContentRoutes(adminGroup, db)
		SetupAdminTutorialRoutes(adminGroup, db)
		SetupAdminLegalDocumentRoutes(adminGroup, db)
		SetupAdminAppSettingRoutes(adminGroup, db)
		SetupAdminSystemConfigRoutes(adminGroup, db)
		SetupLeadOpsRoutes(adminGroup, db)

		// 11. Admin Account & Role Management (Master Admin Only)
		accounts := adminGroup.Group("/accounts")
		accounts.Use(middleware.MasterAdminOnly())
		{
			accounts.GET("", acctCtrl.ListAdmins)
			accounts.POST("", acctCtrl.CreateAdmin)
			accounts.PUT("/:id", acctCtrl.UpdateAdmin)
			accounts.DELETE("/:id", acctCtrl.DeleteAdmin)
			accounts.PATCH("/:id/role", acctCtrl.AssignRole)
		}

		adminRoles := adminGroup.Group("/admin-roles")
		adminRoles.Use(middleware.MasterAdminOnly())
		{
			adminRoles.GET("", acctCtrl.ListRoles)
			adminRoles.POST("", acctCtrl.CreateRole)
			adminRoles.PUT("/:id", acctCtrl.UpdateRole)
			adminRoles.DELETE("/:id", acctCtrl.DeleteRole)
		}

		// 12. Analytics & Laporan
		analytics := adminGroup.Group("/analytics")
		analytics.Use(middleware.AdminPermission("analytics", "read"))
		{
			analytics.GET("/revenue", analyticsCtrl.GetRevenue)
			analytics.GET("/growth", analyticsCtrl.GetGrowth)
			analytics.GET("/geography", analyticsCtrl.GetGeography)
			analytics.GET("/activity", analyticsCtrl.GetActivity)
			analytics.GET("/inactive-owners", analyticsCtrl.GetInactiveOwners)
		}
	}
}
