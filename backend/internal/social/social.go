package social

import (
	"html"
	"strings"
	"sync"
	"time"
)

const (
	MaxPartySize     = 5
	MaxChatLength    = 240
	InviteExpireSec  = 60
	ChatWindowSec    = 5
	ChatMaxInWindow  = 5
	InviteWindowSec  = 10
	InviteMaxInWin   = 5
)

var ValidChannels = map[string]bool{
	"local":   true,
	"global":  true,
	"party":   true,
	"guild":   true,
	"whisper": true,
	"system":  true,
}

func SanitizeChatMessage(raw string) (string, bool) {
	cleaned := strings.TrimSpace(raw)
	if cleaned == "" {
		return "", false
	}
	cleaned = strings.Map(func(r rune) rune {
		if r < 32 && r != '\t' {
			return -1
		}
		return r
	}, cleaned)
	cleaned = html.EscapeString(cleaned)
	if len([]rune(cleaned)) > MaxChatLength {
		runes := []rune(cleaned)
		cleaned = string(runes[:MaxChatLength])
	}
	if cleaned == "" {
		return "", false
	}
	return cleaned, true
}

type RateLimiter struct {
	mu      sync.Mutex
	buckets map[string][]time.Time
}

func NewRateLimiter() *RateLimiter {
	return &RateLimiter{buckets: make(map[string][]time.Time)}
}

func (rl *RateLimiter) Allow(key string, maxCount int, window time.Duration) bool {
	rl.mu.Lock()
	defer rl.mu.Unlock()
	now := time.Now()
	cutoff := now.Add(-window)
	hist := rl.buckets[key]
	kept := hist[:0]
	for _, ts := range hist {
		if ts.After(cutoff) {
			kept = append(kept, ts)
		}
	}
	if len(kept) >= maxCount {
		rl.buckets[key] = kept
		return false
	}
	kept = append(kept, now)
	rl.buckets[key] = kept
	return true
}
