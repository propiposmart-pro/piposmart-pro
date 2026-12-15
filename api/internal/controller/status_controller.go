package controller

import (
	"fmt"
	"net/http"
	"piposmart/internal/database"
	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

type StatusController struct {
	svc *service.StatusService
}

func NewStatusController(s *service.StatusService) *StatusController {
	return &StatusController{svc: s}
}

func (ctrl *StatusController) GetQueue(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	status := c.DefaultQuery("status", "Diterima")
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	startDate := c.Query("start")
	endDate := c.Query("end")
	sort := c.Query("order")

	// 1. Try Cache
	cacheKey := fmt.Sprintf("status:list:%s:%s:%d:%s:%s:%s", outletID.(string), status, page, startDate, endDate, sort)
	var cachedRes interface{}
	if database.GetCache(cacheKey, &cachedRes) {
		utils.JSONResponse(c, http.StatusOK, "Success (Cached)", cachedRes)
		return
	}

	// 2. Try DB
	res, err := ctrl.svc.GetQueueByStatusPaged(outletID.(string), status, page, limit, startDate, endDate, sort)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memuat data")
		return
	}

	// 3. Save Cache
	database.SetCache(cacheKey, res, 5*time.Minute)

	utils.JSONResponse(c, http.StatusOK, "Success", res)
}

func (ctrl *StatusController) GetQueueCounts(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	startDate := c.Query("start")
	endDate := c.Query("end")

	// 1. Try Cache
	cacheKey := fmt.Sprintf("status:counts:%s:%s:%s", outletID.(string), startDate, endDate)
	var cachedCounts interface{}
	if database.GetCache(cacheKey, &cachedCounts) {
		utils.JSONResponse(c, http.StatusOK, "Success (Cached)", cachedCounts)
		return
	}

	// 2. Try DB
	counts, err := ctrl.svc.GetQueueCount(outletID.(string), startDate, endDate)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menghitung")
		return
	}

	// 3. Save Cache
	database.SetCache(cacheKey, counts, 5*time.Minute)

	utils.JSONResponse(c, http.StatusOK, "Success", counts)
}

func (ctrl *StatusController) GetAggregatedQueue(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	startDate := c.Query("start")
	endDate := c.Query("end")
	sort := c.Query("order")

	// 1. Try Cache
	cacheKey := fmt.Sprintf("status:aggregated:%s:%s:%s:%s", outletID.(string), startDate, endDate, sort)
	var cachedRes interface{}
	if database.GetCache(cacheKey, &cachedRes) {
		utils.JSONResponse(c, http.StatusOK, "Success (Cached)", cachedRes)
		return
	}

	// 2. Try DB
	res, err := ctrl.svc.GetFullQueueAggregated(outletID.(string), startDate, endDate, sort)
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal memuat data agregat")
		return
	}

	// 3. Save Cache
	database.SetCache(cacheKey, res, 5*time.Minute)

	utils.JSONResponse(c, 200, "Success", res)
}

func (ctrl *StatusController) UpdateStatusBulk(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var req struct {
		IDs    []string `json:"ids" binding:"required"`
		Status string   `json:"status" binding:"required"`
		Alasan string   `json:"alasan"` // ← opsional, diisi saat Batal
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Data tidak valid")
		return
	}

	// Membatalkan pesanan memakai izin "Batal" (transaksi:delete) di Role.
	if strings.EqualFold(strings.TrimSpace(req.Status), "Batal") &&
		!middleware.ActorCan(c, "transaksi", "delete") {
		utils.ErrorResponse(c, 403, "Anda tidak memiliki izin untuk membatalkan pesanan")
		return
	}

	if err := ctrl.svc.ValidateTransitions(req.IDs, outletID.(string), req.Status); err != nil {
		utils.ErrorResponse(c, 422, err.Error())
		return
	}

	if err := ctrl.svc.UpdateStatusBulk(req.IDs, outletID.(string), req.Status, actorID, actorType, req.Alasan); err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}

	// Satu SCAN per namespace. Sebelumnya setiap jenis cache melakukan SCAN
	// seluruh keyspace sendiri sehingga update status memicu tujuh traversal
	// Redis berurutan sebelum respons dikirim ke aplikasi.
	database.ClearCacheByPattern(fmt.Sprintf("status:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))

	database.InvalidateCache(
		fmt.Sprintf("summary:dashboard:%s", outletID.(string)),
	)
	if req.Status == "Batal" {
		// Cancelling an order may restore customer deposit usage. The customer
		// list embeds deposit balances, so its cached copy must be refreshed too.
		database.InvalidateCache(fmt.Sprintf("pelanggan:list:v2:%s", outletID.(string)))
	}
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s", outletID.(string)))

	utils.JSONResponse(c, 200, "Status pesanan berhasil diperbarui", nil)
}

func (ctrl *StatusController) Search(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	q := c.Query("q")

	if q == "" {
		utils.JSONResponse(c, 200, "Success", []model.QueueDTO{})
		return
	}

	res, err := ctrl.svc.SearchQueue(outletID.(string), q)
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal mencari")
		return
	}
	utils.JSONResponse(c, 200, "Success", res)
}

func orderFilterFromQuery(c *gin.Context) service.OrderListFilter {
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "20"))
	return service.OrderListFilter{
		Status:   c.DefaultQuery("status", service.StatusSemua),
		Query:    c.Query("q"),
		DateType: c.DefaultQuery("date_type", "created"),
		Start:    c.Query("start"),
		End:      c.Query("end"),
		Sort:     c.Query("order"),
		Page:     page,
		Limit:    limit,
		Category: c.Query("category"),
	}
}

// ListOrders: GET /status/orders — daftar tab Transaksi.
func (ctrl *StatusController) ListOrders(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	// Cache singkat per kombinasi filter. Perubahan status membersihkan
	// pola status:list:{outlet}:* lewat ClearCacheByPattern.
	cacheKey := fmt.Sprintf("status:list:%s:%s", outletID, c.Request.URL.RawQuery)
	var cached []service.OrderListItem
	if database.GetCache(cacheKey, &cached) {
		utils.JSONResponse(c, 200, "Success", cached)
		return
	}
	items, err := ctrl.svc.ListOrders(outletID, orderFilterFromQuery(c))
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal mengambil transaksi")
		return
	}
	database.SetCache(cacheKey, items, 20*time.Second)
	utils.JSONResponse(c, 200, "Success", items)
}

// CountOrders: GET /status/orders/counts — jumlah per tab dengan filter sama.
func (ctrl *StatusController) CountOrders(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	cacheKey := fmt.Sprintf("status:counts:%s:%s", outletID, c.Request.URL.RawQuery)
	var cached map[string]int64
	if database.GetCache(cacheKey, &cached) {
		utils.JSONResponse(c, 200, "Success", cached)
		return
	}
	counts, err := ctrl.svc.CountOrders(outletID, orderFilterFromQuery(c))
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal menghitung transaksi")
		return
	}
	database.SetCache(cacheKey, counts, 2*time.Minute)
	utils.JSONResponse(c, 200, "Success", counts)
}
