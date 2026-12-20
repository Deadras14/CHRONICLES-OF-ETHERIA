package raid

import (
	"context"
	"crypto/rand"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/raid", s.raidRouteHandler)
	mux.HandleFunc("/api/world-boss", s.worldBossRouteHandler)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}

func newInstanceID(prefix string) string {
	b := make([]byte, 8)
	_, _ = rand.Read(b)
	return prefix + "_" + hex.EncodeToString(b)
}

func (s *Service) verifyCharOwnership(ctx context.Context, accountID, charID int) (string, string, bool) {
	var charClass string
	var charName string
	err := s.DB.QueryRowContext(ctx,
		`SELECT name, class FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`,
		charID, accountID,
	).Scan(&charName, &charClass)
	if err != nil {
		return "", "", false
	}
	return charName, charClass, true
}

func (s *Service) isInActiveRaid(ctx context.Context, charID int) (string, bool) {
	var instID string
	err := s.DB.QueryRowContext(ctx,
		`SELECT rp.instance_id
		 FROM raid_participants rp
		 JOIN raid_instances ri ON ri.instance_id = rp.instance_id
		 WHERE rp.character_id = $1 AND ri.state IN ('lobby', 'active')
		 LIMIT 1`,
		charID,
	).Scan(&instID)
	return instID, err == nil && instID != ""
}

