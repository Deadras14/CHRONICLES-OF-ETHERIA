package boutique

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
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
		t.Skip("PostgreSQL unavailable for boutique integration test")
	}
	return db
}

func TestBoutiqueEconomySecurityAndWebhooks(t *testing.T) {
	db := openTestDB(t)
	defer db.Close()

	// Create ephemeral test account
	var acctID int
	err := db.QueryRow(`
		INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role)
		VALUES ('btq_test_user', 'btq_test_user', 'btq@example.com', 'btq@example.com', 'hash', 'player')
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

	// 1. Unauthorized admin check
	reqAdm := httptest.NewRequest(http.MethodGet, "/api/boutique/admin/analytics", nil)
	reqAdm.Header.Set("Authorization", "Bearer "+rawTok)
	recAdm := httptest.NewRecorder()
	mux.ServeHTTP(recAdm, reqAdm)
	if recAdm.Code != http.StatusForbidden {
		t.Fatalf("expected 403 for non-admin, got %d", recAdm.Code)
	}

	// 2. Create PHP gem package order
	ordBody, _ := json.Marshal(map[string]any{"package_id": "pkg_heroic"})
	reqOrd := httptest.NewRequest(http.MethodPost, "/api/boutique/order", bytes.NewReader(ordBody))
	reqOrd.Header.Set("Authorization", "Bearer "+rawTok)
	recOrd := httptest.NewRecorder()
	mux.ServeHTTP(recOrd, reqOrd)
	if recOrd.Code != http.StatusOK {
		t.Fatalf("order create failed: %d %s", recOrd.Code, recOrd.Body.String())
	}
	var ordResp map[string]any
	_ = json.Unmarshal(recOrd.Body.Bytes(), &ordResp)
	orderID := ordResp["order_id"].(string)

	// 3. Reject invalid webhook signature
	// Webhook event IDs are globally unique and persist across runs (events are not cascaded
	// with the account), so derive a per-run ID from the freshly created order to keep this
	// integration test idempotent against a persistent database.
	eventID := "ev_" + orderID
	defer db.Exec(`DELETE FROM payment_webhook_events WHERE event_id = $1`, eventID)
	whPayload, _ := json.Marshal(map[string]any{"event_id": eventID, "order_id": orderID, "status": "verified", "provider_tx_id": "ptx_" + orderID})
	reqBadSig := httptest.NewRequest(http.MethodPost, "/api/boutique/webhook", bytes.NewReader(whPayload))
	reqBadSig.Header.Set("X-Boutique-Signature", "bad_sig")
	recBadSig := httptest.NewRecorder()
	mux.ServeHTTP(recBadSig, reqBadSig)
	if recBadSig.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 on invalid webhook signature, got %d", recBadSig.Code)
	}

	// 4. Process valid webhook & verify replay protection
	sig := ComputeWebhookSignature(whPayload, webhookSecret())
	reqGood := httptest.NewRequest(http.MethodPost, "/api/boutique/webhook", bytes.NewReader(whPayload))
	reqGood.Header.Set("X-Boutique-Signature", sig)
	recGood := httptest.NewRecorder()
	mux.ServeHTTP(recGood, reqGood)
	if recGood.Code != http.StatusOK {
		t.Fatalf("expected 200 on valid webhook, got %d %s", recGood.Code, recGood.Body.String())
	}
	reqReplay := httptest.NewRequest(http.MethodPost, "/api/boutique/webhook", bytes.NewReader(whPayload))
	reqReplay.Header.Set("X-Boutique-Signature", sig)
	recReplay := httptest.NewRecorder()
	mux.ServeHTTP(recReplay, reqReplay)
	if !bytes.Contains(recReplay.Body.Bytes(), []byte(`"duplicate":true`)) {
		t.Fatalf("expected duplicate:true on replayed webhook, got %s", recReplay.Body.String())
	}

	// 5. Purchase cosmetic & block duplicate purchase
	purBody, _ := json.Marshal(map[string]any{"product_id": "cos_outfit_starlight", "idempotency_key": "idem_1"})
	reqPur := httptest.NewRequest(http.MethodPost, "/api/boutique/purchase", bytes.NewReader(purBody))
	reqPur.Header.Set("Authorization", "Bearer "+rawTok)
	recPur := httptest.NewRecorder()
	mux.ServeHTTP(recPur, reqPur)
	if recPur.Code != http.StatusOK {
		t.Fatalf("expected 200 on cosmetic purchase, got %d %s", recPur.Code, recPur.Body.String())
	}
	reqDupPur := httptest.NewRequest(http.MethodPost, "/api/boutique/purchase", bytes.NewReader(purBody))
	reqDupPur.Header.Set("Authorization", "Bearer "+rawTok)
	recDupPur := httptest.NewRecorder()
	mux.ServeHTTP(recDupPur, reqDupPur)
	if recDupPur.Code != http.StatusConflict {
		t.Fatalf("expected 409 on already-owned purchase, got %d", recDupPur.Code)
	}

	// 6. Negative balance prevention
	purExpensive, _ := json.Marshal(map[string]any{"product_id": "cos_mount_frost_steed", "idempotency_key": "idem_2"})
	reqExp := httptest.NewRequest(http.MethodPost, "/api/boutique/purchase", bytes.NewReader(purExpensive))
	reqExp.Header.Set("Authorization", "Bearer "+rawTok)
	recExp := httptest.NewRecorder()
	mux.ServeHTTP(recExp, reqExp)
	if recExp.Code != http.StatusPaymentRequired {
		t.Fatalf("expected 402 on insufficient gems, got %d", recExp.Code)
	}
}
