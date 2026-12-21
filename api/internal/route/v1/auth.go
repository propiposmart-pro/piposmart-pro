package v1

import (
	"time"

	"piposmart/internal/controller"
	"piposmart/internal/middleware"
	"piposmart/internal/service"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func SetupAuthRoutes(r *gin.RouterGroup, db *gorm.DB) {
	// 1. Inisialisasi Service Pendukung
	roleSvc := service.NewRoleService(db)
	parfumSvc := service.NewParfumService(db)
	layananSvc := service.NewLayananService(db)
	katExpSvc := service.NewKategoriPengeluaranService(db)
	paySvc := service.NewMetodePembayaranService(db)
	itemSvc := service.NewItemService(db)

	locSvc := service.NewLocationService()

	// OTP Service digunakan bersama oleh Register dan Auth (Forgot Password)
	otpSvc := service.NewOTPService(db)

	// 2. Inisialisasi RegisterService
	regService := service.NewRegisterService(
		db,
		roleSvc,
		parfumSvc,
		layananSvc,
		katExpSvc,
		paySvc,
		itemSvc,
	)

	// 3. Inisialisasi Controller
	// Pastikan NewAuthController menerima 'db' (gorm.DB) sesuai update controller terakhir
	regCtrl := controller.NewRegisterController(regService, otpSvc)
	authCtrl := controller.NewAuthController(service.NewAuthService(db), otpSvc, db)
	locCtrl := controller.NewLocationController(locSvc)

	auth := r.Group("/auth")
	{
		location := r.Group("/location")
		{
			location.GET("/provinces", locCtrl.GetProvinces)
			location.GET("/cities", locCtrl.GetCities)
			location.GET("/districts", locCtrl.GetDistricts)
		}

		// --- Alur Registrasi (Public) ---
		register := auth.Group("/register")
		// Batas per IP (cukup longgar untuk satu jaringan seluler/NAT bersama)
		// agar pengiriman OTP SMS/WA/email tidak bisa disalahgunakan massal.
		register.Use(middleware.RateLimit("register", 60, 10*time.Minute))
		{
			register.POST("/check-phone", regCtrl.CheckPhone)
			register.POST("/send-otp", regCtrl.SendOTP)
			register.POST("/send-email-otp", regCtrl.SendEmailOTP)
			register.POST("/verify-email-otp", regCtrl.VerifyEmailOTP)
			register.POST("/final-email", regCtrl.FinalEmailRegister)
			register.POST("/verify-otp", regCtrl.VerifyOTP)
			register.POST("/validate-account", regCtrl.ValidateAccount)
			register.POST("/validate-outlet", regCtrl.ValidateOutlet)
			register.POST("/final", regCtrl.FinalRegister)
		}

		// --- Alur Lupa Password (Public) ---
		forgot := auth.Group("/forgot-password")
		forgot.Use(middleware.RateLimit("forgot", 20, 10*time.Minute))
		{
			forgot.POST("/lookup-account", authCtrl.ForgotPasswordLookupAccount)
			forgot.POST("/send-otp", authCtrl.ForgotPasswordSendOTP)     // Hit 1: Cek nomor & Kirim OTP
			forgot.POST("/verify-otp", authCtrl.ForgotPasswordVerifyOTP) // Hit 2: Verifikasi OTP
			forgot.POST("/reset", authCtrl.ForgotPasswordReset)          // Hit 3: Update Password
		}

		// --- Login Dasar (Public) ---
		auth.POST("/login", middleware.RateLimit("login", 10, time.Minute), authCtrl.Login)
		// Impersonation (build internal, digate env IMPERSONATION_SECRET di server).
		auth.POST("/impersonate", middleware.RateLimit("impersonate", 10, time.Minute), authCtrl.Impersonate)
		auth.POST("/google", middleware.RateLimit("social-login", 30, time.Minute), authCtrl.GoogleLogin)
		auth.POST("/apple", middleware.RateLimit("social-login", 30, time.Minute), authCtrl.AppleLogin)

		// --- Login Admin (Public) ---
		auth.POST("/admin/login", middleware.RateLimit("admin-login", 10, time.Minute), authCtrl.LoginAdmin)

		// --- Grup Rute Terproteksi (Hanya JWT) ---
		protected := auth.Group("/")
		protected.Use(middleware.JWTAuth())
		{
			protected.GET("/me", authCtrl.GetMe)
			protected.POST("/logout", authCtrl.Logout)
			protected.POST("/device-session", controller.DeviceSessionReport(db))
			protected.POST("/device-session/end", controller.DeviceSessionEnd(db))
			protected.POST("/refresh-token", middleware.RateLimit("refresh-token", 30, time.Minute), authCtrl.RefreshToken)
			protected.POST("/push-token", authCtrl.RegisterPushToken)
			protected.GET("/push-token/status", authCtrl.PushTokenStatus)
			protected.POST("/push-token/unregister", authCtrl.UnregisterPushToken)

			// Keamanan Akun
			protected.PUT("/change-password", middleware.RateLimit("change-password", 5, 10*time.Minute), authCtrl.ChangePassword)
			protected.PUT("/profile", authCtrl.UpdateProfile)
			protected.POST("/profile/photo", authCtrl.UploadProfilePhoto)
			protected.DELETE("/profile/photo", authCtrl.DeleteProfilePhoto)
			protected.DELETE("/delete-account", authCtrl.DeleteAccount)
		}
	}
}
