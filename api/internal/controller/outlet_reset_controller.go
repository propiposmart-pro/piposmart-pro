package controller

import (
	"net/http"

	"piposmart/internal/service"
	"piposmart/internal/service/admin"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

// OutletResetController mengizinkan owner mereset data outlet miliknya sendiri.
// Hanya owner (actor_type "user") yang boleh, dan wajib memasukkan kata sandi akun owner.
type OutletResetController struct {
	resetSvc admin.ResetDataService
	authSvc  *service.AuthService
}

func NewOutletResetController(resetSvc admin.ResetDataService, authSvc *service.AuthService) *OutletResetController {
	return &OutletResetController{resetSvc: resetSvc, authSvc: authSvc}
}

// ResetData POST /outlet/reset-data
func (ctrl *OutletResetController) ResetData(c *gin.Context) {
	actorType, _ := c.Get("actor_type")
	if actorType != "user" {
		utils.ErrorResponse(c, http.StatusForbidden, "Hanya Owner yang dapat mereset data outlet")
		return
	}

	actorID, _ := c.Get("actor_id")
	outletIDVal, _ := c.Get("outlet_id")
	actorIDStr, okActor := actorID.(string)
	outletID, okOutlet := outletIDVal.(string)
	if !okActor || !okOutlet || actorIDStr == "" || outletID == "" {
		utils.ErrorResponse(c, http.StatusUnauthorized, "Sesi tidak valid, silakan login ulang")
		return
	}

	var req struct {
		ResetType string `json:"reset_type" binding:"required,oneof=full transactions_only customers_only"`
		Password  string `json:"password" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}

	if err := ctrl.authSvc.VerifyUserPassword(actorIDStr, req.Password); err != nil {
		utils.ErrorResponse(c, http.StatusUnauthorized, err.Error())
		return
	}

	backup, err := ctrl.resetSvc.ResetOutletDataAs(outletID, req.ResetType, "customer_request", actorIDStr, "user")
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mereset data outlet")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Data outlet berhasil direset", gin.H{
		"backup_id":  backup.ID,
		"reset_type": backup.ResetType,
		"reset_at":   backup.ResetAt,
	})
}
