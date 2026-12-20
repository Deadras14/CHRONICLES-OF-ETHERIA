package security

import (
	"testing"
	"time"
)

func TestClientIntegrityVersionAndTamperDetection(t *testing.T) {
	expected := map[string]string{
		"res://scripts/raid/raid_config.gd": "abc123",
		"user://graphics_settings.cfg":      "should_be_ignored",
	}
	// Valid build & matching hash (user config omitted/modified is allowed!)
	okRes := ValidateClientIntegrity(IntegrityCheckRequest{
		ClientVersion: "0.47.0",
		ResourceHash:  map[string]string{"res://scripts/raid/raid_config.gd": "abc123"},
	}, expected)
	if !okRes.Valid || okRes.Status != "valid" {
		t.Fatalf("expected valid client integrity, got %+v", okRes)
	}
	// Outdated / modified build version rejected
	oldRes := ValidateClientIntegrity(IntegrityCheckRequest{ClientVersion: "0.10.0"}, expected)
	if oldRes.Valid || oldRes.Status != "outdated" {
		t.Fatalf("expected outdated rejection, got %+v", oldRes)
	}
	// Tampered protected resource hash detected
	tampRes := ValidateClientIntegrity(IntegrityCheckRequest{
		ClientVersion: "0.47.0",
		ResourceHash:  map[string]string{"res://scripts/raid/raid_config.gd": "tampered999"},
	}, expected)
	if tampRes.Valid || tampRes.Status != "tampered" || len(tampRes.MismatchedFiles) != 1 {
		t.Fatalf("expected tampered detection, got %+v", tampRes)
	}
}

func TestReplayProtectionForgedRPCAndCombatHackPrevention(t *testing.T) {
	ng := NewNonceGuard()
	now := time.Now().UTC()
	if ok, _ := ng.ValidateAndConsume("nonce_unique_0001", now.Unix(), now); !ok {
		t.Fatalf("expected fresh nonce to succeed")
	}
	if ok, rsn := ng.ValidateAndConsume("nonce_unique_0001", now.Unix(), now); ok || rsn != "replayed_request_nonce" {
		t.Fatalf("expected replay attack rejection, got ok=%v rsn=%s", ok, rsn)
	}

	// Forged peer identity & unauthorized admin RPC
	if ok, _, cat := ValidateRPCAuthorization(99, 10, "cast_skill", "player"); ok || cat != ThreatRPCAbuse {
		t.Fatalf("expected forged peer RPC rejection")
	}
	if ok, _, cat := ValidateRPCAuthorization(10, 10, "admin_grant_gold", "player"); ok || cat != ThreatUnauthorizedAdmin {
		t.Fatalf("expected unauthorized admin RPC rejection")
	}
	if ok, _, _ := ValidateRPCAuthorization(10, 10, "admin_grant_gold", "developer"); !ok {
		t.Fatalf("expected developer admin RPC to be allowed")
	}

	// Impossible damage & attack speed rejected server-side
	if ok, _, cat := ValidateServerCombatIntegrity(999999, 4500, 500, 350, 25, 80); ok || cat != ThreatCombatHack {
		t.Fatalf("expected damage manipulation rejection")
	}
	if ok, _, cat := ValidateServerCombatIntegrity(500, 4500, 40, 350, 25, 80); ok || cat != ThreatSpeedHack {
		t.Fatalf("expected attack speed hack rejection")
	}
	// Legitimate high-speed gameplay accepted
	if ok, _, _ := ValidateServerCombatIntegrity(1200, 4500, 360, 350, 45, 80); !ok {
		t.Fatalf("expected legitimate fast gameplay to pass")
	}
}

func TestUnifiedAIThreatClassificationAndAuditHashChain(t *testing.T) {
	res := ClassifyThreatSignals(AntiHackSignalBundle{
		TelemetrySnapshot:    TelemetrySnapshot{AccountID: 77, CharacterID: 701, TeleportViolations: 2},
		ClientTampered:       true,
		ForgedRPCAttempts:    2,
		UnauthorizedAdminHit: true,
	})
	if res.RiskLevel != RiskCritical || res.AutoPermanentBan {
		t.Fatalf("expected CRITICAL with AutoPermanentBan=false, got %+v", res)
	}
	h1 := ComputeAuditEntryHash("genesis", 1, 77, "temp_suspension", "Verified RPC & tamper logs")
	h2 := ComputeAuditEntryHash(h1, 1, 77, "permanent_ban", "Developer confirmed exploit")
	if len(h1) != 64 || h1 == h2 {
		t.Fatalf("expected valid tamper-evident SHA-256 chain")
	}
}
