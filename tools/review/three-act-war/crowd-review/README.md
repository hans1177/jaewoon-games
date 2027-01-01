# Three Act War — optional CPU crowd review (not a game test gate)

Review-only native fixture, no asset generation, gameplay changes, registration, CI, or APK. It uses the exact existing owned review GLBs—not primitive substitutes—and the exact official Linux Godot 4.3 binary.

## Inputs and reproduction

- Bones stocky mobile review: commit [9e22b003](https://github.com/hans1177/jaewoon-games/commit/9e22b00396f6ebaa7100091c469517172303c426), `godot-games/three-act-war/art/review/bones-20270101/bones_stocky_mobile_validated.glb`, Git blob `64d8ebf8174165050a9d9c52c0ded33a0e7e6788`, SHA256 `36b7fefd6fe319acaec347b6e8714833b8bdd8fca45087354d1a9086b902412c`.
- Shield V10 original review: commit [f6d16b7c](https://github.com/hans1177/jaewoon-games/commit/f6d16b7c57b0503951aa4ae37ea5b481dae3faa6), `godot-games/three-act-war/review/shield-v10-hold/shield_v10_uvfixed.glb`, Git blob `0b914552e3f1f3dd3ea4dca2b5de17e0f5133a44`, SHA256 `cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8`.
- Godot `4.3.stable.official.77dcf97d8`, Linux x86_64 SHA256 `6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd`. No binaries or model assets are added here. Use the exact existing sources.

On a Linux environment with Python 3.12 and official Godot 4.3 (optional explicit run only):

```sh
python run_crowd_review.py --godot /path/to/Godot_v4.3-stable_linux.x86_64 \
  --bones /path/to/bones_stocky_mobile_validated.glb \
  --shield /path/to/shield_v10_uvfixed.glb --units 60 --out /tmp/triwar-review-60.json
# Same command with --units 80 and a new receipt filename.
```

The fixture imports both actual GLBs with GLTFDocument, creates independent instances while verifying shared mesh resources, and distributes the 5 actual authored clips Idle/Walk/Attack/Hit/Death. Each AnimationPlayer is manually advanced 120 times at fixed simulation dt (1/60 s), restarting its clip if ended; sampled skeleton poses must actually change per unit. No raster, camera, gameplay physics/AI, skin vertex rendering, visibility, culling, shading or real mobile device are involved. Manual animation work is not a frame rate test. The script records per-scenario import/instance/advance elapsed time. Linux runner launches exactly one subprocess per scenario and records whole-child wall time, CPU user/system time and ru_maxrss KiB. In-engine /proc/self/status was unavailable (-1); runner child peak RSS was available. Single observed trials, not statistical performance comparisons.

## Actual observed 2027-01-01

| Review unit mix | actual advances | changed sampled poses | joints | instanced triangles | mesh nodes | shared mesh resources | process wall | CPU user+sys | peak child RSS |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 30 bones + 30 shield | 7,200 | 60/60 | 1,080 | 802,230 | 960 | 32 | 0.733s | 0.708s | 116,772 KiB |
| 40 bones + 40 shield | 9,600 | 80/80 | 1,440 | 1,069,640 | 1,280 | 32 | 0.812s | 0.674s | 116,592 KiB |

Both actual subprocesses exit 0 with empty stderr; see exact receipts in `evidence/`. Both source models retain five imported clips and 19/17 bones respectively. Bones has 1 mesh node / 9 surfaces / 14,463 triangles; the exact original Shield V10 has 31 mesh nodes / 31 surfaces / 12,278 triangles. At 80 units, 1,280 mesh nodes and 1.07M instanced triangles identify a real review optimization target (especially Shield's node count). This is not a draw-call count, GPU utilization, mobile FPS, or proof that this crowd fits device budget. No verified optimized pair was accessible in this run after prior scratch reset; no stale or reconstructed substitute, no fabricated before/after result. Existing separate meshoptimizer/native review evidence remains separately scoped.

Both models remain commercially rejected/review-only; geometry, motion retarget readiness, renderer/device, mobile FPS and production activation HOLD. The optional fixture is not a required workflow, test gate, or replacement for actual release/device evidence. No gameplay or policy mutations.
