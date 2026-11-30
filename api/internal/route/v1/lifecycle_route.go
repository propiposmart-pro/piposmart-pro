package v1

import (
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func SetupLifecycleRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewLifecycleEventController(service.NewLifecycleEventService(db))
	group := rg.Group("/lifecycle", middleware.JWTAuth())
	group.POST("/events", ctrl.Track)
}
