# OpenCV source-view seam blend (optional review; no art generation)

오너 요청: 기존 원화 기반 가공기에 외부 공식 코드 활용. 실제 [OpenCV 4.13.0 FeatherBlender](https://docs.opencv.org/4.13.0/d4/d69/classcv_1_1detail_1_1FeatherBlender.html)의 weighted-overlap core를 사용한다. [OpenCV upstream Apache-2.0](https://github.com/opencv/opencv/blob/4.13.0/LICENSE), [headless 4.13.0.92 wheel](https://pypi.org/project/opencv-python-headless/4.13.0.92/) 및 실제 wheel SHA 확인 기록은 `upstream_pin.json`. wheel packaging MIT 및 third-party notice는 원본 wheel에 포함되어 있다. 외부 binary/source 복사나 게임용 의존성 설치는 없고, 테스트용 scratch target에만 다운로드하였다.

## 실제 소스 공급 경계

입력은 **이미 동일 UV texel 좌표로 정렬한** RGB atlas 세 개와 명시적인 per-view map NPZ이다. 기존 base atlas, front view, 다른 view는 각각 정확 원본에서 얻어야 한다. 이미지 확대/합성/숨은 표면 복원/새 얼굴이나 색 창작을 하지 않는다. OpenCV MultiBand는 이 경로에서 사용하지 않는다: pyramid 필터가 chart 또는 얼굴 의미 경계를 넘어 색을 섞을 수 있으므로, 실제 FeatherBlender로 동일 chart/material/semantic-role의 pixel-only weight blending을 선택한다.

- `base_rgb, front_rgb, other_rgb`: uint8 (H,W,3)
- `front_visible, other_visible, locked, front_eye, front_brow, front_lip`: bool (H,W) 원화 가시성 및 검토된 ownership. 3개 front feature masks 모두 비어 있지 않고 front view가 실제 support하며 base 픽셀이 해당 front 원본과 exact 일치해야 한다.
- `{base,front,other}_{chart,material,role}`: int32 (H,W), -1 unknown. 양쪽 실제 가시 지원과 base의 각 ID가 모두 같은 곳 중 explicit `blend_roles`에 있는 non-feature 역할만 허용한다. 서로 다른 view의 눈/피부 의미 ID가 같다고 임의 선언하지 않는다.
- 각 chart/material/role별 실제 OpenCV mask blend, **두 view가 모두 지원하는 픽셀만** 결과에 쓰고 기존 base의 나머지/unknown/잠금 픽셀은 byte exact. source-only라 밝기·색감이 자동으로 더 좋아진다는 주장 없음.

실제 검토용 JSON manifest: `scope="EXPLICIT_SOURCE_REVIEW_MASKS"`, `input_sha256` (NPZ 정확 해시), `source_sha256` (실제 원본 정확 해시), `semantic_mask_status="REVIEWED_SOURCE_MASKS_ONLY"`, `blend_roles` (명시된 non-feature 역할 정수 배열), 선택 `sharpness` 0.01–0.1. 이 도구는 파일·입력 선언을 확인할 뿐 입력 semantic correctness나 provenance를 독립적으로 인증하지 않는다. 실제 원본 파일을 포함해 호출한다.

```sh
# optional isolated environment; obtain exactly pinned wheel and verify SHA256
# from upstream_pin.json, install to scratch target (no game project install)
PYTHONPATH=/path/to/wheel-local python source_seam_blend.py \
  --input /path/to/review-mask-bundle.npz --manifest /path/to/review.json \
  --source /path/to/exact-original.png --out /tmp/seam-review-output
```

실제 선행 해골/방패 원화 외형 개선의 [neutral face source code](https://github.com/hans1177/jaewoon-games/blob/cc1aa1d0bba7f33f7f148912c59177c5d13329f2/godot-games/three-act-war/art/review/shield-face-fit-20270101/face_fit_neutral.py)는 three-view head polygons/normal weights를 사용하지만 별도 visible per-view atlas, semantic chart role 및 front eye/brow/lip texel ownership masks를 보존하지 않았다. 원형 head polygon이나 만들어진 RGB atlas 자체에서 해당 mask를 추정해 실행하면 실제 원화 지원을 보증할 수 없다. **실제 방패병/해골 얼굴 atlas는 현재 HOLD_MISSING_SEMANTIC_PER_VIEW_MASKS**, 새로운 보충 원화나 source-aware mask가 확보되기 전까지 결합 실행하지 않는다. 기존 모델·실제 원화·재질 결과를 변경하지 않았다.

## Actual synthetic numerical evidence only

```sh
PYTHONPATH=/path/to/wheel-local python synthetic_review.py
```

공식 PyPI wheel 4.13.0.92 exact SHA256 확인, 실제 OpenCV 4.13.0 FeatherBlender 호출. 32×64 synthetic RGB arrays (실제 얼굴/원화 아님):
- 동일 material/chart/semantic role dual-visible의 안전 914 texels만 변경.
- 경계의 24 eligible rows mean absolute RGB discontinuity 70.0→2.2916667 (−96.7%); 실제 원본 외형/화질 측정은 아님.
- 모든 non-overlap/unknown/mismatched role/chart/material exact unchanged, 50 protected (44 front eye/brow/lip) pixels exact unchanged.
- 실제 front feature mask 누락, 잘못된 front ownership, source overlap 없음 → 각각 HOLD.
- `synthetic-receipt.json` 실제 실행 기록; 이미지/GLB/외부 바이너리는 저장하지 않음.

새 mandatory test/CI, 제작 자동 단계, central policy, runtime, approval, APK 변경 없음. 실제 얼굴 가공·렌더·상용 외형 품질은 미확인.
