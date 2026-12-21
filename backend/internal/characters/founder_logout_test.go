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
	"chronicles-backend/backend/internal/inventory"
	"chronicles-backend/backend/internal/progression"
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
	if inv, ok := ordOut["inventory_items"].([]any); !ok || len(inv) == 0 {
		t.Fatalf("new ordinary player must receive server starter inventory, got %#v", ordOut["inventory_items"])
	}

	// Equip the starter sword on the server, then revoke the session and reconnect
	// with a fresh token. World entry must return the persisted equipment.
	equipReq := httptest.NewRequest(http.MethodPost, "/api/inventory?action=equip", bytes.NewReader([]byte(`{"character_id":`+fmt.Sprint(ordCharID)+`,"slot_index":3,"equip_slot":"main_hand"}`)))
	equipReq.Header.Set("Authorization", "Bearer "+ordTok)
	equipRec := httptest.NewRecorder()
	inventory.NewService(db).RegisterRoutes(mux)
	mux.ServeHTTP(equipRec, equipReq)
	if equipRec.Code != http.StatusOK {
		t.Fatalf("starter sword equip expected 200, got %d: %s", equipRec.Code, equipRec.Body.String())
	}
	progression.NewService(db).RegisterRoutes(mux)
	killReq := httptest.NewRequest(http.MethodPost, "/api/progression/monsters", bytes.NewReader([]byte(fmt.Sprintf(
		`{"character_id":%d,"monster_id":"void_titan","kill_nonce":"test_%s","damage_contributed":1}`,
		ordCharID, ordUser,
	))))
	killReq.Header.Set("Authorization", "Bearer "+ordTok)
	killRec := httptest.NewRecorder()
	mux.ServeHTTP(killRec, killReq)
	if killRec.Code != http.StatusOK {
		t.Fatalf("monster reward claim expected 200, got %d: %s", killRec.Code, killRec.Body.String())
	}
	var killOut map[string]any
	if err := json.Unmarshal(killRec.Body.Bytes(), &killOut); err != nil {
		t.Fatalf("decode monster reward response: %v", err)
	}
	if int(killOut["xp_awarded"].(float64)) <= 0 || int(killOut["gold_awarded"].(float64)) <= 0 {
		t.Fatalf("monster kill must award XP and gold: %#v", killOut)
	}
	dropFound := false
	for _, raw := range killOut["drops"].([]any) {
		if drop, ok := raw.(map[string]any); ok && drop["item_id"] == "mat_enhance_stone" {
			dropFound = true
		}
	}
	if !dropFound {
		t.Fatalf("boss kill must persist its guaranteed enhancement stone: %#v", killOut["drops"])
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
	ordTok2 := "tok_reconnect_" + ordUser
	_, err = db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, ordAcctID, auth.HashSessionToken(ordTok2))
	if err != nil {
		t.Fatalf("create reconnect session: %v", err)
	}
	reconnectReq := httptest.NewRequest(http.MethodPost, fmt.Sprintf("/api/characters/%d/enter", ordCharID), nil)
	reconnectReq.Header.Set("Authorization", "Bearer "+ordTok2)
	reconnectRec := httptest.NewRecorder()
	mux.ServeHTTP(reconnectRec, reconnectReq)
	if reconnectRec.Code != http.StatusOK {
		t.Fatalf("ordinary reconnect expected 200, got %d: %s", reconnectRec.Code, reconnectRec.Body.String())
	}
	var reconnectOut map[string]any
	_ = json.Unmarshal(reconnectRec.Body.Bytes(), &reconnectOut)
	eq, _ := reconnectOut["equipped_items"].(map[string]any)
	mainHand, _ := eq["main_hand"].(map[string]any)
	if mainHand["item_id"] != "wpn_iron_sword" {
		t.Fatalf("reconnected ordinary player lost equipped starter sword: %#v", eq)
	}
	defer db.Exec(`DELETE FROM sessions WHERE token_hash = $1`, auth.HashSessionToken(ordTok2))

	// 3. Verified ralphalmarez29 (account 17, char 43) idempotent enter_world (2x) returns 12/12 gear, Devil Wings, Pet, zero duplicates
	var gmAcctID int
	if err := db.QueryRow(`SELECT id FROM accounts WHERE normalized_username = 'ralphalmarez29'`).Scan(&gmAcctID); err == nil {
		gmTok := fmt.Sprintf("tok_gm_%d", time.Now().UnixNano())
		_, _ = db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, gmAcctID, auth.HashSessionToken(gmTok))
		defer db.Exec(`DELETE FROM sessions WHERE token_hash = $1`, auth.HashSessionToken(gmTok))

		// Character select repairs the verified founder package for old characters too.
		listReq := httptest.NewRequest(http.MethodGet, "/api/characters", nil)
		listReq.Header.Set("Authorization", "Bearer "+gmTok)
		listRec := httptest.NewRecorder()
		mux.ServeHTTP(listRec, listReq)
		if listRec.Code != http.StatusOK {
			t.Fatalf("GM character list expected 200, got %d: %s", listRec.Code, listRec.Body.String())
		}
		var oldGMCharID int
		if err := db.QueryRow(`SELECT id FROM characters WHERE account_id=$1 AND id<>43 AND deleted_at IS NULL ORDER BY id DESC LIMIT 1`, gmAcctID).Scan(&oldGMCharID); err == nil {
			var oldLoadoutCount int
			if err := db.QueryRow(`SELECT COUNT(*) FROM character_inventory WHERE character_id=$1 AND item_id IN ('wpn_astral_staff_legendary','arm_sovereign_chest_legendary','arm_sovereign_helm_legendary','acc_sovereign_ring_l_legendary','armor_golden_royal_boots','cosmetic_devil_wings')`, oldGMCharID).Scan(&oldLoadoutCount); err != nil || oldLoadoutCount != 6 {
				t.Fatalf("legacy GM character %d missing Legendary inventory items: count=%d err=%v", oldGMCharID, oldLoadoutCount, err)
			}
		}

		for pass := 0; pass < 2; pass++ {
			if pass == 1 {
				logoutReq := httptest.NewRequest(http.MethodPost, "/api/auth/logout", nil)
				logoutReq.Header.Set("Authorization", "Bearer "+gmTok)
				logoutRec := httptest.NewRecorder()
				mux.ServeHTTP(logoutRec, logoutReq)
				if logoutRec.Code != http.StatusOK {
					t.Fatalf("GM logout expected 200, got %d: %s", logoutRec.Code, logoutRec.Body.String())
				}
				gmTok = fmt.Sprintf("tok_gm_reconnect_%d", time.Now().UnixNano())
				if _, err := db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, NOW() + INTERVAL '1 hour')`, gmAcctID, auth.HashSessionToken(gmTok)); err != nil {
					t.Fatalf("create GM reconnect session: %v", err)
				}
				defer db.Exec(`DELETE FROM sessions WHERE token_hash = $1`, auth.HashSessionToken(gmTok))
			}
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
				t.Fatalf("expected 12 equipped Legendary slots for GMAurelia after reconnect pass %d, got %d", pass, len(eqMap))
			}
			for slot, raw := range eqMap {
				if item, ok := raw.(map[string]any); ok && int(item["enhancement_level"].(float64)) != 10 {
					t.Errorf("equipped GM slot %s is not +10: %#v", slot, item)
				}
			}
			var nonTenEquipped int
			if err := db.QueryRow(`SELECT COUNT(*) FROM character_equipment WHERE character_id=43 AND enhancement_level<>10`).Scan(&nonTenEquipped); err != nil || nonTenEquipped != 0 {
				t.Errorf("GM equipment enhancement column did not persist +10: count=%d err=%v", nonTenEquipped, err)
			}
			if w, _ := gOut["equipped_wings"].(string); w == "" {
				t.Fatal("expected equipped_wings for GMAurelia")
			}
			if pArr, _ := gOut["pets"].([]any); len(pArr) == 0 {
				t.Fatal("expected owned pets for GMAurelia")
			}
			invRows, _ := gOut["inventory_items"].([]any)
			invIDs := map[string]bool{}
			for _, raw := range invRows {
				if item, ok := raw.(map[string]any); ok {
					invIDs[fmt.Sprint(item["item_id"])] = true
				}
			}
			for _, itemID := range []string{"wpn_excalibur_legendary", "arm_sovereign_chest_legendary", "arm_sovereign_helm_legendary", "acc_sovereign_ring_l_legendary", "armor_golden_royal_boots", "cosmetic_devil_wings"} {
				if !invIDs[itemID] {
					t.Errorf("verified GM inventory missing %s after reconnect pass %d", itemID, pass)
				}
			}
		}
	}
}
