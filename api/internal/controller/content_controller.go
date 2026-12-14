package controller

import (
	"net/http"
	"piposmart/internal/service/admin"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

type ContentController struct {
	svc admin.AdminContentService
}

func NewContentController(svc admin.AdminContentService) *ContentController {
	return &ContentController{svc: svc}
}

func (ctrl *ContentController) List(c *gin.Context) {
	res, err := ctrl.svc.GetAll(c.Query("category"), false)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat konten")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", res)
}
