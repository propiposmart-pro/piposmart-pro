package controller

import (
	"errors"
	"fmt"
	"net/http"
	"strconv"

	"piposmart/internal/service"
	"piposmart/internal/thirdparty/duitku"
	"piposmart/internal/utils"

	"crypto/subtle"
	"github.com/gin-gonic/gin"
	"piposmart/internal/config"
	"strings"
)

// GET /subscriptions/payment-options — metode pembayaran langsung yang aktif.
func (ctrl *SubscriptionController) PaymentOptions(c *gin.Context) {
	utils.JSONResponse(c, http.StatusOK, "Success", ctrl.svc.PaymentOptionsInfo())
}

// GET /subscriptions/upgrade-quote?outlet_id=&product_id= — pratinjau hari
// tambahan dari sisa paket lama bila membeli produk ini.
func (ctrl *SubscriptionController) UpgradeQuote(c *gin.Context) {
	outletID := ctrl.outletFromQuery(c)
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	q, err := ctrl.svc.UpgradeQuote(outletID, c.Query("product_id"))
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", q)
}

// GET /subscriptions/upgrade-remainder?outlet_id=&to_plan= — biaya upgrade
// sisa masa aktif (bayar selisih, tanggal habis tetap).
func (ctrl *SubscriptionController) UpgradeRemainder(c *gin.Context) {
	outletID := ctrl.outletFromQuery(c)
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", ctrl.svc.RemainderUpgradeQuote(outletID, c.Query("to_plan")))
}

// GET /subscriptions/min-duration?outlet_id= — durasi minimal yang boleh
// dibeli outlet (mengikuti pembelian berbayar terakhir).
func (ctrl *SubscriptionController) MinDuration(c *gin.Context) {
	outletID := ctrl.outletFromQuery(c)
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", ctrl.svc.MinDuration(outletID))
}

// POST /subscriptions/orders — buat order Duitku atau transfer manual.
func (ctrl *SubscriptionController) CreateOrder(c *gin.Context) {
	var req struct {
		OutletID  string `json:"outlet_id" binding:"required"`
		ProductID string `json:"product_id" binding:"required"`
		Method    string `json:"method" binding:"required"`
		Kind      string `json:"kind"` // MEMBERSHIP (default), TOPUP, atau UPGRADE (product_id = kode paket tujuan)
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "outlet_id, product_id dan method wajib diisi")
		return
	}
	ownerID, ok := ctrl.ownerForPurchase(c, req.OutletID)
	if !ok {
		return
	}
	res, err := ctrl.svc.CreatePaymentOrder(service.CreatePaymentOrderInput{
		OwnerUserID: ownerID,
		OutletID:    req.OutletID,
		ProductID:   req.ProductID,
		Method:      req.Method,
		Kind:        req.Kind,
		Actor:       fmt.Sprintf("%s:%s", c.GetString("actor_type"), c.GetString("actor_id")),
	})
	if err != nil {
		status := http.StatusBadRequest
		if errors.Is(err, duitku.ErrNotConfigured) {
			status = http.StatusServiceUnavailable
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Order pembayaran dibuat", res)
}

// GET /subscriptions/orders?outlet_id=
func (ctrl *SubscriptionController) ListOrders(c *gin.Context) {
	outletID := ctrl.outletFromQuery(c)
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	list, err := ctrl.svc.ListPaymentOrders(outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat order pembayaran")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"orders": list, "bank_accounts": ctrl.svc.PaymentOptionsInfo().BankAccounts})
}

// GET /subscriptions/orders/:id?outlet_id= — juga sinkron status Duitku.
func (ctrl *SubscriptionController) GetOrder(c *gin.Context) {
	outletID := ctrl.outletFromQuery(c)
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	order, err := ctrl.svc.GetPaymentOrder(c.Param("id"), outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, err.Error())
		return
	}
	acc, _ := ctrl.svc.AccessFor(outletID)
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"order": order, "access": acc})
}

