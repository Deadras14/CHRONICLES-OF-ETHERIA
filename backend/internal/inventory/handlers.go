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
		CharacterID   int    `json:"character_id"`
		SlotIndex     int    `json:"slot_index"`
		EquipSlot     string `json:"equip_slot"`
		ItemID        string `json:"item_id"`
		Quantity      int    `json:"quantity"`
		UseProtection bool   `json:"use_protection"`
		UseLucky      bool   `json:"use_lucky"`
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
	case "enhance":
		s.enhanceItem(w, r, ident.AccountID, body.CharacterID, body.SlotIndex, body.EquipSlot, body.UseProtection, body.UseLucky)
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
		`SELECT slot_index, item_id, quantity, instance_uuid::text, enhancement_level FROM character_inventory WHERE character_id = $1 ORDER BY slot_index ASC`,
		charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer invRows.Close()

	items := []map[string]any{}
	for invRows.Next() {
		var slotIdx, qty, enhLvl int
		var itemID, instID string
		if err := invRows.Scan(&slotIdx, &itemID, &qty, &instID, &enhLvl); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		items = append(items, map[string]any{
			"slot_index": slotIdx, "item_id": itemID, "quantity": qty,
			"instance_id": instID, "enhancement_level": enhLvl,
		})
	}

	eqRows, err := s.DB.QueryContext(r.Context(),
		`SELECT slot_name, item_id, instance_uuid::text, enhancement_level FROM character_equipment WHERE character_id = $1`,
		charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer eqRows.Close()

	equipped := map[string]any{}
	for eqRows.Next() {
		var slotName, itemID, instID string
		var enhLvl int
		if err := eqRows.Scan(&slotName, &itemID, &instID, &enhLvl); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		equipped[slotName] = map[string]any{
			"item_id": itemID, "instance_id": instID, "enhancement_level": enhLvl,
		}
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

	var itemID, instUUID string
	var qty, enhLvl int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, quantity, instance_uuid::text, enhancement_level FROM character_inventory WHERE character_id = $1 AND slot_index = $2 FOR UPDATE`,
		charID, slotIndex,
	).Scan(&itemID, &qty, &instUUID, &enhLvl)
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

	var prevEquipped, prevUUID string
	var prevEnh int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, instance_uuid::text, enhancement_level FROM character_equipment WHERE character_id = $1 AND slot_name = $2 FOR UPDATE`,
		charID, slot,
	).Scan(&prevEquipped, &prevUUID, &prevEnh)

	if err == nil {
		// Swap: replace inventory slot with previously equipped item
		_, err = tx.ExecContext(r.Context(),
			`UPDATE character_inventory SET item_id = $1, quantity = 1, instance_uuid = $2::uuid, enhancement_level = $3 WHERE character_id = $4 AND slot_index = $5`,
			prevEquipped, prevUUID, prevEnh, charID, slotIndex,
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
		`INSERT INTO character_equipment (character_id, slot_name, item_id, instance_uuid, enhancement_level)
		 VALUES ($1, $2, $3, $4::uuid, $5)
		 ON CONFLICT (character_id, slot_name)
		 DO UPDATE SET item_id = EXCLUDED.item_id, instance_uuid = EXCLUDED.instance_uuid, enhancement_level = EXCLUDED.enhancement_level, equipped_at = NOW()`,
		charID, slot, itemID, instUUID, enhLvl,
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

	var itemID, eqUUID string
	var eqEnh int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, instance_uuid::text, enhancement_level FROM character_equipment WHERE character_id = $1 AND slot_name = $2 FOR UPDATE`,
		charID, slot,
	).Scan(&itemID, &eqUUID, &eqEnh)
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
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, instance_uuid, enhancement_level) VALUES ($1, $2, $3, 1, $4::uuid, $5)`, charID, freeSlot, itemID, eqUUID, eqEnh); err != nil {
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

	var itemID, instUUID string
	var qty, enhLvl int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, quantity, instance_uuid::text, enhancement_level FROM character_inventory WHERE character_id = $1 AND slot_index = $2 FOR UPDATE`,
		charID, slotIndex,
	).Scan(&itemID, &qty, &instUUID, &enhLvl)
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
	// Direct item grants are an administrative action: a normal player must never be able
	// to mint arbitrary catalog items for themselves. Role is read from the database only.
	var role string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&role); err != nil ||
		(role != "game_master" && role != "developer") {
		writeJSONError(w, http.StatusForbidden, "item grants require a server-verified GM or Developer role")
		return
	}
	if quantity <= 0 || quantity > 999 {
		writeJSONError(w, http.StatusBadRequest, "invalid quantity")
		return
	}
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

func (s *Service) enhanceItem(w http.ResponseWriter, r *http.Request, accountID, charID, slotIndex int, equipSlot string, useProtection, useLucky bool) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var charGold int64
	err = tx.QueryRowContext(r.Context(),
		`SELECT gold FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE`,
		charID, accountID,
	).Scan(&charGold)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	var itemID, instUUID string
	var enhLvl int
	if equipSlot != "" {
		if !ValidEquipSlots[equipSlot] {
			writeJSONError(w, http.StatusBadRequest, "invalid equipment slot")
			return
		}
		err = tx.QueryRowContext(r.Context(),
			`SELECT item_id, instance_uuid::text, enhancement_level FROM character_equipment WHERE character_id = $1 AND slot_name = $2 FOR UPDATE`,
			charID, equipSlot,
		).Scan(&itemID, &instUUID, &enhLvl)
	} else {
		err = tx.QueryRowContext(r.Context(),
			`SELECT item_id, instance_uuid::text, enhancement_level FROM character_inventory WHERE character_id = $1 AND slot_index = $2 FOR UPDATE`,
			charID, slotIndex,
		).Scan(&itemID, &instUUID, &enhLvl)
	}
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "target equipment not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	def, ok := ItemCatalog[itemID]
	if !ok || def.EquipSlot == "" {
		writeJSONError(w, http.StatusBadRequest, "item cannot be enhanced")
		return
	}
	if enhLvl >= MaxEnhancementLevel {
		writeJSONError(w, http.StatusConflict, "equipment is already at maximum +10 enhancement")
		return
	}

	tier := EnhancementTable[enhLvl+1]
	if charGold < tier.GoldCost {
		writeJSONError(w, http.StatusBadRequest, "insufficient gold")
		return
	}

	if !consumeMaterialTx(tx, r, charID, "mat_enhance_stone", tier.StonesRequired) {
		writeJSONError(w, http.StatusBadRequest, "insufficient Etheria Enhancement Stones")
		return
	}
	if useProtection && !consumeMaterialTx(tx, r, charID, "mat_protect_stone", 1) {
		writeJSONError(w, http.StatusBadRequest, "missing Enhancement Protection Stone")
		return
	}
	if useLucky && !consumeMaterialTx(tx, r, charID, "mat_lucky_charm", 1) {
		writeJSONError(w, http.StatusBadRequest, "missing Lucky Enhancement Charm")
		return
	}

	newLevel, succeeded, validRoll := RollEnhancementAttempt(enhLvl, useProtection, useLucky)
	if !validRoll {
		writeJSONError(w, http.StatusBadRequest, "enhancement roll invalid")
		return
	}

	if _, err := tx.ExecContext(r.Context(), `UPDATE characters SET gold = gold - $1 WHERE id = $2`, tier.GoldCost, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if equipSlot != "" {
		_, err = tx.ExecContext(r.Context(), `UPDATE character_equipment SET enhancement_level = $1 WHERE character_id = $2 AND slot_name = $3`, newLevel, charID, equipSlot)
	} else {
		_, err = tx.ExecContext(r.Context(), `UPDATE character_inventory SET enhancement_level = $1 WHERE character_id = $2 AND slot_index = $3`, newLevel, charID, slotIndex)
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	_, err = tx.ExecContext(r.Context(),
		`INSERT INTO character_enhancement_history (character_id, instance_uuid, item_id, from_level, to_level, succeeded, used_protection, used_lucky, gold_spent)
		 VALUES ($1, $2::uuid, $3, $4, $5, $6, $7, $8, $9)`,
		charID, instUUID, itemID, enhLvl, newLevel, succeeded, useProtection, useLucky, tier.GoldCost,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"item_id":           itemID,
		"instance_id":       instUUID,
		"from_level":        enhLvl,
		"enhancement_level": newLevel,
		"succeeded":         succeeded,
		"gold_remaining":    charGold - tier.GoldCost,
	})
}

func consumeMaterialTx(tx *sql.Tx, r *http.Request, charID int, itemID string, needed int) bool {
	rows, err := tx.QueryContext(r.Context(),
		`SELECT slot_index, quantity FROM character_inventory WHERE character_id = $1 AND item_id = $2 ORDER BY slot_index ASC FOR UPDATE`,
		charID, itemID,
	)
	if err != nil {
		return false
	}
	type slotQty struct {
		slot int
		qty  int
	}
	var stacks []slotQty
	total := 0
	for rows.Next() {
		var s, q int
		if err := rows.Scan(&s, &q); err == nil {
			stacks = append(stacks, slotQty{slot: s, qty: q})
			total += q
		}
	}
	rows.Close()
	if total < needed {
		return false
	}
	rem := needed
	for _, st := range stacks {
		if rem <= 0 {
			break
		}
		take := rem
		if st.qty < take {
			take = st.qty
		}
		if take == st.qty {
			if _, err := tx.ExecContext(r.Context(), `DELETE FROM character_inventory WHERE character_id = $1 AND slot_index = $2`, charID, st.slot); err != nil {
				return false
			}
		} else {
			if _, err := tx.ExecContext(r.Context(), `UPDATE character_inventory SET quantity = quantity - $1 WHERE character_id = $2 AND slot_index = $3`, take, charID, st.slot); err != nil {
				return false
			}
		}
		rem -= take
	}
	return rem == 0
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
