package progression

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type SkillRule struct {
	MaxRank int
	JobTier string // basic, first, second
	Prereq  string
}

func ComputeSkillPointsForLevel(level int) int {
	if level <= 1 {
		return 0
	}
	return (level - 1) * 3
}

func (s *Service) skillTreeHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	if r.Method == http.MethodGet {
		charID, err := strconv.Atoi(r.URL.Query().Get("character_id"))
		if err != nil || charID <= 0 || !s.characterBelongsToAccount(r, ident.AccountID, charID) {
			writeJSONError(w, http.StatusForbidden, "character not owned")
			return
		}
		var charLv int
		_ = s.DB.QueryRowContext(r.Context(), `SELECT level FROM characters WHERE id = $1`, charID).Scan(&charLv)
		expectedTotal := ComputeSkillPointsForLevel(charLv)
		_, _ = s.DB.ExecContext(r.Context(), `
			INSERT INTO character_skill_trees (character_id, unspent_points) VALUES ($1, $2)
			ON CONFLICT (character_id) DO NOTHING
		`, charID, expectedTotal)
		var pts int
		var allocRaw, hbRaw string
		_ = s.DB.QueryRowContext(r.Context(), `
			SELECT unspent_points, allocations::text, hotbar_slots::text FROM character_skill_trees WHERE character_id = $1
		`, charID).Scan(&pts, &allocRaw, &hbRaw)
		// Safe one-time reconciliation for existing characters: never reset allocations, never grant duplicates
		alloc := map[string]int{}
		_ = json.Unmarshal([]byte(allocRaw), &alloc)
		spent := 0
		for _, v := range alloc {
			spent += v
		}
		if spent+pts < expectedTotal {
			pts = expectedTotal - spent
			_, _ = s.DB.ExecContext(r.Context(), `UPDATE character_skill_trees SET unspent_points = $1 WHERE character_id = $2`, pts, charID)
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"character_id": charID, "unspent_points": pts,
			"allocations": json.RawMessage(allocRaw), "hotbar_slots": json.RawMessage(hbRaw),
		})
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int            `json:"character_id"`
		SkillID     string         `json:"skill_id"`
		MaxRank     int            `json:"max_rank"`
		JobTier     string         `json:"job_tier"`
		Prereq      string         `json:"prereq"`
		HotbarSlots []string       `json:"hotbar_slots"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.characterBelongsToAccount(r, ident.AccountID, body.CharacterID) {
		writeJSONError(w, http.StatusForbidden, "character not owned")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "upgrade":
		tx, err := s.DB.BeginTx(r.Context(), nil)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "tx failed")
			return
		}
		defer tx.Rollback()

		var lv int
		_ = tx.QueryRowContext(r.Context(), `SELECT level FROM characters WHERE id = $1`, body.CharacterID).Scan(&lv)
		if body.JobTier == "second" && lv < 40 {
			writeJSONError(w, http.StatusBadRequest, "Second Job requires Level 40")
			return
		}
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_skill_trees (character_id, unspent_points) VALUES ($1, $2) ON CONFLICT (character_id) DO NOTHING`, body.CharacterID, ComputeSkillPointsForLevel(lv))
		var pts int
		var allocText string
		if err := tx.QueryRowContext(r.Context(), `SELECT unspent_points, allocations::text FROM character_skill_trees WHERE character_id = $1 FOR UPDATE`, body.CharacterID).Scan(&pts, &allocText); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "query failed")
			return
		}
		if pts < 1 {
			writeJSONError(w, http.StatusBadRequest, "insufficient skill points")
			return
		}
		alloc := map[string]int{}
		_ = json.Unmarshal([]byte(allocText), &alloc)
		if body.Prereq != "" && alloc[body.Prereq] <= 0 {
			writeJSONError(w, http.StatusBadRequest, "prerequisite skill not learned")
			return
		}
		maxR := body.MaxRank
		if maxR <= 0 {
			if body.JobTier == "basic" {
				maxR = 10
			} else {
				maxR = 5
			}
		}
		if alloc[body.SkillID] >= maxR {
			writeJSONError(w, http.StatusBadRequest, "skill already at max rank")
			return
		}
		alloc[body.SkillID]++
		pts--
		newRaw, _ := json.Marshal(alloc)
		_, _ = tx.ExecContext(r.Context(), `UPDATE character_skill_trees SET unspent_points = $1, allocations = $2::jsonb, updated_at = NOW() WHERE character_id = $3`, pts, string(newRaw), body.CharacterID)
		_ = tx.Commit()
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "unspent_points": pts, "allocations": alloc})
	case "reset":
		var lv int
		_ = s.DB.QueryRowContext(r.Context(), `SELECT level FROM characters WHERE id = $1`, body.CharacterID).Scan(&lv)
		if lv < 1 {
			lv = 1
		}
		_, _ = s.DB.ExecContext(r.Context(), `
			INSERT INTO character_skill_trees (character_id, unspent_points, allocations) VALUES ($1, $2, '{}'::jsonb)
			ON CONFLICT (character_id) DO UPDATE SET unspent_points = $2, allocations = '{}'::jsonb, updated_at = NOW()
		`, body.CharacterID, lv)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "unspent_points": lv, "allocations": map[string]int{}})
	case "hotbar":
		raw, _ := json.Marshal(body.HotbarSlots)
		_, _ = s.DB.ExecContext(r.Context(), `UPDATE character_skill_trees SET hotbar_slots = $1::jsonb, updated_at = NOW() WHERE character_id = $2`, string(raw), body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown skill_tree action")
	}
}
