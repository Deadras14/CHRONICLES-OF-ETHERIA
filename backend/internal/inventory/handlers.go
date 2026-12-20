package inventory

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/inventory", s.routeHandler)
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
		s.getInventory(w, r, ident.AccountID, charID)
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int    `json:"character_id"`
		SlotIndex   int    `json:"slot_index"`
		EquipSlot   string `json:"equip_slot"`
		ItemID      string `json:"item_id"`
		Quantity    int    `json:"quantity"`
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
	case "equip":
		s.equipItem(w, r, ident.AccountID, body.CharacterID, body.SlotIndex, body.EquipSlot)
	case "unequip":
		s.unequipItem(w, r, ident.AccountID, body.CharacterID, body.EquipSlot)
	case "use":
		s.useConsumable(w, r, ident.AccountID, body.CharacterID, body.SlotIndex)
	case "grant":
		qty := body.Quantity
		if qty <= 0 {
			qty = 1
		}
		s.grantItem(w, r, ident.AccountID, body.CharacterID, body.ItemID, qty)
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown inventory action")
	}
}

func (s *Service) getInventory(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	var classID string
	var level int
	err := s.DB.QueryRowContext(r.Context(),
		`SELECT class_id, level FROM characters WHERE id = $1 AND account_id = $2`,
		charID, accountID,
	).Scan(&classID, &level)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	invRows, err := s.DB.QueryContext(r.Context(),
		`SELECT slot_index, item_id, quantity FROM character_inventory WHERE character_id = $1 ORDER BY slot_index ASC`,
		charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer invRows.Close()

	items := []map[string]any{}
	for invRows.Next() {
		var slotIdx, qty int
		var itemID string
		if err := invRows.Scan(&slotIdx, &itemID, &qty); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		items = append(items, map[string]any{"slot_index": slotIdx, "item_id": itemID, "quantity": qty})
	}

	eqRows, err := s.DB.QueryContext(r.Context(),
		`SELECT slot_name, item_id FROM character_equipment WHERE character_id = $1`,
		charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer eqRows.Close()

	equipped := map[string]string{}
	for eqRows.Next() {
		var slotName, itemID string
		if err := eqRows.Scan(&slotName, &itemID); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		equipped[slotName] = itemID
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"character_id": charID,
		"capacity":     DefaultInventoryCapacity,
		"items":        items,
		"equipped":     equipped,
	})
}

func (s *Service) equipItem(w http.ResponseWriter, r *http.Request, accountID, charID, slotIndex int, targetSlot string) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var classID string
	var level int
	err = tx.QueryRowContext(r.Context(),
		`SELECT class_id, level FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE`,
		charID, accountID,
	).Scan(&classID, &level)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	var itemID string
	var qty int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, quantity FROM character_inventory WHERE character_id = $1 AND slot_index = $2 FOR UPDATE`,
		charID, slotIndex,
	).Scan(&itemID, &qty)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "inventory slot is empty")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	def, ok := ItemCatalog[itemID]
	if !ok || def.EquipSlot == "" {
		writeJSONError(w, http.StatusBadRequest, "item cannot be equipped")
		return
	}
	if level < def.MinLevel {
		writeJSONError(w, http.StatusBadRequest, "character level too low")
		return
	}
	if !IsClassAllowed(def, classID) {
		writeJSONError(w, http.StatusBadRequest, "class cannot equip this item")
		return
	}

	slot := def.EquipSlot
	if (slot == "ring_1" || slot == "ring_2") && (targetSlot == "ring_1" || targetSlot == "ring_2") {
		slot = targetSlot
	}
	if !ValidEquipSlots[slot] {
		writeJSONError(w, http.StatusBadRequest, "invalid equipment slot")
		return
	}

	var prevEquipped string
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id FROM character_equipment WHERE character_id = $1 AND slot_name = $2 FOR UPDATE`,
		charID, slot,
	).Scan(&prevEquipped)

	if err == nil {
		// Swap: replace inventory slot with previously equipped item
		_, err = tx.ExecContext(r.Context(),
			`UPDATE character_inventory SET item_id = $1, quantity = 1 WHERE character_id = $2 AND slot_index = $3`,
			prevEquipped, charID, slotIndex,
		)
	} else if err == sql.ErrNoRows {
		_, err = tx.ExecContext(r.Context(),
			`DELETE FROM character_inventory WHERE character_id = $1 AND slot_index = $2`,
			charID, slotIndex,
		)
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	_, err = tx.ExecContext(r.Context(),
		`INSERT INTO character_equipment (character_id, slot_name, item_id)
		 VALUES ($1, $2, $3)
		 ON CONFLICT (character_id, slot_name)
		 DO UPDATE SET item_id = EXCLUDED.item_id, equipped_at = NOW()`,
		charID, slot, itemID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"equipped_slot": slot, "item_id": itemID})
}

