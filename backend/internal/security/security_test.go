package security

import "testing"

func TestMovementAntiCheat(t *testing.T) {
	// Normal movement within maxSpeed + latency jitter
	if ok, rsn, _ := ValidateMovementDelta(0, 0, 0, 3.0, 0.25, 0, 0.5, 6.5, 2.5, false); !ok {
		t.Fatalf("expected valid movement, got %s", rsn)
	}
	// Speed hack
	if ok, rsn, _ := ValidateMovementDelta(0, 0, 0, 14.0, 0.25, 0, 0.5, 6.5, 2.5, false); ok || rsn != "speed_limit_exceeded" {
		t.Fatalf("expected speed_limit_exceeded, got ok=%v rsn=%s", ok, rsn)
	}
	// Unauthorized teleport
	if ok, rsn, _ := ValidateMovementDelta(0, 0, 0, 45.0, 0.25, 0, 0.2, 6.5, 2.5, false); ok || rsn != "unauthorized_teleport" {
		t.Fatalf("expected unauthorized_teleport, got ok=%v rsn=%s", ok, rsn)
	}
	// Movement while dead
	if ok, rsn, _ := ValidateMovementDelta(0, 0, 0, 2.0, 0.25, 0, 0.5, 6.5, 2.5, true); ok || rsn != "movement_while_dead" {
		t.Fatalf("expected movement_while_dead, got ok=%v rsn=%s", ok, rsn)
	}
}

func TestCombatAntiCheat(t *testing.T) {
	if ok, rsn, _ := ValidateCombatAction(2.0, 2.5, 0.9, true, 50, 15, 0.0); !ok {
		t.Fatalf("expected valid combat, got %s", rsn)
	}
	if ok, rsn, _ := ValidateCombatAction(8.0, 2.5, 0.9, true, 50, 15, 0.0); ok || rsn != "out_of_range" {
		t.Fatalf("expected out_of_range, got ok=%v rsn=%s", ok, rsn)
	}
	if ok, rsn, _ := ValidateCombatAction(2.0, 2.5, -0.8, true, 50, 15, 0.0); ok || rsn != "invalid_facing_direction" {
		t.Fatalf("expected invalid_facing_direction, got ok=%v rsn=%s", ok, rsn)
	}
	if ok, rsn, _ := ValidateCombatAction(2.0, 2.5, 0.9, true, 5, 15, 0.0); ok || rsn != "insufficient_mana" {
		t.Fatalf("expected insufficient_mana, got ok=%v rsn=%s", ok, rsn)
	}
	if ok, rsn, _ := ValidateCombatAction(2.0, 2.5, 0.9, true, 50, 15, 1.5); ok || rsn != "cooldown_bypass_attempt" {
		t.Fatalf("expected cooldown_bypass_attempt, got ok=%v rsn=%s", ok, rsn)
	}
}

func TestAntiBotFalsePositiveControl(t *testing.T) {
	bm := NewBehaviorMonitor()
	// Legitimate player grinding with natural timing & movement variation -> must stay NORMAL
	for i := 0; i < 15; i++ {
		sc, risk := bm.RecordAction(1, 520.0+float64((i%4)*85), float64(i)*0.7, float64(i%3)*0.5)
		if sc != 0 || risk != RiskNormal {
			t.Fatalf("false positive on legitimate grinding: score=%d risk=%s", sc, risk)
		}
	}
	// Mechanical stationary bot (exact 500ms interval, exact same spot) -> must flag
	var botScore int
	var botRisk RiskLevel
	for i := 0; i < 12; i++ {
		botScore, botRisk = bm.RecordAction(2, 500.0, 10.0, 10.0)
	}
	if botScore < 10 || botRisk == RiskNormal {
		t.Fatalf("expected bot detection, got score=%d risk=%s", botScore, botRisk)
	}
}
