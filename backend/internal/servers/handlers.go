package servers

import (
	"context"
	"crypto/subtle"
	"database/sql"
	"encoding/json"
	"errors"
	"math"
	"net/http"
	"os"
	"runtime"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
)

const (
	ActiveRegionID      = "ASIA_PHILIPPINES"
	ActiveRegionDisplay = "Asia — Philippines"
	DefaultServerSecret = "etheria-dev-server-secret"
	MaxJSONBodyBytes    = 16 * 1024
)

type PopSettings struct {
	LowMaxPct           int `json:"low_max_pct"`
	ModerateMaxPct      int `json:"moderate_max_pct"`
	HighMaxPct          int `json:"high_max_pct"`
	HeartbeatTimeoutSec int `json:"heartbeat_timeout_sec"`
}

type ServerInfo struct {
	ServerID           string  `json:"server_id"`
	ServerNumber       int     `json:"server_number"`
	ServerName         string  `json:"server_name"`
	RegionID           string  `json:"region_id"`
	RegionDisplay      string  `json:"region_display"`
	Location           string  `json:"location"`
	Host               string  `json:"host,omitempty"`
	Port               int     `json:"port,omitempty"`
	OnlinePlayers      int     `json:"online_players"`
	MaxCapacity        int     `json:"max_capacity"`
	PopulationPct      int     `json:"population_pct"`
	PopulationLevel    string  `json:"population_level"`
	PopulationColor    string  `json:"population_color"`
	Status             string  `json:"status"`
	IsFull             bool    `json:"is_full"`
	IsSelectable       bool    `json:"is_selectable"`
	IsEnabled          bool    `json:"is_enabled"`
	MaintenanceMode    bool    `json:"maintenance_mode"`
	MaintenanceMessage string  `json:"maintenance_message,omitempty"`
	LastHeartbeatAt    *string `json:"last_heartbeat_at,omitempty"`
	LastHealthCheckAt  *string `json:"last_health_check_at,omitempty"`
}

type Service struct {
	DB             *sql.DB
	StartedAt      time.Time
	LastRecoveryAt time.Time
}

func NewService(db *sql.DB) *Service {
	now := time.Now().UTC()
	return &Service{DB: db, StartedAt: now, LastRecoveryAt: now}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/health", s.healthHandler)
	mux.HandleFunc("/api/servers", s.listServersHandler)
	mux.HandleFunc("/api/servers/register", s.heartbeatHandler)
	mux.HandleFunc("/api/servers/heartbeat", s.heartbeatHandler)
	mux.HandleFunc("/api/servers/shutdown", s.shutdownHandler)
	mux.HandleFunc("/api/servers/select", s.selectServerHandler)
	mux.HandleFunc("/api/servers/disconnect", s.disconnectHandler)
	mux.HandleFunc("/api/admin/servers", s.adminListHandler)
	mux.HandleFunc("/api/admin/servers/config", s.adminConfigHandler)
	mux.HandleFunc("/api/admin/server/diagnostics", s.adminDiagnosticsHandler)
}

func ComputePopulation(online, maxCap int, st PopSettings) (int, string, string, bool) {
	if maxCap <= 0 {
		maxCap = 500
	}
	if online < 0 {
		online = 0
	}
	if online >= maxCap {
		return 100, "FULL", "red", true
	}
	pct := int(math.Round(float64(online) * 100.0 / float64(maxCap)))
	if pct > 99 {
		pct = 99
	}
	if pct <= st.LowMaxPct {
		return pct, "LOW", "green", false
	}
	if pct <= st.ModerateMaxPct {
		return pct, "MODERATE", "orange", false
	}
	return pct, "HIGH", "red", false
}

func serverSecret() string {
	v := strings.TrimSpace(os.Getenv("ETHERIA_SERVER_SECRET"))
	if v == "" {
		return DefaultServerSecret
	}
	return v
}

func checkServerAuth(r *http.Request) bool {
	got := strings.TrimSpace(r.Header.Get("X-Server-Secret"))
	want := serverSecret()
	if got == "" || len(got) != len(want) {
		return false
	}
	return subtle.ConstantTimeCompare([]byte(got), []byte(want)) == 1
}