func (s *Service) raidRouteHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	if r.Method == http.MethodGet {
		switch action {
		case "list":
			s.listRaids(w, r)
		case "history":
			cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
			s.getRaidHistory(w, r, ident.AccountID, cid)
		default:
			instID := strings.TrimSpace(r.URL.Query().Get("instance_id"))
			if instID == "" {
				s.listRaids(w, r)
				return
			}
			s.getRaidInstance(w, r, instID)
		}
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID   int    `json:"character_id"`
		InstanceID    string `json:"instance_id"`
		RaidID        string `json:"raid_id"`
		Difficulty    string `json:"difficulty"`
		MaxPlayers    int    `json:"max_players"`
		LootRule      string `json:"loot_rule"`
		Ready         bool   `json:"ready"`
		DamageDelta   int64  `json:"damage_delta"`
		HealingDelta  int64  `json:"healing_delta"`
		MechanicDelta int    `json:"mechanic_delta"`
		PlayerDied    bool   `json:"player_died"`
		ForceWipe     bool   `json:"force_wipe"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 16384)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON payload")
		return
	}
	if body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "character_id is required")
		return
	}

	switch action {
	case "create":
		s.createRaid(w, r, ident.AccountID, body.CharacterID, body.RaidID, body.Difficulty, body.MaxPlayers, body.LootRule)
	case "join":
		s.joinRaid(w, r, ident.AccountID, body.CharacterID, body.InstanceID)
	case "ready":
		s.setReady(w, r, ident.AccountID, body.CharacterID, body.InstanceID, body.Ready)
	case "start":
		s.startRaid(w, r, ident.AccountID, body.CharacterID, body.InstanceID)
	case "combat_event":
		s.recordCombatEvent(w, r, ident.AccountID, body.CharacterID, body.InstanceID, body.DamageDelta, body.HealingDelta, body.MechanicDelta, body.PlayerDied, body.ForceWipe)
	case "claim_rewards":
		s.claimRewards(w, r, ident.AccountID, body.CharacterID, body.InstanceID)
	case "disconnect":
		s.setConnectionState(w, r, ident.AccountID, body.CharacterID, body.InstanceID, false)
	case "reconnect":
		s.setConnectionState(w, r, ident.AccountID, body.CharacterID, body.InstanceID, true)
	case "leave":
		s.leaveRaid(w, r, ident.AccountID, body.CharacterID, body.InstanceID)
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown raid action")
	}
}

func (s *Service) createRaid(w http.ResponseWriter, r *http.Request, accountID, charID int, raidID, difficulty string, maxPlayers int, lootRule string) {
	ctx := r.Context()
	_, charClass, ok := s.verifyCharOwnership(ctx, accountID, charID)
	if !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	if existing, busy := s.isInActiveRaid(ctx, charID); busy {
		writeJSONError(w, http.StatusConflict, "character already in raid instance "+existing)
		return
	}
	if raidID == "" {
		raidID = "void_sanctum_vorath"
	}
	if difficulty == "" {
		difficulty = "normal"
	}
	if !IsValidDifficulty(difficulty) {
		writeJSONError(w, http.StatusBadRequest, "invalid difficulty (normal, hard, elite)")
		return
	}
	if maxPlayers == 0 {
		maxPlayers = 10
	}
	if !IsValidPartySize(maxPlayers) {
		writeJSONError(w, http.StatusBadRequest, "max_players must be 5, 10, 15, or 20")
		return
	}
	if lootRule == "" {
		lootRule = "personal"
	}
	if !IsValidLootRule(lootRule) {
		writeJSONError(w, http.StatusBadRequest, "invalid loot_rule")
		return
	}

	cfg := DifficultyConfigs[strings.ToLower(difficulty)]
	instID := newInstanceID("raid")
	bossHP := ComputeScaledBossHP(difficulty, 1)

	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	_, err = tx.ExecContext(ctx,
		`INSERT INTO raid_instances (instance_id, raid_id, difficulty, max_players, leader_character_id, state, boss_id, boss_hp, boss_max_hp, boss_phase, enrage_timer_sec, loot_rule)
		 VALUES ($1, $2, $3, $4, $5, 'lobby', 'vorath_ancient_void_dragon', $6, $6, 1, $7, $8)`,
		instID, raidID, strings.ToLower(difficulty), maxPlayers, charID, bossHP, cfg.EnrageTimerSec, strings.ToLower(lootRule),
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to create raid instance")
		return
	}

	_, err = tx.ExecContext(ctx,
		`INSERT INTO raid_participants (instance_id, character_id, role_class, is_ready, connected)
		 VALUES ($1, $2, $3, TRUE, TRUE)`,
		instID, charID, charClass,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to register raid leader")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to commit raid")
		return
	}

	writeJSON(w, http.StatusCreated, map[string]any{
		"instance_id":      instID,
		"raid_id":          raidID,
		"difficulty":       strings.ToLower(difficulty),
		"max_players":      maxPlayers,
		"loot_rule":        strings.ToLower(lootRule),
		"state":            "lobby",
		"boss_hp":          bossHP,
		"boss_max_hp":      bossHP,
		"enrage_timer_sec": cfg.EnrageTimerSec,
	})
}

func (s *Service) joinRaid(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string) {
	ctx := r.Context()
	_, charClass, ok := s.verifyCharOwnership(ctx, accountID, charID)
	if !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	if existing, busy := s.isInActiveRaid(ctx, charID); busy {
		if existing == instID {
			writeJSON(w, http.StatusOK, map[string]any{"instance_id": instID, "joined": true, "already_member": true})
			return
		}
		writeJSONError(w, http.StatusConflict, "character cannot join multiple raid instances simultaneously")
		return
	}

	var state, difficulty string
	var maxPlayers, count int
	err := s.DB.QueryRowContext(ctx,
		`SELECT state, difficulty, max_players,
		 (SELECT COUNT(*) FROM raid_participants WHERE instance_id = $1)
		 FROM raid_instances WHERE instance_id = $1`,
		instID,
	).Scan(&state, &difficulty, &maxPlayers, &count)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "raid instance not found")
		return
	}
	if state != "lobby" {
		writeJSONError(w, http.StatusConflict, "raid has already started or ended")
		return
	}
	if count >= maxPlayers {
		writeJSONError(w, http.StatusConflict, "raid party is full")
		return
	}

	_, err = s.DB.ExecContext(ctx,
		`INSERT INTO raid_participants (instance_id, character_id, role_class, is_ready, connected)
		 VALUES ($1, $2, $3, FALSE, TRUE)`,
		instID, charID, charClass,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to join raid")
		return
	}

	newHP := ComputeScaledBossHP(difficulty, count+1)
	_, _ = s.DB.ExecContext(ctx, `UPDATE raid_instances SET boss_hp = $1, boss_max_hp = $1 WHERE instance_id = $2`, newHP, instID)

	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id":  instID,
		"joined":       true,
		"player_count": count + 1,
		"boss_max_hp":  newHP,
	})
}

func (s *Service) setReady(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string, ready bool) {
	ctx := r.Context()
	if _, _, ok := s.verifyCharOwnership(ctx, accountID, charID); !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	res, err := s.DB.ExecContext(ctx,
		`UPDATE raid_participants SET is_ready = $1 WHERE instance_id = $2 AND character_id = $3`,
		ready, instID, charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update ready state")
		return
	}
	rows, _ := res.RowsAffected()
	if rows == 0 {
		writeJSONError(w, http.StatusNotFound, "not a member of this raid")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"instance_id": instID, "character_id": charID, "is_ready": ready})
}

func (s *Service) startRaid(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string) {
	ctx := r.Context()
	if _, _, ok := s.verifyCharOwnership(ctx, accountID, charID); !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	var leaderID int
	var state, difficulty string
	err := s.DB.QueryRowContext(ctx,
		`SELECT leader_character_id, state, difficulty FROM raid_instances WHERE instance_id = $1`,
		instID,
	).Scan(&leaderID, &state, &difficulty)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "raid instance not found")
		return
	}
	if leaderID != charID {
		writeJSONError(w, http.StatusForbidden, "only the raid leader can start the raid")
		return
	}
	if state != "lobby" {
		writeJSONError(w, http.StatusConflict, "raid is not in lobby state")
		return
	}

	var totalCount, readyCount int
	_ = s.DB.QueryRowContext(ctx,
		`SELECT COUNT(*), COUNT(*) FILTER (WHERE is_ready) FROM raid_participants WHERE instance_id = $1`,
		instID,
	).Scan(&totalCount, &readyCount)
	if totalCount == 0 || readyCount < totalCount {
		writeJSONError(w, http.StatusConflict, fmt.Sprintf("ready check incomplete (%d/%d ready)", readyCount, totalCount))
		return
	}

	scaledHP := ComputeScaledBossHP(difficulty, totalCount)
	_, err = s.DB.ExecContext(ctx,
		`UPDATE raid_instances SET state = 'active', boss_hp = $1, boss_max_hp = $1, boss_phase = 1, started_at = NOW() WHERE instance_id = $2`,
		scaledHP, instID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to start raid")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id":  instID,
		"state":        "active",
		"player_count": totalCount,
		"boss_hp":      scaledHP,
		"boss_max_hp":  scaledHP,
		"boss_phase":   1,
	})
}

func (s *Service) recordCombatEvent(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string, dmg, heal int64, mech int, died, forceWipe bool) {
	ctx := r.Context()
	if _, _, ok := s.verifyCharOwnership(ctx, accountID, charID); !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	if dmg < 0 || heal < 0 || mech < 0 {
		writeJSONError(w, http.StatusBadRequest, "negative combat values rejected")
		return
	}
	// Anti-cheat clamp on single event delta
	if dmg > 250000 {
		dmg = 250000
	}
	if heal > 250000 {
		heal = 250000
	}

	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var state, raidID, difficulty string
	var bossHP, bossMaxHP, bossPhase, deathsCount int
	var startedAt sql.NullTime
	err = tx.QueryRowContext(ctx,
		`SELECT state, raid_id, difficulty, boss_hp, boss_max_hp, boss_phase, deaths_count, started_at
		 FROM raid_instances WHERE instance_id = $1 FOR UPDATE`,
		instID,
	).Scan(&state, &raidID, &difficulty, &bossHP, &bossMaxHP, &bossPhase, &deathsCount, &startedAt)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "raid instance not found")
		return
	}
	if state != "active" {
		writeJSONError(w, http.StatusConflict, "raid encounter is not active")
		return
	}

	deathInc := 0
	if died {
		deathInc = 1
	}
	res, err := tx.ExecContext(ctx,
		`UPDATE raid_participants
		 SET damage_dealt = damage_dealt + $1, healing_done = healing_done + $2,
		     mechanics_done = mechanics_done + $3, deaths = deaths + $4
		 WHERE instance_id = $5 AND character_id = $6`,
		dmg, heal, mech, deathInc, instID, charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to record contribution")
		return
	}
	if rows, _ := res.RowsAffected(); rows == 0 {
		writeJSONError(w, http.StatusForbidden, "character is not a participant in this raid")
		return
	}

	deathsCount += deathInc
	newHP := bossHP - int(dmg)
	if newHP < 0 {
		newHP = 0
	}
	newPhase := ComputeBossPhase(newHP, bossMaxHP)
	newState := "active"
	durSec := 0
	if startedAt.Valid {
		durSec = int(time.Since(startedAt.Time).Seconds())
	}

	if forceWipe {
		newState = "failed"
	} else if newHP == 0 {
		newState = "completed"
	}

	if newState != "active" {
		_, err = tx.ExecContext(ctx,
			`UPDATE raid_instances SET boss_hp = $1, boss_phase = $2, state = $3, deaths_count = $4, duration_sec = $5, ended_at = NOW() WHERE instance_id = $6`,
			newHP, newPhase, newState, deathsCount, durSec, instID,
		)
		var pCount int
		_ = tx.QueryRowContext(ctx, `SELECT COUNT(*) FROM raid_participants WHERE instance_id = $1`, instID).Scan(&pCount)
		_, _ = tx.ExecContext(ctx,
			`INSERT INTO raid_history (instance_id, raid_id, difficulty, player_count, outcome, duration_sec, deaths_count)
			 VALUES ($1, $2, $3, $4, $5, $6, $7)`,
			instID, raidID, difficulty, pCount, newState, durSec, deathsCount,
		)
		if newState == "completed" {
			_, _ = tx.ExecContext(ctx,
				`UPDATE world_boss_spawns
				 SET status = 'defeated', current_hp = 0, last_defeated_at = NOW(),
				     next_spawn_at = NOW() + (respawn_interval_sec || ' seconds')::interval,
				     active_instance_id = '', updated_at = NOW()
				 WHERE active_instance_id = $1`,
				instID,
			)
		}
	} else {
		_, err = tx.ExecContext(ctx,
			`UPDATE raid_instances SET boss_hp = $1, boss_phase = $2, deaths_count = $3 WHERE instance_id = $4`,
			newHP, newPhase, deathsCount, instID,
		)
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update boss state")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to commit combat event")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id": instID,
		"state":       newState,
		"boss_hp":     newHP,
		"boss_max_hp": bossMaxHP,
		"boss_phase":  newPhase,
		"phase_shift": newPhase != bossPhase,
		"deaths":      deathsCount,
	})
}

func (s *Service) claimRewards(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string) {
	ctx := r.Context()
	if _, _, ok := s.verifyCharOwnership(ctx, accountID, charID); !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}

	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var state, difficulty, lootRule string
	var totalDeaths int
	err = tx.QueryRowContext(ctx,
		`SELECT state, difficulty, loot_rule, deaths_count FROM raid_instances WHERE instance_id = $1`,
		instID,
	).Scan(&state, &difficulty, &lootRule, &totalDeaths)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "raid instance not found")
		return
	}
	if state != "completed" {
		writeJSONError(w, http.StatusConflict, "raid must be completed before claiming rewards")
		return
	}

	var dmg, heal int64
	var mech, pDeaths int
	var roleClass string
	err = tx.QueryRowContext(ctx,
		`SELECT damage_dealt, healing_done, mechanics_done, deaths, role_class
		 FROM raid_participants WHERE instance_id = $1 AND character_id = $2`,
		instID, charID,
	).Scan(&dmg, &heal, &mech, &pDeaths, &roleClass)
	if err != nil {
		writeJSONError(w, http.StatusForbidden, "character did not participate in this raid")
		return
	}

	bundle := EvaluateContributionReward(difficulty, lootRule, ContributionInput{
		DamageDealt:   dmg,
		HealingDone:   heal,
		MechanicsDone: mech,
		Deaths:        pDeaths,
		RoleClass:     roleClass,
	})
	if !bundle.Eligible {
		writeJSONError(w, http.StatusForbidden, "no eligible raid contribution recorded")
		return
	}

	itemsJSON, _ := json.Marshal(bundle.Items)
	// Hard duplicate-reward prevention via PRIMARY KEY (instance_id, character_id)
	res, err := tx.ExecContext(ctx,
		`INSERT INTO raid_reward_claims (instance_id, character_id, reward_tier, rewards_json)
		 VALUES ($1, $2, $3, $4)
		 ON CONFLICT (instance_id, character_id) DO NOTHING`,
		instID, charID, bundle.Tier, string(itemsJSON),
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to record reward claim")
		return
	}
	if rows, _ := res.RowsAffected(); rows == 0 {
		writeJSONError(w, http.StatusConflict, "raid reward already claimed for this instance")
		return
	}

	// Deliver rewards via existing in-game mail system (Phase 37 player_mail table)
	_, _ = tx.ExecContext(ctx,
		`INSERT INTO player_mail (character_id, sender_name, subject, body, gold_attachment, item_attachment_id, item_attachment_qty)
		 VALUES ($1, 'Etheria Raid Command', $2, $3, $4, $5, 1)`,
		charID,
		fmt.Sprintf("Raid Victory: Vorath (%s)", strings.ToUpper(difficulty)),
		fmt.Sprintf("Congratulations! Your %s-tier raid contribution earned %d Gold, %d XP, and %s.", bundle.Tier, bundle.Gold, bundle.XP, strings.Join(bundle.Items, ", ")),
		bundle.Gold,
		bundle.Items[0],
	)

	// Unlock raid achievements & titles
	unlocked := []string{}
	grantAch := func(achID, title string) {
		r2, e2 := tx.ExecContext(ctx,
			`INSERT INTO raid_achievements (character_id, achievement_id, title_reward)
			 VALUES ($1, $2, $3) ON CONFLICT (character_id, achievement_id) DO NOTHING`,
			charID, achID, title,
		)
		if e2 == nil {
			if n, _ := r2.RowsAffected(); n > 0 {
				unlocked = append(unlocked, achID)
				if title != "" {
					_, _ = tx.ExecContext(ctx,
						`INSERT INTO player_titles (character_id, title, season_id, is_active)
						 VALUES ($1, $2, 'raid_p38', FALSE) ON CONFLICT (character_id, title, season_id) DO NOTHING`,
						charID, title,
					)
				}
			}
		}
	}

	grantAch("first_world_boss_defeat", "Void Challenger")
	grantAch("dragon_slayer", "Dragon Slayer")
	if totalDeaths == 0 {
		grantAch("flawless_raid", "Flawless Raider")
	}
	if difficulty == "elite" {
		grantAch("void_conqueror", "Void Conqueror")
	}
	classAch := "raid_class_" + strings.ToLower(roleClass)
	grantAch(classAch, roleClass+" of the Sanctum")

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to commit raid rewards")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id":           instID,
		"claimed":               true,
		"reward":                bundle,
		"achievements_unlocked": unlocked,
	})
}

func (s *Service) setConnectionState(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string, connected bool) {
	ctx := r.Context()
	if _, _, ok := s.verifyCharOwnership(ctx, accountID, charID); !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	res, err := s.DB.ExecContext(ctx,
		`UPDATE raid_participants SET connected = $1 WHERE instance_id = $2 AND character_id = $3`,
		connected, instID, charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to update connection state")
		return
	}
	if rows, _ := res.RowsAffected(); rows == 0 {
		writeJSONError(w, http.StatusNotFound, "not a member of this raid")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"instance_id": instID, "character_id": charID, "connected": connected})
}

func (s *Service) leaveRaid(w http.ResponseWriter, r *http.Request, accountID, charID int, instID string) {
	ctx := r.Context()
	if _, _, ok := s.verifyCharOwnership(ctx, accountID, charID); !ok {
		writeJSONError(w, http.StatusForbidden, "character not owned by account")
		return
	}
	_, _ = s.DB.ExecContext(ctx, `DELETE FROM raid_participants WHERE instance_id = $1 AND character_id = $2`, instID, charID)
	var remaining int
	_ = s.DB.QueryRowContext(ctx, `SELECT COUNT(*) FROM raid_participants WHERE instance_id = $1`, instID).Scan(&remaining)
	if remaining == 0 {
		_, _ = s.DB.ExecContext(ctx, `UPDATE raid_instances SET state = 'closed', ended_at = NOW() WHERE instance_id = $1 AND state IN ('lobby', 'active')`, instID)
	}
	writeJSON(w, http.StatusOK, map[string]any{"instance_id": instID, "left": true, "remaining_players": remaining})
}

func (s *Service) getRaidInstance(w http.ResponseWriter, r *http.Request, instID string) {
	ctx := r.Context()
	var raidID, diff, state, bossID, lootRule string
	var maxP, leaderID, bossHP, bossMaxHP, phase, enrage, deaths, dur int
	err := s.DB.QueryRowContext(ctx,
		`SELECT raid_id, difficulty, max_players, leader_character_id, state, boss_id, boss_hp, boss_max_hp, boss_phase, enrage_timer_sec, loot_rule, deaths_count, duration_sec
		 FROM raid_instances WHERE instance_id = $1`,
		instID,
	).Scan(&raidID, &diff, &maxP, &leaderID, &state, &bossID, &bossHP, &bossMaxHP, &phase, &enrage, &lootRule, &deaths, &dur)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "raid instance not found")
		return
	}
	rows, _ := s.DB.QueryContext(ctx,
		`SELECT rp.character_id, c.name, rp.role_class, rp.job_name, rp.is_ready, rp.damage_dealt, rp.healing_done, rp.mechanics_done, rp.deaths, rp.connected
		 FROM raid_participants rp
		 JOIN characters c ON c.id = rp.character_id
		 WHERE rp.instance_id = $1 ORDER BY rp.joined_at ASC`,
		instID,
	)
	members := []map[string]any{}
	if rows != nil {
		defer rows.Close()
		for rows.Next() {
			var cid, mech, d int
			var name, cls, job string
			var ready, conn bool
			var dmg, heal int64
			if rows.Scan(&cid, &name, &cls, &job, &ready, &dmg, &heal, &mech, &d, &conn) == nil {
				members = append(members, map[string]any{
					"character_id":   cid,
					"name":           name,
					"role_class":     cls,
					"job_name":       job,
					"is_ready":       ready,
					"damage_dealt":   dmg,
					"healing_done":   heal,
					"mechanics_done": mech,
					"deaths":         d,
					"connected":      conn,
				})
			}
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"instance_id":       instID,
		"raid_id":           raidID,
		"difficulty":        diff,
		"max_players":       maxP,
		"leader_character":  leaderID,
		"state":             state,
		"boss_id":           bossID,
		"boss_hp":           bossHP,
		"boss_max_hp":       bossMaxHP,
		"boss_phase":        phase,
		"enrage_timer_sec":  enrage,
		"loot_rule":         lootRule,
		"deaths_count":      deaths,
		"duration_sec":      dur,
		"participants":      members,
	})
}

func (s *Service) listRaids(w http.ResponseWriter, r *http.Request) {
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT ri.instance_id, ri.raid_id, ri.difficulty, ri.max_players, ri.state, ri.boss_hp, ri.boss_max_hp, ri.boss_phase,
		        (SELECT COUNT(*) FROM raid_participants rp WHERE rp.instance_id = ri.instance_id)
		 FROM raid_instances ri
		 WHERE ri.state IN ('lobby', 'active')
		 ORDER BY ri.created_at DESC LIMIT 20`,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to list raids")
		return
	}
	defer rows.Close()
	list := []map[string]any{}
	for rows.Next() {
		var id, raidID, diff, st string
		var maxP, hp, mhp, ph, cnt int
		if rows.Scan(&id, &raidID, &diff, &maxP, &st, &hp, &mhp, &ph, &cnt) == nil {
			list = append(list, map[string]any{
				"instance_id":  id,
				"raid_id":      raidID,
				"difficulty":   diff,
				"max_players":  maxP,
				"player_count": cnt,
				"state":        st,
				"boss_hp":      hp,
				"boss_max_hp":  mhp,
				"boss_phase":   ph,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"raids": list})
}

func (s *Service) getRaidHistory(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT instance_id, raid_id, difficulty, player_count, outcome, duration_sec, deaths_count, completed_at
		 FROM raid_history ORDER BY completed_at DESC LIMIT 20`,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to load raid history")
		return
	}
	defer rows.Close()
	hist := []map[string]any{}
	for rows.Next() {
		var id, raidID, diff, out string
		var pc, dur, d int
		var ts time.Time
		if rows.Scan(&id, &raidID, &diff, &pc, &out, &dur, &d, &ts) == nil {
			hist = append(hist, map[string]any{
				"instance_id":  id,
				"raid_id":      raidID,
				"difficulty":   diff,
				"player_count": pc,
				"outcome":      out,
				"duration_sec": dur,
				"deaths_count": d,
				"completed_at": ts.UTC().Format(time.RFC3339),
			})
		}
	}
	achs := []map[string]any{}
	if charID > 0 {
		if _, _, ok := s.verifyCharOwnership(r.Context(), accountID, charID); ok {
			arows, _ := s.DB.QueryContext(r.Context(),
				`SELECT achievement_id, title_reward, unlocked_at FROM raid_achievements WHERE character_id = $1 ORDER BY unlocked_at DESC`,
				charID,
			)
			if arows != nil {
				defer arows.Close()
				for arows.Next() {
					var aid, title string
					var ats time.Time
					if arows.Scan(&aid, &title, &ats) == nil {
						achs = append(achs, map[string]any{
							"achievement_id": aid,
							"title_reward":   title,
							"unlocked_at":    ats.UTC().Format(time.RFC3339),
						})
					}
				}
			}
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"history": hist, "achievements": achs})
}

func (s *Service) worldBossRouteHandler(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	if r.Method == http.MethodGet {
		rows, err := s.DB.QueryContext(ctx,
			`SELECT boss_id, boss_name, map_id, pos_x, pos_y, pos_z, status, current_hp, max_hp, phase, active_instance_id, respawn_interval_sec, next_spawn_at
			 FROM world_boss_spawns ORDER BY boss_id ASC`,
		)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to load world bosses")
			return
		}
		defer rows.Close()
		bosses := []map[string]any{}
		for rows.Next() {
			var bid, bname, mid, st, ainst string
			var px, py, pz float64
			var chp, mhp, ph, rsec int
			var nextSpawn time.Time
			if rows.Scan(&bid, &bname, &mid, &px, &py, &pz, &st, &chp, &mhp, &ph, &ainst, &rsec, &nextSpawn) == nil {
				bosses = append(bosses, map[string]any{
					"boss_id":              bid,
					"boss_name":            bname,
					"map_id":               mid,
					"pos":                  map[string]float64{"x": px, "y": py, "z": pz},
					"status":               st,
					"current_hp":           chp,
					"max_hp":               mhp,
					"phase":                ph,
					"active_instance_id":   ainst,
					"respawn_interval_sec": rsec,
					"next_spawn_at":        nextSpawn.UTC().Format(time.RFC3339),
				})
			}
		}
		writeJSON(w, http.StatusOK, map[string]any{"world_bosses": bosses})
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(ctx, s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	var body struct {
		BossID      string `json:"boss_id"`
		CharacterID int    `json:"character_id"`
		Difficulty  string `json:"difficulty"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if body.BossID == "" {
		body.BossID = "vorath_ancient_void_dragon"
	}
	action := strings.TrimSpace(r.URL.Query().Get("action"))
	if action == "spawn" {
		// Server-authoritative spawn trigger (if scheduled time reached or event trigger)
		if _, _, ok := s.verifyCharOwnership(ctx, ident.AccountID, body.CharacterID); !ok {
			writeJSONError(w, http.StatusForbidden, "character not owned by account")
			return
		}
		hp := ComputeScaledBossHP("normal", 10)
		instID := newInstanceID("wboss")
		_, err := s.DB.ExecContext(ctx,
			`UPDATE world_boss_spawns
			 SET status = 'active', current_hp = $1, max_hp = $1, phase = 1, active_instance_id = $2, updated_at = NOW()
			 WHERE boss_id = $3`,
			hp, instID, body.BossID,
		)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "failed to spawn world boss")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"boss_id":            body.BossID,
			"status":             "active",
			"current_hp":         hp,
			"max_hp":             hp,
			"active_instance_id": instID,
		})
		return
	}
	writeJSONError(w, http.StatusBadRequest, "unknown world-boss action")
}
