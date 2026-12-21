package expansion

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"chronicles-backend/backend/internal/auth"
	_ "github.com/lib/pq"
)

func TestAllocateBatchStatsValidation(t *testing.T) {
	st := StatBlock{STR: 5, AGI: 5, VIT: 5, INT: 5, DEX: 5, LUK: 5, Unspent: 20}

	// Negative rejected
	if _, err := AllocateBatchStats(&st, map[string]int{"str": -1}); err == nil {
		t.Fatal("expected error for negative stat delta")
	}
	// Over-limit rejected
	if _, err := AllocateBatchStats(&st, map[string]int{"str": 25}); err == nil {
		t.Fatal("expected error for exceeding unspent points")
	}
	// Exceeding MaxPrimaryStat rejected
	stHigh := StatBlock{STR: 95, Unspent: 10}
	if _, err := AllocateBatchStats(&stHigh, map[string]int{"str": 5}); err == nil {
		t.Fatal("expected error for exceeding MaxPrimaryStat 99")
	}
	// Valid batch succeeds
	spent, err := AllocateBatchStats(&st, map[string]int{"str": 10, "vit": 6, "dex": 4})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if spent != 20 || st.Unspent != 0 || st.STR != 15 || st.VIT != 11 || st.DEX != 9 {
		t.Fatalf("unexpected stat block after batch allocation: spent=%d st=%+v", spent, st)
	}
}

func TestAuthoritativeSkillPointsNoDuplication(t *testing.T) {
	if got := AuthoritativeSkillPointsForLevel(1); got != 3 {
		t.Fatalf("expected 3 skill points at lv1, got %d", got)
	}
	if got := AuthoritativeSkillPointsForLevel(100); got != 300 {
		t.Fatalf("expected 300 skill points at lv100, got %d", got)
	}
}

