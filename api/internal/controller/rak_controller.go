package controller

import (
	"net/http"

	"piposmart/internal/model"
	"piposmart/internal/service"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

type RakController struct {
	svc *service.RakService
}

func NewRakController(s *service.RakService) *RakController {
	return &RakController{svc: s}
}

type rakRequest struct {
	Nama       string `json:"nama" binding:"required"`
	Keterangan string `json:"keterangan"`
	Status     *int   `json:"status"`
}

func rakFromRequest(c *gin.Context) (model.Rak, bool) {
	var req rakRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Nama rak wajib diisi")
		return model.Rak{}, false
	}
	status := 1
	if req.Status != nil {
		status = *req.Status
	}
	return model.Rak{
		OutletID:       c.MustGet("outlet_id").(string),
		Nama:           req.Nama,
		Keterangan:     req.Keterangan,
		Status:         status,
		UserUpdate:     c.MustGet("actor_id").(string),
		UserUpdateType: c.MustGet("actor_type").(string),
	}, true
}

func (ctrl *RakController) List(c *gin.Context) {
	data, err := ctrl.svc.List(c.MustGet("outlet_id").(string))
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengambil daftar rak")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Berhasil mengambil daftar rak", data)
}

func (ctrl *RakController) Create(c *gin.Context) {
	rak, ok := rakFromRequest(c)
	if !ok {
		return
	}
	data, err := ctrl.svc.Create(rak)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusCreated, "Rak berhasil ditambahkan", data)
}

func (ctrl *RakController) Update(c *gin.Context) {
	rak, ok := rakFromRequest(c)
	if !ok {
		return
	}
	rak.ID = c.Param("id")
	if err := ctrl.svc.Update(rak); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Rak berhasil diperbarui", nil)
}

func (ctrl *RakController) Delete(c *gin.Context) {
	if err := ctrl.svc.Delete(c.Param("id"), c.MustGet("outlet_id").(string)); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Rak berhasil dihapus", nil)
}
