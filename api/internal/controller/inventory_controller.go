package controller

import (
	"piposmart/internal/model"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"github.com/gin-gonic/gin"
	"net/http"
	"strconv"
)

type InventoryController struct{ svc *service.InventoryService }

func NewInventoryController(s *service.InventoryService) *InventoryController {
	return &InventoryController{svc: s}
}
func inventoryOutlet(c *gin.Context) string { return c.MustGet("outlet_id").(string) }
func inventoryActor(c *gin.Context) (string, string) {
	return c.MustGet("actor_id").(string), c.MustGet("actor_type").(string)
}
func (ctrl *InventoryController) Overview(c *gin.Context) {
	data, err := ctrl.svc.Overview(inventoryOutlet(c), c.Query("q"), c.Query("status"))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil ringkasan inventory", data)
}
func (ctrl *InventoryController) ListItems(c *gin.Context) {
	data, err := ctrl.svc.ListItems(inventoryOutlet(c), c.Query("q"), c.Query("status"))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil barang inventory", data)
}
func (ctrl *InventoryController) ListArchivedItems(c *gin.Context) {
	data, err := ctrl.svc.ListArchivedItems(inventoryOutlet(c), c.Query("q"))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil barang yang diarsipkan", data)
}
func (ctrl *InventoryController) CreateItem(c *gin.Context) {
	var req model.InventoryItem
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Data barang tidak valid")
		return
	}
	req.OutletID = inventoryOutlet(c)
	actor, kind := inventoryActor(c)
	data, err := ctrl.svc.CreateItem(req, actor, kind)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 201, "Barang inventory berhasil ditambahkan", data)
}
func (ctrl *InventoryController) UpdateItem(c *gin.Context) {
	var req model.InventoryItem
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Data barang tidak valid")
		return
	}
	data, err := ctrl.svc.UpdateItem(inventoryOutlet(c), c.Param("id"), req)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Barang inventory berhasil diperbarui", data)
}
func (ctrl *InventoryController) DeleteItem(c *gin.Context) {
	if err := ctrl.svc.DeleteItem(inventoryOutlet(c), c.Param("id")); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Barang inventory berhasil diarsipkan", nil)
}
func (ctrl *InventoryController) RestoreItem(c *gin.Context) {
	if err := ctrl.svc.RestoreItem(inventoryOutlet(c), c.Param("id")); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Barang inventory berhasil dipulihkan", nil)
}
func (ctrl *InventoryController) PermanentlyDeleteItem(c *gin.Context) {
	if err := ctrl.svc.PermanentlyDeleteItem(inventoryOutlet(c), c.Param("id")); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Barang inventory berhasil dihapus permanen", nil)
}
func (ctrl *InventoryController) AdjustStock(c *gin.Context) {
	var req struct {
		Type     string  `json:"type" binding:"required"`
		Quantity float64 `json:"quantity" binding:"required"`
		Note     string  `json:"note"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Data penyesuaian tidak valid")
		return
	}
	actor, kind := inventoryActor(c)
	data, err := ctrl.svc.AdjustStock(inventoryOutlet(c), c.Param("id"), req.Type, req.Quantity, req.Note, actor, kind)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Stok berhasil diperbarui", data)
}
func (ctrl *InventoryController) BatchUpdateStock(c *gin.Context) {
	var req struct {
		Items []service.InventoryStockUpdateInput `json:"items" binding:"required,min=1"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Daftar perubahan stok tidak valid")
		return
	}
	actor, kind := inventoryActor(c)
	data, err := ctrl.svc.BatchUpdateStock(inventoryOutlet(c), req.Items, actor, kind)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Stok berhasil diperbarui", data)
}
func (ctrl *InventoryController) ReconcileStock(c *gin.Context) {
	var req struct {
		DefaultReason string                                  `json:"default_reason"`
		Items         []service.InventoryStockAdjustmentInput `json:"items" binding:"required,min=1"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Daftar stok fisik tidak valid")
		return
	}
	actor, kind := inventoryActor(c)
	data, err := ctrl.svc.ReconcileStock(inventoryOutlet(c), req.DefaultReason, req.Items, actor, kind)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Sesuaikan Stok berhasil disimpan", data)
}
func (ctrl *InventoryController) ListAdjustmentSessions(c *gin.Context) {
	data, err := ctrl.svc.ListAdjustmentSessions(inventoryOutlet(c))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil riwayat penyesuaian stok", data)
}
func (ctrl *InventoryController) ListMovements(c *gin.Context) {
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "30"))
	data, err := ctrl.svc.ListMovements(inventoryOutlet(c), c.Param("id"), limit)
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil riwayat stok", data)
}
func (ctrl *InventoryController) ListAllMovements(c *gin.Context) {
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "300"))
	data, err := ctrl.svc.ListAllMovements(
		inventoryOutlet(c), c.Query("type"), c.Query("start_date"), c.Query("end_date"), limit,
	)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil riwayat inventory", data)
}
func (ctrl *InventoryController) Analytics(c *gin.Context) {
	data, err := ctrl.svc.Analytics(
		inventoryOutlet(c), c.Query("start_date"), c.Query("end_date"),
	)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil analitik inventory", data)
}
func (ctrl *InventoryController) ListCategories(c *gin.Context) {
	data, err := ctrl.svc.ListCategories(inventoryOutlet(c))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil kategori inventory", data)
}
func (ctrl *InventoryController) CreateCategory(c *gin.Context) {
	var req struct {
		Name    string `json:"name" binding:"required"`
		IconKey string `json:"icon_key"`
	}
	if c.ShouldBindJSON(&req) != nil {
		utils.ErrorResponse(c, 400, "Nama kategori wajib diisi")
		return
	}
	data, err := ctrl.svc.CreateCategory(inventoryOutlet(c), req.Name, req.IconKey)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 201, "Kategori berhasil ditambahkan", data)
}
func (ctrl *InventoryController) UpdateCategory(c *gin.Context) {
	var req struct {
		Name    string `json:"name" binding:"required"`
		IconKey string `json:"icon_key"`
	}
	if c.ShouldBindJSON(&req) != nil {
		utils.ErrorResponse(c, 400, "Nama kategori wajib diisi")
		return
	}
	if err := ctrl.svc.UpdateCategory(inventoryOutlet(c), c.Param("id"), req.Name, req.IconKey); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Kategori berhasil diperbarui", nil)
}
func (ctrl *InventoryController) DeleteCategory(c *gin.Context) {
	if err := ctrl.svc.DeleteCategory(inventoryOutlet(c), c.Param("id")); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Kategori berhasil dihapus", nil)
}
func (ctrl *InventoryController) GetSetting(c *gin.Context) {
	data, err := ctrl.svc.GetSetting(inventoryOutlet(c))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil pengaturan inventory", data)
}
func (ctrl *InventoryController) SaveSetting(c *gin.Context) {
	var req model.InventorySetting
	if c.ShouldBindJSON(&req) != nil {
		utils.ErrorResponse(c, 400, "Data pengaturan tidak valid")
		return
	}
	req.OutletID = inventoryOutlet(c)
	if err := ctrl.svc.SaveSetting(req); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Pengaturan inventory berhasil disimpan", nil)
}

func (ctrl *InventoryController) ListUnits(c *gin.Context) {
	data, err := ctrl.svc.ListUnits(inventoryOutlet(c))
	if err != nil {
		utils.ErrorResponse(c, 500, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Berhasil mengambil satuan inventory", data)
}

func (ctrl *InventoryController) CreateUnit(c *gin.Context) {
	var req struct {
		Name string `json:"name" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "nama satuan wajib diisi")
		return
	}
	data, err := ctrl.svc.CreateUnit(inventoryOutlet(c), req.Name)
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 201, "Satuan ditambahkan", data)
}

