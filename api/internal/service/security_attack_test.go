package service

// Uji serangan lokal terhadap kontrol keamanan lupa password & OTP.
// Tidak membutuhkan database: logEvent dilewati saat db == nil.

import (
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"piposmart/internal/middleware"
	"piposmart/internal/utils"

	"github.com/gin-gonic/gin"
)

func resetOTPState(t *testing.T) {
	t.Helper()
	otpMu.Lock()
	otpStorage = make(map[string]otpEntry)
	otpMu.Unlock()
}

// Brute force OTP: 4 digit = 10.000 kombinasi. Setelah 5 salah, OTP harus mati.
func TestAttack_OTPBruteForceIsBlocked(t *testing.T) {
	resetOTPState(t)
	svc := &OTPService{}
	phone := "6281234567890"
	svc.storeOTP(phone, "4821")

	for i, guess := range []string{"0000", "1111", "2222", "3333", "4444"} {
		if svc.VerifyOTP(phone, guess, true, "forgot_password") {
			t.Fatalf("tebakan #%d (%s) seharusnya salah", i+1, guess)
		}
	}
	// Tebakan ke-6 memakai kode yang benar pun harus ditolak.
	if svc.VerifyOTP(phone, "4821", true, "forgot_password") {
		t.Fatal("OTP benar tetap diterima setelah 5 kali salah: brute force berhasil")
	}
	if _, ok := svc.getOTP(NormalizePhoneForOTP(phone)); ok {
		t.Fatal("OTP seharusnya dihapus setelah batas percobaan")
	}
}

func TestOTPCorrectCodeConsumedOnReset(t *testing.T) {
	resetOTPState(t)
	svc := &OTPService{}
	phone := "6281234567891"
	svc.storeOTP(phone, "1357")

	if !svc.VerifyOTP(phone, "1357", false, "forgot_password") {
		t.Fatal("kode benar harus diterima")
	}
	// Replay: kode yang sudah dipakai untuk reset tidak boleh diterima lagi.
	if svc.VerifyOTP(phone, "1357", false, "forgot_password") {
		t.Fatal("replay OTP berhasil")
	}
}

func TestOTPExpired(t *testing.T) {
	resetOTPState(t)
	svc := &OTPService{}
	phone := "6281234567892"
	otpMu.Lock()
	otpStorage[NormalizePhoneForOTP(phone)] = otpEntry{Code: "9999", ExpiresAt: time.Now().Add(-time.Second)}
	otpMu.Unlock()
	if svc.VerifyOTP(phone, "9999", true, "forgot_password") {
		t.Fatal("OTP kedaluwarsa tetap diterima")
	}
}

// Spam kirim ulang: permintaan kedua dalam 30 detik harus ditolak sebelum kirim.
func TestAttack_OTPResendSpamBlocked(t *testing.T) {
	resetOTPState(t)
	svc := &OTPService{}
	phone := "6281234567893"
	svc.storeOTP(phone, "1111")

	err := svc.GenerateAndSendOTPByChannel(phone, "x@y.com", "whatsapp", "forgot_password")
	if !errors.Is(err, ErrOTPCooldown) {
		t.Fatalf("permintaan ulang cepat harus kena cooldown, dapat: %v", err)
	}
}

func TestOTPCodeFormat(t *testing.T) {
	seen := map[string]bool{}
	for i := 0; i < 200; i++ {
		c := generateOTPCode()
		if len(c) != 4 {
			t.Fatalf("panjang OTP salah: %q", c)
		}
		seen[c] = true
	}
	if len(seen) < 50 {
		t.Fatalf("OTP terlihat tidak acak: hanya %d nilai unik dari 200", len(seen))
	}
}

// Token pemulihan: harus sekali pakai, kedaluwarsa, dan tidak bisa ditebak.
func TestAttack_RecoveryTokenLifecycle(t *testing.T) {
	token, err := IssueRecoveryToken("owner@example.com", "6281200000000")
	if err != nil {
		t.Fatal(err)
	}
	if len(token) != 64 {
		t.Fatalf("token harus 256-bit hex, panjang %d", len(token))
	}
	if _, _, ok := ResolveRecoveryToken("token-palsu"); ok {
		t.Fatal("token palsu diterima")
	}
	email, phone, ok := ResolveRecoveryToken(token)
	if !ok || email != "owner@example.com" || phone != "6281200000000" {
		t.Fatal("token valid tidak menghasilkan akun yang benar")
	}
	ConsumeRecoveryToken(token)
	if _, _, ok := ResolveRecoveryToken(token); ok {
		t.Fatal("token tetap valid setelah dikonsumsi")
	}

	expired, _ := IssueRecoveryToken("a@b.com", "6281")
	recoveryMu.Lock()
	e := recoveryStorage[expired]
	e.ExpiresAt = time.Now().Add(-time.Minute)
	recoveryStorage[expired] = e
	recoveryMu.Unlock()
	if _, _, ok := ResolveRecoveryToken(expired); ok {
		t.Fatal("token kedaluwarsa masih diterima")
	}
}

// Brute force endpoint: setelah batas, request berikutnya dari IP yang sama ditolak.
func TestAttack_RateLimitBlocksFlood(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	r.POST("/x", middleware.RateLimit("attack-test", 20, time.Minute), func(c *gin.Context) {
		c.Status(http.StatusOK)
	})

	codes := make([]int, 0, 22)
	for i := 0; i < 22; i++ {
		w := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodPost, "/x", strings.NewReader(""))
		req.RemoteAddr = "203.0.113.9:1234"
		r.ServeHTTP(w, req)
		codes = append(codes, w.Code)
	}
	if codes[19] != http.StatusOK {
		t.Fatalf("request ke-20 seharusnya lolos, dapat %d", codes[19])
	}
	if codes[20] != http.StatusTooManyRequests || codes[21] != http.StatusTooManyRequests {
		t.Fatalf("flood tidak dibatasi: %v", codes[18:])
	}
}

// Satu sesi per akun: token login lama harus ditolak setelah login baru.
func TestAttack_OldSessionRejectedAfterNewLogin(t *testing.T) {
	gin.SetMode(gin.TestMode)
	current := 1
	middleware.UserSessionVersionChecker = func(actorID string) (int, error) { return current, nil }
	defer func() { middleware.UserSessionVersionChecker = nil }()

	oldToken, err := utils.GenerateToken(middleware.Claims{ActorID: "42", ActorType: "user", TokenVersion: 1})
	if err != nil {
		t.Fatal(err)
	}

	r := gin.New()
	r.GET("/me", middleware.JWTAuth(), func(c *gin.Context) { c.Status(http.StatusOK) })

	call := func(tok string) (int, string) {
		w := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodGet, "/me", nil)
		req.Header.Set("Authorization", "Bearer "+tok)
		r.ServeHTTP(w, req)
		return w.Code, w.Body.String()
	}

	if code, _ := call(oldToken); code != http.StatusOK {
		t.Fatalf("sesi awal harus valid, dapat %d", code)
	}

	// Login di perangkat lain menaikkan versi sesi.
	current = 2
	code, body := call(oldToken)
	if code != http.StatusUnauthorized || !strings.Contains(body, "force_logout") {
		t.Fatalf("sesi lama di perangkat pertama harus di-logout, dapat %d %s", code, body)
	}

	newToken, _ := utils.GenerateToken(middleware.Claims{ActorID: "42", ActorType: "user", TokenVersion: 2})
	if code, _ := call(newToken); code != http.StatusOK {
		t.Fatalf("sesi baru harus valid, dapat %d", code)
	}
}
