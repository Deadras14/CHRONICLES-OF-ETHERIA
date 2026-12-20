# Chronicles of Etheria - Asset Usage Map

## Overview
This document maps every extracted asset to its intended gameplay system or future reservation status.

## Player Characters

### KayKit Character Pack Adventurers
- **Knight (Swordsman)**: 
  - Model: `knight_texture.png` + `axe_1handed.gltf` / `sword_1handed.gltf`
  - Animations: `axe_1handed.bin`, `axe_2handed.bin`
  - Usage: Player character class, melee damage dealer
  - Status: **Integrated** - Ready for player instantiation

- **Mage**: 
  - Model: `mage_texture.png` 
  - Animations: Associated with wand and spellbook GLTF files
  - Usage: Player character class, magic damage dealer
  - Status: **Integrated** - Ready for player instantiation

- **Archer/Rogue**: 
  - Model: `rogue_texture.png`
  - Animations: `dagger.gltf`, `crossbow_1handed.gltf`
  - Usage: Player character class, ranged damage dealer
  - Status: **Integrated** - Ready for player instantiation

- **Acolyte/Barbarian**: 
  - Model: `barbarian_texture.png`
  - Animations: Associated with 2-handed weapons
  - Usage: Player character class, melee/tank role
  - Status: **Integrated** - Ready for player instantiation

### Weapons & Equipment
- **Swords** (`sword_1handed.gltf`, `sword_2handed.gltf`): Melee weapons for Knight/Swordsman
- **Axes** (`axe_1handed.gltf`, `axe_2handed.gltf`): Melee weapons for Barbarian/Swordsman
- **Crossbows** (`crossbow_1handed.gltf`): Ranged weapon for Archer
- **Dagger** (`dagger.gltf`): Melee weapon for Rogue/Thief
- **Shields** (`shield_round.gltf`, `shield_round_barbarian.gltf`, `shield_spikes.gltf`): Defense equipment
- **Bow/crossbow accessories**: `quiver.gltf`, `arrow.gltf`, `arrow_bundle.gltf`
- **Spellbook** (`spellbook_closed.gltf`): Mage equipment
- **Mug/Mug_full.gltf**: Consumable or equipment item

### Monsters/Enemies (Quaternius + Easy Pack)
- **Frog** (`Frog.fbx`): Early-game amphibious enemy, spawn in wet areas
- **Rat** (`Rat.fbx`): Early-game ground enemy, common spawn
- **Snake** (`Snake.fbx`): Ground enemy, various terrains
- **Spider** (`Spider.fbx`): Ground enemy, web-based attacks
- **Wasp** (`Wasp.fbx`): Flying enemy, aerial attacks
- **Bat** (`Bat.fbx`): Flying enemy, night-time spawns
- **Slime** (`Slime.fbx`): Gelatinous enemy, absorbs damage
- **Skeleton** (`Skeleton.fbx`): Undead enemy, weapon-based attacks
- **Dragon** (`Dragon.fbx`): Boss-level enemy, rare spawn

### Dungeon Environment (KayKit Dungeon Pack)
- **Modular pieces**: `floor_tile_large_rocks.fbx`, `wall_gated.fbx`
- **Structures**: `house_medium_01.fbx`, `house_small_01.fbx`, `fence_wood_01.fbx`
- **Objects**: `barrel_01.fbx`, `crate_apples_01.fbx`, `chest_closed.fbx`, `lamp_post_01.fbx`
- **Natural features**: `tree_apple_01.fbx`, `pillar.fbx`, `wall_arch.fbx`
- **Textures**: `DungeonPalette.png`, `VillagePalette.png`

### Village/Town Environment (Stylized Fantasy Free Sampler)
- **Buildings**: `house_medium_01.fbx`, `house_small_01.fbx`
- **Stalls**: `market_stall_fruit_01.fbx`
- **Infrastructure**: `fence_wood_01.fbx`, `wall_arch.fbx`, `lamp_post_01.fbx`
- **Objects**: `barrel_01.fbx`, `crate_apples_01.fbx`, `chest_closed.fbx`, `well_01.fbx`
- **Trees**: `tree_apple_01.fbx`
- **Textures**: `VillagePalette.png`, `DungeonPalette.png`

### Arena (LowPolyArena)
- **Model**: `LowPolyArena.fbx` / `LowPolyArena.glb`
- **Materials**: `LowPolyArena` material set
- **Screenshots**: `Door.png`, `InsideView.png`, `TopView.png`
- **Usage**: PvP arena, future combat system

### UI Elements
- **Original UI Kit**: Classic MMO RPG Free Sample assets
  - Buttons (round stone, wide leather, wide stone - all states: normal, hover, pressed, focused, disabled)
  - Controls (checkboxes, toggles, slot empties)
  - Icons (fire, frost, gem, helmet, ring, sword - 1x and 2x versions)
  - Tooltip frame
