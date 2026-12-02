package v1

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
)

func idemRouter(actor string, calls *int32, status int, delay time.Duration) *gin.Engine {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	r.POST("/pay", func(c *gin.Context) {
		c.Set("actor_type", "user")
		c.Set("actor_id", actor)
		c.Next()
	}, Idempotency(), func(c *gin.Context) {
		atomic.AddInt32(calls, 1)
		time.Sleep(delay)
		c.JSON(status, gin.H{"status": status == 200})
	})
	return r
}

func doPay(r *gin.Engine, key string) *httptest.ResponseRecorder {
	w := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodPost, "/pay", strings.NewReader("{}"))
	req.Header.Set("Idempotency-Key", key)
	r.ServeHTTP(w, req)
	return w
}

// Klik ganda / retry dengan kunci sama: pembayaran hanya diproses sekali.
func TestIdempotentReplayDoesNotReprocess(t *testing.T) {
	var calls int32
	r := idemRouter("u-replay", &calls, 200, 0)
	first := doPay(r, "key-replay-1")
	second := doPay(r, "key-replay-1")

	if calls != 1 {
		t.Fatalf("handler dipanggil %d kali, seharusnya 1", calls)
	}
	if second.Code != first.Code || second.Body.String() != first.Body.String() {
		t.Fatal("respons ulang harus identik dengan respons pertama")
	}
	if second.Header().Get("Idempotent-Replayed") != "true" {
		t.Fatal("respons ulang harus diberi penanda Idempotent-Replayed")
	}
}

// Dua request bersamaan dengan kunci sama: satu diproses, satunya ditolak 409.
func TestConcurrentDuplicateIsRejected(t *testing.T) {
	var calls int32
	r := idemRouter("u-concurrent", &calls, 200, 200*time.Millisecond)

	var wg sync.WaitGroup
	codes := make([]int, 2)
	for i := range codes {
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			codes[i] = doPay(r, "key-concurrent-1").Code
		}(i)
	}
	wg.Wait()

	if calls != 1 {
		t.Fatalf("handler dipanggil %d kali, seharusnya 1", calls)
	}
	ok, conflict := 0, 0
	for _, c := range codes {
		switch c {
		case 200:
			ok++
		case 409:
			conflict++
		}
	}
	if ok != 1 || conflict != 1 {
		t.Fatalf("hasil bersamaan salah: %v", codes)
	}
}

// Gagal di server (5xx) melepas kunci, sehingga retry diproses ulang.
func TestRetryAfterServerErrorIsProcessed(t *testing.T) {
	var calls int32
	r := idemRouter("u-retry", &calls, 500, 0)
	doPay(r, "key-retry-1")
	doPay(r, "key-retry-1")
	if calls != 2 {
		t.Fatalf("setelah 5xx, retry harus diproses lagi; handler dipanggil %d kali", calls)
	}
}

// Kunci sama dari aktor berbeda tidak saling memengaruhi.
func TestKeyIsScopedPerActor(t *testing.T) {
	var a, b int32
	ra := idemRouter("u-scope-a", &a, 200, 0)
	rb := idemRouter("u-scope-b", &b, 200, 0)
	doPay(ra, "key-shared")
	doPay(rb, "key-shared")
	if a != 1 || b != 1 {
		t.Fatalf("kunci harus terpisah per aktor: a=%d b=%d", a, b)
	}
}
