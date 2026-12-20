package progression

import "testing"

func TestDeathPenaltyCalculation(t *testing.T) {
	if ComputeDeathPenaltyXP(0, "normal") != 0 {
		t.Fatalf("expected 0 XP loss at 0 XP")
	}
	if loss := ComputeDeathPenaltyXP(1000, "normal"); loss != 20 {
		t.Fatalf("expected 20 XP loss (2%%), got %d", loss)
	}
	if loss := ComputeDeathPenaltyXP(1000, "elite"); loss != 40 {
		t.Fatalf("expected 40 XP loss (4%%), got %d", loss)
	}
	if loss := ComputeDeathPenaltyXP(1000, "boss"); loss != 60 {
		t.Fatalf("expected 60 XP loss (6%%), got %d", loss)
	}
	if _, ok := ValidSavePoints["asteria_town"]; !ok {
		t.Fatalf("missing default asteria_town save point")
	}
}
