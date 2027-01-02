# Soul collector — existing card native source review
Review-only candidate for existing soul / 영혼수집가 card. No game or active maker file changes, no new card or rule. Existing soul role has range 4 in current card data and normal ranged support-row behavior. All art is existing approved repository input (body three-view, shared skeleton face, card, isolated lantern three-view). Source hashes are checked before build.

## Candidate
output/soul.glb V2, 15,574 triangles, one 2048 RGB atlas/material, original 69 skeleton joint nodes, rest hierarchy and inverse binds. Native Godot 4.3 exact checker, six source-derived motions:
- idle = idle_b
- walk = walk
- run = run
- attack = give (left hand presents; right hand carries lantern, no sword/bow relabel)
- hit = hit
- death = die_back

All source rotation arrays and animation key times exactly retained, pelvis translation height-scaled and contact-corrected only. No new combat rule/effect. Lantern is an actual ornamented cyan-panel frame with gold ring and chain; its grip geometry is rebuilt using the original hand/finger joint anchors and attached rigidly to right hand. Left-hand bones use selected exact source skeleton geometry and source weights. Original shared skull curved reconstruction, open teal hood and gold rim, layered volumetric robe with weighted skirt, source-specific plate shoulders, neck scarf, chest/hip chains, belt and boots.

V2 corrects V1's material-rim artifact: source gold pixels are isolated by semantic source mask, teal/metal source patches use interior pixels, no triangle crosses distinct packed UV charts (independent actual triangle/atlas audit). Lower trim follows the connected robe perimeter. This is not a new general maker; it is a source-specific model candidate.

## Reproduce
Retrieve the exact files in soul_maker.py:SRC into local input/: soul.png, soul_face.png, soul_lantern.png, soul.webp, skeleton_pirate.glb, skeleton_pirate_skin.jpg, human_m.glb. Existing undead_maker.py, art_projection.py, repair_config.py are read-only sibling dependencies. From this folder: OPENBLAS_NUM_THREADS=1 python3 soul_maker.py, python3 audit_soul.py. Exact current main checker: python3 ../../character_maker/glbcheck.py output/soul.glb --json output/soul_glbcheck.json. Native test minimal Godot project: Godot_v4.3-stable_linux.x86_64 --headless --path . --editor --import, then Godot_v4.3-stable_linux.x86_64 --headless --path . --script res://native_soul.gd. Blender: blender -b -P render_soul.py -- --rest --output output/renders_rest, then blender -b -P render_soul.py -- --output output/renders_motion. Compose actual source/pose evidence with python3 make_soul_sheets.py (V1 comparison was generated against locally preserved initial review frames). No original art is replaced.

## Honest supervisor review
Technical native/structural candidate only. Hood apex is somewhat sharper and cloth/face brighter than approved art under studio illumination. Source rig proportions and exact clips remain unchanged. Source motion gives intentional arm swing and lantern tilting, and right lantern is partially hidden by robe in some views. Measured 366 source-motion pose samples: hand anchor remains within 12.5 mm of hand vertices (not proof signed collision), minimum non-hand body-to-lantern vertex distance reaches 0.79 mm in run, possible contact; lantern remains above floor. Run sole min -1.12 mm. During source death, feet settle above the floor and lantern down-axis can invert; robe touches floor at ~4 mm. No full commercial visual/contact approval or final scene activation. Only director decides registration.
