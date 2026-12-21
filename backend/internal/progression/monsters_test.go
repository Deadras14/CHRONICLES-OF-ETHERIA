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

func TestBossLootRollUsesGrantableCatalogItems(t *testing.T) {
	drops := rollMonsterDrops(MonsterCatalog["void_titan"])
	foundGuaranteedEnhancement := false
	for _, drop := range drops {
		if drop.itemID == "mat_enhance_stone" && drop.quantity == 1 {
			foundGuaranteedEnhancement = true
		}
	}
	if !foundGuaranteedEnhancement {
		t.Fatal("boss kill must include its guaranteed enhancement stone drop")
	}
}
