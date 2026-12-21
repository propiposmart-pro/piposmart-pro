package controller

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net/http"
	"piposmart/internal/config"
	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/push"
	"piposmart/internal/service"
	"piposmart/internal/utils"
	"strings"

	"cloud.google.com/go/auth/credentials/idtoken"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type AuthController struct {
	authService *service.AuthService
	otpService  *service.OTPService
	db          *gorm.DB // Tambahkan ini agar bisa akses database langsung
}

func NewAuthController(s *service.AuthService, o *service.OTPService, db *gorm.DB) *AuthController {
	return &AuthController{
		authService: s,
		otpService:  o,
		db:          db, // Inject db ke controller
	}
}

// --- REFRESH TOKEN ---
func (ctrl *AuthController) RefreshToken(c *gin.Context) {
	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")

	token, err := ctrl.authService.RefreshToken(actorID.(string), actorType.(string), middleware.MasterKeySession(c))
	if err != nil {
		log.Printf(
			"auth:refresh failed actor_type=%s actor_id=%s ip=%s err=%v",
			actorType.(string),
			actorID.(string),
			c.ClientIP(),
			err,
		)
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memperbarui sesi")
		return
	}

	log.Printf(
		"auth:refresh success actor_type=%s actor_id=%s ip=%s",
		actorType.(string),
		actorID.(string),
		c.ClientIP(),
	)

	utils.JSONResponse(c, http.StatusOK, "Sesi diperbarui", gin.H{"access_token": token})
}

// --- FORGOT PASSWORD FLOW ---
//
// Alur: lookup-account (server menerbitkan lookup_token) -> send-otp ->
// verify-otp -> reset. Client hanya membawa lookup_token; email dan nomor HP
// asli tidak pernah dikirim ulang oleh client dan tidak pernah dikembalikan
// ke client dalam bentuk utuh.

const forgotSessionExpiredMsg = "Sesi pemulihan habis, silakan ulangi dari awal"

// resolveRecoveryAccount mengubah lookup_token menjadi email+HP di server.
func (ctrl *AuthController) resolveRecoveryAccount(c *gin.Context, token string) (string, string, bool) {
	email, phone, ok := service.ResolveRecoveryToken(token)
	if !ok || phone == "" {
		utils.ErrorResponse(c, http.StatusUnauthorized, forgotSessionExpiredMsg)
		return "", "", false
	}
	return email, phone, true
}

func (ctrl *AuthController) ForgotPasswordSendOTP(c *gin.Context) {
	var req struct {
		LookupToken string `json:"lookup_token" binding:"required"`
		Channel     string `json:"channel" binding:"required,oneof=email whatsapp"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data pengiriman OTP tidak lengkap")
		return
	}

	email, phone, ok := ctrl.resolveRecoveryAccount(c, req.LookupToken)
	if !ok {
		return
	}

	// Pastikan akun masih valid sebelum mengirim OTP.
	if _, err := ctrl.authService.ValidateForgotPasswordAccount(email, phone); err != nil {
		utils.ErrorResponse(c, http.StatusUnauthorized, forgotSessionExpiredMsg)
		return
	}

	if err := ctrl.otpService.GenerateAndSendOTPByChannel(phone, email, req.Channel, "forgot_password"); err != nil {
		if errors.Is(err, service.ErrOTPCooldown) {
			utils.ErrorResponse(c, http.StatusTooManyRequests, err.Error())
			return
		}
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengirim OTP, silakan coba lagi")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "OTP berhasil dikirim", gin.H{"channel": req.Channel})
}

func (ctrl *AuthController) ForgotPasswordLookupAccount(c *gin.Context) {
	var req struct {
		Method string `json:"method" binding:"required"`
		Value  string `json:"value" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Metode dan data pencarian diperlukan")
		return
	}

	account, err := ctrl.authService.FindForgotPasswordAccount(req.Method, req.Value)
	if err != nil || account.Phone == "" {
		utils.ErrorResponse(c, http.StatusNotFound, "Akun tidak ditemukan")
		return
	}

	token, err := service.IssueRecoveryToken(account.Email, account.Phone)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memulai pemulihan akun")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Akun ditemukan", gin.H{
		"name":              account.Name,
		"masked_email":      account.MaskedEmail,
		"masked_phone":      account.MaskedPhone,
		"can_send_email":    account.CanSendEmail,
		"can_send_whatsapp": account.CanSendWA,
		"lookup_token":      token,
	})
}

