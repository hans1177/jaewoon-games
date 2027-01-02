# Three Act War / undead maker — bones review candidate

This isolated tool builds the first skeleton soldier only. No main game, arena, character maker, asset registry, runtime or APK changes. This is a technical candidate, **not commercial-quality visual approval**. Do not activate or proceed to other undead units without approval.

## Exact inputs (do not redraw)
Copy the existing repository assets into an input/ folder:
- Sea Ledger skeleton_pirate.glb, blob 2837b320023fc9c7a2a93c872f311fd4d0f5e010 (17,040 triangles, 69 joints, no motion).
- Sea Ledger skeleton_pirate_skin.jpg, blob 1710c638eada4a2d00cbd5f2f13ac77ee8b0e99c.
- Sea Ledger human_m.glb, blob 8c4c5315a13498b591b8ce2ca5f348bae2566304.
- Existing Three Act War bones.png, blob e8a4186e60679aa345d52f0bcb34b31f04e7cd8e.
- Existing Three Act War bones_face.png, blob d650ca76b72927e4ffcea22917fa50f3fd694bef.
The maker checks all Git blob digests and fails on mismatches. The source sword illustration is part of bones.png; no substitute art is drawn. The source model’s original 69 joint names/local rests/inverse binds and left hand source geometry/weights are retained. The pirate head and clothing geometry are replaced with a source-image projected sculpted skull shell, discrete ribs, open waist, metal armor and teal fabric. This is direct low-poly reconstruction, not a high-poly sculpt/decimation bake. Atlas uses original source crops without external image generation.

## Reproduce
Python 3 with numpy, scipy, Pillow; Blender 4.3.2; Godot 4.3 stable.
```
python undead_maker.py
python validate_bones.py
python audit_pose_clearance.py
# Optional comparison requires the exact V4 baseline bones.glb and bones_views.jpg in baseline/.
python measure_silhouette.py
blender -b --python render_bones.py
python make_contact_sheets.py
```
For native Godot testing, copy project.godot, native_test.gd and output/bones.glb into an independent temporary Godot project. Never remove .gdignore in the parent game tree. Run:
```
godot --headless --editor --import --path .
godot --headless --script native_test.gd --path .
```
Native proof records exact 4 clip names. Rotations and timestamps are exact original data; pelvis motion alone is height-scaled and vertically corrected. Run airborne periods are kept. No authored finger animation is available; fingers are statically fitted in rest and travel with source bones.

## Outputs
- bones.glb (13,176 triangles, 69 joints, 1 material, 1 embedded 2048 square atlas).
- bones_views.jpg: 12 actual Blender renders, idle/walk/attack × front/side/rear/45.
- bones_face_views.jpg: 3 actual face closeups.
- bones_vs_art.jpg: original concept crops and actual rendered model at comparable displayed character scale (pose differs).
- bones_receipt.json: region budgets and ground sampling.
- bones_exact_verification.json: exact rest/inverse bind and source rotation verification.
- bones_native_godot43.json / bones_native_blender.json: native results.
- bones_pose_clearance.json: approximate blade–head nearest vertex distances, not a collision solver.
- visual_review.md: observed limitations and explicit HOLD.

## V5 source silhouette revision (review only)
Exact V4 baseline GLB blob 8da53ea523b18da3f3e1ab68e6ca3b366aa9f3d8 is retained in earlier commit de292e41dfc6f3644abec714a7dbe5974289e25e. This revision expands layered pauldrons, convex chest/back plates, hip plates, leather belt, teal scarf and drape, greaves and boots using local UV crops from unchanged bones.png. No face skull geometry replacement beyond V4; helmet guards rounded. Redundant ring geometry was removed (13,140 preliminary → 12,732 final triangles). Armor allocation 4,906 exceeds initial 4,000 planning target, total remains <15,000; detailed skull and hands were not sacrificed. Other budgets unchanged. One embedded 2048 texture/material remain.

