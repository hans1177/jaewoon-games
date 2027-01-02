# Mounted death knight (existing card `knight`) — review candidate

Source art is existing approved maker body/face/lance/card and exact approved skeleton horse. No new drawings or other unit. All output/reproducibility code is isolated here. Original horse active mesh/skin/texture/material bytes exact (inactive source bufferViews omitted after verification); original 39 bone names unchanged, rider 69 joint names namespaced `rider_` to prevent collision and original inverse-bind matrices copied. Two embedded 2048 atlases, 15,917 triangles total; exact five game clip names plus run. See output receipts for exact source Git IDs.

No compatible pre-existing mounted rider clip exists in exact Sea Ledger human_m. Rider seated IK is newly derived from source sit and relative upper-body pole/hit/death clips, with actual saddle and stirrup targets. This is not a claim of exact mounted motion reuse. Five full horse source local animation tracks are preserved; attack is prefix of actual guard coordinated with existing pole_1. Composite-only death parent ground correction and rider anchor lift are separate from the approved source horse and keep its original local animation tracks. Actual rendered death is still visual HOLD (unseating/occlusion). Source run floor and rein offsets remain reported; no commercial pass or game activation.

## Reproduce
Place exact file names and Git contents from `knight_source.py` under input/. The sibling undead maker common helpers are reused read-only.
```
python3 knight_maker.py
python3 fix_death.py
python3 reset_death.py
python3 compact_knight.py
python3 ../glbcheck.py output/knight.glb --json output/knight_glbcheck.json
python3 audit_knight.py
blender -b -P render_knight.py
```
For native validation copy output/knight.glb into a minimal Godot 4.3 project at res://output/knight.glb; copy native_knight_test.gd to project root; run headless editor import then --script res://native_knight_test.gd. Keep exact main glbcheck source available. Use the generated proof sheets for review; no merge or runtime registration until approved.
