package characters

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

func TestFounderPackageIdempotencyOrdinaryVsRalphalmarez29AndLogoutRevocation(t *testing.T) {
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

	authSvc := auth.NewService(db)
	charSvc := NewService(db)
	mux := http.NewServeMux()
	authSvc.RegisterRoutes(mux)
	charSvc.RegisterRoutes(mux)

	// 1. Ordinary player account must NEVER receive founder package / Legendary gear / Devil Wings / GM pet
	ordUser := fmt.Sprintf("ord_%d", time.Now().UnixNano())
	var ordAcctID int
	err = db.QueryRow(
		`INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role)
		 VALUES ($1, $1, $2, $2, 'test_hash', 'player') RETURNING id`,
		ordUser, ordUser+"@etheria.test",
	).Scan(&ordAcctID)
	if err != nil {
		t.Fatalf("create ordinary account: %v", err)
	}
	defer db.Exec(`DELETE FROM accounts WHERE id = $1`, ordAcctID)

	ordTok := "tok_" + ordUser
	_, _ = db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, ordAcctID, auth.HashSessionToken(ordTok))

	var ordCharID int
	err = db.QueryRow(
		`INSERT INTO characters (account_id, slot_index, name, normalized_name, class_id, level)
		 VALUES ($1, 1, $2, $2, 'warrior', 1) RETURNING id`,
		ordAcctID, "Ord"+ordUser[len(ordUser)-6:],
	).Scan(&ordCharID)
	if err != nil {
		t.Fatalf("create ordinary char: %v", err)
	}

	req := httptest.NewRequest(http.MethodPost, fmt.Sprintf("/api/characters/%d/enter", ordCharID), nil)
	req.Header.Set("Authorization", "Bearer "+ordTok)
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("ordinary enter_world expected 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var ordOut map[string]any
	_ = json.Unmarshal(rec.Body.Bytes(), &ordOut)
	if eqMap, ok := ordOut["equipped_items"].(map[string]any); ok && len(eqMap) > 0 {
		t.Fatalf("ordinary player must not receive automatic Legendary equipment, got %d items", len(eqMap))
	}
	if w, _ := ordOut["equipped_wings"].(string); w != "" {
		t.Fatalf("ordinary player must not receive Devil Wings, got %q", w)
	}
	if pArr, ok := ordOut["pets"].([]any); ok && len(pArr) > 0 {
		t.Fatalf("ordinary player must not receive automatic Legendary pets, got %d", len(pArr))
	}

	// 2. Logout revokes session & old token is rejected (401)
	logoutReq := httptest.NewRequest(http.MethodPost, "/api/auth/logout", bytes.NewReader(nil))
	logoutReq.Header.Set("Authorization", "Bearer "+ordTok)
	logoutRec := httptest.NewRecorder()
	mux.ServeHTTP(logoutRec, logoutReq)
	if logoutRec.Code != http.StatusOK {
		t.Fatalf("logout expected 200, got %d: %s", logoutRec.Code, logoutRec.Body.String())
	}
	meReq := httptest.NewRequest(http.MethodGet, "/api/auth/me", nil)
	meReq.Header.Set("Authorization", "Bearer "+ordTok)
	meRec := httptest.NewRecorder()
	mux.ServeHTTP(meRec, meReq)
	if meRec.Code != http.StatusUnauthorized {
		t.Fatalf("revoked token expected 401 on /api/auth/me, got %d", meRec.Code)
	}

	// 3. Verified ralphalmarez29 (account 17, char 43) idempotent enter_world (2x) returns 12/12 gear, Devil Wings, Pet, zero duplicates
	var gmAcctID int
	if err := db.QueryRow(`SELECT id FROM accounts WHERE normalized_username = 'ralphalmarez29'`).Scan(&gmAcctID); err == nil {
		gmTok := fmt.Sprintf("tok_gm_%d", time.Now().UnixNano())
		_, _ = db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, gmAcctID, auth.HashSessionToken(gmTok))
		defer db.Exec(`DELETE FROM sessions WHERE token_hash = $1`, auth.HashSessionToken(gmTok))

		for pass := 0; pass < 2; pass++ {
			gReq := httptest.NewRequest(http.MethodPost, "/api/characters/43/enter", nil)
			gReq.Header.Set("Authorization", "Bearer "+gmTok)
			gRec := httptest.NewRecorder()
			mux.ServeHTTP(gRec, gReq)
			if gRec.Code != http.StatusOK {
				t.Fatalf("GM enter_world pass %d expected 200, got %d: %s", pass, gRec.Code, gRec.Body.String())
			}
			var gOut map[string]any
			_ = json.Unmarshal(gRec.Body.Bytes(), &gOut)
			eqMap, _ := gOut["equipped_items"].(map[string]any)
			if len(eqMap) != 12 {
				t.Fatalf("expected 12 equipped Legendary slots for GMAurelia, got %d", len(eqMap))
			}
			if w, _ := gOut["equipped_wings"].(string); w == "" {
				t.Fatal("expected equipped_wings for GMAurelia")
			}
			if pArr, _ := gOut["pets"].([]any); len(pArr) == 0 {
				t.Fatal("expected owned pets for GMAurelia")
			}
		}
	}
}
