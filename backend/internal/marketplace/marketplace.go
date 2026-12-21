package marketplace

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"strconv"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
	"chronicles-backend/backend/internal/inventory"
)

const (
	MinUnitPrice             int64   = 1
	MaxUnitPrice             int64   = 100_000_000
	MaxActiveListingsPerChar int     = 20
	MarketplaceFeeRate       float64 = 0.05 // 5% configurable gold sink
	MaxInventorySlots        int     = inventory.DefaultInventoryCapacity
)

// Non-tradeable prefixes/items (quest items, GM/developer-only items, bound items).
func IsItemTradeable(itemID, category string) bool {
	id := strings.ToLower(strings.TrimSpace(itemID))
	cat := strings.ToLower(strings.TrimSpace(category))
	if id == "" || cat == "quest" || strings.HasPrefix(id, "qst_") || strings.HasPrefix(id, "gm_") || strings.HasPrefix(id, "dev_") {
		return false
	}
	return true
}

func ComputeFeeAndProceeds(totalPrice int64) (int64, int64) {
	if totalPrice <= 0 {
		return 0, 0
	}
	fee := int64(math.Floor(float64(totalPrice) * MarketplaceFeeRate))
	if fee < 0 {
		fee = 0
	}
	return fee, totalPrice - fee
}

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/marketplace/listings", s.browseListingsHandler)
	mux.HandleFunc("/api/marketplace/list", s.createListingHandler)
	mux.HandleFunc("/api/marketplace/buy", s.buyListingHandler)
	mux.HandleFunc("/api/marketplace/cancel", s.cancelListingHandler)
	mux.HandleFunc("/api/marketplace/history", s.historyHandler)
}

func (s *Service) authAcct(r *http.Request) (int, bool) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		return 0, false
	}
	return ident.AccountID, true
}

func (s *Service) ownsChar(ctx context.Context, acctID, charID int) bool {
	var c int
	_ = s.DB.QueryRowContext(ctx, `SELECT COUNT(*) FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`, charID, acctID).Scan(&c)
	return c > 0
}

func findFreeSlotTx(ctx context.Context, tx *sql.Tx, charID int) (int, error) {
	rows, err := tx.QueryContext(ctx, `SELECT slot_index FROM character_inventory WHERE character_id = $1 FOR UPDATE`, charID)
	if err != nil {
		return -1, err
	}
	defer rows.Close()
	used := map[int]bool{}
	for rows.Next() {
		var si int
		if rows.Scan(&si) == nil {
			used[si] = true
		}
	}
	for i := 0; i < MaxInventorySlots; i++ {
		if !used[i] {
			return i, nil
		}
	}
	return -1, fmt.Errorf("inventory full")
}

