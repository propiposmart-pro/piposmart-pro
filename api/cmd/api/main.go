package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"

	"piposmart/internal/config"
	"piposmart/internal/database"
	"piposmart/internal/middleware"
	v1 "piposmart/internal/route/v1"
	"piposmart/internal/service"
	"piposmart/internal/service/admin"

	"github.com/gin-gonic/gin"
	"time"
)

func main() {
	// 0. Set Timezone to Asia/Jakarta (WIB)
	// Menggunakan FixedZone agar tidak bergantung pada data zoneinfo di OS/Container
	loc := time.FixedZone("WIB", 7*3600)
	time.Local = loc
	log.Printf("🌐 Timezone forced to: %s (UTC+7)", loc.String())

	// 1. Load Configuration (.env)
	cfg := config.LoadConfig()

	// 2. Initialize Database & Run Auto Migration
	db, err := database.InitDB(cfg.DB_DSN)
	if err != nil {
		log.Fatalf("Could not connect to database: %v", err)
	}
	if cfg.ReadDB_DSN != "" {
		if readDB, readErr := database.InitReadDB(cfg.ReadDB_DSN); readErr != nil {
			log.Printf("⚠️ Read replica unavailable, using primary: %v", readErr)
		} else {
			log.Printf("✅ Read replica configured")
			database.ReadDB = readDB
		}
	}

	// 2.1 Initialize Redis
	_, err = database.InitRedis(cfg.RedisAddr, cfg.RedisUsername, cfg.RedisPassword, cfg.RedisDB)
	if err != nil {
		log.Printf("⚠️ Warning: Redis connection failed: %v", err)
	}

	// ---------------------------------------------------------
	// 🚀 SEEDER ZONE
	// ---------------------------------------------------------
	legalSvc := admin.NewAdminLegalDocumentService(db)
	if errSeed := legalSvc.SeedDefaults(); errSeed != nil {
		log.Printf("⚠️ Warning: Failed to seed legal documents: %v", errSeed)
	}
	appSettingSvc := service.NewAppSettingService(db)
	if errSeed := appSettingSvc.SeedDefaults(); errSeed != nil {
		log.Printf("⚠️ Warning: Failed to seed app settings: %v", errSeed)
	}
	emailAutomationSvc := service.NewEmailAutomationService(db)
	emailAutomationSvc.Start()
	payrollAutomationSvc := service.NewPayrollAutomationService(db)
	payrollAutomationSvc.Start()
	notifAutomationSvc := service.NewNotifAutomationService(db)
	notifAutomationSvc.Start()
	attendanceAutomationSvc := service.NewAttendanceAutomationService(db)
	attendanceAutomationSvc.Start()
	inventoryReminderSvc := service.NewInventoryReminderService(db)
	inventoryReminderSvc.Start()
	membershipReminderSvc := service.NewMembershipReminderService(db)
	membershipReminderSvc.Start()

	middleware.SharedCounter = database.IncrWindow

	// 3. Setup Gin Engine
	// Mode debug membocorkan detail request/route. Produksi wajib release.
	switch strings.ToLower(os.Getenv("ENV")) {
	case "development", "local", "dev":
	default:
		gin.SetMode(gin.ReleaseMode)
	}
	r := gin.Default()
	r.Use(middleware.Metrics())
	// Di belakang Cloudflare, IP klien asli ada di CF-Connecting-IP. Header ini
	// hanya boleh dipercaya karena API tidak menerima trafik publik langsung
	// (hanya lewat Cloudflare -> Traefik). Pastikan port API tidak terbuka publik.
	r.TrustedPlatform = gin.PlatformCloudflare
	r.Use(middleware.SecurityHeaders())
	// Hanya percaya X-Forwarded-For dari proxy di jaringan privat (Traefik),
	// supaya ClientIP() tidak bisa dipalsukan klien untuk menghindari rate limit.
	if err := r.SetTrustedProxies([]string{"127.0.0.1", "::1", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"}); err != nil {
		log.Printf("set trusted proxies: %v", err)
	}

	// 4. Health Check
	sqlDB, err := db.DB()
	if err != nil {
		log.Fatalf("Could not access database pool: %v", err)
	}
	r.GET("/health", func(c *gin.Context) {
		ctx, cancel := context.WithTimeout(c.Request.Context(), 2*time.Second)
		defer cancel()
		if err := sqlDB.PingContext(ctx); err != nil {
			log.Printf("health: database tidak merespons: %v", err)
			c.JSON(http.StatusServiceUnavailable, gin.H{
				"status":  "down",
				"message": "Database tidak merespons",
			})
			return
		}
		c.JSON(http.StatusOK, gin.H{
			"status":  "up",
			"message": "Piposmart Pro API is running",
		})
	})
	r.GET("/metrics", middleware.MetricsHandler)

	middleware.OutletAccessChecker = func(outletID string) (bool, error) {
		cacheKey := "outlet:access:" + outletID
		var canAccess bool
		if database.GetCache(cacheKey, &canAccess) {
			return canAccess, nil
		}
		acc, err := service.NewSubscriptionService(db).AccessFor(outletID)
		if err != nil {
			return true, err
		}
		database.SetCache(cacheKey, acc.CanTransact, time.Minute)
		return acc.CanTransact, nil
	}

	// 4.1 Setup OutletStatusChecker Hook untuk JWTAuth Middleware
	middleware.OutletStatusChecker = func(outletID string) (bool, error) {
		cacheKey := "outlet:status:" + outletID
		var status int

		if !database.GetCache(cacheKey, &status) {
			var otStatus int
			if err := db.Table("ac_outlet").Select("ot_status").Where("ot_id = ?", outletID).Scan(&otStatus).Error; err != nil {
				return false, err
			}
			status = otStatus
			database.SetCache(cacheKey, status, 5*time.Minute)
		}

		return status == 1, nil
	}
	// 5. Initialize Routes
	// (Static rute /uploads sudah ada di dalam sini, jangan diduplikasi di main)
	v1.SetupRoutes(r, db)

	// 6. Start Server
	log.Printf("🚀 Server running on port %s", cfg.AppPort)
	// WriteTimeout sengaja tidak diisi: AI analyst memakai streaming (SSE)
	// dan ekspor laporan bisa berjalan lama.
	srv := &http.Server{
		Addr:              ":" + cfg.AppPort,
		Handler:           r,
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       60 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	go func() {
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("Failed to start server: %v", err)
		}
	}()

	// Saat deploy, selesaikan dulu request yang sedang berjalan. Batasnya di
	// bawah tenggang `docker stop` (10 detik).
	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)
	<-stop

	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
	defer cancel()
	if err := srv.Shutdown(ctx); err != nil {
		log.Printf("shutdown tidak bersih: %v", err)
	}
}
