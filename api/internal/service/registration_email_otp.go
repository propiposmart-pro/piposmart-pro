package service

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/json"
	"errors"
	"fmt"
	"math/big"
	"sync"
	"time"

	"piposmart/internal/thirdparty/fonnte"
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

// Bentuk JSON untuk disimpan di Redis.
type registrationCodeJSON struct {
	Code        string
	Issued      time.Time
	WindowStart time.Time
	Attempts    int
	Sends       int
}

func (c registrationCode) MarshalJSON() ([]byte, error) {
	return json.Marshal(registrationCodeJSON{c.code, c.issued, c.windowStart, c.attempts, c.sends})
}

func (c *registrationCode) UnmarshalJSON(data []byte) error {
	var j registrationCodeJSON
	if err := json.Unmarshal(data, &j); err != nil {
		return err
	}
	*c = registrationCode{j.Code, j.Issued, j.WindowStart, j.Attempts, j.Sends}
	return nil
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

var registrationIPMu sync.Mutex

func pruneRegistrationOTP(now time.Time) {
	for key, e := range registrationCodes.entries {
		if now.Sub(e.windowStart) >= registrationOTPWindow && now.Sub(e.issued) >= registrationOTPTTL {
			delete(registrationCodes.entries, key)
		}
	}
	registrationIPMu.Lock()
	defer registrationIPMu.Unlock()
	for ip, q := range registrationCodes.ips {
		if now.Sub(q.windowStart) >= registrationIPWindow {
			delete(registrationCodes.ips, ip)
		}
	}
}

// SendRegistrationEmailOTP mengirim kode 4 digit ke email. Dibatasi per email
// (cooldown, jumlah kirim dan percobaan per jendela) dan per IP pengirim.
// SendRegistrationEmailOTP mengirim kode pendaftaran ke email.
func SendRegistrationEmailOTP(email, ip string) error {
	return SendRegistrationOTP(email, ip, func(code string) error {
		_, err := resend.SendEmail(resend.SendEmailRequest{
			To:      email,
			Subject: "Kode verifikasi pendaftaran Piposmart Pro",
			HTML:    registrationOTPHTML(code),
			Text:    fmt.Sprintf("Kode verifikasi Anda adalah %s. Berlaku selama 5 menit. Jangan bagikan kode ini.", code),
		})
		return err
	})
}

// SendRegistrationWhatsAppOTP mengirim kode pendaftaran yang sama ke nomor
// WhatsApp yang sudah diverifikasi di langkah pertama pendaftaran.
func SendRegistrationWhatsAppOTP(email, phone, ip string) error {
	return SendRegistrationOTP(email, ip, func(code string) error {
		message := fmt.Sprintf("Kode verifikasi pendaftaran Piposmart Pro Anda: %s.\nBerlaku selama 5 menit.\n\n⚠️ PERINGATAN: Jangan beri tahu kode ini kepada siapa pun, termasuk pihak yang mengaku dari Piposmart Pro.", code)
		_, err := fonnte.SendWhatsApp(NormalizePhoneForOTP(phone), message)
		return err
	})
}

// SendRegistrationOTP membuat kode pendaftaran dan menyerahkannya ke deliver.
func SendRegistrationOTP(email, ip string, deliver func(code string) error) error {
	number, err := rand.Int(rand.Reader, big.NewInt(10000))
	if err != nil {
		return err
	}
	code := fmt.Sprintf("%04d", number.Int64())

	now := time.Now().Round(0)
	ipChecked := false
	var ipErr error
	err = updateRegistrationCode(email, func(entry registrationCode, ok bool) (registrationCode, registrationAction, error) {
		if !ok || now.Sub(entry.windowStart) >= registrationOTPWindow {
			entry = registrationCode{windowStart: now}
		}
		switch {
		case entry.attempts >= registrationOTPMaxAttempts || entry.sends >= registrationOTPMaxSends:
			return entry, registrationSkip, ErrRegistrationOTPLocked
		case !entry.issued.IsZero() && now.Sub(entry.issued) < registrationOTPCooldown:
			return entry, registrationSkip, ErrRegistrationOTPLimit
		}
		// Jatah IP hanya diambil sekali walau transaksi diulang.
		if !ipChecked {
			ipChecked, ipErr = true, takeRegistrationIPQuota(ip, now)
		}
		if ipErr != nil {
			return entry, registrationSkip, ipErr
		}
		entry.issued = now
		entry.code = ""
		entry.sends++
		return entry, registrationSave, nil
	})
	if err != nil {
		return err
	}

	err = deliver(code)
	if err != nil {
		return err
	}
	return updateRegistrationCode(email, func(e registrationCode, ok bool) (registrationCode, registrationAction, error) {
		if !ok || !e.issued.Equal(now) {
			return e, registrationSkip, nil
		}
		e.code = code
		return e, registrationSave, nil
	})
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
	valid := false
	err := updateRegistrationCode(email, func(entry registrationCode, ok bool) (registrationCode, registrationAction, error) {
		valid = false
		if !ok || entry.code == "" || entry.attempts >= registrationOTPMaxAttempts || time.Since(entry.issued) >= registrationOTPTTL {
			return entry, registrationSkip, nil
		}
		entry.attempts++
		if subtle.ConstantTimeCompare([]byte(entry.code), []byte(code)) != 1 {
			return entry, registrationSave, nil
		}
		valid = true
		return entry, registrationDelete, nil
	})
	return err == nil && valid
}