func (s *Service) loadPopSettings(ctx context.Context) PopSettings {
	st := PopSettings{LowMaxPct: 49, ModerateMaxPct: 89, HighMaxPct: 99, HeartbeatTimeoutSec: 30}
	_ = s.DB.QueryRowContext(ctx,
		`SELECT low_max_pct, moderate_max_pct, high_max_pct, heartbeat_timeout_sec
		 FROM server_population_settings WHERE id = 1`,
	).Scan(&st.LowMaxPct, &st.ModerateMaxPct, &st.HighMaxPct, &st.HeartbeatTimeoutSec)
	return st
}

func (s *Service) StartLocalServerHeartbeats(ctx context.Context) {
	if strings.EqualFold(strings.TrimSpace(os.Getenv("DISABLE_AUTO_HEARTBEAT")), "true") {
		return
	}
	beat := func() {
		_, _ = s.DB.ExecContext(ctx,
			`UPDATE game_servers gs
			 SET status = 'online',
			     host = CASE WHEN COALESCE(gs.host, '') = '' THEN '127.0.0.1' ELSE gs.host END,
			     online_players = COALESCE((
			         SELECT COUNT(*) FROM server_active_sessions sas
			         WHERE sas.server_id = gs.server_id AND sas.expires_at > NOW()
			     ), 0),
			     last_heartbeat_at = NOW(),
			     last_health_check_at = NOW(),
			     updated_at = NOW()
			 WHERE gs.is_enabled = TRUE AND gs.maintenance_mode = FALSE`,
		)
	}
	beat()
	go func() {
		tk := time.NewTicker(10 * time.Second)
		defer tk.Stop()
		for {
			select {
			case <-ctx.Done():
				return
			case <-tk.C:
				beat()
			}
		}
	}()
}

func (s *Service) reconcileState(ctx context.Context, timeoutSec int) {
	// 1. Remove expired sessions
	_, _ = s.DB.ExecContext(ctx, `DELETE FROM server_active_sessions WHERE expires_at <= NOW()`)

	// 2. Sync online_players from live non-expired sessions
	_, _ = s.DB.ExecContext(ctx,
		`UPDATE game_servers gs
		 SET online_players = COALESCE((
		     SELECT COUNT(*) FROM server_active_sessions sas
		     WHERE sas.server_id = gs.server_id AND sas.expires_at > NOW()
		 ), 0),
		 updated_at = NOW()
		 WHERE gs.status = 'online'`,
	)

	// 3. Mark stale servers offline if heartbeat timed out
	_, _ = s.DB.ExecContext(ctx,
		`UPDATE game_servers
		 SET status = 'offline', online_players = 0, updated_at = NOW()
		 WHERE maintenance_mode = FALSE
		   AND status = 'online'
		   AND (last_heartbeat_at IS NULL OR last_heartbeat_at < NOW() - ($1 || ' seconds')::INTERVAL)`,
		timeoutSec,
	)
}

func (s *Service) listServersHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ctx := r.Context()
	st := s.loadPopSettings(ctx)
	s.reconcileState(ctx, st.HeartbeatTimeoutSec)

	rows, err := s.DB.QueryContext(ctx,
		`SELECT server_id, server_number, server_name, region_id, region_display, location,
		        host, port, max_capacity, online_players, status, is_enabled,
		        maintenance_mode, maintenance_message, last_heartbeat_at, last_health_check_at
		 FROM game_servers
		 WHERE region_id = $1
		 ORDER BY server_number ASC`,
		ActiveRegionID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to load servers")
		return
	}
	defer rows.Close()

	list := make([]ServerInfo, 0, 4)
	for rows.Next() {
		var item ServerInfo
		var hb, hc sql.NullTime
		var host string
		var port int
		if err := rows.Scan(
			&item.ServerID, &item.ServerNumber, &item.ServerName, &item.RegionID, &item.RegionDisplay, &item.Location,
			&host, &port, &item.MaxCapacity, &item.OnlinePlayers, &item.Status, &item.IsEnabled,
			&item.MaintenanceMode, &item.MaintenanceMessage, &hb, &hc,
		); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to scan server")
			return
		}
		if item.MaintenanceMode {
			item.Status = "maintenance"
		} else if !item.IsEnabled {
			item.Status = "offline"
		}
		if item.Status == "online" {
			item.Host = host
			item.Port = port
		}
		pct, lvl, col, isFull := ComputePopulation(item.OnlinePlayers, item.MaxCapacity, st)
		item.PopulationPct = pct
		item.PopulationLevel = lvl
		item.PopulationColor = col
		item.IsFull = isFull
		item.IsSelectable = item.IsEnabled && !item.MaintenanceMode && item.Status == "online" && !isFull && item.Host != "" && item.Port > 0
		if hb.Valid {
			t := hb.Time.UTC().Format(time.RFC3339)
			item.LastHeartbeatAt = &t
		}
		if hc.Valid {
			t := hc.Time.UTC().Format(time.RFC3339)
			item.LastHealthCheckAt = &t
		}
		list = append(list, item)
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"region_id":      ActiveRegionID,
		"region_display": ActiveRegionDisplay,
		"thresholds":     st,
		"legend": []map[string]string{
			{"color": "green", "label": "Few players (0–49%)"},
			{"color": "orange", "label": "Moderate population (50–89%)"},
			{"color": "red", "label": "High population / Full (90–100%)"},
		},
		"servers": list,
	})
}

