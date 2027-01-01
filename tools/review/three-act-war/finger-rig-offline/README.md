# 삼막전쟁 독립 손가락 골격 저작 도구 — 실제 Blender 검토 전용

**OFFLINE_TECHNICAL_SCAFFOLD_HOLD.** 기존 손가락 외형 검수 결과는 오너 거절 상태이며 변경하지 않는다. 이 도구는 고해상도 보충 원화 확보 이후 실제 손가락 저작/연기 기술의 기반이다. 게임 등록기, 활성화, 새 CI, 게임 애드온이 아니다.

## 도구 및 라이선스 범위

실제 설치 Blender 4.3.2 CPU binary SHA256 0dfe9af0f3e67643ecf15327fa5e14e7315f61d1a81afdcafe76a71b1918e2b4의 공식 built-in armature/vertex group/preserve volume 사용. [Blender 공식 라이선스](https://www.blender.org/about/license/) 및 [4.3 Armature modifier 설명](https://docs.blender.org/manual/en/4.3/modeling/modifiers/deform/armature.html) 참조. Blender GPL 프로그램은 외부 오프라인 저작 도구로만 호출한다. GPL 소스/업스트림 addon/Rigify를 복제하거나 게임 런타임에 포함하지 않았다. 자체 작성 `author_blender.py`만 별도 GPL-2.0-or-later SPDX 라이선스를 명시한다; 이 별도 저작 스크립트와 Blender의 라이선스는 원래 게임 코드나 저작 결과물에 전파하지 않는다. 자체 제작 자료의 출처/권리는 별도 유지한다.

정확한 기존 V10 source bundle의 공식 MakeHuman neutral CC0 mesh `mh08.obj` SHA256 8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c. Source bundle SHA256 1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55. Existing V10 exact reference SHA256 cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8. No other game's model, no generated source; no high-resolution supplement exists yet.

## 실제 실행
Private scratch layout:

```
triwar-retarget-review/shield.glb                 # exact V10
shield-hand-actual/mh08.obj                        # exact source bundle
shield-hand-actual/fitted_anatomy_v10.json         # exact existing recipe output
finger-rig-review/prepare_anatomy.py
finger-rig-review/author_blender.py
```

To get `fitted_anatomy_v10.json`, extract exact existing V10 source bundle recipe members `fit_anatomy_v4.py`, `grip_fit_v5.py`, `prepare_v10_inputs.py` and official source/license to `shield-hand-actual`; run in that directory, in this order, `python fit_anatomy_v4.py; python grip_fit_v5.py; python prepare_v10_inputs.py`. Then in `finger-rig-review`:

```sh
python prepare_anatomy.py
blender -b -t 8 -P author_blender.py
```

The output `finger_rig_offline_review.blend` is isolated technical scaffold only. Original V10 GLB and source bundle remain untouched; do not copy scaffold into runtime. The old hand meshes remain unchanged in review scene but are hidden, and separate actual neutral anatomical demonstration hands are added. No actual weapon seating claim or face redo. Exact output and input SHA in receipt; no binary duplicated here.

## Actual proof
- Neutral CC0 1655 vertices/1643 faces each hand, measured source joint centers, all normalized <=4 influence weights. Actual 17 original body joints + each palm 1 + five digits × three phalanges (including thumb) = 32 added, total 49.
- Original prior 17 bone rests byte-equivalent numeric values (max delta 0), 425 sampled original matrix poses comparing before/after across five clips max delta 0, fcurve keyframe fingerprint exact, all old mesh vertex/face/weight fingerprints exact. Actual ring and hand shapes untouched outside new technical neutral mesh.
- Actual independent index curl L movement 38.847mm and opposite hand 0.0. Created separate 1–24 frame curl action with 120 quaternion fcurves for the 30 new digit joints, zero body tracks. Original 5 clip actions not edited.
- Actual Blender Armature preserve volume (dual quaternion) vs linear mode on the same pose and weights. 20 per-hinge sampled local radial spread ratios DQS .99926–1.00036, LBS .97359–.99752. This demonstrates local shape retention. Whole mesh virtual wrist cap volume proxy at this curl DQS ~1.01282, LBS~1.00513, so **no claim DQS globally more volume-exact**. The wrist cap only exists in numeric evaluation, no added visible geometry. No exported glTF/Godot DQS equivalence or device FPS proven.
- Check exact `receipt.json` including body pose samples, original source, actual tool/version, individual hinge radial spread results and the saved review .blend SHA. The source/geometry is still owner-rejected for close-up commercial hand look; future real high-resolution source fit and grip contact still required.

No game assets, runtime, automated QA, central policy, APK or approval changes. Policy snapshot main 6eb7bb569647c16fdc7978d3570e863424ddd2e4, same locked central docs version 619.
