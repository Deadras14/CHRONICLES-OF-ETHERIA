package expansion

import "testing"

func TestJobTreesComplete(t *testing.T) {
	classes := []string{"warrior", "mage", "archer", "thief", "cleric"}
	for _, c := range classes {
		tree := GetJobTree(c)
		if len(tree) != 4 {
			t.Fatalf("expected 4 job stages for %s, got %d", c, len(tree))
		}
		for i, stage := range tree {
			if stage.Stage != i+1 || stage.Title == "" || stage.UltimateSkill == "" {
				t.Fatalf("invalid stage %d for %s", i+1, c)
			}
		}
	}
}

func TestPetHatchRatesAndLevelCap(t *testing.T) {
	if HatchRateRare+HatchRateEpic+HatchRateLegendary != 100 {
		t.Fatalf("hatch rates must sum to 100")
	}
	lv, xp := ApplyPetXP(49, 0, 50000)
	if lv != MaxPetLevel || xp != 0 {
		t.Fatalf("expected cap at Lv 50 xp 0, got lv=%d xp=%d", lv, xp)
	}
}

func TestDailyCalendarAndFairShop(t *testing.T) {
	sched := BuildDailySchedule()
	if len(sched) != 28 {
		t.Fatalf("expected 28 daily rewards, got %d", len(sched))
	}
	for _, day := range []int{7, 14, 21, 28} {
		if !sched[day-1].Milestone {
			t.Fatalf("expected day %d to be a milestone", day)
		}
	}
	if len(GameplayShopCatalog) < 4 {
		t.Fatalf("expected gameplay shop items")
	}
}

func TestJobChangeLevelMilestonesAndQuests(t *testing.T) {
	for _, c := range []string{"warrior", "mage", "archer", "thief", "cleric"} {
		tree := GetJobTree(c)
		if !tree[0].Available || !tree[1].Available || !tree[2].Available || !tree[3].Available {
			t.Fatalf("expected all 4 job stages available for %s", c)
		}
		if tree[1].MinLevel != 30 || tree[2].MinLevel != 60 || tree[3].MinLevel != 100 {
			t.Fatalf("unexpected level milestones for %s: %d, %d, %d", c, tree[1].MinLevel, tree[2].MinLevel, tree[3].MinLevel)
		}
		for i := 1; i < 4; i++ {
			if tree[i].QuestID == "" || tree[i].QuestNPC == "" {
				t.Fatalf("expected job quest and NPC for %s stage %d", c, tree[i].Stage)
			}
		}
	}
}

func TestStatAllocationManualAndAuto(t *testing.T) {
	st := StatBlock{STR: 5, AGI: 5, VIT: 5, INT: 5, DEX: 5, LUK: 5, Unspent: 10}
	if StatIncreaseCost(5) != 1 || StatIncreaseCost(11) != 1 {
		t.Fatalf("expected one stat point per +1 stat")
	}
	if ok, rsn := AllocateSingleStat(&st, "str"); !ok || st.STR != 6 || st.Unspent != 9 {
		t.Fatalf("manual allocate failed: %v %s", ok, rsn)
	}
	// Auto allocate must preserve STR=6 and spend the remaining nine points.
	inc, okP := AutoAllocateStats(&st, "tank")
	if !okP || inc != 9 || st.STR < 6 || st.VIT <= 5 {
		t.Fatalf("auto allocate failed: inc=%d st=%+v", inc, st)
	}
	jlv, _, gained := ApplyJobXP(1, 0, 500)
	if jlv <= 1 || gained < 1 {
		t.Fatalf("expected Job EXP level up, got jlv=%d gained=%d", jlv, gained)
	}
}
