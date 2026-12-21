package mounts

import (
	"context"
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type MountDef struct {
	MountID        string  `json:"mount_id"`
	Name           string  `json:"name"`
	Rarity         string  `json:"rarity"` // common, uncommon, rare, epic, legendary
	Acquisition    string  `json:"acquisition"`
	SpeedMult      float64 `json:"speed_mult"`
	SprintMult     float64 `json:"sprint_mult"`
	AssetPath      string  `json:"asset_path"`
	FreePlayObtain bool    `json:"free_play_obtain"`
}

// Configurable server-side drop/reward weights for Legendary mounts (non-P2W, gameplay-only).
var LegendaryDropConfig = map[string]float64{
	"normal":    0.0,
	"strong":    0.0,
	"elite":     0.0,    // drops mount materials only
	"mini_boss": 0.0025, // 0.25% special mount reward
	"field_mvp": 0.0080, // 0.80% Field MVP Legendary mount table
	"raid_boss": 0.0150, // 1.50% Raid Boss Legendary mount table
}

// Maps where mounts are prohibited (dungeons / enclosed combat instances).
var MountProhibitedMaps = map[string]bool{
	"forgotten_catacombs": true,
	"raid_vorath_lair":    true,
	"pvp_arena":           true,
}

var Catalog = map[string]MountDef{
	// Common
	"mount_meadow_runner": {
		MountID: "mount_meadow_runner", Name: "Meadow Runner", Rarity: "common",
		Acquisition: "Beginner Quest / Asteria Stable NPC", SpeedMult: 1.35, SprintMult: 1.55,
		AssetPath: "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_riding_horse.glb", FreePlayObtain: true,
	},
	"mount_crimson_raptor": {
		MountID: "mount_crimson_raptor", Name: "Crimson Velociraptor", Rarity: "uncommon",
		Acquisition: "Whispering Fields Hunt / Asteria Stable", SpeedMult: 1.35, SprintMult: 1.60,
		AssetPath: "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_raptor.glb", FreePlayObtain: true,
	},
	"mount_stylized_warhorse": {
		MountID: "mount_stylized_warhorse", Name: "Asteria Charger", Rarity: "rare",
		Acquisition: "Frontier Cavalry Achievement / Asteria Stable", SpeedMult: 1.35, SprintMult: 1.62,
		AssetPath: "res://assets/creatures/stylized_mounts/StylizedMounts_FreeSampler/GLB/mount_riding_horse.glb", FreePlayObtain: true,
	},
	"mount_forest_stag": {
		MountID: "mount_forest_stag", Name: "Forest Stag", Rarity: "common",
		Acquisition: "Asteria Stable (Earned Gold)", SpeedMult: 1.35, SprintMult: 1.55,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx", FreePlayObtain: true,
	},
	"mount_highland_wolf": {
		MountID: "mount_highland_wolf", Name: "Highland Wolf", Rarity: "common",
		Acquisition: "Early Progression Achievement", SpeedMult: 1.35, SprintMult: 1.55,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx", FreePlayObtain: true,
	},
	// Uncommon
	"mount_silvermane_wolf": {
		MountID: "mount_silvermane_wolf", Name: "Silvermane Wolf", Rarity: "uncommon",
		Acquisition: "Whispering Fields Hunting Achievement", SpeedMult: 1.35, SprintMult: 1.58,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx", FreePlayObtain: true,
	},
	"mount_emberhorn_deer": {
		MountID: "mount_emberhorn_deer", Name: "Emberhorn Deer", Rarity: "uncommon",
		Acquisition: "Frontier Side Quest / Crafting", SpeedMult: 1.35, SprintMult: 1.58,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx", FreePlayObtain: true,
	},
	// Rare
	"mount_frostmane_wolf": {
		MountID: "mount_frostmane_wolf", Name: "Frostmane Wolf", Rarity: "rare",
		Acquisition: "Elite Monster Reward / Exploration Milestone", SpeedMult: 1.35, SprintMult: 1.60,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx", FreePlayObtain: true,
	},
	"mount_moonlight_stag": {
		MountID: "mount_moonlight_stag", Name: "Moonlight Stag", Rarity: "rare",
		Acquisition: "Dungeon Achievement", SpeedMult: 1.35, SprintMult: 1.60,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx", FreePlayObtain: true,
	},
	"mount_storm_runner": {
		MountID: "mount_storm_runner", Name: "Storm Runner", Rarity: "rare",
		Acquisition: "Rare Open-World Drop", SpeedMult: 1.35, SprintMult: 1.60,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx", FreePlayObtain: true,
	},
	// Epic
	"mount_celestial_griffin": {
		MountID: "mount_celestial_griffin", Name: "Celestial Griffin", Rarity: "epic",
		Acquisition: "Dungeon Boss / High-Level Achievement", SpeedMult: 1.35, SprintMult: 1.62,
		AssetPath: "res://extracted_assets/FBX/Dragon.fbx", FreePlayObtain: true,
	},
	"mount_shadow_panther": {
		MountID: "mount_shadow_panther", Name: "Shadow Panther", Rarity: "epic",
		Acquisition: "Special Quest Chain / World Event", SpeedMult: 1.35, SprintMult: 1.62,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Spider.fbx", FreePlayObtain: true,
	},
	"mount_ancient_guardian_beast": {
		MountID: "mount_ancient_guardian_beast", Name: "Ancient Guardian Beast", Rarity: "epic",
		Acquisition: "Ancient Forest World Event", SpeedMult: 1.35, SprintMult: 1.62,
		AssetPath: "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Spider.fbx", FreePlayObtain: true,
	},
	// Legendary
	"mount_ethereal_dragon": {
		MountID: "mount_ethereal_dragon", Name: "ETHEREAL DRAGON", Rarity: "legendary",
		Acquisition: "Extremely Rare Raid Boss / Field MVP / Legendary Questline", SpeedMult: 1.35, SprintMult: 1.65,
		AssetPath: "res://extracted_assets/FBX/Dragon.fbx", FreePlayObtain: true,
	},
	"mount_void_phoenix": {
		MountID: "mount_void_phoenix", Name: "VOID PHOENIX", Rarity: "legendary",
		Acquisition: "Extremely Rare Field MVP / Seasonal Achievement", SpeedMult: 1.35, SprintMult: 1.65,
		AssetPath: "res://extracted_assets/FBX/Dragon.fbx", FreePlayObtain: true,
	},
	"mount_celestial_lion": {
		MountID: "mount_celestial_lion", Name: "CELESTIAL LION", Rarity: "legendary",
		Acquisition: "Legendary Mount Questline / Collection Achievement", SpeedMult: 1.35, SprintMult: 1.65,
		AssetPath: "res://extracted_assets/FBX/Dragon.fbx", FreePlayObtain: true,
	},
}

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/mounts", s.listHandler)
	mux.HandleFunc("/api/mounts/acquire", s.acquireHandler)
	mux.HandleFunc("/api/mounts/active", s.setActiveHandler)
	mux.HandleFunc("/api/mounts/summon", s.summonValidateHandler)
}

