package liveops

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"sync"
	"testing"

	"chronicles-backend/backend/internal/auth"
	_ "github.com/lib/pq"
)

func openTestDB(t *testing.T) *sql.DB {
	t.Helper()
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "host=localhost dbname=chronicles_etheria sslmode=disable"
	}
	db, err := sql.Open("postgres", dsn)
	if err != nil || db.Ping() != nil {
		t.Skip("PostgreSQL unavailable for liveops integration test")
	}
	return db
}

func TestAntiCheatAndVersionGuard(t *testing.T) {
	ac := NewAntiCheatEngine()
	// Normal movement within latency grace
	okMove := ac.ValidateMovementDelta(10, 3.0, 0.0, 2.0, 0.5)
	if !okMove.Allowed || okMove.Suspicion != 0 {
		t.Fatalf("expected normal movement allowed, got %+v", okMove)
	}
	// Impossible teleportation
	badMove := ac.ValidateMovementDelta(10, 250.0, 0.0, 0.0, 0.1)
	if badMove.Allowed || badMove.Suspicion <= 0 {
		t.Fatalf("expected impossible teleport flagged, got %+v", badMove)
	}
	if ac.GraduatedAction(badMove.Suspicion) != "log_only" {
		t.Fatalf("single event should never auto-ban, got %s", ac.GraduatedAction(badMove.Suspicion))
	}
}

func TestLiveOpsEndpointsAndLoad(t *testing.T) {
	db := openTestDB(t)
	defer db.Close()

	var acctID int
	err := db.QueryRow(`
		INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role)
		VALUES ('liveops_test', 'liveops_test', 'liveops@example.com', 'liveops@example.com', 'hash', 'player')
		ON CONFLICT (normalized_username) DO UPDATE SET role = 'player'
		RETURNING id
	`).Scan(&acctID)
	if err != nil {
		t.Fatalf("insert test account: %v", err)
	}
	defer db.Exec(`DELETE FROM accounts WHERE id = $1`, acctID)

	rawTok, _ := auth.GenerateSessionToken()
	_, _ = db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, acctID, auth.HashSessionToken(rawTok))

	svc := NewService(db)
	mux := http.NewServeMux()
	svc.RegisterRoutes(mux)

	// 1. Healthz
	recH := httptest.NewRecorder()
	mux.ServeHTTP(recH, httptest.NewRequest(http.MethodGet, "/api/liveops/healthz", nil))
	if recH.Code != http.StatusOK {
		t.Fatalf("healthz failed: %d", recH.Code)
	}

	// 2. Version compatibility
	recV := httptest.NewRecorder()
	mux.ServeHTTP(recV, httptest.NewRequest(http.MethodGet, "/api/liveops/version?client_version=0.1.0", nil))
	if !bytes.Contains(recV.Body.Bytes(), []byte(`"compatible":false`)) {
		t.Fatalf("expected incompatible version for 0.1.0, got %s", recV.Body.String())
	}

	// 3. Unauthorized admin check
	reqAdm := httptest.NewRequest(http.MethodGet, "/api/liveops/admin/status", nil)
	reqAdm.Header.Set("Authorization", "Bearer "+rawTok)
	recAdm := httptest.NewRecorder()
	mux.ServeHTTP(recAdm, reqAdm)
	if recAdm.Code != http.StatusForbidden {
		t.Fatalf("expected 403 for non-admin, got %d", recAdm.Code)
	}

	// 4. Player report submission
	repBody, _ := json.Marshal(map[string]any{"target_character_id": 99, "category": "cheating", "description": "Speed anomaly near bridge"})
	reqRep := httptest.NewRequest(http.MethodPost, "/api/liveops/report", bytes.NewReader(repBody))
	reqRep.Header.Set("Authorization", "Bearer "+rawTok)
	recRep := httptest.NewRecorder()
	mux.ServeHTTP(recRep, reqRep)
	if recRep.Code != http.StatusOK {
		t.Fatalf("expected 200 on player report, got %d %s", recRep.Code, recRep.Body.String())
	}

	// 5. Concurrent Load Test (100 concurrent /healthz + /api/liveops/regions requests)
	srv := httptest.NewServer(mux)
	defer srv.Close()
	var wg sync.WaitGroup
	var mu sync.Mutex
	errorsCount := 0
	totalReqs := 100
	for i := 0; i < totalReqs; i++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			url := srv.URL + "/api/liveops/healthz"
			if idx%2 == 1 {
				url = srv.URL + "/api/liveops/regions"
			}
			resp, rerr := http.Get(url)
			if rerr != nil || resp.StatusCode != http.StatusOK {
				mu.Lock()
				errorsCount++
				mu.Unlock()
			}
			if resp != nil {
				resp.Body.Close()
			}
		}(i)
	}
	wg.Wait()
	if errorsCount > 0 {
		t.Fatalf("load test had %d/%d failed requests", errorsCount, totalReqs)
	}
}
