package service

import "piposmart/internal/model"

// TransaksiDeletionItem: satu transaksi yang dihapus, untuk ditampilkan ke owner.
// Snapshot (isi lengkap) tidak ikut dikirim.
type TransaksiDeletionItem struct {
	ID            string  `json:"id"`
	Invoice       string  `json:"invoice"`
	CustomerName  string  `json:"customer_name"`
	Total         float64 `json:"total"`
	Paid          float64 `json:"paid"`
	OrderStatus   string  `json:"order_status"`
	PaymentStatus string  `json:"payment_status"`
	Reason        string  `json:"reason"`
	DeletedBy     string  `json:"deleted_by"`
	CreatedAt     string  `json:"created_at"`
}

// ListDeletedTransaksi mengembalikan riwayat penghapusan transaksi satu outlet.
func (s *TransaksiService) ListDeletedTransaksi(outletID string) ([]TransaksiDeletionItem, error) {
	var rows []model.TransactionDeletion
	if err := s.db.Omit("Snapshot").
		Where("outlet_id = ?", outletID).
		Order("created_at DESC").
		Limit(100).
		Find(&rows).Error; err != nil {
		return nil, err
	}
	items := make([]TransaksiDeletionItem, 0, len(rows))
	for _, r := range rows {
		items = append(items, TransaksiDeletionItem{
			ID: r.ID, Invoice: r.Invoice, CustomerName: r.CustomerName,
			Total: r.Total, Paid: r.Paid, OrderStatus: r.OrderStatus,
			PaymentStatus: r.PaymentStatus, Reason: r.Reason, DeletedBy: r.DeletedBy,
			CreatedAt: r.CreatedAt.Format("2006-01-02T15:04:05Z07:00"),
		})
	}
	return items, nil
}