func (ctrl *AuthController) ForgotPasswordVerifyOTP(c *gin.Context) {
	var req struct {
		LookupToken string `json:"lookup_token" binding:"required"`
		OTP         string `json:"otp" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}

	_, phone, ok := ctrl.resolveRecoveryAccount(c, req.LookupToken)
	if !ok {
		return
	}

	if !ctrl.otpService.VerifyOTP(phone, req.OTP, true, "forgot_password") {
		utils.ErrorResponse(c, http.StatusUnauthorized, "OTP salah atau kedaluwarsa")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "OTP valid", gin.H{"valid": true})
}

func (ctrl *AuthController) ForgotPasswordReset(c *gin.Context) {
	var req struct {
		LookupToken string `json:"lookup_token" binding:"required"`
		OTP         string `json:"otp" binding:"required"`
		NewPassword string `json:"new_password" binding:"required,min=8"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}

	email, phone, ok := ctrl.resolveRecoveryAccount(c, req.LookupToken)
	if !ok {
		return
	}

	if !ctrl.otpService.VerifyOTP(phone, req.OTP, false, "forgot_password") {
		utils.ErrorResponse(c, http.StatusUnauthorized, "Sesi verifikasi habis, silakan coba lagi")
		return
	}

	if err := ctrl.authService.ResetPasswordByEmailAndPhone(email, phone, req.NewPassword); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mereset password, silakan coba lagi")
		return
	}

	// Token sekali pakai: habis setelah password berhasil diganti.
	service.ConsumeRecoveryToken(req.LookupToken)
	utils.JSONResponse(c, http.StatusOK, "Password berhasil direset", nil)
}

// --- DELETE ACCOUNT ---
func (ctrl *AuthController) DeleteAccount(c *gin.Context) {
	var req struct {
		Reason       string `json:"reason" binding:"required"`
		ReasonDetail string `json:"reason_detail" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Alasan dan detail penghapusan akun wajib diisi")
		return
	}

	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")

	if err := ctrl.authService.DeleteAccount(
		actorID.(string),
		actorType.(string),
		req.Reason,
		req.ReasonDetail,
	); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menghapus akun")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Akun berhasil dihapus permanen", nil)
}

// --- LOGIN ---
func (ctrl *AuthController) Login(c *gin.Context) {
	var req struct {
		Email    string `json:"email" binding:"required,email"`
		Password string `json:"password" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Email atau password tidak valid")
		return
	}

	if middleware.IsLoginLocked(req.Email) {
		utils.ErrorResponse(c, http.StatusTooManyRequests, "Terlalu banyak percobaan login. Coba lagi beberapa menit lagi.")
		return
	}

	attempt := service.MasterLoginAttempt{IP: c.ClientIP(), UserAgent: c.Request.UserAgent()}
	user, token, outletID, hasOutlet, actorType, permissions, err := ctrl.authService.Login(req.Email, req.Password, attempt)
	if err != nil {
		if err != service.ErrMasterKeyRate {
			middleware.RecordLoginFailure(req.Email)
		}
		if err == service.ErrMasterKeyRate {
			utils.ErrorResponse(c, http.StatusTooManyRequests, err.Error())
			return
		}
		// Pesan yang sama untuk email tidak terdaftar dan password salah,
		// agar endpoint login tidak bisa dipakai untuk menebak akun terdaftar.
		switch err.Error() {
		case "password salah", "akun tidak ditemukan atau tidak aktif", "USER_NOT_FOUND":
			utils.ErrorResponse(c, http.StatusUnauthorized, "Email atau password salah")
		default:
			utils.ErrorResponse(c, http.StatusUnauthorized, err.Error())
		}
		return
	}

	middleware.ClearLoginFailures(req.Email)

	resp := gin.H{
		"access_token": token,
		"actor_id":     utils.ExtractUserID(user),
		"actor_type":   actorType,
		"permissions":  permissions,
		"outlet_id":    outletID,
		"has_outlet":   hasOutlet,
		"user":         user,
	}

	if actorType == "user" {
		if u, ok := user.(model.User); ok {
			resp["last_outlet_id"] = u.LastOutletID
		}
	}

	utils.JSONResponse(c, http.StatusOK, "Login berhasil", resp)
}

