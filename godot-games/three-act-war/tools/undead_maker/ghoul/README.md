# Existing card Ghoul — source-specific 3D review candidate

Only the existing ghoul card is modeled. Exact approved body/face/card art remains byte-identical. Existing Sea Ledger ghoul GLB supplies all 69 joint names, hierarchy/rest and inverse binds, 1,046 bare hand faces and 700 original claw faces; eleven original 0.08mm-scale claw-tip sliver faces collapse at the exact checker weld scale and only these indices are removed (689 retained). All original hand/claw positions and skin weights are exact. New continuous arms, face/teeth/ears/hair, bare muscles/toes, source-projected teal cowl, wraps and torn tabard reflect this card; no new original art or other units. One embedded 2048 atlas, 12,635 triangles.

Six clips preserve exact human source rotations (38 per clip), source Ghoul's own rig and pelvis delta retarget by runtime scale 1.066. Actual Sea Ledger ghoul CLAW hides weapon props and uses arms=dagger, dagger family. idle=dagger_guard, attack=dagger_2, walk/run/hit direct, death=die_back. A scene parent grounds poses; nothing is written to original files or runtime.

## Reproduce

Retrieve the original assets identified in ghoul_maker.py SOURCES into input/. Shared read-only sibling helpers (undead_maker.py, art_projection.py, repair_config.py) are used.
```
python3 ghoul_maker.py
python3 ghoul_ground.py
python3 audit_ghoul.py
python3 ../../character_maker/glbcheck.py output/ghoul.glb --json output/ghoul_glbcheck.json
blender -b -P render_ghoul.py -- --output renders_final
blender -b -P render_ghoul.py -- --rest --output renders_rest
blender -b -P render_ghoul.py -- --rest --face --output renders_face
blender -b -P render_ghoul.py -- --rest --rear --output renders_rear
python3 sheets_ghoul.py
```
Actual Godot 4.3 minimal native project imports this GLB and plays six exact clip names using native_ghoul_test.gd. Exact main glbcheck Git ebb0bb488ba6999c9fa3e663bdab3fd605f5c669: structural PASS; independent full rebuild byte-exact. The opened-edge metric is 1.54% (ragged garment and original geometry), not a gate.

## Review limitations

V2 is a technical review candidate, NOT commercial approval. Detailed source audit 61 samples/clip shows actual maximum wrist nearest vertex 11.02mm; this is not volumetric intersection proof. Attack claw-tip floor contact -3.91mm across independent sample grid; root height compensation lifts lowest sole up to 79.12mm when tabard/claw meets floor. Death late torso undersurface minimum 71.98mm at final frame, cowl 4mm. Source-specific contact/settling needs refinement prior to game activation. Do not register or merge. 

## V3b contact refinement (preferred review candidate, V2 retained unchanged)

The original V2 GLB is retained at output/ghoul.glb. Run ghoul_contact_v3.py against exact V2, then ghoul_morph_reset.py, and audit_ghoul_v3.py v3b. Output ghoul_v3b.glb is the candidate. The original mesh positions, UV, weights, indices, all 69 joint rests and inverse binds are preserved; the four unaffected clips keep every original source channel, with only zero morph resets added. Attack: source left lowerarm correction bounded at 14 degrees, five local tabard correction shapes, updated ground parent. Death: late thigh -1.17/-0.325 degrees and neck -6.4 degrees, six compressible underbody cloth/hair shapes, adjusted ground parent. No permanent mesh/rig changes.

Actual independent GLB skin+shape key and midpoint audit: attack lowest foot maximum 16.21mm (V2 79.12mm), minimum all geometry -1.55mm. Final death lowest torso 10.37mm (V2 71.98mm), feet 9.995mm, face 10.249mm, cloth/hair 4mm, death sampled minimum overall +3.66mm. Native Godot 4.3 all 6 clips, exact checker PASS. Actual Godot revealed V3 mid-attack→hit retained the tabard shape; V3b adds zero reset weights on idle/walk/run/hit. Native verifies all 11 weights zero after interrupted attack and death→idle, preserving every original track and binary buffer. Deterministic repeat exact. Actual paired front/side/45-degree captures at worst attack and final death, with active animation and shape keys explicitly selected.

