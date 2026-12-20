package progression

import (
	"strings"
	"testing"
)

func TestServerSkillCatalogHas100Skills(t *testing.T) {
	if len(ServerSkillCatalog) != 100 {
		t.Fatalf("expected 100 skills in ServerSkillCatalog, got %d", len(ServerSkillCatalog))
	}
	counts := map[string]int{}
	for sid, rule := range ServerSkillCatalog {
		prefix := strings.Split(sid, "_")[0]
		counts[prefix]++
		if rule.MaxRank <= 0 || rule.RequiredLevel < 1 {
			t.Fatalf("invalid rule for %s: %+v", sid, rule)
		}
		if rule.Prereq != "" {
			if _, ok := ServerSkillCatalog[rule.Prereq]; !ok {
				t.Fatalf("skill %s references missing prereq %s", sid, rule.Prereq)
			}
		}
	}
	for _, cls := range []string{"warrior", "mage", "archer", "thief", "cleric"} {
		if counts[cls] != 20 {
			t.Fatalf("expected 20 skills for %s, got %d", cls, counts[cls])
		}
	}
}

func TestComputeSkillPointsForLevel(t *testing.T) {
	if got := ComputeSkillPointsForLevel(1); got != 0 {
		t.Fatalf("Lv 1 should have 0 SP, got %d", got)
	}
	if got := ComputeSkillPointsForLevel(2); got != 3 {
		t.Fatalf("Lv 2 should have 3 SP, got %d", got)
	}
	if got := ComputeSkillPointsForLevel(100); got != 297 {
		t.Fatalf("Lv 100 should have 297 SP, got %d", got)
	}
	if got := ComputeSkillPointsForLevel(105); got != 297 {
		t.Fatalf("Lv > 100 should cap at 297 SP, got %d", got)
	}
}