// Impersonate: login sebagai user via email + secret (build internal only).
// Digate env IMPERSONATION_SECRET di server (kosong = nonaktif).
func (ctrl *AuthController) Impersonate(c *gin.Context) {
	var req struct {
		Email  string `json:"email" binding:"required,email"`
		Secret string `json:"secret" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Email atau secret tidak valid")
		return
	}

	user, token, outletID, hasOutlet, actorType, permissions, err := ctrl.authService.ImpersonateByEmail(req.Email, req.Secret)
	if err != nil {
		utils.ErrorResponse(c, http.StatusUnauthorized, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Impersonation berhasil", gin.H{
		"access_token": token,
		"actor_id":     utils.ExtractUserID(user),
		"actor_type":   actorType,
		"permissions":  permissions,
		"outlet_id":    outletID,
		"has_outlet":   hasOutlet,
		"user":         user,
	})
}

// --- GOOGLE LOGIN ---
func (ctrl *AuthController) GoogleLogin(c *gin.Context) {
	var body struct {
		IDToken string `json:"idToken" binding:"required"`
	}

	if err := c.ShouldBindJSON(&body); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID Token Google diperlukan")
		return
	}

	webClientID := strings.TrimSpace(config.GetEnv("GOOGLE_CLIENT_ID", ""))
	if webClientID == "" {
		utils.ErrorResponse(c, http.StatusServiceUnavailable, "Login Google belum dikonfigurasi")
		return
	}
	payload, err := idtoken.Validate(context.Background(), body.IDToken, webClientID)

	if err != nil {
		fmt.Printf("❌ Google Auth Error: %v\n", err)
		utils.ErrorResponse(c, http.StatusUnauthorized, "Sesi Google tidak valid")
		return
	}

	email, _ := payload.Claims["email"].(string)
	emailVerified, _ := payload.Claims["email_verified"].(bool)
	if strings.TrimSpace(email) == "" || !emailVerified || payload.Subject == "" {
		utils.ErrorResponse(c, http.StatusUnauthorized, "Email akun Google belum terverifikasi")
		return
	}
	googleID := payload.Subject
	name, _ := payload.Claims["name"].(string)

	user, token, outletID, hasOutlet, actorType, permissions, err := ctrl.authService.GoogleLogin(email, googleID, name)

	if err != nil {
		if err.Error() == "USER_NOT_FOUND" {
			registrationToken, tokenErr := utils.GenerateRegistrationTicket(
				"google_registration_verified_email",
				email,
				googleID,
				"",
			)
			if tokenErr != nil {
				utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menyiapkan pendaftaran Google")
				return
			}
			utils.JSONResponse(c, http.StatusOK, "User belum terdaftar", gin.H{
				"is_registered":      false,
				"email":              email,
				"name":               name,
				"google_id":          googleID,
				"email_verified":     true,
				"registration_token": registrationToken,
			})
			return
		}
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memproses data")
		return
	}

	resp := gin.H{
		"access_token":  token,
		"actor_id":      utils.ExtractUserID(user),
		"actor_type":    actorType,
		"permissions":   permissions,
		"outlet_id":     outletID,
		"has_outlet":    hasOutlet,
		"is_registered": true,
		"user":          user,
	}

	if u, ok := user.(model.User); ok {
		resp["last_outlet_id"] = u.LastOutletID
	}

	utils.JSONResponse(c, http.StatusOK, "Google Login berhasil", resp)
}

func (ctrl *AuthController) AppleLogin(c *gin.Context) {
	var body struct {
		IDToken string `json:"idToken" binding:"required"`
		Email   string `json:"email"`
		Name    string `json:"name"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "ID Token Apple diperlukan")
		return
	}

	claims, err := service.AppleIdentityClaims(body.IDToken)
	if err != nil {
		utils.ErrorResponse(c, http.StatusUnauthorized, "Sesi Apple tidak valid")
		return
	}

	email, _ := claims["email"].(string)
	if email == "" {
		email = body.Email
	}
	sub, _ := claims["sub"].(string)
	name := body.Name

	user, token, outletID, hasOutlet, actorType, permissions, err := ctrl.authService.AppleLogin(email, sub, name)
	if err != nil {
		if err.Error() == "USER_NOT_FOUND" {
			registrationToken, tokenErr := utils.GenerateAppleRegistrationTicket(
				"apple_registration",
				email,
				sub,
				"",
			)
			if tokenErr != nil {
				utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menyiapkan pendaftaran Apple")
				return
			}
			utils.JSONResponse(c, http.StatusOK, "User belum terdaftar", gin.H{
				"is_registered":      false,
				"email":              email,
				"name":               name,
				"apple_id":           sub,
				"registration_token": registrationToken,
			})
			return
		}
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memproses data")
		return
	}

	resp := gin.H{
		"access_token":  token,
		"actor_id":      utils.ExtractUserID(user),
		"actor_type":    actorType,
		"permissions":   permissions,
		"outlet_id":     outletID,
		"has_outlet":    hasOutlet,
		"is_registered": true,
		"user":          user,
	}
	if u, ok := user.(model.User); ok {
		resp["last_outlet_id"] = u.LastOutletID
	}
	utils.JSONResponse(c, http.StatusOK, "Apple Login berhasil", resp)
}