Use output/ghoul_v3b.glb SHA d04ab4a154d95e33c30d9cb4a4da685cbfcaf78310805ae8c86f1ce765b2b06e for supervisor review. Existing V2 screenshots are separate as V2 evidence, actual V3b 6 changed-pose renders compare to the equivalent V2 samples. Remaining caveats: attack claws briefly touch floor within ~1.6mm sampled tolerance; other foot lifts as part of original lunge; source death shoulders/arms stay arched, remaining stylized garment overlap and appearance need visual approval. No runtime, main, or merge changes.

## V4 visual revision — separate preferred supervisor review

V3b remains byte-exact at output/ghoul_v3b.glb. The new candidate is output/ghoul_v4_final.glb SHA d1a050e22e80d9da175e7122cc67d716bebc753529644b972449b33b1edc7efe, 15,553 triangles, one 2048 atlas/material, 69 original named bones. From exact V2/V3b run:

```
python3 ghoul_visual_v4.py
python3 ghoul_v4_clearance.py
python3 compact_ghoul_v4.py
python3 audit_ghoul_visual_v4.py
python3 audit_ghoul_visual_texture.py
```

Model uses exact approved RGB art dark-hair foreground masks from front/side/rear, 19 sampled source tip columns per view; curved flattened tapered layered clumps plus rounded underside, not original flat hair box and vertical rods. Connected 360-degree volumetric rag skirt with 3 overlapping closed layers and 13mm inside/outside hem walls replaces separate paper panels. Source-signature teal tabard sits above skirt, belt retains buckle. Source belt normalized height 61.9%; previous 46.4%, candidate 53.2%. Remaining 8.7 percentage point mismatch accepted only as review limitation because original pelvis 1.0m / skeleton height 2.165m is fixed and actual 69 bone rests/animations not changed. Side rag hem minimum .533→.646m. Radial exposed forearm reduction up to 22%, original distal source hand/claw positions, weights and all 689 retained claw faces exact. Visible knees/feet unchanged; hidden thigh region only tapered for garment clearance.

UV contamination root cause: crop vertex samples may be valid but interpolation over source backdrop/skin crossed invalid pixels. Nine complete semantic actual-source patches packed into unused atlas area; every invalid pixel replaced with nearest 2px interior actual art sample before bilinear filtering. Exact embedded atlas barycentric interior audit: old dark skirt bright-neutral 59/1536 (3.84%) and warm skin-like 61/1536 (3.97%) -> both zero/7680; teal panel 9→5 bright-neutral and warm1→0 of432. This is a color heuristic, not categorical proof. No new art.

No original motion or ground track is rewritten. New garment/hair offsets mapped into the existing corrective death morphs; limited deformation fit only on soft cloth/hair avoids prior skirt penetration. Lossless final compaction 9,903,600→5,087,908 bytes eliminates unused historical buffers; source V3b all animation sampler key arrays, original joint nodes and inverse matrices, and final referenced geometry/atlas bytes verified exact. Six-motion regression 367 actual sampled poses: all five nondeath minimum floors exactly V3b; death torso final 10.37mm unchanged, lowest -5.16mm (raised buckle) vs old +3.83mm; actual revised hair/cloth fit minimum +3.70mm. Residual buckle impact contact (~5mm) and source reduced neck/body fidelity remain visual review limitations, not altered game mechanics. Exact checker PASS, Godot4.3 import no warnings/errors and 6 clips with zero failures; native morph reset probe confirms interruption handling; byte-identical independent replay. Actual front/side/back/45-degree source + V3b/V4 visual comparison and three-angle paired death proof included. No merge or runtime activation.