type HeartbeatRequest struct {
	ServerID        string `json:"server_id"`
	Host            string `json:"host"`
	Port            int    `json:"port"`
	OnlinePlayers   *int   `json:"online_players,omitempty"`
	MaxCapacity     *int   `json:"max_capacity,omitempty"`
	MaintenanceMode *bool  `json:"maintenance_mode,omitempty"`
}

func (s *Service) heartbeatHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	if !checkServerAuth(r) {
		writeJSONError(w, http.StatusUnauthorized, "invalid server credentials")
		return
	}
	var req HeartbeatRequest
	if err := decodeJSON(r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	sid := strings.TrimSpace(req.ServerID)
	if sid == "" {
		writeJSONError(w, http.StatusBadRequest, "server_id is required")
		return
	}
	ctx := r.Context()
	st := s.loadPopSettings(ctx)
	s.reconcileState(ctx, st.HeartbeatTimeoutSec)

	// Authoritative session count from server_active_sessions
	var sessionCount int
	_ = s.DB.QueryRowContext(ctx,
		`SELECT COUNT(*) FROM server_active_sessions WHERE server_id = $1 AND expires_at > NOW()`,
		sid,
	).Scan(&sessionCount)

	online := sessionCount
	if req.OnlinePlayers != nil && *req.OnlinePlayers > online {
		online = *req.OnlinePlayers
	}

	var curMaint bool
	var curCap int
	var curHost string
	var curPort int
	err := s.DB.QueryRowContext(ctx,
		`SELECT maintenance_mode, max_capacity, host, port FROM game_servers WHERE server_id = $1`,
		sid,
	).Scan(&curMaint, &curCap, &curHost, &curPort)
	if errors.Is(err, sql.ErrNoRows) {
		writeJSONError(w, http.StatusNotFound, "unknown server_id")
		return
	} else if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	host := strings.TrimSpace(req.Host)
	if host == "" {
		host = curHost
	}
	port := req.Port
	if port <= 0 {
		port = curPort
	}
	capVal := curCap
	if req.MaxCapacity != nil && *req.MaxCapacity > 0 {
		capVal = *req.MaxCapacity
	}
	maint := curMaint
	if req.MaintenanceMode != nil {
		maint = *req.MaintenanceMode
	}
	newStatus := "online"
	if maint {
		newStatus = "maintenance"
	}

	_, err = s.DB.ExecContext(ctx,
		`UPDATE game_servers
		 SET host = $2, port = $3, max_capacity = $4, online_players = $5,
		     maintenance_mode = $6, status = $7,
		     last_heartbeat_at = NOW(), last_health_check_at = NOW(), updated_at = NOW()
		 WHERE server_id = $1`,
		sid, host, port, capVal, online, maint, newStatus,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update server heartbeat")
		return
	}

	pct, lvl, col, isFull := ComputePopulation(online, capVal, st)
	writeJSON(w, http.StatusOK, map[string]any{
		"ok":               true,
		"server_id":        sid,
		"status":           newStatus,
		"online_players":   online,
		"max_capacity":     capVal,
		"population_pct":   pct,
		"population_level": lvl,
		"population_color": col,
		"is_full":          isFull,
	})
}

