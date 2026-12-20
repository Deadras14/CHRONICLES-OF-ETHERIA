# CHRONICLES OF ETHERIA — Asset Inventory (Phase 0)

- **Date:** 2026-12-20
- **Engine:** Godot 4.8.stable
- **Inventory scope:** KayKit Adventurers character pack, extracted in Phase 0.

## 1. Source Archive

| Item | Value |
|---|---|
| Archive used | `assets/kaykit-character-pack-adventurers.zip` |
| Archive size | 6,226,188 bytes |
| Integrity check | `unzip -t` — no errors detected |
| Extracted to | `assets/characters/kaykit_adventurers/` |
| Extraction method | `unzip` with original directory structure preserved |
| Source archive modified | No |
| Pack name | KayKit: Adventurers Character Pack (1.0) |
| Author | Kay Lousberg (KayKit) — https://kaylousberg.com |
| License | CC0 1.0 Universal (public domain dedication) |
| License file | `assets/characters/kaykit_adventurers/LICENSE.txt` |
| Readme file | `assets/characters/kaykit_adventurers/README.txt` |

### Duplicate archive note

A second archive exists in `assets/`: `KayKit-Character-Pack-Adventures-1.0-672074b73ba276876a19e8816ecdc5241817ab47.zip`. It is the same KayKit Adventurers 1.0 pack, wrapped in a vendor `addons/kaykit_character_pack_adventures/` folder (also includes a `LICENSE.txt`). It was inspected but **not extracted**, to avoid duplicate assets. The original ZIP remains untouched.

### Archive contents summary

| Category | Count | Notes |
|---|---|---|
| Character models (`.glb`) | 5 | Skinned, rigged, 76 embedded animations each |
| Weapons / accessories (`.gltf` + `.bin`) | 27 | One mesh each, external `.bin` buffer |
| Image textures (`.png`) | 12 | 4 unique atlases, each stored in 3 locations |
| Documentation (`LICENSE.txt`, `README.txt`) | 2 | Kept at extraction root |
| **Total original files** | **73** | Original archive contents preserved unmodified |

No standalone animation files, armor/clothing files, source `.blend` files, or Blender project files are present in the archive.

## 2. Character Models (`Characters/gltf/`)

All models are binary glTF 2.0 (`.glb`), low-poly, single armature, single material, one embedded PNG gradient atlas, and 76 embedded animations.

| File | Size (bytes) | Meshes | Skeleton | Bones | Animations | Material / Atlas | Textures |
|---|---:|---:|---|---:|---:|---|---|
| `Barbarian.glb` | 3,613,268 | 13 | 1 | 41 | 76 | `barbarian_texture` | Embedded PNG (1024×1024) |
| `Knight.glb` | 3,659,532 | 15 | 1 | 41 | 76 | `knight_texture` | Embedded PNG (1024×1024) |
| `Mage.glb` | 3,589,240 | 12 | 1 | 41 | 76 | `mage_texture` | Embedded PNG (1024×1024) |
| `Rogue.glb` | 3,616,284 | 12 | 1 | 41 | 76 | `rogue_texture` | Embedded PNG (1024×1024) |
| `Rogue_Hooded.glb` | 3,597,652 | 12 | 1 | 41 | 76 | `rogue_texture` | Embedded PNG (1024×1024) |

Root structure for every character: a single root scene node containing `Rig` (Skeleton3D) and skinned `MeshInstance3D` parts.

### Godot import verification

| Model | Skeleton3D | Bones | AnimationPlayer tracks | MeshInstances | Textured surfaces |
|---|---:|---:|---:|---:|---:|
| Barbarian | 1 | 41 | 76 | 13 | 13 / 13 |
| Knight | 1 | 41 | 76 | 15 | 15 / 15 |
| Mage | 1 | 41 | 76 | 12 | 12 / 12 |
| Rogue | 1 | 41 | 76 | 12 | 12 / 12 |
| Rogue_Hooded | 1 | 41 | 76 | 12 | 12 / 12 |

### Shared embedded animations (76, identical on all 5 models)

