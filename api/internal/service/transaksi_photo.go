package service

import "fmt"

// photoColumn memetakan jenis foto cucian ke kolom ac_transaksi.
func photoColumn(kind string) (string, error) {
	switch kind {
	case "sebelum":
		return "tr_foto_sebelum", nil
	case "sesudah":
		return "tr_foto_sesudah", nil
	}
	return "", fmt.Errorf("jenis foto harus sebelum atau sesudah")
}

// SetPhoto menyimpan (url) atau menghapus (url kosong) foto cucian.
func (s *TransaksiService) SetPhoto(id, outletID, kind, url, actorID, actorType string) error {
	col, err := photoColumn(kind)
	if err != nil {
		return err
	}
	var value interface{}
	if url != "" {
		value = url
	}
	res := s.db.Table("ac_transaksi").
		Where("tr_id = ? AND tr_outlet = ?", id, outletID).
		Updates(map[string]interface{}{
			col:                  value,
			"tr_userupdate":      actorID,
			"tr_userupdate_type": actorType,
		})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return fmt.Errorf("transaksi tidak ditemukan")
	}
	return nil
}

// TransactionExists memastikan transaksi milik outlet sebelum upload.
func (s *TransaksiService) TransactionExists(id, outletID string) bool {
	var n int64
	s.db.Table("ac_transaksi").Where("tr_id = ? AND tr_outlet = ?", id, outletID).Count(&n)
	return n > 0
}
