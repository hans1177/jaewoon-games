# bone_shield / 해골방패병 — review-only actual character
Only existing card ID `bone_shield` is implemented here. No non-card unit, original drawing, game/runtime or other maker changed. Prior final-approved skeleton and archer structural GLBs remain byte exact.

## Exact inputs and role
- Existing approved body `art/characters/bone_shield.png` Git f5e97f7922e7a09f5407833f9efd8ed96f1f0268; shared skull face d650ca76b72927e4ffcea22917fa50f3fd694bef; approved 3-view round engraved shield source b1f75baef3129dd0196bee3082de52cd32381773 and source receipt a36e6574ca94ee353e800debe79494b3ad327f2c. Existing card art 675b899f6ffbdcb185bd3f73e230a23ef6f7ef84. No new paintings. Source-approved shared sword from exact final skeleton reference.
- Sea Ledger exact source 69-bone rig skeleton_pirate.glb Git 2837b320023fc9c7a2a93c872f311fd4d0f5e010 and exact human_m.glb motion Git 8c4c5315a13498b591b8ce2ca5f348bae2566304. Source `human.gd` Git 24f0ef53c5de14d8a59eaf63a02f47060cc7c48a explicitly mounts shield to lowerarm_l, forearm-axis projected outward +X, at 62% along forearm, and source `arm_shield.glb` Git 0f7852740dffa059fbeb501cc4a050b4ddb58400 supplies reference radius/orientation. Round shield gives existing three-view art exact front/rear/edge pixels, closed convex disc, and source-family visual forearm and hand straps.
- Source shield-family exact body rotations:
  - idle ← idle_shield
  - walk ← walk_shield
  - run ← run_shield
  - block ← block_shield (not shield_guard)
  - attack ← shield_2, selected after comparing actual shield_1/2/3 for body/plate clearance.
  Original 13,414 rotation-key values and times identical. Only pelvis height grounding is corrected per source rig height and frame. Equipment node transforms and flexible visual grip straps are not gameplay or physical weapon design.
- Source-specific appearance: wide kettle helmet, three shoulder lamellae, diagonal teal scarf, two rectangular buckle belts, hanging rear cloth joined at pelvis, closed game-visual left grip and approved shared right sword. Exact shared bone/face art. Single 2048 atlas and one material. Source front shoulder width/height .473 vs actual neutral .411 (87% of source); armor remains slimmer, eye/helmet shading/detail are not commercial-grade visual signoff.

## Reproduce
Copy exact input files named in `shield_source.py` from existing repository paths and prior approved structural models into local `input/`. Shared Mesh/Writer, region projector and repair_config from parent undead_maker. Copy exact main `tools/character_maker/glbcheck.py` Git ebb0bb488ba6999c9fa3e663bdab3fd605f5c669 as a local read-only checker (not duplicated in this PR). Run:
```
python bone_shield_maker.py --input input --output output
python refine_shield_mount.py output/bone_shield.glb output/bone_shield_refined.glb
python finalize_shield_receipt.py output
python validate_mount_refinement.py
python validate_shield.py
python3 glbcheck.py output/bone_shield.glb --json output/bone_shield_glbcheck.json
python audit_shield_collision.py 81
python audit_shield_collision.py 121
```
Use isolated Godot4.3 project with candidate alias `output/bone_shield.glb`, run `native_shield_test.gd` then prior audit_native_lods.py. Render actual GLB via `render_shield.py`, then body-only diagnostic (--body-only) for source silhouette comparison, `make_shield_sheets.py`. Diagnostic body views hide only separate plate/straps; original GLB unchanged. Actual game-distance 15 motion views, 3 face views, and 3 neutral diagnostic views in review sheets.

## Review limitations
This is an actual game model **not visual or gameplay approval**. Native and exact structural checklist separate from actual disc/body intersections. Native Godot 4.3 import / 69 bones / 5 motion clips / LOD3 / 0 non-finite normal warnings. Visual grip and forearm attachment checked across 81 source-pose times each. Existing body motion and card identity retained. Source armor likeness, silhouette, shielding across unsampled phases and complete gameplay registration remain separate review gates. No merge or runtime registration.

## Final visual mount micro-refinement
The unrefined base generation is Git 96420d6818afcc485e6152de21bc11509407dcf7. Its 81-point triangle audit had block 4 and attack 7 frames with disc/body crossings. One bounded equipment-node-only micro correction reduces those to 0 at all 81 actual source sample times per clip; intended forearm strap/body crossings persist at every sampled time, no source bone/mesh/material/texture changed. Block additional twist never exceeds 7° and radial shift zero; attack additional radial shift <=12mm and angle changes <=7°. Final GLB Git 889667592d88349af2c229caef0183a0e9b5b9cb, SHA-256 e1fdac346470f5d984164f1217c2db94b8bef0082db4748340a689dae6dbb4aa. See both independent sampling reports; any remaining off-grid/coplanar/unsampled crossings are not certified. The inherited source visual shape differs from original (13% narrower shoulders, some angular armor and broad helmet brim). VISUAL HOLD pending supervisor; no runtime integration.

Independent 121-time non-coplanar triangle audit: idle/walk/run/block each 0/121 disc-body crossings; attack 1/121 at source time 1.2125s, 4 intersecting triangle pairs. All five clip forearm-band intended contacts 121/121. This single attack phase remains **ATTACK VISUAL/INTERFERENCE HOLD**; do not declare all-time collision-free. Dense boot contact sampled from exact source: idle 3.98–4.00mm; walk 1.90–6.60mm; run -0.55–54.32mm (retained airborne phases); block 3.73–4.03mm; attack 2.22–4.52mm. Exact main checker structural pass, Godot4.3 actual native pass and body LOD3, warning zero. Visual hold remains for source shoulder-width mismatch and stylized texture/occlusion; no game registration.
