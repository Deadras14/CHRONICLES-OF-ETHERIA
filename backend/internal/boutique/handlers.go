package boutique

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"io"
	"net/http"
	"os"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/f2p/policy", s.f2pPolicyHandler)
	mux.HandleFunc("/api/boutique/wallet", s.walletHandler)
	mux.HandleFunc("/api/boutique/catalog", s.catalogHandler)
	mux.HandleFunc("/api/boutique/transactions", s.transactionsHandler)
	mux.HandleFunc("/api/boutique/purchase", s.purchaseHandler)
	mux.HandleFunc("/api/boutique/equip", s.equipHandler)
	mux.HandleFunc("/api/boutique/preset", s.presetHandler)
	mux.HandleFunc("/api/boutique/order", s.orderHandler)
	mux.HandleFunc("/api/boutique/webhook", s.webhookHandler)
	mux.HandleFunc("/api/boutique/product-order", s.cosmeticOrderHandler)
	mux.HandleFunc("/api/boutique/product-webhook", s.cosmeticWebhookHandler)
	mux.HandleFunc("/api/boutique/season", s.seasonHandler)
	mux.HandleFunc("/api/boutique/admin/analytics", s.adminAnalyticsHandler)
}

func webhookSecret() string {
	sec := strings.TrimSpace(os.Getenv("BOUTIQUE_WEBHOOK_SECRET"))
	if sec == "" {
		sec = "sandbox-dev-webhook-secret-change-in-prod"
	}
	return sec
}

func ComputeWebhookSignature(payload []byte, secret string) string {
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write(payload)
	return hex.EncodeToString(mac.Sum(nil))
}

func randomHex(n int) string {
	b := make([]byte, n)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

func writeJSON(w http.ResponseWriter, code int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(v)
}

func writeErr(w http.ResponseWriter, code int, msg string) {
	writeJSON(w, code, map[string]any{"error": msg})
}

func (s *Service) ensureWalletTx(ctx context.Context, tx *sql.Tx, accountID int) (int64, int64, error) {
	if _, err := tx.ExecContext(ctx, `
		INSERT INTO premium_wallets (account_id, ether_gems, etherian_marks)
		VALUES ($1, 0, 0) ON CONFLICT (account_id) DO NOTHING
	`, accountID); err != nil {
		return 0, 0, err
	}
	var gems, marks int64
	err := tx.QueryRowContext(ctx, `
		SELECT ether_gems, etherian_marks FROM premium_wallets WHERE account_id = $1 FOR UPDATE
	`, accountID).Scan(&gems, &marks)
	return gems, marks, err
}

func (s *Service) walletHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	gems, marks, err := s.ensureWalletTx(r.Context(), tx, ident.AccountID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "wallet error")
		return
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{
		"account_id": ident.AccountID, "ether_gems": gems, "etherian_marks": marks,
	})
}

