# 삼막전쟁 자산 제작·고도화 계획서

**2027-01-01 13:46–13:48 KST 오너 결정 반영** · 진행 기준 main `d9af454616c1ac863c36fd4b9af9c01cd6184065`

> 모션은 확보되어 있으나 외형 디테일이 부족하다. 지금 최우선은 **상용 게임에 어울리는 캐릭터 외형**, 그 다음 원화 기반 제작기의 가공·자동화 고도화 및 실제 무기별 모션 연결이다. 단순 폴리곤 증가, 피부색 덧칠, 기본 도형 대체 또는 등록 수치 증가를 완성으로 보지 않는다.

## 1. 확정 제작 원칙

- 삼막전쟁의 원화·캐릭터 정체성은 독립 유지. 기존 두 원화 `characters/shield.png`, `characters/bones.png` 및 원본 출처·해시를 보존한다.
- 바다의 장부의 실제 제작 방식과 **검증한 기존 모션 데이터**를 참조하되 게임 모델(몸체 메시·복장·텍스처·캐릭터 외형)은 옮기지 않는다. 승인된 원본·라이선스 및 동일 데이터의 재사용 범위를 유지한다. 미지원 모션/외형은 임의 대체하지 않는다.
- 원화→형상·골격→재질 및 가공→PC/모바일 가공→실제 엔진 확인→기존 연결 경로에서 품질 좋은 자산만 등록. 이미 정확히 검증한 단계는 입력과 결과 해시가 일치하는 경우에만 재사용. 여러 독립 부품을 병렬 제작하며 같은 출력 폴더는 기존 잠금·캐시를 유지한다. 새로운 필수 CI/승인 관문이나 등록 경로를 만들지 않는다.
- 인간형(방패병·해골검병 등)과 비인간형/생물형 제작 어댑터 및 모션은 별도 설계한다. 인간형 걷기·공격을 모든 생물에 강제로 쓰지 않는다. 새 가족별 원화와 기존 실제 모션의 연결 가능성이 확인된 범위만 확대한다.

## 2. 지금 가장 중요한 외형 개선

| 제작 범위 | 가공기 적용 방향 |
|---|---|
| 얼굴·손 | 같은 캐릭터의 고해상도 정면·측면·손바닥/손등 원화 보강. 얼굴 인상, 눈·코·입/치열, 개별 손가락과 손목 경계 등 실제 보이는 특징을 부위별로 제작. 100px 안팎 원본 확대만으로 새 디테일을 얻었다고 주장하지 않는다. |
| 몸체·복장·장비 | 역할·부품별 실제 원화 외곽, 두께·착용 방향, 접합 경계 및 관절 가동을 반영. 곡면 단면/PCHIP, 부품별 source profile, 실제 신체에 맞는 착용과 변형을 검토. 갑옷 어깨·팔 교차 등 불량을 전체 몸체 스케일로 숨기지 않는다. |
| 재질·색감 | xatlas UV, 원화 마스크 기반 baseColor 투영 및 부위별 색 보정, 가시 영역의 추정 normal·금속/거칠기, 재질별 디테일을 활용. 보이지 않는 면은 관측값으로 가장하지 않고 구분하여 HOLD. MToon으로 카툰 조명 비교, 재질과 실제 형상 문제를 따로 해결. |
| 모바일 가공 | 기존 meshoptimizer 보존 검증과 실제 PBR 선택형 텍스처 축소 활용. 원본 형상·스킨/모션·재질 의미는 유지하고 중복 결과 모델과 고해상도 맵은 저장하지 않는다. 한꺼번에 60–80명 목표는 실제 폰 렌더링/프레임 검증으로 확인한다. |

