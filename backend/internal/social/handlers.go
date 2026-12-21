package social

import (
	"context"
	"crypto/rand"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"strconv"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB      *sql.DB
	Limiter *RateLimiter
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db, Limiter: NewRateLimiter()}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/social", s.routeHandler)
}

func (s *Service) routeHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	if r.Method == http.MethodGet {
		charID, err := strconv.Atoi(r.URL.Query().Get("character_id"))
		if err != nil || charID <= 0 {
			writeJSONError(w, http.StatusBadRequest, "invalid character_id")
			return
		}
		s.getSocialSnapshot(w, r, ident.AccountID, charID)
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID       int    `json:"character_id"`
		TargetCharacterID int    `json:"target_character_id"`
		TargetName        string `json:"target_name"`
		RequestID         int64  `json:"request_id"`
		InviteID          string `json:"invite_id"`
		Channel           string `json:"channel"`
		Content           string `json:"content"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON payload")
		return
	}
	if body.CharacterID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "character_id is required")
		return
	}
	if err := s.verifyOwner(r.Context(), ident.AccountID, body.CharacterID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character ownership verification failed")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	switch action {
	case "friend_request":
		s.sendFriendRequest(w, r, body.CharacterID, body.TargetName)
	case "friend_accept":
		s.respondFriendRequest(w, r, body.CharacterID, body.RequestID, "accepted")
	case "friend_decline":
		s.respondFriendRequest(w, r, body.CharacterID, body.RequestID, "declined")
	case "friend_cancel":
		s.cancelFriendRequest(w, r, body.CharacterID, body.RequestID)
	case "friend_remove":
		s.removeFriend(w, r, body.CharacterID, body.TargetCharacterID)
	case "block_player":
		s.blockPlayer(w, r, body.CharacterID, body.TargetCharacterID)
	case "party_create":
		s.createParty(w, r, body.CharacterID)
	case "party_invite":
		s.inviteToParty(w, r, body.CharacterID, body.TargetCharacterID)
	case "party_accept":
		s.acceptPartyInvite(w, r, body.CharacterID, body.InviteID)
	case "party_decline":
		s.declinePartyInvite(w, r, body.CharacterID, body.InviteID)
	case "party_kick":
		s.kickPartyMember(w, r, body.CharacterID, body.TargetCharacterID)
	case "party_leave":
		s.leaveParty(w, r, body.CharacterID)
	case "party_transfer_leader":
		s.transferLeader(w, r, body.CharacterID, body.TargetCharacterID)
	case "party_disband":
		s.disbandParty(w, r, body.CharacterID)
	case "chat_send":
		s.sendChat(w, r, body.CharacterID, body.Channel, body.TargetName, body.Content)
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown social action")
	}
}

func (s *Service) getSocialSnapshot(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	if err := s.verifyOwner(r.Context(), accountID, charID); err != nil {
		writeJSONError(w, http.StatusForbidden, "character not found")
		return
	}

	friends := []map[string]any{}
	frows, err := s.DB.QueryContext(r.Context(), `
		SELECT c.id, c.name, c.class_id, c.level, c.current_region,
		       (c.last_played_at IS NOT NULL AND c.last_played_at > NOW() - INTERVAL '5 minutes') AS online
		FROM friendships f
		JOIN characters c ON c.id = f.friend_character_id
		WHERE f.character_id = $1
		ORDER BY online DESC, c.name ASC
	`, charID)
	if err == nil {
		defer frows.Close()
		for frows.Next() {
			var id, lv int
			var name, cls, reg string
			var online bool
			if err := frows.Scan(&id, &name, &cls, &lv, &reg, &online); err == nil {
				friends = append(friends, map[string]any{
					"character_id": id, "name": name, "class_id": cls,
					"level": lv, "region": reg, "online": online,
				})
			}
		}
	}

	var partyID string
	var leaderID int
	_ = s.DB.QueryRowContext(r.Context(), `
		SELECT p.party_id, p.leader_character_id
		FROM party_members pm
		JOIN parties p ON p.party_id = pm.party_id
		WHERE pm.character_id = $1 AND p.disbanded_at IS NULL
	`, charID).Scan(&partyID, &leaderID)

	partyMembers := []map[string]any{}
	if partyID != "" {
		prows, err := s.DB.QueryContext(r.Context(), `
			SELECT c.id, c.name, c.class_id, c.level, c.current_region
			FROM party_members pm
			JOIN characters c ON c.id = pm.character_id
			WHERE pm.party_id = $1
			ORDER BY pm.joined_at ASC
		`, partyID)
		if err == nil {
			defer prows.Close()
			for prows.Next() {
				var id, lv int
				var name, cls, reg string
				if err := prows.Scan(&id, &name, &cls, &lv, &reg); err == nil {
					partyMembers = append(partyMembers, map[string]any{
						"character_id": id, "name": name, "class_id": cls,
						"level": lv, "region": reg, "is_leader": id == leaderID,
					})
				}
			}
		}
	}

	guildID := 0
	guildChannel := ""
	guildName := ""
	guildEmblem := ""
	guildRole := ""
	_ = s.DB.QueryRowContext(r.Context(), `
		SELECT g.id, g.name, g.emblem, gm.role
		FROM guild_members gm JOIN guilds g ON g.id = gm.guild_id
		WHERE gm.character_id = $1
	`, charID).Scan(&guildID, &guildName, &guildEmblem, &guildRole)
	if guildID > 0 {
		guildChannel = "guild_" + strconv.Itoa(guildID)
	}
	guildMembers := []map[string]any{}
	if guildID > 0 {
		grows, err := s.DB.QueryContext(r.Context(), `
			SELECT c.id, c.name, c.class_id, c.level, c.current_region, gm.role,
			       (c.last_played_at IS NOT NULL AND c.last_played_at > NOW() - INTERVAL '5 minutes')
			FROM guild_members gm JOIN characters c ON c.id = gm.character_id
			WHERE gm.guild_id = $1 ORDER BY gm.joined_at ASC
		`, guildID)
		if err == nil {
			defer grows.Close()
			for grows.Next() {
				var id, level int
				var name, classID, region, role string
				var online bool
				if err := grows.Scan(&id, &name, &classID, &level, &region, &role, &online); err == nil {
					guildMembers = append(guildMembers, map[string]any{
						"character_id": id, "name": name, "class_id": classID,
						"level": level, "region": region, "role": role, "online": online,
					})
				}
			}
		}
	}

	partyInvites := []map[string]any{}
	irows, err := s.DB.QueryContext(r.Context(), `
		SELECT pi.invite_id, pi.party_id, pi.inviter_character_id, c.name,
		       EXTRACT(EPOCH FROM pi.expires_at)::bigint,
	       (c.last_played_at IS NOT NULL AND c.last_played_at > NOW() - INTERVAL '5 minutes')
		FROM party_invitations pi
		JOIN characters c ON c.id = pi.inviter_character_id
		WHERE pi.target_character_id = $1 AND pi.status = 'pending' AND pi.expires_at > NOW()
		ORDER BY pi.created_at ASC
	`, charID)
	if err == nil {
		defer irows.Close()
		for irows.Next() {
			var inviteID, pid, inviterName string
			var inviterID int
			var expiresAt int64
			var online bool
			if err := irows.Scan(&inviteID, &pid, &inviterID, &inviterName, &expiresAt, &online); err == nil {
				partyInvites = append(partyInvites, map[string]any{
					"invite_id": inviteID, "party_id": pid, "inviter_id": inviterID,
					"inviter_name": inviterName, "target_id": charID,
					"online": online, "status": "pending", "expires_at": expiresAt,
				})
			}
		}
	}

	guildInvites := []map[string]any{}
	girows, err := s.DB.QueryContext(r.Context(), `
		SELECT gi.id, gi.guild_id, g.name, gi.inviter_character_id, c.name,
		       EXTRACT(EPOCH FROM gi.expires_at)::bigint,
	       (c.last_played_at IS NOT NULL AND c.last_played_at > NOW() - INTERVAL '5 minutes')
		FROM guild_invitations gi
		JOIN guilds g ON g.id = gi.guild_id
		JOIN characters c ON c.id = gi.inviter_character_id
		WHERE gi.target_character_id=$1 AND gi.status='pending' AND gi.expires_at > NOW()
		ORDER BY gi.created_at ASC
	`, charID)
	if err == nil {
		defer girows.Close()
		for girows.Next() {
			var inviteID int64
			var targetGuildID, inviterID int
			var name, inviterName string
			var expiresAt int64
			var online bool
			if err := girows.Scan(&inviteID, &targetGuildID, &name, &inviterID, &inviterName, &expiresAt, &online); err == nil {
				guildInvites = append(guildInvites, map[string]any{
					"invite_id": inviteID, "guild_id": targetGuildID, "guild_name": name,
					"inviter_id": inviterID, "inviter_name": inviterName,
					"target_id": charID, "expires_at": expiresAt, "online": online,
				})
			}
		}
	}

	incomingRequests := []map[string]any{}
	rrows, err := s.DB.QueryContext(r.Context(), `
		SELECT fr.id, fr.sender_character_id, c.name, c.class_id, c.level,
		       (c.last_played_at IS NOT NULL AND c.last_played_at > NOW() - INTERVAL '5 minutes')
		FROM friend_requests fr
		JOIN characters c ON c.id = fr.sender_character_id
		WHERE fr.target_character_id = $1 AND fr.status = 'pending'
		ORDER BY fr.created_at ASC
	`, charID)
	if err == nil {
		defer rrows.Close()
		for rrows.Next() {
			var reqID int64
			var id, lv int
			var name, cls string
			var online bool
			if err := rrows.Scan(&reqID, &id, &name, &cls, &lv, &online); err == nil {
				incomingRequests = append(incomingRequests, map[string]any{
					"id": reqID, "sender_id": id, "target_id": charID,
					"name": name, "class_id": cls, "level": lv, "online": online, "status": "pending",
				})
			}
		}
	}

	chatCursor, _ := strconv.ParseInt(r.URL.Query().Get("since_message_id"), 10, 64)
	messages := []map[string]any{}
	chatRows, err := s.DB.QueryContext(r.Context(), `
		SELECT cm.id, cm.channel, COALESCE(cm.sender_character_id, 0), COALESCE(c.name, 'Adventurer'),
		       COALESCE(cm.target_character_id, 0), COALESCE(cm.party_id, ''), cm.content,
		       TO_CHAR(cm.created_at AT TIME ZONE 'UTC', 'HH24:MI')
		FROM chat_messages cm
		LEFT JOIN characters c ON c.id = cm.sender_character_id
		JOIN characters receiver ON receiver.id = $3
		WHERE cm.id > $1 AND (
			cm.channel = 'global' OR
			(cm.channel = 'local' AND c.current_region = receiver.current_region) OR
			(cm.channel = 'party' AND $2 <> '' AND cm.party_id = $2) OR
			(cm.channel = 'guild' AND $4 <> '' AND cm.party_id = $4) OR
			(cm.channel = 'whisper' AND (cm.sender_character_id = $3 OR cm.target_character_id = $3))
		)
		ORDER BY cm.id ASC LIMIT 50
	`, chatCursor, partyID, charID, guildChannel)
	if err == nil {
		defer chatRows.Close()
		for chatRows.Next() {
			var id int64
			var senderID, targetID int
			var channel, senderName, pid, content, timestamp string
			if err := chatRows.Scan(&id, &channel, &senderID, &senderName, &targetID, &pid, &content, &timestamp); err == nil {
				messages = append(messages, map[string]any{
					"message_id": id, "msg_id": "srv_" + strconv.FormatInt(id, 10),
					"channel": channel, "sender_id": senderID, "sender_name": senderName,
					"target_id": targetID, "party_id": pid, "content": content, "timestamp": timestamp,
				})
			}
		}
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"friends":                  friends,
		"party_id":                 partyID,
		"leader_id":                leaderID,
		"party_members":            partyMembers,
		"guild_id":                 guildChannel,
		"guild_name":               guildName,
		"guild_emblem":             guildEmblem,
		"guild_role":               guildRole,
		"guild_members":            guildMembers,
		"incoming_party_invites":   partyInvites,
		"incoming_guild_invites":   guildInvites,
		"incoming_friend_requests": incomingRequests,
		"messages":                 messages,
	})
}

func (s *Service) sendFriendRequest(w http.ResponseWriter, r *http.Request, charID int, targetName string) {
	norm := strings.ToLower(strings.TrimSpace(targetName))
	if norm == "" {
		writeJSONError(w, http.StatusBadRequest, "target_name is required")
		return
	}
	var targetID int
	if err := s.DB.QueryRowContext(r.Context(), `SELECT id FROM characters WHERE normalized_name = $1`, norm).Scan(&targetID); err != nil {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if targetID == charID {
		writeJSONError(w, http.StatusBadRequest, "cannot add yourself as a friend")
		return
	}
	var blocked bool
	_ = s.DB.QueryRowContext(r.Context(), `
		SELECT EXISTS(SELECT 1 FROM player_blocks WHERE blocker_character_id = $1 AND blocked_character_id = $2)
	`, targetID, charID).Scan(&blocked)
	if blocked {
		writeJSONError(w, http.StatusForbidden, "player is not accepting requests")
		return
	}
	var alreadyFriends bool
	_ = s.DB.QueryRowContext(r.Context(), `
		SELECT EXISTS(SELECT 1 FROM friendships WHERE character_id = $1 AND friend_character_id = $2)
	`, charID, targetID).Scan(&alreadyFriends)
	if alreadyFriends {
		writeJSONError(w, http.StatusConflict, "already friends")
		return
	}

	var reqID int64
	err := s.DB.QueryRowContext(r.Context(), `
		INSERT INTO friend_requests (sender_character_id, target_character_id, status)
		VALUES ($1, $2, 'pending') RETURNING id
	`, charID, targetID).Scan(&reqID)
	if err != nil {
		writeJSONError(w, http.StatusConflict, "pending friend request already exists")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "request_id": reqID})
}

func (s *Service) respondFriendRequest(w http.ResponseWriter, r *http.Request, charID int, reqID int64, status string) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var senderID int
	err = tx.QueryRowContext(r.Context(), `
		SELECT sender_character_id FROM friend_requests
		WHERE id = $1 AND target_character_id = $2 AND status = 'pending' FOR UPDATE
	`, reqID, charID).Scan(&senderID)
	if err != nil {
		writeJSONError(w, http.StatusNotFound, "pending request not found")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `UPDATE friend_requests SET status = $1, updated_at = NOW() WHERE id = $2`, status, reqID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "update failed")
		return
	}
	if status == "accepted" {
		_, _ = tx.ExecContext(r.Context(), `
			INSERT INTO friendships (character_id, friend_character_id) VALUES ($1, $2), ($2, $1) ON CONFLICT DO NOTHING
		`, charID, senderID)
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "status": status})
}

func (s *Service) cancelFriendRequest(w http.ResponseWriter, r *http.Request, charID int, reqID int64) {
	res, err := s.DB.ExecContext(r.Context(), `
		UPDATE friend_requests SET status = 'cancelled', updated_at = NOW()
		WHERE id = $1 AND sender_character_id = $2 AND status = 'pending'
	`, reqID, charID)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "cancel failed")
		return
	}
	n, _ := res.RowsAffected()
	if n == 0 {
		writeJSONError(w, http.StatusNotFound, "pending request not found")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) removeFriend(w http.ResponseWriter, r *http.Request, charID, friendID int) {
	_, _ = s.DB.ExecContext(r.Context(), `
		DELETE FROM friendships WHERE (character_id = $1 AND friend_character_id = $2) OR (character_id = $2 AND friend_character_id = $1)
	`, charID, friendID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) blockPlayer(w http.ResponseWriter, r *http.Request, charID, targetID int) {
	if charID == targetID || targetID <= 0 {
		writeJSONError(w, http.StatusBadRequest, "invalid target")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `
		INSERT INTO player_blocks (blocker_character_id, blocked_character_id) VALUES ($1, $2) ON CONFLICT DO NOTHING
	`, charID, targetID)
	_, _ = s.DB.ExecContext(r.Context(), `
		DELETE FROM friendships WHERE (character_id = $1 AND friend_character_id = $2) OR (character_id = $2 AND friend_character_id = $1)
	`, charID, targetID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) createParty(w http.ResponseWriter, r *http.Request, charID int) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var exists bool
	_ = tx.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM party_members WHERE character_id = $1)`, charID).Scan(&exists)
	if exists {
		writeJSONError(w, http.StatusConflict, "already in a party")
		return
	}
	pid := "pty_" + newID()
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO parties (party_id, leader_character_id, max_size) VALUES ($1, $2, $3)`, pid, charID, MaxPartySize); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to create party")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO party_members (party_id, character_id) VALUES ($1, $2)`, pid, charID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to join party")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "party_id": pid, "leader_id": charID})
}

