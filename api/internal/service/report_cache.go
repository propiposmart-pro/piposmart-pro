package service

import (
	"piposmart/internal/database"
	"time"
)

// cachedReport membungkus fungsi laporan dengan cache Redis. Cache dibersihkan
// oleh penulisan transaksi (prefix finance:*, report:*) dan pelanggan
// (prefix customer:report:*).
func cachedReport[T any](key string, ttl time.Duration, fn func() (T, error)) (T, error) {
	var cached T
	if database.GetCache(key, &cached) {
		return cached, nil
	}
	res, err := fn()
	if err != nil {
		return res, err
	}
	database.SetCache(key, res, ttl)
	return res, nil
}
