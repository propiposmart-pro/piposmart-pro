package controller

import (
	"errors"
	"net/http"
	"piposmart/internal/middleware"
	"strconv"

	"piposmart/internal/service"
	"piposmart/internal/thirdparty/revenuecat"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

type SubscriptionController struct {
	svc *service.SubscriptionService
}

func NewSubscriptionController(svc *service.SubscriptionService) *SubscriptionController {
	return &SubscriptionController{svc: svc}
}

// GET /subscriptions/plans — katalog paywall.
func (ctrl *SubscriptionController) Plans(c *gin.Context) {
	plans, err := ctrl.svc.PlanCatalog()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat paket langganan")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", plans)
}

// GET /subscriptions/status?outlet_id= — default outlet dari token.
func (ctrl *SubscriptionController) Status(c *gin.Context) {
	outletID := c.Query("outlet_id")
	if outletID == "" {
		outletID = c.GetString("outlet_id")
	}
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	acc, err := ctrl.svc.AccessFor(outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{
		"access":          acc,
		"revenuecat_user": ctrl.revenuecatUserFor(c, outletID),
	})
}

// GET /subscriptions/history?outlet_id=
func (ctrl *SubscriptionController) History(c *gin.Context) {
	outletID := c.Query("outlet_id")
	if outletID == "" {
		outletID = c.GetString("outlet_id")
	}
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	list, err := ctrl.svc.History(outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat riwayat langganan")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", list)
}

// POST /subscriptions/claim — dipanggil app setelah pembelian RevenueCat
// sukses. Aman dipanggil ulang (idempoten per transaction_id).
func (ctrl *SubscriptionController) Claim(c *gin.Context) {
	var req struct {
		OutletID      string `json:"outlet_id" binding:"required"`
		ProductID     string `json:"product_id" binding:"required"`
		TransactionID string `json:"transaction_id" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "outlet_id, product_id dan transaction_id wajib diisi")
		return
	}
	if !ctrl.canAccessOutlet(c, req.OutletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}

	// Pembelian selalu diklaim atas nama owner outlet. Pegawai hanya lolos
	// bila punya izin membership:update (dicek di route).
	var ownerID uint
	if c.GetString("actor_type") == "user" {
		id, _ := strconv.ParseUint(c.GetString("actor_id"), 10, 64)
		ownerID = uint(id)
	} else {
		owner, err := ctrl.svc.OutletOwnerID(req.OutletID)
		if err != nil || owner == 0 {
			utils.ErrorResponse(c, http.StatusBadRequest, "Owner outlet tidak ditemukan")
			return
		}
		ownerID = owner
	}

	res, err := ctrl.svc.ClaimPurchase(service.ClaimPurchaseInput{
		OwnerUserID:   ownerID,
		OutletID:      req.OutletID,
		ProductID:     req.ProductID,
		TransactionID: req.TransactionID,
	})
	if err != nil {
		status := http.StatusBadRequest
		if errors.Is(err, revenuecat.ErrNotConfigured) {
			status = http.StatusServiceUnavailable
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Langganan outlet berhasil diaktifkan", res)
}

// POST /admin/subscriptions/grant — admin memberi masa aktif manual.
func (ctrl *SubscriptionController) AdminGrant(c *gin.Context) {
	var req struct {
		OutletID string `json:"outlet_id" binding:"required"`
		PlanCode string `json:"plan_code" binding:"required"`
		Months   int    `json:"months" binding:"required"`
		Note     string `json:"note"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "outlet_id, plan_code dan months wajib diisi")
		return
	}
	acc, err := ctrl.svc.AdminGrant(req.OutletID, req.PlanCode, req.Months, "admin:"+c.GetString("actor_id"), req.Note)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Masa aktif outlet berhasil ditambahkan", acc)
}

