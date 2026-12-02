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

var (
	// ErrRegistrationOTPLimit: email yang sama minta kode lagi < 30 detik.
	ErrRegistrationOTPLimit = errors.New("tunggu 30 detik sebelum meminta kode baru")
	// ErrRegistrationOTPLocked: terlalu banyak percobaan untuk satu email.
	ErrRegistrationOTPLocked = errors.New("terlalu banyak percobaan, coba lagi nanti")
	// ErrRegistrationOTPIPLimit: satu IP meminta terlalu banyak kode.
	ErrRegistrationOTPIPLimit = errors.New("terlalu banyak permintaan kode dari jaringan ini")
)

const (
	registrationOTPTTL      = 5 * time.Minute
	registrationOTPCooldown = 30 * time.Second
	// Jatah percobaan per email dihitung per jendela, tidak di-reset saat
	// kirim ulang, supaya kode 4 digit tidak bisa ditebak dengan terus
	// meminta kode baru.
	registrationOTPWindow      = 30 * time.Minute
	registrationOTPMaxAttempts = 10
	registrationOTPMaxSends    = 5
	registrationIPWindow       = 15 * time.Minute
	registrationIPMaxSends     = 10
)

type registrationCode struct {
	code        string
	issued      time.Time
	windowStart time.Time
	attempts    int
	sends       int
}

type ipQuota struct {
	windowStart time.Time
	sends       int
}

var registrationCodes = struct {
	sync.Mutex
	entries map[string]registrationCode
	ips     map[string]ipQuota
}{entries: make(map[string]registrationCode), ips: make(map[string]ipQuota)}

func pruneRegistrationOTP(now time.Time) {
	for key, e := range registrationCodes.entries {
		if now.Sub(e.windowStart) >= registrationOTPWindow && now.Sub(e.issued) >= registrationOTPTTL {
			delete(registrationCodes.entries, key)
		}
	}
	for ip, q := range registrationCodes.ips {
		if now.Sub(q.windowStart) >= registrationIPWindow {
			delete(registrationCodes.ips, ip)
		}
	}
}

// SendRegistrationEmailOTP mengirim kode 4 digit ke email. Dibatasi per email
// (cooldown, jumlah kirim dan percobaan per jendela) dan per IP pengirim.
func SendRegistrationEmailOTP(email, ip string) error {
	number, err := rand.Int(rand.Reader, big.NewInt(10000))
	if err != nil {
		return err
	}
	code := fmt.Sprintf("%04d", number.Int64())

	registrationCodes.Lock()
	now := time.Now()
	pruneRegistrationOTP(now)

	entry, ok := registrationCodes.entries[email]
	if !ok || now.Sub(entry.windowStart) >= registrationOTPWindow {
		entry = registrationCode{windowStart: now}
	}
	switch {
	case entry.attempts >= registrationOTPMaxAttempts || entry.sends >= registrationOTPMaxSends:
		registrationCodes.Unlock()
		return ErrRegistrationOTPLocked
	case !entry.issued.IsZero() && now.Sub(entry.issued) < registrationOTPCooldown:
		registrationCodes.Unlock()
		return ErrRegistrationOTPLimit
	}

	q, ok := registrationCodes.ips[ip]
	if !ok || now.Sub(q.windowStart) >= registrationIPWindow {
		q = ipQuota{windowStart: now}
	}
	if q.sends >= registrationIPMaxSends {
		registrationCodes.Unlock()
		return ErrRegistrationOTPIPLimit
	}
	q.sends++
	registrationCodes.ips[ip] = q

	entry.issued = now
	entry.code = ""
	entry.sends++
	registrationCodes.entries[email] = entry
	registrationCodes.Unlock()

	_, err = resend.SendEmail(resend.SendEmailRequest{
		To:      email,
		Subject: "Kode verifikasi pendaftaran Piposmart Pro",
		HTML:    registrationOTPHTML(code),
		Text:    fmt.Sprintf("Kode verifikasi Anda adalah %s. Berlaku selama 5 menit. Jangan bagikan kode ini.", code),
	})
	registrationCodes.Lock()
	defer registrationCodes.Unlock()
	if e, ok := registrationCodes.entries[email]; ok && e.issued.Equal(now) && err == nil {
		e.code = code
		registrationCodes.entries[email] = e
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
	if !ok || entry.code == "" || entry.attempts >= registrationOTPMaxAttempts || time.Since(entry.issued) >= registrationOTPTTL {
		return false
	}
	entry.attempts++
	if subtle.ConstantTimeCompare([]byte(entry.code), []byte(code)) != 1 {
		registrationCodes.entries[email] = entry
		return false
	}
	delete(registrationCodes.entries, email)
	return true
}
