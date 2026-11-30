package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func RegisterSubscriptionRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewSubscriptionController(service.NewSubscriptionService(db))

	sub := rg.Group("/subscriptions", middleware.JWTAuth())
	{
		sub.GET("/plans", ctrl.Plans)
		sub.GET("/status", ctrl.Status)
		sub.GET("/history", ctrl.History)
		sub.POST("/claim", ctrl.Claim)
	}
}
