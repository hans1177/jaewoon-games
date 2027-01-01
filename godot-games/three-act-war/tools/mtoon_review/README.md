# MToon — official MIT Godot toon shader / review only

사용 요청의 핵심(카툰 렌더링)을 위한 합법적인 공개 소스 코드입니다. **원신/별별히어로 내부 코드를 가져온 것이 아닙니다.** 해당 게임의 비공개 소스나 저작물을 사용하지 않았습니다.

## Exact official upstream
[V-Sekai/Godot-MToon-Shader](https://github.com/V-Sekai/Godot-MToon-Shader), pinned pre-4.4 update commit [268c0d3b19c0885698b7bd39e21a16c9c2af448f](https://github.com/V-Sekai/Godot-MToon-Shader/tree/268c0d3b19c0885698b7bd39e21a16c9c2af448f), MIT. The exact shader entry, include and optional outline entry are preserved in `project_template/addons/Godot-MToon-Shader/`; Git blob IDs in `upstream_pin.json` independently matched upstream. Retain original [MIT license](project_template/addons/Godot-MToon-Shader/LICENSE), copyright V-Sekai Contributors and Masataka SUMI. No editor plugin installation, VRM import, sample characters, textures, or external game assets.

## Review adapter (not game integration)
`mtoon_review_adapter.gd` maps each existing **own** StandardMaterial3D albedo texture and color to newly created instance-local upstream MToon ShaderMaterial. Same source mesh and skeleton/animations remain; original material resources untouched and preexisting surface overrides restored. Character-specific shade shift, shading grade, cool shadow color and subtle rim settings. Original PBR metalness/roughness are intentionally not equivalent under NPR MToon; visual comparison required. Opaque materials only. Optional thin inverted-hull outline adds a separate pass per surface and is **off by default**, especially for 60–80 actor counts. No registration or automatic game activation.

## Actual native proof and raster blocker
Official Godot **4.3.stable.official.77dcf97d8** actually imported these exact project-owned review GLBs and bound the exact pinned MToon shader:
- Shield optimized exact output SHA-256 `fcf07ebf9382d04838c23e3cb12385d391a2e05d1ba7419cc0e62c178f76c1f5` from [official meshoptimizer review lane](https://github.com/hans1177/jaewoon-games/tree/review/three-act-war-meshoptimizer-v1-3/godot-games/three-act-war/tools/meshoptimizer_review), source [shield V10 review GLB](https://github.com/hans1177/jaewoon-games/blob/review/three-act-war-shield-v10-uvfixed/godot-games/three-act-war/review/shield-v10-hold/shield_v10_uvfixed.glb), SHA `cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8`.
- Bones stocky mobile exact [review GLB](https://github.com/hans1177/jaewoon-games/blob/codex/three-act-war-bones-source-sculpt-review-20270101/godot-games/three-act-war/art/review/bones-20270101/bones_stocky_mobile_validated.glb) commit 9e22b00396f6ebaa7100091c469517172303c426, Git blob 64d8ebf8174165050a9d9c52c0ded33a0e7e6788, SHA-256 `36b7fefd6fe319acaec347b6e8714833b8bdd8fca45087354d1a9086b902412c`.

10/10 surfaces (shield 1, bones 9) exact source mesh, texture resource and base albedo-color identity, same skeleton and 5 imported animation names for each model; original materials preserved/restored. Shader resource exposes 40 parameters. [Actual headless native binding receipt](evidence/native-binding.txt).

**NO_RASTER_PROOF / visual HOLD.** No screenshots were generated. Current cloud has no Xvfb, no existing display and Godot headless mode supports only dummy rendering. Isolated Xorg dummy with private authority and no TCP listener failed at local socket creation; independent local Unix socket checks returned EPERM for both abstract and scratch-path sockets. User desktop offline. No sandbox bypass. [Explicit no-raster outcome](evidence/raster-hold.txt). Native binding does not establish GPU shader compile success, visible quality, mobile FPS, shadow or outline appearance.

## Optional reproduction (not CI or a promotion gate)
Copy `project_template/` contents into a standalone scratch Godot project, make `models/`, copy the exact own review GLBs above as `shield_review.glb` and `bones_review.glb`. Do not copy the outer `.gdignore` into the standalone project. No duplicate GLB or texture binary is bundled here.

```sh
godot --headless --path . --editor --import
godot --headless --path . -s bind_proof.gd
# On an authorized graphics desktop ONLY, not dummy/headless:
godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 -s render_pair.gd
```

The optional real comparison captures same scene/model/camera/idle pose/light and baseline vs MToon vs optional thin outline. It aborts before writing images if actual display/adapter is unavailable, and rejects empty/constant raster output. Output user://mtoon_review_evidence. This capture has **not** run with a graphics display here. No fabricated demo, no compare image substituted.

User rejected both models' commercial visual quality. Neither MToon native binding nor shader source license is a commercial visual approval. Geometry/material-art defects remain separate from lighting. Preserve HOLD until real graphics evidence and user evaluation. No runtime/CI/registration/APK/main mutation.

Policy basis: main de2d831639463491354c1c8af082a356b27e5b79; START_HERE, AGENTS and four central documents re-read at that exact basis. No new required checks, no policy changes, no distribution.