# CHRONICLES OF ETHERIA — Seahill VFX Asset Catalog & Class Mapping

**Source**: Seahill VFX Complete v1.0.0 (`assets/animations/Seahill_VFX_Complete_v1.0.0.zip`)  
**License**: CC0 1.0 Universal (`extracted_assets/Seahill_VFX_Complete/LICENSE.txt`)  
**Addon Root**: `res://addons/seahill_vfx/`  
**Integration Bridge**: `res://scripts/skills/seahill_vfx_bridge.gd`

## 1. Class & Skill Mapping Inventory

| Effect Name | Seahill Path / Preset Key | Intended Class | Intended Skill | Status |
|---|---|---|---|---|
| `hit_impact` + Slash Arc | `addons/seahill_vfx/seahill_effects_vfx.gd` (`VFX.hit`) | Warrior | Basic Attack | Hybrid (Seahill hit impact + `SkillVfxFactory` melee arc; Seahill has no melee weapon slash) |
| `divine_smite` | `addons/seahill_vfx/effects/divine_smite/divine_smite.gd` | Warrior | Power Strike | Fully Integrated |
| `thunderwave` + Slash Arc | `addons/seahill_vfx/effects/thunderwave/thunderwave.gd` | Warrior | Whirlwind | Hybrid (Seahill AoE burst + `SkillVfxFactory` spin arc) |
| `shield` | `addons/seahill_vfx/effects/shield/shield.gd` | Warrior | Shield Guard / Intro | Fully Integrated |
| `magic_missile` | `addons/seahill_vfx/effects/magic_missile/magic_missile.gd` | Mage | Magic Bolt | Fully Integrated |
| `fireball` | `addons/seahill_vfx/effects/fireball/fireball_flipbook.gd` | Mage | Fireball | Fully Integrated |
| `faerie_fire` | `addons/seahill_vfx/effects/faerie_fire/faerie_fire.gd` | Mage | Arcane Burst | Fully Integrated |
| `ray_of_frost` + `ground_burst` | `addons/seahill_vfx/effects/ray_of_frost/ray_of_frost.gd` | Mage | Frost Nova | Fully Integrated |
| `mage_armor` | `addons/seahill_vfx/effects/mage_armor/mage_armor.gd` | Mage | Class Intro | Fully Integrated |
| `arrow` projectile | `addons/seahill_vfx/effects/arrow/arrow_flipbook.webp` (`FX.projectile(..., "arrow")`) | Archer | Quick Shot / Multi Shot | Fully Integrated |
| `hunters_mark` + `arrow` | `addons/seahill_vfx/effects/hunters_mark/hunters_mark.gd` | Archer | Piercing Arrow / Intro | Fully Integrated |
| `cast_cue` + `ground_burst` | `addons/seahill_vfx/seahill_effects_vfx.gd` | Archer | Evasive Step | Fully Integrated |
| `chill_touch` + Slash Arc | `addons/seahill_vfx/effects/chill_touch/chill_touch.gd` | Thief | Dagger Strike / Double Slash | Hybrid (Seahill dark-violet impact + `SkillVfxFactory` dagger arc) |
| `vicious_mockery` | `addons/seahill_vfx/effects/vicious_mockery/vicious_mockery.gd` | Thief | Shadow Dash | Fully Integrated |
| `cast_cue` + Stealth Aura | `addons/seahill_vfx/seahill_effects_vfx.gd` | Thief | Smoke Veil | Hybrid (no dedicated stealth smoke cloud in Seahill; uses `SkillVfxFactory` stealth mist) |
| `cure_wounds` + `VFX.heal` | `addons/seahill_vfx/effects/cure_wounds/cure_wounds.gd` | Cleric | Heal | Fully Integrated (with visible +HP floating text & healing bloom) |
| `guiding_bolt` | `addons/seahill_vfx/effects/guiding_bolt/guiding_bolt.gd` | Cleric | Divine Light | Fully Integrated |
| `shield_of_faith` | `addons/seahill_vfx/effects/shield_of_faith/shield_of_faith.gd` | Cleric | Holy Protection | Fully Integrated |
| `bless` | `addons/seahill_vfx/effects/bless/bless.gd` | Cleric | Blessing / Intro | Fully Integrated |

## 2. Unused / Available Seahill Effects for Future Phases
- Weather & World: `rain.tscn`, `travel_waypoint/travel_waypoint.gd`, `movement_path/movement_path.gd`, `tutorial_spotlight/tutorial_spotlight.gd`, `tide_sigil_impact.tscn`
- UI & Selection: `ui_focus/ui_focus.gd`, `enemy_selection/enemy_selection_ring.gd`
- Additional Spells: `burning_hands`, `command`, `concentration`, `lightning_bolt`, `poison_spray`, `ray_of_sickness`, `sacred_flame`, `scorching_ray`, `suggestion`, `hold_person`