- bones_before_after.jpg: unchanged source art plus actual previous V4 and V5 idle renders, identical camera and scale.
- bones_silhouette_metrics.json: ten manually observed source front/side pixel landmark measurements, compared to exact dominant-bone regional rest geometry bounds; 9/10 closer, mean normalized absolute error .05998 → .02708. These are approximate proportional guides, not silhouette IoU or pose-matched render fit.
- The prior V4 remains recoverable via exact commit. V5 is an improvement candidate, still HOLD.

## V6 — third refinement, reusable maker improvement (review only)
Exact V5 starting GLB blob 12da0e0b62452ebb9bc709b39d1b5961c9a8f698 at PR head f5a61fad8f5d3e1ca335aeed23d4a214928a4119, unchanged source originals.
Claude's suggested bone_head_lite.glb Git34733201f25ffec970df262211544ddd104edc93, props/bone_head.json Git35b1084cbba28f38d6af9b9eda50ac41d6baddb8 were inspected exactly. Native 480-face visual hull has a doubled eye texture visible in front/45 and planar jaw. Whole head substitution rejected, preserving the earlier sculpted skull. The source art is projected onto a continuous attached center crest, V brim, cheek and nape guards instead.

### Reusable code, same original CLI
- art_projection.py: configurable front/side/rear source boxes, semantic masks for skin/teal/backdrop occlusion, nearest *existing source* pixel replacement, atlas packing/UV per triangle and directional assignment. All 5,070 armor triangles projected; 16 semantic regions/80 crops. Actual source art pixels remain unchanged on disk. Region coordinates and mask assumptions must be supplied for new units; not universal art detection.
- undead_maker.py: reusable convex multi-ring plate, continuous crest, projection helper, source skin/rig binding, exact relative source motion and ground checks, unused vertex compaction, small cap topology improvement. Armor shape/anatomy and source landmarks remain skeleton-specific; no claim all characters automated.
- maker_qa.py: mesh validity, tiny faces, quantization diagnostics, projection coverage and optional byte-exact second build; final deterministic GLB and receipt PASS.
- native_test.gd + audit_native_lods.py: actual Godot4.3 default generate_lods, serialize exact imported ArrayMesh, verify generated index buffers and import warning. Final native 3 LOD levels (5,184 / 2,590 / 1,296 faces), invalid/degenerate indices 0, non-finite-normal warning count 0. Visual LOD approval remains separate.
- render_bones.py: bright gray studio, same camera, optional --model / --output / --idle-only / --skip-face; 12 actual motion renders and 3 close-up renders. Same-light V5 baseline comparison supported.
- measure_silhouette.py: unchanged source landmarks and V5/V6 rest-region comparison; 3/10 closer, mean error .02708→.02917. Specific crest/armor texture/layer detail improved; generic dimensional score not claimed improved. 
- audit_pose_clearance.py: sampled blade/head vertex separation, not full mesh collision.

Commands:
```
python undead_maker.py
python validate_bones.py
python maker_qa.py --rerun
python audit_pose_clearance.py
python measure_silhouette.py  # needs exact V5 baseline/bones.glb
blender -b --python render_bones.py
blender -b --python render_bones.py -- --model baseline/bones.glb --output baseline/bright --idle-only --skip-face
python make_contact_sheets.py
```
For optional supplied-head inspection place exact bone_head_lite.glb and bone_head.json in input/ (not needed to build final character), run Blender inspect_supplied_head.py. Native Godot isolated project uses original import default, native_test.gd saves output/bones_native_probe.tres; then run:
```
python audit_native_lods.py --mesh isolated/output/bones_native_probe.tres --import-config isolated/output/bones.glb.import --import-log output/bones_native_import.log --glb output/bones.glb --output output/bones_native_lods.json
```
This is a draft proof, not game registration. Total 12,896 faces, armor 5,070 above 4,000 soft allocation but total below15k. Current final visual HOLD. No change outside undead_maker; no new undead units.

