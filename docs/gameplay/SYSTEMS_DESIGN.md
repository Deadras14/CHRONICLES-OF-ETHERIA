# CHRONICLES OF ETHERIA — MMORPG Systems Design Plan

- **Status:** Design baseline for the 22 systems below; none of these backend/world-server systems are implemented. Phase 1 (Player Foundation) is implemented separately and covers only the single-player controller, camera, HUD, input, and KayKit presentation.
- **Style:** Original 3D fantasy MMORPG inspired by Ragnarok Online; KayKit Adventurers low-poly art
- **Authority:** Server-authoritative; client sends intents only

## 1. Design Pillars

1. **Shared persistent world:** players meet, trade, party, form guilds, and compete in a living world.
2. **Readable stylized combat:** third-person camera, clear animations, chunky KayKit silhouettes.
3. **Class identity:** six classes with distinct roles, job progression, and skill trees.
4. **Server trust:** every reward, item, and permission is decided on the server.
5. **Modular delivery:** each system ships in an approved phase with tests and documentation.

## 2. Class Roster and Initial Asset Mapping

| Class | Role | Primary stats | KayKit body (initial) | Weapon focus | Notes |
|---|---|---|---|---|---|
| Swordsman | Melee front-line | Might, Vitality | `Knight.glb` | 1H/2H sword, axe, shield | Tanky melee, taunt/guard skills |
| Mage | Magic damage | Intellect, Dexterity | `Mage.glb` | Staff, wand, spellbooks | Elemental spells, MP management |
| Archer | Ranged physical | Dexterity, Agility | `Rogue.glb` / `Rogue_Hooded.glb` | Crossbows, arrows, quiver | Kiting, ranged skills |
| Acolyte | Support/healer | Intellect, Vitality | `Mage.glb` (variant tint/accessories) | Staff, wand, spellbook | Heals, buffs; **asset gap** until a dedicated model exists |
| Thief | Melee burst/evasion | Agility, Fortune | `Rogue_Hooded.glb` | Daggers, 1H swords | Stealth-adjacent mobility, crits |
| Merchant | Hybrid/utility | Vitality, Might, Fortune | `Barbarian.glb` | Axes, 1H swords, shields | Trading/crafting utility, durable fighter |

The KayKit pack has 5 character bodies for 6 classes. Acolyte will reuse the Mage body with a distinct material tint/accessory set initially; a dedicated asset is a content pipeline task, not a blocker for backend work.

### Attributes (original names)

| Attribute | Effect |
|---|---|
| Might | Physical attack, carry capacity |
| Agility | Attack speed, evasion, movement precision |
| Vitality | Max HP, physical defense |
| Intellect | Max MP, magic attack, magic defense |
| Dexterity | Accuracy, cast speed, ranged damage |
| Fortune | Critical chance, loot bonus (bounded), enhancement luck is **not** client-visible |

Derived stats (max HP/MP, attack, defense, crit, hit, evasion) are computed server-side from base stats, level, equipment, and buffs.

## 3. Progression Baseline

| Progression | Baseline |
|---|---|
| Base level | 1–99, EXP curve per level, persisted |
| Job level | 1–50 per class, job EXP from combat/quests |
| Skill points | Earned per job level; allocated via validated skill actions |
| Stat points | Earned per base level; allocated server-side and persisted |
| Level-up | Server computes and broadcasts `LEVEL_UP`; HP/MP restore rules defined per class |
| Respec | Optional paid item/quest; server-controlled; audited |

Exact curves, skill values, and formulas live in versioned data (resources + DB seeds), not in client code. Formula changes are server-only and documented.

## 4. The 22 MMORPG Systems

Each system lists its authority, data, dependencies, target phase, and core rules.

### 1. Account registration and authentication

- **Authority:** Go backend.
- **Data:** `accounts`, `account_sessions`, `login_attempts`/audit.
- **Phase:** 2.
- **Rules:** email/password registration, Argon2id hashing, login, refresh rotation, logout, rate limits, generic auth errors, no plaintext secrets. Password reset and email verification follow after Phase 2.

### 2. Character creation and selection

- **Authority:** Backend (creation/list/ownership); world server (in-world selection/spawn).
- **Data:** `characters`, `character_stats`, class reference data.
- **Phase:** 2 (API), 3 (in-world selection/spawn).
- **Rules:** 3–16 char unique name, valid class, appearance whitelist, slot limit, server-assigned starting stats/items/map. Deletion is soft-delete with confirmation/cooldown. Selection issues a one-time game ticket.

### 3. Character classes

- **Authority:** Server data; client only displays.
- **Data:** `classes`, `skill_templates`, `character_skills`.
- **Phase:** 2 (data/API), 4+ (skills/combat).
- **Rules:** Six classes as above. Class change is not available initially. Class restrictions are validated on skills, equipment, and quests.

