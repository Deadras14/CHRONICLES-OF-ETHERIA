package professions

import (
	"context"
	"crypto/rand"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
	"chronicles-backend/backend/internal/inventory"
)

const MaxGatherDistance = 5.5
const InventoryCapacity = 24

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/professions", s.routeHandler)
}

func (s *Service) routeHandler(w http.ResponseWriter, r *http.Request) {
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
		s.getProfessions(w, r, ident.AccountID, charID)
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int     `json:"character_id"`
		NodeID      string  `json:"node_id"`
		PosX        float64 `json:"pos_x"`
		PosZ        float64 `json:"pos_z"`
		HasPos      bool    `json:"has_pos"`
		RecipeID    string  `json:"recipe_id"`
		StationID   string  `json:"station_id"`
		RequestID   string  `json:"request_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON payload")
		return
	}
	if body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "character_id is required")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "gather_start":
		s.gatherStart(w, r, ident.AccountID, body.CharacterID, body.NodeID, body.HasPos, body.PosX, body.PosZ)
	case "gather_complete":
		s.gatherComplete(w, r, ident.AccountID, body.CharacterID, body.NodeID)
	case "gather_cancel":
		s.gatherCancel(w, r, ident.AccountID, body.CharacterID, body.NodeID)
	case "craft":
		s.craftItem(w, r, ident.AccountID, body.CharacterID, body.RecipeID, body.StationID, body.RequestID)
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown profession action")
	}
}

func (s *Service) ensureProfessionsSeeded(ctx context.Context, tx *sql.Tx, charID int) error {
	for _, pid := range AllProfessions {
		if _, err := tx.ExecContext(ctx, `
			INSERT INTO character_professions (character_id, profession_id, rank_index, xp)
			VALUES ($1, $2, 0, 0)
			ON CONFLICT (character_id, profession_id) DO NOTHING
		`, charID, pid); err != nil {
			return err
		}
	}
	return nil
}

func (s *Service) ensureNodesSeeded(ctx context.Context, dbExec interface {
	ExecContext(context.Context, string, ...any) (sql.Result, error)
}) error {
	for _, nd := range GatheringNodes {
		if _, err := dbExec.ExecContext(ctx, `
			INSERT INTO gathering_node_states (node_id, profession_id, resource_item_id, required_rank, respawn_sec, available_at)
			VALUES ($1, $2, $3, $4, $5, NOW())
			ON CONFLICT (node_id) DO NOTHING
		`, nd.NodeID, nd.ProfessionID, nd.ResourceItemID, nd.RequiredRank, nd.RespawnSec); err != nil {
			return err
		}
	}
	return nil
}

func (s *Service) getProfessions(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	if _, err := s.verifyCharacterOwnership(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	if err := s.ensureProfessionsSeeded(r.Context(), tx, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to initialize professions")
		return
	}
	if err := s.ensureNodesSeeded(r.Context(), tx); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to initialize nodes")
		return
	}

	profs := map[string]map[string]any{}
	rows, err := tx.QueryContext(r.Context(), `
		SELECT profession_id, rank_index, xp FROM character_professions WHERE character_id = $1
	`, charID)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to query professions")
		return
	}
	defer rows.Close()
	for rows.Next() {
		var pid string
		var rankIdx, xp int
		if err := rows.Scan(&pid, &rankIdx, &xp); err == nil {
			profs[pid] = map[string]any{"rank_index": rankIdx, "xp": xp}
		}
	}

	nodes := []map[string]any{}
	nrows, err := tx.QueryContext(r.Context(), `
		SELECT node_id, available_at <= NOW(), COALESCE(locked_by_character_id, 0),
		       GREATEST(0, EXTRACT(EPOCH FROM (available_at - NOW()))::int)
		FROM gathering_node_states
	`)
	if err == nil {
		defer nrows.Close()
		for nrows.Next() {
			var nid string
			var avail bool
			var lockedBy, remSec int
			if err := nrows.Scan(&nid, &avail, &lockedBy, &remSec); err == nil {
				nodes = append(nodes, map[string]any{
					"node_id":       nid,
					"available":     avail,
					"locked_by":     lockedBy,
					"respawn_in_s":  remSec,
				})
			}
		}
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"professions": profs, "nodes": nodes})
}

func (s *Service) gatherStart(w http.ResponseWriter, r *http.Request, accountID, charID int, nodeID string, hasPos bool, px, pz float64) {
	nd, ok := GatheringNodes[nodeID]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "unknown gathering node")
		return
	}
	if _, err := s.verifyCharacterOwnership(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}
	if hasPos && Distance2D(px, pz, nd.PosX, nd.PosZ) > MaxGatherDistance {
		writeJSONError(w, http.StatusBadRequest, "too far from gathering node")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	if err := s.ensureProfessionsSeeded(r.Context(), tx, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if err := s.ensureNodesSeeded(r.Context(), tx); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	var curRank int
	if err := tx.QueryRowContext(r.Context(), `
		SELECT rank_index FROM character_professions WHERE character_id = $1 AND profession_id = $2
	`, charID, nd.ProfessionID).Scan(&curRank); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to verify profession rank")
		return
	}
	if curRank < nd.RequiredRank {
		writeJSONError(w, http.StatusBadRequest, "profession rank too low for this resource")
		return
	}

	var availAt time.Time
	var lockedBy sql.NullInt64
	var lockExp sql.NullTime
	if err := tx.QueryRowContext(r.Context(), `
		SELECT available_at, locked_by_character_id, lock_expires_at
		FROM gathering_node_states WHERE node_id = $1 FOR UPDATE
	`, nodeID).Scan(&availAt, &lockedBy, &lockExp); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to lock gathering node")
		return
	}

	now := time.Now()
	if availAt.After(now) {
		writeJSONError(w, http.StatusConflict, "resource node is depleted and respawning")
		return
	}
	if lockedBy.Valid && lockedBy.Int64 != int64(charID) && lockExp.Valid && lockExp.Time.After(now) {
		writeJSONError(w, http.StatusConflict, "another adventurer is currently gathering this node")
		return
	}

	if _, err := tx.ExecContext(r.Context(), `
		UPDATE gathering_node_states
		SET locked_by_character_id = $1, lock_expires_at = NOW() + INTERVAL '10 seconds', updated_at = NOW()
		WHERE node_id = $2
	`, charID, nodeID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to acquire gathering lock")
		return
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "node_id": nodeID})
}

func (s *Service) gatherComplete(w http.ResponseWriter, r *http.Request, accountID, charID int, nodeID string) {
	nd, ok := GatheringNodes[nodeID]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "unknown gathering node")
		return
	}
	if _, err := s.verifyCharacterOwnership(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var availAt time.Time
	var lockedBy sql.NullInt64
	if err := tx.QueryRowContext(r.Context(), `
		SELECT available_at, locked_by_character_id FROM gathering_node_states WHERE node_id = $1 FOR UPDATE
	`, nodeID).Scan(&availAt, &lockedBy); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "node state missing")
		return
	}
	if availAt.After(time.Now()) {
		writeJSONError(w, http.StatusConflict, "resource node already depleted")
		return
	}
	if !lockedBy.Valid || lockedBy.Int64 != int64(charID) {
		writeJSONError(w, http.StatusConflict, "gathering lock is not held by this character")
		return
	}

	qty := nd.MinYield
	if err := grantItemTx(r.Context(), tx, charID, nd.ResourceItemID, qty); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}

	var curXP, curRank int
	if err := tx.QueryRowContext(r.Context(), `
		SELECT xp, rank_index FROM character_professions WHERE character_id = $1 AND profession_id = $2 FOR UPDATE
	`, charID, nd.ProfessionID).Scan(&curXP, &curRank); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "profession record missing")
		return
	}
	newXP := curXP + nd.XPRate
	newRank := ComputeRankFromXP(newXP)
	if _, err := tx.ExecContext(r.Context(), `
		UPDATE character_professions SET xp = $1, rank_index = $2, updated_at = NOW()
		WHERE character_id = $3 AND profession_id = $4
	`, newXP, newRank, charID, nd.ProfessionID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update profession XP")
		return
	}

	if _, err := tx.ExecContext(r.Context(), `
		UPDATE gathering_node_states
		SET available_at = NOW() + ($1 || ' seconds')::interval,
		    locked_by_character_id = NULL, lock_expires_at = NULL, updated_at = NOW()
		WHERE node_id = $2
	`, strconv.Itoa(nd.RespawnSec), nodeID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to deplete gathering node")
		return
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"ok":            true,
		"node_id":       nodeID,
		"item_id":       nd.ResourceItemID,
		"quantity":      qty,
		"profession_id": nd.ProfessionID,
		"xp":            newXP,
		"rank_index":    newRank,
		"ranked_up":     newRank > curRank,
		"respawn_sec":   nd.RespawnSec,
	})
}

func (s *Service) gatherCancel(w http.ResponseWriter, r *http.Request, accountID, charID int, nodeID string) {
	if _, err := s.verifyCharacterOwnership(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `
		UPDATE gathering_node_states
		SET locked_by_character_id = NULL, lock_expires_at = NULL, updated_at = NOW()
		WHERE node_id = $1 AND locked_by_character_id = $2
	`, nodeID, charID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) craftItem(w http.ResponseWriter, r *http.Request, accountID, charID int, recipeID, stationID, requestID string) {
	rec, ok := Recipes[recipeID]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "unknown recipe")
		return
	}
	if rec.StationID != stationID {
		writeJSONError(w, http.StatusBadRequest, "wrong crafting station for this recipe")
		return
	}
	charLevel, err := s.verifyCharacterOwnership(r.Context(), accountID, charID)
	if err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}
	if charLevel < rec.RequiredLevel {
		writeJSONError(w, http.StatusBadRequest, "character level too low for recipe")
		return
	}
	if strings.TrimSpace(requestID) == "" {
		requestID = newUUID()
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	if err := s.ensureProfessionsSeeded(r.Context(), tx, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	// Idempotency check to block duplicate/simultaneous crafting requests
	var existingID int64
	if err := tx.QueryRowContext(r.Context(), `
		SELECT id FROM crafting_transactions WHERE character_id = $1 AND request_id = $2
	`, charID, requestID).Scan(&existingID); err == nil {
		writeJSONError(w, http.StatusConflict, "duplicate crafting request")
		return
	}

	var curXP, curRank int
	if err := tx.QueryRowContext(r.Context(), `
		SELECT xp, rank_index FROM character_professions WHERE character_id = $1 AND profession_id = $2 FOR UPDATE
	`, charID, rec.ProfessionID).Scan(&curXP, &curRank); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "profession record missing")
		return
	}
	if curRank < rec.RequiredRank {
		writeJSONError(w, http.StatusBadRequest, "profession rank too low for this recipe")
		return
	}

	for _, mat := range rec.Materials {
		if err := consumeMaterialTx(r.Context(), tx, charID, mat.ItemID, mat.Quantity); err != nil {
			writeJSONError(w, http.StatusBadRequest, "insufficient materials")
			return
		}
	}

	if err := grantItemTx(r.Context(), tx, charID, rec.OutputItemID, rec.OutputQuantity); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}

	newXP := curXP + rec.XPReward
	newRank := ComputeRankFromXP(newXP)
	if _, err := tx.ExecContext(r.Context(), `
		UPDATE character_professions SET xp = $1, rank_index = $2, updated_at = NOW()
		WHERE character_id = $3 AND profession_id = $4
	`, newXP, newRank, charID, rec.ProfessionID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update profession XP")
		return
	}

	if _, err := tx.ExecContext(r.Context(), `
		INSERT INTO crafting_transactions (character_id, request_id, recipe_id, station_id, output_item_id, quantity, xp_awarded)
		VALUES ($1, $2, $3, $4, $5, $6, $7)
	`, charID, requestID, rec.RecipeID, stationID, rec.OutputItemID, rec.OutputQuantity, rec.XPReward); err != nil {
		writeJSONError(w, http.StatusConflict, "duplicate crafting request")
		return
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"ok":            true,
		"recipe_id":     rec.RecipeID,
		"item_id":       rec.OutputItemID,
		"quantity":      rec.OutputQuantity,
		"profession_id": rec.ProfessionID,
		"xp":            newXP,
		"rank_index":    newRank,
		"ranked_up":     newRank > curRank,
	})
}

func (s *Service) verifyCharacterOwnership(ctx context.Context, accountID, charID int) (int, error) {
	var lv int
	err := s.DB.QueryRowContext(ctx, `
		SELECT level FROM characters WHERE id = $1 AND account_id = $2
	`, charID, accountID).Scan(&lv)
	return lv, err
}

func consumeMaterialTx(ctx context.Context, tx *sql.Tx, charID int, itemID string, qtyNeeded int) error {
	rows, err := tx.QueryContext(ctx, `
		SELECT id, quantity FROM character_inventory
		WHERE character_id = $1 AND item_id = $2
		ORDER BY slot_index ASC FOR UPDATE
	`, charID, itemID)
	if err != nil {
		return err
	}
	type rowEntry struct {
		id  int
		qty int
	}
	var list []rowEntry
	total := 0
	for rows.Next() {
		var r rowEntry
		if err := rows.Scan(&r.id, &r.qty); err == nil {
			list = append(list, r)
			total += r.qty
		}
	}
	rows.Close()
	if total < qtyNeeded {
		return sql.ErrNoRows
	}
	rem := qtyNeeded
	for _, r := range list {
		if rem <= 0 {
			break
		}
		if r.qty <= rem {
			if _, err := tx.ExecContext(ctx, `DELETE FROM character_inventory WHERE id = $1`, r.id); err != nil {
				return err
			}
			rem -= r.qty
		} else {
			if _, err := tx.ExecContext(ctx, `UPDATE character_inventory SET quantity = $1 WHERE id = $2`, r.qty-rem, r.id); err != nil {
				return err
			}
			rem = 0
		}
	}
	return nil
}

func grantItemTx(ctx context.Context, tx *sql.Tx, charID int, itemID string, qty int) error {
	def, ok := inventory.ItemCatalog[itemID]
	if !ok {
		return errString("unknown item")
	}
	rem := qty
	if def.MaxStack > 1 {
		rows, err := tx.QueryContext(ctx, `
			SELECT id, quantity FROM character_inventory
			WHERE character_id = $1 AND item_id = $2 AND quantity < $3
			ORDER BY slot_index ASC FOR UPDATE
		`, charID, itemID, def.MaxStack)
		if err != nil {
			return err
		}
		type stRow struct {
			id  int
			qty int
		}
		var stacks []stRow
		for rows.Next() {
			var sr stRow
			if err := rows.Scan(&sr.id, &sr.qty); err == nil {
				stacks = append(stacks, sr)
			}
		}
		rows.Close()
		for _, sr := range stacks {
			if rem <= 0 {
				break
			}
			space := def.MaxStack - sr.qty
			add := rem
			if add > space {
				add = space
			}
			if _, err := tx.ExecContext(ctx, `UPDATE character_inventory SET quantity = $1 WHERE id = $2`, sr.qty+add, sr.id); err != nil {
				return err
			}
			rem -= add
		}
	}

	if rem <= 0 {
		return nil
	}

	used := map[int]bool{}
	urows, err := tx.QueryContext(ctx, `SELECT slot_index FROM character_inventory WHERE character_id = $1 FOR UPDATE`, charID)
	if err != nil {
		return err
	}
	for urows.Next() {
		var sidx int
		if err := urows.Scan(&sidx); err == nil {
			used[sidx] = true
		}
	}
	urows.Close()

	for slot := 0; slot < InventoryCapacity && rem > 0; slot++ {
		if used[slot] {
			continue
		}
		put := rem
		if put > def.MaxStack {
			put = def.MaxStack
		}
		if _, err := tx.ExecContext(ctx, `
			INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, instance_uuid, enhancement_level)
			VALUES ($1, $2, $3, $4, $5, 0)
		`, charID, slot, itemID, put, newUUID()); err != nil {
			return err
		}
		rem -= put
	}

	if rem > 0 {
		return errString("inventory is full")
	}
	return nil
}

type errString string

func (e errString) Error() string { return string(e) }

func newUUID() string {
	b := make([]byte, 16)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
