// internal/middleware/jwt.go
package middleware

import (
	"errors"
	"fmt"
	"gorm.io/gorm"
	"log"
	"net/http"
	"piposmart/internal/config"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v5"
)

// OutletStatusChecker is a hook that can be set by the main package to check if an outlet is active
var OutletStatusChecker func(outletID string) (bool, error)

// OutletAccessChecker mengembalikan false bila langganan outlet sudah habis.
// Rute langganan & autentikasi tetap bisa diakses agar pengguna bisa perpanjang.
var OutletAccessChecker func(outletID string) (bool, error)

var subscriptionExemptPrefixes = []string{"/api/v1/subscriptions", "/api/v1/auth", "/api/v1/ws", "/api/v1/notifications", "/api/v1/layanan", "/api/v1/pelanggan", "/api/v1/employees", "/api/v1/expenses", "/api/v1/report", "/api/v1/report-customer", "/api/v1/finance", "/api/v1/transactions", "/api/v1/status"}

type PegawaiSessionState struct {
	TokenVersion    int
	Status          int
	Deleted         bool
	RolePermissions string
}

var PegawaiSessionStateChecker func(actorID string) (PegawaiSessionState, error)
var MasterKeySessionChecker func(version string) bool

// UserSessionVersionChecker mengembalikan versi sesi terkini untuk owner (ac_user).
var UserSessionVersionChecker func(actorID string) (int, error)

type Claims struct {
	ActorID          string `json:"actor_id"`
	ActorType        string `json:"actor_type"`
	OutletID         string `json:"outlet_id"`
	RoleID           string `json:"role_id"`
	Permissions      string `json:"permissions"` // JSON String dari ac_role
	PackageID        uint   `json:"package_id"`
	TokenVersion     int    `json:"token_version,omitempty"`
	MasterKeyVersion string `json:"master_key_version,omitempty"`
	jwt.RegisteredClaims
}