### 4. EXP and leveling

- **Authority:** World server computes; backend commits transactionally.
- **Data:** `characters.exp/level`, `progress` internal API.
- **Phase:** 4.
- **Rules:** EXP only from server-validated kills, quests, and boss rewards. Anti-farm rules (diminishing returns, level-gap penalties, per-monster once-per-respawn credit) are server-side. Level-ups are atomic and idempotent.

### 5. Job progression

- **Authority:** World server computes; backend commits.
- **Data:** `characters.job_level/job_exp`, `character_skills`.
- **Phase:** 4 (job EXP), 4–5 (skills).
- **Rules:** Job level gates skills. Skill point allocation is server-validated. No client-set job levels.

### 6. Attributes and skills

- **Authority:** World server (combat use); backend (persistence).
- **Data:** `character_stats`, `skill_templates`, `character_skills`.
- **Phase:** 4–5.
- **Rules:** Stat allocation validated (points available, bounds, class rules). Skills have level, cooldown, cast time, MP cost, range, target type, and class requirements. All costs/cooldowns validated on the server. Skill formulas are data-driven and server-only.

### 7. Shared multiplayer maps

- **Authority:** World server.
- **Data:** map resources + `maps`, `map_portals`; live state in memory.
- **Phase:** 3 (single map), 7+ (more maps, channels).
- **Rules:** Persistent shared zones, interest-managed snapshots, validated portals, spawn points, map bounds. Channel switching only through safe transitions. Dungeons are separate instances.

### 8. NPC interaction

- **Authority:** World server (interaction/dialogue state); backend (quest/shop data).
- **Data:** NPC resources/templates; quest and shop tables later.
- **Phase:** 7.
- **Rules:** Interaction requires range and LOS. Dialogue options are server-defined. NPCs can open quests, shops, storage, and services; all resulting mutations are validated. NPC state is not client-authoritative.

### 9. Monster AI and respawning

- **Authority:** World server.
- **Data:** `monster_templates`, `monster_spawn_groups`; live AI state in memory.
- **Phase:** 4.
- **Rules:** Server tick AI state machine: idle → patrol → aggro → chase → attack → flee/leash → return → dead → respawn. Aggro by range, level, and threat; pathfinding server-side; leash prevents infinite kiting. Spawn groups respect `max_alive` and respawn timers. Loot/EXP assigned by the server.

### 10. Real-time combat

- **Authority:** World server.
- **Data:** skill/monster/item templates; live combat state.
- **Phase:** 4.
- **Rules:** Client sends `COMBAT_INTENT`; server validates target, range, LOS, facing, cooldowns, cast time, resources, weapon, and state. Server rolls hit/crit/damage and applies status effects. Death, respawn, and loot are server-driven. Party loot modes are server-enforced. No client damage values are accepted.

### 11. Inventory and equipment

- **Authority:** World server (in-play actions); backend (transactional persistence).
- **Data:** `item_instances`, `character_inventory`/ownership, `character_equipment`, `item_ledger`.
- **Phase:** 5.
- **Rules:** Slot capacity, stack rules, bind rules, level/class requirements, and equipment slot validity are validated. Item use is server-side (consumables apply server effects). Dropping/trading uses atomic transactions. No item creation from client input.

### 12. Weapon and armor enhancement

- **Authority:** World server (RNG/outcome); backend transaction (materials/currency/result).
- **Data:** `item_instances.enhance_level`, `enhancement_logs`, ledgers.
- **Phase:** 5.
- **Rules:** Enhancement NPC/UI sends an intent; server checks item eligibility, max level, materials, and currency, consumes them atomically, rolls RNG server-side, applies result (including break/downgrade rules if designed), and logs. No client RNG or client-supplied success rates.

### 13. Global chat

- **Authority:** Backend WebSocket hub.
- **Data:** chat messages (retention policy), moderation tables.
- **Phase:** 6.
- **Rules:** Authenticated subscription, rate limits, length limits, profanity/moderation filters, mute/ban enforcement, channel broadcast to all eligible online players.

### 14. Map chat

- **Authority:** World server entry; backend hub fan-out.
- **Data:** map channel scope, chat retention.
- **Phase:** 6.
- **Rules:** Only players in the same map/channel receive messages. World server validates session and rate; backend authorizes and broadcasts.

### 15. Party chat

- **Authority:** Backend hub; party membership from backend.
- **Phase:** 6.
- **Rules:** Only current party members receive messages. Membership changes take effect immediately; no messages to former members.

### 16. Guild chat

- **Authority:** Backend hub; guild membership from backend.
- **Phase:** 6.
- **Rules:** Only guild members receive messages; guild role does not restrict chat unless muted. Guild events (join/leave/promote) are system messages.

### 17. Private messaging