func (ctrl *InventoryController) UpdateUnit(c *gin.Context) {
	var req struct {
		Name string `json:"name" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "nama satuan wajib diisi")
		return
	}
	if err := ctrl.svc.UpdateUnit(inventoryOutlet(c), c.Param("id"), req.Name); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Satuan diperbarui", nil)
}

func (ctrl *InventoryController) DeleteUnit(c *gin.Context) {
	if err := ctrl.svc.DeleteUnit(inventoryOutlet(c), c.Param("id")); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Satuan dihapus", nil)
}

func (ctrl *InventoryController) UploadItemPhoto(c *gin.Context) {
	outletID := inventoryOutlet(c)
	file, err := c.FormFile("foto")
	if err != nil {
		utils.ErrorResponse(c, 400, "Foto wajib diunggah")
		return
	}
	url, err := utils.SaveCompressedImage(file, utils.ImageUploadOptions{
		SubFolder: "inventory/" + outletID,
		Prefix:    "item",
		MaxWidth:  1000,
		Quality:   75,
	})
	if err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	if err := ctrl.svc.SetItemPhoto(outletID, c.Param("id"), url); err != nil {
		utils.ErrorResponse(c, 400, err.Error())
		return
	}
	utils.JSONResponse(c, 200, "Foto barang diperbarui", gin.H{"photo": url})
}
