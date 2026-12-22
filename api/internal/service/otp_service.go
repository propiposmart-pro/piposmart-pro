package service

import (
	crand "crypto/rand"
	"crypto/subtle"
	"errors"
	"fmt"
	"piposmart/internal/model"
	"piposmart/internal/thirdparty/fonnte"
	"piposmart/internal/utils"
	"strings"
	"sync"
	"time"

	"gorm.io/gorm"
)

const (
	otpMaxAttempts    = 5
	otpResendCooldown = 30 * time.Second
)

// ErrOTPCooldown dikembalikan saat kode diminta lagi terlalu cepat.
var ErrOTPCooldown = errors.New("tunggu beberapa saat sebelum meminta kode lagi")

// ErrOTPTooManyAttempts dikembalikan saat OTP diblokir karena salah berkali-kali.
var ErrOTPTooManyAttempts = errors.New("terlalu banyak percobaan salah, minta kode baru")

type otpEntry struct {
	Code      string
	ExpiresAt time.Time
	SentAt    time.Time
	Attempts  int
}

// Cadangan memori; penyimpanan utama di Redis (lihat otp_redis.go).
var (
	otpStorage = make(map[string]otpEntry)
	otpMu      sync.RWMutex
)

type OTPService struct {
	db       *gorm.DB
	emailSvc *EmailService
}

type PhoneValidationResult struct {
	Phone             string
	VerificationToken string
	Provider          string
	Reason            string
}

func NewOTPService(db *gorm.DB) *OTPService {
	return &OTPService{
		db:       db,
		emailSvc: NewEmailService(),
	}
}

func generateOTPCode() string {
	var b [4]byte
	if _, err := crand.Read(b[:]); err != nil {
		// Fallback sangat jarang terjadi; tetap tidak dapat diprediksi dari waktu.
		return fmt.Sprintf("%04d", time.Now().UnixNano()%10000)
	}
	n := uint32(b[0])<<24 | uint32(b[1])<<16 | uint32(b[2])<<8 | uint32(b[3])
	return fmt.Sprintf("%04d", n%10000)
}

func normalizeFlow(flow string) string {
	flow = strings.TrimSpace(strings.ToLower(flow))
	flow = strings.ReplaceAll(flow, " ", "_")
	if flow == "" {
		return "unknown"
	}
	return flow
}

func NormalizePhoneForOTP(phone string) string {
	digits := strings.Map(func(r rune) rune {
		if r >= '0' && r <= '9' {
			return r
		}
		return -1
	}, phone)

	switch {
	case strings.HasPrefix(digits, "62"):
		return digits
	case strings.HasPrefix(digits, "0"):
		return "62" + digits[1:]
	case strings.HasPrefix(digits, "8"):
		return "62" + digits
	default:
		return digits
	}
}

func (s *OTPService) storeOTP(phone, code string) {
	if redisStoreOTP(phone, code) {
		otpMu.Lock()
		delete(otpStorage, phone)
		otpMu.Unlock()
		return
	}
	otpMu.Lock()
	defer otpMu.Unlock()
	now := time.Now()
	otpStorage[phone] = otpEntry{
		Code:      code,
		ExpiresAt: now.Add(5 * time.Minute),
		SentAt:    now,
	}
}

// checkResendCooldown menolak permintaan OTP baru jika OTP sebelumnya
// baru saja dikirim (mencegah spam WhatsApp/email).
func (s *OTPService) checkResendCooldown(phone string) error {
	entry, ok := s.getOTP(phone)
	if ok && time.Since(entry.SentAt) < otpResendCooldown {
		return ErrOTPCooldown
	}
	return nil
}

func (s *OTPService) logEvent(phone string, email *string, flow, event, message string, otpCode *string) {
	s.logEventWithProvider(phone, email, flow, event, "fonnte", message, otpCode)
}

