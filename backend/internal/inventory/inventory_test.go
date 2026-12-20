package inventory

import "testing"

func TestItemCatalogAndClassCompatibility(t *testing.T) {
	sword, ok := ItemCatalog["wpn_iron_sword"]
	if !ok {
		t.Fatal("missing wpn_iron_sword in ItemCatalog")
	}
	if !IsClassAllowed(sword, "warrior") {
		t.Fatal("warrior should be allowed to equip wpn_iron_sword")
	}
	if IsClassAllowed(sword, "mage") {
		t.Fatal("mage should NOT be allowed to equip wpn_iron_sword")
	}
	staff := ItemCatalog["wpn_apprentice_staff"]
	if !IsClassAllowed(staff, "mage") || IsClassAllowed(staff, "thief") {
		t.Fatal("staff class restriction failed")
	}
}

func TestEnhancementProgressionAndBounds(t *testing.T) {
	base := map[string]int{"attack": 20, "hp": 50}
	s0 := ComputeEnhancedStats(base, 0)
	s7 := ComputeEnhancedStats(base, 7)
	s10 := ComputeEnhancedStats(base, 10)
	if s0["attack"] != 20 {
		t.Fatalf("expected +0 attack=20, got %d", s0["attack"])
	}
	if s7["attack"] <= s0["attack"] || s10["attack"] <= s7["attack"] {
		t.Fatalf("expected monotonic enhancement scaling: +0=%d +7=%d +10=%d", s0["attack"], s7["attack"], s10["attack"])
	}
	if _, _, ok := RollEnhancementAttempt(10, false, false); ok {
		t.Fatal("enhancement above +10 must be rejected")
	}
}