## V7 — three conditional-PASS repairs from board comment 8303756799
Exact V6 predecessor PR head f4ec7ff01dd5e4fb0a39096e8c0515721fd0c82c, GLB Git 4da33ede77fbb3ef5c2d992f1d583ac9ad8adf7c. Only this undead maker. Three requested fixes implemented: thicker connected cervical shaft with closed neck-weighted raised teal collar, source-estimated forearm/thigh/upperarm diameters with slightly darker local original art albedo, closed medial shoulder caps and bounded medial taper. Source-aware repeatable parameters in repair_config.py; no new original art, same 16-region / 80 semantic source crop projector. Skull/boots/hand source and rig/animations remain unchanged. 13,176 total triangles, 5,350 armor, 3,532 body, 2,688 head, 1,456 hands, 150 prop, one 2048-material atlas. All 69 source joint names/rest/inverse binds and 9,234 rotation keys exact. Geometry/maker rerun deterministic. The historical V5/V6 silhouette result is retained at prior commit; current bones_silhouette_metrics.json compares V6/V7, but the acceptance metrics are the targeted repairs.

### Final QA
```
python undead_maker.py
python validate_bones.py
python maker_qa.py --rerun
python audit_repairs.py
python audit_pose_clearance.py
```
audit_repairs.py measures actual source-target shaft diameters and pose skinning at 31 time samples/clip, checks collar vertices inside skull shell via ray parity, verifies watertight medial caps after positional seam welding, and tests non-coplanar edge/triangle crossing at 11 samples/clip. It records residuals; not a continuous collision solver. 
Repeat the bounded medial-face search without touching source or default output:
```
python undead_maker.py --diagnostic-unshifted --output /tmp/bones-unshifted
python optimize_shoulder_clearance.py --model /tmp/bones-unshifted/bones.glb --receipt /tmp/bones-unshifted/bones_receipt.json --output /tmp/bones-search.json
python audit_medial_invariance.py --unshifted /tmp/bones-unshifted/bones.glb
```
Selected 65mm taper on both sides, fading to zero at outer +70mm. The search includes 5 original pose time samples each motion; full 11-frame crossing audit separate. Exact final geometry 12,184 non-shoulder faces unchanged from unshifted candidate; 1,790 outer vertex occurrences fixed, 1,186 medial occurrences changed only. 
- bones_repair_audit.json: before/after local geometry, meaningful pose and collision metrics; shoulder/chest cross-pairs reduced 11,130→10,008, residual shoulder/forearm overlap persists (1,151→1,181 total; new caps themselves 0).
- bones_shoulder_search.json and bones_medial_invariance.json: bounded search and exact exterior preservation.
- bones_repair_neck.jpg, bones_repair_limbs.jpg, bones_repair_shoulder.jpg: 6 actual same-camera V6/V7 closeup pairs.
- bones_repair_render_v6.json / bones_repair_render_v7.json: real source-motion frame/camera proof.
- bones_before_after.jpg: original source and exact native V6/V7 bright three-view comparisons; bones_views.jpg and bones_face_views.jpg are actual V7 12+3 renders.
- Godot 4.3 native default LOD generation true, 3 actual levels 5,472 / 2,734 / 1,368 triangles, non-finite-normal warning0, invalid/degenerate triangle indices0. Base model and 4 motions pass. LOD visual approval separately HOLD.

Optional closeups reproduce:
```
blender -b --python render_bones.py -- --model baseline/bones.glb --output baseline/closeups --repair-closeups
blender -b --python render_bones.py -- --model output/bones.glb --output final-closeups --repair-closeups
blender -b --python render_bones.py
python make_contact_sheets.py
```
baseline/bones.glb and baseline/bones_views.jpg from exact V6 PR source. Review condition repaired, but residual source motion armor contact means human/Claude review required; no commercial-ready approval. No new horse/archer/ghoul and no live activation or merge.
