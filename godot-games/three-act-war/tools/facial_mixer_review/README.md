# Isolated expressive face mixer — review only, basic-face work first

This is a bounded controller/API proof for future character liveliness, not new geometry, a face likeness, an accepted product-quality render, audio, lipsync, game registration or deployment. The user prioritized correcting the neutral/basic face; this controller remains unused by game until future approval. It never touches skeleton, body playback, original clips, rig, material, or imported morph geometry.

## Actual exact inputs and scope
- Capped shield head review candidate SHA256 6f2c38506f5857d83858b72d08f7a41a6568f34a69d4b4ee5b530eed3d8eb19b, prior independently source-mapped/capped expression review GLB (separate rejected V10 head proof). Existing 17 bones and five original animations. Geometry already contains reviewed per-target amplitude reduction (blink .3, brow 1, smile .4, mouth .12); mixer weights use its normalized [0,1] directly—**do not multiply cap factors again**. No claim composite geometry contact/cap validity beyond prior discrete review.
- Neutral CC0 expression proof SHA256 f9ca8f9e1ec8a47058441839065511cb8f99a1a090cf14e31c35208e606e0c3d from exact pinned MH08 CC0 targets; source/evidence [#23478](https://github.com/hans1177/jaewoon-games/pull/23478). These two exact GLBs existed in authorized isolated scratch; no binary duplication committed.
- Original source CC0 assets and license unchanged. Uses Godot public `MeshInstance3D.set_blend_shape_value` API and original independent controller code; no new external assets or code copied.

## Controller
Explicit exact shape-name profile binding, unknown/extra/missing shapes rejected. Four distinct idle/happy/alert/neutral states; cubic smoothstep transition by absolute seconds (0.24s), deterministic irregular six blinks per 16s phase (0.10s close, 0.02 hold, 0.15 reopen; slight right eye delay). Explicit caller jaw input only (0.16s interpolation), no invented speech/audio/phonemes. Each channel clamp [0,1]; conservative shared smile+mouth budget <=1, eye-brow overlap allowance. This is weight budgeting, not a second geometry cap or proof of collision-free facial deformation. Explicit reset returns zero weights. No background activity, autoplay, runtime registration or facial clip rewriting. Avoid running native facial-animation tracks on the same mesh concurrently with this mixer; existing capped shield body tracks do not alter blend weights.

## Actual official Godot 4.3 native tests
Exact input hashes verified; both GLBs imported with 6 correct blend shape names. Test 16s idle/happy/alert/jaw transitions in 30 and 60Hz ticks; events aligned at same absolute timestamps. For both models:
- Maximum sample mismatch on common 30Hz grid: 0.
- Six irregular blinks and full normalized blink weight 1. Maximum per-frame weight jump 0.48148146 at 30Hz, 0.24758518 at 60Hz (fast blink; not a body/vertex displacement).
- No automatic jaw; explicit jaw rises >0.64 and releases to </0.001. Happy smile >0.73; alert brow >0.63. All sampled values finite [0,1], smile+jaw <=1. Reset neutral. Unknown profile/state, NaN jaw, negative dt rejected.
- Actual capped shield walk concurrently plays 60 native 60Hz frames in a model with controller and a separate untouched baseline. Original clock and all 17 bone pose transforms equal each frame. All original five clip track paths/types/keys/times/values/loop/length and 17 rest/name/parent unchanged after test. Neutral expression clip unchanged.
- `FACIAL_MIXER_FAILURES=0`, exit 0; existing Godot dummy render teardown null-mesh warning only. No new facial render was made, per basic-face priority.

Reproduce in isolated scratch: copy two .gd files and project.godot (omit .gdignore); use exact two review GLBs above. `godot4.3 --headless --path /scratch --script test_facial_preview_controller.gd -- /path/to/shield_capped_expression_review.glb /path/to/face_expression_review.glb`. No new CI, main merge, live game or commercial quality claim.