방패병 V11은 일부 seam 수정이 있었으나 V12 얼굴·손 확대는 실제 디테일 개선 부족과 귀 경계 불량으로 보류. 해골검병 얼굴·손 평가 역시 손가락·장비 접합·재질 디테일 부족, 어깨·팔 교차 보류. 이전 임시 결과는 실행 당시 관측 기록만 있고 일부 raw 결과 파일은 복구 불가. 보류 자산을 현재 완성 모델로 표시하지 않는다. [얼굴·손 원화 입고 및 관측 기록](review/source-profile-maker/shield_full/detail_intake/README.md) · [해골 얼굴·손 원화 보충 계획](../../../tools/review/three-act-war/face-hand-recovery/README.md)

## 3. 모션: 바다의 장부의 실제 132개 원본을 기준으로

권위 원본: [Sea Ledger human_m.glb](https://github.com/hans1177/jaewoon-games/blob/d9af454616c1ac863c36fd4b9af9c01cd6184065/godot-games/sea-ledger/assets/people/human_m.glb) (69 bones, 132 clips; Git blob `8c4c5315a13498b591b8ce2ca5f348bae2566304`, SHA256 `072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661`). 임의로 새 모션을 만들기 전에 장비·역할에 맞는 실제 원본 clip을 찾고, 삼막전쟁 자체 골격에 명시적인 대응·rest pose로 적용한다. CMU의 기존 승인된 사용 범위 및 UAL CC0 기존 provenance를 유지한다. 원본 메시/텍스처 전송 금지. 132개 전체가 삼막전쟁에서 동작한다고 단정하지 않는다.

| 기존 실제 모션 | 확인 상태 |
|---|---|
| `walk` (CMU male 07_01, 33 keys/1.083초) | 기존 검토 후보의 실제 움직임을 사용자가 보고 선호함. [동일 원본 적용 검토](https://github.com/hans1177/jaewoon-games/commit/832cf550ca04fe50b8145018fca89f940a3f6255). |
| `walk_shield` (33 keys/1.083초) | 기존 원본 장비별 걷기 clip 확인, 삼막전쟁 변환은 아직 HOLD_NOT_CONVERTED. |
| `run_shield` (CMU35_17, 23 keys/0.750초) | 방패병 장비별 달리기 후보, 실제 Godot4.3 native proof 실패 0. 품질 판정·실기기 아직 미완료. |
| `shield_1` (UAL CC0 기존 방패 계열, 79 keys/1.300초) | 실제 방패 연계 공격 후보, native 실패 0. 장비 접촉/외형 문제로 시각 승인 HOLD. |

검토 후보의 기존 5개 클립·검토용 Mare walk·17 joints rest 원본 동일 보존. 새 motion track은 각각 17개. 장기적으로 직업/장비별 걷기·뛰기, 공격/연속기, 피격·사망·부활, 방패·무기 장착과 동작 접촉을 원본별로 확인한다. 인간형과 비인간형은 별도 골격 가족을 적용한다.

## 4. 실제 제작기 진행 상태 (게임 등록과 별개)

- **main 반영:** [#23457](https://github.com/hans1177/jaewoon-games/pull/23457) 원화 profile/UV/meshopt/잠금 기반, [#23461](https://github.com/hans1177/jaewoon-games/pull/23461) 모듈러 헬멧+방패병 전신, [#23462](https://github.com/hans1177/jaewoon-games/pull/23462) 곡면 견갑+독립 PBR/MToon 검토 도구, [#23465](https://github.com/hans1177/jaewoon-games/pull/23465) 얼굴·손 원화 입고 도구와 기술 기록. 실제 결과를 보유한 검토 경로이며 자동 게임 적용 완료 아님.
- **별도 검토 브랜치:** [PBR 모바일 half-map 실제 통합](https://github.com/hans1177/jaewoon-games/commit/11e6a0e5c97bada880cb7d000a8d2c893ac65263): 원본 albedo/형상/UV 보존, 1064×916→532×458 추정 normal/MR, PBR GLB 993,532→561,780B, meshopt 후 557,000B; 실제 Godot4.3 import 및 CPU 동일 카메라 비교 증거. 동일 모바일 화면/성능·상용 품질은 아직 미확인.
- **별도 검토 브랜치:** [60/80 실제 CPU 군중 검토](https://github.com/hans1177/jaewoon-games/commit/1eb1431d8cbf9875d577e86b9a06f91bd5984776): 실제 기존 두 GLB로 60/80명, 실제 animation advance 7,200/9,600회, 전원 sampled bone pose 변화, 시나리오 peak RSS 약114MiB. 80명 1280 mesh nodes/약107만 instanced tris에서 방패병 mesh node(31개/개체) 최적화 우선. 렌더링/GPU/실폰 FPS 아님.
- **MToon:** 공식 MIT 원본에 실제 Godot4.3 native material binding 10/10 surface 확인. 실제 raster/화질/프레임 증거 없음. [독립 렌더 검토 도구](../tools/mtoon_review/README.md).
- **게임 연결:** 현재 원화 2종, 검토용 후보와 제작기는 있음. 게임 등록/생산 활성화 **0종**. 기존 등록 경로 및 검토용 후보를 섞지 않는다.

## 5. 다음 순서 (중복 제작 방지·독립 병렬)

1. **1월 1일 15:16 KST 이후** 실제 해골·방패병 얼굴·손 보충 원화 생성 재시도. 정확한 기존 원화에 맞춘 실제 이미지가 확보되기 전에는 신작 3D 디테일 완료라고 하지 않는다.
2. 얼굴·손과 갑옷/복장 등 부품별 source profile 및 실제 디테일 가공을 개선. 기존 Vibe 제작기·자체 PBR/UV/meshopt 방법을 활용하고 기존 후보 전체를 무의미하게 재베이크하지 않는다. 기존 실제 모션을 유지한 착용·재질 비교를 보여준다.
3. 원본 장비별 motion 재사용 확대 및 실제 비교 영상; 부드러운 전환, 정확한 손/발 접촉, 자연스러운 연속동작과 무기·방패별 차이. 인간형/생물형은 필요한 범위에 별도 연결.
4. 정확히 승인된 자산에 대한 PC 및 모바일 실제 화면·성능 확인. 60–80명의 CPU fixture는 기초이며 GPU/폰 측정은 실제 가능한 환경에서 별개로 확인.
5. 실제 품질 좋은 자산만 기존 등록/런타임 연결 경로로 반영. 등록 수와 실제 연결, 빌드, 실기기 확인을 구분하여 보고. 초기 20종 필요 목록은 원본 표 유지, 미승인 대체물 등록 금지.

관련 도구: [원화 프로파일 제작기](review/source-profile-maker/README.md) · [전신 방패병 제작기](review/source-profile-maker/SHIELD_FULL_PROFILE.md) · [PBR 소스 마스크](../../../tools/review/three-act-war/pbr-stage/README.md) · [meshoptimizer](../tools/meshoptimizer_review/README.md). 이 계획은 기존 제작기를 활용하기 위한 작업 정리이며 새 강제 테스트나 중앙 정책/파이프라인이 아니다.


**2027-01-01 최신 오너 확인: “모션은 좋아 문제는 외형”.** 방패병·해골검병의 Mare 원본 걷기 비교를 보고 모션 방향을 유지하기로 결정했다. 실제 [장비별 원본 선택·변환 정책](../tools/mare_walk_retarget_review/MOTION_SOURCE_POLICY.md)과 [해골 걷기 검토](../tools/mare_walk_retarget_review/BONES_WALK_REVIEW.md)를 유지하되, 추가 원화·부위별 외형 디테일 가공을 우선한다. [방패병 선택형 얼굴·손 가공기](review/source-profile-maker/shield_full/selective_detail/README.md)는 기존 원본 픽셀의 6개 detail chart 분리와 실제 native import가 확인됐다. 실제 새 얼굴·손 원화가 없으므로 새 디테일과 품질 승인은 HOLD; 몸체·갑옷·기존 골격/모션은 보존한다.
