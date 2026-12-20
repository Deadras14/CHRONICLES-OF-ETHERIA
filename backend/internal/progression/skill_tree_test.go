package progression

import "testing"

func TestSkillTreeRuleSanity(t *testing.T) {
	r := SkillRule{MaxRank: 5, JobTier: "second", Prereq: "warrior_power_strike"}
	if r.JobTier != "second" || r.MaxRank != 5 {
		t.Fatalf("unexpected skill rule: %+v", r)
	}
}
