package progression

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type SkillRule struct {
	MaxRank       int
	JobTier       string // basic, first, second
	RequiredLevel int
	Prereq        string
}

// ServerSkillCatalog is the authoritative 100-skill rule table (20 skills × 5 classes).
var ServerSkillCatalog = map[string]SkillRule{
	// --- WARRIOR (20) ---
	"warrior_sword_mastery":     {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"warrior_basic":             {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"warrior_power_strike":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "warrior_basic"},
	"warrior_shield_guard":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "warrior_sword_mastery"},
	"warrior_iron_will":         {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "warrior_shield_guard"},
	"warrior_whirlwind":         {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_power_strike"},
	"warrior_heavy_slash":       {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_power_strike"},
	"warrior_shield_bash":       {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_shield_guard"},
	"warrior_charge":            {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_heavy_slash"},
	"warrior_battle_cry":        {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_iron_will"},
	"warrior_armor_break":       {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_heavy_slash"},
	"warrior_cleave":            {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_whirlwind"},
	"warrior_weapon_mastery":    {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "warrior_sword_mastery"},
	"warrior_earth_shatter":     {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_cleave"},
	"warrior_blade_storm":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_whirlwind"},
	"warrior_guardians_resolve": {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_shield_bash"},
	"warrior_lionheart":         {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_battle_cry"},
	"warrior_meteor_slash":      {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_earth_shatter"},
	"warrior_unbreakable":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_guardians_resolve"},
	"warrior_judgment":          {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "warrior_meteor_slash"},

	// --- MAGE (20) ---
	"mage_staff_mastery":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"mage_bolt":               {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"mage_fireball":           {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "mage_bolt"},
	"mage_arcane_shield":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "mage_staff_mastery"},
	"mage_mana_control":       {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "mage_staff_mastery"},
	"mage_frost_nova":         {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_bolt"},
	"mage_arcane_burst":       {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_fireball"},
	"mage_lightning_arc":      {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_bolt"},
	"mage_flame_wave":         {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_fireball"},
	"mage_ice_spear":          {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_frost_nova"},
	"mage_mana_recovery":      {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_mana_control"},
	"mage_elemental_mastery":  {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_staff_mastery"},
	"mage_amplification":      {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "mage_arcane_shield"},
	"mage_meteor_storm":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_flame_wave"},
	"mage_blizzard":           {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_ice_spear"},
	"mage_thunderstorm":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_lightning_arc"},
	"mage_arcane_prison":      {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_arcane_burst"},
	"mage_void_explosion":     {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_arcane_prison"},
	"mage_elemental_overload": {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_elemental_mastery"},
	"mage_astral_cataclysm":   {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "mage_meteor_storm"},

	// --- ARCHER (20) ---
	"archer_bow_mastery":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"archer_quick_shot":       {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"archer_piercing_arrow":   {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "archer_quick_shot"},
	"archer_evasive_step":     {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"archer_precision":        {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "archer_bow_mastery"},
	"archer_multi_shot":       {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_quick_shot"},
	"archer_arrow_rain":       {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_multi_shot"},
	"archer_poison_arrow":     {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_piercing_arrow"},
	"archer_charged_shot":     {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_piercing_arrow"},
	"archer_trap":             {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_evasive_step"},
	"archer_windstep":         {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_evasive_step"},
	"archer_crit_aim":         {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_precision"},
	"archer_eagle_focus":      {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "archer_bow_mastery"},
	"archer_phantom_volley":   {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_arrow_rain"},
	"archer_explosive_arrow":  {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_charged_shot"},
	"archer_storm_arrows":     {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_phantom_volley"},
	"archer_hunters_mark":     {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_eagle_focus"},
	"archer_piercing_tempest": {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_explosive_arrow"},
	"archer_windrunner":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_windstep"},
	"archer_celestial_barrage": {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "archer_storm_arrows"},

	// --- THIEF (20) ---
	"thief_dagger_mastery":  {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"thief_dagger_strike":   {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"thief_quick_step":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"thief_concealment":     {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "thief_quick_step"},
	"thief_crit_training":   {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "thief_dagger_mastery"},
	"thief_double_slash":    {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_dagger_strike"},
	"thief_shadow_dash":     {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_quick_step"},
	"thief_smoke_veil":      {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_concealment"},
	"thief_poison_blade":    {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_dagger_strike"},
	"thief_backstab":        {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_double_slash"},
	"thief_evasive_counter": {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_smoke_veil"},
	"thief_bleeding_strike": {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_double_slash"},
	"thief_assassin_focus":  {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "thief_crit_training"},
	"thief_phantom_exec":    {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_backstab"},
	"thief_shadow_clone":    {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_shadow_dash"},
	"thief_death_blossom":   {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_bleeding_strike"},
	"thief_void_step":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_shadow_dash"},
	"thief_crimson_dance":   {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_death_blossom"},
	"thief_silent_predator": {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_assassin_focus"},
	"thief_nightfall":       {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "thief_phantom_exec"},

	// --- CLERIC (20) ---
	"cleric_mace_mastery":     {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"cleric_heal":             {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"cleric_blessing":         {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "cleric_heal"},
	"cleric_holy_light":       {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: ""},
	"cleric_divine_prot":      {MaxRank: 10, JobTier: "basic", RequiredLevel: 1, Prereq: "cleric_mace_mastery"},
	"cleric_divine_light":     {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_holy_light"},
	"cleric_holy_protection":  {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_blessing"},
	"cleric_purification":     {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_heal"},
	"cleric_sanctuary":        {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_holy_protection"},
	"cleric_holy_strike":      {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_divine_light"},
	"cleric_mana_restoration": {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_mace_mastery"},
	"cleric_angelus":          {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_divine_prot"},
	"cleric_kyrie":            {MaxRank: 5, JobTier: "first", RequiredLevel: 10, Prereq: "cleric_holy_protection"},
	"cleric_resurrection":     {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_purification"},
	"cleric_seraphic_heal":    {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_purification"},
	"cleric_divine_judgment":  {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_holy_strike"},
	"cleric_celestial_prot":   {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_kyrie"},
	"cleric_radiant_nova":     {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_divine_judgment"},
	"cleric_sacred_revival":   {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_resurrection"},
	"cleric_heavens_grace":    {MaxRank: 5, JobTier: "second", RequiredLevel: 40, Prereq: "cleric_seraphic_heal"},
}

func ComputeSkillPointsForLevel(level int) int {
	if level <= 1 {
		return 0
	}
	if level > 100 {
		level = 100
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
		CharacterID int      `json:"character_id"`
		SkillID     string   `json:"skill_id"`
		MaxRank     int      `json:"max_rank"`
		JobTier     string   `json:"job_tier"`
		Prereq      string   `json:"prereq"`
		HotbarSlots []string `json:"hotbar_slots"`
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
		rule, okRule := ServerSkillCatalog[strings.TrimSpace(body.SkillID)]
		if !okRule {
			writeJSONError(w, http.StatusBadRequest, "unknown skill_id")
			return
		}
		tx, err := s.DB.BeginTx(r.Context(), nil)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "tx failed")
			return
		}
		defer tx.Rollback()

		var lv int
		_ = tx.QueryRowContext(r.Context(), `SELECT level FROM characters WHERE id = $1`, body.CharacterID).Scan(&lv)
		if lv < rule.RequiredLevel {
			writeJSONError(w, http.StatusBadRequest, "character level too low for skill")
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
		if rule.Prereq != "" && alloc[rule.Prereq] <= 0 {
			writeJSONError(w, http.StatusBadRequest, "prerequisite skill not learned")
			return
		}
		if alloc[body.SkillID] >= rule.MaxRank {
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
		resetPts := ComputeSkillPointsForLevel(lv)
		_, _ = s.DB.ExecContext(r.Context(), `
			INSERT INTO character_skill_trees (character_id, unspent_points, allocations) VALUES ($1, $2, '{}'::jsonb)
			ON CONFLICT (character_id) DO UPDATE SET unspent_points = $2, allocations = '{}'::jsonb, updated_at = NOW()
		`, body.CharacterID, resetPts)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "unspent_points": resetPts, "allocations": map[string]int{}})
	case "hotbar":
		raw, _ := json.Marshal(body.HotbarSlots)
		_, _ = s.DB.ExecContext(r.Context(), `UPDATE character_skill_trees SET hotbar_slots = $1::jsonb, updated_at = NOW() WHERE character_id = $2`, string(raw), body.CharacterID)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true})
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown skill_tree action")
	}
}
