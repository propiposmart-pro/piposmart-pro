package service

import (
	"log"
	"strconv"
	"time"

	"piposmart/internal/database"

	"github.com/redis/go-redis/v9"
)

const otpTTL = 5 * time.Minute

type otpVerdict int

const (
	otpUnavailable otpVerdict = iota // tidak ada di Redis / Redis mati
	otpOK
	otpBlocked
	otpWrong
)

// Dijalankan atomik di Redis: tebakan bersamaan tidak bisa melewati batas
// percobaan, dan kode sekali pakai tidak bisa dipakai dua kali.
var otpVerifyScript = redis.NewScript(`
local h = redis.call('HMGET', KEYS[1], 'code', 'attempts')
if not h[1] then return 0 end
local max = tonumber(ARGV[3])
if tonumber(h[2] or '0') >= max then redis.call('DEL', KEYS[1]) return 2 end
if h[1] ~= ARGV[1] then
  if redis.call('HINCRBY', KEYS[1], 'attempts', 1) >= max then redis.call('DEL', KEYS[1]) end
  return 3
end
if ARGV[2] == '0' then redis.call('DEL', KEYS[1]) end
return 1`)

func otpKey(phone string) string { return "otp:" + phone }

func redisStoreOTP(phone, code string) bool {
	if database.RedisClient == nil {
		return false
	}
	ctx, cancel := database.StateContext()
	defer cancel()
	pipe := database.RedisClient.TxPipeline()
	pipe.Del(ctx, otpKey(phone))
	pipe.HSet(ctx, otpKey(phone), "code", code, "sent", time.Now().UnixMilli(), "attempts", 0)
	pipe.Expire(ctx, otpKey(phone), otpTTL)
	if _, err := pipe.Exec(ctx); err != nil {
		log.Printf("redis simpan OTP gagal: %v", err)
		return false
	}
	return true
}

func redisGetOTP(phone string) (otpEntry, bool) {
	if database.RedisClient == nil {
		return otpEntry{}, false
	}
	ctx, cancel := database.StateContext()
	defer cancel()
	h, err := database.RedisClient.HGetAll(ctx, otpKey(phone)).Result()
	if err != nil || h["code"] == "" {
		return otpEntry{}, false
	}
	sent, _ := strconv.ParseInt(h["sent"], 10, 64)
	attempts, _ := strconv.Atoi(h["attempts"])
	sentAt := time.UnixMilli(sent)
	return otpEntry{Code: h["code"], SentAt: sentAt, ExpiresAt: sentAt.Add(otpTTL), Attempts: attempts}, true
}

func redisVerifyOTP(phone, code string, persist bool) otpVerdict {
	if database.RedisClient == nil {
		return otpUnavailable
	}
	ctx, cancel := database.StateContext()
	defer cancel()
	keep := "0"
	if persist {
		keep = "1"
	}
	n, err := otpVerifyScript.Run(ctx, database.RedisClient, []string{otpKey(phone)}, code, keep, otpMaxAttempts).Int()
	if err != nil {
		log.Printf("redis verifikasi OTP gagal: %v", err)
		return otpUnavailable
	}
	return otpVerdict(n)
}
