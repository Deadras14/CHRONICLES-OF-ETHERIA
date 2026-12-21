package progression

import "testing"

func TestSplitPartyRewardConservesRewardAndGivesRemainderToKiller(t *testing.T) {
	shares := SplitPartyReward(101, 4)
	if len(shares) != 4 {
		t.Fatalf("expected four shares, got %d", len(shares))
	}
	if shares[0] != 26 || shares[1] != 25 || shares[2] != 25 || shares[3] != 25 {
		t.Fatalf("unexpected shares: %v", shares)
	}
	var total int64
	for _, share := range shares {
		total += share
	}
	if total != 101 {
		t.Fatalf("party shares lost reward: got %d", total)
	}
	if got := SplitPartyReward(5, 0); len(got) != 0 {
		t.Fatalf("expected no shares for empty party, got %v", got)
	}
}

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