func (s *Service) browseListingsHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	q := strings.TrimSpace(r.URL.Query().Get("q"))
	cat := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("category")))
	rar := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("rarity")))
	minLv, _ := strconv.Atoi(r.URL.Query().Get("min_level"))
	sellerCID, _ := strconv.Atoi(r.URL.Query().Get("seller_character_id"))
	sortBy := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("sort")))

	orderSQL := "created_at DESC"
	switch sortBy {
	case "price_asc":
		orderSQL = "unit_price ASC, created_at DESC"
	case "price_desc":
		orderSQL = "unit_price DESC, created_at DESC"
	}

	args := []any{}
	conds := []string{"status = 'active'", "expires_at > NOW()"}
	if q != "" {
		args = append(args, "%"+strings.ToLower(q)+"%")
		conds = append(conds, fmt.Sprintf("LOWER(item_name) LIKE $%d", len(args)))
	}
	if cat != "" && cat != "all" {
		args = append(args, cat)
		conds = append(conds, fmt.Sprintf("LOWER(category) = $%d", len(args)))
	}
	if rar != "" && rar != "all" {
		args = append(args, rar)
		conds = append(conds, fmt.Sprintf("LOWER(rarity) = $%d", len(args)))
	}
	if minLv > 0 {
		args = append(args, minLv)
		conds = append(conds, fmt.Sprintf("min_level >= $%d", len(args)))
	}
	if sellerCID > 0 {
		args = append(args, sellerCID)
		conds = append(conds, fmt.Sprintf("seller_character_id = $%d", len(args)))
	}

	query := fmt.Sprintf(
		`SELECT id, seller_character_id, item_id, item_name, category, rarity, min_level, enhancement_level, quantity, unit_price, total_price, created_at, expires_at
		 FROM marketplace_listings WHERE %s ORDER BY %s LIMIT 100`,
		strings.Join(conds, " AND "), orderSQL,
	)
	rows, err := s.DB.QueryContext(r.Context(), query, args...)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not query listings")
		return
	}
	defer rows.Close()

	out := []map[string]any{}
	for rows.Next() {
		var id, unitP, totalP int64
		var sellerCID, mlv, enh, qty int
		var iid, iname, icat, irar string
		var createdAt, expiresAt time.Time
		if rows.Scan(&id, &sellerCID, &iid, &iname, &icat, &irar, &mlv, &enh, &qty, &unitP, &totalP, &createdAt, &expiresAt) == nil {
			out = append(out, map[string]any{
				"id": id, "seller_character_id": sellerCID, "item_id": iid, "item_name": iname,
				"category": icat, "rarity": irar, "min_level": mlv, "enhancement_level": enh,
				"quantity": qty, "unit_price": unitP, "total_price": totalP,
				"created_at": createdAt.UTC().Format(time.RFC3339), "expires_at": expiresAt.UTC().Format(time.RFC3339),
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"listings": out, "fee_rate": MarketplaceFeeRate})
}

func (s *Service) createListingHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAcct(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		SlotIndex   int    `json:"slot_index"`
		Quantity    int    `json:"quantity"`
		UnitPrice   int64  `json:"unit_price"`
		ItemName    string `json:"item_name"`
		Category    string `json:"category"`
		Rarity      string `json:"rarity"`
		MinLevel    int    `json:"min_level"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.Quantity <= 0 || body.UnitPrice < MinUnitPrice || body.UnitPrice > MaxUnitPrice {
		writeErr(w, http.StatusBadRequest, "invalid quantity or price")
		return
	}
	if !s.ownsChar(r.Context(), acctID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var activeCount int
	_ = tx.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM marketplace_listings WHERE seller_character_id = $1 AND status = 'active'`, body.CharacterID).Scan(&activeCount)
	if activeCount >= MaxActiveListingsPerChar {
		writeErr(w, http.StatusConflict, "maximum active listings reached")
		return
	}

	var itemID string
	var ownedQty, enhLv int
	err = tx.QueryRowContext(r.Context(),
		`SELECT item_id, quantity, enhancement_level FROM character_inventory WHERE character_id = $1 AND slot_index = $2 FOR UPDATE`,
		body.CharacterID, body.SlotIndex,
	).Scan(&itemID, &ownedQty, &enhLv)
	if err == sql.ErrNoRows {
		writeErr(w, http.StatusNotFound, "item slot not found")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "inventory lookup failed")
		return
	}
	if !IsItemTradeable(itemID, body.Category) {
		writeErr(w, http.StatusForbidden, "this item is not tradeable on the marketplace")
		return
	}
	if ownedQty < body.Quantity {
		writeErr(w, http.StatusBadRequest, "insufficient item quantity")
		return
	}

	// Lock/remove listed quantity from seller's inventory atomically
	if ownedQty == body.Quantity {
		_, err = tx.ExecContext(r.Context(), `DELETE FROM character_inventory WHERE character_id = $1 AND slot_index = $2`, body.CharacterID, body.SlotIndex)
	} else {
		_, err = tx.ExecContext(r.Context(), `UPDATE character_inventory SET quantity = quantity - $1 WHERE character_id = $2 AND slot_index = $3`, body.Quantity, body.CharacterID, body.SlotIndex)
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to lock inventory item")
		return
	}

	totalPrice := body.UnitPrice * int64(body.Quantity)
	iname := strings.TrimSpace(body.ItemName)
	if iname == "" {
		iname = itemID
	}
	icat := strings.ToLower(strings.TrimSpace(body.Category))
	if icat == "" {
		icat = "other"
	}
	irar := strings.ToLower(strings.TrimSpace(body.Rarity))
	if irar == "" {
		irar = "common"
	}
	if body.MinLevel < 1 {
		body.MinLevel = 1
	}

	var listingID int64
	err = tx.QueryRowContext(r.Context(),
		`INSERT INTO marketplace_listings (seller_account_id, seller_character_id, item_id, item_name, category, rarity, min_level, enhancement_level, quantity, unit_price, total_price, status)
		 VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, 'active') RETURNING id`,
		acctID, body.CharacterID, itemID, iname, icat, irar, body.MinLevel, enhLv, body.Quantity, body.UnitPrice, totalPrice,
	).Scan(&listingID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to create listing")
		return
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusCreated, map[string]any{"ok": true, "listing_id": listingID, "total_price": totalPrice})
}

