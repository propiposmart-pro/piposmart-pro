package database

import (
	"context"
	"log"
	"time"

	"github.com/redis/go-redis/v9"
)

// State bersama antar salinan API (OTP, token pemulihan, pembatas request).
// Pemanggil wajib menyiapkan cadangan memori untuk saat Redis tidak tersedia.

var rateLimitScript = redis.NewScript(`
local n = redis.call('INCR', KEYS[1])
if n == 1 then redis.call('PEXPIRE', KEYS[1], ARGV[1]) end
return n`)

// StateContext memberi batas waktu pendek untuk operasi Redis.
func StateContext() (context.Context, context.CancelFunc) {
	return cacheContext()
}

// IncrWindow menambah penghitung jendela tetap secara atomik.
// ok=false berarti Redis tidak bisa dipakai.
func IncrWindow(key string, window time.Duration) (int64, bool) {
	if RedisClient == nil {
		return 0, false
	}
	ctx, cancel := StateContext()
	defer cancel()
	n, err := rateLimitScript.Run(ctx, RedisClient, []string{key}, window.Milliseconds()).Int64()
	if err != nil {
		log.Printf("redis penghitung %s gagal: %v", key, err)
		return 0, false
	}
	return n, true
}
