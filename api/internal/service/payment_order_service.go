package service

import (
	"crypto/rand"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"strconv"
	"strings"
	"time"

	"piposmart/internal/config"
	"piposmart/internal/model"
	"piposmart/internal/notifier"
	"piposmart/internal/thirdparty/midtrans"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// Batas waktu order sebelum dianggap kedaluwarsa (bayar Midtrans / upload bukti).
const paymentOrderTTL = 24 * time.Hour

var (
	ErrPaymentOrderNotFound = errors.New("order pembayaran tidak ditemukan")
	ErrPaymentInvalidState  = errors.New("status order tidak memungkinkan aksi ini")
)

// sandboxPurchasesAllowed: pembelian sandbox store hanya diterima di luar
// produksi, kecuali diizinkan eksplisit (REVENUECAT_ALLOW_SANDBOX=true).
func sandboxPurchasesAllowed() bool {
	if v := strings.TrimSpace(config.GetEnv("REVENUECAT_ALLOW_SANDBOX", "")); v != "" {
		return strings.EqualFold(v, "true")
	}
	return !strings.EqualFold(strings.TrimSpace(config.GetEnv("ENV", "")), "production")
}

// BankAccount adalah rekening tujuan transfer manual (env MANUAL_TRANSFER_ACCOUNTS,
// JSON: [{"bank":"BCA","number":"123","name":"PT ..."}]).
type BankAccount struct {
	Bank   string `json:"bank"`
	Number string `json:"number"`
	Name   string `json:"name"`
}

// manualBankAccounts: rekening aktif untuk transfer manual, diatur dari admin-web.
func (s *SubscriptionService) manualBankAccounts() []BankAccount {
	var rows []model.PaymentBankAccount
	s.db.Where("pba_is_active = ?", true).Order("pba_sort ASC, pba_id ASC").Find(&rows)
	out := make([]BankAccount, 0, len(rows))
	for _, r := range rows {
		out = append(out, BankAccount{Bank: r.Bank, Number: r.Number, Name: r.Name})
	}
	return out
}

// ── Admin: kelola rekening transfer manual ──

type BankAccountInput struct {
	Bank      string `json:"bank"`
	Number    string `json:"number"`
	Name      string `json:"name"`
	IsActive  *bool  `json:"is_active"`
	SortOrder *int   `json:"sort_order"`
}

var ErrBankAccountNotFound = errors.New("rekening tidak ditemukan")

func (in BankAccountInput) clean() (BankAccountInput, error) {
	in.Bank = strings.TrimSpace(in.Bank)
	in.Number = strings.TrimSpace(in.Number)
	in.Name = strings.TrimSpace(in.Name)
	if in.Bank == "" || in.Number == "" || in.Name == "" {
		return in, errors.New("bank, nomor rekening, dan nama pemilik wajib diisi")
	}
	if len(in.Bank) > 50 || len(in.Number) > 50 || len(in.Name) > 100 {
		return in, errors.New("isian rekening terlalu panjang")
	}
	return in, nil
}

func (s *SubscriptionService) AdminListBankAccounts() ([]model.PaymentBankAccount, error) {
	var rows []model.PaymentBankAccount
	err := s.db.Order("pba_sort ASC, pba_id ASC").Find(&rows).Error
	return rows, err
}

func (s *SubscriptionService) AdminCreateBankAccount(in BankAccountInput) (*model.PaymentBankAccount, error) {
	in, err := in.clean()
	if err != nil {
		return nil, err
	}
	row := model.PaymentBankAccount{Bank: in.Bank, Number: in.Number, Name: in.Name, IsActive: true}
	if in.IsActive != nil {
		row.IsActive = *in.IsActive
	}
	if in.SortOrder != nil {
		row.SortOrder = *in.SortOrder
	}
	if err := s.db.Create(&row).Error; err != nil {
		return nil, err
	}
	return &row, nil
}

func (s *SubscriptionService) AdminUpdateBankAccount(id uint, in BankAccountInput) (*model.PaymentBankAccount, error) {
	var row model.PaymentBankAccount
	if err := s.db.First(&row, id).Error; err != nil {
		return nil, ErrBankAccountNotFound
	}
	in, err := in.clean()
	if err != nil {
		return nil, err
	}
	row.Bank, row.Number, row.Name = in.Bank, in.Number, in.Name
	if in.IsActive != nil {
		row.IsActive = *in.IsActive
	}
	if in.SortOrder != nil {
		row.SortOrder = *in.SortOrder
	}
	if err := s.db.Save(&row).Error; err != nil {
		return nil, err
	}
	return &row, nil
}

func (s *SubscriptionService) AdminDeleteBankAccount(id uint) error {
	res := s.db.Delete(&model.PaymentBankAccount{}, id)
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return ErrBankAccountNotFound
	}
	return nil
}

