package service

import (
	"crypto/rand"
	"errors"
	"fmt"
	"math/big"
	"strings"
	"time"

	"piposmart/internal/config"
	"piposmart/internal/model"
	"piposmart/internal/notifier"
	"piposmart/internal/sysconfig"
	"piposmart/internal/thirdparty/duitku"
	"piposmart/internal/utils"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// Batas waktu order sebelum dianggap kedaluwarsa (bayar Duitku / upload bukti).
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
	DuitkuEnabled    bool          `json:"duitku_enabled"`
	DuitkuProduction bool          `json:"duitku_production"`
	ManualEnabled    bool          `json:"manual_enabled"`
	BankAccounts     []BankAccount `json:"bank_accounts"`
}

// PaymentOptionsInfo: metode pembayaran langsung yang aktif di server.
// App tetap menyembunyikan metode non-IAP di iOS (aturan App Store).
func (s *SubscriptionService) PaymentOptionsInfo() PaymentOptions {
	accounts := s.manualBankAccounts()
	return PaymentOptions{
		DuitkuEnabled:    s.duitku.Configured(),
		DuitkuProduction: s.duitku.IsProduction(),
		ManualEnabled:    len(accounts) > 0,
		BankAccounts:     accounts,
	}
}

type CreatePaymentOrderInput struct {
	OwnerUserID uint
	OutletID    string
	ProductID   string // produk membership, atau id paket top up bila Kind TOPUP
	Method      string
	Kind        string // MEMBERSHIP (default) atau TOPUP
	Actor       string
}

type PaymentOrderResult struct {
	Order        model.PaymentOrder `json:"order"`
	BankAccounts []BankAccount      `json:"bank_accounts,omitempty"`
}

