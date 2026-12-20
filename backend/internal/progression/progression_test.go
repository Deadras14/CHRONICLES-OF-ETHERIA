package progression

import "testing"

func TestXPProgressionAndLevel100Cap(t *testing.T) {
	// Level 1 starting state
	if req := XPToNextLevel(1); req != 125 {
		t.Fatalf("expected 125 XP for level 1->2, got %d", req)
	}

	// Single level-up
	lvl, xp, gained := ApplyXP(1, 0, 150)
	if lvl != 2 || xp != 25 || gained != 1 {
		t.Fatalf("expected lvl=2 xp=25 gained=1, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}

	// Multiple-level threshold crossing
	lvl, xp, gained = ApplyXP(1, 0, 1000)
	if lvl <= 2 || gained < 2 {
		t.Fatalf("expected multi-level jump, got lvl=%d gained=%d", lvl, gained)
	}

	// Level 100 hard cap: never Level 101
	if XPToNextLevel(100) != 0 {
		t.Fatalf("expected 0 XPToNextLevel at MaxLevel 100")
	}
	lvl, xp, gained = ApplyXP(99, 0, 5_000_000)
	if lvl != 100 || xp != 0 || gained != 1 {
		t.Fatalf("expected cap at level 100 with 0 excess xp, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}
	lvl, xp, gained = ApplyXP(100, 0, 999_999)
	if lvl != 100 || xp != 0 || gained != 0 {
		t.Fatalf("expected no progression past level 100, got lvl=%d xp=%d gained=%d", lvl, xp, gained)
	}

	// Negative / zero XP rejection
	lvl, xp, gained = ApplyXP(5, 40, -500)
	if lvl != 5 || xp != 40 || gained != 0 {
		t.Fatalf("expected negative XP to be ignored, got lvl=%d xp=%d", lvl, xp)
	}
}