func (s *Service) ensureGMDevilWingsGrant(ctx context.Context, accountID int) {
	var role string
	if err := s.DB.QueryRowContext(ctx, `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&role); err != nil {
		return
	}
	r := strings.ToLower(strings.TrimSpace(role))
	if r != "gm" && r != "game_master" {
		return
	}
	res, err := s.DB.ExecContext(ctx, `
		INSERT INTO cosmetic_ownership (account_id, product_id, acquired_via)
		VALUES ($1, 'cosmetic_devil_wings', 'gm_grant')
		ON CONFLICT (account_id, product_id) DO NOTHING
	`, accountID)
	if err == nil {
		if aff, _ := res.RowsAffected(); aff > 0 {
			_, _ = s.DB.ExecContext(ctx, `
				INSERT INTO purchase_audit_logs (actor_account_id, action, target_id, details)
				VALUES ($1, 'gm_cosmetic_grant', 'cosmetic_devil_wings', '{"grant_type":"automatic_gm_unlock"}'::jsonb)
			`, accountID)
		}
	}
}

func (s *Service) catalogHandler(w http.ResponseWriter, r *http.Request) {
	if ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r); ok {
		s.ensureGMDevilWingsGrant(r.Context(), ident.AccountID)
	}
	products := make([]CosmeticProduct, 0, len(ProductCatalog))
	for _, p := range ProductCatalog {
		if p.Rarity == "" {
			p.Rarity = "Rare"
		}
		var dbPrice int64
		var dbAvail bool
		if err := s.DB.QueryRowContext(r.Context(), `
			SELECT price_amount, available FROM cosmetic_products WHERE product_id = $1
		`, p.ProductID).Scan(&dbPrice, &dbAvail); err == nil {
			p.Price = dbPrice
			p.Available = dbAvail
		}
		if p.Available {
			products = append(products, p)
		}
	}
	pkgs := make([]GemPackage, 0, len(GemPackages))
	for _, pk := range GemPackages {
		pkgs = append(pkgs, pk)
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"products": products, "packages": pkgs, "payment_mode": "sandbox", "providers": ListProviderInfos(),
	})
}

func (s *Service) transactionsHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(), `
		SELECT tx_id, currency_type, amount_delta, balance_after, reason, created_at
		FROM premium_wallet_transactions WHERE account_id = $1 ORDER BY created_at DESC LIMIT 50
	`, ident.AccountID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "query failed")
		return
	}
	defer rows.Close()
	txs := []map[string]any{}
	for rows.Next() {
		var tid, ctype, reason string
		var delta, bal int64
		var ts time.Time
		if rows.Scan(&tid, &ctype, &delta, &bal, &reason, &ts) == nil {
			txs = append(txs, map[string]any{
				"tx_id": tid, "currency": ctype, "delta": delta, "balance_after": bal, "reason": reason, "created_at": ts,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"transactions": txs})
}

func (s *Service) purchaseHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	var body struct {
		ProductID      string `json:"product_id"`
		CharacterID    int    `json:"character_id"`
		IdempotencyKey string `json:"idempotency_key"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil || body.ProductID == "" {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	prod, okProd := ProductCatalog[body.ProductID]
	if !okProd || !prod.Available {
		writeErr(w, http.StatusBadRequest, "product unavailable")
		return
	}
	if body.IdempotencyKey == "" {
		body.IdempotencyKey = "pur_" + randomHex(12)
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	// Class compatibility check if character_id supplied
	if body.CharacterID > 0 {
		var owner int
		var cls string
		if err := tx.QueryRowContext(r.Context(), `SELECT account_id, class_id FROM characters WHERE id = $1`, body.CharacterID).Scan(&owner, &cls); err != nil || owner != ident.AccountID {
			writeErr(w, http.StatusForbidden, "character not owned by account")
			return
		}
		if !IsClassCompatible(prod, cls) {
			writeErr(w, http.StatusBadRequest, "cosmetic incompatible with character class")
			return
		}
	}

	var exists int
	if tx.QueryRowContext(r.Context(), `SELECT 1 FROM cosmetic_ownership WHERE account_id = $1 AND product_id = $2`, ident.AccountID, prod.ProductID).Scan(&exists) == nil {
		writeErr(w, http.StatusConflict, "cosmetic already owned")
		return
	}

	gems, marks, err := s.ensureWalletTx(r.Context(), tx, ident.AccountID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "wallet error")
		return
	}

	var balAfter int64
	switch prod.Currency {
	case "ether_gems":
		if gems < prod.Price {
			writeErr(w, http.StatusPaymentRequired, "insufficient Ether Gems")
			return
		}
		balAfter = gems - prod.Price
		_, err = tx.ExecContext(r.Context(), `UPDATE premium_wallets SET ether_gems = $1, updated_at = NOW() WHERE account_id = $2`, balAfter, ident.AccountID)
	case "etherian_marks":
		if marks < prod.Price {
			writeErr(w, http.StatusPaymentRequired, "insufficient Etherian Marks")
			return
		}
		balAfter = marks - prod.Price
		_, err = tx.ExecContext(r.Context(), `UPDATE premium_wallets SET etherian_marks = $1, updated_at = NOW() WHERE account_id = $2`, balAfter, ident.AccountID)
	default:
		writeErr(w, http.StatusBadRequest, "use gameplay gold endpoint for ether_coins")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "debit failed")
		return
	}

	txID := "tx_" + randomHex(12)
	if _, err := tx.ExecContext(r.Context(), `
		INSERT INTO premium_wallet_transactions (tx_id, idempotency_key, account_id, currency_type, amount_delta, balance_after, reason, source_ref)
		VALUES ($1, $2, $3, $4, $5, $6, 'cosmetic_purchase', $7)
	`, txID, body.IdempotencyKey, ident.AccountID, prod.Currency, -prod.Price, balAfter, prod.ProductID); err != nil {
		writeErr(w, http.StatusConflict, "duplicate idempotency_key")
		return
	}

	if _, err := tx.ExecContext(r.Context(), `
		INSERT INTO cosmetic_ownership (account_id, product_id, acquired_via) VALUES ($1, $2, 'boutique')
	`, ident.AccountID, prod.ProductID); err != nil {
		writeErr(w, http.StatusInternalServerError, "ownership grant failed")
		return
	}

	_, _ = tx.ExecContext(r.Context(), `
		INSERT INTO purchase_audit_logs (actor_account_id, action, target_id) VALUES ($1, 'cosmetic_purchase', $2)
	`, ident.AccountID, prod.ProductID)

	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "product_id": prod.ProductID, "tx_id": txID, "balance_after": balAfter})
}

