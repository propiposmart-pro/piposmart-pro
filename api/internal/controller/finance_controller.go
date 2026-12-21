package controller

import (
	"net/http"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
)

type FinanceController struct {
	svc *service.FinanceService
}

func NewFinanceController(s *service.FinanceService) *FinanceController {
	return &FinanceController{svc: s}
}

func (ctrl *FinanceController) getOutletLocation(outletID string) *time.Location {
	// Untuk controller, lebih baik service yang menghandle logic timezone.
	// Tapi karena kita ingin default date di controller, kita perlu hitung di sini atau minta service.
	// Kita buat helper internal saja biar cepat.
	return ctrl.svc.GetOutletLocation(outletID)
}

// =============================================================================
// DASHBOARD & OMSET METHODS
// =============================================================================

// GetDashboardSummary: Untuk kartu ringkasan (Harian/Range terpilih)
func (ctrl *FinanceController) GetDashboardSummary(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate := c.Query("start_date")
	endDate := c.Query("end_date")

	// Default ke hari ini jika kosong
	if startDate == "" || endDate == "" {
		loc := ctrl.getOutletLocation(outletID)
		now := time.Now().In(loc).Format("2006-01-02")
		startDate, endDate = now, now
	}

	summary, err := ctrl.svc.GetFinanceSummary(outletID, startDate+" 00:00:00", endDate+" 23:59:59")
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Success", summary)
}

// GetDashboardChart: Untuk data grafik (Default 30 hari terakhir)
func (ctrl *FinanceController) GetDashboardChart(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)

	startDate := c.Query("start_date")
	endDate := c.Query("end_date")

	var start string
	var end string

	if startDate != "" && endDate != "" {
		start = startDate + " 00:00:00"
		end = endDate + " 23:59:59"
	} else {
		// Default 30 hari ke belakang dari hari ini bila range tidak dikirim.
		loc := ctrl.getOutletLocation(outletID)
		nowLocal := time.Now().In(loc)
		end = nowLocal.Format("2006-01-02") + " 23:59:59"
		start = nowLocal.AddDate(0, 0, -30).Format("2006-01-02") + " 00:00:00"
	}

	chartData, err := ctrl.svc.GetFinanceChart(outletID, start, end)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Success", chartData)
}

