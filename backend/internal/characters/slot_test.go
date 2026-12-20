package characters

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"

	"chronicles-backend/backend/internal/auth"
)

func TestCharacterSlotAllocationAlternatingAndFull(t *testing.T) {
	db := openTestDB(t)
	if db == nil {
		return
	}
	defer db.Close()

	authSvc := auth.NewService(db)
	charSvc := NewService(db)
	mux := http.NewServeMux()
	authSvc.RegisterRoutes(mux)
	charSvc.RegisterRoutes(mux)

	email := "slot_tester_p47@example.com"
	username := "slot_tester_p47"
	_, _ = db.Exec(`DELETE FROM accounts WHERE email = $1 OR username = $2`, email, username)
	defer db.Exec(`DELETE FROM accounts WHERE email = $1`, email)

	// Register & login
	regBody, _ := json.Marshal(map[string]string{
		"username": username, "email": email, "password": "StrongPassword123!",
	})
	rr := httptest.NewRecorder()
	mux.ServeHTTP(rr, httptest.NewRequest(http.MethodPost, "/api/auth/register", bytes.NewReader(regBody)))
	if rr.Code != http.StatusCreated && rr.Code != http.StatusOK {
		t.Fatalf("register failed: %d %s", rr.Code, rr.Body.String())
	}
	loginBody, _ := json.Marshal(map[string]string{
		"identity": username, "password": "StrongPassword123!",
	})
	lr := httptest.NewRecorder()
	mux.ServeHTTP(lr, httptest.NewRequest(http.MethodPost, "/api/auth/login", bytes.NewReader(loginBody)))
	if lr.Code != http.StatusOK {
		t.Fatalf("login failed: %d %s", lr.Code, lr.Body.String())
	}
	var regResp struct {
		Token string `json:"token"`
	}
	_ = json.Unmarshal(lr.Body.Bytes(), &regResp)
	token := regResp.Token

	createChar := func(name, cls, gender string, slot int) (int, int) {
		body, _ := json.Marshal(map[string]any{
			"slot_index": slot,
			"name":       name,
			"class_id":   cls,
			"appearance": map[string]any{"appearance_type": gender},
		})
		req := httptest.NewRequest(http.MethodPost, "/api/characters", bytes.NewReader(body))
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		mux.ServeHTTP(rec, req)
		var out struct {
			Character CharacterRecord `json:"character"`
		}
		_ = json.Unmarshal(rec.Body.Bytes(), &out)
		return rec.Code, out.Character.SlotIndex
	}

	// 1. Empty account -> Slot 1
	code, s1 := createChar("SlotHeroOne", "warrior", "male", 0)
	if code != http.StatusCreated || s1 != 1 {
		t.Fatalf("expected Slot 1 created, got code=%d slot=%d", code, s1)
	}
	// 2. Explicitly create in Slot 3 (leaving Slot 2 empty -> alternating!)
	code, s3 := createChar("SlotHeroThree", "mage", "female", 3)
	if code != http.StatusCreated || s3 != 3 {
		t.Fatalf("expected Slot 3 created, got code=%d slot=%d", code, s3)
	}
	// 3. Auto-create without slot -> MUST pick Slot 2 (first empty slot), NOT overwrite Slot 1 or 3!
	code, s2 := createChar("SlotHeroTwo", "archer", "female", 0)
	if code != http.StatusCreated || s2 != 2 {
		t.Fatalf("expected auto-fill into first empty Slot 2, got code=%d slot=%d", code, s2)
	}
	// 4. Attempt to overwrite occupied Slot 1 -> MUST reject with 409 Conflict!
	code, _ = createChar("OverwriteAttempt", "thief", "male", 1)
	if code != http.StatusConflict {
		t.Fatalf("expected 409 Conflict when targeting occupied Slot 1, got %d", code)
	}
	// 5. Fill remaining slots 4, 5, 6 -> 7th creation MUST fail with 409 Conflict
	for i := 4; i <= 6; i++ {
		c, si := createChar("SlotFill"+string(rune('A'+i)), "cleric", "female", 0)
		if c != http.StatusCreated || si != i {
			t.Fatalf("expected Slot %d created, got code=%d slot=%d", i, c, si)
		}
	}
	code, _ = createChar("SeventhHero", "warrior", "male", 0)
	if code != http.StatusConflict {
		t.Fatalf("expected 409 Conflict when all 6 slots occupied, got %d", code)
	}

	// 6. Delete Slot 2 character -> verify Slot 2 is freed & reused on next create while Slot 1 & 3 remain intact
	var slot2ID int
	if err := db.QueryRow(`SELECT id FROM characters WHERE account_id = (SELECT id FROM accounts WHERE email = $1) AND slot_index = 2 AND deleted_at IS NULL`, email).Scan(&slot2ID); err != nil {
		t.Fatalf("failed to find Slot 2 character: %v", err)
	}
	delReq := httptest.NewRequest(http.MethodDelete, fmt.Sprintf("/api/characters/%d", slot2ID), nil)
	delReq.Header.Set("Authorization", "Bearer "+token)
	delRec := httptest.NewRecorder()
	mux.ServeHTTP(delRec, delReq)
	if delRec.Code != http.StatusOK {
		t.Fatalf("delete Slot 2 failed: %d %s", delRec.Code, delRec.Body.String())
	}

	// 7. Simultaneous race for freed Slot 2: exactly ONE must succeed (201) and the other MUST fail (409)!
	var wg sync.WaitGroup
	codes := make([]int, 2)
	for g := 0; g < 2; g++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			c, _ := createChar(fmt.Sprintf("RaceHero%d", idx), "thief", "female", 2)
			codes[idx] = c
		}(g)
	}
	wg.Wait()
	if !((codes[0] == http.StatusCreated && codes[1] == http.StatusConflict) || (codes[1] == http.StatusCreated && codes[0] == http.StatusConflict)) {
		t.Fatalf("expected exactly one 201 and one 409 on simultaneous slot-2 race, got %v", codes)
	}
}
