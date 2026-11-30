package admin

import (
	"piposmart/internal/utils"
	"errors"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func transactionDeletionError(c *gin.Context, err error) {
	status := 409
	message := err.Error()
	if errors.Is(err, gorm.ErrRecordNotFound) {
		status = 404
		message = "Transaksi atau backup tidak ditemukan untuk outlet ini"
	}
	utils.ErrorResponse(c, status, message)
}

func (ctrl *AdminTransactionController) PreviewDeletion(c *gin.Context) {
	invoice := c.Query("invoice")
	if invoice == "" || len(invoice) > 60 {
		utils.ErrorResponse(c, 400, "Invoice tidak valid")
		return
	}
	row, err := ctrl.svc.PreviewDeletion(c.Param("id"), invoice)
	if err != nil {
		transactionDeletionError(c, err)
		return
	}
	utils.JSONResponse(c, 200, "Pratinjau penghapusan", row)
}

func (ctrl *AdminTransactionController) DeleteTransaction(c *gin.Context) {
	var in struct {
		Invoice      string `json:"invoice" binding:"required,max=60"`
		Confirmation string `json:"confirmation" binding:"required,max=60"`
		Fingerprint  string `json:"fingerprint" binding:"required,len=64"`
		Reason       string `json:"reason" binding:"required,max=500"`
	}
	if c.ShouldBindJSON(&in) != nil || in.Invoice != in.Confirmation {
		utils.ErrorResponse(c, 400, "Ketik ulang invoice dan isi alasan penghapusan")
		return
	}
	row, err := ctrl.svc.DeleteTransaction(c.Param("id"), in.Invoice, in.Reason, in.Fingerprint, c.GetString("actor_id"))
	if err != nil {
		transactionDeletionError(c, err)
		return
	}
	utils.JSONResponse(c, 200, "Transaksi dihapus dan backup tersimpan", row)
}

func (ctrl *AdminTransactionController) DeletionHistory(c *gin.Context) {
	outlet := c.Param("id")
	if outlet == "" {
		outlet = c.Query("outlet")
	}
	rows, err := ctrl.svc.DeletionHistory(outlet)
	if err != nil {
		utils.ErrorResponse(c, 500, "Gagal memuat riwayat penghapusan")
		return
	}
	utils.JSONResponse(c, 200, "Riwayat penghapusan transaksi", rows)
}

func (ctrl *AdminTransactionController) RestoreTransaction(c *gin.Context) {
	var in struct {
		Reason string `json:"reason" binding:"required,max=500"`
	}
	if c.ShouldBindJSON(&in) != nil {
		utils.ErrorResponse(c, 400, "Isi alasan pemulihan")
		return
	}
	row, err := ctrl.svc.RestoreTransaction(c.Param("id"), c.Param("deletion_id"), in.Reason, c.GetString("actor_id"))
	if err != nil {
		transactionDeletionError(c, err)
		return
	}
	utils.JSONResponse(c, 200, "Transaksi dipulihkan", row)
}
