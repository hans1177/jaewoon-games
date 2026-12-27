# Nau V8b deck-only material detail review

Optional visual refinement of prior exact portable draft **#22333**, head `4e0e3ecc9c002048d0990f8de2f9e14e498f2c67`; do not apply to a different candidate silently. Original active main asset `godot-games/sea-ledger/assets/ships/nau.glb` verified Git blob `60137f66a714cf94f1c4724e96ee169bc8d81cae` (SHA256 `81bfe72c9ed7548d1a2389eadff7189534fc9ee2a35118de0d7f1c8b814e11ab`). Existing portable GLB SHA256 `4852d26e04c983cf515f42e3b932b31473ba32562e2f40a9022d9d64a744b313`; exact geometry/material source recipe in #22333. No raw GLB, raster maps, game runtime or CI duplicated here.

## Scope and comparison
- Verified existing separate `nau_deck_surface_uv_islands` role 4 only: 263 triangles, 207 GPU vertices; 239 source triangles with upward normal >0.8 cover 131.0322m² out of 131.28171m² (99.81%). Bounds source coordinates x±3.49, z±11, Y5.70–8.60. This is an isolated **partial verified deck partition**, not the unknown combined body.
- Existing CC0 Poly Haven wood_planks_grey map (five aligned timber boards per tile), embedded source atlas and all other texture inputs retained. Art-scale remaps across-beam grain from .138m impression to ~.30m; source texture phases vary per board, local optical longitudinal caulk is aligned to existing tile seams. Staggered 2.55–3.10m optical butt joins, restrained board-tone and roughness variation; central contact polish subtly changes roughness, not arbitrary grime. These are plausible visual scales, not historical measured timber lengths. No displacement, alpha holes, geometry, anchors, collisions, wind or movement changes.
- Default off. The isolated adapter assigns deck_plank_detail only to verified role4, all other roles unchanged. Optional review camera only; no game graphics policy changes.
- V8 first actual native render explicitly **HOLD**: bright source deck washed out longitudinal seams, leaving disconnected dash-like butt joints. V8b actual render shows visibly continuous longitudinal boards and staggered joins. Same camera, model, light, shadows on, all geometry visible. Remaining source hull/material style and lighting still stylized; no commercial or actual gameplay approval claimed.
- Native Godot4.3 official: 14 meshes, 17 surfaces, 21,654 triangles, source position/UV/offsets exact within import tolerance (position max7.1e-15m / UV0 / normal max0.00012535), optical toggle active on 1/13 assigned surfaces. 900×585 actual screenshots, 60,467 changed pixels >8, screen bbox x44–900/y152–366; bottom 185 rows pixel-identical. Receipt includes exact PNG SHA256 and scope.
- The patch was checked and applied in isolated source verification; generated three file bytes matched actual tested fixture 3/3. Patch SHA256 `09e309e2de04cd5d2628424b6bbb08a55c127a9a4f380b633e874210fe63ded5`. No new CI or automated approval.

## Reproduce (private review fixture only)
1. Retrieve exact #22333 review source and public pinned CC0/source map inputs using its existing README/prepare recipe. Before applying, verify the three original Git blobs:
   - nau_v7m_review.gdshader `6f680e7fce61e5574f76843cc2fd9b5ad545cdb8`
   - nau_material_adapter.gd `f01b371b4c3262c24d3281cf4880d9eb8c9d9c93`
   - review.gd `52d0e31f248cde86c61eda64e4aedd3895f03c4d`
2. From repository root, `git apply --check <this-folder>/deck_detail.patch`; apply in a separate review checkout, not production. Existing fixture project under tools/nau_v7m_portable_review.
3. Open that isolated path with Godot 4.3 official compatibility renderer. Baseline args `-- after cloth_back shadow deck_view`; candidate args append `deck_detail`. Both 900×585, same scene settings. Do not use `deck_inspect` for direct comparison; that optional analysis-only visibility mode can hide sails.
4. Inspect native screenshots and device performance before any future approval. This patch intentionally remains source-only and independent of game runtime.
