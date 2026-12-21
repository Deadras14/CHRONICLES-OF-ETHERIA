package competitive

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"

	"chronicles-backend/backend/internal/auth"
)

type QueueEntry struct {
	CharacterID int       `json:"character_id"`
	AccountID   int       `json:"account_id"`
	Mode        string    `json:"mode"`
	Rating      int       `json:"rating"`
	Region      string    `json:"region"`
	JoinedAt    time.Time `json:"joined_at"`
}

type Service struct {
	DB    *sql.DB
	qMu   sync.Mutex
	queue map[int]QueueEntry // character_id -> entry
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db, queue: make(map[int]QueueEntry)}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/competitive/queue/join", s.queueJoinHandler)
	mux.HandleFunc("/api/competitive/queue/leave", s.queueLeaveHandler)
	mux.HandleFunc("/api/competitive/queue/status", s.queueStatusHandler)
	mux.HandleFunc("/api/competitive/guild/create", s.guildCreateHandler)
	mux.HandleFunc("/api/competitive/guild/invite", s.guildInviteHandler)
	mux.HandleFunc("/api/competitive/guild/respond", s.guildRespondHandler)
	mux.HandleFunc("/api/competitive/guild/leave", s.guildLeaveHandler)
	mux.HandleFunc("/api/competitive/guild/transfer", s.guildTransferHandler)
	mux.HandleFunc("/api/competitive/guild/roster", s.guildRosterHandler)
	mux.HandleFunc("/api/competitive/match/finalize", s.matchFinalizeHandler)
	mux.HandleFunc("/api/competitive/leaderboard", s.leaderboardHandler)
	mux.HandleFunc("/api/competitive/season/finalize", s.seasonFinalizeHandler)
	mux.HandleFunc("/api/mail/inbox", s.mailInboxHandler)
	mux.HandleFunc("/api/mail/claim", s.mailClaimHandler)
	mux.HandleFunc("/api/redeem", s.redeemHandler)
	mux.HandleFunc("/api/redeem/admin/create", s.redeemAdminCreateHandler)
}

func (s *Service) getAccountRole(r *http.Request, acctID int) string {
	var role string
	_ = s.DB.QueryRowContext(r.Context(), `SELECT role FROM accounts WHERE id = $1`, acctID).Scan(&role)
	return strings.ToLower(strings.TrimSpace(role))
}

func (s *Service) ownsChar(r *http.Request, acctID, charID int) bool {
	var ok bool
	_ = s.DB.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM characters WHERE id=$1 AND account_id=$2 AND deleted_at IS NULL)`, charID, acctID).Scan(&ok)
	return ok
}

func (s *Service) queueJoinHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		Mode        string `json:"mode"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	mode := strings.ToLower(strings.TrimSpace(body.Mode))
	if mode != "1v1" && mode != "3v3" && mode != "guild_5v5_crystal" {
		writeErr(w, http.StatusBadRequest, "invalid mode")
		return
	}
	rating := 1000
	_ = s.DB.QueryRowContext(r.Context(),
		`SELECT rating FROM competitive_player_ratings WHERE season_id=$1 AND character_id=$2`, ActiveSeasonID, body.CharacterID,
	).Scan(&rating)

	s.qMu.Lock()
	s.queue[body.CharacterID] = QueueEntry{CharacterID: body.CharacterID, AccountID: ident.AccountID, Mode: mode, Rating: rating, Region: "ph-mnl", JoinedAt: time.Now().UTC()}
	inMode := 0
	for _, q := range s.queue {
		if q.Mode == mode {
			inMode++
		}
	}
	s.qMu.Unlock()
	writeJSON(w, http.StatusOK, map[string]any{"queued": true, "mode": mode, "players_in_queue": inMode, "ruleset": RankedRuleset})
}

