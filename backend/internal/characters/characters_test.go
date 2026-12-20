package characters

import (
	"bytes"
	"crypto/tls"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
	"time"

	"chronicles-backend/backend/internal/auth"
	_ "github.com/lib/pq"
)

func TestCharacterValidation(t *testing.T) {
	if _, _, err := ValidateCharacterName("ab"); err == nil {
		t.Fatal("expected short name error")
	}
	if _, _, err := ValidateCharacterName("Bad@Name!"); err == nil {
		t.Fatal("expected invalid char error")
	}
	name, norm, err := ValidateCharacterName("  Aether  Knight  ")
	if err != nil || name != "Aether Knight" || norm != "aether knight" {
		t.Fatalf("unexpected name result: %q %q %v", name, norm, err)
	}
	if !IsValidClass("warrior") || !IsValidClass("cleric") || IsValidClass("necromancer") {
		t.Fatal("class validation failed")
	}
	if _, err := ValidateAppearance("mage", &Appearance{ModelVariant: "knight", OutfitTint: "sapphire", WeaponStyle: "staff"}); err == nil {
		t.Fatal("expected invalid model_variant for mage")
	}
	if _, err := ValidateAppearance("warrior", &Appearance{ModelVariant: "knight", OutfitTint: "neon_pink", WeaponStyle: "sword_shield"}); err == nil {
		t.Fatal("expected invalid outfit_tint")
	}
}

func openTestDB(t *testing.T) *sql.DB {
	t.Helper()
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "host=127.0.0.1 dbname=chronicles_etheria sslmode=disable"
	}
	db, err := sql.Open("postgres", dsn)
	if err != nil {
		t.Skipf("postgres open failed: %v", err)
	}
	if err := db.Ping(); err != nil {
		db.Close()
		t.Skipf("postgres not reachable: %v", err)
	}
	t.Cleanup(func() { db.Close() })
	return db
}

