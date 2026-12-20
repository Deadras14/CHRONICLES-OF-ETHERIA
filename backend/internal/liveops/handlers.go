package liveops

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"os"
	"runtime"
	"strings"
	"sync"
	"time"

	"chronicles-backend/backend/internal/auth"
)

const (
	CurrentGameVersion = "0.18.0"
	MinClientVersion   = "0.18.0"
	ProtocolVersion    = 18
)

type Service struct {
	DB        *sql.DB
	AntiCheat *AntiCheatEngine
	RateGuard *RateGuard
	StartedAt time.Time

	mu              sync.RWMutex
	maintenanceMode bool
	maintenanceMsg  string
}

func NewService(db *sql.DB) *Service {
	return &Service{
		DB:        db,
		AntiCheat: NewAntiCheatEngine(),
		RateGuard: NewRateGuard(),
		StartedAt: time.Now(),
	}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/liveops/healthz", s.healthHandler)
	mux.HandleFunc("/api/liveops/version", s.versionHandler)
	mux.HandleFunc("/api/liveops/regions", s.regionsHandler)
	mux.HandleFunc("/api/liveops/report", s.reportHandler)
	mux.HandleFunc("/api/liveops/admin/status", s.adminStatusHandler)
	mux.HandleFunc("/api/liveops/admin/maintenance", s.adminMaintenanceHandler)
	mux.HandleFunc("/api/liveops/admin/security", s.adminSecurityHandler)
	mux.HandleFunc("/api/liveops/rbac/me", s.rbacMeHandler)
	mux.HandleFunc("/api/liveops/rbac/assign_role", s.rbacAssignRoleHandler)
	mux.HandleFunc("/api/liveops/rbac/test_character", s.rbacTestCharacterHandler)
	mux.HandleFunc("/api/liveops/rbac/audit", s.rbacAuditHandler)
}

func writeJSON(w http.ResponseWriter, code int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(v)
}

func writeErr(w http.ResponseWriter, code int, msg string) {
	writeJSON(w, code, map[string]any{"error": msg})
}

func (s *Service) isAdmin(r *http.Request, accountID int) bool {
	var role string
	err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&role)
	return err == nil && role == "admin"
}

func (s *Service) healthHandler(w http.ResponseWriter, r *http.Request) {
	if err := s.DB.PingContext(r.Context()); err != nil {
		writeErr(w, http.StatusServiceUnavailable, "database unreachable")
		return
	}
	var ms runtime.MemStats
	runtime.ReadMemStats(&ms)
	env := strings.TrimSpace(os.Getenv("APP_ENV"))
	if env == "" {
		env = "development"
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"status":         "ok",
		"environment":    env,
		"uptime_seconds": int(time.Since(s.StartedAt).Seconds()),
		"goroutines":     runtime.NumGoroutine(),
		"alloc_mb":       ms.Alloc / (1024 * 1024),
	})
}

func (s *Service) versionHandler(w http.ResponseWriter, r *http.Request) {
	s.mu.RLock()
	maint := s.maintenanceMode
	mmsg := s.maintenanceMsg
	s.mu.RUnlock()

	clientVer := strings.TrimSpace(r.URL.Query().Get("client_version"))
	compatible := clientVer == "" || clientVer >= MinClientVersion
	writeJSON(w, http.StatusOK, map[string]any{
		"game_version":        CurrentGameVersion,
		"min_client_version":  MinClientVersion,
		"protocol_version":    ProtocolVersion,
		"compatible":          compatible,
		"maintenance":         maint,
		"maintenance_message": mmsg,
	})
}

