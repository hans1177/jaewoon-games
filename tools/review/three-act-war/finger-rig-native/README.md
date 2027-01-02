# 삼막전쟁 독립 손가락 골격 실제 native glTF 내보내기 (검토 전용)

**TECHNICAL_SCAFFOLD_ONLY / HAND_VISUAL_HOLD.** 기존 오너 거절된 손 외형은 다시 만들거나 채택하지 않았다. #23475의 실제 CC0 neutral hand와 Blender **49 joints (기존 body17 + 양손 32)** offline authoring proof를 대상으로, Godot 4.3 실제 native importer에서 원래 모션을 보존하고 독립 digit curl을 로드할 수 있는지 검증했다. Native renderer/device나 완성 손/무기 grip은 확인하지 않았다. No runtime registration, APK, new CI or game assets.

## Exact existing inputs
- Original V10 review GLB SHA cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8, source bundle SHA 1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55, exact CC0 MakeHuman neutral SHA 8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c.
- Actual saved Blender4.3.2 offline authoring output from prior #23475, SHA 328ea95053c967bbda355a24e5a3aabe0dff2eb650d09e087604d8db8eaa87f0. Actual extracted profile SHA 1331ed87a0c492e4fbbd55a37469121061c06c7b838f7dffeacbf44630576094. No source art changes, neutral hands are separate technical geometry only.
- External Blender invocation only. Official GPL application commercial output license https://www.blender.org/about/license/ ; separate self-authored `extract_blender.py` marked GPL-2.0-or-later, not runtime or copied addon. Godot4.3.stable.official.77dcf97d8 native GLTFDocument actual official runtime, no imported source code.

## Actual reproducible fixture layout
Private work directory with `triwar-retarget-review/shield.glb`, `finger-rig-review/neutral_finger_authoring.json` and exact `finger_rig_offline_review.blend` from the previous offline proof in sibling folder, and this folder copied as `finger-native-review`. Original neutral proof source remains in `tools/review/three-act-war/finger-rig-offline/`. If the prior exact blend digest cannot be recovered, rebuild the existing source-bound proof and independently re-verify its provenance before extraction; the reference extractor refuses a mismatching .blend. Never fabricate an identical prior artifact.

In `finger-native-review`, run:
```sh
blender -b ../finger-rig-review/finger_rig_offline_review.blend -P extract_blender.py
python export_native.py
/path/to/Godot_v4.3-stable_linux.x86_64 --headless --path native --script check.gd -- /absolute/path/shield.glb /absolute/path/finger_native_scaffold.glb /absolute/path/native_result.json
/path/to/Godot_v4.3-stable_linux.x86_64 --headless --path native --script check24.gd -- /absolute/path/shield.glb /absolute/path/finger_native_scaffold.glb /absolute/path/native_result24.json
```
Python3.12 NumPy/SciPy. Native check scripts read actual imported bone and Skin transforms and CPU-recompute **linear skinning** from the real weights and bind matrices; no raster or GPU timing proof. The 24fps optional check uses the authored sample rate and does not change current game import settings.

## Actual results
- Original GLB exact original binary prefix, 31 body mesh primitives/index/UV/skin data/accessors, original skin0, body node transforms, original 5 animations JSON and arrays unchanged. Only new child references appended to original hand/rig nodes. New 32 measured digits/palm nodes and separate neutral-hand skin1 (49 joints) and two neutral meshes, new separate curl30 channels and independent left-index3 channels. Original 17 inverse bind bytes retained in original GLB and prefix of new skin's inverse bind data. Exact new rest matrix reconstruction max delta 4.67e-7.
- Actual review GLB SHA 2fe26ab324f2b39f9033ae5241b48d2b5d5e15d4072ab9b4982c6a18e01a2753, 2,829,972 B. Original body/hands not overwritten. New technical neutral meshes are separate, not a finished game character.
- Actual Godot4.3 imports original and candidate into one Skeleton3D each, 17 and 49 bones respectively. Original body rest and 425 sampled bone global pose matrices across each existing five clips delta exactly zero in both default and explicitly authored24fps checks. All five original clip durations/tracks preserved; separate new `finger_curl_review` and `finger_index_left_review` actual clips. Independent left index movement default native 38.022mm, actual authored24fps 38.8467mm; opposite hand / original body movement exactly0.
- Actual neutral positions preserve 1655 points each, one-to-one matching source order, nearest max distance <0.034mm. At authored curl peak, default native30fps LBS vs actual Blender LBS max~1.115mm, RMS~0.461mm. Explicit24fps LBS vs actual Blender LBS max<0.034mm, RMS~0.015mm; actual Blender DQS vs Godot native-skeleton CPU LBS at 24fps max~0.526mm, RMS~0.117mm. Original body sampled pose delta remains0. This is timing and skinning evidence, **not a native DQS claim**, or evidence that any corrective morph is needed/approved. Actual raw native result SHA and per-side receipt in `receipt.json`. Godot headless dummy renderer shutdown null-mesh message remains; no native raster or device proof.

No duplicate GLB, .blend, profile data or PNG stored in this branch. No sculpt, hand appearance/grip approval, live registration, CI, runtime or policy changes. Source/hand close-up remains owner-rejected; wait for source-conditioned new material when applicable. Policy snapshot main 29d2de07e03c562948ecf1d5de17502678d4ce54, same locked central documents.