func (s *Service) queueLeaveHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int `json:"character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	s.qMu.Lock()
	delete(s.queue, body.CharacterID)
	s.qMu.Unlock()
	writeJSON(w, http.StatusOK, map[string]any{"queued": false})
}

func (s *Service) queueStatusHandler(w http.ResponseWriter, r *http.Request) {
	mode := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("mode")))
	if mode == "" {
		mode = "1v1"
	}
	s.qMu.Lock()
	count := 0
	for _, q := range s.queue {
		if q.Mode == mode {
			count++
		}
	}
	s.qMu.Unlock()
	writeJSON(w, http.StatusOK, map[string]any{"mode": mode, "players_in_queue": count, "season_id": ActiveSeasonID, "ruleset": RankedRuleset})
}

func (s *Service) guildCreateHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		GuildName   string `json:"guild_name"`
		Emblem      string `json:"emblem"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	gname := strings.TrimSpace(body.GuildName)
	if len(gname) < 3 || len(gname) > 36 {
		writeErr(w, http.StatusBadRequest, "guild_name must be 3-36 chars")
		return
	}
	if strings.TrimSpace(body.Emblem) == "" {
		body.Emblem = "dawn_crest"
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var gid int
	if err := tx.QueryRowContext(r.Context(),
		`INSERT INTO guilds (name, normalized_name, emblem, leader_character_id) VALUES ($1, $2, $3, $4) RETURNING id`,
		gname, strings.ToLower(gname), body.Emblem, body.CharacterID,
	).Scan(&gid); err != nil {
		writeErr(w, http.StatusConflict, "guild name already taken")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `INSERT INTO guild_members (guild_id, character_id, role) VALUES ($1, $2, 'leader')`, gid, body.CharacterID)
	_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_guild_ratings (season_id, guild_id, rating, division) VALUES ($1, $2, 1000, 'Bronze') ON CONFLICT DO NOTHING`, ActiveSeasonID, gid)
	_ = tx.Commit()
	writeJSON(w, http.StatusCreated, map[string]any{"guild_id": gid, "name": gname, "emblem": body.Emblem})
}

func (s *Service) guildInviteHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		TargetName  string `json:"target_name"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusForbidden, "character not owned")
		return
	}
	var guildID int
	var role string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT guild_id, role FROM guild_members WHERE character_id=$1`, body.CharacterID).Scan(&guildID, &role); err != nil || (role != "leader" && role != "officer") {
		writeErr(w, http.StatusForbidden, "guild leader or officer permission required")
		return
	}
	var targetID int
	if err := s.DB.QueryRowContext(r.Context(), `SELECT id FROM characters WHERE normalized_name=$1 AND deleted_at IS NULL`, strings.ToLower(strings.TrimSpace(body.TargetName))).Scan(&targetID); err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if targetID == body.CharacterID {
		writeErr(w, http.StatusBadRequest, "cannot invite yourself")
		return
	}
	var alreadyMember bool
	_ = s.DB.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM guild_members WHERE character_id=$1)`, targetID).Scan(&alreadyMember)
	if alreadyMember {
		writeErr(w, http.StatusConflict, "character is already in a guild")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `UPDATE guild_invitations SET status='expired' WHERE status='pending' AND expires_at <= NOW()`)
	var inviteID int64
	if err := s.DB.QueryRowContext(r.Context(), `
		INSERT INTO guild_invitations (guild_id, inviter_character_id, target_character_id)
		VALUES ($1, $2, $3) RETURNING id
	`, guildID, body.CharacterID, targetID).Scan(&inviteID); err != nil {
		writeErr(w, http.StatusConflict, "pending guild invitation already exists")
		return
	}
	writeJSON(w, http.StatusCreated, map[string]any{"ok": true, "invite_id": inviteID, "target_character_id": targetID})
}

