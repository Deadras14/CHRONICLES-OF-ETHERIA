package progression

import (
	"encoding/json"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type WorldEventRewardRule struct {
	EventID string
	XP      int64
	Gold    int64
}

var ValidWorldEvents = map[string]WorldEventRewardRule{
	"evt_void_corruption":   {EventID: "evt_void_corruption", XP: 450, Gold: 140},
	"evt_protect_caravan":   {EventID: "evt_protect_caravan", XP: 420, Gold: 160},
	"evt_ancient_ruins":     {EventID: "evt_ancient_ruins", XP: 480, Gold: 150},
	"evt_monster_invasion":  {EventID: "evt_monster_invasion", XP: 520, Gold: 180},
	"wb_void_titan":         {EventID: "wb_void_titan", XP: 1200, Gold: 450},
}

var ValidLandmarks = map[string]bool{
	"lm_sunken_bridge_shrine": true,
	"lm_whispering_cairn":     true,
	"lm_hidden_frontier_cache": true,
}

func (s *Service) worldEventHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int    `json:"character_id"`
		EventRunID  string `json:"event_run_id"`
		EventID     string `json:"event_id"`
		LandmarkID  string `json:"landmark_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if !s.characterBelongsToAccount(r, ident.AccountID, body.CharacterID) {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "claim_event", "claim_boss":
		rule, okRule := ValidWorldEvents[body.EventID]
		if !okRule || strings.TrimSpace(body.EventRunID) == "" {
			writeJSONError(w, http.StatusBadRequest, "invalid event_id or event_run_id")
			return
		}
		tx, err := s.DB.BeginTx(r.Context(), nil)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "tx begin failed")
			return
		}
		defer tx.Rollback()

		res, err := tx.ExecContext(r.Context(), `
			INSERT INTO world_event_claims (character_id, event_run_id, event_id, xp_granted, gold_granted)
			VALUES ($1, $2, $3, $4, $5)
			ON CONFLICT (character_id, event_run_id) DO NOTHING
		`, body.CharacterID, body.EventRunID, rule.EventID, rule.XP, rule.Gold)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to record claim")
			return
		}
		affected, _ := res.RowsAffected()
		if affected == 0 {
			writeJSONError(w, http.StatusConflict, "reward already claimed for this event run")
			return
		}
		var level int
		var currentXP, currentGold int64
		if err := tx.QueryRowContext(r.Context(), `
			SELECT level, experience, gold FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE
		`, body.CharacterID, ident.AccountID).Scan(&level, &currentXP, &currentGold); err != nil {
			writeJSONError(w, http.StatusNotFound, "character not found")
			return
		}
		newLevel, newXP, levelsGained := ApplyXP(level, currentXP, rule.XP)
		newGold := currentGold + rule.Gold
		statPointsGained := levelsGained * 5
		skillPointsGained := SkillPointsForLevelUps(levelsGained)
		if _, err := tx.ExecContext(r.Context(), `
			UPDATE characters SET level = $1, experience = $2, gold = $3,
			unspent_stat_points = unspent_stat_points + $4 WHERE id = $5
		`, newLevel, newXP, newGold, statPointsGained, body.CharacterID); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to grant rewards")
			return
		}
		if levelsGained > 0 {
			if _, err := tx.ExecContext(r.Context(), `
				INSERT INTO character_skill_trees (character_id, unspent_points) VALUES ($1, $2)
				ON CONFLICT (character_id) DO UPDATE
				SET unspent_points = character_skill_trees.unspent_points + EXCLUDED.unspent_points,
				    updated_at = NOW()
			`, body.CharacterID, skillPointsGained); err != nil {
				writeJSONError(w, http.StatusInternalServerError, "could not grant skill points")
				return
			}
		}
		if err := tx.Commit(); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "tx commit failed")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"ok": true, "event_id": rule.EventID, "event_run_id": body.EventRunID,
			"xp_granted": rule.XP, "gold_granted": rule.Gold,
			"level": newLevel, "experience": newXP, "gold": newGold,
			"levels_gained": levelsGained, "stat_points_gained": statPointsGained,
			"skill_points_gained": skillPointsGained,
		})
	case "discover":
		if !ValidLandmarks[body.LandmarkID] {
			writeJSONError(w, http.StatusBadRequest, "unknown landmark_id")
			return
		}
		_, err := s.DB.ExecContext(r.Context(), `
			INSERT INTO exploration_discoveries (character_id, landmark_id)
			VALUES ($1, $2)
			ON CONFLICT (character_id, landmark_id) DO NOTHING
		`, body.CharacterID, body.LandmarkID)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to record discovery")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "landmark_id": body.LandmarkID})
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown world_event action")
	}
}
