package security

import (
	"context"
	"encoding/json"
	"math"
	"net/http"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
)

type TelemetrySnapshot struct {
	AccountID           int       `json:"account_id"`
	CharacterID         int       `json:"character_id"`
	TeleportViolations  int       `json:"teleport_violations"`
	SpeedViolations     int       `json:"speed_violations"`
	CombatViolations    int       `json:"combat_violations"`
	CooldownViolations  int       `json:"cooldown_violations"`
	ManaViolations      int       `json:"mana_violations"`
	DuplicateAttempts   int       `json:"duplicate_attempts"`
	CurrencyAnomalies   int       `json:"currency_anomalies"`
	ActionIntervalsMs   []float64 `json:"action_intervals_ms"`
	ContinuousHours     float64   `json:"continuous_hours"`
	AvgLatencyMs        float64   `json:"avg_latency_ms"`
	PreviousIncidents   int       `json:"previous_incidents"`
}

type RiskAssessment struct {
	AccountID         int       `json:"account_id"`
	CharacterID       int       `json:"character_id"`
	Category          string    `json:"category"`
	RiskLevel         RiskLevel `json:"risk_level"`
	RiskScore         int       `json:"risk_score"`
	Confidence        float64   `json:"confidence"`
	Reason            string    `json:"reason"`
	RecommendedAction string    `json:"recommended_action"`
	AutoPermanentBan  bool      `json:"auto_permanent_ban"`
	Timestamp         string    `json:"timestamp"`
}

// EvaluateAccountRisk runs explainable hybrid deterministic + behavioral anomaly scoring.
// Never auto-issues permanent bans; compensates for high network latency so laggy
// legitimate players and fast/repetitive human grinders are not falsely punished.
func EvaluateAccountRisk(t TelemetrySnapshot) RiskAssessment {
	score := 0.0
	reasons := []string{}
	category := "composite"

	// Latency compensation factor (reduces movement/timing suspicion during genuine lag spikes)
	lagDampener := 1.0
	if t.AvgLatencyMs >= 180.0 {
		lagDampener = 0.45
	} else if t.AvgLatencyMs >= 100.0 {
		lagDampener = 0.72
	}

	// 1. Movement cheating signals
	moveScore := (float64(t.TeleportViolations)*26.0 + float64(t.SpeedViolations)*7.0) * lagDampener
	if moveScore > 0 {
		score += moveScore
		reasons = append(reasons, "movement_anomaly")
		category = "movement"
	}

	// 2. Combat cheating signals
	combatScore := float64(t.CombatViolations)*14.0 + float64(t.CooldownViolations)*12.0 + float64(t.ManaViolations)*12.0
	if combatScore > 0 {
		score += combatScore
		reasons = append(reasons, "combat_integrity_violation")
		if combatScore > moveScore {
			category = "combat"
		}
	}

	// 3. Economy & item duplication signals
	econScore := float64(t.DuplicateAttempts)*32.0 + float64(t.CurrencyAnomalies)*28.0
	if econScore > 0 {
		score += econScore
		reasons = append(reasons, "economy_exploit_attempt")
		if econScore >= combatScore && econScore >= moveScore {
			category = "economy_exploit"
		}
	}

	// 4. Bot & automation behavioral analysis (requires >= 12 samples & ultra-low CV < 0.035)
	botScore := 0.0
	if len(t.ActionIntervalsMs) >= 12 {
		var sum float64
		for _, v := range t.ActionIntervalsMs {
			sum += v
		}
		mean := sum / float64(len(t.ActionIntervalsMs))
		if mean > 10.0 {
			var variance float64
			for _, v := range t.ActionIntervalsMs {
				d := v - mean
				variance += d * d
			}
			cv := math.Sqrt(variance/float64(len(t.ActionIntervalsMs))) / mean
			// Human repetitive farming typically has CV >= 0.08; robotic macros have CV < 0.035
			if cv < 0.035 && t.ContinuousHours >= 2.0 {
				botScore = 48.0
				reasons = append(reasons, "mechanical_timing_automation")
			} else if cv < 0.020 {
				botScore = 30.0
				reasons = append(reasons, "suspicious_identical_intervals")
			}
		}
	}
	if botScore > 0 {
		score += botScore
		if botScore > econScore && botScore > combatScore && botScore > moveScore {
			category = "bot_automation"
		}
	}

	// Repeat-offender history weight (capped so old low incidents alone never escalate to CRITICAL)
	if score > 0 && t.PreviousIncidents > 0 {
		score += math.Min(float64(t.PreviousIncidents)*6.0, 18.0)
	}

	finalScore := int(math.Min(math.Round(score), 100.0))
	level := RiskNormal
	rec := "none"
	switch {
	case finalScore >= 80:
		level = RiskCritical
		rec = "contain_and_escalate"
	case finalScore >= 55:
		level = RiskHigh
		rec = "temp_restrict"
	case finalScore >= 30:
		level = RiskModerate
		rec = "flag_review"
	case finalScore >= 12:
		level = RiskLow
		rec = "monitor"
	}

	conf := math.Min(0.35+float64(finalScore)/140.0, 0.98)
	if finalScore == 0 {
		conf = 0.95
		reasons = []string{"no_anomalies_detected"}
	}

	return RiskAssessment{
		AccountID:         t.AccountID,
		CharacterID:       t.CharacterID,
		Category:          category,
		RiskLevel:         level,
		RiskScore:         finalScore,
		Confidence:        math.Round(conf*100) / 100,
		Reason:            strings.Join(reasons, ", "),
		RecommendedAction: rec,
		AutoPermanentBan:  false, // Permanent bans ALWAYS require authorized human review!
		Timestamp:         time.Now().UTC().Format(time.RFC3339),
	}
}

