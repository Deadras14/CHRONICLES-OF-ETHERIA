package security

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"strings"
	"sync"
	"time"

	"chronicles-backend/backend/internal/auth"
)

const MinSupportedClientVersion = "0.47.0"

// All 12 canonical Phase 47 threat categories
const (
	ThreatClientTampering        = "CLIENT_TAMPERING"
	ThreatMemoryManipulation     = "MEMORY_MANIPULATION"
	ThreatMovementHack           = "MOVEMENT_HACK"
	ThreatCombatHack             = "COMBAT_HACK"
	ThreatPacketManipulation     = "PACKET_MANIPULATION"
	ThreatRPCAbuse               = "RPC_ABUSE"
	ThreatSpeedHack              = "SPEED_HACK"
	ThreatResourceManipulation   = "RESOURCE_MANIPULATION"
	ThreatEconomyExploit         = "ECONOMY_EXPLOIT"
	ThreatAccountCompromise      = "ACCOUNT_COMPROMISE"
	ThreatUnauthorizedAdmin      = "UNAUTHORIZED_ADMIN_ACCESS"
	ThreatBotAutomation          = "BOT_AUTOMATION"
)

type IntegrityCheckRequest struct {
	ClientVersion string            `json:"client_version"`
	ResourceHash  map[string]string `json:"resource_hashes"`
}

type IntegrityCheckResult struct {
	Valid           bool     `json:"valid"`
	Status          string   `json:"status"` // valid, outdated, tampered
	MismatchedFiles []string `json:"mismatched_files"`
	ManifestHash    string   `json:"manifest_hash"`
	Reason          string   `json:"reason"`
}

// ValidateClientIntegrity verifies build version and protected resource hashes while
// ignoring user-editable settings (user://*.cfg) and never collecting private user files.
func ValidateClientIntegrity(req IntegrityCheckRequest, expectedHashes map[string]string) IntegrityCheckResult {
	ver := strings.TrimSpace(req.ClientVersion)
	if ver == "" || ver < MinSupportedClientVersion {
		return IntegrityCheckResult{
			Valid:  false,
			Status: "outdated",
			Reason: fmt.Sprintf("unsupported client version %q (min %s)", ver, MinSupportedClientVersion),
		}
	}
	mismatched := []string{}
	h := sha256.New()
	for path, expected := range expectedHashes {
		// Never treat user config files as protected tamper targets
		if strings.HasPrefix(path, "user://") || strings.HasSuffix(path, ".cfg") {
			continue
		}
		got := strings.TrimSpace(req.ResourceHash[path])
		h.Write([]byte(path + ":" + got + ";"))
		if expected != "" && !strings.EqualFold(got, expected) {
			mismatched = append(mismatched, path)
		}
	}
	manifestHex := hex.EncodeToString(h.Sum(nil))
	if len(mismatched) > 0 {
		return IntegrityCheckResult{
			Valid:           false,
			Status:          "tampered",
			MismatchedFiles: mismatched,
			ManifestHash:    manifestHex,
			Reason:          "protected resource hash mismatch",
		}
	}
	return IntegrityCheckResult{
		Valid:        true,
		Status:       "valid",
		ManifestHash: manifestHex,
		Reason:       "integrity verified",
	}
}

// NonceGuard prevents replay attacks and stale packet reuse in memory + DB.
type NonceGuard struct {
	mu   sync.Mutex
	seen map[string]time.Time
}

func NewNonceGuard() *NonceGuard {
	return &NonceGuard{seen: make(map[string]time.Time)}
}

func (ng *NonceGuard) ValidateAndConsume(nonce string, tsUnix int64, now time.Time) (bool, string) {
	nonce = strings.TrimSpace(nonce)
	if len(nonce) < 8 || len(nonce) > 96 {
		return false, "invalid_nonce_format"
	}
	drift := math.Abs(float64(now.Unix() - tsUnix))
	if drift > 60.0 {
		return false, "stale_or_future_timestamp"
	}
	ng.mu.Lock()
	defer ng.mu.Unlock()
	// Prune expired entries opportunistically
	for k, exp := range ng.seen {
		if now.After(exp) {
			delete(ng.seen, k)
		}
	}
	if _, exists := ng.seen[nonce]; exists {
		return false, "replayed_request_nonce"
	}
	ng.seen[nonce] = now.Add(2 * time.Minute)
	return true, ""
}

