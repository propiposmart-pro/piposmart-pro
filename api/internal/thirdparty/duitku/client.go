// Package duitku membungkus Duitku POP (membuat invoice) dan API cek status
// transaksi untuk pembayaran membership langsung. Semua signature memakai
// HMAC-SHA256 versi 2 (MD5/SHA256 polos sudah deprecated sejak April 2026).
package duitku

import (
	"bytes"
	"crypto/hmac"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"piposmart/internal/config"
)

// ErrNotConfigured dikembalikan bila merchant code, API key, atau URL
// callback Duitku belum diisi.
var ErrNotConfigured = errors.New("Duitku belum dikonfigurasi (DUITKU_MERCHANT_CODE / DUITKU_API_KEY / DUITKU_CALLBACK_URL kosong)")

type Client struct {
	merchantCode string
	apiKey       string
	isProduction bool
	callbackURL  string
	returnURL    string
	invoiceURL   string
	statusURL    string
	http         *http.Client
	now          func() time.Time
}

func NewFromEnv() *Client {
	prod := strings.EqualFold(strings.TrimSpace(config.GetEnv("DUITKU_IS_PRODUCTION", "false")), "true")
	invoice := "https://api-sandbox.duitku.com/api/merchant/createInvoice"
	status := "https://sandbox.duitku.com/webapi/api/merchant/transactionStatus"
	if prod {
		invoice = "https://api-prod.duitku.com/api/merchant/createInvoice"
		status = "https://passport.duitku.com/webapi/api/merchant/transactionStatus"
	}
	return &Client{
		merchantCode: strings.TrimSpace(config.GetEnv("DUITKU_MERCHANT_CODE", "")),
		apiKey:       strings.TrimSpace(config.GetEnv("DUITKU_API_KEY", "")),
		isProduction: prod,
		callbackURL:  strings.TrimSpace(config.GetEnv("DUITKU_CALLBACK_URL", "")),
		returnURL:    strings.TrimSpace(config.GetEnv("DUITKU_RETURN_URL", "https://piposmart.com")),
		invoiceURL:   invoice,
		statusURL:    status,
		http:         &http.Client{Timeout: 20 * time.Second},
		now:          time.Now,
	}
}

// Config untuk membuat Client tanpa env, mis. di test end-to-end dengan
// server Duitku tiruan. URL kosong memakai endpoint sandbox.
type Config struct {
	MerchantCode string
	APIKey       string
	CallbackURL  string
	ReturnURL    string
	InvoiceURL   string
	StatusURL    string
}

func New(cfg Config) *Client {
	c := &Client{
		merchantCode: cfg.MerchantCode,
		apiKey:       cfg.APIKey,
		callbackURL:  cfg.CallbackURL,
		returnURL:    cfg.ReturnURL,
		invoiceURL:   cfg.InvoiceURL,
		statusURL:    cfg.StatusURL,
		http:         &http.Client{Timeout: 20 * time.Second},
		now:          time.Now,
	}
	if c.invoiceURL == "" {
		c.invoiceURL = "https://api-sandbox.duitku.com/api/merchant/createInvoice"
	}
	if c.statusURL == "" {
		c.statusURL = "https://sandbox.duitku.com/webapi/api/merchant/transactionStatus"
	}
	return c
}

func (c *Client) Configured() bool {
	return c != nil && c.merchantCode != "" && c.apiKey != "" && c.callbackURL != ""
}

func (c *Client) IsProduction() bool { return c != nil && c.isProduction }

func (c *Client) hmacHex(s string) string {
	m := hmac.New(sha256.New, []byte(c.apiKey))
	m.Write([]byte(s))
	return hex.EncodeToString(m.Sum(nil))
}

type Item struct {
	Name     string `json:"name"`
	Price    int64  `json:"price"`
	Quantity int    `json:"quantity"`
}

type InvoiceRequest struct {
	OrderID       string
	Amount        int64
	ProductDetail string
	Email         string
	CustomerName  string
	Items         []Item
	ExpiryMinutes int
}

type InvoiceResponse struct {
	Reference     string `json:"reference"`
	PaymentURL    string `json:"paymentUrl"`
	StatusCode    string `json:"statusCode"`
	StatusMessage string `json:"statusMessage"`
}