func (s *Service) guildRespondHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int   `json:"character_id"`
		InviteID    int64 `json:"invite_id"`
		Accept      bool  `json:"accept"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.InviteID <= 0 || !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "transaction failed")
		return
	}
	defer tx.Rollback()
	var guildID int
	var expiresAt time.Time
	if err := tx.QueryRowContext(r.Context(), `
		SELECT guild_id, expires_at FROM guild_invitations
		WHERE id=$1 AND target_character_id=$2 AND status='pending' FOR UPDATE
	`, body.InviteID, body.CharacterID).Scan(&guildID, &expiresAt); err != nil {
		writeErr(w, http.StatusNotFound, "pending guild invitation not found")
		return
	}
	if !expiresAt.After(time.Now()) {
		_, _ = tx.ExecContext(r.Context(), `UPDATE guild_invitations SET status='expired' WHERE id=$1`, body.InviteID)
		_ = tx.Commit()
		writeErr(w, http.StatusGone, "guild invitation expired")
		return
	}
	if body.Accept {
		var inGuild bool
		_ = tx.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM guild_members WHERE character_id=$1)`, body.CharacterID).Scan(&inGuild)
		if inGuild {
			writeErr(w, http.StatusConflict, "leave your current guild before joining another")
			return
		}
		if _, err := tx.ExecContext(r.Context(), `INSERT INTO guild_members (guild_id, character_id, role) VALUES ($1, $2, 'member')`, guildID, body.CharacterID); err != nil {
			writeErr(w, http.StatusConflict, "could not join guild")
			return
		}
		_, _ = tx.ExecContext(r.Context(), `UPDATE guild_invitations SET status='accepted' WHERE id=$1`, body.InviteID)
		_, _ = tx.ExecContext(r.Context(), `UPDATE guild_invitations SET status='cancelled' WHERE target_character_id=$1 AND status='pending' AND id<>$2`, body.CharacterID, body.InviteID)
	} else {
		_, _ = tx.ExecContext(r.Context(), `UPDATE guild_invitations SET status='declined' WHERE id=$1`, body.InviteID)
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "accepted": body.Accept, "guild_id": guildID})
}

func (s *Service) guildLeaveHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int `json:"character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "transaction failed")
		return
	}
	defer tx.Rollback()
	var guildID int
	var role string
	if err := tx.QueryRowContext(r.Context(), `SELECT guild_id, role FROM guild_members WHERE character_id=$1 FOR UPDATE`, body.CharacterID).Scan(&guildID, &role); err != nil {
		writeErr(w, http.StatusBadRequest, "character is not in a guild")
		return
	}
	var count int
	_ = tx.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM guild_members WHERE guild_id=$1`, guildID).Scan(&count)
	if role == "leader" && count > 1 {
		writeErr(w, http.StatusConflict, "guild leader must transfer leadership before leaving")
		return
	}
	if role == "leader" {
		if _, err := tx.ExecContext(r.Context(), `DELETE FROM guilds WHERE id=$1`, guildID); err != nil {
			writeErr(w, http.StatusInternalServerError, "could not disband guild")
			return
		}
	} else {
		_, _ = tx.ExecContext(r.Context(), `DELETE FROM guild_members WHERE guild_id=$1 AND character_id=$2`, guildID, body.CharacterID)
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "guild_disbanded": role == "leader"})
}