type PaymentOptions struct {
	MidtransEnabled    bool          `json:"midtrans_enabled"`
	MidtransProduction bool          `json:"midtrans_production"`
	ManualEnabled      bool          `json:"manual_enabled"`
	BankAccounts       []BankAccount `json:"bank_accounts"`
}

// PaymentOptionsInfo: metode pembayaran langsung yang aktif di server.
// App tetap menyembunyikan metode non-IAP di iOS (aturan App Store).
func (s *SubscriptionService) PaymentOptionsInfo() PaymentOptions {
	accounts := s.manualBankAccounts()
	return PaymentOptions{
		MidtransEnabled:    s.midtrans.Configured(),
		MidtransProduction: strings.EqualFold(config.GetEnv("MIDTRANS_IS_PRODUCTION", "false"), "true"),
		ManualEnabled:      len(accounts) > 0,
		BankAccounts:       accounts,
	}
}

type CreatePaymentOrderInput struct {
	OwnerUserID uint
	OutletID    string
	ProductID   string
	Method      string
	Actor       string
}

type PaymentOrderResult struct {
	Order        model.PaymentOrder `json:"order"`
	BankAccounts []BankAccount      `json:"bank_accounts,omitempty"`
}

// CreatePaymentOrder membuat order Midtrans (dengan Snap token) atau order
// transfer manual (dengan kode unik di nominal). Order pending lain untuk
// outlet & metode yang sama dibatalkan agar tidak menumpuk.
func (s *SubscriptionService) CreatePaymentOrder(in CreatePaymentOrderInput) (PaymentOrderResult, error) {
	in.Method = strings.ToUpper(strings.TrimSpace(in.Method))
	in.ProductID = strings.TrimSpace(in.ProductID)
	if in.Method != model.PaymentMethodMidtrans && in.Method != model.PaymentMethodManual {
		return PaymentOrderResult{}, errors.New("metode pembayaran tidak dikenal")
	}
	if in.Method == model.PaymentMethodMidtrans && !s.midtrans.Configured() {
		return PaymentOrderResult{}, midtrans.ErrNotConfigured
	}
	accounts := s.manualBankAccounts()
	if in.Method == model.PaymentMethodManual && len(accounts) == 0 {
		return PaymentOrderResult{}, errors.New("transfer manual belum tersedia")
	}

	var outlet model.Outlet
	if err := s.db.Select("ot_id, ot_user, ot_nama").
		Where("ot_id = ? AND ot_user = ?", in.OutletID, in.OwnerUserID).First(&outlet).Error; err != nil {
		return PaymentOrderResult{}, errors.New("outlet tidak ditemukan atau bukan milik akun ini")
	}
	var product model.PlanProduct
	if err := s.db.Where("pp_product_id = ? AND pp_is_active = ?", in.ProductID, true).First(&product).Error; err != nil {
		return PaymentOrderResult{}, errors.New("produk langganan tidak dikenal")
	}
	if product.PriceIDR <= 0 {
		return PaymentOrderResult{}, errors.New("produk ini belum bisa dibeli lewat pembayaran langsung")
	}
	plan, err := s.loadPlan(s.db, product.PlanCode)
	if err != nil || !plan.IsActive {
		return PaymentOrderResult{}, errors.New("paket tidak tersedia")
	}

	now := s.now()
	order := model.PaymentOrder{
		ID:             newPaymentOrderID(now),
		OutletID:       outlet.ID,
		OwnerUserID:    in.OwnerUserID,
		ProductID:      product.ProductID,
		PlanCode:       product.PlanCode,
		DurationMonths: product.TotalMonths(),
		BaseAmount:     product.PriceIDR,
		Amount:         product.PriceIDR,
		Method:         in.Method,
		Status:         model.PaymentStatusPending,
		ExpiresAt:      now.Add(paymentOrderTTL),
		Actor:          in.Actor,
	}
	if in.Method == model.PaymentMethodManual {
		order.UniqueCode = randomInt(1, 499)
		order.Amount = product.PriceIDR + int64(order.UniqueCode)
	}

	if err := s.db.Model(&model.PaymentOrder{}).
		Where("po_outlet = ? AND po_method = ? AND po_status = ?", outlet.ID, in.Method, model.PaymentStatusPending).
		Update("po_status", model.PaymentStatusCancelled).Error; err != nil {
		return PaymentOrderResult{}, err
	}
	if err := s.db.Create(&order).Error; err != nil {
		return PaymentOrderResult{}, err
	}

	if in.Method == model.PaymentMethodMidtrans {
		var owner model.User
		_ = s.db.Select("usr_email").First(&owner, in.OwnerUserID).Error
		snap, err := s.midtrans.CreateSnap(midtrans.SnapRequest{
			OrderID:     order.ID,
			GrossAmount: order.Amount,
			Items: []midtrans.Item{{
				ID:       product.ProductID,
				Price:    order.Amount,
				Quantity: 1,
				Name:     truncateRunes(fmt.Sprintf("Membership %s %d bulan", plan.Nama, order.DurationMonths), 50),
			}},
			Customer:    midtrans.Customer{FirstName: truncateRunes(outlet.Nama, 50), Email: owner.Email},
			ExpiryHours: int(paymentOrderTTL.Hours()),
			FinishURL:   strings.TrimSpace(config.GetEnv("MIDTRANS_FINISH_URL", "")),
		})
		if err != nil {
			s.db.Model(&order).Update("po_status", model.PaymentStatusExpired)
			return PaymentOrderResult{}, err
		}
		order.SnapToken, order.RedirectURL = snap.Token, snap.RedirectURL
		if err := s.db.Model(&order).Updates(map[string]interface{}{
			"po_snap_token": snap.Token, "po_redirect_url": snap.RedirectURL,
		}).Error; err != nil {
			return PaymentOrderResult{}, err
		}
		return PaymentOrderResult{Order: order}, nil
	}
	return PaymentOrderResult{Order: order, BankAccounts: accounts}, nil
}

