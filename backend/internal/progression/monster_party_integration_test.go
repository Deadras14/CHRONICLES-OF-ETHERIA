package progression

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

func TestMonsterKillSplitsRewardAcrossOnlineSameRegionParty(t *testing.T) {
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

	var serverID string
	if err := db.QueryRow(`SELECT server_id FROM game_servers ORDER BY server_id LIMIT 1`).Scan(&serverID); err != nil {
		t.Skipf("no game server seed: %v", err)
	}
	prefix := fmt.Sprintf("party_reward_%d", time.Now().UnixNano())
	type testAccount struct {
		id     int
		charID int
		token  string
	}
	accounts := make([]testAccount, 0, 3)
	for i := 0; i < 3; i++ {
		username := fmt.Sprintf("%s_%d", prefix, i)
		var accountID, characterID int
		if err := db.QueryRow(`
			INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role)
			VALUES ($1,$1,$2,$2,'test_hash','player') RETURNING id
		`, username, username+"@etheria.test").Scan(&accountID); err != nil {
			t.Fatalf("insert account: %v", err)
		}
		defer db.Exec(`DELETE FROM accounts WHERE id=$1`, accountID)
		characterName := fmt.Sprintf("Pty%d%d", i, time.Now().Nanosecond()%100000)
		region := "party_reward_region"
		if i == 2 {
			region = "other_region"
		}
		if err := db.QueryRow(`
			INSERT INTO characters (account_id, slot_index, name, normalized_name, class_id, current_region, assigned_server_id)
			VALUES ($1,1,$2::varchar,LOWER($2::varchar),'warrior',$3,$4) RETURNING id
		`, accountID, characterName, region, serverID).Scan(&characterID); err != nil {
			t.Fatalf("insert character: %v", err)
		}
		token := fmt.Sprintf("party_reward_token_%s_%d", prefix, i)
		if _, err := db.Exec(`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1,$2,NOW()+INTERVAL '1 hour')`, accountID, auth.HashSessionToken(token)); err != nil {
			t.Fatalf("insert session: %v", err)
		}
		if _, err := db.Exec(`INSERT INTO server_active_sessions (server_id, account_id, character_id, expires_at) VALUES ($1,$2,$3,NOW()+INTERVAL '20 minutes')`, serverID, accountID, characterID); err != nil {
			t.Fatalf("insert active session: %v", err)
		}
		accounts = append(accounts, testAccount{id: accountID, charID: characterID, token: token})
	}

	partyID := "party_reward_" + prefix
	if _, err := db.Exec(`INSERT INTO parties (party_id, leader_character_id, max_size) VALUES ($1,$2,5)`, partyID, accounts[0].charID); err != nil {
		t.Fatalf("insert party: %v", err)
	}
	for _, account := range accounts {
		if _, err := db.Exec(`INSERT INTO party_members (party_id, character_id) VALUES ($1,$2)`, partyID, account.charID); err != nil {
			t.Fatalf("insert party member: %v", err)
		}
	}

	service := NewService(db)
	mux := http.NewServeMux()
	service.RegisterRoutes(mux)
	body, _ := json.Marshal(map[string]any{
		"character_id":       accounts[0].charID,
		"monster_id":         "tiny_slime",
		"kill_nonce":         "party_reward_nonce_" + prefix,
		"damage_contributed": 80,
	})
	req := httptest.NewRequest(http.MethodPost, "/api/progression/monsters", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+accounts[0].token)
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("kill claim returned %d: %s", rec.Code, rec.Body.String())
	}
	var response struct {
		PartySize int `json:"party_size"`
		Rewards   []struct {
			CharacterID int   `json:"character_id"`
			XPAwarded   int64 `json:"xp_awarded"`
			GoldAwarded int64 `json:"gold_awarded"`
		} `json:"rewards"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &response); err != nil {
		t.Fatalf("decode reward response: %v", err)
	}
	if response.PartySize != 2 || len(response.Rewards) != 2 {
		t.Fatalf("expected two eligible party rewards, got party_size=%d rewards=%v", response.PartySize, response.Rewards)
	}
	baseXP, baseGold := ComputeMonsterRewards(MonsterCatalog["tiny_slime"])
	var totalXP, totalGold int64
	for index, reward := range response.Rewards {
		if reward.CharacterID != accounts[index].charID {
			t.Fatalf("reward %d was for character %d, expected %d", index, reward.CharacterID, accounts[index].charID)
		}
		totalXP += reward.XPAwarded
		totalGold += reward.GoldAwarded
		var dbXP, dbGold int64
		if err := db.QueryRow(`SELECT experience,gold FROM characters WHERE id=$1`, reward.CharacterID).Scan(&dbXP, &dbGold); err != nil {
			t.Fatalf("read party member progression: %v", err)
		}
		if dbXP != reward.XPAwarded || dbGold != reward.GoldAwarded {
			t.Fatalf("character %d progression mismatch: DB=%d/%d response=%d/%d", reward.CharacterID, dbXP, dbGold, reward.XPAwarded, reward.GoldAwarded)
		}
	}
	if totalXP != baseXP || totalGold != baseGold {
		t.Fatalf("party split changed reward total: got %d/%d want %d/%d", totalXP, totalGold, baseXP, baseGold)
	}
}
