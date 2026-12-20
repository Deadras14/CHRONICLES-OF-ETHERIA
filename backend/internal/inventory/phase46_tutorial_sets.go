package inventory

import (
	"context"
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type SetBonusTier struct {
	RequiredPieces int            `json:"required_pieces"`
	Label          string         `json:"label"`
	Stats          map[string]int `json:"stats"`
}

type EquipmentSetDef struct {
	SetID       string         `json:"set_id"`
	Name        string         `json:"name"`
	ClassTarget string         `json:"class_target"`
	Tiers       []SetBonusTier `json:"tiers"`
}

var EquipmentSets = map[string]EquipmentSetDef{
	"set_dragon_knight": {
		SetID: "set_dragon_knight", Name: "Dragon Knight's Bulwark", ClassTarget: "warrior",
		Tiers: []SetBonusTier{
			{RequiredPieces: 2, Label: "2pc: +120 HP, +18 DEF", Stats: map[string]int{"hp": 120, "defense": 18}},
			{RequiredPieces: 4, Label: "4pc: +15 STR, +12 VIT", Stats: map[string]int{"str": 15, "vit": 12}},
			{RequiredPieces: 6, Label: "6pc: +260 HP, +35 ATK", Stats: map[string]int{"hp": 260, "attack": 35}},
		},
	},
	"set_celestial_mage": {
		SetID: "set_celestial_mage", Name: "Celestial Arcanist Vestments", ClassTarget: "mage",
		Tiers: []SetBonusTier{
			{RequiredPieces: 2, Label: "2pc: +90 SP, +22 MATK", Stats: map[string]int{"sp": 90, "magic_attack": 22}},
			{RequiredPieces: 4, Label: "4pc: +16 INT, +12 MDEF", Stats: map[string]int{"int": 16, "magic_defense": 12}},
			{RequiredPieces: 6, Label: "6pc: +180 SP, +40 MATK", Stats: map[string]int{"sp": 180, "magic_attack": 40}},
		},
	},
	"set_verdant_ranger": {
		SetID: "set_verdant_ranger", Name: "Verdant Ranger's Garb", ClassTarget: "archer",
		Tiers: []SetBonusTier{
			{RequiredPieces: 2, Label: "2pc: +14 DEX, +8% Crit", Stats: map[string]int{"dex": 14, "crit_rate": 8}},
			{RequiredPieces: 4, Label: "4pc: +14 AGI, +20 ATK", Stats: map[string]int{"agi": 14, "attack": 20}},
			{RequiredPieces: 6, Label: "6pc: +15% Crit DMG, +32 ATK", Stats: map[string]int{"crit_damage": 15, "attack": 32}},
		},
	},
	"set_shadow_assassin": {
		SetID: "set_shadow_assassin", Name: "Shadow Assassin's Shroud", ClassTarget: "thief",
		Tiers: []SetBonusTier{
			{RequiredPieces: 2, Label: "2pc: +16 AGI, +8% Crit", Stats: map[string]int{"agi": 16, "crit_rate": 8}},
			{RequiredPieces: 4, Label: "4pc: +12 STR, +18 ATK", Stats: map[string]int{"str": 12, "attack": 18}},
			{RequiredPieces: 6, Label: "6pc: +20% Crit DMG, +30 ATK", Stats: map[string]int{"crit_damage": 20, "attack": 30}},
		},
	},
	"set_seraph_cleric": {
		SetID: "set_seraph_cleric", Name: "Seraphic Sanctum Regalia", ClassTarget: "cleric",
		Tiers: []SetBonusTier{
			{RequiredPieces: 2, Label: "2pc: +110 SP, +16 INT", Stats: map[string]int{"sp": 110, "int": 16}},
			{RequiredPieces: 4, Label: "4pc: +14 VIT, +20 MDEF", Stats: map[string]int{"vit": 14, "magic_defense": 20}},
			{RequiredPieces: 6, Label: "6pc: +220 HP, +30 MATK", Stats: map[string]int{"hp": 220, "magic_attack": 30}},
		},
	},
}

// ComputeSetBonuses sums active tier bonuses ONLY for sets where the player has actually equipped >= required pieces.
func ComputeSetBonuses(equippedSetCounts map[string]int) map[string]int {
	totals := map[string]int{}
	for setID, count := range equippedSetCounts {
		def, ok := EquipmentSets[setID]
		if !ok || count <= 0 {
			continue
		}
		for _, tier := range def.Tiers {
			if count >= tier.RequiredPieces {
				for statKey, val := range tier.Stats {
					totals[statKey] += val
				}
			}
		}
	}
	return totals
}

// AuthoritativeRarityBonuses returns deterministic, class-appropriate rarity bonus attributes.
func AuthoritativeRarityBonuses(rarity string, classID string) map[string]int {
	r := strings.ToLower(strings.TrimSpace(rarity))
	c := strings.ToLower(strings.TrimSpace(classID))
	mult := 0
	switch r {
	case "uncommon":
		mult = 1
	case "rare":
		mult = 2
	case "epic":
		mult = 4
	case "legendary":
		mult = 7
	default:
		return map[string]int{}
	}
	switch c {
	case "warrior":
		return map[string]int{"str": 2 * mult, "vit": 2 * mult, "defense": 3 * mult, "hp": 18 * mult}
	case "mage":
		return map[string]int{"int": 3 * mult, "sp": 16 * mult, "magic_attack": 4 * mult, "magic_defense": 2 * mult}
	case "archer":
		return map[string]int{"dex": 3 * mult, "agi": 2 * mult, "crit_rate": mult, "attack": 3 * mult}
	case "thief":
		return map[string]int{"agi": 3 * mult, "str": 2 * mult, "crit_rate": mult + 1, "crit_damage": 3 * mult}
	case "cleric":
		return map[string]int{"int": 2 * mult, "vit": 2 * mult, "sp": 18 * mult, "magic_defense": 3 * mult}
	default:
		return map[string]int{"vit": 2 * mult, "hp": 15 * mult}
	}
}

func (s *Service) ownsCharacter(ctx context.Context, accountID, charID int) bool {
	var exists int
	err := s.DB.QueryRowContext(ctx, `SELECT 1 FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`, charID, accountID).Scan(&exists)
	return err == nil && exists == 1
}

func (s *Service) RegisterPhase46Routes(mux *http.ServeMux) {
	mux.HandleFunc("/api/tutorial", s.tutorialHandler)
}

func (s *Service) tutorialHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	if r.Method == http.MethodGet {
		cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
		if cid <= 0 {
			writeJSONError(w, http.StatusBadRequest, "character_id required")
			return
		}
		if !s.ownsCharacter(r.Context(), ident.AccountID, cid) {
			writeJSONError(w, http.StatusForbidden, "character not owned by account")
			return
		}
		_, _ = s.DB.ExecContext(r.Context(),
			`INSERT INTO character_tutorial_progress (character_id) VALUES ($1) ON CONFLICT (character_id) DO NOTHING`, cid)
		var step int
		var status string
		var tips, claimed bool
		var completedJSON []byte
		err := s.DB.QueryRowContext(r.Context(),
			`SELECT current_step, completed_steps, status, tips_enabled, reward_claimed
			 FROM character_tutorial_progress WHERE character_id = $1`, cid,
		).Scan(&step, &completedJSON, &status, &tips, &claimed)
		if err != nil && err != sql.ErrNoRows {
			writeJSONError(w, http.StatusInternalServerError, "failed to load tutorial")
			return
		}
		var steps []int
		_ = json.Unmarshal(completedJSON, &steps)
		writeJSON(w, http.StatusOK, map[string]any{
			"character_id":    cid,
			"current_step":    step,
			"completed_steps": steps,
			"status":          status,
			"tips_enabled":    tips,
			"reward_claimed":  claimed,
		})
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	var body struct {
		CharacterID int  `json:"character_id"`
		Step        int  `json:"step"`
		TipsEnabled bool `json:"tips_enabled"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.CharacterID <= 0 || !s.ownsCharacter(r.Context(), ident.AccountID, body.CharacterID) {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO character_tutorial_progress (character_id) VALUES ($1) ON CONFLICT (character_id) DO NOTHING`, body.CharacterID)

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "advance":
		nextStep := body.Step
		if nextStep < 1 {
			nextStep = 1
		}
		if nextStep > 25 {
			nextStep = 25
		}
		newStatus := "active"
		if nextStep >= 25 {
			newStatus = "completed"
		}
		_, _ = s.DB.ExecContext(r.Context(),
			`UPDATE character_tutorial_progress SET current_step = $1, status = $2, updated_at = NOW() WHERE character_id = $3`,
			nextStep, newStatus, body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"current_step": nextStep, "status": newStatus})
	case "skip":
		_, _ = s.DB.ExecContext(r.Context(),
			`UPDATE character_tutorial_progress SET status = 'skipped', updated_at = NOW() WHERE character_id = $1`, body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"status": "skipped"})
	case "pause":
		_, _ = s.DB.ExecContext(r.Context(),
			`UPDATE character_tutorial_progress SET status = 'paused', updated_at = NOW() WHERE character_id = $1`, body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"status": "paused"})
	case "resume":
		_, _ = s.DB.ExecContext(r.Context(),
			`UPDATE character_tutorial_progress SET status = 'active', updated_at = NOW() WHERE character_id = $1`, body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"status": "active"})
	case "reset":
		_, _ = s.DB.ExecContext(r.Context(),
			`UPDATE character_tutorial_progress SET current_step = 1, status = 'active', updated_at = NOW() WHERE character_id = $1`, body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"current_step": 1, "status": "active"})
	case "claim_reward":
		res, err := s.DB.ExecContext(r.Context(),
			`UPDATE character_tutorial_progress SET reward_claimed = TRUE, status = 'completed', updated_at = NOW()
			 WHERE character_id = $1 AND reward_claimed = FALSE`, body.CharacterID)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		if rows, _ := res.RowsAffected(); rows == 0 {
			writeJSONError(w, http.StatusConflict, "tutorial reward already claimed")
			return
		}
		_, _ = s.DB.ExecContext(r.Context(),
			`INSERT INTO player_mail (character_id, sender_name, subject, body, gold_attachment, item_attachment_id, item_attachment_qty)
			 VALUES ($1, 'Village Elder Aldric', 'Welcome to Asteria — Tutorial Reward', 'Well done! Here is your starter gold and enhancement stone.', 250, 'mat_enhance_stone', 3)`,
			body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"claimed": true, "gold": 250, "item": "mat_enhance_stone", "qty": 3})
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown tutorial action")
	}
}
