package inventory

import (
	"bytes"
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"

	"chronicles-backend/backend/internal/auth"
)

func TestClientCatalogParityAndEquipSlots(t *testing.T) {
	for _, d := range clientParityItems {
		if _, ok := ItemCatalog[d.ID]; !ok {
			t.Fatalf("client item %s missing from server catalog", d.ID)
		}
	}
	for _, slot := range []string{"main_hand", "off_hand", "head", "chest", "legs", "hands", "feet", "belt", "cape", "necklace", "ring_1", "ring_2"} {
		if !ValidEquipSlots[slot] {
			t.Fatalf("equip slot %s not accepted by server", slot)
		}
	}
	for id, def := range ItemCatalog {
		if def.EquipSlot != "" && !ValidEquipSlots[def.EquipSlot] {
			t.Fatalf("item %s has unsupported equip slot %s", id, def.EquipSlot)
		}
	}
}

func TestGrantItemRequiresServerVerifiedGMRole(t *testing.T) {
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "host=localhost dbname=chronicles_etheria sslmode=disable"
	}
	db, err := sql.Open("postgres", dsn)
	if err != nil || db.Ping() != nil {
		t.Skip("PostgreSQL unavailable")
	}
	defer db.Close()

	var acct int
	if err := db.QueryRow(`INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role)
		VALUES ('inv_grant_test', 'inv_grant_test', 'ig@example.com', 'ig@example.com', 'hash', 'player')
		ON CONFLICT (normalized_username) DO UPDATE SET role = 'player' RETURNING id`).Scan(&acct); err != nil {
		t.Fatalf("account: %v", err)
	}
	defer db.Exec(`DELETE FROM accounts WHERE id = $1`, acct)
	var charID int
	if err := db.QueryRow(`INSERT INTO characters (account_id, slot_index, name, normalized_name, class_id)
		VALUES ($1, 1, 'IGTestWar', 'igtestwar', 'warrior') RETURNING id`, acct).Scan(&charID); err != nil {
		t.Fatalf("character: %v", err)
	}
	tok, _ := auth.GenerateSessionToken()
	_, _ = db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, acct, auth.HashSessionToken(tok))

	mux := http.NewServeMux()
	NewService(db).RegisterRoutes(mux)
	grant := func() int {
		b, _ := json.Marshal(map[string]any{"character_id": charID, "item_id": "wpn_excalibur_legendary", "quantity": 1})
		req := httptest.NewRequest(http.MethodPost, "/api/inventory?action=grant", bytes.NewReader(b))
		req.Header.Set("Authorization", "Bearer "+tok)
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)
		return rec.Code
	}
	if code := grant(); code != http.StatusForbidden {
		t.Fatalf("player self-grant must be 403, got %d", code)
	}
	var n int
	_ = db.QueryRow(`SELECT COUNT(*) FROM character_inventory WHERE character_id = $1`, charID).Scan(&n)
	if n != 0 {
		t.Fatalf("player self-grant created %d inventory rows", n)
	}
	_, _ = db.Exec(`UPDATE accounts SET role = 'game_master' WHERE id = $1`, acct)
	if code := grant(); code != http.StatusOK {
		t.Fatalf("GM grant must succeed, got %d", code)
	}
}
