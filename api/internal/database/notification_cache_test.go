package database

import (
	"context"
	"fmt"
	"github.com/redis/go-redis/v9"
	"os"
	"testing"
	"time"
)

func TestNotificationCacheInvalidationIntegration(t *testing.T) {
	addr := os.Getenv("NOTIFICATION_CACHE_TEST_ADDR")
	if addr == "" {
		t.Skip("NOTIFICATION_CACHE_TEST_ADDR not set")
	}
	client := redis.NewClient(&redis.Options{Addr: addr, Password: os.Getenv("NOTIFICATION_CACHE_TEST_PASSWORD")})
	defer client.Close()
	previous := RedisClient
	RedisClient = client
	defer func() { RedisClient = previous }()
	outlet := fmt.Sprintf("cache-test-%d", time.Now().UnixNano())
	targetKeys := []string{"notif:list:" + outlet, "notif:unread:" + outlet, "notif:list:" + outlet + ":user:1", "notif:list:" + outlet + ":pegawai:PGW1"}
	control := "notif:list:" + outlet + "-other:user:1"
	keys := append(append([]string{}, targetKeys...), control)
	ctx := context.Background()
	defer client.Del(ctx, keys...)
	for _, key := range keys {
		if err := client.Set(ctx, key, "test", 30*time.Second).Err(); err != nil {
			t.Fatal(err)
		}
	}
	InvalidateNotificationCaches(outlet)
	for _, key := range targetKeys {
		count, err := client.Exists(ctx, key).Result()
		if err != nil || count != 0 {
			t.Fatalf("target cache not invalidated: %s %v", key, err)
		}
	}
	if count, err := client.Exists(ctx, control).Result(); err != nil || count != 1 {
		t.Fatal("another outlet cache was affected", err)
	}
}
