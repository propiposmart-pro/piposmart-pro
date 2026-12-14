package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterPayrollRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewPayrollController(service.NewPayrollService(db))

	payroll := rg.Group("/payroll", middleware.JWTAuth())
	{
		payroll.GET("/pending-employees", middleware.AuthPermission("payroll", "read"), ctrl.GetPendingEmployees)
		payroll.GET("/configs", middleware.AuthPermission("payroll", "read"), ctrl.GetConfigs)
		payroll.POST("/configs/:pegawai_id", middleware.AuthPermission("payroll", "update"), ctrl.SaveSalaryConfig)
		payroll.GET("/active", middleware.AuthPermission("payroll", "read"), ctrl.GetActive)
		payroll.GET("/history", middleware.AuthPermission("payroll", "read"), ctrl.GetHistory)
		payroll.GET("/items/:id", middleware.AuthPermission("payroll", "read"), ctrl.GetItemDetail)
		payroll.PUT("/items/:id", middleware.AuthPermission("payroll", "update"), ctrl.UpdateItemComponents)
		payroll.DELETE("/items/:id", middleware.AuthPermission("payroll", "update"), ctrl.DeleteItem)
		payroll.POST("/items/:id/paid", middleware.AuthPermission("payroll", "update"), ctrl.MarkPaid)
		payroll.POST("/items/bulk-paid", middleware.AuthPermission("payroll", "update"), ctrl.MarkBulkPaid)
	}
}
