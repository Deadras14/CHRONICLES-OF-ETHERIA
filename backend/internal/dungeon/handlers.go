package dungeon

import (
	"context"
	"crypto/rand"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/dungeon", s.routeHandler)
}

func (s *Service) routeHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	if r.Method == http.MethodGet {
		instID := strings.TrimSpace(r.URL.Query().Get("instance_id"))
		if instID == "" {
			writeJSONError(w, http.StatusBadRequest, "instance_id is required")
			return
		}
		s.getInstance(w, r, ident.AccountID, instID)
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int    `json:"character_id"`
		DungeonID   string `json:"dungeon_id"`
		InstanceID  string `json:"instance_id"`
		Stage       int    `json:"stage"`
		BossKilled  bool   `json:"boss_killed"`
		ClaimKey    string `json:"claim_key"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON payload")
		return
	}
	if body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "character_id is required")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "create":
		s.createInstance(w, r, ident.AccountID, body.CharacterID, body.DungeonID)
	case "progress":
		s.advanceStage(w, r, ident.AccountID, body.CharacterID, body.InstanceID, body.Stage, body.BossKilled)
	case "claim_reward":
		s.claimReward(w, r, ident.AccountID, body.CharacterID, body.InstanceID, body.ClaimKey)
	case "exit":
		s.exitInstance(w, r, ident.AccountID, body.CharacterID, body.InstanceID)
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown dungeon action")
	}
}

func (s *Service) createInstance(w http.ResponseWriter, r *http.Request, accountID, charID int, dungeonID string) {
	ddef, ok := Dungeons[dungeonID]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "unknown dungeon")
		return
	}
	lv, err := s.verifyCharOwner(r.Context(), accountID, charID)
	if err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}
	if lv < ddef.MinLevel {
		writeJSONError(w, http.StatusBadRequest, "character level too low")
		return
	}

	instID := "inst_" + newID()
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	if _, err := tx.ExecContext(r.Context(), `
		INSERT INTO dungeon_instances (instance_id, dungeon_id, owner_character_id, state, current_stage, boss_defeated)
		VALUES ($1, $2, $3, 'active', 0, FALSE)
	`, instID, ddef.DungeonID, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to create instance")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `
		INSERT INTO dungeon_instance_members (instance_id, character_id) VALUES ($1, $2)
	`, instID, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to add member")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id": instID,
		"dungeon":     ddef,
		"stage":       0,
		"state":       "active",
	})
}

func (s *Service) getInstance(w http.ResponseWriter, r *http.Request, accountID int, instID string) {
	var dungeonID, state string
	var stage int
	var bossDead bool
	err := s.DB.QueryRowContext(r.Context(), `
		SELECT di.dungeon_id, di.state, di.current_stage, di.boss_defeated
		FROM dungeon_instances di
		JOIN dungeon_instance_members dm ON dm.instance_id = di.instance_id
		JOIN characters c ON c.id = dm.character_id
		WHERE di.instance_id = $1 AND c.account_id = $2
		LIMIT 1
	`, instID, accountID).Scan(&dungeonID, &state, &stage, &bossDead)
	if err != nil {
		writeJSONError(w, http.StatusForbidden, "instance access denied")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id":   instID,
		"dungeon_id":    dungeonID,
		"state":         state,
		"current_stage": stage,
		"boss_defeated": bossDead,
	})
}

func (s *Service) advanceStage(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string, nextStage int, bossKilled bool) {
	if _, err := s.verifyCharOwner(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var isMember bool
	if err := tx.QueryRowContext(r.Context(), `
		SELECT EXISTS(SELECT 1 FROM dungeon_instance_members WHERE instance_id = $1 AND character_id = $2)
	`, instID, charID).Scan(&isMember); err != nil || !isMember {
		writeJSONError(w, http.StatusForbidden, "not a member of this instance")
		return
	}

	var curStage int
	var curBoss bool
	if err := tx.QueryRowContext(r.Context(), `
		SELECT current_stage, boss_defeated FROM dungeon_instances WHERE instance_id = $1 FOR UPDATE
	`, instID).Scan(&curStage, &curBoss); err != nil {
		writeJSONError(w, http.StatusNotFound, "instance not found")
		return
	}
	if nextStage > curStage+1 {
		writeJSONError(w, http.StatusBadRequest, "cannot skip dungeon encounter stages")
		return
	}
	newStage := curStage
	if nextStage > curStage {
		newStage = nextStage
	}
	newBoss := curBoss || bossKilled
	newState := "active"
	if newBoss {
		newState = "completed"
	}

	if _, err := tx.ExecContext(r.Context(), `
		UPDATE dungeon_instances
		SET current_stage = $1, boss_defeated = $2, state = $3,
		    completed_at = CASE WHEN $2 THEN COALESCE(completed_at, NOW()) ELSE completed_at END
		WHERE instance_id = $4
	`, newStage, newBoss, newState, instID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update stage")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "current_stage": newStage, "boss_defeated": newBoss, "state": newState})
}

func (s *Service) claimReward(w http.ResponseWriter, r *http.Request, accountID, charID int, instID, claimKey string) {
	items, ok := ValidClaimRewards[claimKey]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "invalid reward claim key")
		return
	}
	if _, err := s.verifyCharOwner(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var bossDead bool
	if err := tx.QueryRowContext(r.Context(), `
		SELECT di.boss_defeated
		FROM dungeon_instances di
		JOIN dungeon_instance_members dm ON dm.instance_id = di.instance_id
		WHERE di.instance_id = $1 AND dm.character_id = $2 FOR UPDATE
	`, instID, charID).Scan(&bossDead); err != nil {
		writeJSONError(w, http.StatusForbidden, "instance access denied")
		return
	}
	if (claimKey == "boss" || claimKey == "treasure" || claimKey == "completion") && !bossDead {
		writeJSONError(w, http.StatusBadRequest, "boss must be defeated before claiming this reward")
		return
	}

	res, err := tx.ExecContext(r.Context(), `
		INSERT INTO dungeon_reward_claims (instance_id, character_id, claim_key)
		VALUES ($1, $2, $3) ON CONFLICT DO NOTHING
	`, instID, charID, claimKey)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "claim failed")
		return
	}
	rows, _ := res.RowsAffected()
	if rows == 0 {
		writeJSONError(w, http.StatusConflict, "reward already claimed")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "claim_key": claimKey, "items": items})
}

func (s *Service) exitInstance(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string) {
	if _, err := s.verifyCharOwner(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	_, _ = tx.ExecContext(r.Context(), `DELETE FROM dungeon_instance_members WHERE instance_id = $1 AND character_id = $2`, instID, charID)
	var rem int
	if err := tx.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM dungeon_instance_members WHERE instance_id = $1`, instID).Scan(&rem); err == nil && rem == 0 {
		_, _ = tx.ExecContext(r.Context(), `UPDATE dungeon_instances SET state = 'closed' WHERE instance_id = $1 AND state = 'active'`, instID)
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "closed": rem == 0})
}

func (s *Service) verifyCharOwner(ctx context.Context, accountID, charID int) (int, error) {
	var lv int
	err := s.DB.QueryRowContext(ctx, `SELECT level FROM characters WHERE id = $1 AND account_id = $2`, charID, accountID).Scan(&lv)
	return lv, err
}

func newID() string {
	b := make([]byte, 8)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
