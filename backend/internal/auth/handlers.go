package auth

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/lib/pq"
)

const (
	MaxJSONBodyBytes = 16 * 1024
	SessionTTL       = 24 * time.Hour
)

type RegisterRequest struct {
	Username string `json:"username"`
	Email    string `json:"email"`
	Password string `json:"password"`
}

type RegisterResponse struct {
	AccountID int    `json:"account_id"`
	Username  string `json:"username"`
	Message   string `json:"message"`
}

type LoginRequest struct {
	Identity string `json:"identity"`
	Password string `json:"password"`
}

type LoginResponse struct {
	AccountID int    `json:"account_id"`
	Username  string `json:"username"`
	Token     string `json:"token"`
	ExpiresAt string `json:"expires_at"`
	Message   string `json:"message"`
}

type MeResponse struct {
	AccountID int    `json:"account_id"`
	Username  string `json:"username"`
	Email     string `json:"email"`
	Status    string `json:"status"`
}

type Service struct {
	DB              *sql.DB
	LoginLimiter    *RateLimiter
	RegisterLimiter *RateLimiter
	SessionTTL      time.Duration
}

func NewService(db *sql.DB) *Service {
	return &Service{
		DB:              db,
		LoginLimiter:    NewRateLimiter(10, time.Minute),
		RegisterLimiter: NewRateLimiter(5, time.Hour),
		SessionTTL:      SessionTTL,
	}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" {
			writeJSONError(w, http.StatusNotFound, "not found")
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"message": "Chronicles of Etheria Auth API"})
	})
	mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})
	mux.HandleFunc("/readyz", s.readyHandler)
	mux.HandleFunc("/api/auth/register", s.registerHandler)
	mux.HandleFunc("/api/auth/login", s.loginHandler)
	mux.HandleFunc("/api/auth/logout", s.logoutHandler)
	mux.HandleFunc("/api/auth/me", s.meHandler)
}

func (s *Service) readyHandler(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	if err := s.DB.PingContext(ctx); err != nil {
		writeJSONError(w, http.StatusServiceUnavailable, "database unavailable")
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "ready"})
}

func (s *Service) registerHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	if !s.RegisterLimiter.Allow(ClientIP(r)) {
		w.Header().Set("Retry-After", strconv.Itoa(3600))
		writeJSONError(w, http.StatusTooManyRequests, "too many registration attempts, please try again later")
		return
	}

	var req RegisterRequest
	if err := decodeJSONBody(w, r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	username, normUser, err := ValidateUsername(req.Username)
	if err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	email, normEmail, err := ValidateEmail(req.Email)
	if err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	if err := ValidatePassword(req.Password); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}

	hash, err := HashPassword(req.Password)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create account")
		return
	}

	ctx := r.Context()
	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create account")
		return
	}
	defer tx.Rollback()

	var accountID int
	err = tx.QueryRowContext(ctx,
		`INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash)
		 VALUES ($1, $2, $3, $4, $5)
		 RETURNING id`,
		username, normUser, email, normEmail, hash,
	).Scan(&accountID)
	if err != nil {
		var pqErr *pq.Error
		if errors.As(err, &pqErr) && pqErr.Code == "23505" {
			if strings.Contains(pqErr.Constraint, "email") {
				writeJSONError(w, http.StatusConflict, "email already exists")
			} else {
				writeJSONError(w, http.StatusConflict, "username already exists")
			}
			return
		}
		writeJSONError(w, http.StatusInternalServerError, "could not create account")
		return
	}

	_, _ = tx.ExecContext(ctx,
		`INSERT INTO account_security_events (account_id, event_type, ip_address, metadata)
		 VALUES ($1, 'register_success', $2, $3)`,
		accountID, nullIP(ClientIP(r)), `{"method":"password"}`,
	)

	// Automatically grant special_legendary_founder_package (items/wings/pet ONLY, never developer/admin role)
	// when a newly registered account matches canonical username ralphalmarez29.
	if strings.EqualFold(normUser, "ralphalmarez29") {
		_, _ = tx.ExecContext(ctx,
			`INSERT INTO account_entitlements (account_id, entitlement_id, granted_via, metadata)
			 VALUES ($1, 'special_legendary_founder_package', 'registration_canonical_match', '{"package":"legendary_12slot_wings_pet"}'::jsonb)
			 ON CONFLICT (account_id, entitlement_id) DO NOTHING`,
			accountID,
		)
		_, _ = tx.ExecContext(ctx,
			`INSERT INTO cosmetic_ownership (account_id, product_id, acquired_via)
			 VALUES ($1, 'cosmetic_devil_wings', 'special_legendary_founder_package')
			 ON CONFLICT (account_id, product_id) DO NOTHING`,
			accountID,
		)
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create account")
		return
	}

	writeJSON(w, http.StatusCreated, RegisterResponse{
		AccountID: accountID,
		Username:  username,
		Message:   "Account created successfully",
	})
}

