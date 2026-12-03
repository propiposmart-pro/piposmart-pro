package middleware

import (
	"net/http"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
)

// SharedCounter diisi dari main (Redis). Dipakai lewat hook karena package
// database tidak bisa diimpor di sini (import cycle).
var SharedCounter func(key string, window time.Duration) (int64, bool)

func sharedIncr(key string, window time.Duration) (int64, bool) {
	if SharedCounter == nil {
		return 0, false
	}
	return SharedCounter(key, window)
}

type rateBucket struct {
	count       int
	windowStart time.Time
}

// RateLimit membatasi jumlah request per IP dalam jendela waktu tetap.
// Penghitung disimpan di Redis supaya berlaku di semua salinan API. Kalau Redis
// tidak tersedia, dipakai penghitung memori per instance.
func RateLimit(name string, max int, window time.Duration) gin.HandlerFunc {
	var (
		mu      sync.Mutex
		buckets = make(map[string]*rateBucket)
		lastGC  = time.Now()
	)

	return func(c *gin.Context) {
		key := name + "|" + c.ClientIP()
		if n, ok := sharedIncr("ratelimit:"+key, window); ok {
			if n > int64(max) {
				rejectRateLimited(c)
				return
			}
			c.Next()
			return
		}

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
			rejectRateLimited(c)
			return
		}
		c.Next()
	}
}

func rejectRateLimited(c *gin.Context) {
	c.AbortWithStatusJSON(http.StatusTooManyRequests, gin.H{
		"success": false,
		"message": "Terlalu banyak percobaan. Coba lagi beberapa menit lagi.",
	})
}
