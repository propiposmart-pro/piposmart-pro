package admin

import (
	"piposmart/internal/model"
	"piposmart/internal/service/admin"
	"piposmart/internal/utils"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type AdminEconomyController struct {
	svc admin.AdminEconomyService
	db  *gorm.DB // Tambahkan DB untuk keperluan seeding
}

func NewAdminEconomyController(svc admin.AdminEconomyService, db *gorm.DB) *AdminEconomyController {
	return &AdminEconomyController{svc, db}
}

// --- CONFIG HANDLERS ---

func (ctrl *AdminEconomyController) GetAllConfigs(c *gin.Context) {
	configs, err := ctrl.svc.GetConfigs()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengambil config")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", configs)
}

func (ctrl *AdminEconomyController) UpdateConfig(c *gin.Context) {
	var req struct {
		Key   string `json:"key" binding:"required"`
		Value string `json:"value" binding:"required"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Input tidak valid")
		return
	}

	if err := ctrl.svc.UpdateConfig(req.Key, req.Value); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal update config")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Config updated successfully", nil)
}

// --- SEEDER HANDLER ---

func (ctrl *AdminEconomyController) SeedConfigs(c *gin.Context) {
	if err := ctrl.svc.SeedEconomyConfig(); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal seeding: "+err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Economy configs seeded successfully", nil)
}

// --- PACKAGE HANDLERS ---

func (ctrl *AdminEconomyController) GetPackages(c *gin.Context) {
	res, err := ctrl.svc.GetKoinPackages()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengambil data paket")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", res)
}

func (ctrl *AdminEconomyController) CreatePackage(c *gin.Context) {
	var req struct {
		JumlahKoin     int    `json:"jumlah_koin" binding:"required"`
		DiscountPct    int    `json:"discount_pct"`
		AppleProductID string `json:"apple_product_id"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Input tidak valid")
		return
	}

	res, err := ctrl.svc.CreatePackage(req.JumlahKoin, req.DiscountPct, req.AppleProductID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusCreated, "Paket berhasil dibuat", res)
}

func (ctrl *AdminEconomyController) DeletePackage(c *gin.Context) {
	idStr := c.Param("id")
	id, err := strconv.Atoi(idStr)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID tidak valid")
		return
	}

	if err := ctrl.svc.DeletePackage(uint(id)); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menghapus paket")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Paket berhasil dihapus", nil)
}

func (ctrl *AdminEconomyController) UpdatePackage(c *gin.Context) {
	idStr := c.Param("id")
	id, err := strconv.Atoi(idStr)
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID tidak valid")
		return
	}

	var req struct {
		JumlahKoin     int    `json:"jumlah_koin" binding:"required"`
		DiscountPct    int    `json:"discount_pct"`
		AppleProductID string `json:"apple_product_id"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Input tidak valid")
		return
	}

	if err := ctrl.svc.UpdatePackage(uint(id), req.JumlahKoin, req.DiscountPct, req.AppleProductID); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Paket berhasil diupdate", nil)
}

func (ctrl *AdminEconomyController) UpdatePackageStatus(c *gin.Context) {
	id, err := strconv.Atoi(c.Param("id"))
	if err != nil || id <= 0 {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID tidak valid")
		return
	}

	var req struct {
		IsActive *bool `json:"is_active" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil || req.IsActive == nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Status paket tidak valid")
		return
	}

	if err := ctrl.svc.UpdatePackageStatus(uint(id), *req.IsActive); err != nil {
		if err == gorm.ErrRecordNotFound {
			utils.ErrorResponse(c, http.StatusNotFound, "Paket tidak ditemukan")
			return
		}
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengubah status paket")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Status paket berhasil diubah", nil)
}

// --- ADDON CATALOG HANDLERS ---

func (ctrl *AdminEconomyController) GetAddons(c *gin.Context) {
	res, err := ctrl.svc.GetAddons()
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengambil data addon")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", res)
}

func (ctrl *AdminEconomyController) CreateAddon(c *gin.Context) {
	var req model.Addon
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Input tidak valid")
		return
	}

	if err := ctrl.svc.CreateAddon(req); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menyimpan addon")
		return
	}

	utils.JSONResponse(c, http.StatusCreated, "Addon berhasil dibuat", nil)
}

func (ctrl *AdminEconomyController) UpdateAddon(c *gin.Context) {
	id := c.Param("id")
	var req model.Addon
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Input tidak valid")
		return
	}

	if err := ctrl.svc.UpdateAddon(id, req); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal update addon")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Addon updated successfully", nil)
}

func (ctrl *AdminEconomyController) DeleteAddon(c *gin.Context) {
	id := c.Param("id")
	if err := ctrl.svc.DeleteAddon(id); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menghapus addon")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Addon berhasil dihapus", nil)
}
