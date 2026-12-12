// Package cache keeps hot, low-churn reads (restaurant list/detail, categories) in Redis
// for two minutes. Caching is an optimization, never a correctness dependency: any Redis
// error is logged and the value is computed as usual.
package cache

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"time"

	"github.com/redis/go-redis/v9"
)

const ttl = 2 * time.Minute

type Cache struct {
	rdb *redis.Client
}

func New(rdb *redis.Client) *Cache { return &Cache{rdb: rdb} }

// Get returns the cached value for key or computes, stores and returns it.
func Get[T any](ctx context.Context, c *Cache, key string, compute func() (T, error)) (T, error) {
	if c != nil && c.rdb != nil {
		raw, err := c.rdb.Get(ctx, "cache:"+key).Bytes()
		if err == nil {
			var v T
			if err := json.Unmarshal(raw, &v); err == nil {
				return v, nil
			}
			slog.Warn("cache entry unreadable, recomputing", "key", key)
		} else if !errors.Is(err, redis.Nil) {
			slog.Warn("cache GET failed, falling through", "key", key, "err", err)
		}
	}
	v, err := compute()
	if err != nil {
		return v, err
	}
	if c != nil && c.rdb != nil {
		if raw, err := json.Marshal(v); err == nil {
			if err := c.rdb.Set(ctx, "cache:"+key, raw, ttl).Err(); err != nil {
				slog.Warn("cache PUT failed", "key", key, "err", err)
			}
		}
	}
	return v, nil
}

// Evict drops cached keys so the next read recomputes them; errors only log.
func (c *Cache) Evict(ctx context.Context, keys ...string) {
	if c == nil || c.rdb == nil || len(keys) == 0 {
		return
	}
	full := make([]string, len(keys))
	for i, k := range keys {
		full[i] = "cache:" + k
	}
	if err := c.rdb.Del(ctx, full...).Err(); err != nil {
		slog.Warn("cache DEL failed", "keys", keys, "err", err)
	}
}
