package database

import (
	"context"
	"log"
	"strings"
	"time"
)

// InvalidateNotificationCaches clears both legacy and actor-scoped keys.
// Scan once for a broadcast rather than once per target outlet.
func InvalidateNotificationCaches(outlets ...string) {
	if RedisClient == nil || len(outlets) == 0 {
		return
	}
	targets := map[string]bool{}
	keys := []string{}
	for _, id := range outlets {
		targets[id] = true
		keys = append(keys, "notif:list:"+id, "notif:unread:"+id)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	iter := RedisClient.Scan(ctx, 0, "notif:*", 1000).Iterator()
	for iter.Next(ctx) {
		key := iter.Val()
		parts := strings.SplitN(key, ":", 4)
		if len(parts) >= 3 && (parts[1] == "list" || parts[1] == "unread") && targets[parts[2]] {
			keys = append(keys, key)
		}
	}
	if err := iter.Err(); err != nil {
		log.Printf("notification cache scan: %v", err)
	}
	if err := RedisClient.Del(ctx, keys...).Err(); err != nil {
		log.Printf("notification cache purge: %v", err)
	}
}
