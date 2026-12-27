# Cog and ship_of_line visual sail mask extension — review only

Independent candidate to common draft #22302 (b2c893fe242fa60e904156238ef1cc5690903771; common shader Git blob 5e24579e7087f822aee5be49239f56aac06abad7), exact source manifest #22289 (1d2310211cfe35038bd2e36695904a024bdecf25). No production files changed. Only precise cloth surfaces identified by source node/mesh/primitive/material IDs and topology; other surfaces HOLD. The vessel ID is an existing game design label, not a historical validation. No weapon, vessel physics, navigation or combat function altered.

## Exact source and output

| source | Git blob | source SHA256 | native mesh / triangle count | cloth groups |
|---|---|---|---|---|
| cog.glb | 084e66daae186e7f7c753a74ad57759ca88e18dd | c4dbed5bbeeb8612431e77dec9c063bf03fc7c1c609936cedc021c3d7e02a03e | 39 / 46,385 | 2 square-grid (299 each), 1 fore-aft triangle (210) |
| ship_of_line.glb | 2855a0dedcc459e64472af4645459b7d97322044 | 5a6f710634421d348e691b4d37060306f0767c77959bade003034c372fe39a10 | 36 / 67,537 | 9 square-grid (299 each), 1 fore-aft triangle (210) |

Original four exact cloth primitives had POSITION only; added supplemental COLOR_0, never overwrote COLOR/UV/positions. Exact source JSON reconstructs after removing added mask attributes/accessors/views, all source binary bytes unchanged prefix. Original node/mesh/geometry/material/texture data unchanged. Boundary weld (round to 1e-4 only for mask selection), original mesh positions not rounded. All cloth boundaries anchored, smooth attenuation near original named mast/rigging geometry. No source hull, mast, yard, flag, rope or other material affected.

CPU mirror 49 phases, source mask vertices 808/2901, zero weight 390/1538, anchor displacement 0, calm/reduced 0, peak 0.607180/0.729463 source units at wind strength1; reversal residual 6.90e-6 /7.59e-6 from common shader direction epsilon, not exact vector zero.

Godot 4.3 stable official 77dcf97d8, import compression disabled privately for source and temporary candidate. All 39/36 exact native imported mesh names, material names, transforms and triangle positions/order equal; mismatch 0. Headless dummy mesh-storage emitted parameter `m` null diagnostics; importer emitted existing non-finite LOD warning. No broad zero-error claim. Native actual OpenGL Compatibility Mesa llvmpipe isolated rendering completed, 1280x720. Changed pixels: fresh-aged31641/45422, wind phase26672/38716, reverse28459/40396, reduced_motion vs calm0/0, non-sail-only phase0/0. Diagnostic source hull colors and original sail shape are not commercial final or in-game proof. No actual device/performance assertion.

## Repro
In private scratch directory, copy original two exact GLBs, `cog_line_profiles.json`, `prepare_cog_line_mask.py`. Run Python3/numpy/scipy `python prepare_cog_line_mask.py`; generated GLBs and raw JSON receipt stay scratch, not production. For rendering, use pinned common shader on exact named output cloth surfaces only, same camera and transforms. `reduced_motion` remains a visual option. Do not apply to unrecognized/stale/mixed cloth or non-sail. Supervisor integration/review required.