func TestStatAndSkillResetsEndToEndPostgres(t *testing.T) {
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "host=localhost dbname=chronicles_etheria sslmode=disable"
	}
	db, err := sql.Open("postgres", dsn)
	if err != nil {
		t.Skipf("postgres unavailable: %v", err)
	}
	defer db.Close()
	if err := db.Ping(); err != nil {
		t.Skipf("postgres ping failed: %v", err)
	}

	// Verify 0033 columns exist
	var hasCol int
	if err := db.QueryRow(`SELECT COUNT(*) FROM information_schema.columns WHERE table_name='characters' AND column_name='free_stat_resets_remaining'`).Scan(&hasCol); err != nil || hasCol == 0 {
		t.Skip("migration 0033 not applied yet")
	}

	// Create temporary test account + session + Lv20 character
	suffix := fmt.Sprintf("rst_%d", time.Now().UnixNano())
	var acctID int
	err = db.QueryRow(
		`INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role) VALUES ($1, $1, $2, $2, 'test_hash', 'PLAYER') RETURNING id`,
		suffix, suffix+"@etheria.test",
	).Scan(&acctID)
	if err != nil {
		t.Fatalf("create test account: %v", err)
	}
	defer db.Exec(`DELETE FROM accounts WHERE id = $1`, acctID)

	tok := "tok_" + suffix
	_, err = db.Exec(
		`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`,
		acctID, auth.HashSessionToken(tok),
	)
	if err != nil {
		t.Fatalf("create test session: %v", err)
	}

	var charID int
	charName := "TestHero" + suffix[len(suffix)-5:]
	err = db.QueryRow(`
		INSERT INTO characters (account_id, name, normalized_name, class_id, level, experience, gold, stat_str, stat_agi, stat_vit, stat_int, stat_dex, stat_luk, unspent_stat_points, free_stat_resets_remaining, free_skill_resets_remaining)
		VALUES ($1, $2, $3, 'warrior', 20, 5000, 60000, 15, 10, 12, 5, 8, 5, 70, 3, 3)
		RETURNING id
	`, acctID, charName, charName).Scan(&charID)
	if err != nil {
		t.Fatalf("create test character: %v", err)
	}

	svc := NewService(db)
	mux := http.NewServeMux()
	svc.RegisterRoutes(mux)

	doPost := func(path string, payload any) *httptest.ResponseRecorder {
		b, _ := json.Marshal(payload)
		req := httptest.NewRequest(http.MethodPost, path, bytes.NewReader(b))
		req.Header.Set("Authorization", "Bearer "+tok)
		req.Header.Set("Content-Type", "application/json")
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)
		return rec
	}

	// 1. Batch stat allocation
	rec := doPost("/api/expansion/stats/allocate_batch", map[string]any{
		"character_id": charID,
		"deltas":       map[string]int{"str": 10, "vit": 5},
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("batch alloc expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// 2. Three free stat resets (1st, 2nd, 3rd)
	for i := 1; i <= 3; i++ {
		rec = doPost("/api/expansion/stats/reset", map[string]any{
			"character_id":    charID,
			"idempotency_key": fmt.Sprintf("stat_reset_%s_%d", suffix, i),
		})
		if rec.Code != http.StatusOK {
			t.Fatalf("free stat reset #%d failed: %d %s", i, rec.Code, rec.Body.String())
		}
		var out map[string]any
		_ = json.Unmarshal(rec.Body.Bytes(), &out)
		if int(out["free_stat_resets_remaining"].(float64)) != 3-i {
			t.Fatalf("expected %d free stat resets remaining, got %v", 3-i, out["free_stat_resets_remaining"])
		}
	}

	// 3. Duplicate idempotency key blocked (409)
	rec = doPost("/api/expansion/stats/reset", map[string]any{
		"character_id":    charID,
		"idempotency_key": fmt.Sprintf("stat_reset_%s_3", suffix),
	})
	if rec.Code != http.StatusConflict {
		t.Fatalf("expected 409 for duplicate idempotency key, got %d", rec.Code)
	}

	// 4. Fourth stat reset without scroll blocked (402)
	rec = doPost("/api/expansion/stats/reset", map[string]any{
		"character_id":    charID,
		"idempotency_key": fmt.Sprintf("stat_reset_%s_4_noscroll", suffix),
	})
	if rec.Code != http.StatusPaymentRequired {
		t.Fatalf("expected 402 without scroll, got %d: %s", rec.Code, rec.Body.String())
	}

	// 5. Unconfigured payment provider returns honest 503 (never simulates success)
	rec = doPost("/api/expansion/resets/acquire_scroll", map[string]any{
		"character_id": charID,
		"item_id":      ItemStatResetScroll,
		"method":       "payment",
		"provider":     "gcash",
	})
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 for unconfigured payment provider, got %d", rec.Code)
	}

	// 6. Acquire Stat Reset Scroll via F2P earned Gold (25,000G) and succeed 4th reset
	rec = doPost("/api/expansion/resets/acquire_scroll", map[string]any{
		"character_id": charID,
		"item_id":      ItemStatResetScroll,
		"method":       "gameplay_gold",
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 acquiring stat scroll with gold, got %d: %s", rec.Code, rec.Body.String())
	}
	rec = doPost("/api/expansion/stats/reset", map[string]any{
		"character_id":    charID,
		"idempotency_key": fmt.Sprintf("stat_reset_%s_4_withscroll", suffix),
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for 4th stat reset with scroll, got %d: %s", rec.Code, rec.Body.String())
	}

	// 7. Three free skill resets (1st, 2nd, 3rd) + 4th blocked without scroll + 4th succeeds with Skill Reset Scroll
	for i := 1; i <= 3; i++ {
		rec = doPost("/api/expansion/skills/reset", map[string]any{
			"character_id":    charID,
			"idempotency_key": fmt.Sprintf("skill_reset_%s_%d", suffix, i),
		})
		if rec.Code != http.StatusOK {
			t.Fatalf("free skill reset #%d failed: %d %s", i, rec.Code, rec.Body.String())
		}
		var out map[string]any
		_ = json.Unmarshal(rec.Body.Bytes(), &out)
		if int(out["unspent_skill_points"].(float64)) != 60 {
			t.Fatalf("expected exact 60 skill points for Lv20, got %v", out["unspent_skill_points"])
		}
	}
	rec = doPost("/api/expansion/skills/reset", map[string]any{
		"character_id":    charID,
		"idempotency_key": fmt.Sprintf("skill_reset_%s_4_noscroll", suffix),
	})
	if rec.Code != http.StatusPaymentRequired {
		t.Fatalf("expected 402 for 4th skill reset without scroll, got %d", rec.Code)
	}
	rec = doPost("/api/expansion/resets/acquire_scroll", map[string]any{
		"character_id": charID,
		"item_id":      ItemSkillResetScroll,
		"method":       "gameplay_gold",
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 acquiring skill scroll with gold, got %d: %s", rec.Code, rec.Body.String())
	}
	rec = doPost("/api/expansion/skills/reset", map[string]any{
		"character_id":    charID,
		"idempotency_key": fmt.Sprintf("skill_reset_%s_4_withscroll", suffix),
	})
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 for 4th skill reset with scroll, got %d: %s", rec.Code, rec.Body.String())
	}
}
