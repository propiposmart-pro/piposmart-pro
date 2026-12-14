package admin

import (
	"net/http"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strconv"

	"github.com/gin-gonic/gin"
)

type AdminFeatureRequestController struct {
	svc *service.FeatureRequestService
}

func NewAdminFeatureRequestController(svc *service.FeatureRequestService) *AdminFeatureRequestController {
	return &AdminFeatureRequestController{svc: svc}
}

func (ctrl *AdminFeatureRequestController) List(c *gin.Context) {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	items, err := ctrl.svc.ListPage("", "", service.FeatureRequestAdminFilter{Status: c.Query("status"), Visibility: c.Query("visibility"), Sort: c.DefaultQuery("sort", "newest"), Search: c.Query("search"), Scope: "admin", Page: page, Limit: limit, IncludeDeleted: c.Query("include_deleted") == "true"})
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengambil usulan fitur")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", items)
}

func (ctrl *AdminFeatureRequestController) Get(c *gin.Context) {
	item, audits, err := ctrl.svc.AdminGet(c.Param("id"))
	if err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"request": item, "audits": audits})
}

func adminActor(c *gin.Context) string {
	if v, ok := c.Get("actor_id"); ok {
		return v.(string)
	}
	return "ADMIN"
}

func (ctrl *AdminFeatureRequestController) Moderate(c *gin.Context) {
	var in struct {
		Visibility    string `json:"visibility"`
		Reason        string `json:"reason"`
		IsPinned      *bool  `json:"is_pinned"`
		VotingEnabled *bool  `json:"voting_enabled"`
	}
	if err := c.ShouldBindJSON(&in); err != nil {
		utils.ErrorResponse(c, 400, "Data moderasi tidak valid")
		return
	}
	if err := ctrl.svc.Moderate(c.Param("id"), adminActor(c), in.Visibility, in.Reason, in.IsPinned, in.VotingEnabled); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Moderasi berhasil diperbarui", nil)
}
func (ctrl *AdminFeatureRequestController) Reply(c *gin.Context) {
	var in struct {
		Body     string `json:"body" binding:"required"`
		IsPublic bool   `json:"is_public"`
	}
	if err := c.ShouldBindJSON(&in); err != nil {
		utils.ErrorResponse(c, 400, "Jawaban wajib diisi")
		return
	}
	reply, err := ctrl.svc.AddReply(c.Param("id"), adminActor(c), in.Body, in.IsPublic)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 201, "Jawaban berhasil dikirim", reply)
}
func (ctrl *AdminFeatureRequestController) Delete(c *gin.Context) {
	var in struct {
		Reason string `json:"reason"`
	}
	_ = c.ShouldBindJSON(&in)
	if err := ctrl.svc.SoftDelete(c.Param("id"), adminActor(c), in.Reason); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Usulan berhasil dihapus", nil)
}
func (ctrl *AdminFeatureRequestController) Restore(c *gin.Context) {
	if err := ctrl.svc.Restore(c.Param("id"), adminActor(c)); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Usulan berhasil dipulihkan", nil)
}
func (ctrl *AdminFeatureRequestController) Merge(c *gin.Context) {
	var in struct {
		DuplicateOfID string `json:"duplicate_of_id" binding:"required"`
		Reason        string `json:"reason"`
	}
	if err := c.ShouldBindJSON(&in); err != nil {
		utils.ErrorResponse(c, 400, "Usulan tujuan wajib dipilih")
		return
	}
	if err := ctrl.svc.Merge(c.Param("id"), in.DuplicateOfID, adminActor(c), in.Reason); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Usulan duplikat berhasil digabungkan", nil)
}
func (ctrl *AdminFeatureRequestController) Bulk(c *gin.Context) {
	var in struct {
		IDs    []string `json:"ids"`
		Action string   `json:"action"`
		Value  string   `json:"value"`
		Reason string   `json:"reason"`
	}
	if err := c.ShouldBindJSON(&in); err != nil {
		utils.ErrorResponse(c, 400, "Data aksi tidak valid")
		return
	}
	if err := ctrl.svc.Bulk(in.IDs, in.Action, in.Value, adminActor(c), in.Reason); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Aksi massal berhasil", nil)
}

func (ctrl *AdminFeatureRequestController) UpdateStatus(c *gin.Context) {
	var input struct {
		Status    string `json:"status" binding:"required"`
		AdminNote string `json:"admin_note"`
	}
	if err := c.ShouldBindJSON(&input); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Status wajib dipilih")
		return
	}
	if err := ctrl.svc.UpdateStatus(c.Param("id"), input.Status, input.AdminNote, adminActor(c)); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Status usulan berhasil diperbarui", nil)
}
