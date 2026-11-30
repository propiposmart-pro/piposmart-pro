package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterInventoryRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewInventoryController(service.NewInventoryService(db))
	addonSvc := service.NewAddonService(db, service.NewKoinService(db), service.NewPegawaiService(db))
	group := rg.Group(
		"/inventory",
		middleware.JWTAuth(),
		middleware.RequireAddon("INVENTORY", addonSvc),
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
	group.GET("/categories", ctrl.ListCategories)
	group.POST("/categories", ctrl.CreateCategory)
	group.PUT("/categories/:id", ctrl.UpdateCategory)
	group.DELETE("/categories/:id", ctrl.DeleteCategory)
	group.GET("/settings", ctrl.GetSetting)
	group.PUT("/settings", ctrl.SaveSetting)
}
