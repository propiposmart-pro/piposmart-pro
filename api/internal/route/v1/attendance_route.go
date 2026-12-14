package v1

import (
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"
)

func RegisterAttendanceRoutes(rg *gin.RouterGroup, db *gorm.DB) {
	ctrl := controller.NewAttendanceController(service.NewAttendanceService(db))
	group := rg.Group("/attendance", middleware.JWTAuth())
	group.GET("/configuration", middleware.AuthPermission("absensi", "read"), ctrl.GetConfiguration)
	group.PUT("/configuration", middleware.AuthPermission("absensi", "update"), ctrl.SaveConfiguration)
	group.POST("/check-in", ctrl.CheckIn)
	group.POST("/check-out", ctrl.CheckOut)
	group.POST("/leave-requests", ctrl.RequestLeave)
	group.POST("/overtime-requests", ctrl.RequestOvertime)
	group.GET("/overtime-requests", ctrl.OvertimeRequests)
	group.PATCH("/overtime-requests/:id", middleware.AuthPermission("absensi", "update"), ctrl.DecideOvertime)
	group.GET("/leave-requests", ctrl.LeaveRequests)
	group.PATCH("/leave-requests/:id", middleware.AuthPermission("absensi", "update"), ctrl.UpdateLeaveStatus)
	group.GET("/records", ctrl.Records)
	group.GET("/holidays", ctrl.Holidays)
	group.POST("/holidays", middleware.AuthPermission("absensi", "update"), ctrl.AddHoliday)
	group.DELETE("/holidays/:id", middleware.AuthPermission("absensi", "update"), ctrl.DeleteHoliday)
}
