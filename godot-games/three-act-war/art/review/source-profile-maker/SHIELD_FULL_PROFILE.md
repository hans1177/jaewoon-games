# 방패병 V10 명시적 전신 원화 제작기 — 검토 전용

**VISUAL_HOLD / game_registration=false.** 사용자께서 이전 상용 외형 품질을 거절하셨으므로, 이 도구로 만들어진 실제 모델은 자동 등록·배포 대상이 아닙니다. 기존 중앙 정책, 게임, APK, 원화 및 제작 승인 상태는 변경하지 않습니다.

기존 `source_profile_maker.py`의 명시적 프로파일 디스패치/출력 잠금/identity 계약을 재사용합니다. 단일 왕관 부품 경로는 그대로 유지하며, `shield_full.profile.json`에서만 `full_humanoid_shield_v10` 어댑터를 호출합니다. 아무 원화나 임의 인체/다른 게임 모델/도형으로 대체하지 않습니다. 미지원 가족, SHA/크기 또는 고정 레시피 변경은 명시적 새 프로파일 필요 상태로 종료됩니다.

## 실제 고정 원본과 제조 코드
- 원화: `godot-games/three-act-war/art/characters/shield.png`, 변경 없음. SHA256 a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6, Git blob a96d72a4869f7422f9cc6c82cbc8abb8a61f8f7f. 인증된 외부 원화 생성기/제공자 정보가 없는 경우 권리 승인으로 해석하지 않습니다.
- 공식 해부학 베이스 [MakeHuman commit a8bc2d54ff0ac92e78ff71431b1023eda42bf482 / base.obj](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/3dobjs/base.obj) CC0-1.0, SHA256 8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c.
- `shield_full/shield_v10_repro_source.zip`는 [기존 HOLD 원본 보존 커밋 f6d16b7c](https://github.com/hans1177/jaewoon-games/commit/f6d16b7c57b0503951aa4ae37ea5b481dae3faa6)의 정확히 같은 Git blob 35a3f8778e9acc6e799db840439722a34e88be78, SHA256 1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55. 공식 CC0 베이스+라이선스와 측정된 원본 윤곽/해부학/재질/스킨 레시피를 그대로 재사용하므로 저장소에는 새로운 중복 모델 GLB를 넣지 않았습니다.
- 한 번 만든 직접 측정된 가족 프로파일. 임의 숨은 면·법선·PBR 실측값을 주장하지 않습니다.

## 자동 실행 (로컬 CPU, 별도 검토 출력)
Python 3.12 + NumPy/SciPy/Pillow, 실제 Blender 4.3.2. 요청 시 Godot 4.3 실제 native 비교 증거를 생성합니다.

```sh
P=godot-games/three-act-war/art/review/source-profile-maker
python "$P/source_profile_maker.py" \
  --source godot-games/three-act-war/art/characters/shield.png \
  --profile "$P/shield_full.profile.json" \
  --out /tmp/triwar-shield-full-review \
  --blender /path/to/blender-4.3.2 \
  --godot /path/to/Godot-4.3
```

- shared/anatomy: 정확한 원화 기준 MakeHuman 해부학 얼굴/손/흉부·무기 파지·관절 기초 생성.
- shared/material: 원본 전면/후면/측면 마스크 UV 재질과 연속 하부 의복 atlas 생성.
- pc/rig_export: 기존 V10 측정 원본 레시피 그대로 geometry/material/17-bone rig/5 clips export, 기존 정확한 head UV-only 보정. 자동 그림 재촬영 없음.
- mobile/rig_export: 링/해부학 topology 절감, 동일 원화 UV·실제 스킨/클립 보존, 동일 재질 batched 1 mesh. 알려진 잘못된 측면 head UV는 combine 전에 제외.
- native/pc_mobile_pair: 명시적 `--godot` 요청 시 실제 GLTFDocument 로드/scene 생성 및 paired clip motion evidence; 신규 CI/필수 승인 관문 아님.
- 선택적 기존 MIT meshoptimizer 도구 `--meshopt-script/--meshopt-library` 연결; 본 실행에서 중복 최적화하지 않았음. 정확한 본 원화 UV 구조 유지 때문에 일반 xatlas 대체 경로는 명시적 미지원.

입력·프로파일·레시피·어댑터·도구 버전·스테이지 출력 해시로 캐시. 동일 identity 출력만 허용, 기존 maker의 로컬 per-output lock과 atomic manifest 사용. 중단 후 기존 정확히 일치한 5개 원본 기준 해시의 공유 중간물만 `EXACT_REFERENCE_REUSED`; 임의 미완성 파일을 성공으로 처리하지 않음. Blender의 상대 스크립트 경로 오류를 absolute path와 isolated working directory로 고쳤고 Python 오류 exit code 확인. 출력은 caller scratch only.

## 실제 제조 결과 (2027-01-01)
첫 실행의 Blender 상대 경로 실패 전 anatomy/material 5개 결과를 제조했고 기존 V10 원본 intermediate SHA와 5/5 정확히 일치 확인. 실제 오류 수정 후 재실행: 2 shared stages EXACT_REFERENCE_REUSED, PC/mobile actual rig export + native pair 3 BUILT. 신규 스샷 재제작 없음.
- PC GLB **기존 V10 정확한 SHA256 그대로 재현** cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8, 12,278 tris, 31 primitives, 2,568,532B.
- Mobile GLB SHA256 54e7ff3127040ff6081f3629a5f3f609a726271b6dccaba19986dbe6b9b915eb, **7,585 tris / 1 batched skin primitive**, 2,366,684B, 삼각형 38.2% 감소. 실제 기기 draw timing/FPS 아님.
- 공식 Godot 4.3.stable.official.77dcf97d8 실제 GLTFDocument.append_from_file/generate_scene, PC/mobile 31/1 meshes, textured surfaces 31/1. 17개 동일 skeleton bones/rest, 5 clips 실제 움직임(각 clip nonzero), 8시점 × 5clip × 17bones = **680개 sampled rotation/position/scale 비교 최대 delta 0**. Headless dummy renderer teardown null mesh 경고 기록. 실제 화면/GPU/device 검증 아님.
- 동일 명령 이어서 재실행한 증거: 5/5 CACHE_HIT (native 포함), manifest/PC/mobile/native receipt SHA 완전히 동일. 재제작·재검사 없음.

증빙: [manifest](evidence/shield-full-manifest.json), [PC receipt](evidence/shield-full-pc.rig.receipt.json), [mobile receipt](evidence/shield-full-mobile.rig.receipt.json), [native pair](evidence/shield-full-native-full-pair.json), [cache run receipt](evidence/shield-full-cache-receipt.txt).
실제 출력 GLB는 scratch에서 생성되며 여기에는 저장하지 않습니다. 정확한 V10 외형, 손잡이/재질 경계, source-profile hidden geometry 및 애니메이션 상용 품질 보류는 기존대로 유지합니다. 승인/실기기/공개/등록/APK 결론을 변경하지 않습니다.

기준 main f5de5d7537aa205d0f72f82494c2eab6a4f1b160, START_HERE와 AGENTS 및 중앙문서 4종 최신 원문을 재확인. 새 정책/승인/CI/스케줄러 없음.