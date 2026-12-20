package characters

import (
	"context"
	"encoding/json"
	"net/http"
	"strings"
)

type GMLegendaryGrant struct {
	Slot             string `json:"slot"`
	ItemID           string `json:"item_id"`
	ItemName         string `json:"item_name"`
	Rarity           string `json:"rarity"`
	EnhancementLevel int    `json:"enhancement_level"`
}

type GMLoadoutBundle struct {
	CharacterID           int                `json:"character_id"`
	ClassID               string             `json:"class_id"`
	ActiveMode            string             `json:"active_mode"`
	GrantedLegendaryItems []GMLegendaryGrant `json:"granted_legendary_items"`
	MissingLegendarySlots []string           `json:"missing_legendary_slots"`
	MaxSkillRanks         map[string]int     `json:"max_skill_ranks"`
	LockedFutureJobs      []string           `json:"locked_future_jobs"`
}

// BuildAuthoritativeGMLoadout returns ONLY genuinely implemented Legendary items (+10)
// and genuinely implemented class skills at max rank (10 standard / 5 advanced-ultimate).
// Missing Legendary slots are reported honestly rather than fabricating fake items.
func BuildAuthoritativeGMLoadout(charID int, classID string) GMLoadoutBundle {
	cid := strings.ToLower(strings.TrimSpace(classID))
	// Verified existing Legendary items in ItemCatalog / EquipmentAppearanceManager
	items := []GMLegendaryGrant{
		{Slot: "main_hand", ItemID: "wpn_excalibur_legendary", ItemName: "Solaris, Blade of the Veil", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "necklace", ItemID: "acc_etheria_heart_legendary", ItemName: "Heart of Etheria Pendant", Rarity: "legendary", EnhancementLevel: 10},
	}
	missing := []string{"off_hand", "head", "chest", "legs", "hands", "belt", "cape", "ring_1", "ring_2"}
	if cid == "warrior" || cid == "cleric" || cid == "archer" {
		items = append(items, GMLegendaryGrant{
			Slot: "feet", ItemID: "armor_golden_royal_boots", ItemName: "Sovereign Golden Greaves", Rarity: "legendary", EnhancementLevel: 10,
		})
	} else {
		missing = append(missing, "feet")
	}

	// Verified implemented skill IDs per class (Job 1 & Job 2 only; Job 3 & Job 4 remain locked!)
	skills := map[string]int{}
	switch cid {
	case "warrior":
		skills = map[string]int{
			"war_basic_slash": 10, "war_power_strike": 10, "war_whirlwind": 10, "war_shield_guard": 10,
			"war_taunt_roar": 10, "war_armor_break": 10, "war_dragon_cleave": 5, "war_aegis_bastion": 5,
		}
	case "mage":
		skills = map[string]int{
			"mag_arcane_bolt": 10, "mag_fireball": 10, "mag_frost_nova": 10, "mag_mana_shield": 10,
			"mag_chain_lightning": 10, "mag_arcane_surge": 10, "mag_meteor_storm": 5, "mag_void_singularity": 5,
		}
	case "archer":
		skills = map[string]int{
			"arc_quick_shot": 10, "arc_piercing_arrow": 10, "arc_arrow_rain": 10, "arc_evasive_roll": 10,
			"arc_hawk_eye": 10, "arc_snare_trap": 10, "arc_starfall_volley": 5, "arc_windrunner_barrage": 5,
		}
	case "thief":
		skills = map[string]int{
			"thf_quick_stab": 10, "thf_backstab": 10, "thf_shadow_step": 10, "thf_poison_blade": 10,
			"thf_smoke_veil": 10, "thf_blade_flurry": 10, "thf_phantom_execution": 5, "thf_eclipse_assault": 5,
		}
	case "cleric":
		skills = map[string]int{
			"clr_holy_smite": 10, "clr_divine_heal": 10, "clr_sanctuary_ward": 10, "clr_purify": 10,
			"clr_blessing_aura": 10, "clr_resurrection": 5, "clr_radiant_judgment": 5, "clr_seraphic_hymn": 5,
		}
	}

	return GMLoadoutBundle{
		CharacterID:           charID,
		ClassID:               cid,
		ActiveMode:            "gm_test",
		GrantedLegendaryItems: items,
		MissingLegendarySlots: missing,
		MaxSkillRanks:         skills,
		LockedFutureJobs:      []string{"job_3", "job_4"},
	}
}

