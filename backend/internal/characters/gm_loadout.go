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
	GrantedLegendaryPets  []string           `json:"granted_legendary_pets"`
	ActivePetSpeciesID    string             `json:"active_pet_species_id"`
	LockedFutureJobs      []string           `json:"locked_future_jobs"`
}

func (s *Service) isEligibleFounderAccount(ctx context.Context, accountID int) bool {
	var normUser string
	if err := s.DB.QueryRowContext(ctx, `SELECT normalized_username FROM accounts WHERE id = $1`, accountID).Scan(&normUser); err != nil {
		return false
	}
	return strings.EqualFold(strings.TrimSpace(normUser), "ralphalmarez29")
}

// BuildAuthoritativeGMLoadout returns the complete class-compatible Legendary (+10)
// equipment loadout across all 12 implemented equipment slots, plus max implemented
// class skills (Job 1 & Job 2; Job 3 & Job 4 remain locked) and Legendary pets.
func BuildAuthoritativeGMLoadout(charID int, classID string) GMLoadoutBundle {
	cid := strings.ToLower(strings.TrimSpace(classID))

	mainHand := GMLegendaryGrant{Slot: "main_hand", ItemID: "wpn_excalibur_legendary", ItemName: "Solaris, Blade of the Veil", Rarity: "legendary", EnhancementLevel: 10}
	offHand := GMLegendaryGrant{Slot: "off_hand", ItemID: "off_aegis_shield_legendary", ItemName: "Aegis of the First Dawn", Rarity: "legendary", EnhancementLevel: 10}
	switch cid {
	case "mage":
		mainHand = GMLegendaryGrant{Slot: "main_hand", ItemID: "wpn_astral_staff_legendary", ItemName: "Aetherion, Staff of Stars", Rarity: "legendary", EnhancementLevel: 10}
		offHand = GMLegendaryGrant{Slot: "off_hand", ItemID: "off_arcane_grimoire_legendary", ItemName: "Codex of the Shattered Core", Rarity: "legendary", EnhancementLevel: 10}
	case "archer":
		mainHand = GMLegendaryGrant{Slot: "main_hand", ItemID: "wpn_starfall_bow_legendary", ItemName: "Starfall Longbow", Rarity: "legendary", EnhancementLevel: 10}
		offHand = GMLegendaryGrant{Slot: "off_hand", ItemID: "off_windrunner_quiver_legendary", ItemName: "Windrunner Astral Quiver", Rarity: "legendary", EnhancementLevel: 10}
	case "thief":
		mainHand = GMLegendaryGrant{Slot: "main_hand", ItemID: "wpn_eclipse_daggers_legendary", ItemName: "Eclipse Twin Fangs", Rarity: "legendary", EnhancementLevel: 10}
		offHand = GMLegendaryGrant{Slot: "off_hand", ItemID: "off_shadow_dirk_legendary", ItemName: "Umbral Parrying Dirk", Rarity: "legendary", EnhancementLevel: 10}
	case "cleric":
		mainHand = GMLegendaryGrant{Slot: "main_hand", ItemID: "wpn_seraphic_mace_legendary", ItemName: "Seraphic Dawn Scepter", Rarity: "legendary", EnhancementLevel: 10}
		offHand = GMLegendaryGrant{Slot: "off_hand", ItemID: "off_radiant_censer_legendary", ItemName: "Radiant Halo Censer", Rarity: "legendary", EnhancementLevel: 10}
	}

	items := []GMLegendaryGrant{
		mainHand,
		offHand,
		{Slot: "head", ItemID: "arm_sovereign_helm_legendary", ItemName: "Sovereign Crown of Etheria", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "chest", ItemID: "arm_sovereign_chest_legendary", ItemName: "Sovereign Aegis Cuirass", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "legs", ItemID: "arm_sovereign_legs_legendary", ItemName: "Sovereign Starlight Greaves", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "hands", ItemID: "arm_sovereign_gloves_legendary", ItemName: "Sovereign Gauntlets of Valor", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "feet", ItemID: "armor_golden_royal_boots", ItemName: "Sovereign Golden Greaves", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "belt", ItemID: "arm_sovereign_belt_legendary", ItemName: "Sovereign Waistguard of Stability", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "cape", ItemID: "arm_sovereign_cape_legendary", ItemName: "Mantle of the Five Guardians", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "necklace", ItemID: "acc_celestial_amulet", ItemName: "Amulet of the Dawn", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "ring_1", ItemID: "acc_sovereign_ring_l_legendary", ItemName: "Signet of Dawn (Left)", Rarity: "legendary", EnhancementLevel: 10},
		{Slot: "ring_2", ItemID: "acc_sovereign_ring_r_legendary", ItemName: "Signet of Twilight (Right)", Rarity: "legendary", EnhancementLevel: 10},
	}
	missing := []string{}

	// Verified implemented skill IDs per class (all 20 skills from SkillTreeCatalog: Basic, Job 1, Job 2; Job 3 & Job 4 remain locked)
	skills := map[string]int{}
	switch cid {
	case "warrior":
		skills = map[string]int{
			"warrior_sword_mastery": 5, "warrior_basic": 10, "warrior_power_strike": 10, "warrior_shield_guard": 10, "warrior_iron_will": 5,
			"warrior_whirlwind": 5, "warrior_heavy_slash": 5, "warrior_shield_bash": 5, "warrior_charge": 5, "warrior_battle_cry": 5,
			"warrior_armor_break": 5, "warrior_cleave": 5, "warrior_weapon_mastery": 5, "warrior_earth_shatter": 5, "warrior_blade_storm": 5,
			"warrior_guardians_resolve": 5, "warrior_lionheart": 5, "warrior_meteor_slash": 5, "warrior_unbreakable": 5, "warrior_judgment": 5,
		}
	case "mage":
		skills = map[string]int{
			"mage_staff_mastery": 5, "mage_bolt": 10, "mage_fireball": 10, "mage_arcane_shield": 5, "mage_mana_control": 5,
			"mage_frost_nova": 5, "mage_arcane_burst": 5, "mage_lightning_arc": 5, "mage_flame_wave": 5, "mage_ice_spear": 5,
			"mage_mana_recovery": 5, "mage_elemental_mastery": 5, "mage_amplification": 5, "mage_meteor_storm": 5, "mage_blizzard": 5,
			"mage_thunderstorm": 5, "mage_arcane_prison": 5, "mage_void_explosion": 5, "mage_elemental_overload": 5, "mage_astral_cataclysm": 5,
		}
	case "archer":
		skills = map[string]int{
			"archer_bow_mastery": 5, "archer_quick_shot": 10, "archer_piercing_arrow": 10, "archer_evasive_step": 10, "archer_precision": 5,
			"archer_multi_shot": 5, "archer_arrow_rain": 5, "archer_poison_arrow": 5, "archer_charged_shot": 5, "archer_trap": 5,
			"archer_windstep": 5, "archer_crit_aim": 5, "archer_eagle_focus": 5, "archer_phantom_volley": 5, "archer_explosive_arrow": 5,
			"archer_storm_arrows": 5, "archer_hunters_mark": 5, "archer_piercing_tempest": 5, "archer_windrunner": 5, "archer_celestial_barrage": 5,
		}
	case "thief":
		skills = map[string]int{
			"thief_dagger_mastery": 5, "thief_dagger_strike": 10, "thief_quick_step": 5, "thief_concealment": 5, "thief_crit_training": 5,
			"thief_double_slash": 5, "thief_shadow_dash": 5, "thief_smoke_veil": 5, "thief_poison_blade": 5, "thief_backstab": 5,
			"thief_evasive_counter": 5, "thief_bleeding_strike": 5, "thief_assassin_focus": 5, "thief_phantom_exec": 5, "thief_shadow_clone": 5,
			"thief_death_blossom": 5, "thief_void_step": 5, "thief_crimson_dance": 5, "thief_silent_predator": 5, "thief_nightfall": 5,
		}
	case "cleric":
		skills = map[string]int{
			"cleric_mace_mastery": 5, "cleric_heal": 10, "cleric_blessing": 10, "cleric_holy_light": 5, "cleric_divine_prot": 5,
			"cleric_divine_light": 5, "cleric_holy_protection": 5, "cleric_purification": 5, "cleric_sanctuary": 5, "cleric_holy_strike": 5,
			"cleric_mana_restoration": 5, "cleric_angelus": 5, "cleric_kyrie": 5, "cleric_resurrection": 5, "cleric_seraphic_heal": 5,
			"cleric_divine_judgment": 5, "cleric_celestial_prot": 5, "cleric_radiant_nova": 5, "cleric_sacred_revival": 5, "cleric_heavens_grace": 5,
		}
	}

	return GMLoadoutBundle{
		CharacterID:           charID,
		ClassID:               cid,
		ActiveMode:            "gm_test",
		GrantedLegendaryItems: items,
		MissingLegendarySlots: missing,
		MaxSkillRanks:         skills,
		GrantedLegendaryPets:  []string{"pet_aether_drake", "pet_gm_sovereign_dragon"},
		ActivePetSpeciesID:    "pet_gm_sovereign_dragon",
		LockedFutureJobs:      []string{"job_3", "job_4"},
	}
}

