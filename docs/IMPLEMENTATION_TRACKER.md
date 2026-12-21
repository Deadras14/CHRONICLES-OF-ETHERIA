# Chronicles of Etheria — Implementation Tracker

Statuses: WORKING AND TESTED · IMPLEMENTED BUT NOT FULLY TESTED · PARTIALLY IMPLEMENTED · BLOCKED · NOT IMPLEMENTED

Last updated: Stage 13 (quest accept race and responsive map/journal). Only facts observed in this session are recorded.

## Stage 13 — quest acceptance and map/journal layout
- Quest accept/claim actions now survive an overlapping initial server-state refresh and report backend rejection details in the existing quest feedback HUD. Added the missing server definition for the playable Catacombs quest and aligned the final story quest prerequisite.
- World map toolbar and quest journal categories now scroll within their panels; the map/sidebar switch to a compact vertical layout on narrow viewports. The map scales to the available viewport and world markers use safe inner bounds so their icons remain visible.
- Validation: Godot 4.8 editor scan and a headless project launch completed without script errors; `git diff --check` clean. Quest action not exercised against a live authenticated session.

## Stage 12 — preserve server loadout through world entry
- Character selection and creation now merge the `enter_world` response (account role, inventory, equipment, wings, pets, stats, and location) into the selected character before loading MainScene. This fixes the old flow that discarded the server GM loadout response and passed the stale character-list dictionary into the scene.
- MainScene applies the merged equipment and cosmetic data on spawn and refreshes inventory state from the server. Wings now use `PlayerController.get_presentation()` and report an asset/attachment failure in the Godot log.
- Removed the unused `_selected_equip_slot` declaration from InventoryPanel.
- Validation: Godot 4.8 headless editor scan completed with no parse errors. No live authenticated GM session was available in this stage.

## Stage 11 — pet and mount actions
- Mount collection loads through authenticated `GET /api/mounts`; acquisition, active selection, and summon validation use the existing authenticated mount endpoints. The client only changes active/summoned state after a successful server response.
- Pet panel loads authenticated `/api/expansion/pets` state and wires hatch, activate, and dismiss actions to existing server handlers. The active pet returned by the server is reflected in the world companion.
- Validation: Godot 4.8 headless editor scan completed with no parse errors; `git diff --check` clean.
- Limits: pet rename/training and combat drop attribution are not wired. Mount acquisition still trusts the supplied non-legendary acquisition source; legendary server grant checks remain in place. No live authenticated pet/mount session was run in this stage.

## Baseline evidence (Stage 1)
- `go vet ./...` clean; `go test -count=1 ./...`: all 15 packages with tests pass (after boutique test fix).
- Godot 4.8 headless script scan: `LOADED_GDSCRIPT_COUNT=149`, no parse errors/warnings.
- PostgreSQL `chronicles_etheria`: 87 tables. Row counts: accounts 56, active characters 33, character_inventory 15, character_equipment 24, character_quests 9, character_skill_trees 7, guilds 1, marketplace_listings 0, dungeon_instances 0.
- Active entry: `project.godot` main scene = `scenes/ui/login/login_screen.tscn`; gameplay runs in `scenes/main/main.tscn` + `scripts/main.gd`, HUD = `scripts/ui/world_hud.gd` (built in code).

## CRITICAL FINDING — client state is not persisted to PostgreSQL
`grep` of `scripts/` finds **zero** calls from Godot to `/api/inventory`, `/api/progression/*`, `/api/expansion/*`, `/api/social`, `/api/professions`, `/api/marketplace`, `/api/mounts`, `/api/dungeon`, `/api/raid`, `/api/boutique`, `/api/competitive`.
Godot only uses `AuthGateway` for: auth, character CRUD, enter-world, location save, travel, server list.
Consequences: equip/unequip, XP/level, quests, skill ranks, gold, pets/mounts, guild, trades, marketplace and crafting are held in client memory (`AuthGateway.selected_character` dictionary) and are **not** saved or server-validated. Backend endpoints exist and have Go tests, but are unused by the game. GM provisioning is the exception (server-side on enter-world).