func (s *Service) shutdownHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	if !checkServerAuth(r) {
		writeJSONError(w, http.StatusUnauthorized, "invalid server credentials")
		return
	}
	var req struct {
		ServerID string `json:"server_id"`
	}
	if err := decodeJSON(r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	sid := strings.TrimSpace(req.ServerID)
	if sid == "" {
		writeJSONError(w, http.StatusBadRequest, "server_id is required")
		return
	}
	ctx := r.Context()
	_, _ = s.DB.ExecContext(ctx, `DELETE FROM server_active_sessions WHERE server_id = $1`, sid)
	_, err := s.DB.ExecContext(ctx,
		`UPDATE game_servers SET status = 'offline', online_players = 0, updated_at = NOW() WHERE server_id = $1`,
		sid,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to mark server offline")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "server_id": sid, "status": "offline"})
}

type SelectServerRequest struct {
	ServerID    string `json:"server_id"`
	CharacterID int    `json:"character_id"`
}

func (s *Service) selectServerHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var req SelectServerRequest
	if err := decodeJSON(r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	sid := strings.TrimSpace(req.ServerID)
	if sid == "" {
		writeJSONError(w, http.StatusBadRequest, "server_id is required")
		return
	}
	ctx := r.Context()
	st := s.loadPopSettings(ctx)
	s.reconcileState(ctx, st.HeartbeatTimeoutSec)

	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database transaction error")
		return
	}
	defer tx.Rollback()

	var serverName, regionID, regionDisplay, host, status, maintMsg string
	var port, maxCap, online int
	var isEnabled, maint bool
	err = tx.QueryRowContext(ctx,
		`SELECT server_name, region_id, region_display, host, port, max_capacity, online_players,
		        status, is_enabled, maintenance_mode, maintenance_message
		 FROM game_servers
		 WHERE server_id = $1
		 FOR UPDATE`,
		sid,
	).Scan(&serverName, &regionID, &regionDisplay, &host, &port, &maxCap, &online, &status, &isEnabled, &maint, &maintMsg)
	if errors.Is(err, sql.ErrNoRows) {
		writeJSONError(w, http.StatusNotFound, "server not found")
		return
	} else if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	if regionID != ActiveRegionID {
		writeJSONError(w, http.StatusForbidden, "region is not active")
		return
	}
	if !isEnabled {
		writeJSONError(w, http.StatusServiceUnavailable, "server is currently disabled")
		return
	}
	if maint {
		msg := maintMsg
		if msg == "" {
			msg = "server is currently under maintenance"
		}
		writeJSONError(w, http.StatusServiceUnavailable, msg)
		return
	}
	if status != "online" || host == "" || port <= 0 {
		writeJSONError(w, http.StatusServiceUnavailable, "server is offline")
		return
	}

	// Check duplicate active session for this account
	var existingSid string
	err = tx.QueryRowContext(ctx,
		`SELECT server_id FROM server_active_sessions WHERE account_id = $1 AND expires_at > NOW()`,
		ident.AccountID,
	).Scan(&existingSid)
	if err == nil && existingSid != "" {
		if existingSid != sid {
			writeJSONError(w, http.StatusConflict, "account already has an active connection on another server")
			return
		}
		// Refresh existing session on same server without double-counting capacity
		_, _ = tx.ExecContext(ctx,
			`UPDATE server_active_sessions SET last_seen_at = NOW(), expires_at = NOW() + INTERVAL '30 minutes' WHERE account_id = $1`,
			ident.AccountID,
		)
	} else {
		// Enforce capacity atomically
		if online >= maxCap {
			writeJSONError(w, http.StatusConflict, "Server is FULL (100% capacity reached). Please try again later.")
			return
		}
		if req.CharacterID > 0 {
			var charOwner int
			var charServer string
			if err := tx.QueryRowContext(ctx,
				`SELECT account_id, assigned_server_id FROM characters WHERE id = $1 AND deleted_at IS NULL`,
				req.CharacterID,
			).Scan(&charOwner, &charServer); err != nil || charOwner != ident.AccountID {
				writeJSONError(w, http.StatusForbidden, "character does not belong to account")
				return
			}
			_, err = tx.ExecContext(ctx,
				`INSERT INTO server_active_sessions (server_id, account_id, character_id, expires_at)
				 VALUES ($1, $2, $3, NOW() + INTERVAL '30 minutes')
				 ON CONFLICT (account_id) DO UPDATE
				 SET server_id = EXCLUDED.server_id, character_id = EXCLUDED.character_id,
				     last_seen_at = NOW(), expires_at = EXCLUDED.expires_at`,
				sid, ident.AccountID, req.CharacterID,
			)
			if err != nil {
				writeJSONError(w, http.StatusInternalServerError, "failed to reserve server slot")
				return
			}
			online++
			_, _ = tx.ExecContext(ctx,
				`UPDATE game_servers SET online_players = $2, updated_at = NOW() WHERE server_id = $1`,
				sid, online,
			)
		}
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to commit server selection")
		return
	}

	pct, lvl, col, isFull := ComputePopulation(online, maxCap, st)
	writeJSON(w, http.StatusOK, map[string]any{
		"ok":               true,
		"server_id":        sid,
		"server_name":      serverName,
		"region_id":        regionID,
		"region_display":   regionDisplay,
		"host":             host,
		"port":             port,
		"online_players":   online,
		"max_capacity":     maxCap,
		"population_pct":   pct,
		"population_level": lvl,
		"population_color": col,
		"is_full":          isFull,
	})
}