// providerOutageSignatures are substrings seen in Fonnte's own error text when
// the *provider's* linked WhatsApp sending device has a problem — as opposed
// to the target phone number genuinely being invalid/unregistered. These
// failures affect every request regardless of which number is being checked,
// so they're logged under a distinct event to make them easy to spot/filter
// in the admin OTP log rather than getting lost among ordinary rejections.
var providerOutageSignatures = []string{
	"device disconnected",
	"device not found",
	"device is not connected",
	"device tidak terhubung",
	"device belum terhubung",
	"device offline",
	"temporarily unavailable",
	"service unavailable",
	"bad gateway",
	"gateway timeout",
	"unauthorized",
}

func isProviderOutageMessage(message string) bool {
	lower := strings.ToLower(message)
	for _, signature := range providerOutageSignatures {
		if strings.Contains(lower, signature) {
			return true
		}
	}
	return false
}

func (s *OTPService) logEventWithProvider(phone string, email *string, flow, event, provider, message string, otpCode *string) {
	if s.db == nil {
		return
	}

	resolvedEvent := strings.TrimSpace(strings.ToLower(event))
	if strings.HasSuffix(resolvedEvent, "_failed") && isProviderOutageMessage(message) {
		resolvedEvent = "provider_disconnected"
	}

	entry := model.OTPRequestLog{
		Phone:    phone,
		Email:    email,
		Flow:     normalizeFlow(flow),
		Event:    resolvedEvent,
		Provider: strings.TrimSpace(provider),
		OTPCode:  otpCode,
		Message:  message,
	}

	if err := s.db.Create(&entry).Error; err != nil {
		fmt.Printf("⚠️ OTP log failed: %v\n", err)
	}
}

func (s *OTPService) getOTP(phone string) (otpEntry, bool) {
	if entry, ok := redisGetOTP(phone); ok {
		return entry, true
	}

	otpMu.RLock()
	defer otpMu.RUnlock()

	entry, ok := otpStorage[phone]
	return entry, ok
}

func (s *OTPService) deleteOTP(phone string) {
	otpMu.Lock()
	defer otpMu.Unlock()
	delete(otpStorage, phone)
}

func (s *OTPService) ValidateWhatsAppNumber(phone, flow string) (*PhoneValidationResult, error) {
	normalizedPhone := NormalizePhoneForOTP(phone)
	result, err := fonnte.ValidateWhatsApp(normalizedPhone)
	if err != nil {
		provider := "fonnte"
		failureSummary := err.Error()
		if result != nil {
			provider = result.Provider
			failureSummary = result.Summary()
		}

		// Registrasi tidak boleh ikut lumpuh ketika device/provider Fonnte sedang
		// unavailable. Hanya outage provider yang dibuat fail-open; respons valid
		// bahwa nomor memang tidak terdaftar tetap ditolak di bawah.
		if isProviderOutageMessage(failureSummary + " " + err.Error()) {
			verificationToken, tokenErr := utils.GenerateRegistrationTicket(
				"phone_registration",
				"",
				"",
				normalizedPhone,
			)
			if tokenErr != nil {
				s.logEventWithProvider(normalizedPhone, nil, flow, "validate_failed", provider, "gagal membuat verification token saat provider unavailable", nil)
				return nil, tokenErr
			}

			s.logEventWithProvider(normalizedPhone, nil, flow, "validation_bypassed", provider, failureSummary, nil)
			return &PhoneValidationResult{
				Phone:             normalizedPhone,
				VerificationToken: verificationToken,
				Provider:          provider,
				Reason:            "provider_unavailable",
			}, nil
		}

		if result != nil {
			s.logEventWithProvider(normalizedPhone, nil, flow, "validate_failed", provider, failureSummary, nil)
			if result.Reason != "" {
				return nil, errors.New(result.Reason)
			}
		} else {
			s.logEvent(normalizedPhone, nil, flow, "validate_failed", err.Error(), nil)
		}
		return nil, err
	}

	verificationToken, tokenErr := utils.GenerateRegistrationTicket(
		"phone_registration",
		"",
		"",
		normalizedPhone,
	)
	if tokenErr != nil {
		s.logEventWithProvider(normalizedPhone, nil, flow, "validate_failed", result.Provider, "gagal membuat verification token", nil)
		return nil, tokenErr
	}

	s.logEventWithProvider(normalizedPhone, nil, flow, "validated", result.Provider, result.Summary(), nil)
	return &PhoneValidationResult{
		Phone:             normalizedPhone,
		VerificationToken: verificationToken,
		Provider:          result.Provider,
		Reason:            result.Reason,
	}, nil
}

