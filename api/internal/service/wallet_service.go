package service

import (
	"errors"
	"fmt"
	"strings"
	"time"

	"piposmart/internal/model"
	"piposmart/internal/notifier"
	"piposmart/internal/thirdparty/revenuecat"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var (
	ErrInsufficientBalance = errors.New("saldo tidak cukup")
	ErrTopupPackageUnknown = errors.New("paket top up tidak dikenal")
	errWalletRefUsed       = errors.New("mutasi saldo ini sudah tercatat")
)

// walletMutateTx mengubah saldo owner dalam transaksi pemanggil: baris dompet
// dikunci, saldo tidak boleh minus, dan Ref unik mencegah pencatatan ganda.
func (s *SubscriptionService) walletMutateTx(tx *gorm.DB, e *model.WalletEntry) error {
	if e.OwnerUserID == 0 || e.Amount == 0 || e.Ref == "" {
		return errors.New("mutasi saldo tidak valid")
	}
	if err := tx.Clauses(clause.OnConflict{DoNothing: true}).
		Create(&model.Wallet{OwnerUserID: e.OwnerUserID, UpdatedAt: s.now()}).Error; err != nil {
		return err
	}
	var w model.Wallet
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
		Where("wl_owner = ?", e.OwnerUserID).First(&w).Error; err != nil {
		return err
	}
	var used int64
	if err := tx.Model(&model.WalletEntry{}).Where("we_ref = ?", e.Ref).Count(&used).Error; err != nil {
		return err
	}
	if used > 0 {
		return errWalletRefUsed
	}
	next := w.Balance + e.Amount
	if next < 0 {
		return ErrInsufficientBalance
	}
	e.BalanceAfter = next
	if err := tx.Create(e).Error; err != nil {
		if isDuplicateKey(err) {
			return errWalletRefUsed
		}
		return err
	}
	return tx.Model(&model.Wallet{}).Where("wl_owner = ?", e.OwnerUserID).
		Updates(map[string]interface{}{"wl_balance": next, "wl_updated": s.now()}).Error
}

// WalletBalance: saldo owner saat ini (0 bila belum punya dompet).
func (s *SubscriptionService) WalletBalance(owner uint) int64 {
	var w model.Wallet
	if err := s.db.Where("wl_owner = ?", owner).First(&w).Error; err != nil {
		return 0
	}
	return w.Balance
}

func (s *SubscriptionService) ActiveTopupPackages() []model.TopupPackage {
	var rows []model.TopupPackage
	s.db.Where("tp_is_active = ? AND tp_amount > 0", true).Order("tp_sort ASC, tp_amount ASC").Find(&rows)
	return rows
}

type WalletSummary struct {
	Balance  int64                `json:"balance"`
	Packages []model.TopupPackage `json:"packages"`
	Entries  []model.WalletEntry  `json:"entries"`
}

// WalletSummaryFor: saldo, paket top up aktif, dan 50 mutasi terakhir.
func (s *SubscriptionService) WalletSummaryFor(owner uint) WalletSummary {
	var entries []model.WalletEntry
	s.db.Where("we_owner = ?", owner).Order("we_id DESC").Limit(50).Find(&entries)
	return WalletSummary{Balance: s.WalletBalance(owner), Packages: s.ActiveTopupPackages(), Entries: entries}
}

// creditTopupTx menambah saldo dari top up (dan bonusnya) secara idempoten.
func (s *SubscriptionService) creditTopupTx(tx *gorm.DB, owner uint, refBase, outletID string, amount, bonus int64, actor string) error {
	note := "Top up saldo " + formatRupiah(amount)
	if err := s.walletMutateTx(tx, &model.WalletEntry{
		OwnerUserID: owner, Type: model.WalletEntryTopup, Amount: amount,
		Ref: refBase, OutletID: outletID, Note: note, Actor: actor,
	}); err != nil {
		return err
	}
	if bonus > 0 {
		return s.walletMutateTx(tx, &model.WalletEntry{
			OwnerUserID: owner, Type: model.WalletEntryBonus, Amount: bonus,
			Ref: refBase + "-BONUS", OutletID: outletID, Note: "Bonus " + note, Actor: actor,
		})
	}
	return nil
}

// PayMembershipWithWallet membeli produk membership untuk outlet memakai
// saldo owner. Potong saldo + beri masa aktif dalam satu transaksi.
func (s *SubscriptionService) PayMembershipWithWallet(owner uint, outletID, productID, actor string) (ClaimPurchaseResult, error) {
	productID = strings.TrimSpace(productID)
	if !s.OwnsOutlet(owner, outletID) {
		return ClaimPurchaseResult{}, errors.New("outlet tidak ditemukan atau bukan milik akun ini")
	}
	var product model.PlanProduct
	if err := s.db.Where("pp_product_id = ? AND pp_is_active = ?", productID, true).First(&product).Error; err != nil {
		return ClaimPurchaseResult{}, errors.New("produk langganan tidak dikenal")
	}
	if product.PriceIDR <= 0 {
		return ClaimPurchaseResult{}, errors.New("produk ini belum bisa dibeli dengan saldo")
	}
	plan, err := s.loadPlan(s.db, product.PlanCode)
	if err != nil || !plan.IsActive {
		return ClaimPurchaseResult{}, errors.New("paket tidak tersedia")
	}
	if q, err := s.UpgradeQuote(outletID, product.ProductID); err == nil && q.Downgrade {
		return ClaimPurchaseResult{}, ErrDowngradeNotAllowed
	}
	if err := s.checkMinDuration(outletID, product); err != nil {
		return ClaimPurchaseResult{}, err
	}

	now := s.now()
	txID := "WALLET-" + newPaymentOrderID(now)
	purchase := model.SubscriptionPurchase{
		TransactionID:  txID,
		OwnerUserID:    owner,
		ProductID:      product.ProductID,
		PlanCode:       product.PlanCode,
		DurationMonths: product.TotalMonths(),
		Store:          "WALLET",
		PurchasedAt:    now,
		Actor:          actor,
	}
	err = s.db.Transaction(func(tx *gorm.DB) error {
		if err := s.walletMutateTx(tx, &model.WalletEntry{
			OwnerUserID: owner, Type: model.WalletEntryPurchase, Amount: -product.PriceIDR,
			Ref: txID, OutletID: outletID, Actor: actor,
			Note: truncateRunes(fmt.Sprintf("Membership %s %d bulan", plan.Nama, product.TotalMonths()), 255),
		}); err != nil {
			return err
		}
		return s.grantTx(tx, outletID, &purchase)
	})
	if err != nil {
		return ClaimPurchaseResult{}, err
	}
	s.afterGrant(outletID, &purchase)
	acc, err := s.AccessFor(outletID)
	return ClaimPurchaseResult{Access: acc, PeriodStart: purchase.PeriodStart, PeriodEnd: purchase.PeriodEnd}, err
}

// ClaimTopupIAP mencatat top up dari pembelian consumable App Store
// (diverifikasi RevenueCat). Idempoten per transaction id.
func (s *SubscriptionService) ClaimTopupIAP(owner uint, outletID, productID, transactionID string) (WalletSummary, bool, error) {
	productID, transactionID = strings.TrimSpace(productID), strings.TrimSpace(transactionID)
	if productID == "" || transactionID == "" {
		return WalletSummary{}, false, errors.New("product_id dan transaction_id wajib diisi")
	}
	var pkg model.TopupPackage
	if err := s.db.Where("tp_ios_product_id = ?", productID).First(&pkg).Error; err != nil {
		return WalletSummary{}, false, ErrTopupPackageUnknown
	}
	ref := "IAP-" + transactionID
	var existing model.WalletEntry
	if err := s.db.Where("we_ref = ?", ref).First(&existing).Error; err == nil {
		if existing.OwnerUserID != owner {
			return WalletSummary{}, false, errors.New("transaksi ini sudah dipakai akun lain")
		}
		return s.WalletSummaryFor(owner), true, nil
	}
	t, _, err := s.verifier.FindTransaction(revenuecat.AppUserIDForOwner(owner), productID, transactionID)
	if err != nil {
		return WalletSummary{}, false, err
	}
	if t.IsSandbox && !sandboxPurchasesAllowed() {
		return WalletSummary{}, false, errors.New("pembelian sandbox tidak berlaku di server produksi")
	}
	err = s.db.Transaction(func(tx *gorm.DB) error {
		return s.creditTopupTx(tx, owner, ref, outletID, pkg.Amount, pkg.Bonus, fmt.Sprintf("owner:%d", owner))
	})
	if errors.Is(err, errWalletRefUsed) {
		return s.WalletSummaryFor(owner), true, nil
	}
	if err != nil {
		return WalletSummary{}, false, err
	}
	s.notifyWallet(owner, outletID, "Saldo bertambah "+formatRupiah(pkg.Credit())+" dari top up App Store.")
	return s.WalletSummaryFor(owner), false, nil
}

func (s *SubscriptionService) notifyWallet(owner uint, outletID, msg string) {
	defer func() { _ = recover() }()
	var outlet model.Outlet
	q := s.db.Select("ot_id, ot_user").Where("ot_user = ?", owner)
	if outletID != "" {
		q = q.Where("ot_id = ?", outletID)
	}
	if err := q.First(&outlet).Error; err != nil {
		return
	}
	_ = notifier.CreateOwnerNotification(s.db, outlet, "MEMBERSHIP", "Saldo", msg, map[string]interface{}{
		"action": "wallet",
	})
}

// ── Admin ──

type TopupPackageInput struct {
	ID           string  `json:"id"`
	Amount       *int64  `json:"amount"`
	Bonus        *int64  `json:"bonus"`
	IOSProductID *string `json:"ios_product_id"`
	IsActive     *bool   `json:"is_active"`
	SortOrder    *int    `json:"sort_order"`
}

func (s *SubscriptionService) AdminListTopupPackages() ([]model.TopupPackage, error) {
	var rows []model.TopupPackage
	err := s.db.Order("tp_sort ASC, tp_amount ASC").Find(&rows).Error
	return rows, err
}

func applyTopupInput(p *model.TopupPackage, in TopupPackageInput) error {
	if in.Amount != nil {
		p.Amount = *in.Amount
	}
	if in.Bonus != nil {
		p.Bonus = *in.Bonus
	}
	if in.IOSProductID != nil {
		p.IOSProductID = strings.TrimSpace(*in.IOSProductID)
	}
	if in.IsActive != nil {
		p.IsActive = *in.IsActive
	}
	if in.SortOrder != nil {
		p.SortOrder = *in.SortOrder
	}
	switch {
	case p.Amount < 10_000 || p.Amount > 100_000_000:
		return errors.New("nominal top up harus Rp 10.000 – Rp 100.000.000")
	case p.Bonus < 0 || p.Bonus > p.Amount:
		return errors.New("bonus tidak boleh minus atau melebihi nominal")
	case p.IOSProductID == "":
		return errors.New("ID produk App Store wajib diisi")
	}
	return nil
}

func (s *SubscriptionService) AdminCreateTopupPackage(in TopupPackageInput) (*model.TopupPackage, error) {
	id := strings.TrimSpace(in.ID)
	if id == "" || len(id) > 50 || strings.ContainsAny(id, " /") {
		return nil, errors.New("ID paket wajib diisi, tanpa spasi")
	}
	p := model.TopupPackage{ID: id, IsActive: true, IOSProductID: "id.piposmart.pro." + id}
	if err := applyTopupInput(&p, in); err != nil {
		return nil, err
	}
	if err := s.db.Create(&p).Error; err != nil {
		if isDuplicateKey(err) {
			return nil, errors.New("ID paket atau ID produk App Store sudah dipakai")
		}
		return nil, err
	}
	return &p, nil
}

func (s *SubscriptionService) AdminUpdateTopupPackage(id string, in TopupPackageInput) (*model.TopupPackage, error) {
	var p model.TopupPackage
	if err := s.db.Where("tp_id = ?", id).First(&p).Error; err != nil {
		return nil, ErrTopupPackageUnknown
	}
	if err := applyTopupInput(&p, in); err != nil {
		return nil, err
	}
	if err := s.db.Save(&p).Error; err != nil {
		if isDuplicateKey(err) {
			return nil, errors.New("ID produk App Store sudah dipakai paket lain")
		}
		return nil, err
	}
	return &p, nil
}

type AdminWalletRow struct {
	OwnerID     uint       `json:"owner_id"`
	OwnerNama   string     `json:"owner_nama"`
	OwnerEmail  string     `json:"owner_email"`
	Balance     int64      `json:"balance"`
	OutletCount int64      `json:"outlet_count"`
	UpdatedAt   *time.Time `json:"updated_at"`
}

// AdminListWallets: owner yang punya dompet (atau cocok pencarian), saldo terbesar dulu.
func (s *SubscriptionService) AdminListWallets(search string, page, limit int) ([]AdminWalletRow, int64, error) {
	if limit <= 0 || limit > 100 {
		limit = 20
	}
	if page <= 0 {
		page = 1
	}
	q := s.db.Table("ac_user u").Joins("LEFT JOIN pp_wallets w ON w.wl_owner = u.usr_id")
	if search = strings.TrimSpace(search); search != "" {
		like := "%" + search + "%"
		q = q.Where("u.usr_nama LIKE ? OR u.usr_email LIKE ?", like, like)
	} else {
		q = q.Where("w.wl_owner IS NOT NULL")
	}
	var total int64
	if err := q.Count(&total).Error; err != nil {
		return nil, 0, err
	}
	var rows []AdminWalletRow
	err := q.Select(`u.usr_id AS owner_id, u.usr_nama AS owner_nama, u.usr_email AS owner_email,
		COALESCE(w.wl_balance, 0) AS balance, w.wl_updated AS updated_at,
		(SELECT COUNT(*) FROM ac_outlet o WHERE o.ot_user = u.usr_id) AS outlet_count`).
		Order("balance DESC, u.usr_id DESC").Offset((page - 1) * limit).Limit(limit).Scan(&rows).Error
	return rows, total, err
}

func (s *SubscriptionService) AdminWalletEntries(owner uint, page, limit int) ([]model.WalletEntry, int64, error) {
	if limit <= 0 || limit > 100 {
		limit = 30
	}
	if page <= 0 {
		page = 1
	}
	q := s.db.Model(&model.WalletEntry{}).Where("we_owner = ?", owner)
	var total int64
	if err := q.Count(&total).Error; err != nil {
		return nil, 0, err
	}
	var rows []model.WalletEntry
	err := q.Order("we_id DESC").Offset((page - 1) * limit).Limit(limit).Find(&rows).Error
	return rows, total, err
}

// AdminAdjustWallet: koreksi saldo manual (+/-) dengan alasan wajib.
func (s *SubscriptionService) AdminAdjustWallet(owner uint, amount int64, note, actor string) (model.WalletEntry, error) {
	note = strings.TrimSpace(note)
	if amount == 0 {
		return model.WalletEntry{}, errors.New("nominal koreksi tidak boleh 0")
	}
	if note == "" {
		return model.WalletEntry{}, errors.New("alasan koreksi wajib diisi")
	}
	var u model.User
	if err := s.db.Select("usr_id").First(&u, owner).Error; err != nil {
		return model.WalletEntry{}, errors.New("owner tidak ditemukan")
	}
	e := model.WalletEntry{
		OwnerUserID: owner, Type: model.WalletEntryAdjust, Amount: amount,
		Ref: fmt.Sprintf("ADJUST-%d-%d", owner, s.now().UnixNano()), Note: truncateRunes(note, 255), Actor: actor,
	}
	err := s.db.Transaction(func(tx *gorm.DB) error { return s.walletMutateTx(tx, &e) })
	return e, err
}

func formatRupiah(n int64) string {
	neg := n < 0
	if neg {
		n = -n
	}
	s := fmt.Sprintf("%d", n)
	var b strings.Builder
	for i, c := range s {
		if i > 0 && (len(s)-i)%3 == 0 {
			b.WriteByte('.')
		}
		b.WriteRune(c)
	}
	if neg {
		return "-Rp " + b.String()
	}
	return "Rp " + b.String()
}
