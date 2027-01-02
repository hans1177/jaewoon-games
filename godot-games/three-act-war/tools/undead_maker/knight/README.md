# Mounted death knight (existing card knight) — supervisor V2 review

Only the approved existing mounted knight unit is in this directory. Exact approved original character/face/prop and mount sources are in knight_source.py. The source horse file, bones, inverse binds, material/texture, 4 untouched active meshes and 5 full local animation track families remain unchanged. Composite-only corrections are documented in the receipt.

Supervisor fixes: source-projected flank/rear armor wrapping the torso; continuous two-segment bit-to-hand reins following neck; idle prop held upright with exact hand-grip geometry; thin open across-boot stirrup loops and old girth lower section reshaped against source rib underside; rider releases reins and dismounts beside the horse, lying rather than remaining seated. Death placement is source-derived, not an original mounted death clip. Walk/run rider rotation channels are compared byte-for-byte in audit_knight_v2.py. All actual motion/ground measurements, technical results and visual sheets are provided for independent supervision; no game registration or merge.

## Reproduce
Place the exact input names / Git objects recorded in knight_source.py under input/. Use the approved sibling undead maker helpers read-only.
```
python3 knight_maker.py
python3 knight_review_v2.py
python3 compact_knight.py
python3 ../glbcheck.py output/knight.glb --json output/knight_glbcheck.json
# For comparative audit supply previous candidate output/knight_v1.glb from PR #23674 head 08f9179d61905b352785cde25869cadf0e7959c8
python3 audit_knight_v2.py
blender -b -P render_knight.py
blender -b -P render_knight.py -- --clip idle --rear
python3 sheets.py
```
Native Godot 4.3 proof: copy output/knight.glb to res://output/knight.glb in a minimal Godot project, copy native_knight_test.gd to project root, run headless editor import then --script res://native_knight_test.gd. The exact source checker is read-only. Older fix_death.py/reset_death.py are retained only for V1 historical reproducibility and must NOT be run in V2 pipeline.