func IsMountAllowedOnMap(mapID string) bool {
	return !MountProhibitedMaps[strings.ToLower(strings.TrimSpace(mapID))]
}

func (s *Service) authAccountID(r *http.Request) (int, bool) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		return 0, false
	}
	return ident.AccountID, true
}

func (s *Service) ownsCharacter(ctx context.Context, accountID, charID int) bool {
	var c int
	_ = s.DB.QueryRowContext(ctx, `SELECT COUNT(*) FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`, charID, accountID).Scan(&c)
	return c > 0
}

func (s *Service) listHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAccountID(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	charID, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	if charID <= 0 || !s.ownsCharacter(r.Context(), acctID, charID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT mount_id, rarity, acquired_via, is_active, acquired_at FROM character_mounts WHERE character_id = $1 ORDER BY acquired_at ASC`, charID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not load mounts")
		return
	}
	defer rows.Close()
	owned := []map[string]any{}
	activeID := ""
	for rows.Next() {
		var mid, rar, via string
		var act bool
		var ts any
		if rows.Scan(&mid, &rar, &via, &act, &ts) == nil {
			if act {
				activeID = mid
			}
			owned = append(owned, map[string]any{
				"mount_id": mid, "rarity": rar, "acquired_via": via, "is_active": act, "acquired_at": ts,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"character_id": charID, "active_mount_id": activeID, "owned_mounts": owned, "catalog": Catalog,
	})
}

func (s *Service) acquireHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAccountID(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		MountID     string `json:"mount_id"`
		Source      string `json:"source"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.CharacterID <= 0 || !s.ownsCharacter(r.Context(), acctID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	mdef, exists := Catalog[body.MountID]
	if !exists {
		writeErr(w, http.StatusBadRequest, "unknown mount_id")
		return
	}
	// Prevent unauthorized clients from self-granting Legendary mounts via direct API call
	if mdef.Rarity == "legendary" {
		var role string
		_ = s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, acctID).Scan(&role)
		rl := strings.ToLower(strings.TrimSpace(role))
		if rl != "game_master" && rl != "developer" {
			writeErr(w, http.StatusForbidden, "legendary mounts must be earned through authoritative boss drops or quest completion")
			return
		}
	}
	src := strings.TrimSpace(body.Source)
	if src == "" {
		src = "gameplay"
	}
	res, err := s.DB.ExecContext(r.Context(),
		`INSERT INTO character_mounts (account_id, character_id, mount_id, rarity, acquired_via, is_active)
		 VALUES ($1, $2, $3, $4, $5, FALSE) ON CONFLICT (character_id, mount_id) DO NOTHING`,
		acctID, body.CharacterID, mdef.MountID, mdef.Rarity, src,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to grant mount")
		return
	}
	n, _ := res.RowsAffected()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "mount": mdef, "already_owned": n == 0})
}