func (s *Service) regionsHandler(w http.ResponseWriter, r *http.Request) {
	rows, err := s.DB.QueryContext(r.Context(), `
		SELECT region_id, display_name, endpoint, available, maintenance, healthy, game_version
		FROM regional_servers ORDER BY region_id ASC
	`)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to query regions")
		return
	}
	defer rows.Close()
	regions := []map[string]any{}
	for rows.Next() {
		var id, name, ep, ver string
		var avail, maint, healthy bool
		if rows.Scan(&id, &name, &ep, &avail, &maint, &healthy, &ver) == nil {
			// Only expose as available if verified healthy
			effectiveAvail := avail && healthy && !maint
			regions = append(regions, map[string]any{
				"region_id":    id,
				"display_name": name,
				"endpoint":     ep,
				"available":    effectiveAvail,
				"maintenance":  maint,
				"healthy":      healthy,
				"game_version": ver,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"regions": regions})
}

func (s *Service) reportHandler(w http.ResponseWriter, r *http.Request) {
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
		TargetCharacterID int    `json:"target_character_id"`
		Category          string `json:"category"`
		Description       string `json:"description"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	desc := strings.TrimSpace(body.Description)
	if desc == "" || len(desc) > 500 {
		writeErr(w, http.StatusBadRequest, "description must be 1..500 characters")
		return
	}
	cat := strings.TrimSpace(body.Category)
	switch cat {
	case "cheating", "harassment", "inappropriate", "exploit", "other":
	default:
		writeErr(w, http.StatusBadRequest, "invalid report category")
		return
	}
	if _, err := s.DB.ExecContext(r.Context(), `
		INSERT INTO player_reports (reporter_account_id, target_character_id, category, description)
		VALUES ($1, $2, $3, $4)
	`, ident.AccountID, body.TargetCharacterID, cat, desc); err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to submit report")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "status": "open"})
}

func (s *Service) adminStatusHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	if !s.isAdmin(r, ident.AccountID) {
		writeErr(w, http.StatusForbidden, "admin role required")
		return
	}
	var sessions, activeDungeons, openReports, secEvents int64
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM sessions WHERE expires_at > NOW()`).Scan(&sessions)
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM dungeon_instances WHERE state = 'active'`).Scan(&activeDungeons)
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM player_reports WHERE status = 'open'`).Scan(&openReports)
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM security_events WHERE reviewed = FALSE`).Scan(&secEvents)
	writeJSON(w, http.StatusOK, map[string]any{
		"active_sessions":  sessions,
		"active_dungeons":  activeDungeons,
		"open_reports":     openReports,
		"unreviewed_sec":   secEvents,
		"uptime_seconds":   int(time.Since(s.StartedAt).Seconds()),
	})
}

func (s *Service) adminMaintenanceHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	if !s.isAdmin(r, ident.AccountID) {
		writeErr(w, http.StatusForbidden, "admin role required")
		return
	}
	var body struct {
		Maintenance bool   `json:"maintenance"`
		Message     string `json:"message"`
	}
	if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	s.mu.Lock()
	s.maintenanceMode = body.Maintenance
	s.maintenanceMsg = body.Message
	s.mu.Unlock()
	_, _ = s.DB.ExecContext(r.Context(), `
		INSERT INTO purchase_audit_logs (actor_account_id, action, target_id) VALUES ($1, 'admin_maintenance_toggle', $2)
	`, ident.AccountID, body.Message)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "maintenance": body.Maintenance})
}

func (s *Service) adminSecurityHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	if !s.isAdmin(r, ident.AccountID) {
		writeErr(w, http.StatusForbidden, "admin role required")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(), `
		SELECT id, account_id, event_type, suspicion_points, total_score, severity, created_at
		FROM security_events ORDER BY created_at DESC LIMIT 50
	`)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "query failed")
		return
	}
	defer rows.Close()
	evs := []map[string]any{}
	for rows.Next() {
		var id, acct, pts, tot int
		var etype, sev string
		var ts time.Time
		if rows.Scan(&id, &acct, &etype, &pts, &tot, &sev, &ts) == nil {
			evs = append(evs, map[string]any{
				"id": id, "account_id": acct, "event_type": etype, "points": pts, "total_score": tot, "severity": sev, "created_at": ts,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"events": evs})
}
