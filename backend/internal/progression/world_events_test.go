package progression

import "testing"

func TestWorldEventAndLandmarkCatalog(t *testing.T) {
	if len(ValidWorldEvents) < 5 {
		t.Fatalf("expected 5 world events/bosses, got %d", len(ValidWorldEvents))
	}
	if ValidWorldEvents["wb_void_titan"].XP <= ValidWorldEvents["evt_void_corruption"].XP {
		t.Fatalf("expected world boss XP to exceed regular public event XP")
	}
	if !ValidLandmarks["lm_sunken_bridge_shrine"] || !ValidLandmarks["lm_hidden_frontier_cache"] {
		t.Fatalf("expected exploration landmarks to be registered")
	}
}
