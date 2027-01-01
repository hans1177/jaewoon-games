# 삼막전쟁 V10 방패병 손가락/Grip 실제 검수 (2027-01-01)

**HOLD, no game registration.** Owner asked for improved hands/fingers. This actual selective procedure uses the exact MakeHuman CC0 neutral mesh from the pinned V10 source bundle and exact existing V10 original GLB. No other game geometry/assets, no arbitrary new character, no body/face or weapon changes. Grip mesh transforms, original source albedo, all other 29 meshes, inverse binds, nodes/skin/animation JSON and original binary prefix were preserved exactly. Before/after PNGs are not duplicated in Git.

## Inputs/reproduction
- Original V10 GLB reference SHA256 cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8; source archive `godot-games/three-act-war/art/review/source-profile-maker/shield_full/shield_v10_repro_source.zip` SHA256 1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55; `mh08.obj` SHA256 8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c, official MakeHuman neutral CC0 source provenance recorded in existing full maker. Original concept SHA a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6.
- These are exact scratch proof scripts, not new game runtime. In a private isolated directory layout:
  - `triwar-retarget-review/shield.glb`: exact original archived candidate;
  - `shield-pbr-actual/wrapped_material_v10.py`: exact member of original source.zip;
  - `shield-hand-actual/`: copy these scripts and exact archive members `mh08.obj, fit_anatomy_v4.py, grip_fit_v5.py, prepare_v10_inputs.py`, original license files.
- Execute in `shield-hand-actual`: `python fit_anatomy_v4.py; python grip_fit_v5.py; python prepare_v10_inputs.py; python fit_hand_v11.py; blender -b -t 8 -P export_hand.py; python merge.py; blender -b -t 8 -P render_contact.py`. Then the bounded actual seating correction: `python seat_v11.py; blender -b -t 8 -P export_seated.py; python merge_seated.py; blender -b -t 8 -P render_seated.py`. Python3.12 NumPy/SciPy; Blender4.3.2 Cycles CPU. No geometry synthesis or replacement of the rest of the character. Both output candidates are review only.

## Observed results
V11 retained exact original CC0 topology, each hand 1655 vertices before UV split, 1643 source quad faces/3286 triangles, original previous hand L984/R985 tris. Distinct source finger segments measured 9.9–23.9mm; most target phalange segment lengths 1.10x, little-finger proximal 1.295 max, thumb 0.995–1.275x. Smooth curve frames instead of previous nearest segment jumps. Existing grip axis and source hand UV/texture retained. Original source mask provides limited close-up pixel resolution; no synthetic upsampling claim.

Actual V11 GLB SHA 37be31f3cb3586f66fc19d965a2463892981bec4f24d8339f8e8c57e22aa71b1. Actual Godot4.3 import 31 mesh,17 bones,5 clips,31 original material surfaces. Five actual Blender evaluated poses (idle0/walk.25/attack.35/attack.60/hit.25): previous sword-handle BVH surface intersection66 pairs/19 hand faces → V11 zero across all; left grip zero. However V11 no vertices within2mm of actual grip, hand visibly loose, so no approval. Self-disjoint surface pair counts fell, but UV seam duplicates may count; not proof of self collision removal.

One follow-up ≤2mm seating pass based on exact actual grip mesh extents (L radius14.000/13.787mm; R ellipse23.000/14.000mm). Source vertices displaced max2mm L205 vertices/R229. Actual seated SHA 83f7345a357bc35ae24994f04dd7beb090e7c667869237042d5c91ffd034f3a1. Five actual pose results L44/R82 vertices within2mm, L0 grip intersections, R4 pairs/2 faces across all (previous66/19). R therefore reintroduced small penetration; no complete fit approval. Actual V11 initial native proof only, seated native not tested. Both still visually lack natural complete grip; no claim commercial quality, do not promote. This proof stops without another reroll or changing existing source/handle/grip.

Actual before/current/seated hand closeups in one delivered review image SHA256 5f01745b5946049e86a452eafd18b9e1847c7b2409f0d999f4dc65eac8ae9e5a; actual Blender CPU, same camera, no generated mockup. Full render and individual SHA recorded in `receipt.json`.

Policy read at exact main 6eb7bb569647c16fdc7978d3570e863424ddd2e4; unchanged locked central files. No runtime, CI, policy, source archive or game registration changes.