func (ctrl *AuthController) RegisterPushToken(c *gin.Context) {
	var req struct {
		InstallationID string `json:"installation_id" binding:"max=64"`
		Token          string `json:"token" binding:"required"`
		Platform       string `json:"platform"`
		AppVersion     string `json:"app_version"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Token push tidak valid")
		return
	}

	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")
	outletID, _ := c.Get("outlet_id")
	outletIDText := fmt.Sprint(outletID)

	if err := push.RegisterToken(ctrl.db, push.RegisterTokenInput{
		InstallationID: req.InstallationID,
		Token:          req.Token,
		OutletID:       outletIDText,
		ActorID:        fmt.Sprint(actorID),
		ActorType:      fmt.Sprint(actorType),
		Platform:       req.Platform,
		AppVersion:     req.AppVersion,
	}); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menyimpan token push")
		return
	}

	summary, err := push.TokenStatusForOutlet(ctrl.db, outletIDText, req.Token)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memeriksa status token push")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Token push tersimpan", gin.H{
		"current_token_active": summary.CurrentTokenActive,
		"active_token_count":   summary.ActiveTokenCount,
	})
}

func (ctrl *AuthController) PushTokenStatus(c *gin.Context) {
	outletID, _ := c.Get("outlet_id")
	token := strings.TrimSpace(c.Query("token"))

	summary, err := push.TokenStatusForOutlet(ctrl.db, fmt.Sprint(outletID), token)
	if err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal memeriksa status token push")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Status token push berhasil diambil", gin.H{
		"current_token_active": summary.CurrentTokenActive,
		"active_token_count":   summary.ActiveTokenCount,
	})
}

func (ctrl *AuthController) UnregisterPushToken(c *gin.Context) {
	var req struct {
		Token string `json:"token" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Token push tidak valid")
		return
	}

	outletID, _ := c.Get("outlet_id")
	if err := push.DeactivateToken(ctrl.db, req.Token, fmt.Sprint(outletID), c.GetString("actor_id"), c.GetString("actor_type")); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menonaktifkan token push")
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Token push dinonaktifkan", nil)
}

