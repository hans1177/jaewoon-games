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
- bones.glb (12,732 triangles, 69 joints, 1 material, 1 embedded 2048 square atlas).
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
