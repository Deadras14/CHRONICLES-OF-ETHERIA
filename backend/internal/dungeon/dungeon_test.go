package dungeon

import "testing"

func TestDungeonCatalogAndRewards(t *testing.T) {
	d, ok := Dungeons["forgotten_catacombs"]
	if !ok {
		t.Fatalf("expected forgotten_catacombs dungeon definition")
	}
	if d.TotalStages != 4 || d.RecommendedLevel < 1 {
		t.Fatalf("invalid dungeon config: %+v", d)
	}
	for _, key := range []string{"elite", "boss", "treasure", "completion"} {
		if len(ValidClaimRewards[key]) == 0 {
			t.Fatalf("missing reward definition for %s", key)
		}
	}
}
