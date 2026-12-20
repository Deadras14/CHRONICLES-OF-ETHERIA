# Chronicles of Etheria — Phase 12: Social System, Party Formation, Friends & Chat

**Developer:** Ralph Emerson Almarez | **Engine:** Godot 4.8 | **Backend:** Go + PostgreSQL

## 1. Social Architecture
- **Identity:** Derived from authenticated `accounts` + `characters` (`character_id`, `name`, `class_id`, `level`, `current_region`, `online`). Account emails/tokens are never exposed.
- **Friends Lifecycle (`friend_requests`, `friendships`, `player_blocks`):** `pending -> accepted | declined | cancelled`, bidirectional friendship rows, duplicate/self/block guards.
- **Party Lifecycle (`parties`, `party_members`, `party_invitations`):** Max size `5`, DB-enforced single party membership (`UNIQUE (character_id)`), `60s` invite expiration, leader kick/transfer/disband, automatic leader transfer on disconnect.
- **Chat Channels (`chat_messages`):** `local` (`<= 25m`), `global`, `party` (members only), `whisper` (target only), `system`. Enforces `240` char limit, HTML/control-char sanitization, `5 msgs / 5s` rate limit, and `msg_id` deduplication.

## 2. Database & Backend Endpoints
- Migration: `database/migrations/0009_social_friends_party_chat.{up,down}.sql`
- Endpoints (`/api/social`):
  - `GET /api/social?character_id=...`
  - `POST /api/social?action=friend_request|friend_accept|friend_decline|friend_cancel|friend_remove|block_player`
  - `POST /api/social?action=party_create|party_invite|party_accept|party_decline|party_kick|party_leave|party_transfer_leader|party_disband`
  - `POST /api/social?action=chat_send`

## 3. Multiplayer & Dungeon Integration
- `NetworkManager` RPCs: `broadcast_chat_message` (`_rpc_server_chat_message` / `_rpc_client_chat_message`) and `broadcast_party_dungeon_entry`.
- `MainScene.enter_dungeon()` admits party members into the private `DungeonInstanceManager` instance while excluding non-party players.