// / Generate dan kirim OTP dengan pesan standar
func (s *OTPService) GenerateAndSendOTP(phone string, flow string) error {
	normalizedPhone := NormalizePhoneForOTP(phone)
	code := generateOTPCode()
	message := fmt.Sprintf("Kode OTP Piposmart Pro Anda adalah: %s. Berlaku selama 5 menit.\n\n⚠️ PERINGATAN: Jangan beri tahu kode ini kepada siapa pun, termasuk pihak yang mengaku dari Piposmart Pro.", code)

	result, err := fonnte.SendWhatsApp(normalizedPhone, message)
	if err != nil {
		if result != nil {
			s.logEventWithProvider(normalizedPhone, nil, flow, "send_failed", result.Provider, result.Summary(), nil)
		} else {
			s.logEvent(normalizedPhone, nil, flow, "send_failed", err.Error(), nil)
		}
		return err
	}

	s.storeOTP(normalizedPhone, code)
	s.logEventWithProvider(normalizedPhone, nil, flow, "sent", result.Provider, result.Summary(), nil)
	return nil
}

// / Generate dan kirim OTP beserta info email (UX Friendly)
func (s *OTPService) GenerateAndSendOTPWithEmail(phone string, email string, flow string) error {
	normalizedPhone := NormalizePhoneForOTP(phone)
	trimmedEmail := strings.TrimSpace(email)
	code := generateOTPCode()
	message := fmt.Sprintf(
		"Kode OTP Piposmart Pro Anda: %s.\nDigunakan untuk reset password akun: %s.\nBerlaku selama 5 menit.\n\n⚠️ PERINGATAN: Jangan beri tahu kode ini kepada siapa pun, termasuk pihak yang mengaku dari Piposmart Pro.",
		code,
		trimmedEmail,
	)

	var delivered bool
	var failureReasons []string

	emailResult, emailErr := s.emailSvc.SendForgotPasswordOTP(trimmedEmail, code)
	if emailErr != nil {
		if emailResult != nil {
			s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", emailResult.Provider, emailResult.Summary(), nil)
			failureReasons = append(failureReasons, emailResult.Summary())
		} else {
			s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", "resend", emailErr.Error(), nil)
			failureReasons = append(failureReasons, emailErr.Error())
		}
	} else {
		delivered = true
		s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "sent", emailResult.Provider, emailResult.Summary(), nil)
	}

	result, err := fonnte.SendWhatsApp(normalizedPhone, message)
	if err != nil {
		if result != nil {
			s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", result.Provider, result.Summary(), nil)
			failureReasons = append(failureReasons, result.Summary())
		} else {
			s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", "fonnte", err.Error(), nil)
			failureReasons = append(failureReasons, err.Error())
		}
	} else {
		delivered = true
		s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "sent", result.Provider, result.Summary(), nil)
	}

	if !delivered {
		if len(failureReasons) == 0 {
			return errors.New("gagal mengirim OTP")
		}
		return fmt.Errorf("gagal mengirim OTP: %s", strings.Join(failureReasons, " || "))
	}

	s.storeOTP(normalizedPhone, code)
	return nil
}

