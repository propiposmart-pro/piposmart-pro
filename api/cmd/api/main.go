package main

import (
	"log"
	"net/http"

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

	// 2.1 Initialize Redis
	_, err = database.InitRedis(cfg.RedisAddr, cfg.RedisUsername, cfg.RedisPassword, cfg.RedisDB)
	if err != nil {
		log.Printf("⚠️ Warning: Redis connection failed: %v", err)
	}

	// ---------------------------------------------------------
	// 🚀 SEEDER ZONE
	// ---------------------------------------------------------
	// 🚀 SEEDER ZONE (Sekarang nge-seed Config + Addon Katalog)
	economySvc := admin.NewAdminEconomyService(db)
	if errSeed := economySvc.SeedEconomyConfig(); errSeed != nil {
		log.Printf("⚠️ Warning: Failed to seed data: %v", errSeed)
	}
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

	// 3. Setup Gin Engine
	r := gin.Default()

	// 4. Health Check
	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{
			"status":  "up",
			"message": "AyoCuci API is running",
		})
	})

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
	if err := r.Run(":" + cfg.AppPort); err != nil {
		log.Fatalf("Failed to start server: %v", err)
	}
}