func (s *Service) buyListingHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAcct(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	var body struct {
		BuyerCharacterID int   `json:"buyer_character_id"`
		ListingID        int64 `json:"listing_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.ownsChar(r.Context(), acctID, body.BuyerCharacterID) {
		writeErr(w, http.StatusNotFound, "buyer character not found")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	// Row-level FOR UPDATE lock prevents concurrent double-purchase of the same listing
	var sellerCID, qty, enhLv int
	var itemID, status string
	var totalPrice int64
	err = tx.QueryRowContext(r.Context(),
		`SELECT seller_character_id, item_id, quantity, enhancement_level, total_price, status
		 FROM marketplace_listings WHERE id = $1 FOR UPDATE`, body.ListingID,
	).Scan(&sellerCID, &itemID, &qty, &enhLv, &totalPrice, &status)
	if err == sql.ErrNoRows {
		writeErr(w, http.StatusNotFound, "listing not found")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "listing lookup failed")
		return
	}
	if status != "active" {
		writeErr(w, http.StatusConflict, "listing is no longer available")
		return
	}
	if sellerCID == body.BuyerCharacterID {
		writeErr(w, http.StatusBadRequest, "cannot purchase your own listing")
		return
	}

	var buyerGold int64
	if err := tx.QueryRowContext(r.Context(), `SELECT gold FROM characters WHERE id = $1 FOR UPDATE`, body.BuyerCharacterID).Scan(&buyerGold); err != nil {
		writeErr(w, http.StatusInternalServerError, "buyer gold lookup failed")
		return
	}
	if buyerGold < totalPrice {
		writeErr(w, http.StatusBadRequest, "insufficient gold")
		return
	}

	freeSlot, err := findFreeSlotTx(r.Context(), tx, body.BuyerCharacterID)
	if err != nil {
		writeErr(w, http.StatusConflict, "buyer inventory is full")
		return
	}

	fee, proceeds := ComputeFeeAndProceeds(totalPrice)
	if _, err := tx.ExecContext(r.Context(), `UPDATE characters SET gold = gold - $1 WHERE id = $2`, totalPrice, body.BuyerCharacterID); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to deduct buyer gold")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE characters SET gold = gold + $1 WHERE id = $2`, proceeds, sellerCID); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to credit seller proceeds")
		return
	}
	if _, err := tx.ExecContext(r.Context(),
		`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, enhancement_level) VALUES ($1, $2, $3, $4, $5)`,
		body.BuyerCharacterID, freeSlot, itemID, qty, enhLv,
	); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to transfer item to buyer")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE marketplace_listings SET status = 'sold', sold_at = NOW() WHERE id = $1`, body.ListingID); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to finalize listing")
		return
	}
	_, _ = tx.ExecContext(r.Context(),
		`INSERT INTO marketplace_transactions (listing_id, seller_character_id, buyer_character_id, item_id, quantity, total_price, fee_amount, seller_proceeds)
		 VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
		body.ListingID, sellerCID, body.BuyerCharacterID, itemID, qty, totalPrice, fee, proceeds,
	)

	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"ok": true, "listing_id": body.ListingID, "item_id": itemID, "quantity": qty,
		"total_price": totalPrice, "fee_amount": fee, "seller_proceeds": proceeds, "buyer_gold_remaining": buyerGold - totalPrice,
	})
}

func (s *Service) cancelListingHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAcct(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	var body struct {
		CharacterID int   `json:"character_id"`
		ListingID   int64 `json:"listing_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.ownsChar(r.Context(), acctID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var sellerCID, qty, enhLv int
	var itemID, status string
	err = tx.QueryRowContext(r.Context(),
		`SELECT seller_character_id, item_id, quantity, enhancement_level, status FROM marketplace_listings WHERE id = $1 FOR UPDATE`, body.ListingID,
	).Scan(&sellerCID, &itemID, &qty, &enhLv, &status)
	if err == sql.ErrNoRows {
		writeErr(w, http.StatusNotFound, "listing not found")
		return
	}
	if sellerCID != body.CharacterID {
		writeErr(w, http.StatusForbidden, "not the listing owner")
		return
	}
	if status != "active" {
		writeErr(w, http.StatusConflict, "only active listings can be cancelled")
		return
	}

	freeSlot, err := findFreeSlotTx(r.Context(), tx, body.CharacterID)
	if err != nil {
		writeErr(w, http.StatusConflict, "inventory full; free a slot to cancel listing")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE marketplace_listings SET status = 'cancelled' WHERE id = $1`, body.ListingID); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to cancel listing")
		return
	}
	if _, err := tx.ExecContext(r.Context(),
		`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, enhancement_level) VALUES ($1, $2, $3, $4, $5)`,
		body.CharacterID, freeSlot, itemID, qty, enhLv,
	); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to return item to inventory")
		return
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "listing_id": body.ListingID, "returned_slot": freeSlot})
}

func (s *Service) historyHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	acctID, ok := s.authAcct(r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "unauthorized")
		return
	}
	charID, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	if charID <= 0 || !s.ownsChar(r.Context(), acctID, charID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT id, listing_id, seller_character_id, buyer_character_id, item_id, quantity, total_price, fee_amount, seller_proceeds, created_at
		 FROM marketplace_transactions WHERE seller_character_id = $1 OR buyer_character_id = $1 ORDER BY created_at DESC LIMIT 50`, charID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not load history")
		return
	}
	defer rows.Close()
	txs := []map[string]any{}
	for rows.Next() {
		var id, lid, tot, fee, proc int64
		var scid, bcid, qty int
		var iid string
		var ts time.Time
		if rows.Scan(&id, &lid, &scid, &bcid, &iid, &qty, &tot, &fee, &proc, &ts) == nil {
			txs = append(txs, map[string]any{
				"id": id, "listing_id": lid, "role": func() string {
					if scid == charID {
						return "seller"
					}
					return "buyer"
				}(),
				"item_id": iid, "quantity": qty, "total_price": tot, "fee_amount": fee, "seller_proceeds": proc,
				"created_at": ts.UTC().Format(time.RFC3339),
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"transactions": txs})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
