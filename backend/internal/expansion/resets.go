package expansion

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
	"chronicles-backend/backend/internal/boutique"
)

const (
	ItemStatResetScroll  = "item_stat_reset_scroll"
	ItemSkillResetScroll = "item_skill_reset_scroll"
	DefaultPrimaryStat   = 5
	DefaultFreeResets    = 3
	SkillPointsPerLevel  = 3
	ScrollGoldPrice      = 25000
)

type ResetStatusResponse struct {
	CharacterID              int                     `json:"character_id"`
	FreeStatResetsRemaining  int                     `json:"free_stat_resets_remaining"`
	FreeStatResetsMax        int                     `json:"free_stat_resets_max"`
	FreeSkillResetsRemaining int                     `json:"free_skill_resets_remaining"`
	FreeSkillResetsMax       int                     `json:"free_skill_resets_max"`
	StatResetScrollCount     int                     `json:"stat_reset_scroll_count"`
	SkillResetScrollCount    int                     `json:"skill_reset_scroll_count"`
	ScrollGoldPrice          int64                   `json:"scroll_gold_price"`
	PaymentProviders         []boutique.ProviderInfo `json:"payment_providers"`
}

// AllocateBatchStats validates and applies pending stat point allocations atomically in-memory.
// Each +1 point costs 1 unspent stat point (matching the 1-point-per-stat UI allocation model)
// and enforces 0 <= delta and resulting value <= MaxPrimaryStat.
func AllocateBatchStats(s *StatBlock, deltas map[string]int) (int, error) {
	if s == nil {
		return 0, fmt.Errorf("nil stat block")
	}
	allowed := map[string]*int{
		"str": &s.STR,
		"agi": &s.AGI,
		"vit": &s.VIT,
		"int": &s.INT,
		"dex": &s.DEX,
		"luk": &s.LUK,
	}
	totalSpend := 0
	for k, d := range deltas {
		key := strings.ToLower(strings.TrimSpace(k))
		ptr, ok := allowed[key]
		if !ok {
			return 0, fmt.Errorf("unknown stat key: %s", k)
		}
		if d < 0 {
			return 0, fmt.Errorf("negative allocation not allowed for %s", key)
		}
		if *ptr+d > MaxPrimaryStat {
			return 0, fmt.Errorf("%s cannot exceed %d", strings.ToUpper(key), MaxPrimaryStat)
		}
		totalSpend += d
	}
	if totalSpend == 0 {
		return 0, fmt.Errorf("no stat points selected for allocation")
	}
	if totalSpend > s.Unspent {
		return 0, fmt.Errorf("insufficient unspent stat points (need %d, have %d)", totalSpend, s.Unspent)
	}
	for k, d := range deltas {
		key := strings.ToLower(strings.TrimSpace(k))
		*allowed[key] += d
	}
	s.Unspent -= totalSpend
	return totalSpend, nil
}

// DefaultStatBlockForLevel returns the clean reset stat block for a given Base Level.
func DefaultStatBlockForLevel(baseLevel int) StatBlock {
	if baseLevel < 1 {
		baseLevel = 1
	}
	return StatBlock{
		STR:     DefaultPrimaryStat,
		AGI:     DefaultPrimaryStat,
		VIT:     DefaultPrimaryStat,
		INT:     DefaultPrimaryStat,
		DEX:     DefaultPrimaryStat,
		LUK:     DefaultPrimaryStat,
		Unspent: (baseLevel - 1) * StatPointsPerBaseLevel,
		Preset:  "manual",
	}
}

// AuthoritativeSkillPointsForLevel computes the exact skill points for a character's Base Level.
// Preserves the 3 Skill Points per genuine Base Level rule and never awards extra points.
func AuthoritativeSkillPointsForLevel(baseLevel int) int {
	if baseLevel < 1 {
		baseLevel = 1
	}
	if baseLevel > 100 {
		baseLevel = 100
	}
	return baseLevel * SkillPointsPerLevel
}

func (s *Service) RegisterResetRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/expansion/stats/allocate_batch", s.statsAllocateBatchHandler)
	mux.HandleFunc("/api/expansion/resets", s.resetStatusHandler)
	mux.HandleFunc("/api/expansion/stats/reset", s.statResetHandler)
	mux.HandleFunc("/api/expansion/skills/reset", s.skillResetHandler)
	mux.HandleFunc("/api/expansion/resets/acquire_scroll", s.acquireResetScrollHandler)
}

func (s *Service) countInventoryItem(ctx context.Context, q interface {
	QueryRowContext(context.Context, string, ...any) *sql.Row
}, charID int, itemID string) int {
	var total int
	_ = q.QueryRowContext(ctx,
		`SELECT COALESCE(SUM(quantity), 0) FROM character_inventory WHERE character_id = $1 AND item_id = $2`,
		charID, itemID,
	).Scan(&total)
	return total
}