func (s *Service) guildTransferHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID       int `json:"character_id"`
		TargetCharacterID int `json:"target_character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 || body.TargetCharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid request")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusForbidden, "character not owned")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "transaction failed")
		return
	}
	defer tx.Rollback()
	var guildID int
	var role string
	if err := tx.QueryRowContext(r.Context(), `SELECT guild_id, role FROM guild_members WHERE character_id=$1 FOR UPDATE`, body.CharacterID).Scan(&guildID, &role); err != nil || role != "leader" {
		writeErr(w, http.StatusForbidden, "guild leader permission required")
		return
	}
	var targetIsMember bool
	_ = tx.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM guild_members WHERE guild_id=$1 AND character_id=$2)`, guildID, body.TargetCharacterID).Scan(&targetIsMember)
	if !targetIsMember || body.TargetCharacterID == body.CharacterID {
		writeErr(w, http.StatusBadRequest, "target must be another guild member")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE guild_members SET role='member' WHERE guild_id=$1 AND character_id=$2`, guildID, body.CharacterID); err != nil {
		writeErr(w, http.StatusInternalServerError, "could not update previous leader")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE guild_members SET role='leader' WHERE guild_id=$1 AND character_id=$2`, guildID, body.TargetCharacterID); err != nil {
		writeErr(w, http.StatusInternalServerError, "could not promote new leader")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE guilds SET leader_character_id=$1 WHERE id=$2`, body.TargetCharacterID, guildID); err != nil {
		writeErr(w, http.StatusInternalServerError, "could not transfer guild leadership")
		return
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "guild_id": guildID, "leader_character_id": body.TargetCharacterID})
}

func (s *Service) guildRosterHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		GuildID      int   `json:"guild_id"`
		ActorCharID  int   `json:"actor_character_id"`
		CharacterIDs []int `json:"character_ids"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.GuildID <= 0 || len(body.CharacterIDs) != 5 {
		writeErr(w, http.StatusBadRequest, "5v5 guild roster requires exactly 5 character_ids")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.ActorCharID) {
		writeErr(w, http.StatusForbidden, "character not owned")
		return
	}
	var gRole string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT role FROM guild_members WHERE guild_id=$1 AND character_id=$2`, body.GuildID, body.ActorCharID).Scan(&gRole); err != nil || (gRole != "leader" && gRole != "officer") {
		writeErr(w, http.StatusForbidden, "guild leader or officer permission required")
		return
	}
	seen := map[int]bool{}
	for _, cid := range body.CharacterIDs {
		if cid <= 0 || seen[cid] {
			writeErr(w, http.StatusBadRequest, "roster must contain 5 distinct valid members")
			return
		}
		seen[cid] = true
		var inGuild bool
		_ = s.DB.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM guild_members WHERE guild_id=$1 AND character_id=$2)`, body.GuildID, cid).Scan(&inGuild)
		if !inGuild {
			writeErr(w, http.StatusForbidden, "all 5 roster players must belong to this guild")
			return
		}
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	_, _ = tx.ExecContext(r.Context(), `DELETE FROM competitive_guild_rosters WHERE season_id=$1 AND guild_id=$2`, ActiveSeasonID, body.GuildID)
	for i, cid := range body.CharacterIDs {
		if _, err := tx.ExecContext(r.Context(),
			`INSERT INTO competitive_guild_rosters (season_id, guild_id, character_id, slot_index) VALUES ($1, $2, $3, $4)`,
			ActiveSeasonID, body.GuildID, cid, i+1,
		); err != nil {
			writeErr(w, http.StatusConflict, "a player is already locked to another guild roster this season")
			return
		}
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"registered": true, "guild_id": body.GuildID, "season_id": ActiveSeasonID, "roster": body.CharacterIDs})
}

