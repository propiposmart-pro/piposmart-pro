package service

import (
	"errors"
	"fmt"
	"strings"

	"piposmart/internal/model"
	"piposmart/internal/notifier"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// RevenueCatEvent adalah bagian webhook RevenueCat yang kita pakai.
type RevenueCatEvent struct {
	ID                    string `json:"id"`
	Type                  string `json:"type"`
	ProductID             string `json:"product_id"`
	TransactionID         string `json:"transaction_id"`
	OriginalTransactionID string `json:"original_transaction_id"`
	AppUserID             string `json:"app_user_id"`
	CancelReason          string `json:"cancel_reason"`
	Environment           string `json:"environment"`
}

// HandleRevenueCatEvent memproses webhook RevenueCat. Hanya CANCELLATION
// (refund Apple) yang ditangani:
//   - top up saldo: saldo dikurangi sebesar yang dulu masuk (nominal + bonus),
//     paling banyak sebesar saldo yang tersisa; kekurangannya dilaporkan ke admin.
//   - membership: tidak diubah otomatis, admin dikabari untuk diperiksa.
//
// Aman dipanggil berulang: debit refund memakai ref unik per transaksi.
func (s *SubscriptionService) HandleRevenueCatEvent(ev RevenueCatEvent) (string, error) {
	if !strings.EqualFold(ev.Type, "CANCELLATION") {
		return "ignored", nil
	}
	ids := uniqueNonEmpty(ev.TransactionID, ev.OriginalTransactionID)
	if len(ids) == 0 {
		return "ignored", nil
	}
	var pkg model.TopupPackage
	if ev.ProductID != "" && s.db.Where("tp_ios_product_id = ?", ev.ProductID).First(&pkg).Error == nil {
		return s.refundTopupIAP(ids, ev)
	}
	var purchase model.SubscriptionPurchase
	if err := s.db.Where("sp_transaction_id IN ?", ids).First(&purchase).Error; err == nil {
		notifier.SendWhatsAppGroupAsync(fmt.Sprintf(
			"↩️ *Refund App Store (membership)*\nTransaksi: %s\nProduk: %s\nOutlet: %s\nMasa aktif tidak diubah otomatis, mohon periksa di admin.",
			purchase.TransactionID, ev.ProductID, purchase.OutletID))
		return "membership_reported", nil
	}
	return "unknown_transaction", nil
}

func (s *SubscriptionService) refundTopupIAP(ids []string, ev RevenueCatEvent) (string, error) {
	var credits []model.WalletEntry
	refs := make([]string, 0, len(ids)*2)
	for _, id := range ids {
		refs = append(refs, "IAP-"+id, "IAP-"+id+"-BONUS")
	}
	if err := s.db.Where("we_ref IN ?", refs).Find(&credits).Error; err != nil {
		return "", err
	}
	if len(credits) == 0 {
		return "unknown_transaction", nil
	}
	owner := credits[0].OwnerUserID
	baseRef := strings.TrimSuffix(credits[0].Ref, "-BONUS")
	var credited int64
	for _, c := range credits {
		if c.OwnerUserID == owner && strings.TrimSuffix(c.Ref, "-BONUS") == baseRef {
			credited += c.Amount
		}
	}
	refundRef := "REFUND-" + baseRef
	var done int64
	if err := s.db.Model(&model.WalletEntry{}).Where("we_ref = ?", refundRef).Count(&done).Error; err != nil {
		return "", err
	}
	if done > 0 {
		return "already_refunded", nil
	}
	var debited int64
	err := s.db.Transaction(func(tx *gorm.DB) error {
		var w model.Wallet
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("wl_owner = ?", owner).First(&w).Error; err != nil {
			return err
		}
		debited = credited
		if w.Balance < debited {
			debited = w.Balance
		}
		if debited <= 0 {
			return nil
		}
		return s.walletMutateTx(tx, &model.WalletEntry{
			OwnerUserID: owner, Type: model.WalletEntryRefund, Amount: -debited,
			Ref: refundRef, OutletID: credits[0].OutletID,
			Note:  "Refund App Store top up " + formatRupiah(credited),
			Actor: "revenuecat",
		})
	})
	if errors.Is(err, errWalletRefUsed) {
		return "already_refunded", nil
	}
	if err != nil {
		return "", err
	}
	short := credited - debited
	msg := fmt.Sprintf("↩️ *Refund App Store (top up saldo)*\nTransaksi: %s\nOwner: %d\nSaldo yang masuk dulu: Rp %s\nSaldo dikurangi: Rp %s",
		strings.TrimPrefix(baseRef, "IAP-"), owner, notifier.FormatRupiah(float64(credited)), notifier.FormatRupiah(float64(debited)))
	if short > 0 {
		msg += fmt.Sprintf("\n⚠️ Saldo kurang Rp %s (sudah terpakai). Mohon ditindaklanjuti.", notifier.FormatRupiah(float64(short)))
	}
	notifier.SendWhatsAppGroupAsync(msg)
	if debited > 0 {
		s.notifyWallet(owner, credits[0].OutletID,
			"Saldo dikurangi "+formatRupiah(debited)+" karena pembelian top up di App Store di-refund.")
	}
	return "topup_refunded", nil
}

func uniqueNonEmpty(vals ...string) []string {
	seen := map[string]bool{}
	out := []string{}
	for _, v := range vals {
		v = strings.TrimSpace(v)
		if v != "" && !seen[v] {
			seen[v] = true
			out = append(out, v)
		}
	}
	return out
}