func JWTAuth() gin.HandlerFunc {
	return func(c *gin.Context) {
		auth := c.GetHeader("Authorization")
		if auth == "" {
			log.Printf(
				"auth:jwt unauthorized reason=missing_authorization method=%s path=%s ip=%s ua=%q",
				c.Request.Method,
				c.Request.URL.Path,
				c.ClientIP(),
				c.Request.UserAgent(),
			)
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"message": "Missing token"})
			return
		}

		if !strings.HasPrefix(auth, "Bearer ") {
			log.Printf(
				"auth:jwt unauthorized reason=invalid_bearer_format method=%s path=%s ip=%s auth_prefix=%q",
				c.Request.Method,
				c.Request.URL.Path,
				c.ClientIP(),
				safePrefix(auth),
			)
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"message": "Invalid token"})
			return
		}

		tokenStr := strings.TrimSpace(strings.TrimPrefix(auth, "Bearer "))
		if tokenStr == "" {
			log.Printf(
				"auth:jwt unauthorized reason=empty_token method=%s path=%s ip=%s",
				c.Request.Method,
				c.Request.URL.Path,
				c.ClientIP(),
			)
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"message": "Missing token"})
			return
		}

		token, err := jwt.ParseWithClaims(tokenStr, &Claims{}, func(t *jwt.Token) (interface{}, error) {
			if _, ok := t.Method.(*jwt.SigningMethodHMAC); !ok {
				return nil, fmt.Errorf("unexpected signing method: %v", t.Header["alg"])
			}
			return config.JWTSecret, nil
		})

		if err != nil || !token.Valid {
			log.Printf(
				"auth:jwt unauthorized reason=%s method=%s path=%s ip=%s token_prefix=%s",
				describeJWTError(err, token),
				c.Request.Method,
				c.Request.URL.Path,
				c.ClientIP(),
				safePrefix(tokenStr),
			)
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"message": "Invalid token"})
			return
		}

		claims, ok := token.Claims.(*Claims)
		if !ok {
			log.Printf(
				"auth:jwt unauthorized reason=claims_type_assert_failed method=%s path=%s ip=%s token_prefix=%s",
				c.Request.Method,
				c.Request.URL.Path,
				c.ClientIP(),
				safePrefix(tokenStr),
			)
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"message": "Failed to parse claims"})
			return
		}

		if claims.MasterKeyVersion != "" && (claims.ActorType != "user" || MasterKeySessionChecker == nil || !MasterKeySessionChecker(claims.MasterKeyVersion)) {
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"status": false, "message": "Sesi master key dicabut. Silakan login ulang.", "force_logout": true})
			return
		}
		c.Set("master_key_version", claims.MasterKeyVersion)
		// Set ke context agar bisa dibaca oleh middleware dan controller
		// Kita simpan semuanya sebagai string/tipe aslinya agar tidak ada data loss
		c.Set("actor_id", claims.ActorID)
		if claims.ExpiresAt != nil {
			c.Set("token_expires_at", claims.ExpiresAt.Time)
		}
		c.Set("actor_type", claims.ActorType)
		c.Set("outlet_id", claims.OutletID)
		c.Set("role_id", claims.RoleID)
		c.Set("role_permissions", claims.Permissions)
		c.Set("package_id", claims.PackageID)
		c.Set("token_version", claims.TokenVersion)

		// ---------------------------------------------------------------------
		// Cek Status Outlet
		// ---------------------------------------------------------------------
		if claims.OutletID != "" && OutletStatusChecker != nil {
			isActive, err := OutletStatusChecker(claims.OutletID)
			if err == nil && !isActive {
				log.Printf(
					"auth:jwt unauthorized reason=outlet_inactive method=%s path=%s ip=%s outlet=%s",
					c.Request.Method,
					c.Request.URL.Path,
					c.ClientIP(),
					claims.OutletID,
				)
				c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
					"status":       false,
					"message":      "Akses Ditolak: Outlet ini telah dinonaktifkan. Anda telah di-logout dari sesi ini.",
					"force_logout": true,
				})
				return
			}
		}

		exempt := isSubscriptionExempt(c.Request.Method, c.Request.URL.Path)
		lockedReport := isSubscriptionLockedReport(c.Request.Method, c.Request.URL.Path)
		if claims.OutletID != "" && OutletAccessChecker != nil && (!exempt || lockedReport) {
			canAccess, err := OutletAccessChecker(claims.OutletID)
			if err == nil && !canAccess {
				c.AbortWithStatusJSON(http.StatusForbidden, gin.H{
					"status":  false,
					"code":    "SUBSCRIPTION_EXPIRED",
					"message": "Masa langganan outlet sudah habis. Perpanjang paket untuk melanjutkan.",
				})
				return
			}
		}

		if claims.ActorType == "pegawai" && PegawaiSessionStateChecker != nil {
			state, err := PegawaiSessionStateChecker(claims.ActorID)
			// Gangguan baca database bukan alasan memutus sesi pegawai.
			if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
				log.Printf("auth:jwt pegawai state lookup failed actor=%s err=%v", claims.ActorID, err)
				c.AbortWithStatusJSON(http.StatusServiceUnavailable, gin.H{
					"status":  false,
					"message": "Server sedang sibuk. Silakan coba lagi.",
				})
				return
			}
			if err != nil || state.Status != 1 || state.Deleted {
				log.Printf(
					"auth:jwt unauthorized reason=employee_inactive_or_deleted method=%s path=%s ip=%s actor=%s status=%d deleted=%t err=%v",
					c.Request.Method, c.Request.URL.Path, c.ClientIP(), claims.ActorID, state.Status, state.Deleted, err,
				)
				c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
					"status":       false,
					"message":      "Akun pegawai telah dinonaktifkan. Hubungi pemilik outlet.",
					"force_logout": true,
				})
				return
			}
			if state.TokenVersion != claims.TokenVersion {
				log.Printf(
					"auth:jwt unauthorized reason=token_version_mismatch method=%s path=%s ip=%s actor=%s token_version=%d current_version=%d",
					c.Request.Method,
					c.Request.URL.Path,
					c.ClientIP(),
					claims.ActorID,
					claims.TokenVersion,
					state.TokenVersion,
				)
				c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
					"status":       false,
					"message":      "Sesi telah diakhiri. Silakan login ulang.",
					"force_logout": true,
				})
				return
			}
			// Permission role dapat berubah tanpa memutus sesi pegawai. Ambil
			// nilai terkini dari database, bukan snapshot di JWT lama.
			c.Set("role_permissions", state.RolePermissions)
		}

		// Satu sesi aktif per akun owner: token dari login lama di perangkat lain ditolak.
		if claims.ActorType == "user" && UserSessionVersionChecker != nil {
			current, err := UserSessionVersionChecker(claims.ActorID)
			if err != nil || current != claims.TokenVersion {
				log.Printf(
					"auth:jwt unauthorized reason=user_session_replaced method=%s path=%s ip=%s actor=%s",
					c.Request.Method, c.Request.URL.Path, c.ClientIP(), claims.ActorID,
				)
				c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{
					"status":       false,
					"message":      "Akun Anda sedang digunakan di perangkat lain. Anda telah keluar dari perangkat ini.",
					"force_logout": true,
				})
				return
			}
		}

		c.Next()
	}
}