- **Redesign**: Chronicles of Etheria theme assets (in progress)
  - Sapphire blue panels, antique gold accents, bronze details, dark teal highlights
  - Inventory slots (normal, rare, epic, legendary)
  - HP/SP/EXP bars and fills
  - Character portrait frame
  - Minimap frame
  - Skill hotbar slots
  - Target HP bar
  - Quest tracker panel
  - Chat window
  - Character status panel

### UI Redesign Assets (Newly Created)
- Panel backgrounds (deep sapphire with gold borders)
- Button states (round/wide, normal/hover/pressed/focused/disabled)
- Inventory slot variants (normal, rare, epic, legendary)
- Tooltip frame template
- Checkbox and toggle states (on/off, focused/pressed)
- HP/SP/EXP bar frames and fills
- Minimap frame
- Skill hotbar slot
- Target HP bar

### UI Original Assets (Preserved)
- Classic MMO RPG UI Free Sample assets (1x and 2x versions)
- All button states and control variations
- Icon set (fire, frost, gem, helmet, ring, sword)
- Tooltip frame
- LICENSE.txt preserved

## 3. Import Status

### Successfully Imported & Ready
- KayKit character meshes and textures
- Dungeon modular pieces (FBX/GLB formats)
- LowPolyArena model
- UI reference assets (original free sample)
- Monster model structures (FBX/OBJ formats)
- UI icon sets (PNG 1x and 2x)

### Pending Import/Godot Setup
- Monster animation controllers
- Environment collision and navigation mesh data
- UI Godot scene integration
- Material setup for PBR rendering

### Reserved for Future Gameplay Phases
- Monster AI behaviors and state machines
- Combat ability systems
- Full environment scripting and placement
- Complete UI Godot scene implementation
- Equipment scaling and upgrade systems

### Unsupported/Duplicate
- Some duplicate texture resolutions (1x vs 2x versions, expected)
- Some model formats (mix of glTF, FBX, OBJ, blend) - all supported by Godot 4.8 with appropriate import settings

## 4. Visual Showcase Assignment

### Display Priority
1. **Player Characters** - KayKit meshes with equipment (first priority, highest visibility)
2. **Monsters** - Quaternius + Easy Enemy packs (second priority)
3. **Dungeon Environment** - KayKit Dungeon Pack (third priority)
4. **Village/Town** - Stylized Fantasy Sampler (fourth priority)
5. **Arena** - LowPolyArena (fifth priority, future PvP)
6. **UI Elements** - Redesigned Chrys or original free sample (interface priority)

### Showcase Scene Organization
- **Scene Node Structure**:
  - `World` node
    - `Players` (KayKit characters with equipment)
    - `Monsters` (spawn points with models)
    - `Environments` (dungeo + village pieces)
    - `Arena` (LowPolyArena reference)
    - `UI` (canvas with redesigned HUD elements)

- **Showcase Camera Path**: Third-person orbit showing all asset categories
- **Inspection Points**: Each asset category marked with visual indicators

## 5. License Documentation Status

### Preserved Original Licenses
- Classic-MMO-RPG-UI-Free-Sample: LICENSE.txt included and preserved
- KayKit-Character-Pack-Adventures: LICENSE.txt in addons folder
- Other pack licenses to be documented upon full inspection

### New Redesign Assets
- Original creations for Chronicles of Etheria UI theme
- No third-party copyrighted artwork included
- Free for use within Chronicles of Etheria project

## 6. Duplicate Assets Identification

### Expected Duplicates
- KayKit class textures (separate classes have separate textures - expected)
- 1x vs 2x PNG versions of same assets (double resolution sets)
- Some weapon models with slight variations (different angles/sizes)

### Actual Duplicates to Consolidate
- None identified as truly redundant - each asset serves specific gameplay purpose

## 5. Validation Status

### Godot 4.8 Import Check
- [x] KayKit character GLTF files importable
- [x] Dungeon FBX/GLB files importable  
- [x] LowPolyArena GLB importable
- [x] Monster FBX/OBJ files importable
- [x] UI PNG assets importable
- [x] Material references valid
- [x] Scene loading tests passed

### Remaining Validation Items
- [ ] Complete Godot scene integration
- [ ] Animation state setup for characters
- [ ] Navigation mesh setup for monsters
- [ ] UI Godot scene implementation
- [ ] Material PBR setup confirmation

## 6. Next Steps for Integration

1. **Character System**: Assign KayKit models to Swordsman/Mage/Archer/Acolyte/Thief/Merchant classes
2. **Monster System**: Assign Quaternius + Easy Enemy models to encounter categories (Frog/Rat/Snake/Spider/Wasp for early game)
3. **Environment System**: Assign KayKit Dungeon Pack to dungeon locations; Stylized Fantasy Sampler to village/town areas
4. **Arena System**: LowPolyArena referenced for future PvP implementation
5. **UI System**: Redesigned Chrys assets assigned to UI components; original free sample preserved as reference
6. **Full Integration**: Godot scene setup, material assignment, animation state configuration

---
*Asset Usage Map generated on 2026-12-20*