package service

import (
	"time"
)

// RevenueChannel: uang masuk dari satu jalur pembayaran.
type RevenueChannel struct {
	Channel    string `json:"channel"`
	Label      string `json:"label"`
	Count      int64  `json:"count"`
	Amount     int64  `json:"amount"`
	Membership int64  `json:"membership"`
	Topup      int64  `json:"topup"`
	// Estimated: nominal dihitung dari harga produk, bukan uang yang tercatat
	// (pembelian membership App Store; harga Apple bisa berbeda).
	Estimated bool `json:"estimated"`
}

// RevenueReport merangkum pendapatan membership & top up dalam satu periode.
type RevenueReport struct {
	Start    string           `json:"start"`
	End      string           `json:"end"`
	Channels []RevenueChannel `json:"channels"`
	// CashTotal: uang masuk tercatat (Duitku + transfer + top up App Store).
	CashTotal int64 `json:"cash_total"`
	// EstimatedAppStore: estimasi membership App Store (tidak masuk CashTotal).
	EstimatedAppStore int64 `json:"estimated_app_store"`
	// WalletSpent: membership yang dibayar dari saldo (bukan uang baru).
	WalletSpentCount int64 `json:"wallet_spent_count"`
	WalletSpent      int64 `json:"wallet_spent"`
	// Refunds: saldo yang ditarik karena refund App Store.
	Refunds int64 `json:"refunds"`
	// WalletOutstanding: total saldo owner saat ini (kewajiban layanan).
	WalletOutstanding int64 `json:"wallet_outstanding"`
}

// AdminRevenueReport menghitung laporan untuk [start, end] (tanggal lokal,
// inklusif). start/end kosong = semua waktu.
func (s *SubscriptionService) AdminRevenueReport(start, end string) (RevenueReport, error) {
	rep := RevenueReport{Start: start, End: end}
	from, to := time.Time{}, time.Date(9999, 1, 1, 0, 0, 0, 0, time.Local)
	if t, err := time.ParseInLocation("2006-01-02", start, time.Local); err == nil {
		from = t
	}
	if t, err := time.ParseInLocation("2006-01-02", end, time.Local); err == nil {
		to = t.AddDate(0, 0, 1)
	}

	type orderAgg struct {
		Method string
		Kind   string
		Cnt    int64
		Total  int64
	}
	var orders []orderAgg
	if err := s.db.Table("pp_payment_orders").
		Select("po_method AS method, po_kind AS kind, COUNT(*) AS cnt, COALESCE(SUM(po_amount),0) AS total").
		Where("po_status = ? AND po_paid_at >= ? AND po_paid_at < ?", "PAID", from, to).
		Group("po_method, po_kind").Scan(&orders).Error; err != nil {
		return rep, err
	}
	channels := map[string]*RevenueChannel{
		"DUITKU":    {Channel: "DUITKU", Label: "Duitku (QRIS, VA, e-wallet)"},
		"MANUAL":    {Channel: "MANUAL", Label: "Transfer bank manual"},
		"APP_STORE": {Channel: "APP_STORE", Label: "App Store"},
	}
	for _, o := range orders {
		ch, ok := channels[o.Method]
		if !ok {
			continue
		}
		ch.Count += o.Cnt
		ch.Amount += o.Total
		if o.Kind == "TOPUP" {
			ch.Topup += o.Total
		} else {
			ch.Membership += o.Total
		}
	}

	// Top up lewat App Store: nominal saldo yang dikreditkan (tanpa bonus).
	var iap struct {
		Cnt   int64
		Total int64
	}
	if err := s.db.Table("pp_wallet_entries").
		Select("COUNT(*) AS cnt, COALESCE(SUM(we_amount),0) AS total").
		Where("we_type = ? AND we_ref LIKE ? AND we_created >= ? AND we_created < ?", "TOPUP", "IAP-%", from, to).
		Scan(&iap).Error; err != nil {
		return rep, err
	}
	as := channels["APP_STORE"]
	as.Count += iap.Cnt
	as.Amount += iap.Total
	as.Topup += iap.Total

	// Membership App Store: estimasi dari harga produk.
	var est struct {
		Cnt   int64
		Total int64
	}
	if err := s.db.Table("pp_subscription_purchases AS sp").
		Joins("LEFT JOIN pp_plan_products AS pp ON pp.pp_product_id = sp.sp_product_id").
		Select("COUNT(*) AS cnt, COALESCE(SUM(pp.pp_price_idr),0) AS total").
		Where("LOWER(sp.sp_store) LIKE ? AND UPPER(sp.sp_store) NOT LIKE ? AND sp.sp_purchased_at >= ? AND sp.sp_purchased_at < ?",
			"app_store%", "%SANDBOX%", from, to).
		Scan(&est).Error; err != nil {
		return rep, err
	}
	rep.EstimatedAppStore = est.Total
	if est.Cnt > 0 {
		as.Count += est.Cnt
		as.Membership += est.Total
		as.Estimated = true
	}

	for _, key := range []string{"DUITKU", "MANUAL", "APP_STORE"} {
		ch := channels[key]
		rep.Channels = append(rep.Channels, *ch)
		rep.CashTotal += ch.Amount
	}

	var spent struct {
		Cnt   int64
		Total int64
	}
	if err := s.db.Table("pp_wallet_entries").
		Select("COUNT(*) AS cnt, COALESCE(-SUM(we_amount),0) AS total").
		Where("we_type = ? AND we_created >= ? AND we_created < ?", "PURCHASE", from, to).
		Scan(&spent).Error; err != nil {
		return rep, err
	}
	rep.WalletSpentCount, rep.WalletSpent = spent.Cnt, spent.Total

	if err := s.db.Table("pp_wallet_entries").
		Select("COALESCE(-SUM(we_amount),0)").
		Where("we_type = ? AND we_created >= ? AND we_created < ?", "REFUND", from, to).
		Scan(&rep.Refunds).Error; err != nil {
		return rep, err
	}
	if err := s.db.Table("pp_wallets").Select("COALESCE(SUM(wl_balance),0)").
		Scan(&rep.WalletOutstanding).Error; err != nil {
		return rep, err
	}
	return rep, nil
}
