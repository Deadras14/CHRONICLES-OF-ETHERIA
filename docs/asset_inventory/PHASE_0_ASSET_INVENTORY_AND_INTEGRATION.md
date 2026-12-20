# CHRONICLES OF ETHERIA — Phase 0 Asset Inventory & Integration Report

- **Date:** 2026-12-20
- **Policy:** Original source archives under `res://assets/*.zip` are preserved unmodified.

## 1. Source Archives (`res://assets/*.zip`)

| Archive | Size | SHA-256 | Extracted Location | License | Status |
|---|---:|---|---|---|---|
| `KayKit-Character-Pack-Adventures-1.0-672074b73ba276876a19e8816ecdc5241817ab47.zip` | 5.9M | `00777a7b...` | `assets/characters/kaykit_adventurers/` & `extracted_assets/Characters/` | CC0 1.0 Universal | Integrated & validated |
| `kaykit-character-pack-adventurers.zip` | 5.9M | `deafab49...` | (Overlapping KayKit Adventurers archive) | CC0 1.0 Universal | Preserved — flagged duplicate pack |
| `KayKit_Dungeon_Pack_1.1_FREE.zip` | 31M | `6acb859d...` | `extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/` | CC0 1.0 Universal | Extracted (211 `.gltf` files) |
| `StylizedFantasy_FreeSampler_v1.0.zip` | 12M | `b19d26a9...` | `extracted_assets/StylizedFantasy_FreeSampler/` | Free commercial/personal; no asset redistribution | Extracted (16 `.glb` files) |
| `LowPolyArena.zip` | 6.2M | `bc7f3548...` | `assets/environments/arenas/` & `extracted_assets/LowPolyArena/` | Free pack by `de-alpe-game-art` | Extracted (`LowPolyArena.glb`, disable texture filtering per ReadMe) |
| `Monster Pack Animated by Quaternius.zip` | 1.3M | `c0b73e7d...` | `extracted_assets/{Blend,FBX,OBJ}/` (4 monsters) | Verify pack source before commercial release (no license file inside zip) | Extracted; **not yet imported as GLB** |
| `Easy Animated Enemy Pack - Jan 2019.zip` | 3.0M | `a97f38b9...` | `extracted_assets/Easy Animated Enemy Pack - Jan 2019/` (6 enemies) | Verify pack source before commercial release (no license file inside zip) | Extracted; **not yet imported as GLB** |
| `FIELDWARD_Fantasy_RPG_UI_FREE_DEMO.zip` | 3.6M | `dc91b0d7...` | `fieldward/fieldward/` | Free/commercial game use; no asset redistribution or AI training; fonts OFL 1.1 | Integrated & validated |

*(Note: `extracted_assets/Classic-MMO-RPG-UI-Free-Sample/` and `assets/ui/chronicles_etheria/` also exist from StationSupply — commercial/personal game use permitted, no redistribution as assets.)*

## 2. Verified 3D Assets

### KayKit Adventurers (`res://assets/characters/kaykit_adventurers/`)
- **Characters (5 GLB, validated in `phase0_validate.gd`):**
  - `Barbarian.glb` — 41 bones, 76 animations, 13 meshes, 13 textured surfaces
  - `Knight.glb` — 41 bones, 76 animations, 15 meshes, 15 textured surfaces
  - `Mage.glb` — 41 bones, 76 animations, 12 meshes, 12 textured surfaces
  - `Rogue.glb` — 41 bones, 76 animations, 12 meshes, 12 textured surfaces
  - `Rogue_Hooded.glb` — 41 bones, 76 animations, 12 meshes, 12 textured surfaces
- **Weapons & Accessories:** 27/27 `.gltf` files loaded and verified textured (swords, axes, crossbows, daggers, shields, staves, wand, spellbooks, quiver, arrows, smokebomb, mugs).
- **Textures (4 PNG):** `barbarian_texture.png`, `knight_texture.png`, `mage_texture.png`, `rogue_texture.png` (all 1024×1024).
- **Key Verified Animations:** `Idle`, `Walking_A`, `Walking_B`, `Running_A`, `Running_B`, `T-Pose`, `1H_Melee_Attack_Chop`, `2H_Melee_Attack_Chop`, `Spellcasting`, `Death_A`, `Hit_A`, `Jump_Start`, `Jump_Idle`, `Jump_Land`, `Block`, `Dodge_Forward`.

