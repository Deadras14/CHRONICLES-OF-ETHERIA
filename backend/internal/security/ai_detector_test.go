package security

import "testing"

func TestAIExploitDetectionsAndZeroAutoPermanentBan(t *testing.T) {
	// 1. Confirmed teleport + speed exploit
	tp := EvaluateAccountRisk(TelemetrySnapshot{
		AccountID: 10, CharacterID: 101,
		TeleportViolations: 3, SpeedViolations: 4, AvgLatencyMs: 35,
	})
	if tp.RiskLevel != RiskCritical || tp.AutoPermanentBan {
		t.Fatalf("expected CRITICAL with AutoPermanentBan=false, got %+v", tp)
	}

	// 2. Combat cooldown + mana + damage bypass
	combat := EvaluateAccountRisk(TelemetrySnapshot{
		AccountID: 11, CharacterID: 102,
		CombatViolations: 2, CooldownViolations: 3, ManaViolations: 2,
	})
	if combat.RiskLevel != RiskCritical && combat.RiskLevel != RiskHigh {
		t.Fatalf("expected HIGH/CRITICAL for combat exploit, got %+v", combat)
	}

	// 3. Item & currency duplication exploit
	econ := EvaluateAccountRisk(TelemetrySnapshot{
		AccountID: 12, CharacterID: 103,
		DuplicateAttempts: 2, CurrencyAnomalies: 1,
	})
	if econ.Category != "economy_exploit" || econ.RiskLevel != RiskCritical {
		t.Fatalf("expected CRITICAL economy_exploit, got %+v", econ)
	}

	// 4. Mechanical bot automation (identical 500ms intervals for 3 hours)
	bot := EvaluateAccountRisk(TelemetrySnapshot{
		AccountID: 13, CharacterID: 104,
		ActionIntervalsMs: []float64{500, 501, 500, 499, 500, 500, 501, 500, 500, 499, 500, 500},
		ContinuousHours:   3.5,
	})
	if bot.Category != "bot_automation" || bot.RiskScore < 30 {
		t.Fatalf("expected bot_automation flag, got %+v", bot)
	}
}

func TestLegitimateGameplayAndLagNotFalselyBanned(t *testing.T) {
	// Legitimate fast human gameplay & repetitive farming (natural human timing variance)
	human := EvaluateAccountRisk(TelemetrySnapshot{
		AccountID: 20, CharacterID: 201,
		ActionIntervalsMs: []float64{380, 445, 520, 390, 610, 430, 495, 560, 410, 480, 530, 450},
		ContinuousHours:   4.0,
		AvgLatencyMs:      45,
	})
	if human.RiskLevel != RiskNormal || human.AutoPermanentBan {
		t.Fatalf("legitimate human farming falsely flagged: %+v", human)
	}

	// High-latency player with 1 minor speed jitter spike must stay LOW/NORMAL
	laggy := EvaluateAccountRisk(TelemetrySnapshot{
		AccountID: 21, CharacterID: 202,
		SpeedViolations: 1,
		AvgLatencyMs:    240,
	})
	if laggy.RiskLevel != RiskNormal && laggy.RiskLevel != RiskLow {
		t.Fatalf("laggy player over-penalized: %+v", laggy)
	}
}