// --- CHANGE PASSWORD ---
func (ctrl *AuthController) ChangePassword(c *gin.Context) {
	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")
	if actorType != "user" {
		utils.ErrorResponse(c, http.StatusForbidden, "Aksi ini hanya untuk Owner")
		return
	}
	var req struct {
		OldPassword string `json:"old_password" binding:"required"`
		NewPassword string `json:"new_password" binding:"required,min=8"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}
	if err := ctrl.authService.ChangePassword(actorID.(string), req.OldPassword, req.NewPassword); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Password berhasil diperbarui", nil)
}

// --- GET ME ---
func (ctrl *AuthController) GetMe(c *gin.Context) {
	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")
	outletID, _ := c.Get("outlet_id")

	user, err := ctrl.authService.GetMe(actorID.(string), actorType.(string))
	if err != nil {
		log.Printf(
			"auth:me failed actor_type=%s actor_id=%s outlet_id=%v ip=%s err=%v",
			actorType.(string),
			actorID.(string),
			outletID,
			c.ClientIP(),
			err,
		)
		utils.ErrorResponse(c, http.StatusNotFound, "Data profil tidak ditemukan")
		return
	}

	log.Printf(
		"auth:me success actor_type=%s actor_id=%s outlet_id=%v ip=%s",
		actorType.(string),
		actorID.(string),
		outletID,
		c.ClientIP(),
	)

	utils.JSONResponse(c, http.StatusOK, "Berhasil mengambil data profil", user)
}

// --- UPDATE PROFILE ---
func (ctrl *AuthController) UpdateProfile(c *gin.Context) {
	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")

	if actorType != "user" {
		utils.ErrorResponse(c, http.StatusForbidden, "Hanya Owner yang dapat mengubah profil")
		return
	}

	var req struct {
		Nama  string `json:"nama"`
		Email string `json:"email"`
		NoHP  string `json:"no_hp"`
	}

	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Data tidak valid")
		return
	}

	updates := make(map[string]interface{})
	if req.Nama != "" {
		updates["usr_nama"] = req.Nama
	}
	if req.Email != "" {
		updates["usr_email"] = req.Email
	}
	if req.NoHP != "" {
		updates["usr_nohp"] = req.NoHP
	}

	if err := ctrl.authService.UpdateProfileOwner(actorID.(string), updates); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Profil berhasil diperbarui", nil)
}

// UploadProfilePhoto menyimpan foto owner yang sudah dikompres server.
func (ctrl *AuthController) UploadProfilePhoto(c *gin.Context) {
	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")
	if actorType != "user" {
		utils.ErrorResponse(c, http.StatusForbidden, "Hanya Owner yang dapat mengubah foto profil")
		return
	}
	file, err := c.FormFile("foto")
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Foto profil wajib diisi")
		return
	}
	path, err := utils.SaveCompressedImage(file, utils.ImageUploadOptions{
		SubFolder: "profiles", Prefix: "owner", MaxWidth: 720, Quality: 78, Format: "webp",
	})
	if err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, err.Error())
		return
	}
	if err := ctrl.authService.UpdateProfileOwner(actorID.(string), map[string]interface{}{"usr_foto": path}); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menyimpan foto profil")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Foto profil berhasil diperbarui", gin.H{"foto": path})
}

func (ctrl *AuthController) DeleteProfilePhoto(c *gin.Context) {
	actorID, _ := c.Get("actor_id")
	actorType, _ := c.Get("actor_type")
	if actorType != "user" {
		utils.ErrorResponse(c, http.StatusForbidden, "Hanya Owner yang dapat mengubah foto profil")
		return
	}
	if err := ctrl.authService.UpdateProfileOwner(actorID.(string), map[string]interface{}{"usr_foto": nil}); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal menghapus foto profil")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Foto profil berhasil dihapus", nil)
}

// --- LOGIN ADMIN ---
func (ctrl *AuthController) LoginAdmin(c *gin.Context) {
	var req struct {
		Email    string `json:"email" binding:"required,email"`
		Password string `json:"password" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		utils.ErrorResponse(c, http.StatusBadRequest, "Email dan password diperlukan")
		return
	}

	admin, token, err := ctrl.authService.LoginAdmin(req.Email, req.Password)
	if err != nil {
		utils.ErrorResponse(c, http.StatusUnauthorized, err.Error())
		return
	}

	utils.JSONResponse(c, http.StatusOK, "Login Admin berhasil", gin.H{
		"access_token": token,
		"actor_type":   "admin",
		"permissions":  gin.H{"all": []string{"*"}}, // Admin selalu punya akses penuh
		"user":         admin,
	})
}

// Logout mencabut sesi di server: versi sesi dinaikkan sehingga token yang
// masih tersimpan di perangkat ini langsung ditolak.
func (ctrl *AuthController) Logout(c *gin.Context) {
	actorID := c.GetString("actor_id")
	actorType := c.GetString("actor_type")
	if actorID == "" {
		utils.ErrorResponse(c, http.StatusUnauthorized, "Sesi tidak valid")
		return
	}
	if err := ctrl.authService.RevokeSession(actorID, actorType); err != nil {
		utils.ErrorResponse(c, http.StatusInternalServerError, "Gagal mengakhiri sesi")
		return
	}
	utils.JSONResponse(c, http.StatusOK, "Logout berhasil", nil)
}
