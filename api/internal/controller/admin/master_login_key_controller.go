package admin

import (
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"github.com/gin-gonic/gin"
)

type MasterLoginKeyController struct {
	svc *service.MasterLoginKeyService
}

func NewMasterLoginKeyController(svc *service.MasterLoginKeyService) *MasterLoginKeyController {
	return &MasterLoginKeyController{svc: svc}
}

func (ctrl *MasterLoginKeyController) Status(c *gin.Context) {
	c.Header("Cache-Control", "no-store")
	if ctrl.svc.RequireMaster(c.GetString("actor_id")) != nil {
		utils.ErrorResponse(c, 403, "Hanya Master Admin yang dapat mengelola master key")
		return
	}
	row, err := ctrl.svc.Status()
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal memuat status master key")
		return
	}
	history, err := ctrl.svc.History()
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal memuat audit master key")
		return
	}
	utils.JSONResponse(c, 200, "Status master key", gin.H{"key": row, "history": history})
}

func (ctrl *MasterLoginKeyController) Change(c *gin.Context) {
	c.Header("Cache-Control", "no-store")
	adminID := c.GetString("actor_id")
	if ctrl.svc.RequireMaster(adminID) != nil {
		utils.ErrorResponse(c, 403, "Hanya Master Admin yang dapat mengelola master key")
		return
	}
	if !service.AllowMasterKeyAttempt("management", adminID) {
		utils.ErrorResponse(c, 429, "Terlalu banyak percobaan. Coba lagi nanti.")
		return
	}
	disable := c.Request.Method == "DELETE"
	var in struct {
		MasterKey string `json:"master_key" binding:"required,max=72"`
	}
	if !disable && c.ShouldBindJSON(&in) != nil {
		utils.ErrorResponse(c, 400, "Isi master key baru, minimal 8 karakter dan maksimal 72 byte")
		return
	}
	err := ctrl.svc.Rotate(adminID, in.MasterKey, disable, service.MasterLoginAttempt{IP: c.ClientIP(), UserAgent: c.Request.UserAgent()})
	if err == service.ErrMasterKeyAccess {
		utils.ErrorResponse(c, 403, err.Error())
		return
	}
	if err == service.ErrMasterKeyFormat {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal memperbarui master key")
		return
	}
	message := "Master key berhasil disimpan. Gunakan email owner dan master key ini pada halaman login aplikasi."
	if disable {
		message = "Master key dinonaktifkan dan seluruh sesi master key lama dicabut."
	}
	utils.JSONResponse(c, 200, message, nil)
}