// GetPaymentOrder mengambil order milik outlet. Order Midtrans yang masih
// pending disinkronkan ke Midtrans (dipakai app setelah kembali dari Snap).
func (s *SubscriptionService) GetPaymentOrder(orderID, outletID string) (model.PaymentOrder, error) {
	order, err := s.findOrder(orderID, outletID)
	if err != nil {
		return order, err
	}
	if order.Method == model.PaymentMethodMidtrans && order.Status == model.PaymentStatusPending && s.midtrans.Configured() {
		if st, raw, err := s.midtrans.GetStatus(order.ID); err == nil {
			_ = s.applyMidtransStatus(order.ID, st, raw)
			order, _ = s.findOrder(orderID, outletID)
		}
	}
	return s.expireIfStale(order), nil
}

// ListPaymentOrders: riwayat order pembayaran langsung outlet, terbaru dulu.
func (s *SubscriptionService) ListPaymentOrders(outletID string) ([]model.PaymentOrder, error) {
	var list []model.PaymentOrder
	err := s.db.Where("po_outlet = ?", outletID).Order("po_created DESC").Limit(50).Find(&list).Error
	for i := range list {
		list[i] = s.expireIfStale(list[i])
	}
	return list, err
}

// UploadPaymentProof menyimpan bukti transfer dan mengantre order untuk
// diverifikasi admin. Bukti boleh diunggah ulang setelah ditolak.
func (s *SubscriptionService) UploadPaymentProof(orderID, outletID, proofURL, note string) (model.PaymentOrder, error) {
	order, err := s.findOrder(orderID, outletID)
	if err != nil {
		return order, err
	}
	order = s.expireIfStale(order)
	if order.Method != model.PaymentMethodManual ||
		(order.Status != model.PaymentStatusPending && order.Status != model.PaymentStatusRejected) {
		return order, ErrPaymentInvalidState
	}
	if err := s.db.Model(&order).Updates(map[string]interface{}{
		"po_proof_url":     proofURL,
		"po_proof_note":    truncateRunes(strings.TrimSpace(note), 255),
		"po_status":        model.PaymentStatusWaitingReview,
		"po_reject_reason": "",
	}).Error; err != nil {
		return order, err
	}
	return s.findOrder(orderID, outletID)
}

// CancelPaymentOrder membatalkan order yang belum dibayar.
func (s *SubscriptionService) CancelPaymentOrder(orderID, outletID string) (model.PaymentOrder, error) {
	order, err := s.findOrder(orderID, outletID)
	if err != nil {
		return order, err
	}
	if order.Status != model.PaymentStatusPending && order.Status != model.PaymentStatusRejected {
		return order, ErrPaymentInvalidState
	}
	err = s.db.Model(&order).Update("po_status", model.PaymentStatusCancelled).Error
	order.Status = model.PaymentStatusCancelled
	return order, err
}

