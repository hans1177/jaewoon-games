# CC0 neutral face expression technical proof

**Isolated neutral MH08 source proof only; NOT the revised/rejected shield V10 face.** Body skeleton (17 bones), original five clips, source character, meshes/textures, game, registry, maker pipeline and APK untouched. The exact V10 head mapping after fitting/separation/UV/index changes is not available; this does not pretend that base vertex indices correspond to its baked head. No live face transfer. No commercial likeness approval.

## Exact original rights/source

Official MakeHuman pinned source commit [a8bc2d54ff0ac92e78ff71431b1023eda42bf482](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482).
- `makehuman/data/3dobjs/base.obj`, Git blob d26635e9326e3cca30778fd7b9c00062b03cce09, SHA-256 8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c, 19,158 vertices. This is exactly the existing V10 anatomy basis, independently verified. Do not duplicate base or output GLB in repo.
- Six exact `makehuman/data/targets/expression/units/caucasian/*.target` files included unchanged with original CC0 headers, exact pinned Git blobs. This is the upstream naming for source target family, not a claim about the game's character ethnicity. Use pinned [LICENSE.ASSETS.md](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/LICENSE.ASSETS.md) (included verbatim). No GPL/AGPL implementation/code copied, only explicitly CC0 numeric morph assets.
- eye-left-closure.target — f2024832c3f1ba20dee602aa5c9b6f9837d4969e
- eye-right-closure.target — ce1995bbca64c354d584a5a78bec31ca9bebabfa
- eyebrows-left-down.target — f961f523304949b35cd46476ab7561989a9062f4
- eyebrows-right-down.target — b8ae4adf116118711a10bb3e2ef9b3b582588c42
- mouth-corner-puller.target — d68d7ad1f2b34d63e160a032704fe511279c7f0c
- mouth-open.target — b311ca53b5adc1e1494ab95aafb11b8d9ef76ec5
Only independent source authoring code uses NumPy and glTF. Godot technical method uses official [4.3 blend shape animation type](https://docs.godotengine.org/en/4.3/tutorials/animation/animation_track_types.html) and public CPU [ImporterMesh](https://docs.godotengine.org/en/4.3/classes/class_importermesh.html) API (Godot MIT).

## Verified actual proof

Strict hash, topology (19,158 positions), index range/uniqueness/actual head locality and original group checks. Explicitly extract head/neck and eyes/lashes/tongue/teeth geometry on exact indexed base (no proximity mapping or retopology). 5,042 vertices/9,812 triangles. Existing neutral exact absolute positions except single translation and metres conversion. Morph vertex deltas from actual CC0 target values, recalculated normals, six individually controllable target weights. Lower teeth/tongue retained; only 16 invisible joint markers excluded from mouth-open render, not a new jaw rig.

| Morph | Source rows | Rendered vertices | Max actual movement |
|---|---:|---:|---:|
| blink_left | 186 | 186 | 15.915mm |
| blink_right | 186 | 186 | 15.915mm |
| brow_down_left | 65 | 65 | 6.512mm |
| brow_down_right | 65 | 65 | 6.512mm |
| smile_corner_pull | 781 | 781 | 12.817mm |
| mouth_open | 1344 | 1328 | 38.859mm |

Godot 4.3.stable.official.77dcf97d8 exact GLB import. All six native CPU morph vertex arrays contain finite nonzero displacements, maximums match source. One animation `face_expression_review` has 6 native TYPE_BLEND_SHAPE tracks, length 2.8 sec; test sampled at 0, .18, .8, 1.4, 2.0 and 2.8 sec verified all six expected weights. **FACE_EXPRESSION_FAILURES=0**. The first dummy-renderer array readback failed (renderer lacks morph readback); using official CPU ImporterMesh confirms actual imported arrays, not an ignored error or simulated result. Scratch GLB SHA256 f9ca8f9e1ec8a47058441839065511cb8f99a1a090cf14e31c35208e606e0c3d; no binary model duplicate archived.

Actual Blender render neutral/blink/smile/brow down/mouth open from imported GLB shape weights, same camera, plain neutral clay technical proof, no source character art. Contact sheet SHA256 ec3a048ea2592dcff21f6a101557c93c126c68c2e4110bb28156e955eabc792a, delivered separately. These are facial action units, not a complete phoneme/viseme library, no lipsync or eye-gaze control claim.

## Reproduction in scratch
Copy entire directory to standalone scratch **excluding .gdignore**; obtain exact official base.obj from pinned source (strict hash required). `python build_face_expression.py /path/to/exact/base.obj sources face_expression_review.glb`; `godot4.3 --headless --path . --script native_face.gd -- /path/to/face_expression_review.glb`; optional `blender -b --python render_face.py`. No central permission/gate, runtime registration, CI, or game deployment.