## System table
| System | Existing implementation | Missing | Backend | Database | UI | Test status | Status |
|---|---|---|---|---|---|---|---|
| Auth / sessions | auth_gateway.gd, backend/auth | — | yes | yes | yes | Go tests pass; live login not run this stage | IMPLEMENTED BUT NOT FULLY TESTED |
| Character create/select/delete | character_*_screen.gd, backend/characters | — | yes | yes | yes | Go tests pass | IMPLEMENTED BUT NOT FULLY TESTED |
| Class/model identity | character_model_registry.gd | — | n/a | class_id | yes | 5-class Godot test passed (prior session) | WORKING AND TESTED |
| GM provisioning (Lv100, gear, skills) | gm_loadout.go | live reconnect test | yes | yes | n/a | Go tests; DB live check of equipment | IMPLEMENTED BUT NOT FULLY TESTED |
| Inventory/equipment | inventory_manager.gd | client→server sync; normal-player starter kit is client-only | endpoints exist, unused | rows exist only for GM | yes | local Godot tests | PARTIALLY IMPLEMENTED |
| Level/XP/quests | quest_manager.gd, progression/* | server-authoritative combat/kill validation; share quest kill credit | endpoints used | tables exist | yes | DB integration test for online party XP/gold; Go suite | PARTIALLY IMPLEMENTED |
| Skills (100 defined, 20/class) | skill_tree_catalog.gd | client→server rank save; many skills reuse generic kinds/VFX | skill_tree.go unused | character_skill_trees | yes | Godot test (prior session) | PARTIALLY IMPLEMENTED |
| Combat / monsters | skill_controller.gd, dungeon_monster.gd, world_monster_spawner.gd | server-authoritative damage/XP/loot (damage computed in client) | security validate_combat unused | character_monster_kills | yes | Godot test (prior session) | PARTIALLY IMPLEMENTED |
| Dungeons (instances) | dungeon_instance_manager.gd | server instance isolation in play; 0 rows ever created | dungeon/* | tables exist | yes | Go tests only | PARTIALLY IMPLEMENTED |
| Raid / world boss | raid_instance_manager.gd, vorath_dragon_boss.gd | live multiplayer test | raid/* | tables exist | yes | Go tests only | IMPLEMENTED BUT NOT FULLY TESTED |
| Party / guild / friends / chat | social_manager.gd, social/* | live multi-client validation, guild role/admin tools | yes | guild tables | yes | Godot parse, phase 1/2; Go tests; no authenticated live session | PARTIALLY IMPLEMENTED |
| Marketplace / trade / crafting / gathering | marketplace/*, professions/* | direct player trade; validate live transaction persistence | yes | tables exist | yes | Godot parse/combat smoke; Go tests; no live backend session | PARTIALLY IMPLEMENTED |
| Pets / mounts / cosmetics | pet_*, mount_*, boutique/* | client wiring for non-GM | yes | yes | yes | boutique Go test fixed & passing | PARTIALLY IMPLEMENTED |
| PvP / competitive | competitive/*, competitive_panel.gd | not fully testable (needs 2+ clients) | yes | tables exist | yes | Go tests only | PARTIALLY IMPLEMENTED |
| Payments | boutique/providers.go (sandbox) | real provider not configured | sandbox only | yes | yes | webhook signature/replay test passes | BLOCKED (no real provider configured) |
| Anti-cheat | security/*, liveops/* | enforcement not called by game | yes | yes | admin panel | Go tests only | PARTIALLY IMPLEMENTED |
| Multiplayer server | server_application.gd, networking/* | multi-client test | n/a | server_active_sessions | yes | not run | IMPLEMENTED BUT NOT FULLY TESTED |
| Worlds 2–10 | only Asteria + frontier maps implemented | all other regions | n/a | n/a | locked in map | n/a | NOT IMPLEMENTED |
| Job 3/4 | locked by design | content | n/a | n/a | locked | n/a | NOT IMPLEMENTED (intentional) |

## Duplicate / unused items found
- Two auth scenes: `scenes/auth/auth_screen.tscn` and `scenes/ui/auth/auth_screen.tscn` (both reference `scripts/ui/auth/auth_screen.gd`); `main.gd` still has a legacy `show_auth_screen()` path while project main scene is the login screen.
- Legacy `scenes/ui/player_hud.tscn` is kept hidden (`visible=false`) while `WorldHud` is the active HUD.
- `scenes/world/player_test_arena.tscn`, `scenes/class_trial_arena/` are test arenas.

## Stage log
### Stage 1 — Audit and baseline
- Files modified: `backend/internal/boutique/boutique_test.go` (test used fixed webhook event id `ev_1` that persists in the live DB, so the second run credited no gems; now uses a per-order event id and cleans up). Removed one stale `ev_1` row from `payment_webhook_events`.
- Errors/warnings: none in GDScript scan; one Go test failure (fixed, verified twice).
- Next (Stage 2, needs approval): add a Godot `BackendApi` layer and wire inventory equip/unequip/use, XP/quest completion, skill rank save and gold to the existing authenticated endpoints; provision normal-player starter kit server-side on character creation; save on logout/map transition.

### Stage 2 — Authenticated character persistence
- Added the shared authenticated JSON request method to `AuthGateway` and connected inventory equip/unequip/use, skill rank/reset, quest accept/progress/claim, and enhancement requests to backend endpoints.
- Normal-player starter inventory is granted transactionally at character creation and idempotently ensured on world entry. Existing GM provisioning remains role-verified and idempotent.
- Quest claim XP/gold and enhancement gold/material rolls are applied by the backend. Logout waits for the location save request before revoking the session; map transitions continue to save location.
- Expanded the database-backed fresh-player/GM flow test: provisions a new player's kit, equips the starter sword, logs out, reconnects with a new session and verifies the sword; logs out and reconnects the GM and verifies the 12-slot loadout.
- Validation: `go test ./...` and `go vet ./...` pass; the targeted fresh-player/GM reconnect integration test passes against the local PostgreSQL database; Godot 4.8 headless project startup completes without script parse errors (Godot reports two ObjectDB leaks at shutdown).
- Scope note: combat XP/loot and non-quest event/social reward sources remain separate server-authority work; Stage 2 covers quest reward completion and the requested inventory/skill/gold persistence paths.

### Stage 3 — Functional audit
- Updated the legacy phase 0/1 automated checks to match the active login scene, runtime-created `WorldHud`, current camera range, and right-button orbit controls.
- Fixed `WorldHud` identity refresh: it now listens for player identity changes and updates the displayed name, level, class, and class icon.
- Validation: phase 0 (344 checks), phase 1 (333 checks), phase 2 (39 checks), skill hotbar smoke, GM visual loadout smoke, Godot editor scan, `go test -count=1 ./...`, `go vet ./...`, and `git diff --check` pass. Phase 1 still prints ObjectDB/RID leak warnings at headless exit; gameplay assertions pass.
- Remaining gaps confirmed by client call-site audit: only auth, inventory, quest progression, skill tree, and stat allocation use the authenticated game API. Combat XP/loot, social, professions/crafting, marketplace/trading, pets/mounts, dungeons/raids, boutique, and competitive UI are not fully connected to their server endpoints. These features can appear locally functional while not being authoritative or persistent across reconnects. Multi-client live play was not exercised.
- Scope note: headless automated checks validate assets, player movement/camera/HUD, skill activation, server loopback, and GM visuals. They do not validate full login with a real account, the active backend deployment, end-to-end map transitions, or a rendered UI session.

### Stage 4 — Ragnarok-style MMORPG core loop
- Fixed monster selection: the active WorldHud is now discoverable by player input and exposes the selected target through the method the input controller calls.
- Added normal attacks that are available without learning a skill, use class/equipment attack stats, keep attacking a selected live target on a timed cadence, and move toward it until it is in range. Learned skills remain separate and retain their own cooldown/mana behavior.
- Field and dungeon monster deaths now trigger quest kill objectives and authenticated monster reward claims. The backend grants XP, gold, level-up stat/skill points, and class-appropriate material/consumable drops in one transaction; the client refreshes its inventory and progression from the response. Kill claims are nonce-deduplicated.
- Added Godot combat smoke coverage and extended the database-backed reconnect flow to verify boss XP/gold and guaranteed boss loot persistence.
- Validation for this stage: Godot combat smoke, skill hotbar smoke, phase 0/1/2, backend suite, Go vet, and diff checks pass. Full social, party, guild, trade, crafting, pet/mount, PvP, and multi-client runtime wiring remains unimplemented or unverified; the project is not yet a complete Ragnarok-scale MMORPG.

### Stage 5 — Social and profession backend wiring
- SocialManager now loads authenticated friend/party snapshots and sends friend, party, and chat actions to `/api/social`. Server failures are surfaced as social feedback and successful mutations trigger a fresh snapshot.
- ProfessionManager now loads server profession ranks and gathering node availability, sends gather start/complete/cancel and craft actions to `/api/professions`, applies returned profession XP/ranks, and reloads inventory after authoritative gather/craft transactions.
- Validation: Godot 4.8 editor scan, combat and skill smoke scripts, phase 0/1/2 checks, `go test ./...`, and `git diff --check` pass. Phase 1 still reports ObjectDB/RID leaks at test shutdown; assertions pass.
- Limits: social requests/invites are not polled from the server, chat has no durable client polling/subscription path, guild actions are not wired, and remote party combat reward attribution is not authoritative. Marketplace and direct trade remain unwired. Gather/craft API calls were parser-checked but not exercised against a logged-in backend/database session, so cross-client delivery and reconnect persistence need an integration run.

### Stage 6 — Marketplace client wiring
- Connected marketplace browse, seller's active listings, transaction history, item listing, purchase, and cancellation UI flows to the existing authenticated HTTP API. Listing and purchase/cancel results refresh the server-backed inventory; purchases update local gold from the server response, and marketplace refresh reads authoritative gold to include proceeds earned while away from the panel.
- Added seller-character filtering to public listing browse and aligned marketplace free-slot selection with the inventory service's 24-slot capacity.
- Validation: Godot editor scan has no script errors, combat smoke passes, `go test ./...`, `go vet ./...`, and `git diff --check` pass. Marketplace flows were not run against a live account/backend/database session.
- Limits: direct player-to-player trade remains unimplemented. Trade history and seller proceeds depend on backend updates, and the latter refreshes when marketplace UI is opened/refreshed rather than through a live event.

### Stage 7 — Social inbox and chat delivery
- Social snapshots now include pending party invitations and recent chat messages after a server message cursor. SocialManager polls snapshots every two seconds, refreshes friend/party/invite state, and delivers global, same-region local, party, and whisper messages across authenticated sessions. Party invite accept/decline controls are available in the Social panel.
- Authenticated chat sends are stored by the backend and delivered by the same polling path, avoiding local echo duplicates. Friend request rows now carry sender display/online metadata. Server chat reads are scoped to global, same-region local, the character's current party, or whispers involving the character.
- Validation: Godot editor scan, phase 1 (333 checks), phase 2 (39 checks), skill smoke, `go test ./...`, `go vet ./...`, and `git diff --check` pass. Phase 1 reports existing ObjectDB/RID shutdown leaks despite all assertions passing.
- Limits: the new social snapshot/message polling was not exercised with two authenticated accounts against a live backend/database. Guild chat is still rejected by the backend and guild UI/actions are not connected. Party combat reward distribution remains client-side.

### Stage 8 — Guild creation, roster and chat
- Social snapshots now return a character's guild identity, role, and roster. The Social panel has a Guild tab that can create a guild through the authenticated competitive API and displays server-provided member presence/roles.
- Guild chat now validates membership server-side, stores messages under the guild channel, and delivers only to characters in that guild. Added migration 0037 to allow the `guild` chat channel.
- Validation: Godot editor scan, `go test ./...`, `go vet ./...`, and `git diff --check` pass.
- Limits: guild invitations, joining/leaving, role management, and multi-account live chat verification are still missing. Party reward distribution is still client-side; only the single killer receives the server-authoritative monster claim today.

### Stage 9 — Guild invitations and membership lifecycle
- Added persistent, expiring guild invitations with leader/officer send permission, accept/decline, membership leave, and leadership transfer. Guild invitation inbox rows now appear in the Social panel; leaders can transfer leadership before leaving a populated guild. Leaving as the sole leader disbands the guild.
- Added migration 0038 for guild invitations. Validation: Godot editor scan has no script errors, `go test ./...`, `go vet ./...`, and `git diff --check` pass.
- Limits: invitation/membership transactions were not exercised against a live database or multiple accounts. Officer promotion/removal and guild search are not implemented. Server-authoritative party rewards remain outstanding.

### Stage 10 — Server party XP and gold sharing
- Monster reward claims now lock the party during reward distribution and split XP/gold transactionally across the killer and party members with an active server session on the same game server and in the same character region. The killer receives integer remainders and item drops. Level-up stat/skill points are applied separately for each recipient.
- Quest-state snapshots now include unspent stat points, and QuestManager polls authoritative progression every five seconds so party members see remote XP/gold/level rewards without making a second claim.
- Added unit coverage for reward conservation and a database-backed HTTP integration test covering two eligible members plus an active party member in another region who is excluded.
- Validation: `go test -count=1 ./...`, `go vet ./...`, Godot editor scan, combat smoke, and `git diff --check` pass. The party reward integration test ran against local PostgreSQL as part of the backend suite.
- Limits: the server still trusts the client-originated monster kill claim and does not validate damage contributions. Eligibility uses same region/server rather than spatial proximity because live monster/player coordinates are not server-authoritative. Item loot and quest kill credit remain with the claiming client.