// GET /admin/subscriptions/outlets/:id
func (ctrl *SubscriptionController) AdminOutletStatus(c *gin.Context) {
	outletID := c.Param("id")
	acc, err := ctrl.svc.AccessFor(outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, err.Error())
		return
	}
	history, _ := ctrl.svc.History(outletID)
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"access": acc, "history": history})
}

// Owner boleh semua outletnya; pegawai hanya outlet di token-nya.
func (ctrl *SubscriptionController) canAccessOutlet(c *gin.Context, outletID string) bool {
	if outletID == "" {
		return false
	}
	switch c.GetString("actor_type") {
	case "user":
		ownerID, _ := strconv.ParseUint(c.GetString("actor_id"), 10, 64)
		return ctrl.svc.OwnsOutlet(uint(ownerID), outletID)
	default:
		return outletID == c.GetString("outlet_id")
	}
}

// Pembelian store selalu dicatat ke akun owner outlet. Pegawai (role
// membership) menerima identitas RevenueCat owner outlet-nya.
func (ctrl *SubscriptionController) revenuecatUserFor(c *gin.Context, outletID string) string {
	if c.GetString("actor_type") == "user" {
		return ownerAppUserID(c)
	}
	if !pegawaiHasMembershipAction(c, "read") && !pegawaiHasMembershipAction(c, "update") {
		return ""
	}
	ownerID, err := ctrl.svc.OutletOwnerID(outletID)
	if err != nil || ownerID == 0 {
		return ""
	}
	return revenuecat.AppUserIDForOwner(ownerID)
}

// pegawaiHasMembershipAction memeriksa izin membership pada JWT pegawai.
func pegawaiHasMembershipAction(c *gin.Context, action string) bool {
	raw, ok := c.Get("role_permissions")
	if !ok || raw == nil {
		return false
	}
	var permString string
	switch v := raw.(type) {
	case string:
		permString = v
	case []byte:
		permString = string(v)
	}
	return middleware.HasPermission(permString, "membership", action)
}

func ownerAppUserID(c *gin.Context) string {
	if c.GetString("actor_type") != "user" {
		return ""
	}
	ownerID, _ := strconv.ParseUint(c.GetString("actor_id"), 10, 64)
	return revenuecat.AppUserIDForOwner(uint(ownerID))
}

// GET /admin/subscriptions/outlets?status=&plan=&q=&page=&limit=
func (ctrl *SubscriptionController) AdminListSubscribers(c *gin.Context) {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	rows, total, err := ctrl.svc.AdminListSubscribers(service.AdminSubscriberQuery{
		Status: c.Query("status"),
		Plan:   c.Query("plan"),
		Search: c.Query("q"),
		Page:   page,
		Limit:  limit,
	})
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat data membership")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"items": rows, "total": total, "page": page, "limit": limit})
}

// GET /admin/subscriptions/plans
func (ctrl *SubscriptionController) AdminPlans(c *gin.Context) {
	plans, err := ctrl.svc.AdminPlans()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat paket")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", plans)
}

// PUT /admin/subscriptions/plans/:code
func (ctrl *SubscriptionController) AdminUpdatePlan(c *gin.Context) {
	var req service.AdminPlanUpdate
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data paket tidak valid")
		return
	}
	plan, err := ctrl.svc.AdminUpdatePlan(c.Param("code"), req)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Paket berhasil diperbarui", plan)
}

// PATCH /admin/subscriptions/products/:id {is_active}
func (ctrl *SubscriptionController) AdminSetProductActive(c *gin.Context) {
	var req struct {
		IsActive *bool  `json:"is_active"`
		PriceIDR *int64 `json:"price_idr"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || (req.IsActive == nil && req.PriceIDR == nil) {
		utils.ErrorResponse(c, http.StatusBadRequest, "is_active atau price_idr wajib diisi")
		return
	}
	if err := ctrl.svc.AdminUpdateProduct(c.Param("id"), req.IsActive, req.PriceIDR); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Produk diperbarui", nil)
}
