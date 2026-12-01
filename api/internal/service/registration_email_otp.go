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
