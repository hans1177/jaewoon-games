# 방패병 neutral face 원화 투영 ownership/support 측정 (검토 전용)

기존 원화와 기존 neutral head의 실제 UV mesh를 대상으로 source view별 지원 및 가시성 정보를 보존하는 선택 도구이다. 새 원화·형상·텍스처를 만들거나 기존 atlas를 다시 칠하지 않는다. 기존 OpenCV FeatherBlender input 계약을 준비하되 현재 source ambiguity 때문에 실제 blend는 **HOLD**.

## Inputs / 알고리즘

- 실제 [neutral face 원본 제작 코드](https://github.com/hans1177/jaewoon-games/blob/cc1aa1d0bba7f33f7f148912c59177c5d13329f2/godot-games/three-act-war/art/review/shield-face-fit-20270101/face_fit_neutral.py)와 exact neutral head GLB 504d159c… 사용. 기존 원화 a664ea43…, 기존 head RGB atlas d6258cf6… 는 변경하지 않는다. 정확 `face.xat`, `face.uvat` local artifacts는 기존 제작 과정에서 생성된 별도 입력이며 이 PR에는 중복 저장하지 않는다. 입력 파일 전체 SHA는 profile에 기록.
- 정확 원화의 확대 좌표 격자에서 직접 읽은 conservative forehead/cheek과 front eye/brow/lip polygon (각 1px erosion)으로 가시 원화 픽셀을 정의한다. RGB 색을 보고 의미 segmentation을 자동 추론하지 않는다. Front 피부 왼쪽 영역만 cheek으로 좁혀 기존 scar 경계 회피, side는 scar/eye/brow/lip/ear/sideburn을 피한 좁은 피부 영역만 사용. 소스 좌표와 trace polygon을 profile에서 확인 가능.
- 실제 neutral GLB에서 head primitive Position/normal/UV/index가 기존 UVAT→XAT xref와 byte-identical임을 확인한다. head material embedded PNG와 외부 exact atlas도 동일. Chart IDs는 XAT 기록; 실제 UV triangles pixel-center raster, 중복/불명확 texel 제외.
- 기존 source-fidelity 공식 review geometry loader를 exact hash로 재사용하여 전체 rest scene에 z-buffer 사용. Front/side hypothesis에 해당 head triangle이 가장 앞서고 interpolated normal dot >.15이며 직접 수동 trace된 source role pixel일 때만 해당 RGB raw nearest source pixel을 기록. Padding/interpolation/hidden fill 없음.
- 원래 neutral-face 코드의 side offset 768을 primary, 기존 source-fidelity의 offset750을 sensitivity로 같은 -X depth hypothesis에서 측정한다. **원화 scar 방향/side correspondence 및 서로 다른 offset은 물리 camera calibration이 아니다.** 두 측정 각각 raw per-view RGB, visible bool mask, material/chart/role IDs, front eye/brow/lip ownership mask, 기존 eye component lock, immutable base atlas의 NPZ. 별도 raw source pixel xy map으로 어느 원본 픽셀에서 샘플되었는지 확인 가능. Output NPZ는 로컬 review artifact only.

## Optional exact reproduction

```sh
python emit_support.py --source /path/to/exact/shield.png \
 --glb /path/to/exact/shield_face_neutral_review.glb \
 --atlas /path/to/exact/face_source_atlas.png \
 --xat /path/to/exact/face.xat --uvat /path/to/exact/face.uvat \
 --fidelity-tool /path/to/exact/source-fidelity/source_fidelity.py \
 --profile shield-neutral-support.profile.json --out /tmp/shield-neutral-owner-audit
```

모든 입력 SHA가 명시적으로 일치해야 실행, 결과 폴더 새로 생성. 출력은 source RGB raw map/diagnostic masks이지 material image가 아니며 현재 [OpenCV wrapper](../source-seam-opencv/README.md)의 actual-source review manifest로 승인하지 않는다. `UNVERIFIED_SIDE_CORRESPONDENCE_HOLD`를 별도 상태로 유지. 기존 map을 강제 seam blend에 넣지 않는다.

## 실제 측정 결과 (2027-01-01)

| 실제 UV source audit | primary side offset768 | sensitivity offset750 |
|---|---:|---:|
| UV raw occupied / unique / 중복 제외 | 340,139 / 340,136 / 3 | 동일 |
| Front source visible traced texels | 4,752 | 4,752 |
| Side visible traced texels | 764 | 1,132 |
| 실제 두 view support | 0 | 196 |
| 동일 skin role, 미잠금 dual support | 0 | 196 |

두 side hypothesis 공통의 안전 피부 overlap **0 texels**. Full scene z-buffer와 실제 source pixel 지정을 사용했지만 카메라/부위 대응이 불명확하다. Front eye/brow/lip feature locks 1,074/1,731/482 texels, eye component 8,598 texels. 기존 atlas와 raw nearest front source exact 일치 12/3,287; 나머지 3,275 차이에는 이전 보간/weighted projection도 포함되므로 곧바로 의미적 오류라고 단정하지 않는다. 현재 atlas에서 front feature exact ownership은 확보되지 않았고 두 hypothesis 공통 피부 support도 없다.

**HOLD_AMBIGUOUS_SIDE_CORRESPONDENCE_AND_FRONT_OWNERSHIP**. 실제 OpenCV 호출을 하지 않고 기존 atlas/GLB SHA 변화 없음. 실제 수동 trace 좌표와 input/output NPZ hash, 측정값 및 출처는 [support-receipt.json](support-receipt.json) 보존; 원본 art 또는 NPZ/GLB/PNG는 repo에 복제하지 않는다. 이후 고해상도 보충 원화는 별도 실제 동일 view 대응 및 소스 feature ownership을 확인한 뒤 이 도구의 explicit map을 작성/검토할 수 있다. 실제 face geometry/texture correction 성공, visual approval, 장치 FPS, 게임 연결/등록은 전혀 주장하지 않는다. No CI/mandatory gate/game mutation.
