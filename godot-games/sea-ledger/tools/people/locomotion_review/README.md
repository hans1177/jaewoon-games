# Original Godot humanoid locomotion producer: measured stance and phase transfer (HOLD)

Source-only optional review tooling. It does not replace the current live Human/BodyLayer, modify any GLB, set new game speed/timing, change 132 original animation clips/69 joints, add a required CI check, or affect combat/other action animations. It calibrates existing original unarmed walk/run for both exact original rigs. Existing BodyLayer already uses ground height and an existing two-link leg solver; this review adds a bounded horizontal stance anchor and phase transfer on top, not a duplicate rig.

```bash
python godot-games/sea-ledger/tools/people/locomotion_review/prepare_review_fixture.py --source /local/compatible/native-project-or-fixture --out /outside-repo/new-review-project --godot /local/Godot_v4.3
```
Requires a compatible local native project/fixture with exact reviewed source files and assets/data/scripts/shaders. The wrapper checks exact canonical Git blob identities (m 8c4c5315..., f 2b7e3ff5..., body_layer aa0fc892..., human 598a2220...), copies into new isolated directory, no symlinks or source writes, native imports, probes 120 phase steps for exact idle/walk/run, generates the contact profile and phase-matching table from actual poses, injects exact scoped **opt-in default false** review hooks in the copied fixture only, and runs comparative native simulation. Run log failures or missing exact asset/anchor remain HOLD. Separate optional native display proof from that copied project:
```bash
/local/Godot_v4.3 --path /outside-repo/new-review-project --script visual_probe.gd
```
Screenshots are actual rendered copy of Human, baseline left/candidate right, not game screenshots or proof of phone playback. A normal visual environment is required. Real native model assets are never downloaded by the tool.

The contact classifier derives periodic weight from backward local ankle velocity aligned with the native clip's gait speed plus low ankle height; raw ball height is measured as separate proxy. The transfer table matches actual foot/ball/calf/pelvis positions and support-side phase of old/new loops, not simply equal normalized phase. Anchor is world XZ, capped correction and rate, resets on unsuitable states, release offset constrained not to add raw target motion while in measured stance. Female horizontal lock disabled after real observed tail regression; phase transfer remains review-only. Male walk/run correction budgets .075/.035m and .65/.30m/s, conservative measured V7 candidate, not general other-rig tuning.

## Actual prior native observations, workspace-reset caveat

The original isolated Godot4.3 run before managed cloud reset used actual exact m/f GLBs (69 joints,132 clips) and original Human/BodyLayer. 660 frames per sex/mode, simulated identical actor distance/idle→walk→run→idle speeds, high-confidence ankle support phase proxy. Values m/s; each row compares baseline→V7 review. The baseline Human at exact source blob 598a2220... was from the then-review clothing candidate (now merged); body layer source aa0fc892... exact. The pose arrays/native log/screens were lost in the managed reset, but the numeric tool output was observed before the reset. This source is recovered from the authored code; full re-run of the recovered wrapper is still pending original local binaries in the new environment. No invented artifacts or regenerated screenshots.

| Scope | Mean | p95 | Maximum |
|---|---|---|---|
| male all (336/347 samples) | .1993→.0773 | .6300→.4394 | 2.1831→.9826 |
| male walk (126/126) | .0778→.0207 | .2269→.0654 | .3073→.2925 |
| male run (60/67) | .3060→.1296 | .7214→.4153 | .7215→.8094 |
| male transition (150/154) | .2587→.1008 | .9451→.5928 | 2.1831→.9826 |
| female all (376/377) | .2734→.1941 | .5794→.5620 | 5.2182→3.3521 |
| female walk (148/148) | .0381→.0381 | .0996→.0996 | .1494→.1494 |
| female run (69/70) | .2285→.2431 | .4959→.5619 | .4959→.5620 |
| female transition (159/159) | .5119→.3179 | 3.2347→1.2096 | 5.2182→3.3521 |

V1 instant release caused large transition snap; V2 bounded rate and V3 projection limited this; uniform female tuning still worsened steady tails, so V7 disables female contact correction while retaining measured phase mapping. Some steady run peaks remain worse; retain HOLD. The native male t5.12s actual before/after screenshot was rendered and inspected before workspace reset, but no durable image copy exists; cannot provide screenshot evidence now. Measured ankle-joint world horizontal drift is **not** actual foot sole force, physical center-of-mass, true collision, or commercial motion quality. Phase transfer changes sample phase timing/count; report counts, no false exact frame-pair comparison. Need further physical/camera/real device validation, steady peak repair, and actual original rig replay before any live activation.

## Recovered actual native rerun

After cloud recovery, the exact original rigs/source and official Godot 4.3 were independently rehydrated. The recovered prepare_review_fixture.py command completed end-to-end on copied exact source (first missing easy_body/motion_core dependency resolved using exact current source), exit 0. Native source metadata confirmed both 69 bones and 132 animations; actual original rig SHA256 m 072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661, f ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3. Every rounded observed V7 metric above reproduced exactly from new raw native samples; recovered actual evidence JSON records source/pose/profile/receipt hashes and all numeric metrics. Measured status HOLD for three steady run regressions (m run max, f run p95, f run max); no activation. This numerical fixture lacks some visual material maps, so native visual appearance not asserted from this rerun.
