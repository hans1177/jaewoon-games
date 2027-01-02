# Zombie V7 — review only: targeted visual repair

Original V6 `output/zombie.glb` SHA-256 `123ff1d1f83d1e13820d8f311708bb6a9cb62e2bcf7c8f3e9e769b6a378b3691` retained byte-for-byte. New candidate `output/zombie_v7.glb` SHA-256 `3bbfb1adf7c4c9fe7d4d5ac312c4f3aa2cb4c9c5af2fd783d4a74075aad3469d`, Git `2d16177f2d0db23651cae8f12d8a0b163a3f2bfc`.

Supervisor comment #20742 8311545604 visual requests:
- Rebuilt original uniform vertical hair with irregular curved tapered locks, asymmetric crown, layered jagged nape and compact rounded cap, sampled exact original art.
- Replaced separate paper skirt sheets with three thick connected ragged ring layers, an eased front/back recess that preserves the long teal cloth silhouette, and physically anchored the retained tabard top under the belt (40 vertices only, 40 mm maximum). The skirt layers use mixed existing pelvis/thigh weights with top pelvis anchoring; no rig or animation changes.
- Isolated semantic source crops and exclude neutral background, bright occlusion/skin pixels; sample 1–3 source pixels inward where adequate. Prior bright neutral/bright warm sampled rest vertex counts: boots 52/9→0/0, pants 25/4→0/0, teal tabard 23/0→0/0, rear torso 1/3→0/0. This diagnoses source projection contamination, not a newly drawn skin or broad color filter.
- Replaced flat rear strap panels with curved leather strips 4–9 mm outside the actual 14-edge torso rest surface; original front strap preserved.
- Replaced floating non-pauldron shoulder panels with a fitted torn sleeve tube, preserved right layered pauldron geometry and original source arms/hands.

Technical evidence: 15,926 triangles, one 2048 atlas/material, all 69 named bones and inverse binds exact, all six V6 animation objects and existing binary arrays exact (including ground root and V6 death source correction). All retained death morph positions exact; transferred morph deltas for new skirt only at existing V6 anchor samples. Exact checker PASS; zero detached components. Limited independent 61 samples/clip evaluation of true skin+death morph: all six clip floor minima are exactly unchanged from V6, worst-floor delta 0 mm (no new penetration). Native Godot v4.3 import and six clip verification. Independent replay exact. New file retains exact prior V6 binary prefix so unused old accessors remain; this review candidate is not a final packed/mobile build.

Actual Blender V6/V7 rest matched front, side, rear and 45-degree comparison; V7 idle and late death four views, source comparison. No synthetic screenshot. Remaining visual HOLD: revised hair silhouette is now curved/irregular but source hair coverage/material detail not identical; cloth layered shape and sleeve opening still require supervisor aesthetic confirmation. No claim of commercial grade. No game registration or merge.

Reproduce from exact V6 `output/zombie.glb` plus unchanged approved `input/zombie.png`, `input/zombie_face.png`, `input/human_m.glb` and existing local maker dependencies:
```
python3 zombie_visual_v7.py
python3 ../../character_maker/glbcheck.py output/zombie_v7.glb --json output/zombie_v7_glbcheck.json
blender -b -P render_zombie_v6_compare.py -- --rest --output renders_v6_compare_rest
blender -b -P render_zombie_v7.py -- --rest --output renders_v7final_rest
blender -b -P render_zombie_v7.py -- --clip idle --output renders_v7final_idle
blender -b -P render_zombie_v7.py -- --clip death --output renders_v7final_death
python3 sheets_zombie_v7.py
```

Native LOD caveat: a fresh Godot 4.3 import reproducibly emits one `Ignoring face with non-finite normal in LOD generation` warning, unlike V6 final import. The unchanged native six-clip test completes without errors/failures. Supplemental actual imported base mesh probe: 18,363 imported vertices, 15,926 base triangles, nonfinite positions/normals/faces 0, near-zero-area faces 0, minimum double area 6.49299579436e-7 m² (same V6 minimum on source hand triangles). Headless generated LOD arrays could not be reliably inspected via the dummy rendering server; the supplemental probe has a teardown dummy-storage warning. No LOD toggle or threshold was changed. The warning remains an explicit LOD review HOLD; do not describe native import as warning-free or the candidate as commercial-ready.

Bounded LOD isolation: 16 temporary native GLB imports in scratch (not repository models). Removing hair or tabard clears the warning, removing rags, straps or sleeves does not; each individual isolated group loads without it. This is consistent with full-mesh simplifier remap interaction, not proof a particular base face is invalid. The official Godot 4.3 importer warns after simplified indices are remapped and the newly computed face cross product is zero/nonfinite. Recalculating only 40 tabard-top normals, all 188 tabard normals or all 1,207 hair normals did not clear it. Stable triangle traversal order changes in those groups also failed. No shape or LOD modification accepted; V7 stays exact and LOD HOLD remains. See `output/zombie_v7_lod_isolation.json`.
