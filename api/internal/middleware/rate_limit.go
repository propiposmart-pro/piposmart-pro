package middleware

import (
	"net/http"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
)

type rateBucket struct {
	count       int
	windowStart time.Time
}

// RateLimit membatasi jumlah request per IP dalam jendela waktu tetap.
// Penyimpanan di memori: cukup untuk satu instance server. Untuk multi-instance,
// pindahkan ke Redis.
func RateLimit(name string, max int, window time.Duration) gin.HandlerFunc {
	var (
		mu      sync.Mutex
		buckets = make(map[string]*rateBucket)
		lastGC  = time.Now()
	)

	return func(c *gin.Context) {
		key := name + "|" + c.ClientIP()
		now := time.Now()

		mu.Lock()
		// Bersihkan bucket kedaluwarsa secara berkala agar memori tidak membengkak.
		if now.Sub(lastGC) > window {
			for k, b := range buckets {
				if now.Sub(b.windowStart) > window {
					delete(buckets, k)
				}
			}
			lastGC = now
		}

		b, ok := buckets[key]
		if !ok || now.Sub(b.windowStart) > window {
			b = &rateBucket{windowStart: now}
			buckets[key] = b
		}
		b.count++
		allowed := b.count <= max
		mu.Unlock()

		if !allowed {
			c.AbortWithStatusJSON(http.StatusTooManyRequests, gin.H{
				"success": false,
				"message": "Terlalu banyak percobaan. Coba lagi beberapa menit lagi.",
			})
			return
		}
		c.Next()
	}
}