// HandleMidtransNotification memproses webhook Midtrans. Signature wajib
// valid; status final diambil ulang dari API Midtrans.
func (s *SubscriptionService) HandleMidtransNotification(body []byte) error {
	var n midtrans.Status
	if err := json.Unmarshal(body, &n); err != nil || n.OrderID == "" {
		return errors.New("notifikasi tidak valid")
	}
	if !s.midtrans.VerifySignature(n) {
		return errors.New("signature tidak valid")
	}
	st, raw, err := s.midtrans.GetStatus(n.OrderID)
	if err != nil {
		return err
	}
	return s.applyMidtransStatus(n.OrderID, st, raw)
}

func (s *SubscriptionService) applyMidtransStatus(orderID string, st midtrans.Status, raw string) error {
	if st.OrderID != orderID {
		return errors.New("order id status Midtrans tidak cocok")
	}
	switch {
	case st.IsPaid():
		var order model.PaymentOrder
		if err := s.db.Where("po_id = ? AND po_method = ?", orderID, model.PaymentMethodMidtrans).First(&order).Error; err != nil {
			return ErrPaymentOrderNotFound
		}
		paid, err := strconv.ParseFloat(st.GrossAmount, 64)
		if err != nil || int64(paid) != order.Amount {
			return fmt.Errorf("nominal Midtrans %s tidak sesuai order %d", st.GrossAmount, order.Amount)
		}
		return s.markPaid(orderID, "midtrans", st.TransactionID, raw)
	case st.IsFailed():
		return s.db.Model(&model.PaymentOrder{}).
			Where("po_id = ? AND po_method = ? AND po_status = ?", orderID, model.PaymentMethodMidtrans, model.PaymentStatusPending).
			Updates(map[string]interface{}{"po_status": model.PaymentStatusExpired, "po_raw": raw}).Error
	}
	return nil
}

// AdminApprovePayment menyetujui transfer manual dan memberi masa aktif.
func (s *SubscriptionService) AdminApprovePayment(orderID, actor string) (model.PaymentOrder, error) {
	var order model.PaymentOrder
	if err := s.db.Where("po_id = ? AND po_method = ?", orderID, model.PaymentMethodManual).First(&order).Error; err != nil {
		return order, ErrPaymentOrderNotFound
	}
	if order.Status == model.PaymentStatusPaid || order.Status == model.PaymentStatusCancelled {
		return order, ErrPaymentInvalidState
	}
	if err := s.markPaid(orderID, actor, "", ""); err != nil {
		return order, err
	}
	err := s.db.Where("po_id = ?", orderID).First(&order).Error
	return order, err
}

// AdminRejectPayment menolak bukti transfer; pembeli bisa mengunggah ulang.
func (s *SubscriptionService) AdminRejectPayment(orderID, actor, reason string) (model.PaymentOrder, error) {
	reason = strings.TrimSpace(reason)
	if reason == "" {
		return model.PaymentOrder{}, errors.New("alasan penolakan wajib diisi")
	}
	res := s.db.Model(&model.PaymentOrder{}).
		Where("po_id = ? AND po_method = ? AND po_status = ?", orderID, model.PaymentMethodManual, model.PaymentStatusWaitingReview).
		Updates(map[string]interface{}{
			"po_status":        model.PaymentStatusRejected,
			"po_reject_reason": truncateRunes(reason, 255),
			"po_reviewed_by":   actor,
		})
	if res.Error != nil {
		return model.PaymentOrder{}, res.Error
	}
	if res.RowsAffected == 0 {
		return model.PaymentOrder{}, ErrPaymentInvalidState
	}
	var order model.PaymentOrder
	if err := s.db.Where("po_id = ?", orderID).First(&order).Error; err != nil {
		return order, err
	}
	s.notifyPaymentOrder(order, fmt.Sprintf("Bukti transfer membership ditolak: %s. Silakan unggah ulang bukti yang benar.", order.RejectReason))
	return order, nil
}

type AdminPaymentOrderRow struct {
	model.PaymentOrder
	OutletNama string `json:"outlet_nama"`
}

