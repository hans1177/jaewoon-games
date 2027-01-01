# 방패병 V10 UV-fixed — HOLD / review archive only

**사용자 상용 품질 미승인. 등록·연결·배포 금지.** This is the exact rejected review artifact held for later comparison, not a playable unit, released asset, or claim of visual completion. No runtime model path, source art, registry, CI, APK, or production flag is modified. The review folder is excluded from Godot import using .gdignore; do not copy this GLB into runtime assets.

## Exact preserved files
| File | Bytes | SHA-256 | Git blob |
|---|---:|---|---|
| shield_v10_uvfixed.glb | 2,568,532 | cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8 | 0b914552e3f1f3dd3ea4dca2b5de17e0f5133a44 |
| shield_v10_repro_source.zip | 559,762 | 1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55 | 35a3f8778e9acc6e799db840439722a34e88be78 |
| shield_render_v10_uvfixed.png | 628,723 | 2a05f88eeb95b4bbcee7613be56af84ca3dc97cb55169bf5e3c2763e3d948b9d | 5435af7344e74b4c8d9879618894bf110ffd785a |

The PNG is an actual render of the imported final GLB, not an illustration or game screenshot. The source archive contains reproducible offline derivation scripts, pinned official CC0 anatomy, license files, recorded silhouette results and actual native proof. It is not a new validation gate or automated workflow. No older model revisions retained here.

## Source and rights
- Exact unchanged project illustration: `godot-games/three-act-war/art/characters/shield.png`; source Git blob a96d72a4869f7422f9cc6c82cbc8abb8a61f8f7f, SHA-256 a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6. Present at the initial source commit 9e128e0459d8fe5651da23531f9400373b9d73a3 and unchanged at archive basis de2d831639463491354c1c8af082a356b27e5b79. Original provider/model receipt not independently authenticated; no fabricated rights approval.
- Neutral anatomy: official MakeHuman hm08 `makehuman/data/3dobjs/base.obj`, pinned commit [a8bc2d54ff0ac92e78ff71431b1023eda42bf482](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482), Git blob d26635e9326e3cca30778fd7b9c00062b03cce09, SHA-256 8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c. Exact official source header and pinned [asset license](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/LICENSE.ASSETS.md) state CC0 1.0; bundled license files retained. No reuse of Sea Ledger game models, no paid API.

## Actual evidence; not quality approval
- Blender 4.3.2 exported final geometry: 12,278 triangles, 31 meshes, shared 17-joint skeleton. The final UV correction changed only 1,988 bytes within the head TEXCOORD_0 accessor (371/2,479 vertices), preserving geometry, joints, weights and animations.
- Official Godot 4.3.stable.official.77dcf97d8 actually imported the exact UV-fixed GLB in standalone scratch (31 MeshInstance3D, 1 Skeleton3D, 1 AnimationPlayer, 17 bones). idle/walk/attack/hit/death respectively 1.958/1.292/1.125/0.875/1.625s, 12 active tracks each; sampled joint rotation changes 0.0405/0.4235/0.8662/0.2370/0.2823 rad. Headless dummy rendering backend emitted null mesh warning at teardown. No live gameplay or device test claimed.
- Approximate traced-source contour overlap (front/rear, weapon excluded): head .870/.867, shoulder .953/.956, waist .884/.907, hip .785/.812, greave .930/.928. These are diagnostics of projected silhouettes, not objective quality approval. Closed grip differs from source open hands.
- Remaining blockers: visual/source complexity, armor/limb seams and motion finesse, grip surface collision clearance not fully proven, rejected commercial quality. Latest mobile V10 not built or measured; V9 mobile comparison is intentionally not archived. No production, registry or APK change.

Archive basis latest main de2d831639463491354c1c8af082a356b27e5b79. Read START_HERE.md blob 7dc0722a7f9c787b5a3a308271b1a2ee6a2ae308, AGENTS.md e4d06c020427ec004cd0610781a691bb8401c2c9; central roadmap 61fee3de41fe184f89c4ced6ec0eaa676f199704, brief 30cd53a6c652eea77d945460d8be32358db87ea9, log map e16dc62d01410f411cdb7100135c93fa160bcd12, architecture 723d46c702a83edc8bc21cb55eff97d537fc14bd, security 72e8117cd649f2c8c5c6a06c33881f68454f5e08. Review archive only, no promotion/CI or mandatory new checks.