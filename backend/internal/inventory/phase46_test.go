package inventory

import "testing"

func TestEquipmentSetBonusesOnlyWhenEquipped(t *testing.T) {
	none := ComputeSetBonuses(map[string]int{"set_dragon_knight": 1})
	if len(none) != 0 {
		t.Fatalf("expected 0 bonuses for 1 piece, got %+v", none)
	}
	two := ComputeSetBonuses(map[string]int{"set_dragon_knight": 2})
	if two["hp"] != 120 || two["defense"] != 18 {
		t.Fatalf("expected 2pc dragon knight bonus, got %+v", two)
	}
	six := ComputeSetBonuses(map[string]int{"set_dragon_knight": 6})
	if six["hp"] != 380 || six["str"] != 15 || six["attack"] != 35 {
		t.Fatalf("expected cumulative 2+4+6pc dragon knight bonus, got %+v", six)
	}
}

func TestAuthoritativeRarityBonusesDeterministic(t *testing.T) {
	c := AuthoritativeRarityBonuses("common", "warrior")
	if len(c) != 0 {
		t.Fatalf("expected common to have 0 rarity bonus, got %+v", c)
	}
	r1 := AuthoritativeRarityBonuses("rare", "mage")
	r2 := AuthoritativeRarityBonuses("rare", "mage")
	leg := AuthoritativeRarityBonuses("legendary", "mage")
	if r1["int"] != r2["int"] || r1["magic_attack"] != r2["magic_attack"] {
		t.Fatalf("expected deterministic rarity bonuses")
	}
	if leg["magic_attack"] <= r1["magic_attack"] {
		t.Fatalf("expected legendary > rare magic_attack: %d vs %d", leg["magic_attack"], r1["magic_attack"])
	}
}