func (s *Service) equipHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		Slot        string `json:"slot"`
		ProductID   string `json:"product_id"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil || body.CharacterID <= 0 || body.Slot == "" {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	var owner int
	if err := s.DB.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, body.CharacterID).Scan(&owner); err != nil || owner != ident.AccountID {
		writeErr(w, http.StatusForbidden, "character not owned")
		return
	}
	if body.ProductID == "" {
		_, _ = s.DB.ExecContext(r.Context(), `DELETE FROM equipped_cosmetics WHERE character_id = $1 AND slot = $2`, body.CharacterID, body.Slot)
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "slot": body.Slot, "product_id": ""})
		return
	}
	var owned int
	if s.DB.QueryRowContext(r.Context(), `SELECT 1 FROM cosmetic_ownership WHERE account_id = $1 AND product_id = $2`, ident.AccountID, body.ProductID).Scan(&owned) != nil {
		writeErr(w, http.StatusForbidden, "cosmetic not owned")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `
		INSERT INTO equipped_cosmetics (character_id, slot, product_id) VALUES ($1, $2, $3)
		ON CONFLICT (character_id, slot) DO UPDATE SET product_id = EXCLUDED.product_id, equipped_at = NOW()
	`, body.CharacterID, body.Slot, body.ProductID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "slot": body.Slot, "product_id": body.ProductID})
}

func (s *Service) presetHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int               `json:"character_id"`
		PresetSlot  int               `json:"preset_slot"`
		PresetName  string            `json:"preset_name"`
		Cosmetics   map[string]string `json:"cosmetics"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil || body.CharacterID <= 0 || body.PresetSlot < 1 || body.PresetSlot > 6 {
		writeErr(w, http.StatusBadRequest, "invalid preset")
		return
	}
	var owner int
	if err := s.DB.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, body.CharacterID).Scan(&owner); err != nil || owner != ident.AccountID {
		writeErr(w, http.StatusForbidden, "character not owned")
		return
	}
	raw, _ := json.Marshal(body.Cosmetics)
	_, _ = s.DB.ExecContext(r.Context(), `
		INSERT INTO wardrobe_presets (character_id, preset_slot, preset_name, cosmetics_json)
		VALUES ($1, $2, $3, $4::jsonb)
		ON CONFLICT (character_id, preset_slot) DO UPDATE SET preset_name = EXCLUDED.preset_name, cosmetics_json = EXCLUDED.cosmetics_json, updated_at = NOW()
	`, body.CharacterID, body.PresetSlot, body.PresetName, string(raw))
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "preset_slot": body.PresetSlot})
}