func (s *Service) setActiveHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAccountID(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		MountID     string `json:"mount_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.CharacterID <= 0 || !s.ownsCharacter(r.Context(), acctID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	var owned int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM character_mounts WHERE character_id = $1 AND mount_id = $2`, body.CharacterID, body.MountID).Scan(&owned)
	if owned == 0 {
		writeErr(w, http.StatusForbidden, "character does not own this mount")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `UPDATE character_mounts SET is_active = FALSE WHERE character_id = $1`, body.CharacterID)
	_, _ = s.DB.ExecContext(r.Context(), `UPDATE character_mounts SET is_active = TRUE WHERE character_id = $1 AND mount_id = $2`, body.CharacterID, body.MountID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "active_mount_id": body.MountID})
}

func (s *Service) summonValidateHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAccountID(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		MountID     string `json:"mount_id"`
		MapID       string `json:"map_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.CharacterID <= 0 || !s.ownsCharacter(r.Context(), acctID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if !IsMountAllowedOnMap(body.MapID) {
		writeErr(w, http.StatusForbidden, "mounts are prohibited in this dungeon or instance")
		return
	}
	var owned int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM character_mounts WHERE character_id = $1 AND mount_id = $2`, body.CharacterID, body.MountID).Scan(&owned)
	if owned == 0 {
		writeErr(w, http.StatusForbidden, "character does not own this mount")
		return
	}
	mdef := Catalog[body.MountID]
	writeJSON(w, http.StatusOK, map[string]any{
		"ok": true, "mount_id": mdef.MountID, "speed_mult": mdef.SpeedMult, "sprint_mult": mdef.SprintMult,
	})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
