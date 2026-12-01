package service

import (
	"crypto/rand"
	"crypto/subtle"
	"errors"
	"fmt"
	"math/big"
	"sync"
	"time"

	"piposmart/internal/thirdparty/resend"
)

var ErrRegistrationOTPLimit = errors.New("tunggu 30 detik sebelum meminta kode baru")

type registrationCode struct {
	code     string
	issued   time.Time
	attempts int
}

var registrationCodes = struct {
	sync.Mutex
	entries map[string]registrationCode
}{entries: make(map[string]registrationCode)}

func SendRegistrationEmailOTP(email string) error {
	number, err := rand.Int(rand.Reader, big.NewInt(1000000))
	if err != nil {
		return err
	}
	code := fmt.Sprintf("%06d", number.Int64())
	registrationCodes.Lock()
	now := time.Now()
	for key, entry := range registrationCodes.entries {
		if now.Sub(entry.issued) >= 5*time.Minute {
			delete(registrationCodes.entries, key)
		}
	}
	if previous, ok := registrationCodes.entries[email]; (ok && now.Sub(previous.issued) < 30*time.Second) || len(registrationCodes.entries) >= 10000 {
		registrationCodes.Unlock()
		return ErrRegistrationOTPLimit
	}
	registrationCodes.entries[email] = registrationCode{issued: now}
	registrationCodes.Unlock()

	_, err = resend.SendEmail(resend.SendEmailRequest{
		To:      email,
		Subject: "Kode verifikasi pendaftaran Piposmart Pro",
		HTML:    registrationOTPHTML(code),
		Text:    fmt.Sprintf("Kode verifikasi Anda adalah %s. Berlaku selama 5 menit. Jangan bagikan kode ini.", code),
	})
	registrationCodes.Lock()
	defer registrationCodes.Unlock()
	if entry := registrationCodes.entries[email]; entry.issued == now && err == nil {
		entry.code = code
		registrationCodes.entries[email] = entry
	}
	return err
}

func registrationOTPHTML(code string) string {
	return fmt.Sprintf(`<!doctype html>
<html lang="id">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Verifikasi email Piposmart Pro</title></head>
<body style="margin:0;background:#f5f7fa;color:#10192d;font-family:Arial,sans-serif">
<table role="presentation" width="100%%" cellspacing="0" cellpadding="0" style="background:#f5f7fa">
  <tr><td align="center" style="padding:24px 12px">
    <table role="presentation" width="100%%" cellspacing="0" cellpadding="0" style="max-width:520px;background:#fff;border:1px solid #e5eaf0;border-radius:18px">
      <tr><td bgcolor="#90142e" style="padding:22px 24px;border-radius:17px 17px 0 0;color:#fff;font-size:18px;font-weight:bold">
        Piposmart <span style="font-size:11px;background:#fff;color:#90142e;border-radius:4px;padding:3px 6px">PRO</span>
      </td></tr>
      <tr><td style="padding:24px">
        <h1 style="margin:0 0 12px;font-size:25px;line-height:1.2">Verifikasi email Anda</h1>
        <p style="margin:0 0 20px;color:#52647c;font-size:15px;line-height:1.55">Masukkan kode ini di aplikasi untuk melanjutkan pendaftaran akun Piposmart Pro.</p>
        <table role="presentation" width="100%%" cellspacing="0" cellpadding="0">
          <tr><td align="center" bgcolor="#fff1f2" style="padding:16px 8px;border:1px solid #f7ccd4;border-radius:12px">
            <p style="margin:0 0 6px;color:#90142e;font-size:12px;font-weight:bold">Kode verifikasi</p>
            <p style="margin:0;color:#90142e;font-family:monospace;font-size:32px;font-weight:bold;letter-spacing:5px">%s</p>
          </td></tr>
        </table>
        <p style="margin:16px 0 6px;color:#263044;font-size:14px;line-height:1.5"><strong>Berlaku 5 menit.</strong> Jangan bagikan kode ini kepada siapa pun.</p>
        <p style="margin:0;color:#52647c;font-size:13px;line-height:1.5">Jika Anda tidak meminta kode ini, abaikan email ini.</p>
      </td></tr>
    </table>
  </td></tr>
</table>
</body></html>`, code)
}

func VerifyRegistrationEmailOTP(email, code string) bool {
	registrationCodes.Lock()
	defer registrationCodes.Unlock()
	entry, ok := registrationCodes.entries[email]
	if !ok || entry.code == "" || entry.attempts >= 5 || time.Since(entry.issued) >= 5*time.Minute {
		return false
	}
	entry.attempts++
	if subtle.ConstantTimeCompare([]byte(entry.code), []byte(code)) != 1 {
		registrationCodes.entries[email] = entry
		return false
	}
	entry.code = ""
	registrationCodes.entries[email] = entry
	return true
}
