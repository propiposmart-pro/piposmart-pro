package controller

import (
	"encoding/base64"
	"net/http"
	"piposmart/internal/model"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strings"

	"github.com/gin-gonic/gin"
)

type NotaPublicController struct {
	svc     *service.TransaksiService
	notaSvc *service.NotaService
}

func NewNotaPublicController(svc *service.TransaksiService, notaSvc *service.NotaService) *NotaPublicController {
	return &NotaPublicController{svc: svc, notaSvc: notaSvc}
}

// decodeID — decode base64url ke raw transaction ID
func decodeNotaID(encodedId string) (string, error) {
	// Tambah padding jika kurang
	padded := encodedId
	switch len(padded) % 4 {
	case 2:
		padded += "=="
	case 3:
		padded += "="
	}
	decoded, err := base64.URLEncoding.DecodeString(padded)
	if err != nil {
		return "", err
	}
	return strings.TrimSpace(string(decoded)), nil
}

func (ctrl *NotaPublicController) ServeNotaPage(c *gin.Context) {

	c.File("./internal/templates/nota_digital.html")
}

func (ctrl *NotaPublicController) GetNotaJSON(c *gin.Context) {
	encodedId := c.Param("encodedId")

	// Token baru ditandatangani: data lengkap.
	if strings.Contains(encodedId, ".") {
		rawID, ok := VerifyNotaToken(encodedId)
		if !ok {
			utils.ErrorResponse(c, http.StatusNotFound, "Nota tidak ditemukan")
			return
		}
		ctrl.respondNota(c, rawID, false)
		return
	}

	// Link lama: hanya ringkasan tanpa data pelanggan.
	rawID, err := decodeNotaID(encodedId)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID nota tidak valid")
		return
	}
	ctrl.respondNota(c, rawID, true)
}

func (ctrl *NotaPublicController) respondNota(c *gin.Context, rawID string, legacy bool) {
	trx, err := ctrl.svc.GetByIDPublic(rawID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, "Nota tidak ditemukan")
		return
	}

	if legacy {
		trx.Pelanggan = model.Pelanggan{}
		trx.JemputAlamat = nil
		trx.AntarAlamat = nil
		trx.Catatan = nil
	}

	notaConfig, _ := ctrl.notaSvc.GetSetting(trx.OutletID)

	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{
		"transaction": trx,
		"nota_config": notaConfig,
		"partial":     legacy,
	})
}
