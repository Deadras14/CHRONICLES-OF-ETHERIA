package social

import (
	"strings"
	"testing"
	"time"
)

func TestSanitizeAndRateLimit(t *testing.T) {
	if _, ok := SanitizeChatMessage("   "); ok {
		t.Fatalf("empty message should be rejected")
	}
	clean, ok := SanitizeChatMessage("Hello <script>alert(1)</script>")
	if !ok || strings.Contains(clean, "<script>") {
		t.Fatalf("expected HTML escaping, got: %s", clean)
	}
	long := strings.Repeat("a", MaxChatLength+50)
	trimmed, ok := SanitizeChatMessage(long)
	if !ok || len([]rune(trimmed)) != MaxChatLength {
		t.Fatalf("expected truncation to %d, got %d", MaxChatLength, len([]rune(trimmed)))
	}

	rl := NewRateLimiter()
	for i := 0; i < ChatMaxInWindow; i++ {
		if !rl.Allow("c1", ChatMaxInWindow, 5*time.Second) {
			t.Fatalf("expected message %d allowed", i)
		}
	}
	if rl.Allow("c1", ChatMaxInWindow, 5*time.Second) {
		t.Fatalf("expected rate limit rejection after %d messages", ChatMaxInWindow)
	}
}
