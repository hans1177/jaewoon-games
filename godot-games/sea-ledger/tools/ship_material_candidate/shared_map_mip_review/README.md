# Shared ship map mipmap review (isolated, HOLD for adoption)

Exact reviewed main: `d4f31776f3f93f4837dae0060dd11475be4c87c8`.

## Actual source path, not raw GLTFDocument
- `main.gd:1184–1209` builds PlayerShip from `load(Feel.model(...))`, PackedScene, instantiate, `_fix_roblox_colors`, AABB alignment, and `ship_paint.skin(ship)`. The source GLB is imported in the editor with scene importer. No raw runtime GLTFDocument in this path.
- `sea_battle_view.gd:210,225,312–334` also loads PackedScene and uses Paint.skin; enemies receive worn=1 and non-white dye. Existing gameplay and cosmetics must be preserved.
- `ship_paint.gd:9–35` converts StandardMaterial3D surfaces to ShaderMaterial, unless metallic > .5, emission or dress. It preserves tint/albedo/color but does not preserve imported normal/roughness map fields. Thus simply importing our private PBR model would NOT keep its final PBR finish on the player or battle path. All PBR candidates remain HOLD.
- `ship_skin.gdshader` already requests mipmap/anisotropic on wood and cloth samplers. However, committed four shared map .import sidecars explicitly set mipmaps/generate=false. `project.godot` already sets MSAA enum2 (4x), auto tier1 disables both MSAA and screen-space AA in `main.gd:1526–1535`. Do not add blanket AA; retain current mobile/auto-tier logic.

## Verified minimal config proposal
For the four exact pinned map sidecars in receipt.json, change only **mipmaps/generate=false → true**; also **compress/normal_map=0 → 1** for the two normal maps. Preserve compression mode, dimensions, source WEBPs, existing shader, materials, all geometry, game state, settings and runtime. This is a review proposal, not actual source edits. These textures are shared with other scenes, so regression and import-size review should include architecture as well. No new mandatory CI.

Real Godot 4.3 isolated editor import: each exact source map imports as 512² RGB8 CompressedTexture2D. Before 0 mip levels; after 9 mip levels (excluding base); CPU Image.get_data_size() 786,432→1,048,575 per map; total 3,145,728→4,194,300 bytes (+33.3%). Not GPU memory or FPS. Both imported caravel PackedScenes contain 31 surfaces; imported material roughness+normal textures 0 on original. The sidecar changes do not create PBR themselves.

## Reproduce (manual scratch only)
1. Copy exact source caravel.glb and its .import plus 4 exact map WEBPs and .import files into two separate minimal Godot4.3 project directories under scratch (same relative assets/ships and assets/env). Use project.godot containing gl_compatibility and anti_aliasing/quality/msaa_3d=2. Do not alter root game checkout.
2. In candidate only, apply exact six settings changes described above; validate Git blob IDs before using source.
3. Run Godot4.3 --headless --editor --path <scratch> --import --quit; copy inspect.gd.txt as inspect.gd and run --headless --path <scratch> --script inspect.gd. Both runs exited0.
4. Before adoption: actual same-camera high/low render using the exact main color fix and ship skin shader, architecture spot check, real target mobile performance. The comparison remains pending; raw standalone frigate native filtering evidence cannot prove this actual shader path. No runtime claim.

## Separate future opt-in PBR integration
Require supervisor-approved, hash-pinned vessel and explicit mesh/material role mapping, not name/color inference or arbitrary generic material presence. Preserve existing shader path as default and for legacy assets; no blanket bypass. A neutral player PBR test should retain source StandardMaterial3D per approved surface without mutating shared material; ship-specific dye on verified sail role and worn condition need independently designed and tested equivalent PBR path. Until verified, don't approve enemy/dyed variant or active adoption. Existing `skin` repeat calls already skip ShaderMaterial, so reapply behavior should be addressed separately rather than change silently. Current native PBR review candidate is private, late18C, not 1517; no binary or private links included.
