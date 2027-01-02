# Main GLB structural checker: exact V11 review

Authorized supervisor review #8305409371, main checker from PR #23660, exact main commit e3bcc3204d0b0f0ceddf667b4d1b6e17437caa39, checker Git blob ebb0bb488ba6999c9fa3e663bdab3fd605f5c669. Main checker unchanged. Literal JSON and stdout saved in output. Models unchanged from draft ddaeab7f0b4a249b074a7a7c2ba1a8b4173b5259. Existing actual Godot4.3 native LOD receipts match both exact SHA256 hashes, LOD9/8, zero invalid/degenerate/warnings; not rerendered or reimported for this read-only evidence-only revision because exact model bits did not change.

| model | triangles/materials/clips | main checker | detached / max stretch | idle/walk/trot/run stretch | floor check |
| --- | --- | --- | --- | --- | --- |
| Knight V11 d5252f4cb1e3186c1d655c875743c7de1504865c | 10971/1/20 | STRUCTURAL PASS | 0 / 0% | 0/0/0/0% | 0 mm |
| Cavalry approved 90cba695e488189bb342a8d9aaaf1d7fad91f208 | 11651/1/20 | STRUCTURAL FAIL, bounded exception | 1 / 2.20% | 0/.72/1.02/1.20% | 0 mm |
| Original Sea Ledger reference b2528b9d8218a2ad1f594d2ba7266f2f7464db33 | 10212/3/20 | STRUCTURAL FAIL | 1 / 2.54% | 0/.81/1.12/1.61% | 0 mm |

### Detached component: internal source mouth, not a floating exterior mesh
The checker uses a 15mm normalized surface sample distance and counts disconnected small components. Independent full three-edge triangle connectivity finds exactly the reported 224 faces; their mesh name is mouth (not mane, face skin, eye or tack). All 180/180 active indexed candidate vertices are inside body at rest via +X ray parity; all have exactly 100% head bone index 7 weight. Current actual minimum sampled distance ~67.95mm (50.13mm normalized to 1.9m); original horse has the same 224-face mouth component, 140/140 vertices inside body, ~72.48mm actual gap (63.01mm normalized). The component is intentionally isolated interior anatomy. Connecting it to an exterior mesh or deleting it simply to fool a structural surface-distance checker would damage source anatomy. The checker itself is not edited and literal FAIL remains in JSON. Rest inside test is not all-motion visibility proof.

### Stretch: genuinely inherited deformation, not an artificial checker-only flag
Same threshold and nine clip-time samples, complete actual indexed edges compared with main checker position-weld representative edges. The worst edges are body pelvis/hips and chest/elbows. Actual indexed results confirm the inherited strain; it is not purely a duplicated/welded-vertex artifact.

| exceptional clip | source checker % | current checker % | actual indexed current % |
|---|---:|---:|---:|
| lie | 2.54 | 2.20 | 2.13 |
| pounce | 2.39 | 2.12 | 2.10 |
| get_up | 2.24 | 1.93 | 1.86 |
| knock_down | 1.77 | 1.57 | 1.52 |
| die | 1.27 | 1.21 | 1.18 |

All five flagged clips retain original source rotation tracks exactly. Pelvis translation differs from initial source rest adaptation; exact changed-channel lists in provenance JSON. These five source animal clips were not among the originally requested idle/walk/run locomotion. Required idle/walk/run meet checker threshold; trot also meets this numeric threshold but is not part of the authorized locomotion approval. All twenty clips are retained, as requested. Global checker continues to report structural FAIL for cavalry; none of the five exceptional clips should be treated as structurally approved. The supervisor's previous visual cavalry PASS is preserved on the exact same bytes. Do not activate nonpassing exceptional actions in game before separate safe, visually and mechanically validated retargeting. No game registration/activation is performed here.

### Reproduce
From tools/mount_maker, use exact main checker path (do not overwrite):

- python3 ../character_maker/glbcheck.py output/cavalry_mount.glb --json output/cavalry_glbcheck.json
- python3 ../character_maker/glbcheck.py output/knight_mount.glb --json output/knight_glbcheck.json
- python3 ../character_maker/glbcheck.py ../../../sea-ledger/assets/beasts/horse.glb --json output/source_horse_glbcheck_reference.json
- PYTHONDONTWRITEBYTECODE=1 python3 glbcheck_diagnostics.py ../character_maker/glbcheck.py

Evidence output/glbcheck_diagnostics.json, glbcheck_provenance.json, cavalry_glbcheck.json, knight_glbcheck.json, source_horse_glbcheck_reference.json, and their logs. This is an evidence-only change to mount_maker.
