package progression

import "testing"

func TestMonsterCatalogAndRewards(t *testing.T) {
	if len(MonsterCatalog) < 12 {
		t.Fatalf("expected at least 12 monsters in catalog, got %d", len(MonsterCatalog))
	}
	slime := MonsterCatalog["tiny_slime"]
	titan := MonsterCatalog["void_titan"]
	sXP, sGold := ComputeMonsterRewards(slime)
	tXP, tGold := ComputeMonsterRewards(titan)
	if sXP <= 0 || sGold <= 0 {
		t.Fatalf("expected positive rewards for slime, got xp=%d gold=%d", sXP, sGold)
	}
	if tXP <= sXP || tGold <= sGold {
		t.Fatalf("expected boss rewards (%d/%d) > slime (%d/%d)", tXP, tGold, sXP, sGold)
	}
}
