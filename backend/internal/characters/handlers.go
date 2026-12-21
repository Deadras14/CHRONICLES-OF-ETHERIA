package characters

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"net"
	"net/http"
	"strconv"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
	"github.com/lib/pq"
)

const MaxJSONBodyBytes = 16 * 1024

type CharacterRecord struct {
	ID            int            `json:"id"`
	AccountID     int            `json:"account_id"`
	SlotIndex     int            `json:"slot_index"`
	Name          string         `json:"name"`
	ClassID       string         `json:"class_id"`
	ClassName     string         `json:"class_name"`
	Role          string         `json:"role"`
	Level         int            `json:"level"`
	Experience    int64          `json:"experience"`
	BaseStats     map[string]int `json:"base_stats"`
	Appearance    Appearance     `json:"appearance"`
	CurrentRegion string         `json:"current_region"`
	CreatedAt     string         `json:"created_at"`
	LastPlayedAt  *string        `json:"last_played_at"`
	EquippedItems map[string]any `json:"equipped_items,omitempty"`
	EquippedWings string         `json:"equipped_wings,omitempty"`
}

type CreateCharacterRequest struct {
	SlotIndex     int         `json:"slot_index"`
	Name          string      `json:"name"`
	ClassID       string      `json:"class_id"`
	Appearance    *Appearance `json:"appearance"`
	CurrentRegion string      `json:"current_region"`
}

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/characters", s.collectionHandler)
	mux.HandleFunc("/api/characters/", s.itemHandler)
}

func (s *Service) collectionHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	switch r.Method {
	case http.MethodGet:
		s.listCharacters(w, r, ident.AccountID)
	case http.MethodPost:
		s.createCharacter(w, r, ident.AccountID)
	default:
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
	}
}

