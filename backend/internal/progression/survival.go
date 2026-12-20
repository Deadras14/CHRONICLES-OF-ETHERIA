package progression

import (
	"encoding/json"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type SavePointDef struct {
	ID   string  `json:"id"`
	Name string  `json:"name"`
	X    float64 `json:"x"`
	Y    float64 `json:"y"`
	Z    float64 `json:"z"`
}

var ValidSavePoints = map[string]SavePointDef{
	"asteria_town": {
		ID: "asteria_town", Name: "Asteria Town Square", X: 0.0, Y: 0.25, Z: 11.0,
	},
	"catacomb_checkpoint": {
		ID: "catacomb_checkpoint", Name: "Forgotten Catacombs Entrance", X: 0.0, Y: 0.25, Z: 9.0,
	},
}

var DeathPenaltyRates = map[string]int64{
	"normal": 2,
	"trap":   2,
	"elite":  4,
	"boss":   6,
}

func ComputeDeathPenaltyXP(currentXP int64, sourceType string) int64 {
	if currentXP <= 0 {
		return 0
	}
	pct, ok := DeathPenaltyRates[strings.ToLower(sourceType)]
	if !ok {
		pct = 2
	}
	loss := (currentXP * pct) / 100
	if loss < 1 && currentXP >= 10 {
		loss = 1
	}
	if loss > currentXP {
		loss = currentXP
	}
	return loss
}

func (s *Service) survivalHandler(w http.ResponseWriter, r *http.Request) {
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
		CharacterID  int    `json:"character_id"`
		SavePointID  string `json:"save_point_id"`
		DeathEventID string `json:"death_event_id"`
		SourceType   string `json:"source_type"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON payload")
		return
	}
	if body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "character_id is required")
		return
	}

	var ownerAcct int
	var curXP int64
	var curLv int
	if err := s.DB.QueryRowContext(r.Context(), `
		SELECT account_id, experience, level FROM characters WHERE id = $1
	`, body.CharacterID).Scan(&ownerAcct, &curXP, &curLv); err != nil || ownerAcct != ident.AccountID {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "save_point":
		sp, ok := ValidSavePoints[body.SavePointID]
		if !ok {
			writeJSONError(w, http.StatusBadRequest, "unknown save_point_id")
			return
		}
		if _, err := s.DB.ExecContext(r.Context(), `
			UPDATE characters SET save_point_id = $1, save_x = $2, save_y = $3, save_z = $4 WHERE id = $5
		`, sp.ID, sp.X, sp.Y, sp.Z, body.CharacterID); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to save point")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "save_point": sp})

	case "death_penalty":
		if strings.TrimSpace(body.DeathEventID) == "" {
			writeJSONError(w, http.StatusBadRequest, "death_event_id is required")
			return
		}
		tx, err := s.DB.BeginTx(r.Context(), nil)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		defer tx.Rollback()

		loss := ComputeDeathPenaltyXP(curXP, body.SourceType)
		res, err := tx.ExecContext(r.Context(), `
			INSERT INTO character_death_events (death_event_id, character_id, source_type, xp_lost)
			VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING
		`, body.DeathEventID, body.CharacterID, body.SourceType, loss)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to record death")
			return
		}
		rows, _ := res.RowsAffected()
		if rows == 0 {
			writeJSONError(w, http.StatusConflict, "duplicate death penalty event")
			return
		}
		newXP := curXP - loss
		if newXP < 0 {
			newXP = 0
		}
		if _, err := tx.ExecContext(r.Context(), `
			UPDATE characters SET experience = $1, is_dead = TRUE WHERE id = $2
		`, newXP, body.CharacterID); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to apply penalty")
			return
		}
		_ = tx.Commit()
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "xp_lost": loss, "experience": newXP, "level": curLv})

	case "respawn":
		var spID string
		var sx, sy, sz float64
		if err := s.DB.QueryRowContext(r.Context(), `
			SELECT save_point_id, save_x, save_y, save_z FROM characters WHERE id = $1
		`, body.CharacterID).Scan(&spID, &sx, &sy, &sz); err != nil {
			sp := ValidSavePoints["asteria_town"]
			spID, sx, sy, sz = sp.ID, sp.X, sp.Y, sp.Z
		}
		_, _ = s.DB.ExecContext(r.Context(), `UPDATE characters SET is_dead = FALSE WHERE id = $1`, body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "save_point_id": spID, "x": sx, "y": sy, "z": sz})

	default:
		writeJSONError(w, http.StatusBadRequest, "unknown survival action")
	}
}
