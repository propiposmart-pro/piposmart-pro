package controller

import (
	"errors"
	"fmt"
	"net/http"
	"strconv"
	"strings"

	"piposmart/internal/service"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

// GET /subscriptions/wallet?outlet_id= — saldo owner outlet, paket top up,
// mutasi terakhir, dan metode top up yang aktif.
func (ctrl *SubscriptionController) Wallet(c *gin.Context) {
	outletID := ctrl.outletFromQuery(c)
	owner, ok := ctrl.ownerForPurchase(c, outletID)
	if !ok {
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{
		"wallet":          ctrl.svc.WalletSummaryFor(owner),
		"payment_options": ctrl.svc.PaymentOptionsInfo(),
	})
}

// POST /subscriptions/wallet/pay {outlet_id, product_id} — beli membership pakai saldo.
func (ctrl *SubscriptionController) WalletPay(c *gin.Context) {
	var req struct {
		OutletID  string `json:"outlet_id" binding:"required"`
		ProductID string `json:"product_id" binding:"required"`
		Kind      string `json:"kind"` // UPGRADE: product_id = kode paket tujuan
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "outlet_id dan product_id wajib diisi")
		return
	}
	owner, ok := ctrl.ownerForPurchase(c, req.OutletID)
	if !ok {
		return
	}
	actor := fmt.Sprintf("%s:%s", c.GetString("actor_type"), c.GetString("actor_id"))
	var (
		res service.ClaimPurchaseResult
		err error
	)
	if strings.EqualFold(req.Kind, "UPGRADE") {
		res, err = ctrl.svc.PayUpgradeWithWallet(owner, req.OutletID, req.ProductID, actor)
	} else {
		res, err = ctrl.svc.PayMembershipWithWallet(owner, req.OutletID, req.ProductID, actor)
	}
	if err != nil {
		status := http.StatusBadRequest
		if errors.Is(err, service.ErrInsufficientBalance) {
			status = http.StatusPaymentRequired
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Membership aktif, saldo terpotong", gin.H{
		"result": res, "balance": ctrl.svc.WalletBalance(owner),
	})
}

// POST /subscriptions/wallet/claim-iap {outlet_id, product_id, transaction_id}
// — catat top up dari pembelian consumable App Store.
func (ctrl *SubscriptionController) WalletClaimIAP(c *gin.Context) {
	var req struct {
		OutletID      string `json:"outlet_id" binding:"required"`
		ProductID     string `json:"product_id" binding:"required"`
		TransactionID string `json:"transaction_id" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "outlet_id, product_id dan transaction_id wajib diisi")
		return
	}
	owner, ok := ctrl.ownerForPurchase(c, req.OutletID)
	if !ok {
		return
	}
	sum, already, err := ctrl.svc.ClaimTopupIAP(owner, req.OutletID, req.ProductID, req.TransactionID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Saldo bertambah", gin.H{"wallet": sum, "already_claimed": already})
}

// ── Admin ──

func (ctrl *SubscriptionController) AdminListTopupPackages(c *gin.Context) {
	rows, err := ctrl.svc.AdminListTopupPackages()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat paket top up")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", rows)
}

func (ctrl *SubscriptionController) AdminCreateTopupPackage(c *gin.Context) {
	var req service.TopupPackageInput
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data paket tidak valid")
		return
	}
	row, err := ctrl.svc.AdminCreateTopupPackage(req)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusCreated, "Paket top up ditambahkan", row)
}

func (ctrl *SubscriptionController) AdminUpdateTopupPackage(c *gin.Context) {
	var req service.TopupPackageInput
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data paket tidak valid")
		return
	}
	row, err := ctrl.svc.AdminUpdateTopupPackage(c.Param("id"), req)
	if err != nil {
		status := http.StatusBadRequest
		if errors.Is(err, service.ErrTopupPackageUnknown) {
			status = http.StatusNotFound
		}
		utils.ErrorResponse(c, status, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Paket top up diperbarui", row)
}

func (ctrl *SubscriptionController) AdminListWallets(c *gin.Context) {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	rows, total, err := ctrl.svc.AdminListWallets(c.Query("search"), page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat saldo")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"data": rows, "total": total, "page": page, "limit": limit})
}

func (ctrl *SubscriptionController) AdminWalletEntries(c *gin.Context) {
	owner, err := strconv.ParseUint(c.Param("owner"), 10, 64)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID owner tidak valid")
		return
	}
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "30"))
	rows, total, err := ctrl.svc.AdminWalletEntries(uint(owner), page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat mutasi saldo")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{
		"data": rows, "total": total, "page": page, "limit": limit,
		"balance": ctrl.svc.WalletBalance(uint(owner)),
	})
}

// POST /admin/subscriptions/wallets/:owner/adjust {amount, note}
func (ctrl *SubscriptionController) AdminAdjustWallet(c *gin.Context) {
	owner, err := strconv.ParseUint(c.Param("owner"), 10, 64)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID owner tidak valid")
		return
	}
	var req struct {
		Amount int64  `json:"amount"`
		Note   string `json:"note"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data koreksi tidak valid")
		return
	}
	e, err := ctrl.svc.AdminAdjustWallet(uint(owner), req.Amount, req.Note, "admin:"+c.GetString("actor_id"))
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Saldo dikoreksi", e)
}

// AdminRevenue: laporan pendapatan membership & top up per jalur pembayaran.
func (ctrl *SubscriptionController) AdminRevenue(c *gin.Context) {
	rep, err := ctrl.svc.AdminRevenueReport(c.Query("start"), c.Query("end"))
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "gagal memuat laporan")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "ok", rep)
}