// POST /subscriptions/orders/:id/proof (multipart: outlet_id, proof, note)
func (ctrl *SubscriptionController) UploadProof(c *gin.Context) {
	outletID := c.PostForm("outlet_id")
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	file, err := c.FormFile("proof")
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Bukti transfer wajib diunggah")
		return
	}
	if file.Size > 10<<20 {
		utils.ErrorResponse(c, http.StatusBadRequest, "Ukuran bukti maksimal 10 MB")
		return
	}
	url, err := utils.SaveCompressedImage(file, utils.ImageUploadOptions{
		SubFolder: "membership/proofs/" + outletID,
		Prefix:    "proof",
		MaxWidth:  1600,
		Quality:   80,
		Format:    "webp",
	})
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	order, err := ctrl.svc.UploadPaymentProof(c.Param("id"), outletID, url, c.PostForm("note"))
	if err != nil {
		utils.ErrorResponse(c, orderErrStatus(err), err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Bukti transfer terkirim, menunggu verifikasi", order)
}

// POST /subscriptions/orders/:id/cancel
func (ctrl *SubscriptionController) CancelOrder(c *gin.Context) {
	var req struct {
		OutletID string `json:"outlet_id" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || !ctrl.canAccessOutlet(c, req.OutletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return
	}
	order, err := ctrl.svc.CancelPaymentOrder(c.Param("id"), req.OutletID)
	if err != nil {
		utils.ErrorResponse(c, orderErrStatus(err), err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Order dibatalkan", order)
}

// POST /callback/duitku/membership — callback Duitku (tanpa JWT,
// x-www-form-urlencoded; diamankan signature HMAC + cek ulang status ke Duitku).
func (ctrl *SubscriptionController) DuitkuCallback(c *gin.Context) {
	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 1<<20)
	if err := c.Request.ParseForm(); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "body tidak valid")
		return
	}
	f := c.Request.PostForm
	cb := duitku.Callback{
		MerchantCode:     f.Get("merchantCode"),
		Amount:           f.Get("amount"),
		MerchantOrderID:  f.Get("merchantOrderId"),
		PaymentCode:      f.Get("paymentCode"),
		ResultCode:       f.Get("resultCode"),
		Reference:        f.Get("reference"),
		PublisherOrderID: f.Get("publisherOrderId"),
		Signature:        f.Get("signature"),
	}
	if err := ctrl.svc.HandleDuitkuCallback(cb); err != nil {
		status := http.StatusBadRequest
		if errors.Is(err, service.ErrPaymentOrderNotFound) {
			status = http.StatusNotFound
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	c.String(http.StatusOK, "OK")
}

// GET /admin/subscriptions/orders?status=&method=&page=&limit=
func (ctrl *SubscriptionController) AdminListOrders(c *gin.Context) {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	rows, total, err := ctrl.svc.AdminListPaymentOrders(c.Query("status"), c.Query("method"), page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat order pembayaran")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"data": rows, "total": total, "page": page, "limit": limit})
}

// POST /admin/subscriptions/orders/:id/approve
func (ctrl *SubscriptionController) AdminApproveOrder(c *gin.Context) {
	order, err := ctrl.svc.AdminApprovePayment(c.Param("id"), "admin:"+c.GetString("actor_id"))
	if err != nil {
		utils.ErrorResponse(c, orderErrStatus(err), err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Pembayaran disetujui", order)
}

// POST /admin/subscriptions/orders/:id/reject {reason}
func (ctrl *SubscriptionController) AdminRejectOrder(c *gin.Context) {
	var req struct {
		Reason string `json:"reason"`
	}
	_ = c.ShouldBindJSON(&req)
	order, err := ctrl.svc.AdminRejectPayment(c.Param("id"), "admin:"+c.GetString("actor_id"), req.Reason)
	if err != nil {
		utils.ErrorResponse(c, orderErrStatus(err), err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Bukti transfer ditolak", order)
}

// ── Admin: rekening transfer manual ──

func (ctrl *SubscriptionController) AdminListBankAccounts(c *gin.Context) {
	rows, err := ctrl.svc.AdminListBankAccounts()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat rekening")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", rows)
}

func (ctrl *SubscriptionController) AdminCreateBankAccount(c *gin.Context) {
	var req service.BankAccountInput
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data rekening tidak valid")
		return
	}
	row, err := ctrl.svc.AdminCreateBankAccount(req)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusCreated, "Rekening ditambahkan", row)
}

func (ctrl *SubscriptionController) AdminUpdateBankAccount(c *gin.Context) {
	id, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID rekening tidak valid")
		return
	}
	var req service.BankAccountInput
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data rekening tidak valid")
		return
	}
	row, err := ctrl.svc.AdminUpdateBankAccount(uint(id), req)
	if err != nil {
		status := http.StatusBadRequest
		if errors.Is(err, service.ErrBankAccountNotFound) {
			status = http.StatusNotFound
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Rekening diperbarui", row)
}

func (ctrl *SubscriptionController) AdminDeleteBankAccount(c *gin.Context) {
	id, err := strconv.ParseUint(c.Param("id"), 10, 64)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID rekening tidak valid")
		return
	}
	if err := ctrl.svc.AdminDeleteBankAccount(uint(id)); err != nil {
		status := http.StatusInternalServerError
		if errors.Is(err, service.ErrBankAccountNotFound) {
			status = http.StatusNotFound
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Rekening dihapus", nil)
}

// ownerForPurchase: pembelian selalu atas nama owner outlet. Pegawai hanya
// lolos bila punya izin membership:update (dicek di route).
func (ctrl *SubscriptionController) ownerForPurchase(c *gin.Context, outletID string) (uint, bool) {
	if !ctrl.canAccessOutlet(c, outletID) {
		utils.ErrorResponse(c, http.StatusForbidden, "Tidak punya akses ke outlet ini")
		return 0, false
	}
	if c.GetString("actor_type") == "user" {
		id, _ := strconv.ParseUint(c.GetString("actor_id"), 10, 64)
		return uint(id), true
	}
	owner, err := ctrl.svc.OutletOwnerID(outletID)
	if err != nil || owner == 0 {
		utils.ErrorResponse(c, http.StatusBadRequest, "Owner outlet tidak ditemukan")
		return 0, false
	}
	return owner, true
}

func (ctrl *SubscriptionController) outletFromQuery(c *gin.Context) string {
	if id := c.Query("outlet_id"); id != "" {
		return id
	}
	return c.GetString("outlet_id")
}

func orderErrStatus(err error) int {
	switch {
	case errors.Is(err, service.ErrPaymentOrderNotFound):
		return http.StatusNotFound
	case errors.Is(err, service.ErrPaymentInvalidState):
		return http.StatusConflict
	}
	return http.StatusBadRequest
}

// RevenueCatWebhook menerima event RevenueCat. Header Authorization harus sama
// persis dengan REVENUECAT_WEBHOOK_AUTH (diatur di dashboard RevenueCat).
func (ctrl *SubscriptionController) RevenueCatWebhook(c *gin.Context) {
	want := strings.TrimSpace(config.GetEnv("REVENUECAT_WEBHOOK_AUTH", ""))
	if want == "" {
		utils.ErrorResponse(c, http.StatusServiceUnavailable, "webhook belum dikonfigurasi")
		return
	}
	got := strings.TrimSpace(c.GetHeader("Authorization"))
	if subtle.ConstantTimeCompare([]byte(got), []byte(want)) != 1 {
		utils.ErrorResponse(c, http.StatusUnauthorized, "tidak diizinkan")
		return
	}
	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 1<<20)
	var body struct {
		Event service.RevenueCatEvent `json:"event"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "body tidak valid")
		return
	}
	result, err := ctrl.svc.HandleRevenueCatEvent(body.Event)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "gagal memproses event")
		return
	}
	c.JSON(http.StatusOK, gin.H{"status": true, "result": result})
}
