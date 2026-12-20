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
