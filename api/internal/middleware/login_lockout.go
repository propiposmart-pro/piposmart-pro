package middleware

import (
	"strings"
	"sync"
	"time"
)

// Penguncian login per akun: dipakai bersama rate limit per IP. Dikunci per
// email (termasuk email yang tidak terdaftar), sehingga tidak membocorkan
// keberadaan akun.
const (
	loginMaxFailures = 5
	loginFailWindow  = 15 * time.Minute
	loginLockFor     = 15 * time.Minute
)

type lockState struct {
	failures    int
	windowStart time.Time
	lockedUntil time.Time
}

var (
	lockMu sync.Mutex
	locks  = make(map[string]*lockState)
)

func lockKey(email string) string { return strings.ToLower(strings.TrimSpace(email)) }

// IsLoginLocked melaporkan apakah email sedang dikunci.
func IsLoginLocked(email string) bool {
	lockMu.Lock()
	defer lockMu.Unlock()
	st, ok := locks[lockKey(email)]
	return ok && time.Now().Before(st.lockedUntil)
}

// RecordLoginFailure mencatat kegagalan dan mengunci akun setelah batas tercapai.
func RecordLoginFailure(email string) {
	lockMu.Lock()
	defer lockMu.Unlock()
	now := time.Now()
	key := lockKey(email)
	st, ok := locks[key]
	if !ok || now.Sub(st.windowStart) > loginFailWindow {
		st = &lockState{windowStart: now}
		locks[key] = st
	}
	st.failures++
	if st.failures >= loginMaxFailures {
		st.lockedUntil = now.Add(loginLockFor)
		st.failures = 0
		st.windowStart = now
	}
	// Bersihkan entri lama agar memori tidak membengkak.
	if len(locks) > 10000 {
		for k, v := range locks {
			if now.After(v.lockedUntil) && now.Sub(v.windowStart) > loginFailWindow {
				delete(locks, k)
			}
		}
	}
}

// ClearLoginFailures dipanggil setelah login berhasil.
func ClearLoginFailures(email string) {
	lockMu.Lock()
	defer lockMu.Unlock()
	delete(locks, lockKey(email))
}
