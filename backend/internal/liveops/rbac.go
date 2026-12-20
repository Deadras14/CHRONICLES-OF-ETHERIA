package liveops

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

const (
	RolePlayer    = "player"
	RoleGM        = "gm"
	RoleDeveloper = "developer"
	RoleAdmin     = "admin"
)

var RolePermissions = map[string]map[string]bool{
	RolePlayer: {},
	RoleGM: {
		"inspect_player":       true,
		"support_action":       true,
		"create_test_char":     true,
		"grant_test_gear":      true,
		"grant_max_skills":     true,
		"test_monster_spawn":   true,
		"teleport_implemented": true,
	},
	RoleDeveloper: {
		"inspect_player":       true,
		"support_action":       true,
		"create_test_char":     true,
		"grant_test_gear":      true,
		"grant_max_skills":     true,
		"test_monster_spawn":   true,
		"teleport_implemented": true,
		"server_diagnostics":   true,
		"view_audit_logs":      true,
		"quest_test_tools":     true,
		"assign_role":          true,
	},
	RoleAdmin: {
		"inspect_player":       true,
		"support_action":       true,
		"create_test_char":     true,
		"grant_test_gear":      true,
		"grant_max_skills":     true,
		"test_monster_spawn":   true,
		"teleport_implemented": true,
		"server_diagnostics":   true,
		"view_audit_logs":      true,
		"quest_test_tools":     true,
		"assign_role":          true,
	},
}

func NormalizeRole(r string) string {
	switch strings.ToLower(strings.TrimSpace(r)) {
	case RoleGM, "game_master":
		return RoleGM
	case RoleDeveloper:
		return RoleDeveloper
	case RoleAdmin:
		return RoleAdmin
	case RolePlayer:
		return RolePlayer
	default:
		return ""
	}
}

func IsValidRole(r string) bool {
	return NormalizeRole(r) != ""
}

func HasPermission(role, perm string) bool {
	norm := NormalizeRole(role)
	perms, ok := RolePermissions[norm]
	if !ok {
		return false
	}
	return perms[perm]
}

func (s *Service) getAccountRole(r *http.Request, accountID int) string {
	var role string
	err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, accountID).Scan(&role)
	if err != nil {
		return RolePlayer
	}
	norm := NormalizeRole(role)
	if norm == "" {
		return RolePlayer
	}
	return norm
}

func (s *Service) writeAuditLog(r *http.Request, adminID int, adminRole, action string, targetAcct, targetChar *int, beforeObj, afterObj any, result string) {
	bJSON, _ := json.Marshal(beforeObj)
	aJSON, _ := json.Marshal(afterObj)
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO admin_audit_logs (admin_account_id, admin_role, action, target_account_id, target_character_id, before_state, after_state, result)
		 VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
		adminID, adminRole, action, targetAcct, targetChar, string(bJSON), string(aJSON), result,
	)
}

func (s *Service) rbacMeHandler(w http.ResponseWriter, r *http.Request) {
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
	writeJSON(w, http.StatusOK, map[string]any{
		"account_id":  ident.AccountID,
		"role":        role,
		"permissions": RolePermissions[role],
	})
}