func (s *Service) matchFinalizeHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	// Reject ordinary client-forged match results: only server/GM/Dev authority can finalize matches
	role := s.getAccountRole(r, ident.AccountID)
	if role != "gm" && role != "game_master" && role != "developer" && role != "admin" {
		writeErr(w, http.StatusForbidden, "authoritative match server permission required")
		return
	}
	var body struct {
		MatchID  string `json:"match_id"`
		Mode     string `json:"mode"`
		TeamAID  int    `json:"team_a_id"`
		TeamBID  int    `json:"team_b_id"`
		WinnerID int    `json:"winner_id"`
		ScoreA   int    `json:"score_a"`
		ScoreB   int    `json:"score_b"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.MatchID == "" || body.TeamAID <= 0 || body.TeamBID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid match result payload")
		return
	}
	if body.WinnerID != body.TeamAID && body.WinnerID != body.TeamBID {
		writeErr(w, http.StatusBadRequest, "winner_id must match team_a_id or team_b_id")
		return
	}
	loserID := body.TeamBID
	if body.WinnerID == body.TeamBID {
		loserID = body.TeamAID
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var exists bool
	_ = tx.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM competitive_matches WHERE match_id=$1)`, body.MatchID).Scan(&exists)
	if exists {
		writeErr(w, http.StatusConflict, "match already finalized")
		return
	}

	var wRating, lRating int = 1000, 1000
	if body.Mode == "guild_5v5_crystal" {
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_guild_ratings (season_id, guild_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`, ActiveSeasonID, body.WinnerID)
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_guild_ratings (season_id, guild_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`, ActiveSeasonID, loserID)
		_ = tx.QueryRowContext(r.Context(), `SELECT rating FROM competitive_guild_ratings WHERE season_id=$1 AND guild_id=$2 FOR UPDATE`, ActiveSeasonID, body.WinnerID).Scan(&wRating)
		_ = tx.QueryRowContext(r.Context(), `SELECT rating FROM competitive_guild_ratings WHERE season_id=$1 AND guild_id=$2 FOR UPDATE`, ActiveSeasonID, loserID).Scan(&lRating)
		gain, loss := ComputeEloDelta(wRating, lRating, 32)
		_, _ = tx.ExecContext(r.Context(), `UPDATE competitive_guild_ratings SET rating=rating+$1, division=$2, wins=wins+1, updated_at=NOW() WHERE season_id=$3 AND guild_id=$4`, gain, DivisionForRating(wRating+gain), ActiveSeasonID, body.WinnerID)
		_, _ = tx.ExecContext(r.Context(), `UPDATE competitive_guild_ratings SET rating=rating-$1, division=$2, losses=losses+1, updated_at=NOW() WHERE season_id=$3 AND guild_id=$4`, loss, DivisionForRating(lRating-loss), ActiveSeasonID, loserID)
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_matches (match_id, season_id, mode, team_a_id, team_b_id, winner_id, score_a, score_b, rating_delta) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`, body.MatchID, ActiveSeasonID, body.Mode, body.TeamAID, body.TeamBID, body.WinnerID, body.ScoreA, body.ScoreB, gain)
		_ = tx.Commit()
		writeJSON(w, http.StatusOK, map[string]any{"finalized": true, "match_id": body.MatchID, "rating_gain": gain, "winner_new_rating": wRating + gain})
		return
	}

	_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_player_ratings (season_id, character_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`, ActiveSeasonID, body.WinnerID)
	_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_player_ratings (season_id, character_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`, ActiveSeasonID, loserID)
	_ = tx.QueryRowContext(r.Context(), `SELECT rating FROM competitive_player_ratings WHERE season_id=$1 AND character_id=$2 FOR UPDATE`, ActiveSeasonID, body.WinnerID).Scan(&wRating)
	_ = tx.QueryRowContext(r.Context(), `SELECT rating FROM competitive_player_ratings WHERE season_id=$1 AND character_id=$2 FOR UPDATE`, ActiveSeasonID, loserID).Scan(&lRating)
	gain, loss := ComputeEloDelta(wRating, lRating, 32)
	_, _ = tx.ExecContext(r.Context(), `UPDATE competitive_player_ratings SET rating=rating+$1, division=$2, wins=wins+1, placements_done=placements_done+1, updated_at=NOW() WHERE season_id=$3 AND character_id=$4`, gain, DivisionForRating(wRating+gain), ActiveSeasonID, body.WinnerID)
	_, _ = tx.ExecContext(r.Context(), `UPDATE competitive_player_ratings SET rating=rating-$1, division=$2, losses=losses+1, placements_done=placements_done+1, updated_at=NOW() WHERE season_id=$3 AND character_id=$4`, loss, DivisionForRating(lRating-loss), ActiveSeasonID, loserID)
	_, _ = tx.ExecContext(r.Context(), `INSERT INTO competitive_matches (match_id, season_id, mode, team_a_id, team_b_id, winner_id, score_a, score_b, rating_delta) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)`, body.MatchID, ActiveSeasonID, body.Mode, body.TeamAID, body.TeamBID, body.WinnerID, body.ScoreA, body.ScoreB, gain)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"finalized": true, "match_id": body.MatchID, "rating_gain": gain, "winner_new_rating": wRating + gain})
}

func (s *Service) leaderboardHandler(w http.ResponseWriter, r *http.Request) {
	kind := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("type")))
	if kind == "guild" {
		rows, _ := s.DB.QueryContext(r.Context(), `
			SELECT g.id, g.name, g.emblem, r.rating, r.division, r.wins, r.losses
			FROM competitive_guild_ratings r JOIN guilds g ON g.id = r.guild_id
			WHERE r.season_id = $1 ORDER BY r.rating DESC, r.wins DESC, g.id ASC LIMIT 10
		`, ActiveSeasonID)
		out := []map[string]any{}
		if rows != nil {
			defer rows.Close()
			rank := 0
			for rows.Next() {
				rank++
				var id, rat, wins, losses int
				var name, emb, div string
				if err := rows.Scan(&id, &name, &emb, &rat, &div, &wins, &losses); err == nil {
					out = append(out, map[string]any{
						"rank": rank, "guild_id": id, "name": name, "emblem": emb, "rating": rat,
						"division": div, "wins": wins, "losses": losses, "title": Top10GuildTitles[rank-1],
					})
				}
			}
		}
		writeJSON(w, http.StatusOK, map[string]any{"season_id": ActiveSeasonID, "type": "guild", "entries": out})
		return
	}
	rows, _ := s.DB.QueryContext(r.Context(), `
		SELECT c.id, c.name, c.class_id, r.rating, r.division, r.wins, r.losses
		FROM competitive_player_ratings r JOIN characters c ON c.id = r.character_id
		WHERE r.season_id = $1 ORDER BY r.rating DESC, r.wins DESC, c.id ASC LIMIT 10
	`, ActiveSeasonID)
	out := []map[string]any{}
	if rows != nil {
		defer rows.Close()
		rank := 0
		for rows.Next() {
			rank++
			var id, rat, wins, losses int
			var name, cls, div string
			if err := rows.Scan(&id, &name, &cls, &rat, &div, &wins, &losses); err == nil {
				out = append(out, map[string]any{
					"rank": rank, "character_id": id, "name": name, "class_id": cls, "rating": rat,
					"division": div, "wins": wins, "losses": losses, "title": Top10IndividualTitles[rank-1],
				})
			}
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"season_id": ActiveSeasonID, "type": "individual", "entries": out})
}

func (s *Service) seasonFinalizeHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "developer" && role != "admin" {
		writeErr(w, http.StatusForbidden, "developer or admin role required")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var finalized bool
	_ = tx.QueryRowContext(r.Context(), `SELECT finalized FROM competitive_seasons WHERE season_id=$1 FOR UPDATE`, ActiveSeasonID).Scan(&finalized)
	if finalized {
		writeErr(w, http.StatusConflict, "season already finalized")
		return
	}
	rows, _ := tx.QueryContext(r.Context(), `
		SELECT c.id, c.account_id, r.rating FROM competitive_player_ratings r JOIN characters c ON c.id = r.character_id
		WHERE r.season_id=$1 ORDER BY r.rating DESC, r.wins DESC, c.id ASC LIMIT 10
	`, ActiveSeasonID)
	type topEntry struct{ cid, aid int }
	tops := []topEntry{}
	if rows != nil {
		for rows.Next() {
			var e topEntry
			var rat int
			if err := rows.Scan(&e.cid, &e.aid, &rat); err == nil {
				tops = append(tops, e)
			}
		}
		rows.Close()
	}
	for i, e := range tops {
		title := Top10IndividualTitles[i]
		_, _ = tx.ExecContext(r.Context(), `UPDATE player_titles SET is_active = FALSE WHERE character_id = $1`, e.cid)
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO player_titles (character_id, title, season_id, is_active) VALUES ($1,$2,$3,TRUE) ON CONFLICT DO NOTHING`, e.cid, title, ActiveSeasonID)
		att, _ := json.Marshal(map[string]any{"gold": 1500 - i*100, "title": title})
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO mail_messages (account_id, character_id, mail_type, subject, body, attachments, reward_source, season_id)
			VALUES ($1,$2,'competitive',$3,$4,$5::jsonb,'season_top10',$6)
		`, e.aid, e.cid, "Season Top 10 Reward: "+title, "Congratulations on finishing Top 10 in "+ActiveSeasonID+"!", string(att), ActiveSeasonID)
	}
	_, _ = tx.ExecContext(r.Context(), `UPDATE competitive_seasons SET finalized=TRUE, finalized_at=NOW() WHERE season_id=$1`, ActiveSeasonID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"finalized": true, "season_id": ActiveSeasonID, "rewarded_players": len(tops)})
}

func (s *Service) mailInboxHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	rows, err := s.DB.QueryContext(r.Context(), `
		SELECT id, mail_type, sender, subject, body, attachments::text, is_read, claimed, season_id, created_at
		FROM mail_messages WHERE account_id = $1 ORDER BY id DESC LIMIT 50
	`, ident.AccountID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not load inbox")
		return
	}
	defer rows.Close()
	msgs := []map[string]any{}
	unread := 0
	for rows.Next() {
		var id int64
		var mt, snd, subj, bd, attTxt, sid, ts string
		var rd, clm bool
		if err := rows.Scan(&id, &mt, &snd, &subj, &bd, &attTxt, &rd, &clm, &sid, &ts); err == nil {
			if !rd {
				unread++
			}
			att := map[string]any{}
			_ = json.Unmarshal([]byte(attTxt), &att)
			msgs = append(msgs, map[string]any{
				"id": id, "mail_type": mt, "sender": snd, "subject": subj, "body": bd,
				"attachments": att, "is_read": rd, "claimed": clm, "season_id": sid, "created_at": ts,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"unread": unread, "messages": msgs})
}

func (s *Service) mailClaimHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		MailID      int64 `json:"mail_id"`
		CharacterID int   `json:"character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.MailID <= 0 || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var attTxt string
	var claimed bool
	if err := tx.QueryRowContext(r.Context(), `SELECT attachments::text, claimed FROM mail_messages WHERE id=$1 AND account_id=$2 FOR UPDATE`, body.MailID, ident.AccountID).Scan(&attTxt, &claimed); err != nil {
		writeErr(w, http.StatusNotFound, "mail not found")
		return
	}
	if claimed {
		writeErr(w, http.StatusConflict, "mail attachments already claimed")
		return
	}
	att := map[string]any{}
	_ = json.Unmarshal([]byte(attTxt), &att)
	gold := int(0)
	if g, okG := att["gold"].(float64); okG {
		gold = int(g)
	}
	treats := int(0)
	if tr, okT := att["treats"].(float64); okT {
		treats = int(tr)
	}
	if gold > 0 {
		_, _ = tx.ExecContext(r.Context(), `UPDATE characters SET gold = gold + $1 WHERE id = $2`, gold, body.CharacterID)
	}
	if treats > 0 {
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_pet_materials (character_id, pet_xp_treats) VALUES ($1,$2) ON CONFLICT (character_id) DO UPDATE SET pet_xp_treats = character_pet_materials.pet_xp_treats + EXCLUDED.pet_xp_treats`, body.CharacterID, treats)
	}
	_, _ = tx.ExecContext(r.Context(), `UPDATE mail_messages SET is_read = TRUE, claimed = TRUE WHERE id = $1`, body.MailID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"claimed": true, "mail_id": body.MailID, "attachments": att})
}

func (s *Service) redeemAdminCreateHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	role := s.getAccountRole(r, ident.AccountID)
	if role != "gm" && role != "game_master" && role != "developer" && role != "admin" {
		writeErr(w, http.StatusForbidden, "gm or developer role required")
		return
	}
	var body struct {
		CampaignName string `json:"campaign_name"`
		Code         string `json:"code"`
		Description  string `json:"description"`
		MaxGlobal    int    `json:"max_global"`
		RewardGold   int    `json:"reward_gold"`
		RewardTreats int    `json:"reward_treats"`
		RewardTitle  string `json:"reward_title"`
		ExpiresHours int    `json:"expires_hours"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || strings.TrimSpace(body.Code) == "" || body.MaxGlobal <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid campaign payload")
		return
	}
	if body.ExpiresHours == 0 {
		body.ExpiresHours = 720
	}
	exp := time.Now().UTC().Add(time.Duration(body.ExpiresHours) * time.Hour)
	hash := HashRedeemCode(body.Code)
	var campID int
	if err := s.DB.QueryRowContext(r.Context(), `
		INSERT INTO redeem_campaigns (campaign_name, code_hash, description, active, max_global, reward_gold, reward_treats, reward_title, created_by, expires_at)
		VALUES ($1,$2,$3,TRUE,$4,$5,$6,$7,$8,$9) RETURNING id
	`, body.CampaignName, hash, body.Description, body.MaxGlobal, body.RewardGold, body.RewardTreats, body.RewardTitle, ident.AccountID, exp).Scan(&campID); err != nil {
		writeErr(w, http.StatusConflict, "redeem code already exists")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `INSERT INTO admin_audit_logs (admin_account_id, admin_role, action, before_state, after_state, result) VALUES ($1,$2,'create_redeem_campaign','{}',$3,'success')`, ident.AccountID, role, `{"campaign_id":`+strconv.Itoa(campID)+`}`)
	writeJSON(w, http.StatusCreated, map[string]any{"campaign_id": campID, "expires_at": exp.Format(time.RFC3339)})
}

