// Package revenuecat membungkus REST API v1 RevenueCat yang dipakai backend
// untuk memverifikasi pembelian store sebelum memberi masa aktif outlet.
package revenuecat

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	"piposmart/internal/config"
)

const defaultBaseURL = "https://api.revenuecat.com/v1"

// ErrNotConfigured dikembalikan bila REVENUECAT_SECRET_API_KEY kosong.
var ErrNotConfigured = errors.New("RevenueCat belum dikonfigurasi (REVENUECAT_SECRET_API_KEY kosong)")

// AppUserIDForOwner adalah app_user_id yang wajib dipakai app di
// Purchases.logIn(). Pembelian per outlet diikat lewat outlet_id di backend.
func AppUserIDForOwner(ownerUserID uint) string {
	return fmt.Sprintf("owner_%d", ownerUserID)
}

// Transaction adalah satu pembelian non-subscription (consumable /
// non-renewing) dari respons GET /subscribers/{id}.
type Transaction struct {
	ID                 string    `json:"id"`
	StoreTransactionID string    `json:"store_transaction_id"`
	Store              string    `json:"store"`
	IsSandbox          bool      `json:"is_sandbox"`
	PurchaseDate       time.Time `json:"purchase_date"`
	ProductID          string    `json:"-"`
}

type subscriberResponse struct {
	Subscriber struct {
		NonSubscriptions map[string][]Transaction `json:"non_subscriptions"`
	} `json:"subscriber"`
}

type Client struct {
	baseURL   string
	secretKey string
	http      *http.Client
}

func NewFromEnv() *Client {
	return &Client{
		baseURL:   strings.TrimRight(config.GetEnv("REVENUECAT_API_BASE_URL", defaultBaseURL), "/"),
		secretKey: strings.TrimSpace(config.GetEnv("REVENUECAT_SECRET_API_KEY", "")),
		http:      &http.Client{Timeout: 15 * time.Second},
	}
}

// FindTransaction mencari pembelian productID milik appUserID dengan
// transactionID (boleh RevenueCat id atau store transaction id).
// Mengembalikan transaksi beserta body mentah untuk audit.
func (c *Client) FindTransaction(appUserID, productID, transactionID string) (*Transaction, string, error) {
	if c.secretKey == "" {
		return nil, "", ErrNotConfigured
	}
	req, err := http.NewRequest(http.MethodGet, c.baseURL+"/subscribers/"+url.PathEscape(appUserID), nil)
	if err != nil {
		return nil, "", err
	}
	req.Header.Set("Authorization", "Bearer "+c.secretKey)
	req.Header.Set("Accept", "application/json")

	resp, err := c.http.Do(req)
	if err != nil {
		return nil, "", fmt.Errorf("gagal menghubungi RevenueCat: %w", err)
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(io.LimitReader(resp.Body, 2<<20))
	if resp.StatusCode != http.StatusOK {
		return nil, string(body), fmt.Errorf("RevenueCat merespons %d", resp.StatusCode)
	}

	var parsed subscriberResponse
	if err := json.Unmarshal(body, &parsed); err != nil {
		return nil, string(body), fmt.Errorf("respons RevenueCat tidak valid: %w", err)
	}
	for _, tx := range parsed.Subscriber.NonSubscriptions[productID] {
		if tx.ID == transactionID || tx.StoreTransactionID == transactionID {
			tx.ProductID = productID
			return &tx, string(body), nil
		}
	}
	return nil, string(body), errors.New("transaksi tidak ditemukan di RevenueCat untuk akun ini")
}