func (s *Service) itemHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	rest := strings.TrimPrefix(r.URL.Path, "/api/characters/")
	parts := strings.Split(strings.Trim(rest, "/"), "/")
	if len(parts) == 0 || parts[0] == "" {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	charID, err := strconv.Atoi(parts[0])
	if err != nil || charID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "invalid character id")
		return
	}

	if len(parts) == 2 && parts[1] == "enter" {
		if r.Method != http.MethodPost {
			writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		s.enterWorld(w, r, ident.AccountID, charID)
		return
	}
	if len(parts) == 2 && parts[1] == "location" {
		if r.Method != http.MethodPost {
			writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		s.saveLocation(w, r, ident.AccountID, charID)
		return
	}
	if len(parts) == 2 && parts[1] == "travel" {
		if r.Method != http.MethodPost {
			writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		s.travelToMap(w, r, ident.AccountID, charID)
		return
	}
	if len(parts) == 2 && parts[1] == "gm_loadout" {
		s.handleGMLoadout(w, r, ident.AccountID, charID)
		return
	}
	if len(parts) != 1 {
		writeJSONError(w, http.StatusNotFound, "not found")
		return
	}

	switch r.Method {
	case http.MethodGet:
		s.getCharacter(w, r, ident.AccountID, charID)
	case http.MethodDelete:
		s.deleteCharacter(w, r, ident.AccountID, charID)
	default:
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
	}
}

func (s *Service) listCharacters(w http.ResponseWriter, r *http.Request, accountID int) {
	// Repair the verified founder package for every existing character as soon as the
	// account opens character select, including characters created before provisioning existed.
	if s.isAuthorizedGM(r.Context(), accountID) && s.isEligibleFounderAccount(r.Context(), accountID) {
		charRows, err := s.DB.QueryContext(r.Context(), `
			SELECT id, class_id FROM characters WHERE account_id = $1 AND deleted_at IS NULL
		`, accountID)
		if err == nil {
			type ownedCharacter struct {
				id      int
				classID string
			}
			owned := []ownedCharacter{}
			for charRows.Next() {
				var ch ownedCharacter
				if charRows.Scan(&ch.id, &ch.classID) == nil {
					owned = append(owned, ch)
				}
			}
			charRows.Close()
			for _, ch := range owned {
				_, _, _ = s.ProvisionGMCharacter(r.Context(), accountID, ch.id, ch.classID)
			}
		}
	}
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT id, account_id, slot_index, name, class_id, level, experience, appearance, current_region, created_at, last_played_at
		 FROM characters
		 WHERE account_id = $1 AND deleted_at IS NULL
		 ORDER BY slot_index ASC, created_at ASC, id ASC`,
		accountID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not load characters")
		return
	}
	defer rows.Close()

	list := make([]CharacterRecord, 0)
	for rows.Next() {
		rec, err := scanCharacter(rows)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "could not load characters")
			return
		}
		list = append(list, rec)
	}
	rows.Close()
	for i := range list {
		s.populateCharacterEquipmentAndWings(r.Context(), &list[i])
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"characters": list,
		"max_slots":  MaxCharactersPerAcct,
	})
}

func (s *Service) createCharacter(w http.ResponseWriter, r *http.Request, accountID int) {
	var req CreateCharacterRequest
	if err := decodeJSONBody(w, r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	name, normName, err := ValidateCharacterName(req.Name)
	if err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	classID := strings.TrimSpace(strings.ToLower(req.ClassID))
	if !IsValidClass(classID) {
		writeJSONError(w, http.StatusBadRequest, "invalid class_id")
		return
	}
	app, err := ValidateAppearance(classID, req.Appearance)
	if err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	region, err := ValidateRegion(req.CurrentRegion)
	if err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}

	appJSON, err := json.Marshal(app)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create character")
		return
	}

	ctx := r.Context()
	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create character")
		return
	}
	defer tx.Rollback()

	// Lock active slots for this account in a transaction to prevent race conditions
	slotRows, err := tx.QueryContext(ctx,
		`SELECT slot_index FROM characters WHERE account_id = $1 AND deleted_at IS NULL FOR UPDATE`,
		accountID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create character")
		return
	}
	occupied := map[int]bool{}
	for slotRows.Next() {
		var si int
		if slotRows.Scan(&si) == nil {
			occupied[si] = true
		}
	}
	slotRows.Close()

	if len(occupied) >= MaxCharactersPerAcct {
		writeJSONError(w, http.StatusConflict, "All character slots are occupied.")
		return
	}

	chosenSlot := req.SlotIndex
	if chosenSlot != 0 {
		if chosenSlot < 1 || chosenSlot > MaxCharactersPerAcct {
			writeJSONError(w, http.StatusBadRequest, "invalid character slot index")
			return
		}
		if occupied[chosenSlot] {
			writeJSONError(w, http.StatusConflict, "selected character slot is already occupied")
			return
		}
	} else {
		for idx := 1; idx <= MaxCharactersPerAcct; idx++ {
			if !occupied[idx] {
				chosenSlot = idx
				break
			}
		}
	}

	var charID int
	var level int
	var exp int64
	var createdAt time.Time
	err = tx.QueryRowContext(ctx,
		`INSERT INTO characters (account_id, slot_index, name, normalized_name, class_id, appearance_type, appearance, current_region, level, experience, last_map_id, world_x, world_y, world_z, world_yaw)
		 VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb, $8, 1, 0, 'asteria', 0.0, 0.25, 11.0, 0.0)
		 RETURNING id, level, experience, created_at`,
		accountID, chosenSlot, name, normName, classID, app.AppearanceType, string(appJSON), region,
	).Scan(&charID, &level, &exp, &createdAt)
	if err != nil {
		var pqErr *pq.Error
		if errors.As(err, &pqErr) && pqErr.Code == "23505" {
			if strings.Contains(pqErr.Constraint, "slot") {
				writeJSONError(w, http.StatusConflict, "selected character slot is already occupied")
			} else {
				writeJSONError(w, http.StatusConflict, "character name already exists")
			}
			return
		}
		writeJSONError(w, http.StatusInternalServerError, "could not create character")
		return
	}

	_, _ = tx.ExecContext(ctx,
		`INSERT INTO account_security_events (account_id, event_type, ip_address, metadata)
		 VALUES ($1, 'character_created', $2, $3)`,
		accountID, nullIP(clientIP(r)), `{"character_id":`+strconv.Itoa(charID)+`}`,
	)

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create character")
		return
	}

	// Phase 48: Auto-provision GM Legendary loadout & pets for EVERY newly created character
	// on a verified GAME_MASTER / DEVELOPER account, preserving Level 1 & Asteria starting location.
	var gmBundle *GMLoadoutBundle
	if s.isAuthorizedGM(ctx, accountID) && s.isEligibleFounderAccount(ctx, accountID) {
		if b, _, err := s.ProvisionGMCharacter(ctx, accountID, charID, classID); err == nil {
			gmBundle = &b
			level = 100
		}
	} else {
		_, _ = s.ProvisionStarterKit(ctx, charID, classID)
	}

	cdef, _ := GetClass(classID)
	rec := CharacterRecord{
		ID:            charID,
		AccountID:     accountID,
		SlotIndex:     chosenSlot,
		Name:          name,
		ClassID:       classID,
		ClassName:     cdef.Name,
		Role:          cdef.Role,
		Level:         level,
		Experience:    exp,
		BaseStats:     cdef.BaseStats,
		Appearance:    app,
		CurrentRegion: region,
		CreatedAt:     createdAt.UTC().Format(time.RFC3339),
	}
	resp := map[string]any{
		"character": rec,
		"message":   "Character created successfully",
	}
	if gmBundle != nil {
		resp["gm_loadout"] = gmBundle
	}
	writeJSON(w, http.StatusCreated, resp)
}

func (s *Service) getCharacter(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	row := s.DB.QueryRowContext(r.Context(),
		`SELECT id, account_id, slot_index, name, class_id, level, experience, appearance, current_region, created_at, last_played_at
		 FROM characters
		 WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`,
		charID, accountID,
	)
	rec, err := scanCharacter(row)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not load character")
		return
	}
	s.populateCharacterEquipmentAndWings(r.Context(), &rec)
	writeJSON(w, http.StatusOK, map[string]any{"character": rec})
}


func (s *Service) populateCharacterEquipmentAndWings(ctx context.Context, rec *CharacterRecord) {
	if rec == nil || rec.ID <= 0 {
		return
	}
	eq := map[string]any{}
	eqRows, eqErr := s.DB.QueryContext(ctx,
		`SELECT slot_name, item_id,
		        GREATEST(enhancement_level, COALESCE(NULLIF(metadata->>'enhancement_level', '')::int, 0)),
		        COALESCE(metadata->>'rarity', 'common')
		 FROM character_equipment WHERE character_id = $1`,
		rec.ID,
	)
	if eqErr == nil {
		for eqRows.Next() {
			var slotName, itemID, rar string
			var enh int
			if eqRows.Scan(&slotName, &itemID, &enh, &rar) == nil {
				eq[slotName] = map[string]any{
					"item_id":           itemID,
					"enhancement_level": enh,
					"rarity":            rar,
				}
			}
		}
		eqRows.Close()
	}
	rec.EquippedItems = eq
	var wings string
	_ = s.DB.QueryRowContext(ctx,
		`SELECT COALESCE(cp.asset_ref, '')
		 FROM equipped_cosmetics ec
		 JOIN cosmetic_products cp ON cp.product_id = ec.product_id
		 WHERE ec.character_id = $1 AND ec.slot = 'wings'`,
		rec.ID,
	).Scan(&wings)
	rec.EquippedWings = wings
}

func (s *Service) deleteCharacter(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	ctx := r.Context()
	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not delete character")
		return
	}
	defer tx.Rollback()

	var deletedID int
	var deletedName string
	err = tx.QueryRowContext(ctx,
		`SELECT id, name FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL FOR UPDATE`,
		charID, accountID,
	).Scan(&deletedID, &deletedName)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not delete character")
		return
	}

	// Safely terminate any active game server session for this character before deletion
	var activeSid string
	_ = tx.QueryRowContext(ctx,
		`DELETE FROM server_active_sessions WHERE character_id = $1 RETURNING server_id`,
		deletedID,
	).Scan(&activeSid)
	if activeSid != "" {
		_, _ = tx.ExecContext(ctx,
			`UPDATE game_servers SET online_players = GREATEST(online_players - 1, 0), updated_at = NOW() WHERE server_id = $1`,
			activeSid,
		)
	}

	// Reversible soft-deletion (preserves FKs and allows 30-day recovery window)
	if _, err := tx.ExecContext(ctx,
		`UPDATE characters SET deleted_at = NOW() WHERE id = $1 AND account_id = $2`,
		deletedID, accountID,
	); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not delete character")
		return
	}

	_, _ = tx.ExecContext(ctx,
		`INSERT INTO account_security_events (account_id, event_type, ip_address, metadata)
		 VALUES ($1, 'character_deleted', $2, $3)`,
		accountID, nullIP(clientIP(r)), `{"character_id":`+strconv.Itoa(deletedID)+`,"soft_delete":true}`,
	)

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not delete character")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"deleted_id":   deletedID,
		"soft_deleted": true,
		"message":      "Character deleted (recoverable for 30 days)",
	})
}

func (s *Service) enterWorld(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	ctx := r.Context()
	var preClassID, acctRole string
	if err := s.DB.QueryRowContext(ctx,
		`SELECT class_id FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`,
		charID, accountID,
	).Scan(&preClassID); err != nil {
		if err == sql.ErrNoRows {
			writeJSONError(w, http.StatusNotFound, "character not found")
			return
		}
		writeJSONError(w, http.StatusInternalServerError, "could not prepare world entry")
		return
	}
	_ = s.DB.QueryRowContext(ctx, `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&acctRole)
	if acctRole == "" {
		acctRole = "player"
	}

	// Idempotent GM provisioning & repair BEFORE reading authoritative character stats/level
	roleLower := strings.ToLower(strings.TrimSpace(acctRole))
	if roleLower == "game_master" || roleLower == "developer" {
		_, _, _ = s.ProvisionGMCharacter(ctx, accountID, charID, preClassID)
	} else {
		// Normal players: server-owned starter kit, granted once, never over existing data.
		_, _ = s.ProvisionStarterKit(ctx, charID, preClassID)
	}

	var name, classID, region, lastMap, jobTitle string
	var level, jobLevel, unspentStat, freeStatResets, freeSkillResets int
	var sStr, sAgi, sVit, sInt, sDex, sLuk int
	var gold int64
	var wx, wy, wz, wyaw float64
	err := s.DB.QueryRowContext(ctx,
		`UPDATE characters
		 SET last_played_at = NOW()
		 WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL
		 RETURNING name, class_id, level, current_region, last_map_id, world_x, world_y, world_z, world_yaw,
		           COALESCE(gold, 0), COALESCE(job_level, 1), COALESCE(job_title, ''),
		           COALESCE(stat_str, 5), COALESCE(stat_agi, 5), COALESCE(stat_vit, 5),
		           COALESCE(stat_int, 5), COALESCE(stat_dex, 5), COALESCE(stat_luk, 5),
		           COALESCE(unspent_stat_points, 0),
		           COALESCE(free_stat_resets_remaining, 3), COALESCE(free_skill_resets_remaining, 3)`,
		charID, accountID,
	).Scan(&name, &classID, &level, &region, &lastMap, &wx, &wy, &wz, &wyaw,
		&gold, &jobLevel, &jobTitle, &sStr, &sAgi, &sVit, &sInt, &sDex, &sLuk,
		&unspentStat, &freeStatResets, &freeSkillResets)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not prepare world entry")
		return
	}

	// Load authoritative equipped items
	equippedItems := map[string]any{}
	eqRows, eqErr := s.DB.QueryContext(ctx,
		`SELECT slot_name, item_id, COALESCE(metadata->>'enhancement_level', '0'), COALESCE(metadata->>'rarity', 'common')
		 FROM character_equipment WHERE character_id = $1`,
		charID,
	)
	if eqErr == nil {
		for eqRows.Next() {
			var slotName, itemID, enhStr, rar string
			if eqRows.Scan(&slotName, &itemID, &enhStr, &rar) == nil {
				enh, _ := strconv.Atoi(enhStr)
				equippedItems[slotName] = map[string]any{
					"item_id":           itemID,
					"enhancement_level": enh,
					"rarity":            rar,
				}
			}
		}
		eqRows.Close()
	}

	// Load authoritative inventory items
	inventoryItems := make([]map[string]any, 0)
	invRows, invErr := s.DB.QueryContext(ctx,
		`SELECT slot_index, item_id, quantity,
		        GREATEST(enhancement_level, COALESCE(NULLIF(metadata->>'enhancement_level', '')::int, 0))::text
		 FROM character_inventory WHERE character_id = $1 ORDER BY slot_index ASC`,
		charID,
	)
	if invErr == nil {
		for invRows.Next() {
			var slotIdx, qty int
			var itemID, enhStr string
			if invRows.Scan(&slotIdx, &itemID, &qty, &enhStr) == nil {
				enh, _ := strconv.Atoi(enhStr)
				inventoryItems = append(inventoryItems, map[string]any{
					"slot_index":        slotIdx,
					"item_id":           itemID,
					"quantity":          qty,
					"enhancement_level": enh,
				})
			}
		}
		invRows.Close()
	}

	// Load authoritative equipped cosmetics (Devil Wings) & ownership
	equippedWings := ""
	_ = s.DB.QueryRowContext(ctx,
		`SELECT COALESCE(cp.asset_ref, '')
		 FROM equipped_cosmetics ec
		 JOIN cosmetic_products cp ON cp.product_id = ec.product_id
		 WHERE ec.character_id = $1 AND ec.slot = 'wings'`,
		charID,
	).Scan(&equippedWings)

	ownedCosmetics := make([]string, 0)
	coRows, coErr := s.DB.QueryContext(ctx,
		`SELECT product_id FROM cosmetic_ownership WHERE account_id = $1`,
		accountID,
	)
	if coErr == nil {
		for coRows.Next() {
			var pid string
			if coRows.Scan(&pid) == nil {
				ownedCosmetics = append(ownedCosmetics, pid)
			}
		}
		coRows.Close()
	}

	// Load authoritative pet collection & active pet
	pets := make([]map[string]any, 0)
	activePetID := ""
	activePetLv := 1
	petRows, petErr := s.DB.QueryContext(ctx,
		`SELECT pet_species_id, nickname, rarity, level, xp, is_active
		 FROM character_pets WHERE character_id = $1 ORDER BY is_active DESC, id ASC`,
		charID,
	)
	if petErr == nil {
		for petRows.Next() {
			var sid, nick, rar string
			var plv, pxp int
			var active bool
			if petRows.Scan(&sid, &nick, &rar, &plv, &pxp, &active) == nil {
				pets = append(pets, map[string]any{
					"species_id": sid,
					"nickname":   nick,
					"rarity":     rar,
					"level":      plv,
					"xp":         pxp,
					"is_active":  active,
				})
				if active && activePetID == "" {
					activePetID = sid
					activePetLv = plv
				}
			}
		}
		petRows.Close()
	}

	// Load authoritative skill tree allocations
	skillUnspent := 0
	skillAllocs := map[string]int{}
	skillHotbar := []string{}
	var allocBytes, hotbarBytes []byte
	if stErr := s.DB.QueryRowContext(ctx,
		`SELECT unspent_points, allocations, hotbar_slots FROM character_skill_trees WHERE character_id = $1`,
		charID,
	).Scan(&skillUnspent, &allocBytes, &hotbarBytes); stErr == nil {
		_ = json.Unmarshal(allocBytes, &skillAllocs)
		_ = json.Unmarshal(hotbarBytes, &skillHotbar)
	}

	validMap, vx, vy, vz, vyaw, locValid := ValidateSavedLocation(lastMap, wx, wy, wz, wyaw)

	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO account_security_events (account_id, event_type, ip_address, metadata)
		 VALUES ($1, 'character_enter_world', $2, $3)`,
		accountID, nullIP(clientIP(r)), `{"character_id":`+strconv.Itoa(charID)+`}`,
	)

	// Keep server_active_sessions & game_servers.online_players synchronized when entering world
	var activeSrvID string
	_ = s.DB.QueryRowContext(ctx,
		`SELECT server_id FROM server_active_sessions WHERE account_id = $1 AND expires_at > NOW()`,
		accountID,
	).Scan(&activeSrvID)
	if activeSrvID == "" {
		_ = s.DB.QueryRowContext(ctx, `SELECT COALESCE(NULLIF(assigned_server_id, ''), 'ph-asteria') FROM characters WHERE id = $1`, charID).Scan(&activeSrvID)
	}
	if activeSrvID == "" {
		activeSrvID = "ph-asteria"
	}
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO server_active_sessions (server_id, account_id, character_id, last_seen_at, expires_at)
		 VALUES ($1, $2, $3, NOW(), NOW() + INTERVAL '30 minutes')
		 ON CONFLICT (account_id)
		 DO UPDATE SET server_id = EXCLUDED.server_id, character_id = EXCLUDED.character_id, last_seen_at = NOW(), expires_at = EXCLUDED.expires_at`,
		activeSrvID, accountID, charID,
	)
	_, _ = s.DB.ExecContext(ctx,
		`UPDATE game_servers
		 SET online_players = COALESCE((SELECT COUNT(*) FROM server_active_sessions WHERE server_id = $1 AND expires_at > NOW()), 0),
		     updated_at = NOW()
		 WHERE server_id = $1`,
		activeSrvID,
	)

	writeJSON(w, http.StatusOK, map[string]any{
		"authorized":                  true,
		"character_id":                charID,
		"name":                        name,
		"class_id":                    classID,
		"level":                       level,
		"role":                        acctRole,
		"account_role":                acctRole,
		"gold":                        gold,
		"job_level":                   jobLevel,
		"job_title":                   jobTitle,
		"stat_str":                    sStr,
		"stat_agi":                    sAgi,
		"stat_vit":                    sVit,
		"stat_int":                    sInt,
		"stat_dex":                    sDex,
		"stat_luk":                    sLuk,
		"unspent_stat_points":         unspentStat,
		"free_stat_resets_remaining":  freeStatResets,
		"free_skill_resets_remaining": freeSkillResets,
		"equipped_items":              equippedItems,
		"inventory_items":             inventoryItems,
		"skill_tree": map[string]any{
			"unspent_points": skillUnspent,
			"allocations":    skillAllocs,
			"hotbar_slots":   skillHotbar,
		},
		"equipped_wings":        equippedWings,
		"owned_cosmetics":       ownedCosmetics,
		"pets":                  pets,
		"active_pet_species_id": activePetID,
		"active_pet_level":      activePetLv,
		"current_region":        region,
		"last_map_id":           validMap,
		"world_x":               vx,
		"world_y":               vy,
		"world_z":               vz,
		"world_yaw":             vyaw,
		"location_valid":        locValid,
		"handoff_status":        "ticket_pending",
	})
}