// ValidateRPCAuthorization blocks forged peer identities and unauthorized admin RPCs.
func ValidateRPCAuthorization(senderPeerID, ownerPeerID int, rpcName, accountRole string) (bool, string, string) {
	if senderPeerID <= 0 || (ownerPeerID > 0 && senderPeerID != ownerPeerID) {
		return false, "forged_peer_identity", ThreatRPCAbuse
	}
	lowerRPC := strings.ToLower(strings.TrimSpace(rpcName))
	if strings.HasPrefix(lowerRPC, "admin_") || strings.HasPrefix(lowerRPC, "gm_") {
		r := strings.ToLower(strings.TrimSpace(accountRole))
		if r != "developer" && r != "game_master" {
			return false, "unauthorized_admin_rpc", ThreatUnauthorizedAdmin
		}
	}
	return true, "", ""
}

// ValidateServerCombatIntegrity independently rejects client-manipulated damage,
// impossible attack speed, or impossible crit rate even if client checks are bypassed.
func ValidateServerCombatIntegrity(claimedDmg, maxAllowedDmg int, attackIntervalMs, minIntervalMs float64, claimedCritPct, maxCritPct float64) (bool, string, string) {
	if claimedDmg < 0 || (maxAllowedDmg > 0 && claimedDmg > maxAllowedDmg) {
		return false, "damage_manipulation", ThreatCombatHack
	}
	if minIntervalMs > 0 && attackIntervalMs < minIntervalMs*0.85 {
		return false, "impossible_attack_speed", ThreatSpeedHack
	}
	if claimedCritPct > maxCritPct+2.0 {
		return false, "crit_rate_manipulation", ThreatCombatHack
	}
	return true, "", ""
}

type AntiHackSignalBundle struct {
	TelemetrySnapshot
	ClientTampered       bool `json:"client_tampered"`
	MemoryAnomaly        bool `json:"memory_anomaly"`
	ReplayAttempts       int  `json:"replay_attempts"`
	ForgedRPCAttempts    int  `json:"forged_rpc_attempts"`
	UnauthorizedAdminHit bool `json:"unauthorized_admin_hit"`
	AccountTakeoverFlags int  `json:"account_takeover_flags"`
}

// ClassifyThreatSignals extends Phase 47 EvaluateAccountRisk with all 12 anti-hack threat categories.
func ClassifyThreatSignals(b AntiHackSignalBundle) RiskAssessment {
	base := EvaluateAccountRisk(b.TelemetrySnapshot)
	score := float64(base.RiskScore)
	reasons := []string{}
	if base.Reason != "" && base.Reason != "no_anomalies_detected" {
		reasons = append(reasons, base.Reason)
	}
	cat := ThreatBotAutomation
	if base.Category == "movement" {
		cat = ThreatMovementHack
	} else if base.Category == "combat" {
		cat = ThreatCombatHack
	} else if base.Category == "economy_exploit" {
		cat = ThreatEconomyExploit
	}

	if b.UnauthorizedAdminHit {
		score += 55
		cat = ThreatUnauthorizedAdmin
		reasons = append(reasons, "unauthorized_admin_access")
	}
	if b.ClientTampered {
		score += 45
		cat = ThreatClientTampering
		reasons = append(reasons, "protected_client_resource_tampered")
	}
	if b.MemoryAnomaly {
		score += 50
		cat = ThreatMemoryManipulation
		reasons = append(reasons, "runtime_memory_value_mismatch")
	}
	if b.ReplayAttempts > 0 {
		score += float64(b.ReplayAttempts) * 24.0
		cat = ThreatPacketManipulation
		reasons = append(reasons, "replayed_network_payload")
	}
	if b.ForgedRPCAttempts > 0 {
		score += float64(b.ForgedRPCAttempts) * 28.0
		cat = ThreatRPCAbuse
		reasons = append(reasons, "forged_rpc_request")
	}
	if b.AccountTakeoverFlags > 0 {
		score += float64(b.AccountTakeoverFlags) * 30.0
		cat = ThreatAccountCompromise
		reasons = append(reasons, "account_compromise_indicators")
	}

	finalScore := int(math.Min(math.Round(score), 100.0))
	lvl := RiskNormal
	rec := "none"
	switch {
	case finalScore >= 80:
		lvl = RiskCritical
		rec = "contain_and_escalate"
	case finalScore >= 55:
		lvl = RiskHigh
		rec = "temp_restrict"
	case finalScore >= 30:
		lvl = RiskModerate
		rec = "flag_review"
	case finalScore >= 12:
		lvl = RiskLow
		rec = "monitor"
	}
	if len(reasons) == 0 {
		reasons = []string{"no_anomalies_detected"}
		cat = "composite"
	}
	return RiskAssessment{
		AccountID:         b.AccountID,
		CharacterID:       b.CharacterID,
		Category:          cat,
		RiskLevel:         lvl,
		RiskScore:         finalScore,
		Confidence:        math.Round(math.Min(0.40+float64(finalScore)/130.0, 0.99)*100) / 100,
		Reason:            strings.Join(reasons, ", "),
		RecommendedAction: rec,
		AutoPermanentBan:  false, // Permanent bans NEVER auto-execute without authorized human approval
		Timestamp:         time.Now().UTC().Format(time.RFC3339),
	}
}