// AdminListPaymentOrders: antrean order untuk admin, filter status/metode.
func (s *SubscriptionService) AdminListPaymentOrders(status, method string, page, limit int) ([]AdminPaymentOrderRow, int64, error) {
	if limit <= 0 || limit > 100 {
		limit = 20
	}
	if page <= 0 {
		page = 1
	}
	q := s.db.Table("pp_payment_orders po").Joins("LEFT JOIN ac_outlet o ON o.ot_id = po.po_outlet")
	if status != "" {
		q = q.Where("po.po_status = ?", strings.ToUpper(status))
	}
	if method != "" {
		q = q.Where("po.po_method = ?", strings.ToUpper(method))
	}
	var total int64
	if err := q.Count(&total).Error; err != nil {
		return nil, 0, err
	}
	var rows []AdminPaymentOrderRow
	err := q.Select("po.*, o.ot_nama AS outlet_nama").
		Order("po.po_created DESC").Offset((page - 1) * limit).Limit(limit).Scan(&rows).Error
	return rows, total, err
}

// markPaid menandai order lunas dan memberi masa aktif dalam satu transaksi
// dengan row lock, sehingga webhook ganda / approve ganda tetap satu grant.
func (s *SubscriptionService) markPaid(orderID, actor, gatewayRef, raw string) error {
	var (
		purchase model.SubscriptionPurchase
		outletID string
		granted  bool
		order    model.PaymentOrder
	)
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("po_id = ?", orderID).First(&order).Error; err != nil {
			return ErrPaymentOrderNotFound
		}
		if order.Status == model.PaymentStatusPaid {
			return nil
		}
		now := s.now()
		purchase = model.SubscriptionPurchase{
			TransactionID:  order.Method + "-" + order.ID,
			OwnerUserID:    order.OwnerUserID,
			ProductID:      order.ProductID,
			PlanCode:       order.PlanCode,
			DurationMonths: order.DurationMonths,
			Store:          order.Method,
			PurchasedAt:    now,
			Actor:          actor,
			RawPayload:     raw,
		}
		if err := s.grantTx(tx, order.OutletID, &purchase); err != nil {
			return err
		}
		updates := map[string]interface{}{
			"po_status":  model.PaymentStatusPaid,
			"po_paid_at": now,
		}
		if order.Method == model.PaymentMethodManual {
			updates["po_reviewed_by"] = actor
		}
		if gatewayRef != "" {
			updates["po_gateway_ref"] = gatewayRef
		}
		if raw != "" {
			updates["po_raw"] = raw
		}
		if err := tx.Model(&model.PaymentOrder{}).Where("po_id = ?", orderID).Updates(updates).Error; err != nil {
			return err
		}
		outletID, granted = order.OutletID, true
		return nil
	})
	if err != nil {
		return err
	}
	if granted {
		s.afterGrant(outletID, &purchase)
	}
	return nil
}

func (s *SubscriptionService) findOrder(orderID, outletID string) (model.PaymentOrder, error) {
	var order model.PaymentOrder
	if err := s.db.Where("po_id = ? AND po_outlet = ?", orderID, outletID).First(&order).Error; err != nil {
		return order, ErrPaymentOrderNotFound
	}
	return order, nil
}

// expireIfStale menandai order PENDING yang lewat batas waktu sebagai EXPIRED.
func (s *SubscriptionService) expireIfStale(o model.PaymentOrder) model.PaymentOrder {
	if o.Status == model.PaymentStatusPending && s.now().After(o.ExpiresAt) {
		s.db.Model(&model.PaymentOrder{}).
			Where("po_id = ? AND po_status = ?", o.ID, model.PaymentStatusPending).
			Update("po_status", model.PaymentStatusExpired)
		o.Status = model.PaymentStatusExpired
	}
	return o
}

func (s *SubscriptionService) notifyPaymentOrder(order model.PaymentOrder, msg string) {
	defer func() { _ = recover() }()
	var outlet model.Outlet
	if err := s.db.Select("ot_id, ot_user").Where("ot_id = ?", order.OutletID).First(&outlet).Error; err != nil {
		return
	}
	_ = notifier.CreateOwnerNotification(s.db, outlet, "MEMBERSHIP", "Membership", msg, map[string]interface{}{
		"action": "membership",
	})
}

func newPaymentOrderID(now time.Time) string {
	const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	b := make([]byte, 6)
	for i := range b {
		b[i] = alphabet[randomInt(0, len(alphabet)-1)]
	}
	return "PPM" + now.Format("060102150405") + string(b)
}

// randomInt mengembalikan bilangan acak kriptografis di [min, max].
func randomInt(min, max int) int {
	n, err := rand.Int(rand.Reader, big.NewInt(int64(max-min+1)))
	if err != nil {
		return min
	}
	return min + int(n.Int64())
}

func truncateRunes(s string, n int) string {
	r := []rune(s)
	if len(r) <= n {
		return s
	}
	return string(r[:n])
}
