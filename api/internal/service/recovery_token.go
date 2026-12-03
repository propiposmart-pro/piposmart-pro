package service

import (
	crand "crypto/rand"
	"encoding/hex"
	"encoding/json"
	"log"
	"piposmart/internal/database"
	"sync"
	"time"
)

// Recovery token mengikat alur lupa password ke akun di sisi server.
// Client hanya membawa token opak ini, sehingga email dan nomor HP asli
// tidak perlu dikirim ulang (dan tidak bisa diganti oleh client).
const recoveryTokenTTL = 15 * time.Minute

type recoveryEntry struct {
	Email     string
	Phone     string
	ExpiresAt time.Time
}

var (
	recoveryStorage = make(map[string]recoveryEntry)
	recoveryMu      sync.Mutex
)

// IssueRecoveryToken membuat token acak untuk pasangan email+HP yang sudah
// tervalidasi di server.
func IssueRecoveryToken(email, phone string) (string, error) {
	var b [32]byte
	if _, err := crand.Read(b[:]); err != nil {
		return "", err
	}
	token := hex.EncodeToString(b[:])

	if database.RedisClient != nil {
		ctx, cancel := database.StateContext()
		defer cancel()
		data, err := json.Marshal(recoveryEntry{Email: email, Phone: phone})
		if err != nil {
			return "", err
		}
		err = database.RedisClient.Set(ctx, "recovery:"+token, data, recoveryTokenTTL).Err()
		if err == nil {
			return token, nil
		}
		log.Printf("redis simpan token pemulihan gagal: %v", err)
	}

	recoveryMu.Lock()
	defer recoveryMu.Unlock()
	pruneRecoveryLocked()
	recoveryStorage[token] = recoveryEntry{
		Email:     email,
		Phone:     phone,
		ExpiresAt: time.Now().Add(recoveryTokenTTL),
	}
	return token, nil
}

// ResolveRecoveryToken mengembalikan email dan HP untuk token yang masih berlaku.
func ResolveRecoveryToken(token string) (string, string, bool) {
	if database.RedisClient != nil {
		ctx, cancel := database.StateContext()
		defer cancel()
		data, err := database.RedisClient.Get(ctx, "recovery:"+token).Bytes()
		var entry recoveryEntry
		if err == nil && json.Unmarshal(data, &entry) == nil {
			return entry.Email, entry.Phone, true
		}
	}

	recoveryMu.Lock()
	defer recoveryMu.Unlock()
	entry, ok := recoveryStorage[token]
	if !ok || time.Now().After(entry.ExpiresAt) {
		delete(recoveryStorage, token)
		return "", "", false
	}
	return entry.Email, entry.Phone, true
}

// ConsumeRecoveryToken menghapus token setelah password berhasil diganti.
func ConsumeRecoveryToken(token string) {
	if database.RedisClient != nil {
		ctx, cancel := database.StateContext()
		defer cancel()
		if err := database.RedisClient.Del(ctx, "recovery:"+token).Err(); err != nil {
			log.Printf("redis hapus token pemulihan gagal: %v", err)
		}
	}

	recoveryMu.Lock()
	defer recoveryMu.Unlock()
	delete(recoveryStorage, token)
}

func pruneRecoveryLocked() {
	now := time.Now()
	for k, v := range recoveryStorage {
		if now.After(v.ExpiresAt) {
			delete(recoveryStorage, k)
		}
	}
}