// CreatePaymentOrder membuat order Duitku (dengan Snap token) atau order
// transfer manual (dengan kode unik di nominal). Order pending lain untuk
// outlet & metode yang sama dibatalkan agar tidak menumpuk.
func (s *SubscriptionService) CreatePaymentOrder(in CreatePaymentOrderInput) (PaymentOrderResult, error) {
	in.Method = strings.ToUpper(strings.TrimSpace(in.Method))
	in.ProductID = strings.TrimSpace(in.ProductID)
	if in.Method != model.PaymentMethodDuitku && in.Method != model.PaymentMethodManual {
		return PaymentOrderResult{}, errors.New("metode pembayaran tidak dikenal")
	}
	if in.Method == model.PaymentMethodDuitku && !s.duitku.Configured() {
		return PaymentOrderResult{}, duitku.ErrNotConfigured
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
	now := s.now()
	var (
		order   model.PaymentOrder
		invName string
	)
	if strings.EqualFold(strings.TrimSpace(in.Kind), model.PaymentKindTopup) {
		var pkg model.TopupPackage
		if err := s.db.Where("tp_id = ? AND tp_is_active = ?", in.ProductID, true).First(&pkg).Error; err != nil || pkg.Amount <= 0 {
			return PaymentOrderResult{}, ErrTopupPackageUnknown
		}
		order = model.PaymentOrder{
			ID: newPaymentOrderID(now), Kind: model.PaymentKindTopup,
			OutletID: outlet.ID, OwnerUserID: in.OwnerUserID, ProductID: pkg.ID,
			BaseAmount: pkg.Amount, Amount: pkg.Amount, Bonus: pkg.Bonus,
		}
		invName = "Top up saldo " + formatRupiah(pkg.Amount)
	} else if strings.EqualFold(strings.TrimSpace(in.Kind), model.PaymentKindUpgrade) {
		var err error
		order, invName, err = s.upgradeOrder(in, outlet, now)
		if err != nil {
			return PaymentOrderResult{}, err
		}
	} else {
		var err error
		order, invName, err = s.membershipOrder(in, outlet, now)
		if err != nil {
			return PaymentOrderResult{}, err
		}
	}
	order.Method, order.Status, order.Actor = in.Method, model.PaymentStatusPending, in.Actor
	order.ExpiresAt = now.Add(paymentOrderTTL)
	if in.Method == model.PaymentMethodManual {
		order.UniqueCode = randomInt(1, 499)
		order.Amount = order.BaseAmount + int64(order.UniqueCode)
	}

	if err := s.db.Model(&model.PaymentOrder{}).
		Where("po_outlet = ? AND po_method = ? AND po_kind = ? AND po_status = ?", outlet.ID, in.Method, order.Kind, model.PaymentStatusPending).
		Update("po_status", model.PaymentStatusCancelled).Error; err != nil {
		return PaymentOrderResult{}, err
	}
	if err := s.db.Create(&order).Error; err != nil {
		return PaymentOrderResult{}, err
	}

	if in.Method == model.PaymentMethodDuitku {
		var owner model.User
		_ = s.db.Select("usr_email").First(&owner, in.OwnerUserID).Error
		inv, err := s.duitku.CreateInvoice(duitku.InvoiceRequest{
			OrderID:       order.ID,
			Amount:        order.Amount,
			ProductDetail: truncateRunes("Piposmart "+invName+" - "+outlet.Nama, 255),
			Email:         owner.Email,
			CustomerName:  truncateRunes(outlet.Nama, 20),
			Items:         []duitku.Item{{Name: truncateRunes(invName, 50), Price: order.Amount, Quantity: 1}},
			ExpiryMinutes: int(paymentOrderTTL.Minutes()),
		})
		if err != nil {
			s.db.Model(&order).Update("po_status", model.PaymentStatusExpired)
			return PaymentOrderResult{}, err
		}
		order.RedirectURL, order.GatewayRef = inv.PaymentURL, inv.Reference
		if err := s.db.Model(&order).Updates(map[string]interface{}{
			"po_redirect_url": inv.PaymentURL, "po_gateway_ref": inv.Reference,
		}).Error; err != nil {
			return PaymentOrderResult{}, err
		}
		return PaymentOrderResult{Order: order}, nil
	}
	return PaymentOrderResult{Order: order, BankAccounts: accounts}, nil
}

// membershipOrder menyiapkan order pembelian paket membership untuk outlet.
func (s *SubscriptionService) membershipOrder(in CreatePaymentOrderInput, outlet model.Outlet, now time.Time) (model.PaymentOrder, string, error) {
	var product model.PlanProduct
	if err := s.db.Where("pp_product_id = ? AND pp_is_active = ?", in.ProductID, true).First(&product).Error; err != nil {
		return model.PaymentOrder{}, "", errors.New("produk langganan tidak dikenal")
	}
	if product.PriceIDR <= 0 {
		return model.PaymentOrder{}, "", errors.New("produk ini belum bisa dibeli lewat pembayaran langsung")
	}
	plan, err := s.loadPlan(s.db, product.PlanCode)
	if err != nil || !plan.IsActive {
		return model.PaymentOrder{}, "", errors.New("paket tidak tersedia")
	}
	if q, err := s.UpgradeQuote(outlet.ID, product.ProductID); err == nil && q.Downgrade {
		return model.PaymentOrder{}, "", ErrDowngradeNotAllowed
	}
	if err := s.checkMinDuration(outlet.ID, product); err != nil {
		return model.PaymentOrder{}, "", err
	}
	order := model.PaymentOrder{
		ID:             newPaymentOrderID(now),
		Kind:           model.PaymentKindMembership,
		OutletID:       outlet.ID,
		OwnerUserID:    in.OwnerUserID,
		ProductID:      product.ProductID,
		PlanCode:       product.PlanCode,
		DurationMonths: product.TotalMonths(),
		BaseAmount:     product.PriceIDR,
		Amount:         product.PriceIDR,
	}
	return order, fmt.Sprintf("Membership %s %d bulan", plan.Nama, order.DurationMonths), nil
}

// GetPaymentOrder mengambil order milik outlet. Order Duitku yang masih
// pending disinkronkan ke Duitku (dipakai app setelah kembali dari Snap).
func (s *SubscriptionService) GetPaymentOrder(orderID, outletID string) (model.PaymentOrder, error) {
	order, err := s.findOrder(orderID, outletID)
	if err != nil {
		return order, err
	}
	if order.Method == model.PaymentMethodDuitku && order.Status == model.PaymentStatusPending && s.duitku.Configured() {
		if st, raw, err := s.duitku.GetStatus(order.ID); err == nil {
			_ = s.applyDuitkuStatus(order.ID, st, raw)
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
	updated, err := s.findOrder(orderID, outletID)
	if err == nil {
		s.alertProofUploaded(updated)
	}
	return updated, err
}

// alertProofUploaded mengabari grup WhatsApp admin bahwa ada bukti transfer
// yang menunggu verifikasi (hanya aktif di produksi).
func (s *SubscriptionService) alertProofUploaded(order model.PaymentOrder) {
	var outlet struct{ Nama string }
	s.db.Table("ac_outlet").Select("ot_nama AS nama").Where("ot_id = ?", order.OutletID).Scan(&outlet)
	what := fmt.Sprintf("Membership %s %d bulan", order.PlanCode, order.DurationMonths)
	if order.Kind == model.PaymentKindTopup {
		what = "Top up saldo Rp " + notifier.FormatRupiah(float64(order.BaseAmount))
		if order.Bonus > 0 {
			what += " (+ bonus Rp " + notifier.FormatRupiah(float64(order.Bonus)) + ")"
		}
	}
	msg := fmt.Sprintf("🧾 *Bukti transfer baru*\nOrder: %s\nUntuk: %s\nOutlet: %s (%s)\nNominal transfer: Rp %s",
		order.ID, what, strings.TrimSpace(outlet.Nama), order.OutletID, notifier.FormatRupiah(float64(order.Amount)))
	if base := strings.TrimRight(sysconfig.Get("ADMIN_WEB_URL", "https://admin.piposmart.com"), "/"); base != "" {
		msg += "\nVerifikasi: " + base + "/payment-orders"
	}
	notifier.SendWhatsAppGroupAsync(msg)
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

// HandleDuitkuCallback memproses callback Duitku. Signature wajib valid;
// status final diambil ulang dari API cek status Duitku.
func (s *SubscriptionService) HandleDuitkuCallback(cb duitku.Callback) error {
	if cb.MerchantOrderID == "" {
		return errors.New("callback tidak valid")
	}
	if !s.duitku.VerifyCallback(cb) {
		return errors.New("signature tidak valid")
	}
	st, raw, err := s.duitku.GetStatus(cb.MerchantOrderID)
	if err != nil {
		return err
	}
	return s.applyDuitkuStatus(cb.MerchantOrderID, st, raw)
}

func (s *SubscriptionService) applyDuitkuStatus(orderID string, st duitku.Status, raw string) error {
	if st.MerchantOrderID != "" && st.MerchantOrderID != orderID {
		return errors.New("order id status Duitku tidak cocok")
	}
	switch {
	case st.IsPaid():
		var order model.PaymentOrder
		if err := s.db.Where("po_id = ? AND po_method = ?", orderID, model.PaymentMethodDuitku).First(&order).Error; err != nil {
			return ErrPaymentOrderNotFound
		}
		paid, ok := st.AmountInt()
		if !ok || paid != order.Amount {
			return fmt.Errorf("nominal Duitku %s tidak sesuai order %d", st.Amount, order.Amount)
		}
		return s.markPaid(orderID, "duitku", st.Reference, raw)
	case st.IsFailed():
		return s.db.Model(&model.PaymentOrder{}).
			Where("po_id = ? AND po_method = ? AND po_status = ?", orderID, model.PaymentMethodDuitku, model.PaymentStatusPending).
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
	s.notifyPaymentOrder(order, fmt.Sprintf("Bukti transfer ditolak: %s. Silakan unggah ulang bukti yang benar.", order.RejectReason))
	s.broadcastMembership(order.OutletID)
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
		if order.Kind == model.PaymentKindTopup {
			if err := s.creditTopupTx(tx, order.OwnerUserID, "TOPUP-"+order.ID, order.OutletID,
				order.BaseAmount, order.Bonus, actor); err != nil && !errors.Is(err, errWalletRefUsed) {
				return err
			}
		} else if order.Kind == model.PaymentKindUpgrade {
			purchase = model.SubscriptionPurchase{
				TransactionID: order.Method + "-" + order.ID,
				OwnerUserID:   order.OwnerUserID,
				Store:         order.Method,
				PurchasedAt:   now,
				Actor:         actor,
				RawPayload:    raw,
			}
			err := s.applyRemainderUpgradeTx(tx, order.OutletID, order.PlanCode, order.ProductID, &purchase)
			if errors.Is(err, ErrUpgradeChanged) {
				// Paket sudah berubah/habis sebelum dibayar: uang jadi saldo.
				if err := s.creditTopupTx(tx, order.OwnerUserID, "UPGRADE-"+order.ID, order.OutletID,
					order.BaseAmount, 0, actor); err != nil && !errors.Is(err, errWalletRefUsed) {
					return err
				}
				order.Kind = model.PaymentKindTopup
			} else if err != nil && !errors.Is(err, errPurchaseRecorded) {
				return err
			}
		} else {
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
	if granted && order.Kind == model.PaymentKindTopup {
		s.notifyWallet(order.OwnerUserID, outletID, "Saldo bertambah "+formatRupiah(order.BaseAmount+order.Bonus)+" dari top up.")
		s.broadcastMembership(outletID)
	} else if granted {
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

// broadcastMembership memberi tahu app outlet (socket) agar memuat ulang
// status membership, order, dan saldo.
func (s *SubscriptionService) broadcastMembership(outletID string) {
	if utils.AppHub != nil && outletID != "" {
		utils.AppHub.BroadcastToOutlet(outletID, map[string]interface{}{"type": "SUBSCRIPTION_UPDATED"})
	}
}
