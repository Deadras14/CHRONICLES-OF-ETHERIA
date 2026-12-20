package raid

import "testing"

func TestScaledBossHPSubLinear(t *testing.T) {
	hp1 := ComputeScaledBossHP("normal", 1)
	hp5 := ComputeScaledBossHP("normal", 5)
	hp10 := ComputeScaledBossHP("normal", 10)
	hp20 := ComputeScaledBossHP("normal", 20)
	if hp1 != 50000 {
		t.Fatalf("expected 50000 for 1p normal, got %d", hp1)
	}
	if !(hp1 < hp5 && hp5 < hp10 && hp10 < hp20) {
		t.Fatalf("expected monotonic scaling: 1p=%d 5p=%d 10p=%d 20p=%d", hp1, hp5, hp10, hp20)
	}
	// Ensure 10-player HP is NOT raw 10x multiplication (sub-linear balance)
	if hp10 >= hp1*10 {
		t.Fatalf("expected sub-linear scaling for 10p, got %d >= %d", hp10, hp1*10)
	}
	hpHard := ComputeScaledBossHP("hard", 10)
	hpElite := ComputeScaledBossHP("elite", 10)
	if !(hp10 < hpHard && hpHard < hpElite) {
		t.Fatalf("expected normal < hard < elite: %d < %d < %d", hp10, hpHard, hpElite)
	}
}

func TestBossPhaseThresholds(t *testing.T) {
	if p := ComputeBossPhase(100000, 100000); p != 1 {
		t.Fatalf("expected phase 1 at 100%%, got %d", p)
	}
	if p := ComputeBossPhase(75000, 100000); p != 2 {
		t.Fatalf("expected phase 2 at 75%%, got %d", p)
	}
	if p := ComputeBossPhase(45000, 100000); p != 3 {
		t.Fatalf("expected phase 3 at 45%%, got %d", p)
	}
	if p := ComputeBossPhase(20000, 100000); p != 4 {
		t.Fatalf("expected phase 4 at 20%%, got %d", p)
	}
}

func TestFairContributionRewardsAcrossAllClasses(t *testing.T) {
	// Cleric with 0 damage but strong healing + mechanics must still earn heroic tier!
	cleric := EvaluateContributionReward("elite", "contribution", ContributionInput{
		DamageDealt:   0,
		HealingDone:   10000,
		MechanicsDone: 2,
		RoleClass:     "Cleric",
	})
	if !cleric.Eligible || cleric.Tier != "heroic" {
		t.Fatalf("expected Cleric healer to earn heroic tier, got %+v", cleric)
	}
	// Warrior tank doing mechanics + moderate damage
	tank := EvaluateContributionReward("normal", "personal", ContributionInput{
		DamageDealt:   4000,
		HealingDone:   0,
		MechanicsDone: 3,
		RoleClass:     "Warrior",
	})
	if !tank.Eligible || tank.Tier != "heroic" {
		t.Fatalf("expected Warrior tank to earn heroic tier, got %+v", tank)
	}
	// AFK player with zero contribution must be ineligible
	afk := EvaluateContributionReward("normal", "personal", ContributionInput{})
	if afk.Eligible {
		t.Fatalf("expected zero-contribution player to be ineligible")
	}
}

func TestValidationHelpers(t *testing.T) {
	for _, n := range []int{5, 10, 15, 20} {
		if !IsValidPartySize(n) {
			t.Fatalf("expected %d to be valid party size", n)
		}
	}
	if IsValidPartySize(7) || IsValidPartySize(25) {
		t.Fatalf("expected invalid party sizes to be rejected")
	}
	if !IsValidDifficulty("normal") || !IsValidDifficulty("hard") || !IsValidDifficulty("elite") || IsValidDifficulty("mythic") {
		t.Fatalf("unexpected difficulty validation result")
	}
}
