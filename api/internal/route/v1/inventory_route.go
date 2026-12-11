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
	group.GET("", ctrl.Overview)
	group.GET("/items", ctrl.ListItems)
	group.GET("/items/archived", ctrl.ListArchivedItems)
	group.POST("/items", ctrl.CreateItem)
	group.PUT("/items/:id", ctrl.UpdateItem)
	group.DELETE("/items/:id", ctrl.DeleteItem)
	group.POST("/items/:id/restore", ctrl.RestoreItem)
	group.DELETE("/items/:id/permanent", ctrl.PermanentlyDeleteItem)
	group.POST("/items/:id/stock", ctrl.AdjustStock)
	group.POST("/stock-updates", ctrl.BatchUpdateStock)
	group.POST("/stock-adjustments", ctrl.ReconcileStock)
	group.GET("/stock-adjustments", ctrl.ListAdjustmentSessions)
	group.GET("/analytics", ctrl.Analytics)
	group.GET("/movements", ctrl.ListAllMovements)
	group.GET("/items/:id/movements", ctrl.ListMovements)
	group.POST("/items/:id/photo", ctrl.UploadItemPhoto)
	group.GET("/categories", ctrl.ListCategories)
	group.POST("/categories", ctrl.CreateCategory)
	group.PUT("/categories/:id", ctrl.UpdateCategory)
	group.DELETE("/categories/:id", ctrl.DeleteCategory)
	group.GET("/units", ctrl.ListUnits)
	group.POST("/units", ctrl.CreateUnit)
	group.PUT("/units/:id", ctrl.UpdateUnit)
	group.DELETE("/units/:id", ctrl.DeleteUnit)
	group.GET("/settings", ctrl.GetSetting)
	group.PUT("/settings", ctrl.SaveSetting)
}
