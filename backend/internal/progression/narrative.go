package progression

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type StoryChoiceRule struct {
	OptionID   string
	FactionID  string
	Reputation int
}

var ValidStoryChoices = map[string]map[string]StoryChoiceRule{
	"ch1_core_shard_fate": {
		"entrust_concord": {OptionID: "entrust_concord", FactionID: "dawn_concord", Reputation: 25},
		"conceal_veiled":  {OptionID: "conceal_veiled", FactionID: "veiled_watch", Reputation: 25},
	},
}

var ValidLoreIDs = map[string]bool{
	"lore_ethereal_core":    true,
	"lore_asteria_fountain": true,
	"lore_catacombs_history": true,
	"lore_ignis_memory":     true,
	"lore_ashen_oath_seal":  true,
}

func (s *Service) narrativeHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	if r.Method == http.MethodGet {
		charID, err := strconv.Atoi(r.URL.Query().Get("character_id"))
		if err != nil || charID <= 0 {
			writeJSONError(w, http.StatusBadRequest, "invalid character_id")
			return
		}
		if !s.characterBelongsToAccount(r, ident.AccountID, charID) {
			writeJSONError(w, http.StatusForbidden, "character not owned by account")
			return
		}
		s.getNarrativeState(w, r, charID)
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int    `json:"character_id"`
		ChoiceID    string `json:"choice_id"`
		OptionID    string `json:"option_id"`
		LoreID      string `json:"lore_id"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if !s.characterBelongsToAccount(r, ident.AccountID, body.CharacterID) {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "choice":
		opts, okChoice := ValidStoryChoices[body.ChoiceID]
		if !okChoice {
			writeJSONError(w, http.StatusBadRequest, "unknown story choice")
			return
		}
		rule, okOpt := opts[body.OptionID]
		if !okOpt {
			writeJSONError(w, http.StatusBadRequest, "invalid choice option")
			return
		}
		_, err := s.DB.ExecContext(r.Context(), `
			INSERT INTO character_story_choices (character_id, choice_id, option_id, faction_id, reputation_delta)
			VALUES ($1, $2, $3, $4, $5)
			ON CONFLICT (character_id, choice_id) DO NOTHING
		`, body.CharacterID, body.ChoiceID, rule.OptionID, rule.FactionID, rule.Reputation)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to record story choice")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"ok": true, "choice_id": body.ChoiceID, "option_id": rule.OptionID,
			"faction_id": rule.FactionID, "reputation": rule.Reputation,
		})
	case "lore":
		if !ValidLoreIDs[body.LoreID] {
			writeJSONError(w, http.StatusBadRequest, "unknown lore_id")
			return
		}
		_, err := s.DB.ExecContext(r.Context(), `
			INSERT INTO character_lore_discoveries (character_id, lore_id)
			VALUES ($1, $2)
			ON CONFLICT (character_id, lore_id) DO NOTHING
		`, body.CharacterID, body.LoreID)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to record lore discovery")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "lore_id": body.LoreID})
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown narrative action")
	}
}

func (s *Service) characterBelongsToAccount(r *http.Request, accountID int, charID int) bool {
	var ownerAcct int
	err := s.DB.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, charID).Scan(&ownerAcct)
	return err == nil && ownerAcct == accountID
}


func (s *Service) getNarrativeState(w http.ResponseWriter, r *http.Request, charID int) {
	choices := map[string]string{}
	rows, err := s.DB.QueryContext(r.Context(), `SELECT choice_id, option_id FROM character_story_choices WHERE character_id = $1`, charID)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var cid, oid string
			if rows.Scan(&cid, &oid) == nil {
				choices[cid] = oid
			}
		}
	}
	lore := []string{}
	lrows, lerr := s.DB.QueryContext(r.Context(), `SELECT lore_id FROM character_lore_discoveries WHERE character_id = $1 ORDER BY discovered_at ASC`, charID)
	if lerr == nil {
		defer lrows.Close()
		for lrows.Next() {
			var lid string
			if lrows.Scan(&lid) == nil {
				lore = append(lore, lid)
			}
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"character_id": charID,
		"choices":      choices,
		"lore":         lore,
	})
}
