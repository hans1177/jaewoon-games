# Undead maker structural repair review, January 2
Reviewer requested exact main `tools/character_maker/glbcheck.py` Git blob **ebb0bb488ba6999c9fa3e663bdab3fd605f5c669** (#23660). This folder contains only read-only checker evidence and narrowly scoped structural candidate models. Existing visually approved skeleton V7 and reviewed archer model are not overwritten or re-registered. No game, maker outside undead_maker, or original art changes.

## Before / after
- Skeleton V7: exact original Git 12f763b641b0d9d56e46a0520729f049c26d8adc; checker 1 floating 64-face rear cloth (22 mm normalized). Structural review candidate Git 72ae5536de0bacb9677acbac3c987055018bcf50, 13,176 triangles, 0 floating fragments, structural PASS.
- Archer: exact original Git c6706dcf29c87e59d663de4f4fa7801dc557e5f9; checker 2 floating fragments: rear cloth 64 faces /22 mm and right hand meshed source fragment 266 faces /28 mm. Candidate Git 965882a547b18089ac161af750f45ee27c23a4f0, 14,156 triangles, 0 floating fragments, structural PASS.
- The rear cloth top band uses the same pelvis bone as the adjacent belt, so only 13 original position vertices moved up to 26mm inward, at y>=.90m. Lower cloth silhouette untouched; 20 existing normals changed only inside cloth component, and all original UV/weight/index data unchanged. 14 intended belt-to-cloth triangle-pair intersections across all 100 sampled poses for each model.
- Archer only: add 96-triangle tapered skeletal wrist collar, preserving all original 266 source right-hand triangles, hand positions, normals, UV/weights, fingers, armor, bow, arrow and quiver. Existing hand wrist was visibly detached in actual native walk/fire, not a false-positive. 100 sampled motion poses: 85–93 intended wrist/forearm triangle pairs; 27–35 wrist/source hand pairs; max added wrist edge ratio 1.2223. These are intended connecting overlaps, not whole-body collision guarantees. Current connector is slightly chunky in closeup; archer aesthetic and pre-existing bow/body proximity are still VISUAL HOLD pending supervisor.
- Actual native Godot 4.3 import, one material / one embedded 2048 texture, 69 original bones, four exact source animation clips; zero import nonfinite normal LOD warnings, three LOD levels. All original animation/accessor bytes, rest/skin/inverse binds and material/texture exact; distinct archer props exact. Both independent reruns result byte exact. No commercial-quality or game integration claim.
- Actual Blender matched before/after cloth/hand closeups: 12 images in two comparison sheets, camera/pose equality asserted. Skeleton's exterior stays unchanged apart from the attachment band. Structural repair candidate is not yet a new supervisor visual sign-off.

## Reproduce
Copy exact frozen original GLBs from previous approved/review paths (`../output/bones.glb`, `../archer/output/bone_archer.glb`) into a local scratch directory named `bones.glb` and `bone_archer.glb`; copy exact main checker `glbcheck.py` by receipt hash above into that directory (unmodified, not committed to avoid duplication). Run:
```
python3 glbcheck.py bones.glb --json bones_glbcheck.json
python3 glbcheck.py bone_archer.glb --json bone_archer_glbcheck.json
python3 diagnose_components.py bones.glb > bones_components.json
python3 diagnose_components.py bone_archer.glb > archer_components.json
python3 repair_structural.py bones.glb bones_components.json bones_structural.glb
python3 repair_structural.py bone_archer.glb archer_components.json bone_archer_structural.glb
python3 glbcheck.py bones_structural.glb --json bones_structural_glbcheck.json
python3 glbcheck.py bone_archer_structural.glb --json bone_archer_structural_glbcheck.json
python3 validate_structural_repair.py
python3 audit_repair_motion.py
```
Render each original/candidate via Blender `render_structural_compare.py -- ROLE VARIANT`, then `make_structural_sheets.py`. Native tests reused exact parent native_test.gd and archer/native_archer_test.gd, original GLB path aliases in separate isolated Godot4.3 projects, native LOD index arrays saved by parent's audit_native_lods.py. File hashes in repair receipts are identity proof.