// ProvisionGMCharacter idempotently grants GM Level 100, GM Legendary loadout (equipped + inventory),
// max implemented skill ranks, Devil Wings, and Legendary pets to a character belonging to a
// verified GAME_MASTER / DEVELOPER account. Never trusts client-provided roles or usernames.
func (s *Service) ProvisionGMCharacter(ctx context.Context, accountID, charID int, classID string) (GMLoadoutBundle, bool, error) {
	bundle := BuildAuthoritativeGMLoadout(charID, classID)
	if !s.isAuthorizedGM(ctx, accountID) || !s.isEligibleFounderAccount(ctx, accountID) {
		return bundle, false, nil
	}

	// Promote GM character to Level 100, Job Stage 2 Lv.50, and grant 495 stat points if unallocated
	_, _ = s.DB.ExecContext(ctx,
		`UPDATE characters
		 SET level = 100,
		     job_stage = GREATEST(job_stage, 2),
		     job_level = GREATEST(job_level, 50),
		     is_test_character = TRUE,
		     gold = GREATEST(gold, 1000000),
		     unspent_stat_points = CASE
		         WHEN level < 100 AND unspent_stat_points = 0
		              AND stat_str <= 15 AND stat_agi <= 15 AND stat_vit <= 15
		              AND stat_int <= 15 AND stat_dex <= 15 AND stat_luk <= 15
		         THEN 495
		         ELSE unspent_stat_points
		     END
		 WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`,
		charID, accountID,
	)

	itemsB, _ := json.Marshal(bundle.GrantedLegendaryItems)
	missingB, _ := json.Marshal(bundle.MissingLegendarySlots)
	skillsB, _ := json.Marshal(bundle.MaxSkillRanks)

	res, err := s.DB.ExecContext(ctx,
		`INSERT INTO gm_test_loadouts (character_id, account_id, active_mode, granted_items_json, missing_legendary_slots, max_skills_json)
		 VALUES ($1, $2, 'gm_test', $3::jsonb, $4::jsonb, $5::jsonb)
		 ON CONFLICT (character_id) DO UPDATE
		 SET granted_items_json = EXCLUDED.granted_items_json,
		     max_skills_json = EXCLUDED.max_skills_json,
		     updated_at = NOW()`,
		charID, accountID, string(itemsB), string(missingB), string(skillsB),
	)
	if err != nil {
		return bundle, false, err
	}
	n, _ := res.RowsAffected()

	// Idempotently equip all 12 class-compatible Legendary (+10) items in character_equipment
	for _, it := range bundle.GrantedLegendaryItems {
		metaB, _ := json.Marshal(map[string]any{
			"enhancement_level": it.EnhancementLevel,
			"rarity":            it.Rarity,
			"source":            "gm_provision",
		})
		_, _ = s.DB.ExecContext(ctx,
			`INSERT INTO character_equipment (character_id, slot_name, item_id, enhancement_level, metadata)
			 VALUES ($1, $2, $3, $4, $5::jsonb)
			 ON CONFLICT (character_id, slot_name) DO UPDATE
			 SET item_id = EXCLUDED.item_id,
			     enhancement_level = EXCLUDED.enhancement_level,
			     metadata = EXCLUDED.metadata`,
			charID, it.Slot, it.ItemID, it.EnhancementLevel, string(metaB),
		)
	}

	// Idempotently populate character_inventory with missing Legendary (+10) items & GM consumables
	existingItems := map[string]bool{}
	usedSlots := map[int]bool{}
	invRows, invErr := s.DB.QueryContext(ctx,
		`SELECT slot_index, item_id FROM character_inventory WHERE character_id = $1`, charID,
	)
	if invErr == nil {
		for invRows.Next() {
			var sidx int
			var iid string
			if invRows.Scan(&sidx, &iid) == nil {
				usedSlots[sidx] = true
				existingItems[iid] = true
			}
		}
		invRows.Close()
	}
	nextFreeSlot := func() int {
		for i := 0; i < 64; i++ {
			if !usedSlots[i] {
				usedSlots[i] = true
				return i
			}
		}
		return -1
	}
	for _, it := range bundle.GrantedLegendaryItems {
		if existingItems[it.ItemID] {
			continue
		}
		slot := nextFreeSlot()
		if slot < 0 {
			break
		}
		metaB, _ := json.Marshal(map[string]any{
			"enhancement_level": it.EnhancementLevel,
			"rarity":            it.Rarity,
			"source":            "gm_provision",
		})
		_, _ = s.DB.ExecContext(ctx,
			`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, enhancement_level, metadata)
			 VALUES ($1, $2, $3, 1, $4, $5::jsonb)
			 ON CONFLICT (character_id, slot_index) DO NOTHING`,
			charID, slot, it.ItemID, it.EnhancementLevel, string(metaB),
		)
	}
	gmConsumables := []struct {
		itemID string
		qty    int
	}{
		{"potion_hp_legendary", 20},
		{"potion_mp_legendary", 20},
		{"mat_enhance_stone", 50},
	}
	for _, c := range gmConsumables {
		if existingItems[c.itemID] {
			continue
		}
		slot := nextFreeSlot()
		if slot < 0 {
			break
		}
		_, _ = s.DB.ExecContext(ctx,
			`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, enhancement_level, metadata)
			 VALUES ($1, $2, $3, $4, 0, '{"source":"gm_provision"}'::jsonb)
			 ON CONFLICT (character_id, slot_index) DO NOTHING`,
			charID, slot, c.itemID, c.qty,
		)
	}

	// Idempotently grant max skill ranks in character_skill_trees
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO character_skill_trees (character_id, unspent_points, allocations, hotbar_slots)
		 VALUES ($1, 0, $2::jsonb, '[]'::jsonb)
		 ON CONFLICT (character_id) DO UPDATE
		 SET allocations = EXCLUDED.allocations,
		     updated_at = NOW()`,
		charID, string(skillsB),
	)

	// Idempotently ensure GM Legendary entitlement & Devil Wings ownership
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO account_entitlements (account_id, entitlement_id, granted_via, metadata)
		 VALUES ($1, 'gm_legendary_equipment_package', 'server_verified', '{"package":"gm_legendary_12slot_lv100_wings_pet"}'::jsonb)
		 ON CONFLICT (account_id, entitlement_id) DO NOTHING`,
		accountID,
	)
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO account_entitlements (account_id, entitlement_id, granted_via, metadata)
		 VALUES ($1, 'special_legendary_founder_package', 'server_verified', '{"package":"legendary_12slot_wings_pet"}'::jsonb)
		 ON CONFLICT (account_id, entitlement_id) DO NOTHING`,
		accountID,
	)
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO cosmetic_ownership (account_id, product_id, acquired_via)
		 VALUES ($1, 'cosmetic_devil_wings', 'special_legendary_founder_package')
		 ON CONFLICT (account_id, product_id) DO NOTHING`,
		accountID,
	)
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO equipped_cosmetics (character_id, slot, product_id)
		 VALUES ($1, 'wings', 'cosmetic_devil_wings')
		 ON CONFLICT (character_id, slot) DO NOTHING`,
		charID,
	)

	// Keep Devil Wings visible in the character inventory as well as equipped cosmetics.
	if !existingItems["cosmetic_devil_wings"] {
		if slot := nextFreeSlot(); slot >= 0 {
			_, _ = s.DB.ExecContext(ctx,
				`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, enhancement_level, metadata)
				 VALUES ($1, $2, 'cosmetic_devil_wings', 1, 0, '{"source":"gm_provision","cosmetic_slot":"wings"}'::jsonb)
				 ON CONFLICT (character_id, slot_index) DO NOTHING`, charID, slot)
		}
	}

	// Idempotently provision Legendary pets (never duplicate existing pet species on this character)
	type gmPet struct {
		speciesID string
		nickname  string
		rarity    string
		active    bool
	}
	pets := []gmPet{
		{speciesID: "pet_aether_drake", nickname: "Aether Drake", rarity: "legendary", active: false},
		{speciesID: "pet_gm_sovereign_dragon", nickname: "Sovereign Aether Wyrm", rarity: "gm_legendary", active: true},
	}
	for _, p := range pets {
		var exists int
		_ = s.DB.QueryRowContext(ctx,
			`SELECT COUNT(*) FROM character_pets WHERE character_id = $1 AND pet_species_id = $2`,
			charID, p.speciesID,
		).Scan(&exists)
		if exists == 0 {
			_, _ = s.DB.ExecContext(ctx,
				`INSERT INTO character_pets (account_id, character_id, pet_species_id, nickname, rarity, level, xp, is_active, acquired_via)
				 VALUES ($1, $2, $3, $4, $5, 1, 0, $6, 'gm_provision')`,
				accountID, charID, p.speciesID, p.nickname, p.rarity, p.active,
			)
		}
	}

	// Idempotently provision GM Legendary Mount: ETHEREAL DRAGON
	var hasActiveMount int
	_ = s.DB.QueryRowContext(ctx,
		`SELECT COUNT(*) FROM character_mounts WHERE character_id = $1 AND is_active = TRUE`, charID,
	).Scan(&hasActiveMount)
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO character_mounts (account_id, character_id, mount_id, rarity, acquired_via, is_active)
		 VALUES ($1, $2, 'mount_ethereal_dragon', 'legendary', 'gm_provision', $3)
		 ON CONFLICT (character_id, mount_id) DO NOTHING`,
		accountID, charID, hasActiveMount == 0,
	)

	if n > 0 {
		afterB, _ := json.Marshal(map[string]any{
			"character_id": charID, "class_id": classID, "items_count": len(bundle.GrantedLegendaryItems), "pets": bundle.GrantedLegendaryPets,
		})
		_, _ = s.DB.ExecContext(ctx,
			`INSERT INTO admin_audit_logs (admin_account_id, admin_role, action, target_account_id, before_state, after_state, result)
			 VALUES ($1, 'game_master', 'gm_loadout_provision', $1, '{}'::jsonb, $2::jsonb, 'success')`,
			accountID, string(afterB),
		)
	}
	return bundle, n == 0, nil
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
	if !s.isAuthorizedGM(ctx, accountID) || !s.isEligibleFounderAccount(ctx, accountID) {
		writeJSONError(w, http.StatusForbidden, "Legendary GM loadout is restricted to the verified ralphalmarez29 GM account")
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
	bundle, alreadyExist, err := s.ProvisionGMCharacter(ctx, accountID, charID, classID)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to persist GM loadout")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"granted":       true,
		"already_exist": alreadyExist,
		"loadout":       bundle,
	})
}
