# Skeleton swordsman — five additional source-derived motions (review only)

Director requested the exact current main bones GLB; source at main 8263f46e57ce57b14bb2e22f510d5adb93895aa5 path assets/characters/bones.glb Git cd17b73d02f25b5e27862a24d6bf7542429d5ce2 SHA256 7438e04ffba6cea9974c312f60722be1543163b39a49776268e1292ae1261ce5, 13,176 tris/69 original bones/one embedded atlas. Exact existing motion source human_m.glb from Sea Ledger Git 8c4c5315a13498b591b8ce2ca5f348bae2566304. No new mesh, rig, morph targets, source art, equipment, game behavior or active maker modifications.

Five **new only** animations append data to the original document: old binary prefix (existing skin/geometry/all six prior clip data) byte-exact, original mesh/skin/node/material/image/texture and animation objects exact; no original accessor overwritten.

- attack2: actual source blade_3 overhead (hand >554 mm above head in target rig), retimed 1.3s; source slash2 was measured not overhead.
- clash: actual near-horizontal local neighborhood of source blade_2, 1s closed press/release loop, all input endpoint values exact and sword axis maximum vertical ratio .1925 (about eleven degrees from horizontal). This is a single-character pose loop, NOT actual opposing sword collision or automated battle integration. Runtime may need game-side loop configuration (not changed).
- knockdown: existing source knock_down retimed .9s.
- getup: existing source get_up retimed 1.4s.
- death2: alternate existing die_front staged fall, head/neck phase lead, then torso/legs; 1.6s duration, last .3s exact hold. Existing contiguous skin means physical separation of bones cannot be represented without changing mesh/rig. Approximate staged collapse only, no gore. Actual initial prone pose was supported by forearm and shin armor with torso 111mm off floor. One bounded late pose adjustment (five joint world rotations ±5°, neck +15° blended .85–1.3s only) improved final skull lowest 81→14.7mm and feet 68/56→5.3/7.6mm. Torso/pelvis remain around 87–88mm above floor because rigid original armor supports the body, explicit visual HOLD. No other new animation payload changed.

Exact emitted GLB independent 120Hz midpoint audit 749 samples: all five local joint angular steps <=29.990003 degrees per 1/30s. Minimum actual geometry Y: attack2 -7.16mm, knockdown -.44mm, getup +2.86mm, death2 +3.15mm, clash +3.97mm. Source attack2 overhead step may raise lowest foot ~101mm; falling and getup naturally lift feet during poses. Ground correction modifies only new pelvis Y curves. These are actual skin samples, not collision simulation. Director visual/contact review required; no claim of commercial acceptance.

Exact main glbcheck structural PASS. Actual Godot4.3 all eleven clips no failures; native import warning/errors none. Actual source-derived new action full-body front/side/rear/45-degree renders, death2 progression side, and before/after death end comparison. The four nondeath new action proof images are reused only from byte-identical initial 4-clip payloads, explicitly independently verified; final death2 images rendered from final asset.

## Reproduce

Retrieve exact main as `bones_main.glb`, exact human source `../soul-work/input/human_m.glb` (or change source path to same verified hash). Keep included `death2_settle_probe.json` for bounded late pose parameters. Run `python3 bones_actions.py`, then `python3 audit_bones_actions.py`. Source SHA identities are enforced. Independent deterministic rerun output matches bytes. Final candidate: `output/bones_actions_candidate.glb` Git9fde5d6e792e8658ece00918bcebce1974a4216a SHA243719fd77787d156ed7603ce52698bab93df0f4da8c7876c89c287b7b8a9a96. Director review only; original main unchanged, no game registration or merge.