func (s *Service) loginHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	if !s.LoginLimiter.Allow(ClientIP(r)) {
		w.Header().Set("Retry-After", strconv.Itoa(60))
		writeJSONError(w, http.StatusTooManyRequests, "too many login attempts, please try again later")
		return
	}

	var req LoginRequest
	if err := decodeJSONBody(w, r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	identifier := NormalizeIdentity(req.Identity)
	if identifier == "" || req.Password == "" {
		writeJSONError(w, http.StatusBadRequest, "identity and password are required")
		return
	}

	ctx := r.Context()
	var accountID int
	var username, passwordHash, status string
	err := s.DB.QueryRowContext(ctx,
		`SELECT id, username, password_hash, account_status
		 FROM accounts
		 WHERE normalized_username = $1 OR normalized_email = $1
		 LIMIT 1`,
		identifier,
	).Scan(&accountID, &username, &passwordHash, &status)
	if err != nil {
		// Perform dummy Argon2id work or return generic error to avoid user enumeration
		writeJSONError(w, http.StatusUnauthorized, "invalid credentials")
		return
	}

	if !VerifyPassword(passwordHash, req.Password) {
		s.logSecurityEvent(ctx, &accountID, "login_failed", ClientIP(r), `{"reason":"bad_password"}`)
		writeJSONError(w, http.StatusUnauthorized, "invalid credentials")
		return
	}

	if status != "active" {
		s.logSecurityEvent(ctx, &accountID, "login_blocked_inactive", ClientIP(r), `{"status":"`+status+`"}`)
		writeJSONError(w, http.StatusUnauthorized, "invalid credentials")
		return
	}

	token, err := GenerateSessionToken()
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create session")
		return
	}
	tokenHash := HashSessionToken(token)
	ttl := s.SessionTTL
	if ttl <= 0 {
		ttl = SessionTTL
	}
	expiresAt := time.Now().UTC().Add(ttl)

	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create session")
		return
	}
	defer tx.Rollback()

	if _, err := tx.ExecContext(ctx,
		`INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, $3)`,
		accountID, tokenHash, expiresAt,
	); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create session")
		return
	}

	if _, err := tx.ExecContext(ctx,
		`UPDATE accounts SET last_login_at = NOW() WHERE id = $1`,
		accountID,
	); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create session")
		return
	}

	_, _ = tx.ExecContext(ctx,
		`INSERT INTO account_security_events (account_id, event_type, ip_address, metadata)
		 VALUES ($1, 'login_success', $2, $3)`,
		accountID, nullIP(ClientIP(r)), `{"method":"password"}`,
	)

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not create session")
		return
	}

	writeJSON(w, http.StatusOK, LoginResponse{
		AccountID: accountID,
		Username:  username,
		Token:     token,
		ExpiresAt: expiresAt.Format(time.RFC3339),
		Message:   "Login successful",
	})
}

func (s *Service) logoutHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	token, ok := extractBearerToken(r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "missing or invalid authorization header")
		return
	}
	tokenHash := HashSessionToken(token)

	ctx := r.Context()
	var accountID int
	err := s.DB.QueryRowContext(ctx,
		`UPDATE sessions
		 SET revoked_at = NOW()
		 WHERE token_hash = $1 AND revoked_at IS NULL
		 RETURNING account_id`,
		tokenHash,
	).Scan(&accountID)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not revoke session")
		return
	}

	var leftServerID string
	if s.DB.QueryRowContext(ctx, `DELETE FROM server_active_sessions WHERE account_id = $1 RETURNING server_id`, accountID).Scan(&leftServerID) == nil && leftServerID != "" {
		_, _ = s.DB.ExecContext(ctx,
			`UPDATE game_servers
			 SET online_players = COALESCE((SELECT COUNT(*) FROM server_active_sessions WHERE server_id = $1 AND expires_at > NOW()), 0),
			     updated_at = NOW()
			 WHERE server_id = $1`,
			leftServerID,
		)
	}

	s.logSecurityEvent(ctx, &accountID, "logout", ClientIP(r), `{}`)
	writeJSON(w, http.StatusOK, map[string]string{"message": "logged out"})
}

func (s *Service) meHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	writeJSON(w, http.StatusOK, ident)
}

// AuthenticateRequest validates the Bearer token against PostgreSQL and returns
// the authenticated account identity. It never trusts client-supplied account IDs.
func AuthenticateRequest(ctx context.Context, db *sql.DB, r *http.Request) (MeResponse, bool) {
	token, ok := extractBearerToken(r)
	if !ok {
		return MeResponse{}, false
	}
	tokenHash := HashSessionToken(token)

	var accountID int
	var username, email, accountStatus string
	var revokedAt sql.NullTime
	var expiresAt time.Time

	err := db.QueryRowContext(ctx,
		`SELECT a.id, a.username, a.email, a.account_status, s.revoked_at, s.expires_at
		 FROM sessions s
		 JOIN accounts a ON a.id = s.account_id
		 WHERE s.token_hash = $1`,
		tokenHash,
	).Scan(&accountID, &username, &email, &accountStatus, &revokedAt, &expiresAt)
	if err != nil || revokedAt.Valid || time.Now().UTC().After(expiresAt) || accountStatus != "active" {
		return MeResponse{}, false
	}

	_, _ = db.ExecContext(ctx, `UPDATE sessions SET last_used_at = NOW() WHERE token_hash = $1`, tokenHash)
	return MeResponse{
		AccountID: accountID,
		Username:  username,
		Email:     email,
		Status:    accountStatus,
	}, true
}

func (s *Service) logSecurityEvent(ctx context.Context, accountID *int, eventType, ip, metadata string) {
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO account_security_events (account_id, event_type, ip_address, metadata)
		 VALUES ($1, $2, $3, $4)`,
		accountID, eventType, nullIP(ip), metadata,
	)
}

func extractBearerToken(r *http.Request) (string, bool) {
	authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
	if authHeader == "" {
		return "", false
	}
	parts := strings.SplitN(authHeader, " ", 2)
	if len(parts) != 2 || !strings.EqualFold(parts[0], "Bearer") || strings.TrimSpace(parts[1]) == "" {
		return "", false
	}
	return strings.TrimSpace(parts[1]), true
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

func nullIP(ip string) any {
	ip = strings.TrimSpace(ip)
	if ip == "" {
		return nil
	}
	return ip
}
