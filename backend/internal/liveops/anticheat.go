package liveops

import (
	"math"
	"sync"
	"time"
)

const (
	MaxAllowedSpeedUnitsPerSec = 11.5 // Base sprint ~7.5 + latency burst allowance
	LatencyGraceMultiplier     = 1.35
	SuspicionReviewThreshold   = 15
	SuspicionEscalateThreshold = 35
)

type AntiCheatEngine struct {
	mu     sync.Mutex
	scores map[int]int
}

func NewAntiCheatEngine() *AntiCheatEngine {
	return &AntiCheatEngine{scores: map[int]int{}}
}

type MovementCheck struct {
	Allowed   bool
	Suspicion int
	Reason    string
}

// ValidateMovementDelta checks distance traveled with latency grace so normal lag spikes are not flagged.
func (a *AntiCheatEngine) ValidateMovementDelta(accountID int, dx, dy, dz float64, dtSec float64) MovementCheck {
	if dtSec <= 0.001 {
		dtSec = 0.05
	}
	dist := math.Sqrt(dx*dx + dy*dy + dz*dz)
	maxAllowed := MaxAllowedSpeedUnitsPerSec * dtSec * LatencyGraceMultiplier + 1.5
	if dist > maxAllowed {
		pts := 4
		if dist > maxAllowed*3.0 {
			pts = 8
		}
		total := a.AddSuspicion(accountID, pts)
		return MovementCheck{Allowed: false, Suspicion: total, Reason: "impossible_movement_speed"}
	}
	return MovementCheck{Allowed: true, Suspicion: a.GetScore(accountID), Reason: ""}
}

// AddSuspicion uses graduated scoring; never auto-permabans on a single event.
func (a *AntiCheatEngine) AddSuspicion(accountID int, points int) int {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.scores[accountID] += points
	return a.scores[accountID]
}

func (a *AntiCheatEngine) GetScore(accountID int) int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.scores[accountID]
}

func (a *AntiCheatEngine) GraduatedAction(score int) string {
	if score >= SuspicionEscalateThreshold {
		return "queue_human_review_and_throttle"
	}
	if score >= SuspicionReviewThreshold {
		return "flag_for_investigation"
	}
	return "log_only"
}

type RateGuard struct {
	mu     sync.Mutex
	events map[int][]time.Time
}

func NewRateGuard() *RateGuard {
	return &RateGuard{events: map[int][]time.Time{}}
}

func (r *RateGuard) AllowAction(accountID int, maxPerSec int) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	now := time.Now()
	cutoff := now.Add(-1 * time.Second)
	kept := r.events[accountID][:0]
	for _, t := range r.events[accountID] {
		if t.After(cutoff) {
			kept = append(kept, t)
		}
	}
	if len(kept) >= maxPerSec {
		r.events[accountID] = kept
		return false
	}
	r.events[accountID] = append(kept, now)
	return true
}