func (ctrl *FinanceController) GetOmsetReport(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate, statusBayar := c.Query("start_date"), c.Query("end_date"), c.Query("status_pembayaran")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	page, limit := reportPagination(c, 20)
	report, err := ctrl.svc.GetOmsetReport(outletID, startDate+" 00:00:00", endDate+" 23:59:59", statusBayar, page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

func (ctrl *FinanceController) GetOmsetDaySummary(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	date := c.Query("date")
	// end_date opsional: tanpa itu ringkasan hanya untuk satu hari (date).
	endDate := c.DefaultQuery("end_date", date)
	// Filter sama dengan Riwayat Transaksi agar ringkasan cocok dengan daftarnya.
	filter := service.OmsetNotaFilter{
		StatusBayar:   c.Query("status_pembayaran"),
		StatusPesanan: c.Query("status_pesanan"),
		Metode:        c.Query("metode"),
		PelangganID:   c.Query("pelanggan_id"),
	}
	report, err := ctrl.svc.GetOmsetRangeSummaryFiltered(outletID, date, endDate, filter)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetOmsetPeriodSummary merangkum rentang tanggal (start_date..end_date).
func (ctrl *FinanceController) GetOmsetPeriodSummary(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	start, end := c.Query("start_date"), c.Query("end_date")
	if start == "" || end == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "start_date dan end_date harus diisi")
		return
	}
	report, err := ctrl.svc.GetOmsetRangeSummary(outletID, start, end)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

func (ctrl *FinanceController) GetOmsetDetail(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	date, statusBayar := c.Query("date"), c.Query("status_pembayaran")
	if date == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Tanggal (date) harus diisi")
		return
	}

	pageStr := c.DefaultQuery("page", "1")
	limitStr := c.DefaultQuery("limit", "20")
	page, _ := strconv.Atoi(pageStr)
	limit, _ := strconv.Atoi(limitStr)
	if page < 1 {
		page = 1
	}
	if limit < 1 {
		limit = 20
	}

	endDate := c.DefaultQuery("end_date", date)
	report, err := ctrl.svc.GetOmsetDetail(
		outletID,
		date,
		endDate,
		statusBayar,
		c.Query("search"),
		c.Query("status_pesanan"),
		c.Query("metode"),
		c.Query("pelanggan_id"),
		page,
		limit,
	)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// =============================================================================
// EXPENSE (PENGELUARAN) METHODS
// =============================================================================

func (ctrl *FinanceController) GetExpenseAnalisa(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	page, limit := reportPagination(c, 20)
	report, err := ctrl.svc.GetExpenseAnalisa(outletID, startDate+" 00:00:00", endDate+" 23:59:59", page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

func reportPagination(c *gin.Context, defaultLimit int) (int, int) {
	// Backward compatibility: aplikasi lama tidak mengirim page/limit dan
	// mengharapkan seluruh kelompok laporan dalam satu respons. Aplikasi baru
	// selalu mengirim salah satu parameter pagination.
	if c.Query("page") == "" && c.Query("limit") == "" {
		return 1, 1000000
	}
	page, _ := strconv.Atoi(c.DefaultQuery("page", "1"))
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", strconv.Itoa(defaultLimit)))
	if page < 1 {
		page = 1
	}
	if limit < 1 || limit > 100 {
		limit = defaultLimit
	}
	return page, limit
}

func (ctrl *FinanceController) GetExpenseByCategory(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	report, err := ctrl.svc.GetExpenseByCategory(outletID, startDate+" 00:00:00", endDate+" 23:59:59")
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

func (ctrl *FinanceController) GetExpenseDetail(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	kategoriID := c.Query("kategori_id")
	fullStart, fullEnd := "", ""
	if startDate != "" && endDate != "" {
		fullStart, fullEnd = startDate+" 00:00:00", endDate+" 23:59:59"
	}

	pageStr := c.DefaultQuery("page", "1")
	limitStr := c.DefaultQuery("limit", "20")
	page, _ := strconv.Atoi(pageStr)
	limit, _ := strconv.Atoi(limitStr)
	if page < 1 {
		page = 1
	}
	if limit < 1 {
		limit = 20
	}

	report, err := ctrl.svc.GetExpenseDetail(outletID, fullStart, fullEnd, kategoriID, page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// =============================================================================
// INCOME (PENDAPATAN) METHODS
// =============================================================================

func (ctrl *FinanceController) GetIncomeReport(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	metodeID := c.Query("metode_pembayaran_id")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	page, limit := reportPagination(c, 20)
	report, err := ctrl.svc.GetIncomeReport(outletID, startDate+" 00:00:00", endDate+" 23:59:59", metodeID, page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

func (ctrl *FinanceController) GetIncomeMethods(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	methods, err := ctrl.svc.GetIncomeActiveMethods(outletID, startDate+" 00:00:00", endDate+" 23:59:59")
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", methods)
}

func (ctrl *FinanceController) GetIncomeDetail(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	metodeNama := c.Query("metode_nama")
	sumber := c.Query("sumber")

	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}

	pageStr := c.DefaultQuery("page", "1")
	limitStr := c.DefaultQuery("limit", "20")
	page, _ := strconv.Atoi(pageStr)
	limit, _ := strconv.Atoi(limitStr)
	if page < 1 {
		page = 1
	}
	if limit < 1 {
		limit = 20
	}

	report, err := ctrl.svc.GetIncomeDetail(outletID, startDate+" 00:00:00", endDate+" 23:59:59", metodeNama, sumber, page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// =============================================================================
// PIUTANG & LABA RUGI METHODS
// =============================================================================

func (ctrl *FinanceController) GetPiutangReport(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	search := c.Query("search")
	status := c.Query("status")
	page, limit := reportPagination(c, 20)
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	report, err := ctrl.svc.GetPiutangReport(outletID, startDate+" 00:00:00", endDate+" 23:59:59", search, status, page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

func (ctrl *FinanceController) GetProfitLossReport(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	report, err := ctrl.svc.GetProfitLossReport(outletID, startDate+" 00:00:00", endDate+" 23:59:59")
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetProfitLossDetailMetode: Detail akumulasi harian per metode di Laba/Rugi
func (ctrl *FinanceController) GetProfitLossDetailMetode(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	metodeID := c.Query("metode_id")
	if startDate == "" || endDate == "" || metodeID == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Parameter tidak lengkap")
		return
	}
	report, err := ctrl.svc.GetProfitLossDetailMetode(outletID, startDate+" 00:00:00", endDate+" 23:59:59", metodeID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetProfitLossDetailPengeluaran: Detail akumulasi harian per kategori di Laba/Rugi
func (ctrl *FinanceController) GetProfitLossDetailPengeluaran(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate, endDate := c.Query("start_date"), c.Query("end_date")
	kategoriID := c.Query("kategori_id")
	if startDate == "" || endDate == "" || kategoriID == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Parameter tidak lengkap")
		return
	}
	report, err := ctrl.svc.GetProfitLossDetailPengeluaran(outletID, startDate+" 00:00:00", endDate+" 23:59:59", kategoriID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetRingkasan: GET /finance/ringkasan?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD
// Tanpa parameter = hari ini (zona waktu outlet).
func (ctrl *FinanceController) GetRingkasan(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate := c.Query("start_date")
	endDate := c.Query("end_date")
	if startDate == "" || endDate == "" {
		today := time.Now().In(ctrl.getOutletLocation(outletID)).Format("2006-01-02")
		startDate, endDate = today, today
	}
	res, err := ctrl.svc.GetRingkasan(outletID, startDate, endDate)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Berhasil mengambil ringkasan", res)
}

// GetOmsetMetodeUsed: daftar metode pembayaran yang pernah dipakai outlet.
func (ctrl *FinanceController) GetOmsetMetodeUsed(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	list, err := ctrl.svc.GetOmsetMetodeUsed(outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", list)
}

// GetOmsetGrowth: Analisa Omset, total omset per bulan beserta pertumbuhannya.
func (ctrl *FinanceController) GetOmsetGrowth(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	months := 12
	if v, err := strconv.Atoi(c.DefaultQuery("months", "12")); err == nil {
		months = v
	}
	items, err := ctrl.svc.GetOmsetGrowth(outletID, months)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", gin.H{"items": items})
}

// GetAntarJemputReport: pendapatan antar jemput per nasabah dalam rentang tanggal.
func (ctrl *FinanceController) GetAntarJemputReport(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	start := c.Query("start_date")
	end := c.DefaultQuery("end_date", start)
	report, err := ctrl.svc.GetAntarJemputSummary(outletID, start, end)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetDiskonUsageReport: pemakaian diskon per nasabah dalam rentang tanggal.
func (ctrl *FinanceController) GetDiskonUsageReport(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	start := c.Query("start_date")
	end := c.DefaultQuery("end_date", start)
	report, err := ctrl.svc.GetDiskonUsageSummary(outletID, start, end)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}
