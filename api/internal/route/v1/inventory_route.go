package v1

import (
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"
)

func RegisterInventoryRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewInventoryController(service.NewInventoryService(db))
	group := rg.Group(
		"/inventory",
		middleware.JWTAuth(),
	)
	group.GET("", middleware.AuthPermission("inventory", "read"), ctrl.Overview)
	group.GET("/items", middleware.AuthPermission("inventory", "read"), ctrl.ListItems)
	group.GET("/items/archived", middleware.AuthPermission("inventory", "read"), ctrl.ListArchivedItems)
	group.POST("/items", middleware.AuthPermission("inventory", "create"), ctrl.CreateItem)
	group.PUT("/items/:id", middleware.AuthPermission("inventory", "update"), ctrl.UpdateItem)
	group.DELETE("/items/:id", middleware.AuthPermission("inventory", "delete"), ctrl.DeleteItem)
	group.POST("/items/:id/restore", middleware.AuthPermission("inventory", "update"), ctrl.RestoreItem)
	group.DELETE("/items/:id/permanent", middleware.AuthPermission("inventory", "delete"), ctrl.PermanentlyDeleteItem)
	group.POST("/items/:id/stock", middleware.AuthPermission("inventory", "update"), ctrl.AdjustStock)
	group.POST("/stock-updates", middleware.AuthPermission("inventory", "update"), ctrl.BatchUpdateStock)
	group.POST("/stock-adjustments", middleware.AuthPermission("inventory", "update"), ctrl.ReconcileStock)
	group.GET("/stock-adjustments", middleware.AuthPermission("inventory", "read"), ctrl.ListAdjustmentSessions)
	group.GET("/analytics", middleware.AuthPermission("inventory", "read"), ctrl.Analytics)
	group.GET("/movements", middleware.AuthPermission("inventory", "read"), ctrl.ListAllMovements)
	group.GET("/items/:id/movements", middleware.AuthPermission("inventory", "read"), ctrl.ListMovements)
	group.POST("/items/:id/photo", middleware.AuthPermission("inventory", "update"), ctrl.UploadItemPhoto)
	group.GET("/categories", middleware.AuthPermission("inventory", "read"), ctrl.ListCategories)
	group.POST("/categories", middleware.AuthPermission("inventory", "create"), ctrl.CreateCategory)
	group.PUT("/categories/:id", middleware.AuthPermission("inventory", "update"), ctrl.UpdateCategory)
	group.DELETE("/categories/:id", middleware.AuthPermission("inventory", "delete"), ctrl.DeleteCategory)
	group.GET("/units", middleware.AuthPermission("inventory", "read"), ctrl.ListUnits)
	group.POST("/units", middleware.AuthPermission("inventory", "create"), ctrl.CreateUnit)
	group.PUT("/units/:id", middleware.AuthPermission("inventory", "update"), ctrl.UpdateUnit)
	group.DELETE("/units/:id", middleware.AuthPermission("inventory", "delete"), ctrl.DeleteUnit)
	group.GET("/settings", middleware.AuthPermission("inventory", "read"), ctrl.GetSetting)
	group.PUT("/settings", middleware.AuthPermission("inventory", "update"), ctrl.SaveSetting)
}