func TestIntegrationCharactersCRUDAndOwnership(t *testing.T) {
	db := openTestDB(t)
	suffix := fmt.Sprintf("%d", time.Now().UnixNano()%100000000)
	u1 := "p5acct1_" + suffix
	u2 := "p5acct2_" + suffix
	pass := "EtheriaPass123!"

	t.Cleanup(func() {
		_, _ = db.Exec("DELETE FROM accounts WHERE normalized_username LIKE 'p5acct%'")
	})

	authSvc := auth.NewService(db)
	authSvc.RegisterLimiter = auth.NewRateLimiter(50, time.Hour)
	authSvc.LoginLimiter = auth.NewRateLimiter(50, time.Minute)
	charSvc := NewService(db)

	mux := http.NewServeMux()
	authSvc.RegisterRoutes(mux)
	charSvc.RegisterRoutes(mux)

	ts := httptest.NewTLSServer(mux)
	defer ts.Close()
	client := ts.Client()
	client.Transport = &http.Transport{
		TLSClientConfig: &tls.Config{RootCAs: ts.Client().Transport.(*http.Transport).TLSClientConfig.RootCAs},
	}

	doJSON := func(method, path, token string, body any) (*http.Response, map[string]any) {
		var buf bytes.Buffer
		if body != nil {
			_ = json.NewEncoder(&buf).Encode(body)
		}
		req, _ := http.NewRequest(method, ts.URL+path, &buf)
		req.Header.Set("Content-Type", "application/json")
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		resp, err := client.Do(req)
		if err != nil {
			t.Fatalf("%s %s failed: %v", method, path, err)
		}
		defer resp.Body.Close()
		var out map[string]any
		_ = json.NewDecoder(resp.Body).Decode(&out)
		return resp, out
	}

	registerAndLogin := func(uname string) string {
		r, _ := doJSON("POST", "/api/auth/register", "", map[string]string{
			"username": uname, "email": uname + "@etheria.test", "password": pass,
		})
		if r.StatusCode != http.StatusCreated {
			t.Fatalf("register %s failed: %d", uname, r.StatusCode)
		}
		r, out := doJSON("POST", "/api/auth/login", "", map[string]string{
			"identity": uname, "password": pass,
		})
		if r.StatusCode != http.StatusOK {
			t.Fatalf("login %s failed: %d", uname, r.StatusCode)
		}
		tok, _ := out["token"].(string)
		return tok
	}

	tok1 := registerAndLogin(u1)
	tok2 := registerAndLogin(u2)

	// 1. Unauthorized creation rejected
	resp, _ := doJSON("POST", "/api/characters", "", map[string]any{"name": "NoAuthHero", "class_id": "warrior"})
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 without token, got %d", resp.StatusCode)
	}

	// 2. Empty character list for fresh account
	resp, listOut := doJSON("GET", "/api/characters", tok1, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("list failed: %d", resp.StatusCode)
	}
	if chars, _ := listOut["characters"].([]any); len(chars) != 0 {
		t.Fatalf("expected 0 characters initially, got %d", len(chars))
	}

	// 3. Invalid class & invalid name rejected
	resp, _ = doJSON("POST", "/api/characters", tok1, map[string]any{"name": "ValidHero", "class_id": "paladin"})
	if resp.StatusCode != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid class, got %d", resp.StatusCode)
	}
	resp, _ = doJSON("POST", "/api/characters", tok1, map[string]any{"name": "X", "class_id": "warrior"})
	if resp.StatusCode != http.StatusBadRequest {
		t.Fatalf("expected 400 for short name, got %d", resp.StatusCode)
	}

	// 4. Valid creation
	charName := "Hero_" + suffix
	resp, createOut := doJSON("POST", "/api/characters", tok1, map[string]any{
		"name":           charName,
		"class_id":       "warrior",
		"current_region": "ph-mnl",
		"appearance": map[string]any{
			"model_variant": "knight",
			"show_headgear": true,
			"show_cape":     true,
			"outfit_tint":   "sapphire",
			"weapon_style":  "sword_shield",
		},
	})
	if resp.StatusCode != http.StatusCreated {
		t.Fatalf("create failed: %d %v", resp.StatusCode, createOut)
	}
	charObj := createOut["character"].(map[string]any)
	charID := int(charObj["id"].(float64))

	// 5. Duplicate character name (case-insensitive) rejected across accounts
	resp, _ = doJSON("POST", "/api/characters", tok2, map[string]any{
		"name": strings.ToUpper(charName), "class_id": "mage",
	})
	if resp.StatusCode != http.StatusConflict {
		t.Fatalf("expected 409 for duplicate character name, got %d", resp.StatusCode)
	}

	// 6. Account 2 cannot GET, ENTER, or DELETE Account 1's character
	resp, _ = doJSON("GET", fmt.Sprintf("/api/characters/%d", charID), tok2, nil)
	if resp.StatusCode != http.StatusNotFound {
		t.Fatalf("expected 404 for cross-account GET, got %d", resp.StatusCode)
	}
	resp, _ = doJSON("POST", fmt.Sprintf("/api/characters/%d/enter", charID), tok2, nil)
	if resp.StatusCode != http.StatusNotFound {
		t.Fatalf("expected 404 for cross-account enter, got %d", resp.StatusCode)
	}
	resp, _ = doJSON("DELETE", fmt.Sprintf("/api/characters/%d", charID), tok2, nil)
	if resp.StatusCode != http.StatusNotFound {
		t.Fatalf("expected 404 for cross-account DELETE, got %d", resp.StatusCode)
	}

	// 7. Account 1 can enter world (returns verified ownership + ticket_pending)
	resp, enterOut := doJSON("POST", fmt.Sprintf("/api/characters/%d/enter", charID), tok1, nil)
	if resp.StatusCode != http.StatusOK || enterOut["authorized"] != true {
		t.Fatalf("enter world failed: %d %v", resp.StatusCode, enterOut)
	}

	// 8. Account 1 deletes its character; subsequent GET returns 404
	resp, _ = doJSON("DELETE", fmt.Sprintf("/api/characters/%d", charID), tok1, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("delete failed: %d", resp.StatusCode)
	}
	resp, _ = doJSON("GET", fmt.Sprintf("/api/characters/%d", charID), tok1, nil)
	if resp.StatusCode != http.StatusNotFound {
		t.Fatalf("expected 404 after delete, got %d", resp.StatusCode)
	}

	// 9. Expired session cannot enter world
	_, _ = db.Exec("UPDATE sessions SET expires_at = NOW() - INTERVAL '1 hour' WHERE token_hash = $1", auth.HashSessionToken(tok1))
	resp, _ = doJSON("POST", fmt.Sprintf("/api/characters/%d/enter", charID), tok1, nil)
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 for expired session, got %d", resp.StatusCode)
	}
}