func (s *Service) redeemHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		Code        string `json:"code"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 || strings.TrimSpace(body.Code) == "" {
		writeErr(w, http.StatusBadRequest, "invalid code")
		return
	}
	if !s.ownsChar(r, ident.AccountID, body.CharacterID) {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	hash := HashRedeemCode(body.Code)
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var campID, maxG, used, rGold, rTreats int
	var campName, rTitle string
	var active bool
	var exp time.Time
	err = tx.QueryRowContext(r.Context(), `
		SELECT id, campaign_name, active, max_global, used_count, reward_gold, reward_treats, reward_title, expires_at
		FROM redeem_campaigns WHERE code_hash = $1 FOR UPDATE
	`, hash).Scan(&campID, &campName, &active, &maxG, &used, &rGold, &rTreats, &rTitle, &exp)
	if err == sql.ErrNoRows {
		writeErr(w, http.StatusNotFound, "Invalid code")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "temporarily unavailable")
		return
	}
	if !active || time.Now().UTC().After(exp) {
		writeErr(w, http.StatusGone, "Expired code")
		return
	}
	if used >= maxG {
		writeErr(w, http.StatusConflict, "Redemption limit reached")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO redeem_redemptions (campaign_id, account_id, character_id) VALUES ($1,$2,$3)`, campID, ident.AccountID, body.CharacterID); err != nil {
		writeErr(w, http.StatusConflict, "Already redeemed")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `UPDATE redeem_campaigns SET used_count = used_count + 1 WHERE id = $1`, campID)
	att, _ := json.Marshal(map[string]any{"gold": rGold, "treats": rTreats, "title": rTitle})
	var mailID int64
	_ = tx.QueryRowContext(r.Context(), `
		INSERT INTO mail_messages (account_id, character_id, mail_type, subject, body, attachments, reward_source)
		VALUES ($1,$2,'event',$3,$4,$5::jsonb,'redeem_code') RETURNING id
	`, ident.AccountID, body.CharacterID, "Reward Code Redeemed: "+campName, "Your promotional reward has arrived via System Mail.", string(att)).Scan(&mailID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"redeemed": true, "message": "Successfully redeemed! Rewards sent to your Mail Inbox.", "mail_id": mailID})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
