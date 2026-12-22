package v1

import (
	"net/http"
	"os"
	"piposmart/internal/sysconfig"
	"strings"

	"piposmart/internal/controller"
	"piposmart/internal/database"
	"piposmart/internal/middleware"
	"piposmart/internal/service"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func SetupRoutes(r *gin.Engine, db *gorm.DB) {
	sysconfig.Init(db)
	startSupportEventRelay()
	mode := strings.ToLower(strings.TrimSpace(os.Getenv("SERVICE_MODE")))
	if mode == "" {
		mode = "all"
	}
	serveTransactions := mode == "all" || mode == "transaction"
	serveReports := mode == "all" || mode == "report"
	middleware.MasterKeySessionChecker = service.NewMasterLoginKeyService(db).IsActive
	middleware.UserSessionVersionChecker = func(actorID string) (int, error) {
		var row struct {
			SessionVersion int `gorm:"column:usr_session_version"`
		}
		err := db.Table("ac_user").Select("usr_session_version").
			Where("usr_id = ?", actorID).Take(&row).Error
		return row.SessionVersion, err
	}
	middleware.PegawaiSessionStateChecker = func(actorID string) (middleware.PegawaiSessionState, error) {
		// Cache singkat: request dari pegawai tidak lagi menyentuh database
		// di setiap panggilan. Perubahan pegawai/peran membersihkan cache ini.
		cacheKey := "pegawai:state:" + actorID
		var cached middleware.PegawaiSessionState
		if database.GetCache(cacheKey, &cached) {
			return cached, nil
		}
		var row struct {
			TokenVersion    int        `gorm:"column:pg_token_version"`
			Status          int        `gorm:"column:pg_status"`
			DeletedAt       *time.Time `gorm:"column:pg_deleted_at"`
			Type            string     `gorm:"column:pg_type"`
			ActiveUntil     *time.Time `gorm:"column:pg_active_until"`
			RolePermissions string     `gorm:"column:role_permissions"`
		}
		err := db.Table("ac_pegawai p").
			Select("p.pg_token_version, p.pg_status, p.pg_deleted_at, p.pg_type, p.pg_active_until, COALESCE(r.rl_permission, '{}') AS role_permissions").
			Joins("LEFT JOIN ac_role r ON r.rl_id = p.pg_role").
			Where("p.pg_id = ?", actorID).
			Take(&row).Error
		if err != nil {
			return middleware.PegawaiSessionState{}, err
		}
		status := row.Status
		if row.Type == "addon" && (row.ActiveUntil == nil || !row.ActiveUntil.After(time.Now())) {
			status = 0
		}
		state := middleware.PegawaiSessionState{
			TokenVersion:    row.TokenVersion,
			Status:          status,
			Deleted:         row.DeletedAt != nil,
			RolePermissions: row.RolePermissions,
		}
		database.SetCache(cacheKey, state, 30*time.Second)
		return state, nil
	}

	// --- DISABLE TRAILING SLASH REDIRECT ---
	// Biar request /admin/topups dan /admin/topups/ dianggap sama dan gak kena 307
	r.RedirectTrailingSlash = false
	r.RedirectFixedPath = false

	// Batas ukuran body untuk semua request (upload gambar dibatasi lagi di helper).
	r.Use(func(c *gin.Context) {
		c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, 12<<20)
		c.Next()
	})

	r.Use(func(c *gin.Context) {
		origin := c.Request.Header.Get("Origin")
		// Hanya origin dari ALLOWED_ORIGINS yang boleh membaca respons dengan
		// kredensial. Jika env belum diisi, perilaku lama dipertahankan.
		if origin != "" && originAllowed(origin) {
			c.Writer.Header().Set("Access-Control-Allow-Origin", origin)
			c.Writer.Header().Set("Access-Control-Allow-Credentials", "true")
			c.Writer.Header().Add("Vary", "Origin")
		} else if origin != "" && allowedOriginsConfigured() {
			c.Writer.Header().Add("Vary", "Origin")
		} else if origin != "" {
			c.Writer.Header().Set("Access-Control-Allow-Origin", origin)
		}

		c.Writer.Header().Set("Access-Control-Allow-Methods", "POST, GET, OPTIONS, PUT, DELETE, PATCH")

		// --- BAGIAN KRUSIAL: Tambahkan semua header yang mungkin dikirim browser ---
		// Termasuk header SNAP/ASPI (X-TIMESTAMP, X-SIGNATURE, dll) agar Client
		// Simulator ASPI (berjalan di browser) lolos preflight ke endpoint notify.
		c.Writer.Header().Set("Access-Control-Allow-Headers", "Accept, Content-Type, Content-Length, Accept-Encoding, X-CSRF-Token, Authorization, Authorization-Customer, Token, origin, Cache-Control, X-Requested-With, X-TIMESTAMP, X-SIGNATURE, X-PARTNER-ID, X-EXTERNAL-ID, X-IP-ADDRESS, X-DEVICE-ID, CHANNEL-ID, X-CHANNEL-ID, X-CLIENT-KEY, X-LONGITUDE, X-LATITUDE")
		// Pantulkan header yang diminta browser saat preflight agar semua header
		// kustom (mis. varian penulisan dari simulator) otomatis diizinkan.
		if reqHeaders := c.Request.Header.Get("Access-Control-Request-Headers"); reqHeaders != "" {
			c.Writer.Header().Set("Access-Control-Allow-Headers", reqHeaders)
		}

		c.Writer.Header().Set("Access-Control-Expose-Headers", "Content-Length")

		// Handle PREFLIGHT (OPTIONS)
		if c.Request.Method == "OPTIONS" {
			// Gunakan AbortWithStatus(204) tapi pastikan Header di atas sudah ter-set
			c.AbortWithStatus(204)
			return
		}

		c.Next()
	})

	// Serve Static Files (Untuk bukti transfer, nota, dll)
	r.Static("/uploads", "./uploads")
	r.Static("/static/layanan", "./web/assets/layanan")
	r.Static("/static/icons", "./web/assets/icons")
	r.StaticFile("/account-deletion", "./web/html/account_deletion.html")
	r.StaticFile("/privacy-policy", "./web/html/privacy_policy.html")

	notaPublicCtrl := controller.NewNotaPublicController(
		service.NewTransaksiService(db),
		service.NewNotaService(db),
	)
	r.GET("/nota/:encodedId", notaPublicCtrl.ServeNotaPage)

	v1 := r.Group("/api/v1")
	{
		v1.GET("/ping", func(c *gin.Context) {
			c.JSON(200, gin.H{"message": "ping"})
		})
		nobuCtrl := controller.NewNobuController(service.NewNobuPaymentService(db))
		v1.POST("/callback/nobu/qris", nobuCtrl.Notify)
		// ASPI-standard callback path registered with Nobu. Keep the legacy path
		// above for backward compatibility with existing configuration.
		r.POST("/v1.0/qr/qr-mpm-notify/", nobuCtrl.Notify)
		r.POST("/v2.0/access-token/b2b/", nobuCtrl.AccessTokenB2B)
		v1.GET("/ws", middleware.JWTAuth(), controller.HandleWS)
		registerSupportAccountRoutes(v1, db)
		v1.GET("/support-chat/staff-live", supportChat{db: db, staff: true}.staffLive)

		// --- REGISTER ALL MODULES ---
		SetupAuthRoutes(v1, db)
		RegisterLayananRoutes(v1, db)
		RegisterPelangganRoutes(v1, db)
		if serveTransactions {
			RegisterTransaksiRoutes(v1, db)
		}
		RegisterItemRoutes(v1, db)
		RegisterInventoryRoutes(v1, db)
		RegisterParfumRoutes(v1, db)
		RegisterRakRoutes(v1, db)
		RegisterMetodePembayaranRoutes(v1, db)
		RegisterDiskonRoutes(v1, db)
		RegisterRoleRoutes(v1, db)
		RegisterPegawaiRoutes(v1, db)
		RegisterPayrollRoutes(v1, db)
		RegisterAttendanceRoutes(v1, db)
		RegisterPengeluaranRoutes(v1, db)
		SetupDashboardRoutes(v1, db)
		if serveReports {
			RegisterReportRoutes(v1, db)
		}
		SetupOutletRoutes(v1, db)
		RegisterNotaRoutes(v1, db)
		RegisterStatusRoutes(v1, db)
		SetupSummaryRoutes(v1, db)
		RegisterSubscriptionRoutes(v1, db)
		SetupAdminRoutes(v1, db)
		if serveReports {
			RegisterFinanceRoutes(v1, db)
		}
		SetupNotifRoutes(v1, db)
		SetupLifecycleRoutes(v1, db)
		if serveReports {
			RegisterCustomerReportRoutes(v1, db)
		}
		SetupContentRoutes(v1, db)
		SetupTutorialRoutes(v1, db)
		SetupLegalDocumentRoutes(v1, db)
		SetupAppSettingRoutes(v1, db)
		SetupLeadOpsRoutes(v1, db)
		SetupFeatureRequestRoutes(v1, db)
	}
}

func allowedOriginsConfigured() bool {
	return strings.TrimSpace(os.Getenv("ALLOWED_ORIGINS")) != ""
}

// originAllowed mencocokkan Origin dengan daftar ALLOWED_ORIGINS (dipisah koma).
func originAllowed(origin string) bool {
	for _, o := range strings.Split(os.Getenv("ALLOWED_ORIGINS"), ",") {
		if strings.EqualFold(strings.TrimSpace(o), origin) {
			return true
		}
	}
	return false
}
