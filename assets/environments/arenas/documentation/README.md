# Low Poly Arena — Import Documentation

## Pack identity

| Field | Value |
|---|---|
| Pack name | Low Poly Arena |
| Author / source | de-alpe-game-art.itch.io (as stated in bundled `ReadMe.txt`) |
| Original archive | `assets/LowPolyArena.zip` (unchanged) |
| Archive SHA-256 | `bc7f3548077f30a01e2f995f827687b2342db94a3925d5fe1cb9c154b841e352` |
| License | **Unverified** — no license file or license terms are included in the ZIP or `ReadMe.txt`. Do not assume redistribution/commercial rights until the original store page or author confirms them. |

## Original pack contents (verified from ZIP)

```
LowPolyArena/
├── Models/
│   ├── LowPolyArena.fbx      71,212 bytes    Kaydara FBX 7400
│   └── LowPolyArena.glb     171,252 bytes    glTF 2.0 binary
├── PixelatedTexture.png          120 bytes    3×4 RGBA palette texture
├── ReadMe.txt
└── Screenshots/
    ├── Door.png             1,956,952 bytes    1861×1080 RGBA
    ├── InsideView.png       2,182,794 bytes    1920×1080 RGBA
    └── TopView.png          2,249,588 bytes    1920×1080 RGBA
```

ZIP integrity check (`unzip -t`): no errors.

## Organised project layout

```
assets/environments/arenas/
├── source/
│   └── LowPolyArena/              Exact original extraction (archival)
│       ├── .gdignore              Keeps Godot from double-importing raw source
│       ├── Models/                Original GLB + FBX
│       ├── PixelatedTexture.png
│       ├── ReadMe.txt
│       └── Screenshots/
├── models/
│   ├── LowPolyArena.glb           Godot-facing canonical model
│   └── LowPolyArena_Texture.png   Extracted embedded GLB texture (Godot-generated)
├── textures/
│   └── PixelatedTexture.png       External palette texture
├── materials/
│   └── lowpoly_arena_material.tres
└── documentation/
    └── README.md                  This file
```

The original archive remains untouched at `assets/LowPolyArena.zip`. Raw extracted files are archived under `source/` and ignored by Godot via `.gdignore`; the canonical Godot model, texture, material, and docs are outside `source/`.

## Model facts (verified from LowPolyArena.glb)

- **Engine generator:** Khronos glTF Blender I/O v1.7.33; glTF 2.0 binary; no extensions, skins, or animations.
- **Scene hierarchy:** one root `LowPolyArena` containing three `MeshInstance3D` nodes:
  - `Arena` — mesh `Cylinder`: 2,676 vertices / 1,552 triangles, 1 material.
  - `Doors` — mesh `Cube.002`: 296 vertices / 152 triangles, 1 material; node scale `0.683504`; meshes along the ±Z sides of the arena.
  - `Flags` — mesh `Cylinder.002`: 1,792 vertices / 928 triangles, 1 material; node rotated about −14° around Y.
- **Total geometry:** 4,764 vertices, 2,632 triangles, 3 mesh surfaces, 1 material.
- **Attributes:** `POSITION`, `NORMAL`, `TEXCOORD_0` on every primitive.
- **Material (inside GLB):** one double-sided PBR material named `Material`, metallic `0.0`, roughness `1.0`, base color texture = embedded 3×4 PNG.
- **Embedded texture:** byte-identical to the external `PixelatedTexture.png` (SHA-256 `a3e26972b3099fe682b03667ec64f6a663b3d52c1d43069c5525995fd6bc1748`).
- **Texture sampler in GLB:** `magFilter=9728` (NEAREST), `minFilter=9984` (NEAREST_MIPMAP_NEAREST). Godot imports this material as `texture_filter = 2` (`NEAREST_WITH_MIPMAPS`), preserving nearest-texel sampling.
- **Dimensions (GLB local space):** `Arena` bounds X/Z `±24.93 m`, Y `-1.0..11.93 m`; `Flags` reach Y `≈19.71 m` after node rotation. Authored at roughly real-world metres, centered at the origin, +Y up, principal entrances along ±Z.

### Palette texture

`PixelatedTexture.png` is a 3×4, 8-bit RGBA PNG (120 bytes) with 12 opaque colors: background/building golds and browns, grays, red, yellow, and black. All alpha values are 255. UVs across all three meshes span only small palette-cell regions; preserve nearest-neighbor sampling.

## ReadMe instruction and material setup

Bundled `ReadMe.txt` states:

> The model only needs a single material with the provided texture as color map. BE SURE TO DISABLE FILTERING WHEN IMPORTING THE TEXTURE INTO YOUR PROJECT!

- The imported GLB material already uses nearest filtering (`NEAREST_WITH_MIPMAPS`) via its embedded sampler and will be used automatically when instancing the GLB.
- `materials/lowpoly_arena_material.tres` is a ready-to-use external `StandardMaterial3D` bound to `textures/PixelatedTexture.png` with `texture_filter = 0` (NEAREST, no filtering), double-sided culling, metallic `0.0`, roughness `1.0`, for manual material override or reuse.

## FBX status

- `LowPolyArena.fbx` (FBX 7400) is preserved in `source/` only.
- A probe import in an isolated Godot 4.8 project showed the FBX references an external `Texture.png` that is not included in the pack (the pack only ships `PixelatedTexture.png`), producing missing-resource errors/warnings.
- The GLB is the canonical Godot asset: it is native glTF 2.0, includes the correct embedded texture, and imports cleanly. The FBX is not imported into the project to avoid missing-texture errors and duplicate geometry.

## Godot import notes

- `models/LowPolyArena.glb` imports with default scene importer settings: LOD generation, shadow meshes, tangent generation, embedded image extraction enabled.
- Godot extracts the embedded GLB image to `models/LowPolyArena_Texture.png` on import; this file is generated by Godot and is expected.
- `textures/PixelatedTexture.png` imports as a standard `CompressedTexture2D` (3×4); nearest sampling is controlled by the material (`lowpoly_arena_material.tres`), not by the texture import settings.
- No materials, textures, collisions, lights, or dependencies are missing from the GLB.
- The arena is a single assembled model, not a modular kit; collision meshes are not included and must be authored later in an approved gameplay phase.

## Boundaries

No PvP arena gameplay scene, collision setup, gameplay logic, matchmaking, networking, NPCs, or player changes were created in this asset-import task.