type scanner interface {
	Scan(dest ...any) error
}

func scanCharacter(s scanner) (CharacterRecord, error) {
	var rec CharacterRecord
	var appBytes []byte
	var createdAt time.Time
	var lastPlayed sql.NullTime
	if err := s.Scan(
		&rec.ID, &rec.AccountID, &rec.SlotIndex, &rec.Name, &rec.ClassID,
		&rec.Level, &rec.Experience, &appBytes, &rec.CurrentRegion,
		&createdAt, &lastPlayed,
	); err != nil {
		return rec, err
	}
	_ = json.Unmarshal(appBytes, &rec.Appearance)
	if cdef, ok := GetClass(rec.ClassID); ok {
		rec.ClassName = cdef.Name
		rec.Role = cdef.Role
		rec.BaseStats = cdef.BaseStats
	}
	rec.CreatedAt = createdAt.UTC().Format(time.RFC3339)
	if lastPlayed.Valid {
		lp := lastPlayed.Time.UTC().Format(time.RFC3339)
		rec.LastPlayedAt = &lp
	}
	return rec, nil
}

func decodeJSONBody(w http.ResponseWriter, r *http.Request, dst any) error {
	r.Body = http.MaxBytesReader(w, r.Body, MaxJSONBodyBytes)
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	return dec.Decode(dst)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, map[string]string{"error": message})
}

func clientIP(r *http.Request) string {
	host, _, err := net.SplitHostPort(strings.TrimSpace(r.RemoteAddr))
	if err == nil && host != "" {
		return host
	}
	return strings.TrimSpace(r.RemoteAddr)
}

func nullIP(ip string) any {
	ip = strings.TrimSpace(ip)
	if ip == "" {
		return nil
	}
	return ip
}
