package progression

import "testing"

func TestXPProgressionAndLevel100Cap(t *testing.T) {
	// Level 1 -> 2
	if req := XPToNextLevel(1); req != 125 {
		t.Fatalf("expected 125 XP for level 1->2, got %d", req)
	}

	// Verify strictly increasing curve across Levels 1..99
	prev := int64(0)
	for lv := 1; lv < 100; lv++ {
		req := XPToNextLevel(lv)
		if req <= prev {
			t.Fatalf("curve must be strictly increasing: lv %d (%d) <= lv %d (%d)", lv, req, lv-1, prev)
		}
		prev = req
	}

	// Single level-up + exact 3 Skill Points per level
	lvl, xp, gained := ApplyXP(1, 0, 150)
	if lvl != 2 || xp != 25 || gained != 1 || SkillPointsForLevelUps(gained) != 3 {
		t.Fatalf("expected lvl=2 xp=25 gained=1 sp=3, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}
	if SkillPointsForLevelUps(0) != 0 {
		t.Fatal("0 levels gained must award 0 skill points")
	}

	// Level 89 -> 90 and Level 99 -> 100 milestones
	req89 := XPToNextLevel(89)
	lvl, xp, gained = ApplyXP(89, 0, req89)
	if lvl != 90 || xp != 0 || gained != 1 {
		t.Fatalf("expected 89->90 level-up, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}
	req99 := XPToNextLevel(99)
	lvl, xp, gained = ApplyXP(99, 0, req99+500000)
	if lvl != 100 || xp != 0 || gained != 1 {
		t.Fatalf("expected hard cap at level 100 with 0 overflow, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}
	if XPToNextLevel(100) != 0 {
		t.Fatal("expected 0 XPToNextLevel at MaxLevel 100")
	}
	lvl, xp, gained = ApplyXP(100, 0, 999_999)
	if lvl != 100 || xp != 0 || gained != 0 {
		t.Fatalf("expected no progression past level 100, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}

	// Monster EXP scaling: weak grey monster vs equal-level vs elite vs inactive party member
	if ComputeMonsterXP(1, "normal", 20, 1, true) != 0 {
		t.Fatal("Lv. 20 killing Lv. 1 monster must yield 0 EXP")
	}
	if ComputeMonsterXP(10, "normal", 10, 4, false) != 0 {
		t.Fatal("inactive party member must yield 0 EXP")
	}
	soloXP := ComputeMonsterXP(10, "normal", 10, 1, true)
	partyXP := ComputeMonsterXP(10, "normal", 10, 4, true)
	eliteXP := ComputeMonsterXP(10, "elite", 10, 1, true)
	if soloXP <= 0 || partyXP <= 0 || partyXP >= soloXP || eliteXP <= soloXP {
		t.Fatalf("unexpected monster XP scaling: solo=%d party=%d elite=%d", soloXP, partyXP, eliteXP)
	}

	// New-player catch-up bonus activation, tapering, and expiration
	if m := ComputeCatchUpBonusMultiplier(5, 60); m != MaxCatchUpBonus {
		t.Fatalf("expected max catch-up 1.50 when 55 levels behind, got %.2f", m)
	}
	if m := ComputeCatchUpBonusMultiplier(35, 60); m <= 1.0 || m >= MaxCatchUpBonus {
		t.Fatalf("expected tapered catch-up between 1.0 and 1.5, got %.2f", m)
	}
	if m := ComputeCatchUpBonusMultiplier(55, 60); m != 1.0 {
		t.Fatalf("expected catch-up expired (1.0) within 10 levels, got %.2f", m)
	}

	// PvP stat normalization does not mutate PvE stats
	pve := map[string]int{"hp": 5000, "attack": 900, "defense": 400}
	pvp := NormalizePvPStats(pve, 50)
	if pve["attack"] != 900 || pvp["attack"] == pve["attack"] {
		t.Fatalf("PvP normalization must compress stats without mutating PvE stats: pve=%v pvp=%v", pve, pvp)
	}
}