func (s *Service) inviteToParty(w http.ResponseWriter, r *http.Request, charID, targetID int) {
	if !s.Limiter.Allow("inv:"+strconv.Itoa(charID), InviteMaxInWin, time.Duration(InviteWindowSec)*time.Second) {
		writeJSONError(w, http.StatusTooManyRequests, "invitation rate limit exceeded")
		return
	}
	var partyID string
	var leaderID, maxSize int
	if err := s.DB.QueryRowContext(r.Context(), `
		SELECT p.party_id, p.leader_character_id, p.max_size
		FROM party_members pm JOIN parties p ON p.party_id = pm.party_id
		WHERE pm.character_id = $1 AND p.disbanded_at IS NULL
	`, charID).Scan(&partyID, &leaderID, &maxSize); err != nil || leaderID != charID {
		writeJSONError(w, http.StatusForbidden, "only party leader can invite")
		return
	}
	var count int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM party_members WHERE party_id = $1`, partyID).Scan(&count)
	if count >= maxSize {
		writeJSONError(w, http.StatusBadRequest, "party is full")
		return
	}
	invID := "pinv_" + newID()
	if _, err := s.DB.ExecContext(r.Context(), `
		INSERT INTO party_invitations (invite_id, party_id, inviter_character_id, target_character_id, status, expires_at)
		VALUES ($1, $2, $3, $4, 'pending', NOW() + ($5 || ' seconds')::interval)
	`, invID, partyID, charID, targetID, strconv.Itoa(InviteExpireSec)); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "invite failed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "invite_id": invID})
}

func (s *Service) acceptPartyInvite(w http.ResponseWriter, r *http.Request, charID int, inviteID string) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var partyID string
	var exp time.Time
	err = tx.QueryRowContext(r.Context(), `
		SELECT party_id, expires_at FROM party_invitations
		WHERE invite_id = $1 AND target_character_id = $2 AND status = 'pending' FOR UPDATE
	`, inviteID, charID).Scan(&partyID, &exp)
	if err != nil || time.Now().After(exp) {
		writeJSONError(w, http.StatusBadRequest, "invitation expired or invalid")
		return
	}
	if _, err := tx.ExecContext(r.Context(), `INSERT INTO party_members (party_id, character_id) VALUES ($1, $2)`, partyID, charID); err != nil {
		writeJSONError(w, http.StatusConflict, "already in a party")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `UPDATE party_invitations SET status = 'accepted' WHERE invite_id = $1`, inviteID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "party_id": partyID})
}

func (s *Service) declinePartyInvite(w http.ResponseWriter, r *http.Request, charID int, inviteID string) {
	_, _ = s.DB.ExecContext(r.Context(), `UPDATE party_invitations SET status = 'declined' WHERE invite_id = $1 AND target_character_id = $2`, inviteID, charID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) kickPartyMember(w http.ResponseWriter, r *http.Request, leaderID, targetID int) {
	var partyID string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT party_id FROM parties WHERE leader_character_id = $1 AND disbanded_at IS NULL`, leaderID).Scan(&partyID); err != nil {
		writeJSONError(w, http.StatusForbidden, "not party leader")
		return
	}
	if targetID == leaderID {
		writeJSONError(w, http.StatusBadRequest, "use leave or disband")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `DELETE FROM party_members WHERE party_id = $1 AND character_id = $2`, partyID, targetID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) leaveParty(w http.ResponseWriter, r *http.Request, charID int) {
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()
	var partyID string
	var leaderID int
	if err := tx.QueryRowContext(r.Context(), `
		SELECT p.party_id, p.leader_character_id FROM party_members pm JOIN parties p ON p.party_id = pm.party_id
		WHERE pm.character_id = $1 AND p.disbanded_at IS NULL FOR UPDATE
	`, charID).Scan(&partyID, &leaderID); err != nil {
		writeJSONError(w, http.StatusBadRequest, "not in a party")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `DELETE FROM party_members WHERE party_id = $1 AND character_id = $2`, partyID, charID)
	if leaderID == charID {
		var nextLeader int
		if err := tx.QueryRowContext(r.Context(), `SELECT character_id FROM party_members WHERE party_id = $1 ORDER BY joined_at ASC LIMIT 1`, partyID).Scan(&nextLeader); err == nil {
			_, _ = tx.ExecContext(r.Context(), `UPDATE parties SET leader_character_id = $1 WHERE party_id = $2`, nextLeader, partyID)
		} else {
			_, _ = tx.ExecContext(r.Context(), `UPDATE parties SET disbanded_at = NOW() WHERE party_id = $1`, partyID)
		}
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) transferLeader(w http.ResponseWriter, r *http.Request, leaderID, newLeaderID int) {
	var partyID string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT party_id FROM parties WHERE leader_character_id = $1 AND disbanded_at IS NULL`, leaderID).Scan(&partyID); err != nil {
		writeJSONError(w, http.StatusForbidden, "not party leader")
		return
	}
	var isMem bool
	_ = s.DB.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM party_members WHERE party_id = $1 AND character_id = $2)`, partyID, newLeaderID).Scan(&isMem)
	if !isMem {
		writeJSONError(w, http.StatusBadRequest, "target not in party")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `UPDATE parties SET leader_character_id = $1 WHERE party_id = $2`, newLeaderID, partyID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) disbandParty(w http.ResponseWriter, r *http.Request, leaderID int) {
	var partyID string
	if err := s.DB.QueryRowContext(r.Context(), `SELECT party_id FROM parties WHERE leader_character_id = $1 AND disbanded_at IS NULL`, leaderID).Scan(&partyID); err != nil {
		writeJSONError(w, http.StatusForbidden, "not party leader")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(), `DELETE FROM party_members WHERE party_id = $1`, partyID)
	_, _ = s.DB.ExecContext(r.Context(), `UPDATE parties SET disbanded_at = NOW() WHERE party_id = $1`, partyID)
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) sendChat(w http.ResponseWriter, r *http.Request, charID int, channel, targetName, raw string) {
	ch := strings.ToLower(strings.TrimSpace(channel))
	if !ValidChannels[ch] || ch == "system" {
		writeJSONError(w, http.StatusBadRequest, "invalid chat channel")
		return
	}
	if !s.Limiter.Allow("chat:"+strconv.Itoa(charID), ChatMaxInWindow, time.Duration(ChatWindowSec)*time.Second) {
		writeJSONError(w, http.StatusTooManyRequests, "chat rate limit exceeded")
		return
	}
	content, ok := SanitizeChatMessage(raw)
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "invalid or empty message")
		return
	}

	var partyID sql.NullString
	if ch == "party" {
		var p string
		if err := s.DB.QueryRowContext(r.Context(), `
			SELECT pm.party_id FROM party_members pm JOIN parties pt ON pt.party_id = pm.party_id
			WHERE pm.character_id = $1 AND pt.disbanded_at IS NULL
		`, charID).Scan(&p); err != nil {
			writeJSONError(w, http.StatusForbidden, "must be in a party to use party chat")
			return
		}
		partyID = sql.NullString{String: p, Valid: true}
	}
	if ch == "guild" {
		var guildID int
		if err := s.DB.QueryRowContext(r.Context(), `
			SELECT gm.guild_id FROM guild_members gm
			JOIN guilds g ON g.id = gm.guild_id
			WHERE gm.character_id = $1
		`, charID).Scan(&guildID); err != nil {
			writeJSONError(w, http.StatusForbidden, "must be in a guild to use guild chat")
			return
		}
		partyID = sql.NullString{String: "guild_" + strconv.Itoa(guildID), Valid: true}
	}

	var targetID sql.NullInt64
	if ch == "whisper" {
		var tid int
		if err := s.DB.QueryRowContext(r.Context(), `SELECT id FROM characters WHERE normalized_name = $1`, strings.ToLower(strings.TrimSpace(targetName))).Scan(&tid); err != nil {
			writeJSONError(w, http.StatusNotFound, "whisper target not found")
			return
		}
		targetID = sql.NullInt64{Int64: int64(tid), Valid: true}
	}

	var msgID int64
	if err := s.DB.QueryRowContext(r.Context(), `
		INSERT INTO chat_messages (channel, sender_character_id, target_character_id, party_id, content)
		VALUES ($1, $2, $3, $4, $5) RETURNING id
	`, ch, charID, targetID, partyID, content).Scan(&msgID); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "failed to store message")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "message_id": msgID, "content": content})
}

func (s *Service) verifyOwner(ctx context.Context, accountID, charID int) error {
	var ok bool
	err := s.DB.QueryRowContext(ctx, `SELECT EXISTS(SELECT 1 FROM characters WHERE id = $1 AND account_id = $2)`, charID, accountID).Scan(&ok)
	if err != nil || !ok {
		return sql.ErrNoRows
	}
	return nil
}

func newID() string {
	b := make([]byte, 8)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