func (s *Service) disconnectHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	ctx := r.Context()
	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var sid string
	err = tx.QueryRowContext(ctx,
		`DELETE FROM server_active_sessions WHERE account_id = $1 RETURNING server_id`,
		ident.AccountID,
	).Scan(&sid)
	if err == nil && sid != "" {
		_, _ = tx.ExecContext(ctx,
			`UPDATE game_servers SET online_players = GREATEST(online_players - 1, 0), updated_at = NOW() WHERE server_id = $1`,
			sid,
		)
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) requireDeveloperRole(r *http.Request) (auth.MeResponse, bool) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		return auth.MeResponse{}, false
	}
	var role string
	err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, ident.AccountID).Scan(&role)
	if err != nil {
		return auth.MeResponse{}, false
	}
	role = strings.ToLower(strings.TrimSpace(role))
	if role != "developer" && role != "admin" {
		return auth.MeResponse{}, false
	}
	return ident, true
}

func (s *Service) adminListHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	if _, ok := s.requireDeveloperRole(r); !ok {
		writeJSONError(w, http.StatusForbidden, "developer role required")
		return
	}
	s.listServersHandler(w, r)
}

type AdminServerConfigRequest struct {
	ServerID           string  `json:"server_id"`
	ServerName         *string `json:"server_name,omitempty"`
	MaxCapacity        *int    `json:"max_capacity,omitempty"`
	IsEnabled          *bool   `json:"is_enabled,omitempty"`
	MaintenanceMode    *bool   `json:"maintenance_mode,omitempty"`
	MaintenanceMessage *string `json:"maintenance_message,omitempty"`
}

func (s *Service) adminConfigHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPatch && r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := s.requireDeveloperRole(r)
	if !ok {
		writeJSONError(w, http.StatusForbidden, "developer role required")
		return
	}
	var req AdminServerConfigRequest
	if err := decodeJSON(r, &req); err != nil {
		writeJSONError(w, http.StatusBadRequest, err.Error())
		return
	}
	sid := strings.TrimSpace(req.ServerID)
	if sid == "" {
		writeJSONError(w, http.StatusBadRequest, "server_id is required")
		return
	}
	ctx := r.Context()
	var name, maintMsg string
	var maxCap int
	var enabled, maint bool
	err := s.DB.QueryRowContext(ctx,
		`SELECT server_name, max_capacity, is_enabled, maintenance_mode, maintenance_message
		 FROM game_servers WHERE server_id = $1`,
		sid,
	).Scan(&name, &maxCap, &enabled, &maint, &maintMsg)
	if errors.Is(err, sql.ErrNoRows) {
		writeJSONError(w, http.StatusNotFound, "server not found")
		return
	} else if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	if req.ServerName != nil && strings.TrimSpace(*req.ServerName) != "" {
		name = strings.TrimSpace(*req.ServerName)
	}
	if req.MaxCapacity != nil && *req.MaxCapacity >= 1 {
		maxCap = *req.MaxCapacity
	}
	if req.IsEnabled != nil {
		enabled = *req.IsEnabled
	}
	if req.MaintenanceMode != nil {
		maint = *req.MaintenanceMode
	}
	if req.MaintenanceMessage != nil {
		maintMsg = strings.TrimSpace(*req.MaintenanceMessage)
	}

	_, err = s.DB.ExecContext(ctx,
		`UPDATE game_servers
		 SET server_name = $2, max_capacity = $3, is_enabled = $4,
		     maintenance_mode = $5, maintenance_message = $6,
		     status = CASE WHEN $5 = TRUE THEN 'maintenance' WHEN $4 = FALSE THEN 'offline' ELSE status END,
		     updated_at = NOW()
		 WHERE server_id = $1`,
		sid, name, maxCap, enabled, maint, maintMsg,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update server config")
		return
	}

	// Audit log
	beforeBytes, _ := json.Marshal(map[string]string{"server_id": sid})
	details, _ := json.Marshal(req)
	_, _ = s.DB.ExecContext(ctx,
		`INSERT INTO admin_audit_logs (admin_account_id, admin_role, action, target_account_id, before_state, after_state, result)
		 VALUES ($1, 'developer', 'server_config_update', $1, $2::jsonb, $3::jsonb, 'success')`,
		ident.AccountID, string(beforeBytes), string(details),
	)

	writeJSON(w, http.StatusOK, map[string]any{
		"ok":                  true,
		"server_id":           sid,
		"server_name":         name,
		"max_capacity":        maxCap,
		"is_enabled":          enabled,
		"maintenance_mode":    maint,
		"maintenance_message": maintMsg,
	})
}