// CreateInvoice membuat invoice POP dan mengembalikan reference + URL halaman
// pembayaran Duitku (pembeli memilih VA / QRIS / e-wallet di sana).
func (c *Client) CreateInvoice(r InvoiceRequest) (InvoiceResponse, error) {
	if !c.Configured() {
		return InvoiceResponse{}, ErrNotConfigured
	}
	body := map[string]interface{}{
		"paymentAmount":   r.Amount,
		"merchantOrderId": r.OrderID,
		"productDetails":  r.ProductDetail,
		"email":           r.Email,
		"customerVaName":  r.CustomerName,
		"itemDetails":     r.Items,
		"callbackUrl":     c.callbackURL,
		"returnUrl":       c.returnURL,
	}
	if r.ExpiryMinutes > 0 {
		body["expiryPeriod"] = r.ExpiryMinutes
	}
	raw, err := minifiedJSON(body)
	if err != nil {
		return InvoiceResponse{}, err
	}
	ts := strconv.FormatInt(c.now().UnixMilli(), 10)
	bodyHash := sha256.Sum256(raw)
	sig := c.hmacHex(c.merchantCode + ts + hex.EncodeToString(bodyHash[:]))

	req, err := http.NewRequest(http.MethodPost, c.invoiceURL, bytes.NewReader(raw))
	if err != nil {
		return InvoiceResponse{}, err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	req.Header.Set("x-duitku-timestamp", ts)
	req.Header.Set("x-duitku-signature", sig)
	req.Header.Set("x-duitku-merchantcode", c.merchantCode)
	req.Header.Set("x-duitku-signature-version", "2")

	respBody, status, err := c.do(req)
	if err != nil {
		return InvoiceResponse{}, err
	}
	var out InvoiceResponse
	_ = json.Unmarshal([]byte(respBody), &out)
	if status != http.StatusOK || out.StatusCode != "00" || out.Reference == "" || out.PaymentURL == "" {
		return InvoiceResponse{}, fmt.Errorf("Duitku merespons %d: %s", status, truncate(respBody, 300))
	}
	return out, nil
}

// Callback adalah isi notifikasi pembayaran (x-www-form-urlencoded).
type Callback struct {
	MerchantCode     string
	Amount           string // nilai mentah, dipakai apa adanya untuk signature
	MerchantOrderID  string
	PaymentCode      string
	ResultCode       string
	Reference        string
	PublisherOrderID string
	Signature        string
}

// VerifyCallback memeriksa signature callback versi 2:
// HMAC_SHA256(merchantCode + amount + merchantOrderId + reference +
// paymentCode + resultCode + publisherOrderId, apiKey).
func (c *Client) VerifyCallback(cb Callback) bool {
	if !c.Configured() || cb.Signature == "" || cb.MerchantCode != c.merchantCode {
		return false
	}
	expected := c.hmacHex(cb.MerchantCode + cb.Amount + cb.MerchantOrderID + cb.Reference +
		cb.PaymentCode + cb.ResultCode + cb.PublisherOrderID)
	return subtle.ConstantTimeCompare([]byte(expected), []byte(strings.ToLower(cb.Signature))) == 1
}

// Status adalah respons cek status transaksi.
type Status struct {
	MerchantOrderID string `json:"merchantOrderId"`
	Reference       string `json:"reference"`
	Amount          string `json:"amount"`
	StatusCode      string `json:"statusCode"`
	StatusMessage   string `json:"statusMessage"`
}

// IsPaid: 00 = sukses.
func (s Status) IsPaid() bool { return s.StatusCode == "00" }

// IsFailed: 02 = gagal / kedaluwarsa. 01 masih diproses.
func (s Status) IsFailed() bool { return s.StatusCode == "02" }

// AmountInt mengubah nominal ("100000" atau "100000.00") ke rupiah bulat.
func (s Status) AmountInt() (int64, bool) {
	f, err := strconv.ParseFloat(strings.TrimSpace(s.Amount), 64)
	if err != nil {
		return 0, false
	}
	return int64(f), true
}

// GetStatus mengambil status transaksi langsung dari Duitku, supaya aktivasi
// tidak hanya bergantung pada isi callback. Duitku membatasi frekuensi API
// ini, jadi jangan dipanggil berulang dari cron.
func (c *Client) GetStatus(orderID string) (Status, string, error) {
	if !c.Configured() {
		return Status{}, "", ErrNotConfigured
	}
	raw, _ := json.Marshal(map[string]string{
		"merchantCode":    c.merchantCode,
		"merchantOrderId": orderID,
		"signature":       c.hmacHex(c.merchantCode + orderID),
	})
	req, err := http.NewRequest(http.MethodPost, c.statusURL, bytes.NewReader(raw))
	if err != nil {
		return Status{}, "", err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	body, status, err := c.do(req)
	if err != nil {
		return Status{}, body, err
	}
	if status != http.StatusOK {
		return Status{}, body, fmt.Errorf("Duitku merespons %d", status)
	}
	var st Status
	if err := json.Unmarshal([]byte(body), &st); err != nil || st.StatusCode == "" {
		return Status{}, body, errors.New("respons status Duitku tidak valid")
	}
	return st, body, nil
}

// minifiedJSON menghasilkan JSON tanpa spasi dan tanpa escape HTML, sama
// persis dengan byte yang dikirim (dan di-hash untuk signature).
func minifiedJSON(v interface{}) ([]byte, error) {
	var buf bytes.Buffer
	enc := json.NewEncoder(&buf)
	enc.SetEscapeHTML(false)
	if err := enc.Encode(v); err != nil {
		return nil, err
	}
	return bytes.TrimRight(buf.Bytes(), "\n"), nil
}

func (c *Client) do(req *http.Request) (string, int, error) {
	resp, err := c.http.Do(req)
	if err != nil {
		return "", 0, fmt.Errorf("gagal menghubungi Duitku: %w", err)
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
