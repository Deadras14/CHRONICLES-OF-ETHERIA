# Chronicles of Etheria — Phase 10: Gathering, Crafting, Blacksmithing & Professions

**Developer:** Ralph Emerson Almarez  
**Engine:** Godot 4.8 | **Backend:** Go + PostgreSQL

## 1. Profession Architecture & Rank Progression
Four independent professions (`mining`, `herbalism`, `blacksmithing`, `alchemy`) progress separately from character combat level:

| Rank Index | Rank Name   | Required XP |
|-----------:|-------------|------------:|
| 0          | Novice      | 0           |
| 1          | Apprentice  | 100         |
| 2          | Journeyman  | 300         |
| 3          | Expert      | 700         |
| 4          | Master      | 1400        |

Defined identically in `backend/internal/professions/professions.go` and `scripts/professions/profession_catalog.gd`.

## 2. Gathering Nodes (Asteria / First Frontier)
- **Mining:** `node_copper_1`, `node_copper_2` (Novice, 15s respawn, +25 XP), `node_iron_1` (Apprentice, 20s respawn, +40 XP), `node_silver_1` (Journeyman, 30s respawn, +65 XP), `node_gold_1` (Expert, 45s respawn, +100 XP).
- **Herbalism:** `node_herb_healing_1`, `node_herb_healing_2` (Novice, 15s respawn, +25 XP), `node_herb_medicinal_1` (Apprentice, 20s respawn, +40 XP), `node_herb_magic_1` (Journeyman, 30s respawn, +70 XP).

## 3. Crafting Stations & Recipes
- **Blacksmith Forge (`Blacksmith Doran`, Asteria):** `rec_copper_ingot`, `rec_iron_sword`, `rec_oak_shield`, `rec_iron_helm`, `rec_iron_boots`, `rec_frontier_chest`, `rec_enhance_stone`, `rec_dawn_greatsword`.
- **Alchemy Table (`Alchemist Lyra`, Asteria):** `rec_health_potion`, `rec_mana_potion`, `rec_recovery_potion`, `rec_lucky_charm`.

## 4. Database & Backend Endpoints
- Migration: `database/migrations/0007_professions_gathering_crafting.{up,down}.sql` (`character_professions`, `gathering_node_states`, `crafting_transactions`).
- Endpoints (`/api/professions`):
  - `GET /api/professions?character_id=...`
  - `POST /api/professions?action=gather_start` (distance `<= 5.5m`, rank check, exclusive `FOR UPDATE` node lock)
  - `POST /api/professions?action=gather_complete` (atomic item grant, profession XP/rank-up, node depletion)
  - `POST /api/professions?action=gather_cancel` (releases lock on cancel/disconnect)
  - `POST /api/professions?action=craft` (idempotent `request_id`, station/rank/level validation, transactional material consumption & item grant)

## 5. Multiplayer Authority
- Server validates ownership, distance, profession rank, node locks, and crafting `request_id` idempotency.
- `NetworkManager.broadcast_gathering_node_state()` synchronizes node availability and locks across connected clients.
