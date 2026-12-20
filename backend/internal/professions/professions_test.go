package professions

import (
	"testing"

	"chronicles-backend/backend/internal/inventory"
)

func TestRankProgressionAndRecipes(t *testing.T) {
	if ComputeRankFromXP(0) != 0 {
		t.Fatalf("expected rank 0 at 0 XP")
	}
	if ComputeRankFromXP(100) != 1 || ComputeRankFromXP(299) != 1 {
		t.Fatalf("expected rank 1 at 100-299 XP")
	}
	if ComputeRankFromXP(300) != 2 || ComputeRankFromXP(700) != 3 || ComputeRankFromXP(1400) != 4 {
		t.Fatalf("rank thresholds mismatch")
	}
	if ComputeRankFromXP(99999) != MaxRankIndex {
		t.Fatalf("rank should cap at MaxRankIndex")
	}

	for id, rec := range Recipes {
		if _, ok := inventory.ItemCatalog[rec.OutputItemID]; !ok {
			t.Fatalf("recipe %s output %s missing from inventory catalog", id, rec.OutputItemID)
		}
		for _, m := range rec.Materials {
			if _, ok := inventory.ItemCatalog[m.ItemID]; !ok {
				t.Fatalf("recipe %s material %s missing from inventory catalog", id, m.ItemID)
			}
		}
	}

	for id, nd := range GatheringNodes {
		if _, ok := inventory.ItemCatalog[nd.ResourceItemID]; !ok {
			t.Fatalf("node %s resource %s missing from inventory catalog", id, nd.ResourceItemID)
		}
	}

	if Distance2D(0, 0, 3, 4) != 5.0 {
		t.Fatalf("expected distance 5.0")
	}
}
