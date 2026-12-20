package security

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB       *sql.DB
	Behavior *BehaviorMonitor
}

func NewService(db *sql.DB) *Service {
	return &Service{
		DB:       db,
		Behavior: NewBehaviorMonitor(),
	}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/security/validate_move", s.validateMoveHandler)
	mux.HandleFunc("/api/security/validate_combat", s.validateCombatHandler)
	mux.HandleFunc("/api/security/events", s.eventsHandler)
	mux.HandleFunc("/api/security/enforce", s.enforceHandler)
	s.RegisterPhase47Routes(mux)
	s.RegisterAntiHackRoutes(mux)
}

func (s *Service) getAccountRole(r *http.Request, accountID int) string {
	var role string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&role); err != nil {
		return "player"
	}
	return strings.ToLower(strings.TrimSpace(role))
}

func (s *Service) recordSecurityEvent(r *http.Request, accountID, charID int, eventType string, points int, severity string, details any) {
	if s.DB == nil {
		return
	}
	var total int
	_ = s.DB.QueryRowContext(r.Context(),
		`SELECT COALESCE(MAX(total_score), 0) FROM security_events WHERE account_id = $1`, accountID,
	).Scan(&total)
	total += points
	raw, _ := json.Marshal(details)
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO security_events (account_id, character_id, event_type, suspicion_points, total_score, severity, details)
		 VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb)`,
		accountID, charID, eventType, points, total, severity, string(raw),
	)
}

func (s *Service) validateMoveHandler(w http.ResponseWriter, r *http.Request) {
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
		CharacterID int     `json:"character_id"`
		PrevX       float64 `json:"prev_x"`
		PrevY       float64 `json:"prev_y"`
		PrevZ       float64 `json:"prev_z"`
		NextX       float64 `json:"next_x"`
		NextY       float64 `json:"next_y"`
		NextZ       float64 `json:"next_z"`
		DtSec       float64 `json:"dt_sec"`
		IsDead      bool    `json:"is_dead"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	valid, reason, pts := ValidateMovementDelta(body.PrevX, body.PrevY, body.PrevZ, body.NextX, body.NextY, body.NextZ, body.DtSec, 6.5, 2.5, body.IsDead)
	if !valid {
		sev := "medium"
		if pts >= 12 {
			sev = "high"
		}
		s.recordSecurityEvent(r, ident.AccountID, body.CharacterID, reason, pts, sev, map[string]any{
			"prev_x": body.PrevX, "prev_z": body.PrevZ, "next_x": body.NextX, "next_z": body.NextZ, "dt_sec": body.DtSec,
		})
		writeJSON(w, http.StatusForbidden, map[string]any{"valid": false, "reason": reason, "reconcile_x": body.PrevX, "reconcile_y": body.PrevY, "reconcile_z": body.PrevZ})
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"valid": true})
}

func (s *Service) validateCombatHandler(w http.ResponseWriter, r *http.Request) {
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
		CharacterID       int     `json:"character_id"`
		Dist              float64 `json:"dist"`
		MaxRange          float64 `json:"max_range"`
		FacingDot         float64 `json:"facing_dot"`
		RequiresForward   bool    `json:"requires_forward"`
		CurMana           int     `json:"cur_mana"`
		ManaCost          int     `json:"mana_cost"`
		CooldownRemaining float64 `json:"cooldown_remaining"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	valid, reason, pts := ValidateCombatAction(body.Dist, body.MaxRange, body.FacingDot, body.RequiresForward, body.CurMana, body.ManaCost, body.CooldownRemaining)
	if !valid {
		s.recordSecurityEvent(r, ident.AccountID, body.CharacterID, reason, pts, "medium", map[string]any{
			"dist": body.Dist, "max_range": body.MaxRange, "facing_dot": body.FacingDot, "cd": body.CooldownRemaining,
		})
		writeJSON(w, http.StatusForbidden, map[string]any{"valid": false, "reason": reason})
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"valid": true})
}

func (s *Service) eventsHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "gm" && role != "game_master" && role != "developer" && role != "admin" {
		writeErr(w, http.StatusForbidden, "gm or developer role required")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT id, account_id, character_id, event_type, suspicion_points, total_score, severity, reviewed, created_at
		 FROM security_events ORDER BY id DESC LIMIT 50`,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not query security events")
		return
	}
	defer rows.Close()
	events := []map[string]any{}
	for rows.Next() {
		var id, aid, cid, pts, total int
		var etype, sev, ts string
		var rev bool
		if err := rows.Scan(&id, &aid, &cid, &etype, &pts, &total, &sev, &rev, &ts); err == nil {
			events = append(events, map[string]any{
				"id": id, "account_id": aid, "character_id": cid, "event_type": etype,
				"suspicion_points": pts, "total_score": total, "severity": sev, "reviewed": rev, "created_at": ts,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"events": events})
}

func (s *Service) enforceHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "gm" && role != "game_master" && role != "developer" && role != "admin" {
		writeErr(w, http.StatusForbidden, "gm or developer role required")
		return
	}
	var body struct {
		TargetAccountID int    `json:"target_account_id"`
		SanctionType    string `json:"sanction_type"`
		Reason          string `json:"reason"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.TargetAccountID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	st := strings.ToLower(strings.TrimSpace(body.SanctionType))
	switch st {
	case "warning", "mute", "temp_suspend":
	case "perm_ban":
		if role != "developer" && role != "admin" {
			writeErr(w, http.StatusForbidden, "developer or admin review required for permanent sanction")
			return
		}
	default:
		writeErr(w, http.StatusBadRequest, "invalid sanction_type")
		return
	}
	if strings.TrimSpace(body.Reason) == "" {
		writeErr(w, http.StatusBadRequest, "reason is required")
		return
	}
	var sanctionID int
	err := s.DB.QueryRowContext(r.Context(),
		`INSERT INTO sanction_history (account_id, sanction_type, reason, issued_by)
		 VALUES ($1, $2, $3, $4) RETURNING id`,
		body.TargetAccountID, st, strings.TrimSpace(body.Reason), ident.AccountID,
	).Scan(&sanctionID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not record sanction")
		return
	}
	writeJSON(w, http.StatusCreated, map[string]any{"sanction_id": sanctionID, "sanction_type": st, "target_account_id": body.TargetAccountID})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
