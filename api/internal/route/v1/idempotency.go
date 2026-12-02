package v1

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strings"
	"sync"
	"time"

	"piposmart/internal/database"

	"github.com/gin-gonic/gin"
)

// Idempotency-Key: request dengan kunci yang sama tidak diproses ulang. Respons
// yang sudah selesai diulang apa adanya. Kunci dibatasi per aktor dan rute.
const (
	idemHeader    = "Idempotency-Key"
	idemMaxKeyLen = 128
	idemLockTTL   = 2 * time.Minute
	idemResultTTL = 24 * time.Hour
)

type idemRecord struct {
	State  string `json:"state"` // "processing" | "done"
	Status int    `json:"status"`
	Body   []byte `json:"body"`
}

// Penyimpanan: Redis bila tersedia (multi-instance), jika tidak memakai memori.
type memEntry struct {
	rec     idemRecord
	expires time.Time
}

var (
	idemMu  sync.Mutex
	idemMem = make(map[string]memEntry)
)

func idemAcquire(key string) (*idemRecord, bool, error) {
	processing := idemRecord{State: "processing"}
	if database.RedisClient != nil {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		raw, _ := json.Marshal(processing)
		ok, err := database.RedisClient.SetNX(ctx, key, raw, idemLockTTL).Result()
		if err != nil {
			return nil, false, err
		}
		if ok {
			return nil, true, nil
		}
		val, err := database.RedisClient.Get(ctx, key).Bytes()
		if err != nil {
			return &processing, false, nil
		}
		var rec idemRecord
		if json.Unmarshal(val, &rec) != nil {
			return &processing, false, nil
		}
		return &rec, false, nil
	}

	idemMu.Lock()
	defer idemMu.Unlock()
	now := time.Now()
	if e, ok := idemMem[key]; ok && now.Before(e.expires) {
		rec := e.rec
		return &rec, false, nil
	}
	idemMem[key] = memEntry{rec: processing, expires: now.Add(idemLockTTL)}
	return nil, true, nil
}

func idemSave(key string, rec idemRecord) {
	rec.State = "done"
	if database.RedisClient != nil {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		raw, _ := json.Marshal(rec)
		_ = database.RedisClient.Set(ctx, key, raw, idemResultTTL).Err()
		return
	}
	idemMu.Lock()
	defer idemMu.Unlock()
	idemMem[key] = memEntry{rec: rec, expires: time.Now().Add(idemResultTTL)}
}

func idemRelease(key string) {
	if database.RedisClient != nil {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		_ = database.RedisClient.Del(ctx, key).Err()
		return
	}
	idemMu.Lock()
	defer idemMu.Unlock()
	delete(idemMem, key)
}

// bufferedWriter menahan respons agar bisa disimpan sebelum dikirim ke klien.
type bufferedWriter struct {
	gin.ResponseWriter
	status int
	body   bytes.Buffer
}

func (w *bufferedWriter) WriteHeader(code int) { w.status = code }
func (w *bufferedWriter) Status() int {
	if w.status == 0 {
		return http.StatusOK
	}
	return w.status
}
func (w *bufferedWriter) Write(b []byte) (int, error) {
	if w.status == 0 {
		w.status = http.StatusOK
	}
	return w.body.Write(b)
}
func (w *bufferedWriter) WriteString(s string) (int, error) { return w.Write([]byte(s)) }
func (w *bufferedWriter) Written() bool                     { return w.status != 0 || w.body.Len() > 0 }
func (w *bufferedWriter) Size() int                         { return w.body.Len() }

// Idempotency membungkus handler yang tidak boleh berjalan dua kali (pembayaran).
func Idempotency() gin.HandlerFunc {
	return func(c *gin.Context) {
		raw := strings.TrimSpace(c.GetHeader(idemHeader))
		if raw == "" {
			c.Next()
			return
		}
		if len(raw) > idemMaxKeyLen {
			c.AbortWithStatusJSON(http.StatusBadRequest, gin.H{"status": false, "message": "Idempotency-Key terlalu panjang"})
			return
		}

		sum := sha256.Sum256([]byte(c.GetString("actor_type") + ":" + c.GetString("actor_id") + "|" + c.FullPath() + "|" + raw))
		key := "idem:" + hex.EncodeToString(sum[:])

		rec, acquired, err := idemAcquire(key)
		if err != nil {
			c.AbortWithStatusJSON(http.StatusServiceUnavailable, gin.H{"status": false, "message": "Layanan sementara tidak tersedia, coba lagi"})
			return
		}
		if !acquired {
			if rec != nil && rec.State == "done" {
				c.Header("Idempotent-Replayed", "true")
				c.Data(rec.Status, "application/json; charset=utf-8", rec.Body)
				c.Abort()
				return
			}
			c.AbortWithStatusJSON(http.StatusConflict, gin.H{"status": false, "message": "Pembayaran dengan kunci ini sedang diproses"})
			return
		}

		bw := &bufferedWriter{ResponseWriter: c.Writer}
		c.Writer = bw
		c.Next()

		status := bw.Status()
		body := bw.body.Bytes()
		if status >= 500 {
			// Kegagalan server: lepas kunci agar klien bisa mencoba ulang.
			idemRelease(key)
		} else {
			idemSave(key, idemRecord{Status: status, Body: append([]byte(nil), body...)})
		}

		c.Writer = bw.ResponseWriter
		c.Writer.WriteHeader(status)
		_, _ = c.Writer.Write(body)
	}
}