func (s *Service) orderHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		PackageID string `json:"package_id"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid body")
		return
	}
	pkg, okPkg := GemPackages[body.PackageID]
	if !okPkg {
		writeErr(w, http.StatusBadRequest, "unknown package_id")
		return
	}
	oid := "ord_" + randomHex(12)
	if _, err := s.DB.ExecContext(r.Context(), `
		INSERT INTO payment_orders (order_id, account_id, package_id, provider, currency, price_amount, gems_amount, status)
		VALUES ($1, $2, $3, 'sandbox', $4, $5, $6, 'pending')
	`, oid, ident.AccountID, pkg.PackageID, pkg.Currency, pkg.PricePHP, pkg.Gems); err != nil {
		writeErr(w, http.StatusInternalServerError, "order creation failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "order_id": oid, "status": "pending", "price_php": pkg.PricePHP, "gems": pkg.Gems})
}

func (s *Service) webhookHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	raw, err := io.ReadAll(io.LimitReader(r.Body, 16384))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "unreadable body")
		return
	}
	sig := strings.TrimSpace(r.Header.Get("X-Boutique-Signature"))
	expected := ComputeWebhookSignature(raw, webhookSecret())
	if !hmac.Equal([]byte(strings.ToLower(sig)), []byte(strings.ToLower(expected))) {
		writeErr(w, http.StatusUnauthorized, "invalid webhook signature")
		return
	}
	var ev struct {
		EventID      string `json:"event_id"`
		OrderID      string `json:"order_id"`
		Status       string `json:"status"` // verified, refunded, chargeback
		ProviderTxID string `json:"provider_tx_id"`
	}
	if err := json.Unmarshal(raw, &ev); err != nil || ev.EventID == "" || ev.OrderID == "" {
		writeErr(w, http.StatusBadRequest, "invalid webhook payload")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	res, err := tx.ExecContext(r.Context(), `
		INSERT INTO payment_webhook_events (event_id, provider, order_id, signature_valid, processed)
		VALUES ($1, 'sandbox', $2, TRUE, TRUE) ON CONFLICT (event_id) DO NOTHING
	`, ev.EventID, ev.OrderID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "webhook record error")
		return
	}
	if aff, _ := res.RowsAffected(); aff == 0 {
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "duplicate": true})
		return
	}

	var acctID int
	var gemsAmt int64
	var curStatus string
	if err := tx.QueryRowContext(r.Context(), `
		SELECT account_id, gems_amount, status FROM payment_orders WHERE order_id = $1 FOR UPDATE
	`, ev.OrderID).Scan(&acctID, &gemsAmt, &curStatus); err != nil {
		writeErr(w, http.StatusNotFound, "order not found")
		return
	}

	gems, _, err := s.ensureWalletTx(r.Context(), tx, acctID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "wallet error")
		return
	}

	if ev.Status == "verified" && curStatus == "pending" {
		newBal := gems + gemsAmt
		_, _ = tx.ExecContext(r.Context(), `UPDATE premium_wallets SET ether_gems = $1, updated_at = NOW() WHERE account_id = $2`, newBal, acctID)
		_, _ = tx.ExecContext(r.Context(), `UPDATE payment_orders SET status = 'verified', provider_tx_id = $1, verified_at = NOW() WHERE order_id = $2`, ev.ProviderTxID, ev.OrderID)
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO premium_wallet_transactions (tx_id, idempotency_key, account_id, currency_type, amount_delta, balance_after, reason, source_ref)
			VALUES ($1, $2, $3, 'ether_gems', $4, $5, 'gem_package_verified', $6)
		`, "tx_"+randomHex(12), "wh_"+ev.EventID, acctID, gemsAmt, newBal, ev.OrderID)
	} else if (ev.Status == "refunded" || ev.Status == "chargeback") && curStatus == "verified" {
		deduct := gemsAmt
		if gems < deduct {
			deduct = gems
		}
		newBal := gems - deduct
		_, _ = tx.ExecContext(r.Context(), `UPDATE premium_wallets SET ether_gems = $1, updated_at = NOW() WHERE account_id = $2`, newBal, acctID)
		_, _ = tx.ExecContext(r.Context(), `UPDATE payment_orders SET status = $1 WHERE order_id = $2`, ev.Status, ev.OrderID)
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO premium_wallet_transactions (tx_id, idempotency_key, account_id, currency_type, amount_delta, balance_after, reason, source_ref)
			VALUES ($1, $2, $3, 'ether_gems', $4, $5, $6, $7)
		`, "tx_"+randomHex(12), "wh_"+ev.EventID, acctID, -deduct, newBal, "order_"+ev.Status, ev.OrderID)
	}

	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit error")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "order_id": ev.OrderID, "status": ev.Status})
}

func (s *Service) cosmeticOrderHandler(w http.ResponseWriter, r *http.Request) {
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
		ProductID      string `json:"product_id"`
		Provider       string `json:"provider"`
		Platform       string `json:"platform"`
		IdempotencyKey string `json:"idempotency_key"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid body")
		return
	}
	prod, okProd := ProductCatalog[body.ProductID]
	if !okProd || !prod.Available {
		writeErr(w, http.StatusBadRequest, "product unavailable")
		return
	}
	provName := strings.ToLower(strings.TrimSpace(body.Provider))
	if provName == "" {
		provName = "sandbox"
	}
	prov, okProv := PaymentProviders[provName]
	if !okProv {
		writeErr(w, http.StatusBadRequest, "unknown payment provider")
		return
	}
	if !prov.Info().Configured {
		writeErr(w, http.StatusNotImplemented, "payment provider "+provName+" is NOT CONFIGURED")
		return
	}
	var alreadyOwned bool
	_ = s.DB.QueryRowContext(r.Context(), `
		SELECT EXISTS(SELECT 1 FROM cosmetic_ownership WHERE account_id = $1 AND product_id = $2)
	`, ident.AccountID, prod.ProductID).Scan(&alreadyOwned)
	if alreadyOwned {
		writeErr(w, http.StatusConflict, "cosmetic already owned")
		return
	}
	idem := strings.TrimSpace(body.IdempotencyKey)
	if idem == "" {
		idem = "idem_" + randomHex(12)
	}
	var existingOID string
	if err := s.DB.QueryRowContext(r.Context(), `
		SELECT order_id FROM cosmetic_purchase_orders WHERE idempotency_key = $1
	`, idem).Scan(&existingOID); err == nil && existingOID != "" {
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "order_id": existingOID, "duplicate": true, "status": "pending"})
		return
	}
	oid := "cord_" + randomHex(12)
	plat := strings.ToLower(strings.TrimSpace(body.Platform))
	if plat == "" {
		plat = "pc"
	}
	if _, err := s.DB.ExecContext(r.Context(), `
		INSERT INTO cosmetic_purchase_orders (order_id, idempotency_key, account_id, product_id, provider, platform, currency, price_amount, status)
		VALUES ($1, $2, $3, $4, $5, $6, 'PHP', $7, 'pending')
	`, oid, idem, ident.AccountID, prod.ProductID, provName, plat, prod.Price); err != nil {
		writeErr(w, http.StatusInternalServerError, "order creation failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"ok":         true,
		"order_id":   oid,
		"product_id": prod.ProductID,
		"provider":   provName,
		"status":     "pending",
		"price":      prod.Price,
	})
}

