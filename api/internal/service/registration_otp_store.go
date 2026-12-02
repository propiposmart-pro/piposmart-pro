package service

import (
	"encoding/json"
	"errors"
	"log"
	"time"

	"piposmart/internal/database"

	"github.com/redis/go-redis/v9"
)

type registrationAction int

const (
	registrationSkip registrationAction = iota
	registrationSave
	registrationDelete
)

type registrationMutator func(entry registrationCode, ok bool) (registrationCode, registrationAction, error)

// updateRegistrationCode membaca lalu mengubah data OTP satu email secara
// atomik. Redis dipakai bila ada; kalau gagal, jatuh ke memori.
func updateRegistrationCode(email string, mutate registrationMutator) error {
	if database.RedisClient != nil {
		handled, err := redisUpdateRegistrationCode(email, mutate)
		if handled {
			return err
		}
		log.Printf("redis OTP pendaftaran gagal: %v", err)
	}

	registrationCodes.Lock()
	defer registrationCodes.Unlock()
	pruneRegistrationOTP(time.Now())
	current, ok := registrationCodes.entries[email]
	next, action, err := mutate(current, ok)
	switch action {
	case registrationSave:
		registrationCodes.entries[email] = next
	case registrationDelete:
		delete(registrationCodes.entries, email)
	}
	return err
}

// handled=false berarti Redis bermasalah atau datanya hanya ada di memori.
func redisUpdateRegistrationCode(email string, mutate registrationMutator) (bool, error) {
	ctx, cancel := database.StateContext()
	defer cancel()
	key := "regotp:" + email

	var result error
	var err error
	// WATCH: ulangi bila data diubah request lain di tengah jalan.
	for attempt := 0; attempt < 10; attempt++ {
		err = database.RedisClient.Watch(ctx, func(tx *redis.Tx) error {
			var current registrationCode
			data, getErr := tx.Get(ctx, key).Bytes()
			ok := getErr == nil
			if getErr != nil && !errors.Is(getErr, redis.Nil) {
				return getErr
			}
			if ok {
				if jsonErr := json.Unmarshal(data, &current); jsonErr != nil {
					return jsonErr
				}
			}
			next, action, mutateErr := mutate(current, ok)
			result = mutateErr
			if action == registrationSkip {
				return nil
			}
			_, execErr := tx.TxPipelined(ctx, func(pipe redis.Pipeliner) error {
				if action == registrationDelete {
					pipe.Del(ctx, key)
					return nil
				}
				value, jsonErr := json.Marshal(next)
				if jsonErr != nil {
					return jsonErr
				}
				ttl := max(
					time.Until(next.windowStart.Add(registrationOTPWindow)),
					time.Until(next.issued.Add(registrationOTPTTL)),
					time.Second,
				)
				pipe.Set(ctx, key, value, ttl)
				return nil
			})
			return execErr
		}, key)
		if !errors.Is(err, redis.TxFailedErr) {
			break
		}
	}
	if errors.Is(err, redis.TxFailedErr) {
		// Terlalu ramai untuk satu email: tolak, jangan lolos lewat memori.
		return true, ErrRegistrationOTPLimit
	}
	if err != nil {
		return false, err
	}
	return true, result
}

func takeRegistrationIPQuota(ip string, now time.Time) error {
	if n, ok := database.IncrWindow("regotp-ip:"+ip, registrationIPWindow); ok {
		if n > registrationIPMaxSends {
			return ErrRegistrationOTPIPLimit
		}
		return nil
	}

	// Cadangan memori. Aman dari deadlock: saat Redis mati pemanggil sudah
	// memegang kunci registrationCodes, jadi pakai kunci terpisah.
	registrationIPMu.Lock()
	defer registrationIPMu.Unlock()
	q, ok := registrationCodes.ips[ip]
	if !ok || now.Sub(q.windowStart) >= registrationIPWindow {
		q = ipQuota{windowStart: now}
	}
	if q.sends >= registrationIPMaxSends {
		return ErrRegistrationOTPIPLimit
	}
	q.sends++
	registrationCodes.ips[ip] = q
	return nil
}
