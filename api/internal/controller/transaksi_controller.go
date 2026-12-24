package controller

import (
	"errors"
	"fmt"
	"net/http"
	"piposmart/internal/database"
	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strconv"
	"strings"

	"github.com/gin-gonic/gin"
)

type TransaksiController struct {
	svc     *service.TransaksiService
	notaSvc *service.NotaService
}

func NewTransaksiController(s *service.TransaksiService, n *service.NotaService) *TransaksiController {
	return &TransaksiController{
		svc:     s,
		notaSvc: n,
	}
}

func (ctrl *TransaksiController) Create(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var req struct {
		PelangganID            string  `json:"pelanggan_id" binding:"required"`
		ParfumID               *string `json:"parfum_id"`
		RakID                  *string `json:"rak_id"`
		DiskonID               *string `json:"diskon_id"`
		MetodePembayaranID     string  `json:"metode_pembayaran_id"`
		MetodePembayaranSisaID string  `json:"metode_pembayaran_sisa_id"`
		StatusPembayaran       string  `json:"status_pembayaran"`
		DPAmount               float64 `json:"dp_amount"`
		RoundingMode           string  `json:"rounding_mode"` // "none", "ceil", "floor", "round"
		Catatan                string  `json:"catatan"`
		JemputAlamat           string  `json:"jemput_alamat"`
		JemputBiaya            float64 `json:"jemput_biaya"`
		AntarAlamat            string  `json:"antar_alamat"`
		AntarBiaya             float64 `json:"antar_biaya"`
		Details                []struct {
			ProductID string  `json:"product_id" binding:"required"`
			Qty       float64 `json:"qty" binding:"required"`
		} `json:"details" binding:"required"`
		Items []struct {
			ItemID      string `json:"item_id" binding:"required"`
			ServiceName string `json:"service_name"`
			Qty         int    `json:"qty" binding:"required"`
			Keterangan  string `json:"keterangan"`
		} `json:"items"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Input tidak valid: "+err.Error())
		return
	}

	if req.StatusPembayaran == "Lunas" && req.MetodePembayaranID == "" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Transaksi Lunas wajib memilih metode pembayaran")
		return
	}

	trx := model.Transaksi{
		OutletID:         outletID.(string),
		PelangganID:      req.PelangganID,
		ParfumID:         req.ParfumID,
		RakID:            emptyIDToNil(req.RakID),
		DiskonID:         req.DiskonID,
		StatusPembayaran: req.StatusPembayaran,
		Catatan:          &req.Catatan,
		UserUpdate:       &actorID,
		UserUpdateType:   &actorType,
	}

	if req.JemputAlamat != "" {
		trx.JemputAlamat = &req.JemputAlamat
		trx.JemputBiaya = &req.JemputBiaya
	}
	if req.AntarAlamat != "" {
		trx.AntarAlamat = &req.AntarAlamat
		trx.AntarBiaya = &req.AntarBiaya
	}

	var details []model.DetailTransaksi
	for _, d := range req.Details {
		details = append(details, model.DetailTransaksi{ProductID: d.ProductID, Qty: d.Qty})
	}

	var items []model.ItemTransaksi
	for _, it := range req.Items {
		items = append(items, model.ItemTransaksi{
			ItemID:         it.ItemID,
			ServiceName:    it.ServiceName,
			Qty:            it.Qty,
			Keterangan:     &it.Keterangan,
			UserUpdate:     actorID,
			UserUpdateType: actorType,
		})
	}

	// Mengirim RoundingMode ke Service untuk kalkulasi final
	result, err := ctrl.svc.Create(trx, details, items, req.DPAmount, req.MetodePembayaranID, req.MetodePembayaranSisaID, req.RoundingMode)
	if err != nil {
		if errors.Is(err, service.ErrDailyTxLimit) {
			c.AbortWithStatusJSON(http.StatusForbidden, gin.H{
				"status":  false,
				"code":    "DAILY_TX_LIMIT",
				"message": "Batas 3 transaksi per hari tercapai karena masa langganan sudah habis. Perpanjang paket untuk transaksi tanpa batas.",
			})
			return
		}
		status := http.StatusInternalServerError
		msg := "Gagal proses transaksi: " + err.Error()
		if strings.Contains(strings.ToLower(err.Error()), "trial outlet sudah habis") ||
			strings.Contains(strings.ToLower(err.Error()), "outlet tidak ditemukan") {
			status = http.StatusBadRequest
		}
		utils.ErrorResponse(c, status, msg)
		return
	}

	notaConfig, _ := ctrl.notaSvc.GetSetting(outletID.(string))

	// Invalidate Cache (Aggressive Pattern Clearing)
	database.ClearCacheByPattern(fmt.Sprintf("status:counts:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:aggregated:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:list:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")

	database.InvalidateCache(
		fmt.Sprintf("summary:dashboard:%s", outletID.(string)),
	)
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s", outletID.(string)))
	// Refresh daftar pelanggan agar "last_transaction_at" (fitur pelanggan
	// terakhir dilayani) langsung ikut terbarui.
	database.InvalidateCache(fmt.Sprintf("pelanggan:list:v2:%s", outletID.(string)))
	// Refresh ranking layanan tersering (fitur "Tambah Cepat").
	database.InvalidateCache(fmt.Sprintf("layanan:popular:%s", outletID.(string)))

	utils.JSONResponse(c, http.StatusCreated, "Transaksi Berhasil", gin.H{
		"transaction": result,
		"nota_config": notaConfig,
	})
}

func (ctrl *TransaksiController) GetAll(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	limit, _ := strconv.Atoi(c.Query("limit"))
	offset, _ := strconv.Atoi(c.Query("offset"))
	res, err := ctrl.svc.GetAll(outletID.(string), limit, offset)
	if err != nil {
		utils.ErrorResponse(c, 404, "Transaksi tidak ditemukan")
		return
	}
	utils.JSONResponse(c, 200, "Success", res)
}

func (ctrl *TransaksiController) GetByID(c *gin.Context) {
	id := c.Query("id")
	outletID, _ := c.Get("outlet_id")
	res, err := ctrl.svc.GetByID(id, outletID.(string))
	if err != nil {
		utils.ErrorResponse(c, 404, "Transaksi tidak ditemukan")
		return
	}
	utils.JSONResponse(c, 200, "Success", res)
}
func (ctrl *TransaksiController) UpdateStatus(c *gin.Context) {
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var req struct {
		IDs    []string `json:"ids" binding:"required"`
		Status string   `json:"status" binding:"required"`
		Alasan string   `json:"alasan"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}

	// Membatalkan pesanan wajib izin "Batal" (transaksi:delete), sama seperti
	// jalur status. Tanpa pengecekan ini karyawan bisa lolos lewat endpoint ini.
	if strings.EqualFold(strings.TrimSpace(req.Status), "Batal") &&
		!middleware.ActorCan(c, "transaksi", "delete") {
		utils.ErrorResponse(c, http.StatusForbidden, "Anda tidak memiliki izin untuk membatalkan pesanan")
		return
	}

	scopeOutletID := c.MustGet("outlet_id").(string)
	if err := ctrl.svc.UpdateStatus(req.IDs, scopeOutletID, req.Status, actorID, actorType, req.Alasan); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	// Invalidate Cache
	outletID, _ := c.Get("outlet_id")
	database.ClearCacheByPattern(fmt.Sprintf("status:counts:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:aggregated:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:list:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")

	database.InvalidateCache(
		fmt.Sprintf("summary:dashboard:%s", outletID.(string)),
	)
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s", outletID.(string)))

	utils.JSONResponse(c, http.StatusOK, "Status berhasil diperbarui", nil)
}
func (ctrl *TransaksiController) ProcessPayment(c *gin.Context) {
	trxID := c.Query("id")

	var req struct {
		Amount   float64 `json:"amount" binding:"required"`
		MethodID string  `json:"method_id" binding:"required"`

		JemputAlamat *string  `json:"jemput_alamat"`
		JemputBiaya  *float64 `json:"jemput_biaya"`

		AntarAlamat *string  `json:"antar_alamat"`
		AntarBiaya  *float64 `json:"antar_biaya"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, 400, "Data tidak lengkap")
		return
	}

	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	scopeOutletID := c.MustGet("outlet_id").(string)
	if err := ctrl.svc.ProcessPayment(
		trxID,
		scopeOutletID,
		req.Amount,
		req.MethodID,
		req.JemputAlamat,
		req.JemputBiaya,
		req.AntarAlamat,
		req.AntarBiaya,
		actorID,
		actorType,
	); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	outletID, _ := c.Get("outlet_id")

	database.ClearCacheByPattern(fmt.Sprintf("status:counts:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:aggregated:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:list:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")

	database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s", outletID.(string)))

	utils.JSONResponse(c, 200, "Pembayaran Berhasil", nil)
}

func (ctrl *TransaksiController) Update(c *gin.Context) {
	id := c.Query("id")
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var req struct {
		ParfumID     *string  `json:"parfum_id"`
		RakID        *string  `json:"rak_id"`
		DiskonID     *string  `json:"diskon_id"`
		Catatan      *string  `json:"catatan"`
		RoundingMode string   `json:"rounding_mode"` // Menambahkan support rounding_mode di update
		JemputAlamat *string  `json:"jemput_alamat"`
		JemputBiaya  *float64 `json:"jemput_biaya"`
		AntarAlamat  *string  `json:"antar_alamat"`
		AntarBiaya   *float64 `json:"antar_biaya"`
		Details      []struct {
			ProductID string  `json:"product_id"`
			Qty       float64 `json:"qty"`
		} `json:"details"`
		Items []struct {
			ItemID      string `json:"item_id"`
			ServiceName string `json:"service_name"`
			Qty         int    `json:"qty"`
			Keterangan  string `json:"keterangan"`
		} `json:"items"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data payload tidak valid")
		return
	}

	canUpdateDeliveryFee := actorType == "user"
	canUpdateDetail := actorType == "user" || actorType == "admin"
	if permData, exists := c.Get("role_permissions"); exists && permData != nil && actorType != "user" {
		var permString string
		switch v := permData.(type) {
		case string:
			permString = v
		case []byte:
			permString = string(v)
		}
		canUpdateDeliveryFee = canUpdateDeliveryFee || middleware.HasPermission(permString, "transaksi", "update_delivery_fee")
		canUpdateDetail = middleware.HasPermission(permString, "transaksi", "update_detail")
	}

	var details []model.DetailTransaksi
	for _, d := range req.Details {
		details = append(details, model.DetailTransaksi{ProductID: d.ProductID, Qty: d.Qty})
	}

	var items []model.ItemTransaksi
	for _, it := range req.Items {
		items = append(items, model.ItemTransaksi{
			ItemID:         it.ItemID,
			ServiceName:    it.ServiceName,
			Qty:            it.Qty,
			Keterangan:     &it.Keterangan,
			UserUpdate:     actorID,
			UserUpdateType: actorType,
		})
	}

	// Pastikan service Update lo juga siap menerima roundingMode jika diperlukan
	// Untuk sekarang kita teruskan field yang ada sesuai struktur model lo
	res, err := ctrl.svc.Update(id, model.Transaksi{
		OutletID:     outletID.(string),
		ParfumID:     req.ParfumID,
		RakID:        req.RakID,
		DiskonID:     req.DiskonID,
		Catatan:      req.Catatan,
		JemputAlamat: req.JemputAlamat,
		JemputBiaya:  req.JemputBiaya,
		AntarAlamat:  req.AntarAlamat,
		AntarBiaya:   req.AntarBiaya,
	}, details, items, actorID, actorType, canUpdateDeliveryFee, canUpdateDetail)

	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	// Invalidate Cache
	database.ClearCacheByPattern(fmt.Sprintf("status:counts:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:aggregated:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:list:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")

	database.InvalidateCache(
		fmt.Sprintf("summary:dashboard:%s", outletID.(string)),
	)
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s", outletID.(string)))

	utils.JSONResponse(c, http.StatusOK, "Nota berhasil diperbarui", res)
}

// NotaToken mengembalikan token nota publik yang ditandatangani untuk
// transaksi milik outlet pengguna.
func (ctrl *TransaksiController) NotaToken(c *gin.Context) {
	id := c.Query("id")
	outletID, _ := c.Get("outlet_id")
	if _, err := ctrl.svc.GetByID(id, outletID.(string)); err != nil {
		utils.ErrorResponse(c, 404, "Transaksi tidak ditemukan")
		return
	}
	// Rincian deposit ikut dikirim agar teks WhatsApp bisa menampilkannya.
	utils.JSONResponse(c, 200, "Success", gin.H{
		"token":   NotaTokenFor(id),
		"deposit": ctrl.svc.DepositUsageForNota(id),
	})
}

// UploadPhoto: foto cucian sebelum/sesudah dicuci (multipart: id, jenis, foto).
func (ctrl *TransaksiController) UploadPhoto(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	id := c.PostForm("id")
	kind := c.PostForm("jenis")
	if kind != "sebelum" && kind != "sesudah" {
		utils.ErrorResponse(c, http.StatusBadRequest, "Jenis foto harus sebelum atau sesudah")
		return
	}
	if id == "" || !ctrl.svc.TransactionExists(id, outletID) {
		utils.ErrorResponse(c, http.StatusNotFound, "Transaksi tidak ditemukan")
		return
	}
	file, err := c.FormFile("foto")
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Foto wajib diunggah")
		return
	}
	url, err := utils.SaveCompressedImage(file, utils.ImageUploadOptions{
		SubFolder: "transaksi/" + outletID,
		Prefix:    kind,
		MaxWidth:  1024,
		Quality:   70,
	})
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	if err := ctrl.svc.SetPhoto(id, outletID, kind, url, c.MustGet("actor_id").(string), c.MustGet("actor_type").(string)); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Foto berhasil diunggah", gin.H{"jenis": kind, "url": url})
}

// DeletePhoto: hapus foto cucian (query: id, jenis).
func (ctrl *TransaksiController) DeletePhoto(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	if err := ctrl.svc.SetPhoto(c.Query("id"), outletID, c.Query("jenis"), "", c.MustGet("actor_id").(string), c.MustGet("actor_type").(string)); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Foto berhasil dihapus", nil)
}

// emptyIDToNil mengubah ID kosong menjadi nil (artinya: tanpa rak).
func emptyIDToNil(id *string) *string {
	if id == nil || *id == "" {
		return nil
	}
	return id
}

// UpdateTanggal mengubah tanggal transaksi. Izin: transaksi:update_tanggal
// (default hanya owner; bisa diberikan lewat role).
func (ctrl *TransaksiController) UpdateTanggal(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var req struct {
		ID      string `json:"id" binding:"required"`
		Tanggal string `json:"tanggal" binding:"required"` // YYYY-MM-DD
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}

	if err := ctrl.svc.UpdateTanggal(req.ID, outletID.(string), req.Tanggal, actorID, actorType); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}

	// Semua laporan dan ekspor yang membaca tanggal transaksi ikut dibersihkan.
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern("pelanggan:*")
	database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outletID.(string)))
	utils.JSONResponse(c, http.StatusOK, "Tanggal transaksi diperbarui", nil)
}

