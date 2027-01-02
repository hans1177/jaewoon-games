# Existing card Zombie — native source-derived review candidate

Only the existing `zombie` card is modeled. Approved zombie body and face sources are unchanged and exact Git hashes are embedded in `zombie_maker.py`. Original 69-bone Sea Ledger human rig, bind matrices and 6,332 arm/hand triangles (3,634 vertices, exact positions, weights and triangle sets) are used. Existing human mesh is cut away beneath clothing; 576 blended flesh triangles restore continuous uncovered upper arms and wrists, verified with actual native bind views and seam samples. No weapon, no skeletal-head proxy, no new original art or unrelated unit. Source-specific swept hair, cyan eyes, teal forehead band, one right pauldron, dark asymmetric wrappings, layered jagged robe, teal central tabard, leather boots. One embedded 2048 atlas, 15,402 triangles.

Six actual game clips use exact existing source local animation arrays. Sea Ledger has no named zombie or unarmed animation. Actual ogre.gd CLAW hides weapons on ghoul and uses ogres.json arms=dagger, human.gd FAMILY=dagger -> dagger_guard / dagger_1..3. Therefore the source-derived unarmed idle/attack reuse dagger_guard / dagger_1 with open hands and no weapon. Walk/run/hit/die_back exact source local curves; a separate scene root grounds actual skin (including death) without rewriting source local values.

## Reproduce
Place exact approved source files in input/ using SOURCE hashes. Read-only sibling undead_maker.py, art_projection.py, repair_config.py helpers are reused. From this folder:
```
python3 zombie_maker.py
python3 zombie_ground.py
python3 audit_zombie.py
python3 audit_zombie_seams.py
python3 ../../character_maker/glbcheck.py output/zombie.glb --json output/zombie_glbcheck.json
blender -b -P render_zombie.py
blender -b -P render_zombie.py -- --rest --face
blender -b -P render_zombie.py -- --clip idle --rear
blender -b -P render_zombie.py -- --rest
python3 sheets_zombie.py
```
Actual Godot 4.3 proof: import output/zombie.glb in a minimal project, copy native_zombie_test.gd and run headless script. The exact main glbcheck Git ebb0bb488ba6999c9fa3e663bdab3fd605f5c669 was used. Two independent complete builds byte identical. Visual source fidelity, hand/body overlap (nearest vertex not signed volume), and stylistic details await supervisor approval. No game runtime registration, no merge, no ghoul production.
