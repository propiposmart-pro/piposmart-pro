package controller

import (
	"net/http"
	"piposmart/internal/service"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

type CustomerReportController struct {
	svc *service.CustomerReportService
}

func NewCustomerReportController(s *service.CustomerReportService) *CustomerReportController {
	return &CustomerReportController{svc: s}
}

// GetCustomerSummary: Screen "Ringkasan Pelanggan" (Directory dengan Search)
func (ctrl *CustomerReportController) GetCustomerSummary(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	search := c.Query("search")

	report, err := ctrl.svc.GetCustomerSummary(outletID, search)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetCustomerGrowth: Screen "Laporan Pelanggan" - Tab Pertumbuhan
func (ctrl *CustomerReportController) GetCustomerGrowth(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate := c.Query("start_date")
	endDate := c.Query("end_date")

	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}

	report, err := ctrl.svc.GetCustomerGrowth(outletID, startDate+" 00:00:00", endDate+" 23:59:59")
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetTopCustomers: Screen "Laporan Pelanggan" - Tab Top Pelanggan (Podium)
func (ctrl *CustomerReportController) GetTopCustomers(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate := c.Query("start_date")
	endDate := c.Query("end_date")
	jenisKelamin := c.Query("jenis_kelamin")
	activityStatus := c.Query("activity_status")
	page, limit := legacyCompatiblePagination(c, 15)

	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}

	report, err := ctrl.svc.GetTopCustomers(outletID, startDate+" 00:00:00", endDate+" 23:59:59", jenisKelamin, activityStatus, page, limit)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetInactiveCustomers: pelanggan yang tidak bertransaksi dalam rentang tanggal.
func (ctrl *CustomerReportController) GetInactiveCustomers(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate := c.Query("start_date")
	endDate := c.Query("end_date")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	report, err := ctrl.svc.GetInactiveCustomers(outletID, startDate, endDate)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}

// GetCustomerCoverage: pelanggan sudah dan belum bertransaksi pada periode.
func (ctrl *CustomerReportController) GetCustomerCoverage(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	startDate := c.Query("start_date")
	endDate := c.Query("end_date")
	if startDate == "" || endDate == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Range tanggal harus diisi")
		return
	}
	report, err := ctrl.svc.GetCustomerCoverage(outletID, startDate, endDate)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", report)
}