func (s *Service) unequipItem(w http.ResponseWriter, r *http.Request, accountID, charID int, slot string) {
	if !ValidEquipSlots[slot] {
		writeJSONError(w, http.StatusBadRequest, "invalid equipment slot")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var ownerID int
	if err := tx.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, charID).Scan(&ownerID); err != nil || ownerID != accountID {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}

	var itemID string
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id FROM character_equipment WHERE character_id = $1 AND slot_name = $2 FOR UPDATE`,
		charID, slot,
	).Scan(&itemID)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "nothing equipped in slot")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	freeSlot, ok := findFreeInventorySlot(tx, r, charID)
	if !ok {
		writeJSONError(w, http.StatusConflict, "inventory is full")
		return
	}

	if _, err := tx.ExecContext(r.Context(), `DELETE FROM character_equipment WHERE character_id = $1 AND slot_name = $2`, charID, slot); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO character_inventory (character_id, slot_index, item_id, quantity) VALUES ($1, $2, $3, 1)`, charID, freeSlot, itemID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"unequipped_slot": slot, "slot_index": freeSlot, "item_id": itemID})
}

func (s *Service) useConsumable(w http.ResponseWriter, r *http.Request, accountID, charID, slotIndex int) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var ownerID int
	if err := tx.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, charID).Scan(&ownerID); err != nil || ownerID != accountID {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}

	var itemID string
	var qty int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, quantity FROM character_inventory WHERE character_id = $1 AND slot_index = $2 FOR UPDATE`,
		charID, slotIndex,
	).Scan(&itemID, &qty)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "inventory slot is empty")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	def, ok := ItemCatalog[itemID]
	if !ok || def.Category != "consumable" {
		writeJSONError(w, http.StatusBadRequest, "item is not consumable")
		return
	}

	if qty > 1 {
		_, err = tx.ExecContext(r.Context(), `UPDATE character_inventory SET quantity = quantity - 1 WHERE character_id = $1 AND slot_index = $2`, charID, slotIndex)
	} else {
		_, err = tx.ExecContext(r.Context(), `DELETE FROM character_inventory WHERE character_id = $1 AND slot_index = $2`, charID, slotIndex)
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"item_id":    itemID,
		"remaining":  qty - 1,
		"heal_hp":    def.HealHP,
		"heal_sp":    def.HealSP,
	})
}

func (s *Service) grantItem(w http.ResponseWriter, r *http.Request, accountID, charID int, itemID string, quantity int) {
	def, ok := ItemCatalog[itemID]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "unknown item_id")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var ownerID int
	if err := tx.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, charID).Scan(&ownerID); err != nil || ownerID != accountID {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}

	if def.MaxStack > 1 {
		var existingSlot, existingQty int
		err := tx.QueryRowContext(r.Context(),
			`SELECT slot_index, quantity FROM character_inventory WHERE character_id = $1 AND item_id = $2 AND quantity < $3 ORDER BY slot_index ASC LIMIT 1 FOR UPDATE`,
			charID, itemID, def.MaxStack,
		).Scan(&existingSlot, &existingQty)
		if err == nil && existingQty+quantity <= def.MaxStack {
			if _, err := tx.ExecContext(r.Context(), `UPDATE character_inventory SET quantity = quantity + $1 WHERE character_id = $2 AND slot_index = $3`, quantity, charID, existingSlot); err != nil {
				writeJSONError(w, http.StatusInternalServerError, "database error")
				return
			}
			if err := tx.Commit(); err != nil {
				writeJSONError(w, http.StatusInternalServerError, "database error")
				return
			}
			writeJSON(w, http.StatusOK, map[string]any{"slot_index": existingSlot, "item_id": itemID, "quantity": existingQty + quantity})
			return
		}
	}

	freeSlot, ok := findFreeInventorySlot(tx, r, charID)
	if !ok {
		writeJSONError(w, http.StatusConflict, "inventory is full")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO character_inventory (character_id, slot_index, item_id, quantity) VALUES ($1, $2, $3, $4)`, charID, freeSlot, itemID, quantity); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"slot_index": freeSlot, "item_id": itemID, "quantity": quantity})
}

func findFreeInventorySlot(tx *sql.Tx, r *http.Request, charID int) (int, bool) {
	rows, err := tx.QueryContext(r.Context(), `SELECT slot_index FROM character_inventory WHERE character_id = $1`, charID)
	if err != nil {
		return 0, false
	}
	defer rows.Close()
	used := map[int]bool{}
	for rows.Next() {
		var idx int
		if err := rows.Scan(&idx); err == nil {
			used[idx] = true
		}
	}
	for i := 0; i < DefaultInventoryCapacity; i++ {
		if !used[i] {
			return i, true
		}
	}
	return 0, false
}

func writeJSON(w http.ResponseWriter, code int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, code int, msg string) {
	writeJSON(w, code, map[string]string{"error": msg})
}
