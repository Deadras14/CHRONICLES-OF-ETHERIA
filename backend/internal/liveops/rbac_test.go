package liveops

import "testing"

func TestRBACPermissionMatrix(t *testing.T) {
	if HasPermission(RolePlayer, "create_test_char") || HasPermission(RolePlayer, "inspect_player") {
		t.Fatal("player must never have administrative permissions")
	}
	if !HasPermission(RoleGM, "create_test_char") || !HasPermission(RoleGM, "grant_test_gear") {
		t.Fatal("gm must have test char and test gear permissions")
	}
	if HasPermission(RoleGM, "server_diagnostics") || HasPermission(RoleGM, "assign_role") || HasPermission(RoleGM, "view_audit_logs") {
		t.Fatal("gm must NOT have developer-only permissions")
	}
	if !HasPermission(RoleDeveloper, "server_diagnostics") || !HasPermission(RoleDeveloper, "assign_role") || !HasPermission(RoleDeveloper, "view_audit_logs") {
		t.Fatal("developer must have diagnostics, role assignment, and audit log permissions")
	}
}
