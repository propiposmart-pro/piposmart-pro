// Package midtrans membungkus Snap API (membuat transaksi) dan Core API
// (cek status) Midtrans untuk pembayaran membership langsung.
package midtrans

import (
	"bytes"
	"crypto/sha512"
	"crypto/subtle"
	"encoding/hex"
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

// ErrNotConfigured dikembalikan bila MIDTRANS_SERVER_KEY kosong.
var ErrNotConfigured = errors.New("Midtrans belum dikonfigurasi (MIDTRANS_SERVER_KEY kosong)")

type Client struct {
	serverKey    string
	isProduction bool
	snapBaseURL  string
	apiBaseURL   string
	http         *http.Client
}

func NewFromEnv() *Client {
	prod := strings.EqualFold(strings.TrimSpace(config.GetEnv("MIDTRANS_IS_PRODUCTION", "false")), "true")
	snap, api := "https://app.sandbox.midtrans.com", "https://api.sandbox.midtrans.com"
	if prod {
		snap, api = "https://app.midtrans.com", "https://api.midtrans.com"
	}
	return &Client{
		serverKey:    strings.TrimSpace(config.GetEnv("MIDTRANS_SERVER_KEY", "")),
		isProduction: prod,
		snapBaseURL:  snap,
		apiBaseURL:   api,
		http:         &http.Client{Timeout: 15 * time.Second},
	}
}

func (c *Client) Configured() bool { return c != nil && c.serverKey != "" }

type Item struct {
	ID       string `json:"id"`
	Price    int64  `json:"price"`
	Quantity int    `json:"quantity"`
	Name     string `json:"name"`
}

type Customer struct {
	FirstName string `json:"first_name,omitempty"`
	Email     string `json:"email,omitempty"`
	Phone     string `json:"phone,omitempty"`
}

type SnapRequest struct {
	OrderID     string
	GrossAmount int64
	Items       []Item
	Customer    Customer
	ExpiryHours int
	FinishURL   string
}

type SnapResponse struct {
	Token       string `json:"token"`
	RedirectURL string `json:"redirect_url"`
}

// CreateSnap membuat transaksi Snap dan mengembalikan token + URL pembayaran.
func (c *Client) CreateSnap(r SnapRequest) (SnapResponse, error) {
	if !c.Configured() {
		return SnapResponse{}, ErrNotConfigured
	}
	body := map[string]interface{}{
		"transaction_details": map[string]interface{}{"order_id": r.OrderID, "gross_amount": r.GrossAmount},
		"item_details":        r.Items,
		"customer_details":    r.Customer,
	}
	if r.ExpiryHours > 0 {
		body["expiry"] = map[string]interface{}{"unit": "hours", "duration": r.ExpiryHours}
	}
	if r.FinishURL != "" {
		body["callbacks"] = map[string]string{"finish": r.FinishURL}
	}
	raw, _ := json.Marshal(body)
	req, err := http.NewRequest(http.MethodPost, c.snapBaseURL+"/snap/v1/transactions", bytes.NewReader(raw))
	if err != nil {
		return SnapResponse{}, err
	}
	c.auth(req)
	req.Header.Set("Content-Type", "application/json")
	respBody, status, err := c.do(req)
	if err != nil {
		return SnapResponse{}, err
	}
	if status != http.StatusCreated && status != http.StatusOK {
		return SnapResponse{}, fmt.Errorf("Midtrans merespons %d: %s", status, truncate(respBody, 300))
	}
	var out SnapResponse
	if err := json.Unmarshal([]byte(respBody), &out); err != nil || out.Token == "" {
		return SnapResponse{}, errors.New("respons Snap Midtrans tidak valid")
	}
	return out, nil
}

// Status adalah bagian penting dari respons status / notifikasi Midtrans.
type Status struct {
	OrderID           string `json:"order_id"`
	StatusCode        string `json:"status_code"`
	GrossAmount       string `json:"gross_amount"`
	SignatureKey      string `json:"signature_key"`
	TransactionStatus string `json:"transaction_status"`
	FraudStatus       string `json:"fraud_status"`
	PaymentType       string `json:"payment_type"`
	TransactionID     string `json:"transaction_id"`
}

// GetStatus mengambil status transaksi langsung dari Midtrans. Dipakai agar
// keputusan aktivasi tidak hanya bergantung pada isi notifikasi.
func (c *Client) GetStatus(orderID string) (Status, string, error) {
	if !c.Configured() {
		return Status{}, "", ErrNotConfigured
	}
	req, err := http.NewRequest(http.MethodGet, c.apiBaseURL+"/v2/"+url.PathEscape(orderID)+"/status", nil)
	if err != nil {
		return Status{}, "", err
	}
	c.auth(req)
	body, status, err := c.do(req)
	if err != nil {
		return Status{}, body, err
	}
	if status != http.StatusOK {
		return Status{}, body, fmt.Errorf("Midtrans merespons %d", status)
	}
	var st Status
	if err := json.Unmarshal([]byte(body), &st); err != nil {
		return Status{}, body, errors.New("respons status Midtrans tidak valid")
	}
	return st, body, nil
}

// VerifySignature memeriksa signature_key notifikasi:
// SHA512(order_id + status_code + gross_amount + server_key).
func (c *Client) VerifySignature(s Status) bool {
	if !c.Configured() || s.SignatureKey == "" {
		return false
	}
	sum := sha512.Sum512([]byte(s.OrderID + s.StatusCode + s.GrossAmount + c.serverKey))
	expected := hex.EncodeToString(sum[:])
	return subtle.ConstantTimeCompare([]byte(expected), []byte(strings.ToLower(s.SignatureKey))) == 1
}

// IsPaid: settlement, atau capture kartu yang lolos fraud check.
func (s Status) IsPaid() bool {
	switch s.TransactionStatus {
	case "settlement":
		return true
	case "capture":
		return s.FraudStatus == "" || s.FraudStatus == "accept"
	}
	return false
}

// IsFailed: transaksi tidak akan dibayar lagi.
func (s Status) IsFailed() bool {
	switch s.TransactionStatus {
	case "deny", "cancel", "expire", "failure":
		return true
	}
	return false
}

func (c *Client) auth(req *http.Request) {
	req.SetBasicAuth(c.serverKey, "")
	req.Header.Set("Accept", "application/json")
}

func (c *Client) do(req *http.Request) (string, int, error) {
	resp, err := c.http.Do(req)
	if err != nil {
		return "", 0, fmt.Errorf("gagal menghubungi Midtrans: %w", err)
	}
	defer resp.Body.Close()
	b, _ := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	return string(b), resp.StatusCode, nil
}

func truncate(s string, n int) string {
	if len(s) <= n {
		return s
	}
	return s[:n]
}