// HapusPesanan menyembunyikan pesanan (izin transaksi:delete, default owner).
func (ctrl *TransaksiController) HapusPesanan(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	actorID := c.MustGet("actor_id").(string)
	actorType := c.MustGet("actor_type").(string)

	var req struct {
		ID     string `json:"id" binding:"required"`
		Alasan string `json:"alasan" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}
	if err := ctrl.svc.HapusPesanan(req.ID, outletID.(string), req.Alasan, actorID, actorType); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	database.ClearCacheByPattern(fmt.Sprintf("finance:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("status:*:%s:*", outletID.(string)))
	database.ClearCacheByPattern(fmt.Sprintf("summary:aggregated*:%s*", outletID.(string)))
	database.ClearCacheByPattern("report:*")
	database.ClearCacheByPattern("customer:report:*")
	database.ClearCacheByPattern("pelanggan:*")
	database.InvalidateCache(fmt.Sprintf("summary:dashboard:%s", outletID.(string)))
	utils.JSONResponse(c, http.StatusOK, "Pesanan dihapus", nil)
}

// ListDeletions: GET /transactions/deletions — riwayat transaksi yang dihapus (untuk owner).
func (ctrl *TransaksiController) ListDeletions(c *gin.Context) {
	outletID := c.MustGet("outlet_id").(string)
	items, err := ctrl.svc.ListDeletedTransaksi(outletID)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengambil riwayat penghapusan")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Success", items)
}