func consumeOneInventoryItemTx(ctx context.Context, tx *sql.Tx, charID int, itemID string) (bool, error) {
	var rowID, qty int
	err := tx.QueryRowContext(ctx,
		`SELECT id, quantity FROM character_inventory
		 WHERE character_id = $1 AND item_id = $2 AND quantity >= 1
		 ORDER BY slot_index ASC LIMIT 1 FOR UPDATE`,
		charID, itemID,
	).Scan(&rowID, &qty)
	if err == sql.ErrNoRows {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	if qty <= 1 {
		_, err = tx.ExecContext(ctx, `DELETE FROM character_inventory WHERE id = $1`, rowID)
	} else {
		_, err = tx.ExecContext(ctx, `UPDATE character_inventory SET quantity = quantity - 1 WHERE id = $1`, rowID)
	}
	return err == nil, err
}

func grantOneInventoryItemTx(ctx context.Context, tx *sql.Tx, charID int, itemID string) error {
	var rowID int
	err := tx.QueryRowContext(ctx,
		`SELECT id FROM character_inventory WHERE character_id = $1 AND item_id = $2 ORDER BY slot_index ASC LIMIT 1 FOR UPDATE`,
		charID, itemID,
	).Scan(&rowID)
	if err == nil {
		_, err = tx.ExecContext(ctx, `UPDATE character_inventory SET quantity = quantity + 1 WHERE id = $1`, rowID)
		return err
	}
	// Find first empty slot 0..63
	rows, err := tx.QueryContext(ctx, `SELECT slot_index FROM character_inventory WHERE character_id = $1`, charID)
	if err != nil {
		return err
	}
	used := map[int]bool{}
	for rows.Next() {
		var idx int
		if rows.Scan(&idx) == nil {
			used[idx] = true
		}
	}
	rows.Close()
	freeSlot := -1
	for i := 0; i < 64; i++ {
		if !used[i] {
			freeSlot = i
			break
		}
	}
	if freeSlot < 0 {
		return fmt.Errorf("inventory full (64/64 slots used)")
	}
	_, err = tx.ExecContext(ctx,
		`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, metadata)
		 VALUES ($1, $2, $3, 1, '{}'::jsonb)`,
		charID, freeSlot, itemID,
	)
	return err
}

func (s *Service) statsAllocateBatchHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int            `json:"character_id"`
		Deltas      map[string]int `json:"deltas"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var lv int
	var st StatBlock
	err = tx.QueryRowContext(r.Context(), `
		SELECT level, stat_str, stat_agi, stat_vit, stat_int, stat_dex, stat_luk, unspent_stat_points, stat_preset
		FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL FOR UPDATE
	`, body.CharacterID, ident.AccountID).Scan(&lv, &st.STR, &st.AGI, &st.VIT, &st.INT, &st.DEX, &st.LUK, &st.Unspent, &st.Preset)
	if err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	spent, allocErr := AllocateBatchStats(&st, body.Deltas)
	if allocErr != nil {
		writeErr(w, http.StatusBadRequest, allocErr.Error())
		return
	}
	_, err = tx.ExecContext(r.Context(), `
		UPDATE characters
		SET stat_str=$1, stat_agi=$2, stat_vit=$3, stat_int=$4, stat_dex=$5, stat_luk=$6, unspent_stat_points=$7
		WHERE id=$8
	`, st.STR, st.AGI, st.VIT, st.INT, st.DEX, st.LUK, st.Unspent, body.CharacterID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to save stat allocation")
		return
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"allocated_points": spent,
		"stats":            st,
		"derived":          ComputeDerivedStats(lv, st),
	})
}

func (s *Service) resetStatusHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	var freeStat, freeSkill int
	err := s.DB.QueryRowContext(r.Context(), `
		SELECT free_stat_resets_remaining, free_skill_resets_remaining
		FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL
	`, cid, ident.AccountID).Scan(&freeStat, &freeSkill)
	if err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	writeJSON(w, http.StatusOK, ResetStatusResponse{
		CharacterID:              cid,
		FreeStatResetsRemaining:  freeStat,
		FreeStatResetsMax:        DefaultFreeResets,
		FreeSkillResetsRemaining: freeSkill,
		FreeSkillResetsMax:       DefaultFreeResets,
		StatResetScrollCount:     s.countInventoryItem(r.Context(), s.DB, cid, ItemStatResetScroll),
		SkillResetScrollCount:    s.countInventoryItem(r.Context(), s.DB, cid, ItemSkillResetScroll),
		ScrollGoldPrice:          ScrollGoldPrice,
		PaymentProviders:         boutique.ListProviderInfos(),
	})
}

func (s *Service) statResetHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID    int    `json:"character_id"`
		IdempotencyKey string `json:"idempotency_key"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	idem := strings.TrimSpace(body.IdempotencyKey)
	if len(idem) < 8 || len(idem) > 128 {
		writeErr(w, http.StatusBadRequest, "idempotency_key (8-128 chars) is required")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var dup int
	_ = tx.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM character_reset_history WHERE idempotency_key = $1`, idem).Scan(&dup)
	if dup > 0 {
		writeErr(w, http.StatusConflict, "duplicate stat reset request blocked")
		return
	}

	var lv, freeStat int
	var prev StatBlock
	err = tx.QueryRowContext(r.Context(), `
		SELECT level, stat_str, stat_agi, stat_vit, stat_int, stat_dex, stat_luk, unspent_stat_points, stat_preset, free_stat_resets_remaining
		FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL FOR UPDATE
	`, body.CharacterID, ident.AccountID).Scan(&lv, &prev.STR, &prev.AGI, &prev.VIT, &prev.INT, &prev.DEX, &prev.LUK, &prev.Unspent, &prev.Preset, &freeStat)
	if err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}

	funding := "free_reset"
	scrollUsed := ""
	if freeStat > 0 {
		freeStat--
	} else {
		consumed, cErr := consumeOneInventoryItemTx(r.Context(), tx, body.CharacterID, ItemStatResetScroll)
		if cErr != nil {
			writeErr(w, http.StatusInternalServerError, "inventory check failed")
			return
		}
		if !consumed {
			writeErr(w, http.StatusPaymentRequired, "No free stat resets remaining and no Stat Reset Scroll in inventory.")
			return
		}
		funding = "reset_scroll"
		scrollUsed = ItemStatResetScroll
	}

	next := DefaultStatBlockForLevel(lv)
	_, err = tx.ExecContext(r.Context(), `
		UPDATE characters
		SET stat_str=$1, stat_agi=$2, stat_vit=$3, stat_int=$4, stat_dex=$5, stat_luk=$6,
		    unspent_stat_points=$7, stat_preset='manual', free_stat_resets_remaining=$8
		WHERE id=$9
	`, next.STR, next.AGI, next.VIT, next.INT, next.DEX, next.LUK, next.Unspent, freeStat, body.CharacterID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to reset stats")
		return
	}

	prevB, _ := json.Marshal(prev)
	nextB, _ := json.Marshal(next)
	_, err = tx.ExecContext(r.Context(), `
		INSERT INTO character_reset_history (character_id, account_id, reset_type, funding_source, scroll_item_id, idempotency_key, previous_state, resulting_state)
		VALUES ($1, $2, 'stat', $3, $4, $5, $6::jsonb, $7::jsonb)
	`, body.CharacterID, ident.AccountID, funding, scrollUsed, idem, string(prevB), string(nextB))
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to record stat reset history")
		return
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"reset":                      true,
		"funding_source":             funding,
		"scroll_consumed":            scrollUsed,
		"free_stat_resets_remaining": freeStat,
		"stat_reset_scroll_count":    s.countInventoryItem(r.Context(), s.DB, body.CharacterID, ItemStatResetScroll),
		"stats":                      next,
		"derived":                    ComputeDerivedStats(lv, next),
	})
}

func (s *Service) skillResetHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID    int    `json:"character_id"`
		IdempotencyKey string `json:"idempotency_key"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	idem := strings.TrimSpace(body.IdempotencyKey)
	if len(idem) < 8 || len(idem) > 128 {
		writeErr(w, http.StatusBadRequest, "idempotency_key (8-128 chars) is required")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var dup int
	_ = tx.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM character_reset_history WHERE idempotency_key = $1`, idem).Scan(&dup)
	if dup > 0 {
		writeErr(w, http.StatusConflict, "duplicate skill reset request blocked")
		return
	}

	var lv, freeSkill int
	err = tx.QueryRowContext(r.Context(), `
		SELECT level, free_skill_resets_remaining
		FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL FOR UPDATE
	`, body.CharacterID, ident.AccountID).Scan(&lv, &freeSkill)
	if err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}

	funding := "free_reset"
	scrollUsed := ""
	if freeSkill > 0 {
		freeSkill--
	} else {
		consumed, cErr := consumeOneInventoryItemTx(r.Context(), tx, body.CharacterID, ItemSkillResetScroll)
		if cErr != nil {
			writeErr(w, http.StatusInternalServerError, "inventory check failed")
			return
		}
		if !consumed {
			writeErr(w, http.StatusPaymentRequired, "No free skill resets remaining and no Skill Reset Scroll in inventory.")
			return
		}
		funding = "reset_scroll"
		scrollUsed = ItemSkillResetScroll
	}

	var prevAllocJSON string
	var prevUnspent int
	_ = tx.QueryRowContext(r.Context(),
		`SELECT COALESCE(unspent_points, 0), COALESCE(allocations::text, '{}') FROM character_skill_trees WHERE character_id = $1 FOR UPDATE`,
		body.CharacterID,
	).Scan(&prevUnspent, &prevAllocJSON)
	if prevAllocJSON == "" {
		prevAllocJSON = "{}"
	}

	refundedPts := AuthoritativeSkillPointsForLevel(lv)
	_, err = tx.ExecContext(r.Context(), `
		INSERT INTO character_skill_trees (character_id, unspent_points, allocations, hotbar_slots, updated_at)
		VALUES ($1, $2, '{}'::jsonb, '[]'::jsonb, NOW())
		ON CONFLICT (character_id) DO UPDATE
		SET unspent_points = $2, allocations = '{}'::jsonb, hotbar_slots = '[]'::jsonb, updated_at = NOW()
	`, body.CharacterID, refundedPts)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to reset skill tree")
		return
	}
	_, err = tx.ExecContext(r.Context(),
		`UPDATE characters SET free_skill_resets_remaining = $1 WHERE id = $2`,
		freeSkill, body.CharacterID,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to update skill reset counter")
		return
	}

	prevStateB, _ := json.Marshal(map[string]any{"unspent_points": prevUnspent, "allocations": json.RawMessage(prevAllocJSON)})
	nextStateB, _ := json.Marshal(map[string]any{"unspent_points": refundedPts, "allocations": map[string]int{}})
	_, err = tx.ExecContext(r.Context(), `
		INSERT INTO character_reset_history (character_id, account_id, reset_type, funding_source, scroll_item_id, idempotency_key, previous_state, resulting_state)
		VALUES ($1, $2, 'skill', $3, $4, $5, $6::jsonb, $7::jsonb)
	`, body.CharacterID, ident.AccountID, funding, scrollUsed, idem, string(prevStateB), string(nextStateB))
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to record skill reset history")
		return
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"reset":                       true,
		"funding_source":              funding,
		"scroll_consumed":             scrollUsed,
		"free_skill_resets_remaining": freeSkill,
		"skill_reset_scroll_count":    s.countInventoryItem(r.Context(), s.DB, body.CharacterID, ItemSkillResetScroll),
		"unspent_skill_points":        refundedPts,
		"allocations":                 map[string]int{},
		"hotbar_slots":                []string{},
	})
}

func (s *Service) acquireResetScrollHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		ItemID      string `json:"item_id"`
		Method      string `json:"method"`   // gameplay_gold | payment
		Provider    string `json:"provider"` // optional when method == payment
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.ItemID != ItemStatResetScroll && body.ItemID != ItemSkillResetScroll {
		writeErr(w, http.StatusBadRequest, "invalid reset scroll item_id")
		return
	}
	method := strings.ToLower(strings.TrimSpace(body.Method))
	if method == "payment" {
		provID := strings.ToLower(strings.TrimSpace(body.Provider))
		if provID == "" {
			provID = "card"
		}
		p, exists := boutique.PaymentProviders[provID]
		if !exists || !p.Info().Configured || provID == "sandbox" {
			writeErr(w, http.StatusServiceUnavailable, "Live payment provider is NOT CONFIGURED. Use Free-to-Play earned Gold (25,000G) or gameplay rewards instead.")
			return
		}
		writeErr(w, http.StatusServiceUnavailable, "Direct checkout requires server-verified webhook completion via /api/boutique/checkout.")
		return
	}
	if method != "gameplay_gold" {
		writeErr(w, http.StatusBadRequest, "unsupported acquisition method")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var gold int64
	if err := tx.QueryRowContext(r.Context(),
		`SELECT gold FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL FOR UPDATE`,
		body.CharacterID, ident.AccountID,
	).Scan(&gold); err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if gold < ScrollGoldPrice {
		writeErr(w, http.StatusBadRequest, fmt.Sprintf("insufficient gold (need %dG, have %dG)", ScrollGoldPrice, gold))
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE characters SET gold = gold - $1 WHERE id = $2`, ScrollGoldPrice, body.CharacterID); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to deduct gold")
		return
	}
	if err := grantOneInventoryItemTx(r.Context(), tx, body.CharacterID, body.ItemID); err != nil {
		writeErr(w, http.StatusBadRequest, err.Error())
		return
	}
	_, _ = tx.ExecContext(r.Context(),
		`INSERT INTO reset_scroll_entitlements (account_id, character_id, item_id, acquisition_method)
		 VALUES ($1, $2, $3, 'gameplay_gold')`,
		ident.AccountID, body.CharacterID, body.ItemID,
	)
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"acquired":      true,
		"item_id":       body.ItemID,
		"gold_spent":    ScrollGoldPrice,
		"gold_balance":  gold - ScrollGoldPrice,
		"scroll_count":  s.countInventoryItem(r.Context(), s.DB, body.CharacterID, body.ItemID),
	})
}