`1H_Melee_Attack_Chop`, `1H_Melee_Attack_Slice_Diagonal`, `1H_Melee_Attack_Slice_Horizontal`, `1H_Melee_Attack_Stab`, `1H_Ranged_Aiming`, `1H_Ranged_Reload`, `1H_Ranged_Shoot`, `1H_Ranged_Shooting`, `2H_Melee_Attack_Chop`, `2H_Melee_Attack_Slice`, `2H_Melee_Attack_Spin`, `2H_Melee_Attack_Spinning`, `2H_Melee_Attack_Stab`, `2H_Melee_Idle`, `2H_Ranged_Aiming`, `2H_Ranged_Reload`, `2H_Ranged_Shoot`, `2H_Ranged_Shooting`, `Block`, `Block_Attack`, `Block_Hit`, `Blocking`, `Cheer`, `Death_A`, `Death_A_Pose`, `Death_B`, `Death_B_Pose`, `Dodge_Backward`, `Dodge_Forward`, `Dodge_Left`, `Dodge_Right`, `Dualwield_Melee_Attack_Chop`, `Dualwield_Melee_Attack_Slice`, `Dualwield_Melee_Attack_Stab`, `Hit_A`, `Hit_B`, `Idle`, `Interact`, `Jump_Full_Long`, `Jump_Full_Short`, `Jump_Idle`, `Jump_Land`, `Jump_Start`, `Lie_Down`, `Lie_Idle`, `Lie_Pose`, `Lie_StandUp`, `PickUp`, `Running_A`, `Running_B`, `Running_Strafe_Left`, `Running_Strafe_Right`, `Sit_Chair_Down`, `Sit_Chair_Idle`, `Sit_Chair_Pose`, `Sit_Chair_StandUp`, `Sit_Floor_Down`, `Sit_Floor_Idle`, `Sit_Floor_Pose`, `Sit_Floor_StandUp`, `Spellcast_Long`, `Spellcast_Raise`, `Spellcast_Shoot`, `Spellcasting`, `T-Pose`, `Throw`, `Unarmed_Idle`, `Unarmed_Melee_Attack_Kick`, `Unarmed_Melee_Attack_Punch_A`, `Unarmed_Melee_Attack_Punch_B`, `Unarmed_Pose`, `Use_Item`, `Walking_A`, `Walking_B`, `Walking_Backwards`, `Walking_C`

No `.anim` / `.tres` animation libraries are included; animations exist only inside the GLB files.

## 3. Weapons and Accessories (`Assets/gltf/`)

All 27 items are text glTF 2.0 (`.gltf`) with a sibling `.bin` buffer and one material referencing a shared character atlas PNG. None have skeletons or animations. Every item imported successfully with a valid base color texture.

### Weapons

| File | Category | Mesh | Material / Atlas |
|---|---|---|---|
| `sword_1handed.gltf` | 1H sword | `Cube.11839` | `knight_texture` |
| `sword_2handed.gltf` | 2H sword | `Cube.12993` | `knight_texture` |
| `sword_2handed_color.gltf` | 2H sword (color variant) | `Cube.12996` | `knight_texture` |
| `axe_1handed.gltf` | 1H axe | `Cube.12900` | `barbarian_texture` |
| `axe_2handed.gltf` | 2H axe | `Cube.222` | `barbarian_texture` |
| `dagger.gltf` | Dagger | `Cylinder.031` | `rogue_texture` |
| `crossbow_1handed.gltf` | 1H crossbow | `Cube.054` | `rogue_texture` |
| `crossbow_2handed.gltf` | 2H crossbow | `Cube.002` | `rogue_texture` |
| `staff.gltf` | Staff | `Cylinder.039` | `mage_texture` |
| `wand.gltf` | Wand | `Cylinder.018` | `mage_texture` |
| `arrow.gltf` | Ammunition | `Cylinder.007` | `rogue_texture` |
| `arrow_bundle.gltf` | Ammunition | `Cylinder.451` | `rogue_texture` |
| `quiver.gltf` | Ammunition container | `Cube.12903` | `rogue_texture` |

### Shields

| File | Mesh | Material / Atlas |
|---|---|---|
| `shield_round.gltf` | `Cylinder.010` | `knight_texture` |
| `shield_round_color.gltf` | `Cylinder.013` | `knight_texture` |
| `shield_round_barbarian.gltf` | `Cylinder.404` | `barbarian_texture` |
| `shield_square.gltf` | `Cylinder.005` | `knight_texture` |
| `shield_square_color.gltf` | `Cylinder.021` | `knight_texture` |
| `shield_badge.gltf` | `Cylinder.280` | `knight_texture` |
| `shield_badge_color.gltf` | `Cylinder.220` | `knight_texture` |
| `shield_spikes.gltf` | `Cylinder.022` | `knight_texture` |
| `shield_spikes_color.gltf` | `Cylinder.019` | `knight_texture` |

