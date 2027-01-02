# Meshoptimizer v1.3 — non-main review tooling / optional CPU optimization

상용 게임에서 사용할 수 있는 MIT 오픈소스 메시 최적화 코드의 **실제 원본 및 검증된 호출 코드**. 현재는 리뷰 전용 소스 도구입니다. 사용자 시각 품질 승인을 받지 못한 모델을 자동 등록하거나 APK에 반영하지 않습니다. 상용 외형 품질 판정, 렌더링 FPS, 게임 배포 승인과 별개입니다.

## Official upstream

- [meshoptimizer v1.3 official release](https://github.com/zeux/meshoptimizer/releases/tag/v1.3), exact commit [9e1f07b159d3cb777f1c67ed31fc11fd117986f4](https://github.com/zeux/meshoptimizer/tree/9e1f07b159d3cb777f1c67ed31fc11fd117986f4), MIT.
- Exact upstream CPU library subset under `upstream/`, including original [MIT LICENSE.md](upstream/LICENSE.md). File Git blob IDs pinned in `upstream_pin.json`. They were fetched directly from the official repository and each assembled Git blob matched upstream.
- Product attribution if used: Uses meshoptimizer. Copyright (c) 2016-2026, Arseny Kapoulkine. Retain upstream license.
- Actual compiled C++ symbols: meshopt_generateVertexRemap, meshopt_remapVertexBuffer, meshopt_remapIndexBuffer, meshopt_optimizeVertexCache, meshopt_optimizeVertexFetchRemap. No binary vendored; verified CPU build uses Debian c++ 14.2.0. No gltfpack default quantization/animation resampling, no compression extension or unsupported Godot decoder dependency.

## Reuse for a compatible source-proven review candidate

Run separately from game runtime assets. Use explicit new output paths and keep the original untouched.

```sh
python build_meshoptimizer.py --output /tmp/libmeshoptimizer_v1_3.so
python optimize_skinned_glb.py INPUT.glb /tmp/optimized_review.glb \
  --library /tmp/libmeshoptimizer_v1_3.so \
  --report /tmp/review_receipt.json
```

Linux CPU C++ toolchain and Python standard library only. The build verifies exact source Git blob IDs and writes adjacent binary SHA/source-pin receipt. Adapter checks this receipt and actual binary SHA; cache key can include upstream commit, input SHA, adapter SHA, pin-manifest SHA and library SHA. Unsupported inputs fail without mutation: one skin, same-parent identity mesh nodes, one opaque material, no morph targets, standard POSITION/NORMAL/TEXCOORD_0/JOINTS_0/WEIGHTS_0, indexed triangles, no glTF extensions. No automatic registration, approval flag, or mandatory validator/CI.

## Actual shield V10 UV-fixed example

Input is the exact retained [HOLD review GLB](https://github.com/hans1177/jaewoon-games/blob/review/three-act-war-shield-v10-uvfixed/godot-games/three-act-war/review/shield-v10-hold/shield_v10_uvfixed.glb), SHA-256 cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8. Output SHA-256 fcf07ebf9382d04838c23e3cb12385d391a2e05d1ba7419cc0e62c178f76c1f5. The final pinned-build invocation reproduced the same already-proven output byte-for-byte. No duplicate output GLB is added to repository; the exact input can reproduce it.

| Measured | Original | Optimized |
|---|---:|---:|
| GLB bytes | 2,568,532 | 2,550,744 |
| Mesh primitives | 31 | 1 |
| Vertices | 7,851 | 7,839 |
| Triangles | 12,278 | 12,278 |
| Software LRU16 misses | 20,608 | 8,848 |
| Software LRU32 misses | 18,661 | 8,386 |

Exact oriented triangle attributes (including skin weights/joints and UV), image bytes, non-geometry animation and skin accessor bytes, node names and joint order preserved. Software cache miss proxy only, not device GPU draw timing/FPS; same number of triangles. Asset size is almost unchanged because embedded source texture dominates. This tool optimizes **not** remeshes or improves original artwork.

Actual paired Godot 4.3.stable.official.77dcf97d8 native import/load: 31→1 MeshInstance3D, identical 17 bone names/parents/rest transforms; idle/walk/attack/hit/death durations and tracks identical. 680 per-bone pose samples across 5 clips × 8 times × 17 bones, max component delta = 0. Headless dummy rendering backend teardown emitted a null mesh warning; not a clean live-game/device proof. [Exact execution receipt](evidence/shield_v10_receipt.json) / [native pair log](evidence/native-pair-proof.txt). Optional standalone `examples/native-pair` provides the same already-executed demonstration, not a required test or promotion gate; copy the original and optimized exact GLBs into its `models/original.glb` and `models/optimized.glb` respectively if reproducing locally.

User rejected source model's commercial visual quality; optimized model retains HOLD and no automatic registration/activation. No main/runtime asset/CI/workflow/APK changes; no vendor binary or duplicate model retained.

Policy basis main de2d831639463491354c1c8af082a356b27e5b79. START_HERE, AGENTS and four central documents re-read at that exact basis; their blob IDs match prior review archive. No new mandatory validation gate, no central policy edits.