// Preserve support identity and the original deadline across refresh/outlet changes.
func MasterKeySession(c *gin.Context) Claims {
	claims := Claims{MasterKeyVersion: c.GetString("master_key_version")}
	if expiry, ok := c.Get("token_expires_at"); ok {
		if t, ok := expiry.(time.Time); ok {
			claims.ExpiresAt = jwt.NewNumericDate(t)
		}
	}
	return claims
}

func safePrefix(value string) string {
	value = strings.TrimSpace(value)
	if value == "" {
		return "-"
	}
	if len(value) > 16 {
		return value[:16]
	}
	return value
}

func describeJWTError(err error, token *jwt.Token) string {
	switch {
	case errors.Is(err, jwt.ErrTokenMalformed):
		return "token_malformed"
	case errors.Is(err, jwt.ErrTokenSignatureInvalid):
		return "token_signature_invalid"
	case errors.Is(err, jwt.ErrTokenExpired):
		return "token_expired"
	case errors.Is(err, jwt.ErrTokenNotValidYet):
		return "token_not_valid_yet"
	case errors.Is(err, jwt.ErrTokenUnverifiable):
		return "token_unverifiable"
	case err != nil:
		return "token_parse_error:" + err.Error()
	case token == nil:
		return "token_nil"
	case !token.Valid:
		return "token_invalid"
	default:
		return "unknown"
	}
}

// subscriptionReadOnlyExemptPaths: data Beranda dan daftar outlet yang tetap
// bisa dibaca saat langganan outlet habis (hanya GET, persis sama path-nya).
var subscriptionReadOnlyExemptPaths = map[string]bool{
	"/api/v1/outlet/profile":    true,
	"/api/v1/outlet/list":       true,
	"/api/v1/dashboard/summary": true,
}

// subscriptionExemptPOSTPaths: aksi yang tetap diizinkan saat langganan habis
// (pindah ke outlet lain yang aktif).
var subscriptionExemptPOSTPaths = map[string]bool{
	"/api/v1/outlet/switch": true,
	"/api/v1/transactions":  true,
}

// subscriptionLockedReportPrefixes: laporan yang dikunci saat langganan habis
// walaupun grup route-nya termasuk pengecualian (penjualan, pengeluaran, dan
// pelanggan tetap terbuka). Hanya berlaku untuk GET. Deposit tidak masuk daftar
// ini karena endpoint-nya juga dipakai layar deposit pelanggan (kasir).
var subscriptionLockedReportPrefixes = []string{
	"/api/v1/finance/report-income",
	"/api/v1/finance/report-piutang",
	"/api/v1/finance/report-profit-loss",
	"/api/v1/finance/omset-growth",
	"/api/v1/report/services",
	"/api/v1/report-customer/top",
}

func isSubscriptionLockedReport(method, path string) bool {
	if method != http.MethodGet {
		return false
	}
	for _, prefix := range subscriptionLockedReportPrefixes {
		if strings.HasPrefix(path, prefix) {
			return true
		}
	}
	return false
}

func isSubscriptionExempt(method, path string) bool {
	for _, prefix := range subscriptionExemptPrefixes {
		if strings.HasPrefix(path, prefix) {
			return true
		}
	}
	if method == http.MethodGet && subscriptionReadOnlyExemptPaths[path] {
		return true
	}
	if method == http.MethodPost && subscriptionExemptPOSTPaths[path] {
		return true
	}
	return false
}