func (s *Service) rbacAssignRoleHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	adminRole := s.getAccountRole(r, ident.AccountID)
	if !HasPermission(adminRole, "assign_role") {
		s.writeAuditLog(r, ident.AccountID, adminRole, "assign_role", nil, nil, nil, nil, "denied")
		writeErr(w, http.StatusForbidden, "developer or admin role required")
		return
	}
	var body struct {
		TargetAccountID int    `json:"target_account_id"`
		NewRole         string `json:"new_role"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.TargetAccountID <= 0 || !IsValidRole(body.NewRole) {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	if body.TargetAccountID == ident.AccountID {
		s.writeAuditLog(r, ident.AccountID, adminRole, "assign_role", &body.TargetAccountID, nil, nil, map[string]any{"attempted_role": body.NewRole}, "denied_self_change")
		writeErr(w, http.StatusForbidden, "cannot change own role")
		return
	}
	newRole := strings.ToLower(strings.TrimSpace(body.NewRole))
	var oldRole string
	err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, body.TargetAccountID).Scan(&oldRole)
	if err == sql.ErrNoRows {
		writeErr(w, http.StatusNotFound, "target account not found")
		return
	}
	_, err = s.DB.ExecContext(r.Context(), `UPDATE accounts SET role = $1 WHERE id = $2`, newRole, body.TargetAccountID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not update role")
		return
	}
	s.writeAuditLog(r, ident.AccountID, adminRole, "assign_role", &body.TargetAccountID, nil,
		map[string]any{"role": oldRole}, map[string]any{"role": newRole}, "success")
	writeJSON(w, http.StatusOK, map[string]any{
		"target_account_id": body.TargetAccountID, "old_role": oldRole, "new_role": newRole,
	})
}

func (s *Service) rbacTestCharacterHandler(w http.ResponseWriter, r *http.Request) {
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
	if !HasPermission(role, "create_test_char") {
		s.writeAuditLog(r, ident.AccountID, role, "create_test_character", nil, nil, nil, nil, "denied")
		writeErr(w, http.StatusForbidden, "gm or developer role required")
		return
	}
	var body struct {
		Name    string `json:"name"`
		ClassID string `json:"class_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	cls := strings.ToLower(strings.TrimSpace(body.ClassID))
	switch cls {
	case "warrior", "mage", "archer", "thief", "cleric":
	default:
		writeErr(w, http.StatusBadRequest, "invalid class_id")
		return
	}
	name := strings.TrimSpace(body.Name)
	if len(name) < 3 || len(name) > 24 {
		writeErr(w, http.StatusBadRequest, "invalid character name")
		return
	}
	var charID int
	err := s.DB.QueryRowContext(r.Context(),
		`INSERT INTO characters (account_id, name, normalized_name, class_id, level, experience, last_map_id, world_x, world_y, world_z, world_yaw, is_test_character)
		 VALUES ($1, $2, $3, $4, 100, 0, 'asteria', 0.0, 0.25, 11.0, 0.0, TRUE) RETURNING id`,
		ident.AccountID, name, strings.ToLower(name), cls,
	).Scan(&charID)
	if err != nil {
		writeErr(w, http.StatusConflict, "could not create test character (name may exist)")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO character_skill_trees (character_id, unspent_points) VALUES ($1, 297) ON CONFLICT (character_id) DO NOTHING`,
		charID,
	)
	s.writeAuditLog(r, ident.AccountID, role, "create_test_character", &ident.AccountID, &charID,
		nil, map[string]any{"name": name, "class_id": cls, "level": 100, "skill_points": 297, "is_test_character": true}, "success")
	writeJSON(w, http.StatusCreated, map[string]any{
		"character_id": charID, "name": name, "class_id": cls, "level": 100,
		"skill_points": 297, "is_test_character": true, "last_map_id": "asteria",
	})
}

func (s *Service) rbacAuditHandler(w http.ResponseWriter, r *http.Request) {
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
	if !HasPermission(role, "view_audit_logs") {
		writeErr(w, http.StatusForbidden, "developer or admin role required")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT id, admin_account_id, admin_role, action, result, created_at FROM admin_audit_logs ORDER BY id DESC LIMIT 50`,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not query audit logs")
		return
	}
	defer rows.Close()
	logs := []map[string]any{}
	for rows.Next() {
		var id, aid int
		var arole, act, res, ts string
		if err := rows.Scan(&id, &aid, &arole, &act, &res, &ts); err == nil {
			logs = append(logs, map[string]any{
				"id": id, "admin_account_id": aid, "admin_role": arole,
				"action": act, "result": res, "created_at": ts,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"audit_logs": logs})
}
