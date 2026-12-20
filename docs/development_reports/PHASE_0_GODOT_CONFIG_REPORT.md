# CHRONICLES OF ETHERIA — Phase 0 Godot 4.8 Configuration Report

- **Date:** 2026-12-20
- **Config File:** `project.godot` (format `config_version=5`)
- **Engine:** `Godot Engine v4.8.stable.official.6b1d9928d`

## 1. Current Verified Settings

| Setting | Value | Notes |
|---|---|---|
| `application/config/name` | `"CHRONICLES OF ETHERIA"` | Verified |
| `application/config/features` | `PackedStringArray("4.8", "Forward Plus")` | Targets Godot 4.8 Forward+ |
| `application/run/main_scene` | `"res://scenes/ui/login/login_screen.tscn"` | Points to active login screen (note: legacy `phase0_validate.gd`/`phase1_validate.gd` still assert `res://scenes/main/main.tscn`) |
| `autoload/NetworkManager` | `"*res://scripts/networking/network_manager.gd"` | Verified valid path |
| `display/window/size/viewport_width` | `1280` | 16:9 baseline (required by existing `phase0_validate.gd`) |
| `display/window/size/viewport_height` | `720` | 16:9 baseline (required by existing `phase0_validate.gd`) |
| `display/window/stretch/mode` | `"canvas_items"` | Crisp scalable UI across 1280×720, 1366×768, 1600×900, 1920×1080 |
| `display/window/stretch/aspect` | `"expand"` | Prevents clipping/letterboxing on resizable windows |
| `rendering/anti_aliasing/quality/msaa_3d` | `1` (2× MSAA) | Balanced quality/cost on Apple Silicon |
| `rendering/environment/defaults/default_clear_color` | `Color(0.05, 0.06, 0.09, 1)` | Matches dark-fantasy palette |
| `importer_defaults/texture` | `mipmaps/generate = true` | Good for 3D textures (note: disable filtering specifically on pixel-art textures like `LowPolyArena`'s `PixelatedTexture.png`) |

## 2. Renderer Choice Justification (Apple Silicon 16 GB RAM + Future Android)

- **Desktop Baseline: `Forward+` (Metal 4.0 on macOS Apple M5)**
  - Verified working on Apple M5 / 16 GB RAM (`Metal 4.0 - Forward+ - Using Device #0: Apple - Apple M5 (Apple9)`).
  - Delivers high-quality lighting, volumetric-style fog, ACES tonemapping, glow, and MSAA cleanly for stylized 3D KayKit MMORPG worlds at low memory cost.
  - Keep `msaa_3d=1` (2×) globally and avoid expensive SDFGI/VoxelGI/SSIL by default so mid-range PCs and laptops stay smooth.
- **Planned Android Compatibility:**
  - When Android export presets are introduced in a later platform phase, configure the Mobile renderer override (`rendering/renderer/rendering_method.mobile="mobile"`) and simplify shadow cascades / particle counts per device tier.

## 3. Window & Responsive UI Strategy

- Base viewport remains **`1280×720`** (exact 16:9) so existing automated checks remain compatible and smaller laptops render naturally.
- `stretch/mode="canvas_items"` + `stretch/aspect="expand"` ensures the **1920×1080 desktop baseline**, 1600×900, 1366×768, and resized windows scale UI and 3D viewports cleanly without distortion or clipping.
- No hardcoded root screen pixel layouts; use anchors, `MarginContainer`, `HBoxContainer`/`VBoxContainer`, and `size_flags`.

## 4. Physics & Resource Conventions

- **Physics:** Default Godot Physics 3D / Jolt-ready project defaults (`60 Hz` tick rate).
- **Resource Loading:** Use `res://` canonical paths; prefer `preload()` for core shared scripts/themes and `load()` for dynamic/optional assets with explicit null checks.
- **No Unnecessary Config Churn:** `project.godot` was intentionally NOT altered in Phase 0 so existing verified settings and tests remain stable.