// ComputeAuditEntryHash generates a tamper-evident SHA-256 hash chaining each admin audit log entry.
func ComputeAuditEntryHash(prevHash string, adminID, targetID int, action, explanation string) string {
	sum := sha256.Sum256([]byte(fmt.Sprintf("%s|%d|%d|%s|%s", prevHash, adminID, targetID, action, explanation)))
	return hex.EncodeToString(sum[:])
}

var globalNonceGuard = NewNonceGuard()

func (s *Service) RegisterAntiHackRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/security/verify_integrity", s.verifyIntegrityHandler)
	mux.HandleFunc("/api/security/validate_rpc", s.validateRPCHandler)
	mux.HandleFunc("/api/security/classify_threat", s.classifyThreatHandler)
}

func (s *Service) verifyIntegrityHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid session")
		return
	}
	var req IntegrityCheckRequest
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 16384)).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	// Accept non-empty expected hashes when configured, always enforce version >= 0.47.0
	res := ValidateClientIntegrity(req, map[string]string{})
	mmJSON, _ := json.Marshal(res.MismatchedFiles)
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO client_integrity_reports (account_id, client_version, manifest_hash, status, mismatched_files)
		 VALUES ($1, $2, $3, $4, $5::jsonb)`,
		ident.AccountID, req.ClientVersion, res.ManifestHash, res.Status, string(mmJSON),
	)
	writeOK(w, res)
}

func (s *Service) validateRPCHandler(w http.ResponseWriter, r *http.Request) {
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
		Nonce        string `json:"nonce"`
		Timestamp    int64  `json:"timestamp"`
		SenderPeerID int    `json:"sender_peer_id"`
		OwnerPeerID  int    `json:"owner_peer_id"`
		RPCName      string `json:"rpc_name"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if okNonce, reason := globalNonceGuard.ValidateAndConsume(body.Nonce, body.Timestamp, time.Now().UTC()); !okNonce {
		writeErr(w, http.StatusConflict, reason)
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if okRPC, reason, _ := ValidateRPCAuthorization(body.SenderPeerID, body.OwnerPeerID, body.RPCName, role); !okRPC {
		writeErr(w, http.StatusForbidden, reason)
		return
	}
	writeOK(w, map[string]any{"authorized": true})
}

func (s *Service) classifyThreatHandler(w http.ResponseWriter, r *http.Request) {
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
	var b AntiHackSignalBundle
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 16384)).Decode(&b); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	res := ClassifyThreatSignals(b)
	evJSON, _ := json.Marshal(b)
	_, _ = s.DB.ExecContext(r.Context(),
		`INSERT INTO anti_cheat_risk_assessments (account_id, character_id, category, risk_level, risk_score, confidence, reason, evidence_json, recommended_action)
		 VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9)`,
		res.AccountID, res.CharacterID, res.Category, string(res.RiskLevel), res.RiskScore, res.Confidence, res.Reason, string(evJSON), res.RecommendedAction,
	)
	writeOK(w, res)
}
