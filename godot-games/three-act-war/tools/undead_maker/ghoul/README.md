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