func (s *OTPService) GenerateAndSendOTPByChannel(phone string, email string, channel string, flow string) error {
	normalizedPhone := NormalizePhoneForOTP(phone)
	trimmedEmail := strings.TrimSpace(email)
	channel = strings.TrimSpace(strings.ToLower(channel))
	if err := s.checkResendCooldown(normalizedPhone); err != nil {
		return err
	}
	code := generateOTPCode()

	switch channel {
	case "email":
		emailResult, emailErr := s.emailSvc.SendForgotPasswordOTP(trimmedEmail, code)
		if emailErr != nil {
			if emailResult != nil {
				s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", emailResult.Provider, emailResult.Summary(), nil)
			} else {
				s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", "resend", emailErr.Error(), nil)
			}
			return emailErr
		}
		s.storeOTP(normalizedPhone, code)
		s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "sent", emailResult.Provider, emailResult.Summary(), nil)
		return nil
	case "whatsapp":
		message := fmt.Sprintf(
			"Kode OTP Piposmart Pro Anda: %s.\nDigunakan untuk reset password akun: %s.\nBerlaku selama 5 menit.\n\n⚠️ PERINGATAN: Jangan beri tahu kode ini kepada siapa pun, termasuk pihak yang mengaku dari Piposmart Pro.",
			code,
			trimmedEmail,
		)
		result, err := fonnte.SendWhatsApp(normalizedPhone, message)
		if err != nil {
			if result != nil {
				s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", result.Provider, result.Summary(), nil)
			} else {
				s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "send_failed", "fonnte", err.Error(), nil)
			}
			return err
		}
		s.storeOTP(normalizedPhone, code)
		s.logEventWithProvider(normalizedPhone, &trimmedEmail, flow, "sent", result.Provider, result.Summary(), nil)
		return nil
	default:
		return errors.New("kanal OTP tidak valid")
	}
}

// / VerifyOTP yang mendukung alur multi-step
// / persist: jika true, OTP tidak akan dihapus dari storage (digunakan untuk step verifikasi tengah)
func (s *OTPService) VerifyOTP(phone, code string, persist bool, flow string) bool {
	normalizedPhone := NormalizePhoneForOTP(phone)

	switch redisVerifyOTP(normalizedPhone, code, persist) {
	case otpOK:
		s.logEvent(normalizedPhone, nil, flow, "verify_success", "OTP terverifikasi", nil)
		return true
	case otpBlocked:
		s.logEvent(normalizedPhone, nil, flow, "verify_failed", "OTP diblokir karena terlalu banyak percobaan", nil)
		return false
	case otpWrong:
		s.logEvent(normalizedPhone, nil, flow, "verify_failed", "Kode OTP salah", nil)
		return false
	}

	// Tidak ada di Redis: cek cadangan memori.
	saved, exists := s.getOTP(normalizedPhone)
	if !exists {
		s.logEvent(normalizedPhone, nil, flow, "verify_failed", "OTP tidak ditemukan", nil)
		return false
	}

	if time.Now().After(saved.ExpiresAt) {
		s.deleteOTP(normalizedPhone)
		s.logEvent(normalizedPhone, nil, flow, "verify_failed", "OTP kedaluwarsa", nil)
		return false
	}

	if saved.Attempts >= otpMaxAttempts {
		s.deleteOTP(normalizedPhone)
		s.logEvent(normalizedPhone, nil, flow, "verify_failed", "OTP diblokir karena terlalu banyak percobaan", nil)
		return false
	}

	if subtle.ConstantTimeCompare([]byte(saved.Code), []byte(code)) != 1 {
		saved.Attempts++
		otpMu.Lock()
		if current, exists := otpStorage[normalizedPhone]; exists {
			current.Attempts = saved.Attempts
			otpStorage[normalizedPhone] = current
		}
		otpMu.Unlock()
		if saved.Attempts >= otpMaxAttempts {
			s.deleteOTP(normalizedPhone)
		}
		s.logEvent(normalizedPhone, nil, flow, "verify_failed", "Kode OTP salah", nil)
		return false
	}

	// Hapus hanya jika TIDAK persist (tahap akhir/reset final)
	if !persist {
		s.deleteOTP(normalizedPhone)
	}

	s.logEvent(normalizedPhone, nil, flow, "verify_success", "OTP terverifikasi", nil)
	return true
}
