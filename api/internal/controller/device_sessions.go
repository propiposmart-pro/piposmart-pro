package controller

import (
	"piposmart/internal/devices"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
	"strconv"
	"time"
)

func DeviceSessionReport(db *gorm.DB) gin.HandlerFunc {
	return func(c *gin.Context) {
		var in devices.Input
		if err := c.ShouldBindJSON(&in); err != nil {
			utils.ErrorResponse(c, 400, "Data perangkat tidak valid")
			return
		}
		expires, _ := c.Get("token_expires_at")
		expiry, ok := expires.(time.Time)
		if !ok {
			utils.ErrorResponse(c, 400, "Masa sesi tidak tersedia")
			return
		}
		row, err := devices.Report(db, c.GetString("actor_id"), c.GetString("actor_type"), c.GetString("outlet_id"), expiry, in)
		if err != nil {
			utils.ErrorResponse(c, 400, err.Error())
			return
		}
		utils.JSONResponse(c, 200, "Aktivitas perangkat dicatat", gin.H{"session_id": row.ID})
	}
}
func DeviceSessionEnd(db *gorm.DB) gin.HandlerFunc {
	return func(c *gin.Context) {
		var in struct {
			SessionID string `json:"session_id" binding:"required,max=36"`
		}
		if c.ShouldBindJSON(&in) != nil {
			utils.ErrorResponse(c, 400, "Sesi tidak valid")
			return
		}
		if err := devices.End(db, c.GetString("actor_id"), c.GetString("actor_type"), in.SessionID); err != nil {
			utils.ErrorResponse(c, 500, "Gagal mencatat logout")
			return
		}
		utils.JSONResponse(c, 200, "Logout perangkat dicatat", nil)
	}
}
func AdminDeviceSessions(db *gorm.DB, byOutlet bool) gin.HandlerFunc {
	return func(c *gin.Context) {
		var owner uint
		outlet := ""
		if byOutlet {
			var o model.Outlet
			if db.First(&o, "ot_id = ?", c.Param("id")).Error != nil {
				utils.ErrorResponse(c, 404, "Outlet tidak ditemukan")
				return
			}
			owner = o.UserID
			outlet = o.ID
		} else {
			id, err := strconv.ParseUint(c.Param("id"), 10, 64)
			if err != nil || id == 0 {
				utils.ErrorResponse(c, 400, "Owner tidak valid")
				return
			}
			var u model.User
			if db.First(&u, "usr_id = ?", id).Error != nil {
				utils.ErrorResponse(c, 404, "Owner tidak ditemukan")
				return
			}
			owner = u.ID
		}
		result, err := devices.List(db, owner, outlet)
		if err != nil {
			utils.ErrorResponse(c, 500, "Gagal memuat perangkat")
			return
		}
		utils.JSONResponse(c, 200, "Perangkat dan aktivitas", result)
	}
}