### Items and props

| File | Mesh | Material / Atlas |
|---|---|---|
| `spellbook_closed.gltf` | `Cube.12901` | `mage_texture` |
| `spellbook_open.gltf` | `Cube.12902` | `mage_texture` |
| `smokebomb.gltf` | `Cylinder.459` | `rogue_texture` |
| `mug_empty.gltf` | `Cylinder.062` | `barbarian_texture` |
| `mug_full.gltf` | `Cylinder.061` | `barbarian_texture` |

## 4. Armor and Clothing

The archive contains **no separate armor or clothing meshes**. Each character model is a complete pre-dressed hero; swappable outfits/skins are not part of this pack. `assets/armor/` exists as a placeholder for future packs.

## 5. Textures

All source textures are 1024×1024, 8-bit RGBA PNG (color type 6). Each unique atlas appears in three locations inside the archive (`Assets/gltf/`, `Characters/gltf/`, `Textures/`); all copies are byte-identical (verified by MD5).

| Atlas | Size (bytes) | Dimensions | MD5 | Used by |
|---|---:|---|---|---|
| `barbarian_texture.png` | 15,089 | 1024×1024 | `750cec719eac105d157f885e6613672d` | Barbarian, axes, barbarian shield, mugs |
| `knight_texture.png` | 14,172 | 1024×1024 | `446775e98313e2221714872b9e9b0f38` | Knight, swords, shields |
| `mage_texture.png` | 16,311 | 1024×1024 | `dd967dfb853c2167456643b7b50958d1` | Mage, staff, wand, spellbooks |
| `rogue_texture.png` | 16,670 | 1024×1024 | `2feaeeb2c43d379d4af4935602a36a16` | Rogue, Rogue_Hooded, dagger, crossbows, arrows, quiver, smokebomb |

## 6. Materials and Skeletons

| Resource | Count | Details |
|---|---:|---|
| Materials | 4 unique | `barbarian_texture`, `knight_texture`, `mage_texture`, `rogue_texture`; one per atlas, base color texture only, no normal/roughness maps |
| Skeletons | 5 | One 41-bone rig per character GLB; identical rig across all characters |
| Skeleton references | 0 broken | All skinned meshes resolve to their rig on import |

## 7. File Formats

| Format | Count | Purpose |
|---|---:|---|
| `.glb` | 5 | Binary glTF character models with embedded textures, skins, animations |
| `.gltf` | 27 | JSON glTF weapon/accessory models |
| `.bin` | 27 | Binary geometry buffers for `.gltf` accessories |
| `.png` | 12 | Source texture atlases (4 unique × 3 copies) |
| `.txt` | 2 | Original README and LICENSE |

All formats are natively supported by Godot 4.8.

## 8. Files Generated by Godot During Import

These files are **not** part of the original archive; they were created by the Godot 4.8 editor importer and are expected:

- 49 `*.import` metadata files (32 scene imports + 17 texture imports).
- 5 extracted embedded GLB texture sidecars in `Characters/gltf/`:
  - `Barbarian_barbarian_texture.png`
  - `Knight_knight_texture.png`
  - `Mage_mage_texture.png`
  - `Rogue_rogue_texture.png`
  - `Rogue_Hooded_rogue_texture.png`
- Compiled resources under `.godot/imported/`.

## 9. Validation Results

| Check | Result |
|---|---|
| Missing files | None |
| Missing textures | None |
| Unsupported formats | None |
| Broken `.gltf` external references | None (all `.bin` and PNG URIs resolve) |
| Broken material references | None |
| Model import failures | None (32 / 32 scenes loaded and instantiated) |
| Missing skeleton references | None |
| Missing animation references | None (76 / 76 present on all 5 characters) |

## 10. Notes and Limitations

- The pack contains no player controller, scenes, scripts, UI, audio, or gameplay data; it is model/animation content only.
- Other archives in `assets/` (monster packs, dungeon pack, stylized fantasy sampler) were **not** inspected or extracted in Phase 0.
- The archive's `README.txt` notes 27 weapons/accessories and 76 shared animations, matching the verified inventory.