func (s *Service) IsAccountBanned(ctx context.Context, accountID int) (bool, string) {
	if s.DB == nil {
		return false, ""
	}
	var actionType, reason string
	err := s.DB.QueryRowContext(ctx,
		`SELECT action_type, reason FROM account_enforcements
		 WHERE account_id = $1 AND status = 'active'
		   AND (expires_at IS NULL OR expires_at > NOW())
		 ORDER BY id DESC LIMIT 1`,
		accountID,
	).Scan(&actionType, &reason)
	if err != nil {
		return false, ""
	}
	return actionType == "permanent_ban" || actionType == "temp_suspension", reason
}

func writeOK(w http.ResponseWriter, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(payload)
}

func (s *Service) RegisterPhase47Routes(mux *http.ServeMux) {
	mux.HandleFunc("/api/security/ai_analyze", s.aiAnalyzeHandler)
	mux.HandleFunc("/api/security/dashboard", s.adminDashboardHandler)
	mux.HandleFunc("/api/security/ban", s.adminBanHandler)
	mux.HandleFunc("/api/security/appeal", s.appealSubmitHandler)
	mux.HandleFunc("/api/security/appeal_review", s.appealReviewHandler)
}

func (s *Service) aiAnalyzeHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "developer" && role != "game_master" {
		writeErr(w, http.StatusForbidden, "admin permission required")
		return
	}
	var snap TelemetrySnapshot
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 16384)).Decode(&snap); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	res := EvaluateAccountRisk(snap)
	evJSON, _ := json.Marshal(snap)
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO anti_cheat_risk_assessments (account_id, character_id, category, risk_level, risk_score, confidence, reason, evidence_json, recommended_action)
		 VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9)`,
		res.AccountID, res.CharacterID, res.Category, string(res.RiskLevel), res.RiskScore, res.Confidence, res.Reason, string(evJSON), res.RecommendedAction,
	)
	writeOK(w, res)
}

func (s *Service) adminDashboardHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "developer" && role != "game_master" {
		writeErr(w, http.StatusForbidden, "admin permission required")
		return
	}
	assessments := []map[string]any{}
	if rows, err := s.DB.QueryContext(r.Context(),
		`SELECT account_id, character_id, category, risk_level, risk_score, confidence, reason, recommended_action, created_at
		 FROM anti_cheat_risk_assessments ORDER BY created_at DESC LIMIT 25`); err == nil {
		defer rows.Close()
		for rows.Next() {
			var aid, cid, sc int
			var cat, lvl, rsn, rec string
			var conf float64
			var ts time.Time
			if rows.Scan(&aid, &cid, &cat, &lvl, &sc, &conf, &rsn, &rec, &ts) == nil {
				assessments = append(assessments, map[string]any{
					"account_id": aid, "character_id": cid, "category": cat, "risk_level": lvl,
					"risk_score": sc, "confidence": conf, "reason": rsn, "recommended_action": rec,
					"created_at": ts.UTC().Format(time.RFC3339),
				})
			}
		}
	}
	enforcements := []map[string]any{}
	if rows, err := s.DB.QueryContext(r.Context(),
		`SELECT id, account_id, action_type, status, reason, evidence_ref, created_at
		 FROM account_enforcements ORDER BY created_at DESC LIMIT 25`); err == nil {
		defer rows.Close()
		for rows.Next() {
			var id, aid int
			var at, st, rsn, ev string
			var ts time.Time
			if rows.Scan(&id, &aid, &at, &st, &rsn, &ev, &ts) == nil {
				enforcements = append(enforcements, map[string]any{
					"id": id, "account_id": aid, "action_type": at, "status": st,
					"reason": rsn, "evidence_ref": ev, "created_at": ts.UTC().Format(time.RFC3339),
				})
			}
		}
	}
	writeOK(w, map[string]any{"assessments": assessments, "enforcements": enforcements})
}

func (s *Service) adminBanHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	var body struct {
		TargetAccountID int    `json:"target_account_id"`
		ActionType      string `json:"action_type"` // warning, temp_suspension, permanent_ban, reverse
		EnforcementID   int    `json:"enforcement_id"`
		DurationHours   int    `json:"duration_hours"`
		Reason          string `json:"reason"`
		EvidenceRef     string `json:"evidence_ref"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	// Permanent bans strictly require developer role + verified evidence & reason
	if body.ActionType == "permanent_ban" && role != "developer" {
		writeErr(w, http.StatusForbidden, "permanent ban requires developer authorization")
		return
	}
	if role != "developer" && role != "game_master" {
		writeErr(w, http.StatusForbidden, "admin permission required")
		return
	}
	if strings.TrimSpace(body.Reason) == "" {
		writeErr(w, http.StatusBadRequest, "recorded explanation/reason is required")
		return
	}
	if body.ActionType == "reverse" {
		_, err := s.DB.ExecContext(r.Context(),
			`UPDATE account_enforcements SET status = 'reversed', reversed_by_account_id = $1, reversal_reason = $2, updated_at = NOW()
			 WHERE id = $3`, ident.AccountID, body.Reason, body.EnforcementID)
		if err != nil {
			writeErr(w, http.StatusInternalServerError, "failed to reverse enforcement")
			return
		}
		_, _ = s.DB.ExecContext(r.Context(),
			`INSERT INTO admin_review_logs (admin_account_id, target_account_id, action, explanation) VALUES ($1, $2, 'reverse_enforcement', $3)`,
			ident.AccountID, body.TargetAccountID, body.Reason)
		writeOK(w, map[string]any{"reversed": true, "enforcement_id": body.EnforcementID})
		return
	}
	if body.ActionType == "permanent_ban" && strings.TrimSpace(body.EvidenceRef) == "" {
		writeErr(w, http.StatusBadRequest, "verified evidence_ref required for permanent ban")
		return
	}
	var exp any = nil
	if body.ActionType == "temp_suspension" {
		hrs := body.DurationHours
		if hrs <= 0 {
			hrs = 24
		}
		exp = time.Now().UTC().Add(time.Duration(hrs) * time.Hour)
	}
	var newID int
	err := s.DB.QueryRowContext(r.Context(),
		`INSERT INTO account_enforcements (account_id, action_type, status, reason, evidence_ref, expires_at, issued_by_account_id)
		 VALUES ($1, $2, 'active', $3, $4, $5, $6) RETURNING id`,
		body.TargetAccountID, body.ActionType, body.Reason, body.EvidenceRef, exp, ident.AccountID,
	).Scan(&newID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to record enforcement")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO admin_review_logs (admin_account_id, target_account_id, action, explanation) VALUES ($1, $2, $3, $4)`,
		ident.AccountID, body.TargetAccountID, body.ActionType, body.Reason)
	writeOK(w, map[string]any{"enforcement_id": newID, "action_type": body.ActionType, "status": "active"})
}