- **Authority:** Backend hub.
- **Phase:** 6.
- **Rules:** Sender and recipient only; block list enforced; rate limits; offline delivery policy (store unread with retention) defined in Phase 6.

### 18. Guild creation and management

- **Authority:** Backend.
- **Data:** `guilds`, `guild_members`, `guild_invites`; audit log.
- **Phase:** 6.
- **Rules:** Creation requirements (level/currency, server-validated), unique name/tag, role matrix enforced server-side, invites expiring/single-use, leader transfer, disband confirmation, audit logging. Guild permissions are never trusted from the client.

### 19. Party creation and management

- **Authority:** Backend (membership) + world server (real-time party state).
- **Data:** `parties`, `party_members`, `party_invites`.
- **Phase:** 6.
- **Rules:** Leader creates/invites/kicks/disbands; max party size (e.g. 6); one party per character; invites expire; party state synced to world server with version checks.

### 20. Player trading

- **Authority:** World server (interaction/locks) + backend (atomic commit).
- **Data:** `trades`, `trade_items`, item ledger.
- **Phase:** 5.
- **Rules:** Both players must be in range, alive, and not in combat/trade. Items/currency are locked during the trade. Both confirm; any change resets confirmation. Commit is one database transaction with ownership checks and anti-dupe constraints. Cancellation/decline/timeout releases locks. Audit row per trade.

### 21. Quest system

- **Authority:** Backend (state) + world server (progress events).
- **Data:** `quest_templates`, `character_quests`, quest resources.
- **Phase:** 7.
- **Rules:** Accept only if prerequisites/level/class met; objectives are server-tracked (kills, collection, NPC dialogue, instance completion); turn-in validates completion and grants server-defined rewards transactionally; repeatable/cooldown rules enforced. Clients cannot set progress or rewards.

### 22. Dungeon instances and boss encounters

- **Authority:** World server instance process; backend records/lockouts.
- **Data:** `dungeon_templates`, `dungeon_runs`, `character_dungeon_lockouts`, instance resources.
- **Phase:** 7.
- **Rules:** Entry validated (level, party, item/cost, lockout). Instances are isolated, time-limited, and destroyed after completion/abandon. Boss abilities are server state machines with telegraphed phases. Loot rights and lockouts are server-defined; completion persisted transactionally with idempotency.

## 5. Cross-System Dependencies

```
Phase 0: Project initialization + KayKit assets (complete)
   └─► Phase 1: Player Foundation — single-player controller, camera, HUD, presentation, multiplayer-ready state (implemented, awaiting approval)
          └─► Phase 2: Auth + Characters + Tickets + Backend/DB (planned)
                 └─► Phase 3: World server + client session + spawn + movement + reconnect
                        └─► Phase 4: Combat + monsters/AI + respawn + loot + EXP/job
                               ├─► Phase 5: Inventory/equipment + enhancement + trading
                               └─► Phase 6: Chat + party + guild
                                      └─► Phase 7: NPCs + quests + dungeons + bosses
                                             └─► Phase 8: Hardening/load/security/ops
                                                    └─► Phase 9: Content/beta/launch readiness
```

## 6. Data-Driven Design

- Client and server share static definitions via `resources/` and versioned DB seeds.
- The client uses definitions only for display and prediction; the server is the final validator.
- IDs are stable strings (`swordsman`, `slime_gel`, `swordsman_slash_01`) so assets, DB, and protocol align.
- Formula and balance changes are server/data changes, not client patches.
- Content version is reported in handshake for compatibility checks.

## 7. Mapping Systems to Phase Scope

| Phase | Systems included | Explicitly excluded |
|---|---|---|
| 1 | Player Foundation: single-player controller, input, third-person camera, HUD, KayKit Knight presentation, test arena, multiplayer-ready state separation | Backend, database, online transport/server, combat, monsters, NPCs, inventory, chat, guilds, quests |
| 2 | 1, 2 (API), 3 (reference data) | World server, online gameplay, chat, inventory |
| 3 | 2 (in-world), 7 (single shared map), movement, spawn/despawn, reconnect | Combat, monsters, items, social |
| 4 | 4, 5, 6 (base skills), 9, 10 | Inventory persistence, trading, guilds |
| 5 | 11, 12, 20 | Chat, guilds, quests |
| 6 | 13–19 | Quests, dungeons |
| 7 | 8, 21, 22 | — |
| 8 | Hardening all systems | New features |
| 9 | Content and launch readiness | — |

## 8. Out of Scope

This design document does not itself implement code. Phase 1 (Player Foundation: single-player controller, input, camera, HUD, and KayKit presentation) is implemented separately under `docs/development/PHASE_1_PLAN.md`. All remaining systems — backend, database, world server, online gameplay, UI beyond the Phase 1 HUD — are built only in their approved phases, with server authority and automated tests.