func (s *Service) healthHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	dbOK := s.DB != nil && s.DB.PingContext(ctx) == nil
	if !dbOK {
		writeJSON(w, http.StatusServiceUnavailable, map[string]any{
			"status":             "OFFLINE",
			"database_connected": false,
			"timestamp":          time.Now().UTC().Format(time.RFC3339),
		})
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"status":             "ONLINE",
		"database_connected": true,
		"uptime_seconds":     int64(time.Since(s.StartedAt).Seconds()),
		"timestamp":          time.Now().UTC().Format(time.RFC3339),
	})
}

func (s *Service) adminDiagnosticsHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	if _, ok := s.requireDeveloperRole(r); !ok {
		writeJSONError(w, http.StatusForbidden, "GM or Developer role required")
		return
	}

	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	dbOK := s.DB != nil && s.DB.PingContext(ctx) == nil
	st := s.loadPopSettings(ctx)

	var mem runtime.MemStats
	runtime.ReadMemStats(&mem)

	serversOut := []map[string]any{}
	totalOnline := 0
	totalCap := 0
	anyGameOnline := false
	rows, err := s.DB.QueryContext(ctx,
		`SELECT server_id, server_name, online_players, max_capacity, status, last_heartbeat_at
		 FROM game_servers WHERE region_id = $1 ORDER BY server_number ASC`, ActiveRegionID)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var sid, sname, status string
			var online, capVal int
			var lastHB sql.NullTime
			if rows.Scan(&sid, &sname, &online, &capVal, &status, &lastHB) == nil {
				liveStatus := "OFFLINE"
				var hbStr any = nil
				if lastHB.Valid {
					hbStr = lastHB.Time.UTC().Format(time.RFC3339)
					if status == "ONLINE" && time.Since(lastHB.Time) <= time.Duration(st.HeartbeatTimeoutSec)*time.Second {
						liveStatus = "ONLINE"
						anyGameOnline = true
					}
				}
				totalOnline += online
				totalCap += capVal
				serversOut = append(serversOut, map[string]any{
					"server_id":         sid,
					"server_name":       sname,
					"status":            liveStatus,
					"online_players":    online,
					"max_capacity":      capVal,
					"last_heartbeat_at": hbStr,
				})
			}
		}
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"backend_status":       func() string { if dbOK { return "ONLINE" }; return "DEGRADED" }(),
		"game_server_status":   func() string { if anyGameOnline { return "ONLINE" }; return "OFFLINE" }(),
		"database_connected":   dbOK,
		"uptime_seconds":       int64(time.Since(s.StartedAt).Seconds()),
		"last_recovery_at":     s.LastRecoveryAt.UTC().Format(time.RFC3339),
		"cpu_count":            runtime.NumCPU(),
		"goroutines":           runtime.NumGoroutine(),
		"memory_alloc_mb":      math.Round(float64(mem.Alloc)/1024.0/1024.0*100) / 100,
		"total_online_players": totalOnline,
		"total_capacity":       totalCap,
		"servers":              serversOut,
		"timestamp":            time.Now().UTC().Format(time.RFC3339),
	})
}

func decodeJSON(r *http.Request, dst any) error {
	r.Body = http.MaxBytesReader(nil, r.Body, MaxJSONBodyBytes)
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	if err := dec.Decode(dst); err != nil {
		return errors.New("invalid JSON payload")
	}
	return nil
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
