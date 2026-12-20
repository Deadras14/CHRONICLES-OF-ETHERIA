package servers

import (
	"testing"
)

func TestComputePopulationThresholds(t *testing.T) {
	st := PopSettings{LowMaxPct: 49, ModerateMaxPct: 89, HighMaxPct: 99, HeartbeatTimeoutSec: 30}

	cases := []struct {
		online    int
		maxCap    int
		wantPct   int
		wantLevel string
		wantColor string
		wantFull  bool
	}{
		{0, 500, 0, "LOW", "green", false},
		{125, 500, 25, "LOW", "green", false},
		{245, 500, 49, "LOW", "green", false},
		{250, 500, 50, "MODERATE", "orange", false},
		{445, 500, 89, "MODERATE", "orange", false},
		{450, 500, 90, "HIGH", "red", false},
		{495, 500, 99, "HIGH", "red", false},
		{500, 500, 100, "FULL", "red", true},
		{550, 500, 100, "FULL", "red", true},
	}

	for _, tc := range cases {
		pct, lvl, col, isFull := ComputePopulation(tc.online, tc.maxCap, st)
		if pct != tc.wantPct || lvl != tc.wantLevel || col != tc.wantColor || isFull != tc.wantFull {
			t.Fatalf("ComputePopulation(%d, %d) = (%d, %s, %s, %v), want (%d, %s, %s, %v)",
				tc.online, tc.maxCap, pct, lvl, col, isFull,
				tc.wantPct, tc.wantLevel, tc.wantColor, tc.wantFull)
		}
	}
}