### KayKit Dungeon Pack 1.1 FREE (`extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/`)
- **Count:** 211 `.gltf` modular architectural & prop meshes (walls, doorways, arched windows, pillars, columns, stairs, floor tiles, banners, torches, candles, barrels, chests, rubble, barriers).
- **Textures & License:** CC0 1.0 (`License.txt`).

### StylizedFantasy Free Sampler v1.0 (`extracted_assets/StylizedFantasy_FreeSampler/GLB/`)
- **Count:** 16 `.glb` meshes (`well_01`, `sword`, `torch_stand`, `crate_apples_01`, `fence_wood_01`, `barrel_01`, `market_stall_fruit_01`, `wall_arch`, `tree_apple_01`, `lamp_post_01`, `pillar`, `house_small_01`, `shield`, `house_medium_01`, `chest_closed`, `cart_01`).
- **License:** `soresa-assets` free commercial/personal use (`LICENSE.txt`).

### LowPolyArena (`assets/environments/arenas/models/LowPolyArena.glb`)
- **Contents:** `.glb` model, `.fbx` source, `LowPolyArena_Texture.png`, `PixelatedTexture.png`, `lowpoly_arena_material.tres`.
- **Import Note:** Per `ReadMe.txt`, keep texture filtering disabled on `PixelatedTexture.png`.

### Monster Packs (Archived & Extracted — Conversion Pending for Future Monster Phase)
- **Monster Pack Animated by Quaternius (12 files):** `Bat`, `Dragon`, `Skeleton`, `Slime` in `.blend`, `.fbx`, `.obj`.
- **Easy Animated Enemy Pack - Jan 2019 (18 files):** `Frog`, `Rat`, `Snake`, `Snake_angry`, `Spider`, `Wasp` in `.blend`, `.fbx`, `.obj`.
- **License Note:** Neither archive contains a bundled license text file — verify original license terms before commercial release.
- **Format Note:** Prefer converting/exporting to `.glb`/`.gltf` before integrating into gameplay scenes in the future Monster phase.

## 3. FIELDWARD Fantasy RPG UI Free Demo (`res://fieldward/fieldward/`)

- **README / Disclosure:** Free sample targeting 1920×1080, forest green / dark leather / antique gold aesthetic. README notes: *"Art made with the help of AI image tools, then edited and assembled by us."*
- **License (`LICENSE.txt`):** Permitted in free/commercial games and apps; modify/recolor/combine allowed; redistribution as assets and AI training prohibited.
- **UI Parts (`ui/`):** 27 PNG assets (buttons dark/green in normal/hover/pressed/disabled, panel, card, tabs, rows, slots, checkboxes on/off, slider track/fill/handle, HP bar frame/fill).
- **Item Icons (`icons/items/`):** 24 PNG icons (256×256) including weapons, shields, flasks, amulets, helm, crown, robe, gems, map, tome.
- **Fonts (`fonts/` — SIL Open Font License 1.1):**
  - `Cinzel-Bold.ttf`
  - `EBGaramond-Medium.ttf`
  - `EBGaramond-Bold.ttf`
- **Nine-Slice Configuration:** `nine_slice.json` (22 keys specifying pixel margins for buttons, panel, card, rows, slots, tabs, slider track, bar frame/fill).
- **Godot 4 Theme & Example:** `godot/fieldward_theme.tres` and `godot/example.tscn` / `example.gd` — path references updated to `res://fieldward/fieldward/` and verified loading with 0 errors.

## 4. Duplicate & Overlap Summary

1. Two KayKit Adventurers zip files exist in `assets/` (`KayKit-Character-Pack-Adventures-1.0-...zip` and `kaykit-character-pack-adventurers.zip`). Both preserved intact.
2. `extracted_assets/Characters/`, `extracted_assets/Assets/`, and `extracted_assets/LowPolyArena/` mirror files already organized under `assets/characters/kaykit_adventurers/` and `assets/environments/arenas/`.
3. No original source `.zip` archives were modified.
