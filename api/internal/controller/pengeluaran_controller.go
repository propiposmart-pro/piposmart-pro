package controller

import (
	"encoding/json"
	"fmt"
	"net/http"
	"piposmart/internal/database"
	"piposmart/internal/model"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/datatypes"
)

type PengeluaranController struct {
	svc *service.PengeluaranService
}

func NewPengeluaranController(s *service.PengeluaranService) *PengeluaranController {
	return &PengeluaranController{svc: s}
}

func (ctrl *PengeluaranController) Create(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	form, err := c.MultipartForm()
	if err != nil {
		utils.ErrorResponse(c, 400, "Format data harus multipart/form-data")
		return
	}

	kategoriID := c.PostForm("kategori_id")
	totalStr := c.PostForm("total")
	keterangan := c.PostForm("keterangan")
	tanggalStr := c.PostForm("tanggal")

	judul := strings.TrimSpace(c.PostForm("judul"))
	if keterangan == "" {
		keterangan = judul
	}
	if kategoriID == "" || totalStr == "" || (keterangan == "" && judul == "") {
		utils.ErrorResponse(c, 400, "Kategori, nama pengeluaran, dan biaya wajib diisi")
		return
	}

	total := utils.ToFloat64(totalStr)
	tgl, ok := parseExpenseDate(tanggalStr)
	if !ok {
		tgl = time.Now()
	}

	// LOGIKA FOTO OPSIONAL & MAXIMAL 1
	var buktiPaths []string
	files := form.File["bukti"]
	if len(files) > 0 {
		file := files[0] // Hanya ambil file pertama
		path, err := utils.SaveUploadedFile(file, "pengeluaran")
		if err != nil {
			utils.ErrorResponse(c, 500, "Gagal upload file: "+err.Error())
			return
		}
		buktiPaths = append(buktiPaths, path)
	}

	buktiJSON, _ := json.Marshal(buktiPaths)

	p, err := ctrl.svc.Create(model.Pengeluaran{
		OutletID:       outletID.(string),
		KategoriID:     kategoriID,
		Total:          total,
		Keterangan:     keterangan,
		Judul:          judul,
		MetodeBayar:    strings.TrimSpace(c.PostForm("metode_bayar")),
		Kuantitas:      utils.ToFloat64(c.PostForm("kuantitas")),
		Satuan:         strings.TrimSpace(c.PostForm("satuan")),
		Tanggal:        tgl,
		Bukti:          datatypes.JSON(buktiJSON),
		UserUpdate:     actorID,
		UserUpdateType: actorType,
	})

	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	invalidateExpenseCaches(outletID.(string))
	utils.JSONResponse(c, http.StatusCreated, "Pengeluaran berhasil dicatat", p)
}

func (ctrl *PengeluaranController) Update(c *gin.Context) {
	id := c.Param("id")
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var existing model.Pengeluaran
	if err := ctrl.svc.DB().Where("pg_id = ? AND pg_outlet = ?", id, outletID).First(&existing).Error; err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, "data pengeluaran tidak ditemukan")
		return
	}
	if strings.ToLower(strings.TrimSpace(existing.SourceType)) == "payroll" {
		utils.ErrorResponse(
			c,
			http.StatusForbidden,
			"Pengeluaran dari Penggajian hanya bisa diubah dari menu Penggajian",
		)
		return
	}

	form, _ := c.MultipartForm()

	var bJSON datatypes.JSON
	if form != nil {
		files := form.File["bukti"]
		if len(files) > 0 {
			path, err := utils.SaveUploadedFile(files[0], "pengeluaran")
			if err != nil {
				utils.ErrorResponse(c, http.StatusBadRequest, "Gagal upload file: "+err.Error())
				return
			}
			encoded, _ := json.Marshal([]string{path})
			bJSON = datatypes.JSON(encoded)
		}
	}
	if len(bJSON) == 0 {
		bJSON = existing.Bukti
	}

	total := utils.ToFloat64(c.PostForm("total"))
	tgl, ok := parseExpenseDate(c.PostForm("tanggal"))
	if !ok {
		tgl = existing.Tanggal
	}

	p, err := ctrl.svc.Update(id, model.Pengeluaran{
		OutletID:       outletID.(string),
		KategoriID:     c.PostForm("kategori_id"),
		Total:          total,
		Keterangan:     c.PostForm("keterangan"),
		Judul:          strings.TrimSpace(c.PostForm("judul")),
		MetodeBayar:    strings.TrimSpace(c.PostForm("metode_bayar")),
		Kuantitas:      utils.ToFloat64(c.PostForm("kuantitas")),
		Satuan:         strings.TrimSpace(c.PostForm("satuan")),
		Tanggal:        tgl,
		Bukti:          bJSON,
		UserUpdate:     actorID,
		UserUpdateType: actorType, // Ditambahkan agar Service bisa memproses COALESCE dengan benar
	})

	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	invalidateExpenseCaches(outletID.(string))
	utils.JSONResponse(c, 200, "Pengeluaran berhasil diperbarui", p)
}

func (ctrl *PengeluaranController) List(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")

	// Mendapatkan daftar pengeluaran yang sudah berisi UserUpdateNama & KategoriNama
	results, err := ctrl.svc.List(outletID.(string), c.Query("start"), c.Query("end"))

	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal memuat daftar pengeluaran: "+err.Error())
		return
	}

	utils.JSONResponse(c, 200, "Daftar pengeluaran", results)
}

func (ctrl *PengeluaranController) Detail(c *gin.Context) {
	outletID := c.GetString("outlet_id")
	result, err := ctrl.svc.GetByID(c.Param("id"), outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Detail pengeluaran", result)
}

func (ctrl *PengeluaranController) Delete(c *gin.Context) {
	id := c.Param("id")
	outletID, _ := c.Get("outlet_id")

	var existing model.Pengeluaran
	if err := ctrl.svc.DB().Where("pg_id = ? AND pg_outlet = ?", id, outletID).First(&existing).Error; err != nil {
		utils.ErrorResponse(c, http.StatusNotFound, "data tidak ditemukan")
		return
	}
	if strings.ToLower(strings.TrimSpace(existing.SourceType)) == "payroll" {
		utils.ErrorResponse(
			c,
			http.StatusForbidden,
			"Pengeluaran dari Penggajian tidak bisa dihapus dari menu Pengeluaran",
		)
		return
	}

	if err := ctrl.svc.Delete(id, outletID.(string)); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	invalidateExpenseCaches(outletID.(string))
	utils.JSONResponse(c, 200, "Pengeluaran berhasil dihapus", nil)
}

// parseExpenseDate menerima "yyyy-MM-dd" atau "yyyy-MM-dd HH:mm" (WIB).
func parseExpenseDate(raw string) (time.Time, bool) {
	raw = strings.TrimSpace(raw)
	loc, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		loc = time.FixedZone("WIB", 7*3600)
	}
	for _, layout := range []string{"2006-01-02 15:04", "2006-01-02T15:04", "2006-01-02"} {
		if t, err := time.ParseInLocation(layout, raw, loc); err == nil {
			return t, true
		}
	}
	return time.Time{}, false
}

// invalidateExpenseCaches menghapus cache yang memuat pengeluaran, supaya
// beranda (Ringkasan Hari Ini) dan Ringkasan Penjualan langsung ikut berubah
// tanpa menunggu TTL 5 menit.
func invalidateExpenseCaches(outletID string) {
	database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outletID))
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s", outletID))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID))
	database.ClearCacheByPattern("report:*")
}
