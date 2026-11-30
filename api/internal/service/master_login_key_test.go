package service

import (
	"piposmart/internal/config"
	"piposmart/internal/middleware"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
	"golang.org/x/crypto/bcrypt"
	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func TestMasterLoginSecret(t *testing.T) {
	for _, value := range []string{"", "short", strings.Repeat("a", 73), strings.Repeat(" ", 8), strings.Repeat("界", 25)} {
		if validMasterLoginKey(value) {
			t.Fatal("invalid manual key accepted")
		}
	}
	for _, value := range []string{"support-key-123", strings.Repeat("a", 72), strings.Repeat("界", 8)} {
		if !validMasterLoginKey(value) {
			t.Fatal("valid manual key rejected")
		}
	}
	if AllowMasterKeyAttempt("test", "test") {
		t.Fatal("must fail closed without Redis")
	}
}

func TestMasterLoginSessionDeadlineAndRevocation(t *testing.T) {
	gin.SetMode(gin.TestMode)
	originalChecker := middleware.MasterKeySessionChecker
	defer func() { middleware.MasterKeySessionChecker = originalChecker }()
	active := true
	middleware.MasterKeySessionChecker = func(version string) bool { return active && version == "v1" }
	claims := middleware.Claims{ActorID: "123", ActorType: "user", MasterKeyVersion: "v1"}
	token, err := utils.GenerateToken(claims)
	if err != nil {
		t.Fatal(err)
	}
	parsed := parseMasterTestToken(t, token)
	if time.Until(parsed.ExpiresAt.Time) > 2*time.Hour || time.Until(parsed.ExpiresAt.Time) < 119*time.Minute {
		t.Fatal("support deadline must be 2h")
	}
	deadline := time.Now().Add(35 * time.Minute)
	claims.ExpiresAt = jwt.NewNumericDate(deadline)
	refreshed, err := utils.GenerateToken(claims)
	if err != nil {
		t.Fatal(err)
	}
	if parseMasterTestToken(t, refreshed).ExpiresAt.Unix() != deadline.Unix() {
		t.Fatal("refresh extended support session")
	}
	r := gin.New()
	r.GET("/protected", middleware.JWTAuth(), func(c *gin.Context) {
		if middleware.MasterKeySession(c).MasterKeyVersion == "" && c.GetString("actor_type") == "user" {
			c.Status(204)
			return
		}
		c.Status(200)
	})
	request := func(token string) int {
		w := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodGet, "/protected", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		r.ServeHTTP(w, req)
		return w.Code
	}
	if request(token) != 200 {
		t.Fatal("active support token denied")
	}
	active = false
	if request(token) != 401 {
		t.Fatal("revoked support token accepted")
	}
	ordinary, _ := utils.GenerateToken(middleware.Claims{ActorID: "123", ActorType: "user"})
	if request(ordinary) != 204 {
		t.Fatal("normal login affected by master key revocation")
	}
}

func parseMasterTestToken(t *testing.T, raw string) *middleware.Claims {
	t.Helper()
	c := &middleware.Claims{}
	_, err := jwt.ParseWithClaims(raw, c, func(*jwt.Token) (interface{}, error) { return config.JWTSecret, nil })
	if err != nil {
		t.Fatal(err)
	}
	return c
}

func TestMasterLoginKeyIntegration(t *testing.T) {
	dsn := os.Getenv("MASTER_LOGIN_TEST_DSN")
	if dsn == "" {
		t.Skip("MASTER_LOGIN_TEST_DSN not set")
	}
	if !strings.Contains(dsn, "masterkey_test") {
		t.Fatal("use an isolated masterkey_test database")
	}
	db, err := gorm.Open(mysql.Open(dsn), &gorm.Config{IgnoreRelationshipsWhenMigrating: true, Logger: logger.Default.LogMode(logger.Silent)})
	if err != nil {
		t.Fatal(err)
	}
	if err := db.AutoMigrate(&model.Admin{}, &model.User{}, &model.Outlet{}, &model.MasterLoginKey{}, &model.MasterLoginAudit{}); err != nil {
		t.Fatal(err)
	}
	hash, _ := bcrypt.GenerateFromPassword([]byte("admin-test-password"), bcrypt.MinCost)
	if err := db.Create(&model.Admin{ID: "ADM.000001", Email: "master@test.invalid", Password: string(hash), IsMaster: true}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&model.Admin{ID: "ADM.000002", Email: "staff@test.invalid", Password: string(hash)}).Error; err != nil {
		t.Fatal(err)
	}
	ownerHash, _ := bcrypt.GenerateFromPassword([]byte("owner-test-password"), bcrypt.MinCost)
	p := string(ownerHash)
	owner := model.User{ID: 123, Nama: "Test Owner", Email: "owner@test.invalid", Password: &p, Status: 1}
	if err := db.Create(&owner).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&model.Outlet{ID: "123.001", UserID: 123, Nama: "Test Outlet", Status: 1, TrialExpiresAt: time.Now().Add(time.Hour)}).Error; err != nil {
		t.Fatal(err)
	}
	s := NewMasterLoginKeyService(db)
	auth := NewAuthService(db)
	auth.masterLoginLimiter = func(string, string) bool { return true }
	attempt := MasterLoginAttempt{IP: "127.0.0.1", UserAgent: "integration-test"}
	status, err := s.Status()
	if err != nil || status.Enabled {
		t.Fatal("must start disabled")
	}
	if err := s.Rotate("ADM.000002", "chosen-key-123", false, attempt); err != ErrMasterKeyAccess {
		t.Fatal("staff may not rotate")
	}
	if err := s.Rotate("ADM.000001", "short", false, attempt); err != ErrMasterKeyFormat {
		t.Fatal("short key accepted")
	}
	key := "chosen-key-123"
	if err := s.Rotate("ADM.000001", key, false, attempt); err != nil {
		t.Fatal(err)
	}
	status, _ = s.Status()
	version := status.Version
	serialized, _ := json.Marshal(status)
	if strings.Contains(string(serialized), key) || strings.Contains(string(serialized), status.Hash) || status.Hash == key {
		t.Fatal("secret leaked")
	}
	_, normalToken, _, _, _, _, err := auth.Login(owner.Email, "owner-test-password")
	if err != nil {
		t.Fatal(err)
	}
	if parseMasterTestToken(t, normalToken).MasterKeyVersion != "" {
		t.Fatal("normal session marked support")
	}
	auth.masterLoginLimiter = func(string, string) bool { return false }
	if _, _, _, _, _, _, err := auth.Login(owner.Email, "owner-test-password", attempt); err != nil {
		t.Fatal("limiter blocked ordinary password")
	}
	if _, _, _, _, _, _, err := auth.Login(owner.Email, key, attempt); err != ErrMasterKeyRate {
		t.Fatal("master fallback must be throttled")
	}
	auth.masterLoginLimiter = func(string, string) bool { return true }
	_, supportToken, _, _, _, _, err := auth.Login(owner.Email, key, attempt)
	if err != nil {
		t.Fatal(err)
	}
	claims := parseMasterTestToken(t, supportToken)
	if claims.MasterKeyVersion != version || !s.IsActive(version) {
		t.Fatal("missing support marker")
	}
	refreshed, err := auth.RefreshToken("123", "user", *claims)
	if err != nil {
		t.Fatal(err)
	}
	refreshClaims := parseMasterTestToken(t, refreshed)
	if refreshClaims.MasterKeyVersion != version || refreshClaims.ExpiresAt.Unix() != claims.ExpiresAt.Unix() {
		t.Fatal("refresh stripped support identity")
	}
	status, _ = s.Status()
	if status.LastUsedAt == nil {
		t.Fatal("usage timestamp missing")
	}
	if err := db.Model(&owner).Update("usr_password", nil).Error; err != nil {
		t.Fatal(err)
	}
	if _, _, _, _, _, _, err := auth.Login(owner.Email, key, attempt); err != nil {
		t.Fatal("social-only owner master login failed")
	}
	if err := db.Model(&owner).Update("usr_status", 0).Error; err != nil {
		t.Fatal(err)
	}
	if _, _, _, _, _, _, err := auth.Login(owner.Email, key, attempt); err == nil {
		t.Fatal("inactive owner accepted")
	}
	db.Model(&owner).Update("usr_status", 1)
	db.Model(&model.Outlet{}).Where("ot_id = ?", "123.001").Update("ot_status", 0)
	if _, _, _, _, _, _, err := auth.Login(owner.Email, key, attempt); err == nil {
		t.Fatal("disabled outlet accepted")
	}
	db.Model(&model.Outlet{}).Where("ot_id = ?", "123.001").Update("ot_status", 1)
	newKey := "replacement-key-456"
	if err := s.Rotate("ADM.000001", newKey, false, attempt); err != nil {
		t.Fatal(err)
	}
	if newKey == key || s.IsActive(version) {
		t.Fatal("rotation failed to revoke")
	}
	if _, err := s.Verify(key); err == nil {
		t.Fatal("old key accepted")
	}
	if err := s.Rotate("ADM.000001", "", true, attempt); err != nil {
		t.Fatal(err)
	}
	if _, err := s.Verify(newKey); err == nil {
		t.Fatal("disabled key accepted")
	}
	history, err := s.History()
	if err != nil || len(history) < 5 {
		t.Fatal("audit records missing", err)
	}
}
