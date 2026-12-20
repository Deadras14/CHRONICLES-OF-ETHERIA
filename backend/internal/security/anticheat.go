package security

import (
	"math"
	"sync"
)

type RiskLevel string

const (
	RiskNormal   RiskLevel = "NORMAL"
	RiskLow      RiskLevel = "LOW"
	RiskModerate RiskLevel = "MODERATE"
	RiskHigh     RiskLevel = "HIGH"
	RiskCritical RiskLevel = "CRITICAL"
)

// ValidateMovementDelta checks server-authoritative movement constraints while
// allowing configurable latency/jitter tolerance so legitimate lag spikes are not flagged.
func ValidateMovementDelta(prevX, prevY, prevZ, nextX, nextY, nextZ, dtSec, maxSpeed, jitterMargin float64, isDead bool) (bool, string, int) {
	if math.IsNaN(nextX) || math.IsNaN(nextY) || math.IsNaN(nextZ) {
		return false, "non_finite_coordinates", 10
	}
	if math.Abs(nextX) > 58.0 || math.Abs(nextZ) > 58.0 || nextY < -2.0 || nextY > 15.0 {
		return false, "out_of_world_bounds", 8
	}
	dx := nextX - prevX
	dz := nextZ - prevZ
	flatDist := math.Hypot(dx, dz)
	if isDead && flatDist > 0.25 {
		return false, "movement_while_dead", 6
	}
	if dtSec <= 0.01 {
		dtSec = 0.05
	}
	if maxSpeed <= 0 {
		maxSpeed = 6.5
	}
	if jitterMargin < 0 {
		jitterMargin = 2.5
	}
	allowed := maxSpeed*dtSec*1.35 + jitterMargin
	if flatDist > allowed {
		if flatDist > allowed*3.0 {
			return false, "unauthorized_teleport", 15
		}
		return false, "speed_limit_exceeded", 6
	}
	return true, "", 0
}

// ValidateCombatAction enforces server-authoritative combat range, forward-facing,
// mana cost, and skill cooldown boundaries.
func ValidateCombatAction(dist, maxRange, facingDot float64, requiresForward bool, curMana, manaCost int, cooldownRemaining float64) (bool, string, int) {
	if math.IsNaN(dist) || dist < 0 {
		return false, "invalid_distance", 5
	}
	if dist > maxRange+0.65 {
		return false, "out_of_range", 5
	}
	if requiresForward && facingDot < 0.10 {
		return false, "invalid_facing_direction", 4
	}
	if curMana < manaCost {
		return false, "insufficient_mana", 4
	}
	if cooldownRemaining > 0.08 {
		return false, "cooldown_bypass_attempt", 6
	}
	return true, "", 0
}

type actionSample struct {
	intervalMs float64
	x          float64
	z          float64
}

// BehaviorMonitor evaluates multi-signal behavioral patterns (timing regularity +
// identical position loops) to detect bots without punishing legitimate grinding.
type BehaviorMonitor struct {
	mu      sync.Mutex
	samples map[int][]actionSample
	scores  map[int]int
}

func NewBehaviorMonitor() *BehaviorMonitor {
	return &BehaviorMonitor{
		samples: make(map[int][]actionSample),
		scores:  make(map[int]int),
	}
}

func (bm *BehaviorMonitor) RecordAction(charID int, intervalMs, x, z float64) (int, RiskLevel) {
	bm.mu.Lock()
	defer bm.mu.Unlock()

	buf := append(bm.samples[charID], actionSample{intervalMs: intervalMs, x: x, z: z})
	if len(buf) > 12 {
		buf = buf[len(buf)-12:]
	}
	bm.samples[charID] = buf

	if len(buf) < 10 {
		return bm.scores[charID], ScoreToRisk(bm.scores[charID])
	}

	// Signal 1: Mechanical timing (stddev < 12ms across 10+ actions)
	var sum float64
	for _, s := range buf {
		sum += s.intervalMs
	}
	mean := sum / float64(len(buf))
	var variance float64
	for _, s := range buf {
		d := s.intervalMs - mean
		variance += d * d
	}
	stddev := math.Sqrt(variance / float64(len(buf)))

	// Signal 2: Zero spatial variation (identical spot < 0.15m across all 10+ actions)
	refX, refZ := buf[0].x, buf[0].z
	stationary := true
	for _, s := range buf {
		if math.Hypot(s.x-refX, s.z-refZ) > 0.15 {
			stationary = false
			break
		}
	}

	// Require BOTH independent signals before adding suspicion points
	if stddev < 12.0 && mean > 0 && stationary {
		bm.scores[charID] += 10
	}
	sc := bm.scores[charID]
	return sc, ScoreToRisk(sc)
}

func ScoreToRisk(score int) RiskLevel {
	switch {
	case score >= 80:
		return RiskCritical
	case score >= 50:
		return RiskHigh
	case score >= 25:
		return RiskModerate
	case score >= 10:
		return RiskLow
	default:
		return RiskNormal
	}
}
