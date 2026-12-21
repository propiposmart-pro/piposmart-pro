package service

import (
	"fmt"
	"log"
	"strings"

	"piposmart/internal/thirdparty/fonnte"

	"gorm.io/gorm"
)

// sendSelesaiThanksAsync mengirim WhatsApp ucapan terima kasih ke pelanggan
// setelah pesanan berstatus Selesai. Dilewati bila pelanggan belum punya nomor HP.
func sendSelesaiThanksAsync(db *gorm.DB, outletID, pelangganID, trxID string) {
	go func() {
		var row struct {
			Nama     string
			NoHP     string
			OutletNm string
		}
		err := db.Raw(`
			SELECT COALESCE(p.pl_nama, '') AS nama,
				COALESCE(p.pl_nohp, '') AS no_hp,
				COALESCE(o.ot_nama, '') AS outlet_nm
			FROM ac_pelanggan p
			LEFT JOIN ac_outlet o ON o.ot_id = p.pl_outlet
			WHERE p.pl_id = ? AND p.pl_outlet = ?
			LIMIT 1`, pelangganID, outletID).Scan(&row).Error
		if err != nil {
			log.Printf("selesai notify: gagal baca pelanggan %s: %v", pelangganID, err)
			return
		}
		target := strings.TrimSpace(row.NoHP)
		if target == "" {
			return
		}
		nama := strings.TrimSpace(row.Nama)
		if nama == "" {
			nama = "Pelanggan"
		}
		outlet := strings.TrimSpace(row.OutletNm)
		if outlet == "" {
			outlet = "kami"
		}
		msg := fmt.Sprintf(
			"Halo %s, pesanan Anda *%s* sudah selesai dan siap diambil.\n\nTerima kasih sudah mempercayakan cucian Anda kepada %s. Sampai jumpa lagi! 🙏",
			nama, trxID, outlet,
		)
		if _, err := fonnte.SendWhatsApp(target, msg); err != nil {
			log.Printf("selesai notify: gagal kirim WhatsApp trx %s: %v", trxID, err)
		}
	}()
}