func (s *Service) appealSubmitHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid session")
		return
	}
	var body struct {
		EnforcementID int    `json:"enforcement_id"`
		AppealText    string `json:"appeal_text"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil || strings.TrimSpace(body.AppealText) == "" {
		writeErr(w, http.StatusBadRequest, "enforcement_id and appeal_text required")
		return
	}
	var appealID int
	err := s.DB.QueryRowContext(r.Context(),
		`INSERT INTO ban_appeals (enforcement_id, account_id, appeal_text) VALUES ($1, $2, $3) RETURNING id`,
		body.EnforcementID, ident.AccountID, body.AppealText,
	).Scan(&appealID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to submit appeal")
		return
	}
	writeOK(w, map[string]any{"appeal_id": appealID, "status": "pending"})
}

func (s *Service) appealReviewHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "developer" && role != "game_master" {
		writeErr(w, http.StatusForbidden, "admin permission required")
		return
	}
	var body struct {
		AppealID int    `json:"appeal_id"`
		Decision string `json:"decision"` // approved or rejected
		Notes    string `json:"notes"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.Decision != "approved" && body.Decision != "rejected" {
		writeErr(w, http.StatusBadRequest, "decision must be approved or rejected")
		return
	}
	var enfID, targetAcc int
	err := s.DB.QueryRowContext(r.Context(),
		`UPDATE ban_appeals SET status = $1, reviewer_account_id = $2, reviewer_notes = $3, reviewed_at = NOW()
		 WHERE id = $4 RETURNING enforcement_id, account_id`,
		body.Decision, ident.AccountID, body.Notes, body.AppealID,
	).Scan(&enfID, &targetAcc)
	if err != nil {
		writeErr(w, http.StatusNotFound, "appeal not found")
		return
	}
	if body.Decision == "approved" {
		_, _ = s.DB.ExecContext(r.Context(),
			`UPDATE account_enforcements SET status = 'reversed', reversed_by_account_id = $1, reversal_reason = $2, updated_at = NOW() WHERE id = $3`,
			ident.AccountID, "Appeal approved: "+body.Notes, enfID)
	}
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO admin_review_logs (admin_account_id, target_account_id, action, explanation) VALUES ($1, $2, $3, $4)`,
		ident.AccountID, targetAcc, "appeal_"+body.Decision, body.Notes)
	writeOK(w, map[string]any{"appeal_id": body.AppealID, "decision": body.Decision})
}