func (s *Service) isAuthorizedGM(ctx context.Context, accountID int) bool {
	var role string
	err := s.DB.QueryRowContext(ctx, `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&role)
	if err != nil {
		return false
	}
	r := strings.ToLower(strings.TrimSpace(role))
	return r == "game_master" || r == "developer"
}

func (s *Service) handleGMLoadout(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	ctx := r.Context()
	// Strictly role-based verification — NEVER by username alone!
	if !s.isAuthorizedGM(ctx, accountID) {
		writeJSONError(w, http.StatusForbidden, "GM or Developer backend role required")
		return
	}
	var classID string
	err := s.DB.QueryRowContext(ctx,
		`SELECT class_id FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`,
		charID, accountID,
	).Scan(&classID)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "character not found or not owned by account")
		return
	}

	if r.Method == http.MethodGet {
		var mode string
		var itemsJSON, missingJSON, skillsJSON []byte
		err := s.DB.QueryRowContext(ctx,
			`SELECT active_mode, granted_items_json, missing_legendary_slots, max_skills_json
			 FROM gm_test_loadouts WHERE character_id = $1`, charID,
		).Scan(&mode, &itemsJSON, &missingJSON, &skillsJSON)
		if err != nil {
			writeJSON(w, http.StatusOK, map[string]any{"granted": false, "character_id": charID})
			return
		}
		bundle := GMLoadoutBundle{CharacterID: charID, ClassID: classID, ActiveMode: mode, LockedFutureJobs: []string{"job_3", "job_4"}}
		_ = json.Unmarshal(itemsJSON, &bundle.GrantedLegendaryItems)
		_ = json.Unmarshal(missingJSON, &bundle.MissingLegendarySlots)
		_ = json.Unmarshal(skillsJSON, &bundle.MaxSkillRanks)
		writeJSON(w, http.StatusOK, map[string]any{"granted": true, "loadout": bundle})
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	var body struct {
		Action string `json:"action"` // grant, toggle
		Mode   string `json:"mode"`   // normal, gm_test
	}
	_ = json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body)
	if body.Action == "toggle" {
		mode := strings.ToLower(strings.TrimSpace(body.Mode))
		if mode != "normal" && mode != "gm_test" {
			writeJSONError(w, http.StatusBadRequest, "mode must be normal or gm_test")
			return
		}
		_, err := s.DB.ExecContext(ctx, `UPDATE gm_test_loadouts SET active_mode = $1, updated_at = NOW() WHERE character_id = $2`, mode, charID)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to toggle loadout mode")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"character_id": charID, "active_mode": mode})
		return
	}

	// Idempotent grant (prevents duplicate grants via ON CONFLICT DO NOTHING)
	bundle := BuildAuthoritativeGMLoadout(charID, classID)
	itemsB, _ := json.Marshal(bundle.GrantedLegendaryItems)
	missingB, _ := json.Marshal(bundle.MissingLegendarySlots)
	skillsB, _ := json.Marshal(bundle.MaxSkillRanks)
	res, err := s.DB.ExecContext(ctx,
		`INSERT INTO gm_test_loadouts (character_id, account_id, active_mode, granted_items_json, missing_legendary_slots, max_skills_json)
		 VALUES ($1, $2, 'gm_test', $3::jsonb, $4::jsonb, $5::jsonb)
		 ON CONFLICT (character_id) DO NOTHING`,
		charID, accountID, string(itemsB), string(missingB), string(skillsB),
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to persist GM loadout")
		return
	}
	n, _ := res.RowsAffected()
	writeJSON(w, http.StatusOK, map[string]any{
		"granted":       true,
		"already_exist": n == 0,
		"loadout":       bundle,
	})
}
