package marketplace

import "testing"

func TestTradeabilityAndFeeMath(t *testing.T) {
	if IsItemTradeable("qst_survey_ledger", "quest") {
		t.Fatal("quest items must not be tradeable")
	}
	if IsItemTradeable("gm_admin_sword", "weapon") {
		t.Fatal("gm_ items must not be tradeable")
	}
	if !IsItemTradeable("mat_iron_ore", "material") {
		t.Fatal("mat_iron_ore must be tradeable")
	}
	fee, proceeds := ComputeFeeAndProceeds(1000)
	if fee != 50 || proceeds != 950 {
		t.Fatalf("expected fee=50 proceeds=950, got fee=%d proceeds=%d", fee, proceeds)
	}
}
