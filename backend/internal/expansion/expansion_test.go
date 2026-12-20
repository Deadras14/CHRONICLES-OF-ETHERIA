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