func (s *Service) cosmeticWebhookHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	raw, err := io.ReadAll(io.LimitReader(r.Body, 16384))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "unreadable body")
		return
	}
	provName := strings.ToLower(strings.TrimSpace(r.Header.Get("X-Payment-Provider")))
	if provName == "" {
		provName = "sandbox"
	}
	prov, okProv := PaymentProviders[provName]
	if !okProv || !prov.Info().Configured {
		writeErr(w, http.StatusNotImplemented, "payment provider is NOT CONFIGURED")
		return
	}
	ev, err := prov.VerifyNotification(raw, r.Header.Get("X-Boutique-Signature"))
	if err != nil {
		writeErr(w, http.StatusUnauthorized, err.Error())
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	res, err := tx.ExecContext(r.Context(), `
		INSERT INTO payment_webhook_events (event_id, provider, order_id, signature_valid, processed)
		VALUES ($1, $2, $3, TRUE, TRUE) ON CONFLICT (event_id) DO NOTHING
	`, ev.EventID, provName, ev.OrderID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "webhook record error")
		return
	}
	if aff, _ := res.RowsAffected(); aff == 0 {
		writeJSON(w, http.StatusOK, map[string]any{"ok": true, "duplicate": true})
		return
	}

	var acctID int
	var prodID, curStatus string
	if err := tx.QueryRowContext(r.Context(), `
		SELECT account_id, product_id, status FROM cosmetic_purchase_orders WHERE order_id = $1 FOR UPDATE
	`, ev.OrderID).Scan(&acctID, &prodID, &curStatus); err != nil {
		writeErr(w, http.StatusNotFound, "order not found")
		return
	}

	if ev.Status == "verified" && curStatus == "pending" {
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO cosmetic_ownership (account_id, product_id, acquired_via)
			VALUES ($1, $2, $3) ON CONFLICT (account_id, product_id) DO NOTHING
		`, acctID, prodID, provName)
		_, _ = tx.ExecContext(r.Context(), `
			UPDATE cosmetic_purchase_orders SET status = 'verified', provider_tx_id = $1, verified_at = NOW() WHERE order_id = $2
		`, ev.ProviderTxID, ev.OrderID)
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO purchase_audit_logs (actor_account_id, action, target_id, details)
			VALUES ($1, 'cosmetic_provider_verified', $2, $3::jsonb)
		`, acctID, prodID, `{"order_id":"`+ev.OrderID+`","provider":"`+provName+`"}`)
	} else if (ev.Status == "refunded" || ev.Status == "chargeback") && curStatus == "verified" {
		_, _ = tx.ExecContext(r.Context(), `DELETE FROM cosmetic_ownership WHERE account_id = $1 AND product_id = $2`, acctID, prodID)
		_, _ = tx.ExecContext(r.Context(), `
			DELETE FROM equipped_cosmetics ec USING characters c
			WHERE ec.character_id = c.id AND c.account_id = $1 AND ec.product_id = $2
		`, acctID, prodID)
		_, _ = tx.ExecContext(r.Context(), `UPDATE cosmetic_purchase_orders SET status = $1 WHERE order_id = $2`, ev.Status, ev.OrderID)
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO purchase_audit_logs (actor_account_id, action, target_id, details)
			VALUES ($1, $2, $3, $4::jsonb)
		`, acctID, "cosmetic_"+ev.Status, prodID, `{"order_id":"`+ev.OrderID+`","provider":"`+provName+`"}`)
	}

	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit error")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "order_id": ev.OrderID, "status": ev.Status})
}

func (s *Service) seasonHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `
		INSERT INTO seasonal_pass_progress (account_id, season_id) VALUES ($1, 'season_1_echoes')
		ON CONFLICT (account_id, season_id) DO NOTHING
	`, ident.AccountID)
	var xp, lv int
	var prem bool
	_ = s.DB.QueryRowContext(r.Context(), `
		SELECT season_xp, season_level, premium_unlocked FROM seasonal_pass_progress WHERE account_id = $1 AND season_id = 'season_1_echoes'
	`, ident.AccountID).Scan(&xp, &lv, &prem)
	writeJSON(w, http.StatusOK, map[string]any{
		"season_id": "season_1_echoes", "xp": xp, "level": lv, "premium_unlocked": prem, "tiers": Season1Tiers,
	})
}

func (s *Service) adminAnalyticsHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var role string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, ident.AccountID).Scan(&role); err != nil || role != "admin" {
		writeErr(w, http.StatusForbidden, "admin role required")
		return
	}
	var grossPHP, verifiedOrders, refundedOrders int64
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COALESCE(SUM(price_amount),0), COUNT(*) FROM payment_orders WHERE status = 'verified'`).Scan(&grossPHP, &verifiedOrders)
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM payment_orders WHERE status IN ('refunded','chargeback')`).Scan(&refundedOrders)
	writeJSON(w, http.StatusOK, map[string]any{
		"gross_sales_php": grossPHP, "verified_orders": verifiedOrders, "refunded_orders": refundedOrders,
	})
}
