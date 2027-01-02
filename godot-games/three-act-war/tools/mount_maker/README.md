# 삼막전쟁 말 제작기 V3 — 비율 리타기팅 독립 검토본

**TECHNICAL PASS · VISUAL REVIEW HOLD · runtime/게임/APK 미연결.** 이 폴더 외에는 수정하지 않는다. 기존 character_maker와 Sea Ledger 원본은 변경하지 않았다. 원화 5종은 기존 승인본 Git blob 해시를 검증하여 사용한다.

## 재현

```sh
python stage_inputs.py /path/to/jaewoon-games
python mount_maker.py --output intermediate
python proportion_retarget.py
python validate_glb.py
blender -b -t 8 --python render_mounts.py
blender -b -t 4 --python check_ground.py
python compose_preview.py
/path/to/Godot_v4.3-stable_linux.x86_64 --headless --path . --script native_test.gd
# 과거 V2 GLB 두 개를 previous/ 안에 복사한 후:
python silhouette_compare.py
```

원본 horse GLB와 원화는 기존 저장소 파일을 그대로 가져오며, 중간 파일/로그/캐시는 저장소에 넣지 않는다. 이전 후보 GLB는 PR의 8d3de51b089f633c8def59ec30e492f6a4d0b636 커밋의 출력 두 개다.

## 실제 V3 결과

| 변형 | 삼각형 | 관절 | 기존 모션 | 재질 / 이미지 |
|---|---:|---:|---:|---:|
| 기병마 | 11,978 | 39 | 20 | 1 / 1 |
| 해골마 | 10,575 | 39 | 20 | 1 / 1 |

- V2의 흰색/청록 UV 번짐 차단, 실제 단면에 맞춘 갈색 안장 및 몸통 띠, 목 갈기, 7개의 개별 꼬리 뭉치, 발굽/무릎 분리, 실체 해골 형상을 유지하고 비율을 개선했다. V3는 목 경사를 키우고 목/하퇴 폭을 줄이며 토르소를 18cm 들어 올려 다리를 늘렸다. 꼬리는 더 길고 두껍게, 해골마는 둥근 흰색 안와 외곽을 제거하고 어두운 안와와 안쪽 작은 청록빛, 굽은 갈비뼈를 반영했다.
- **정확히 같은 신체 스케일 및 골반/발바닥에 맞춰 원화·V2·V3 옆실루엣 비교:** 원화 수동 관절 추정 각도 기병 56.05°, 해골 55.43°, 실제 가슴→머리 관절 각도 35.43°→50.67°. 앞다리 견갑→발끝 높이 1.545→1.716m, 뒷다리 골반→발끝 1.145→1.313m. 원화 마스크와 투영 T-pose 기하의 IoU 기병 .3775→.5226, 해골 .2438→.3610. 원화는 마구가 없는 형태이며 모델 마스크에는 마구가 포함되므로 IoU는 비교 참고값이지 외형 승인 점수가 아니다.
- 원본 GLB BIN prefix 바이트 그대로, 모든 관절 이름/순서 39개, **기존 760개 회전 채널과 키 바이트 완전 동일**. 원본 rest rotation은 동일하나 rest 위치와 inverse bind matrix는 수정, 20개 pelvis translation은 새 골반 높이로 retarget, idle/walk/trot/run의 원래 최저 발굽 높이를 유지하는 수직 보정 포함. 따라서 기존 절대 관절 포즈가 동일하다고 주장하지 않는다.
- 원래 모든 clip 이름/길이 유지. 원본 saddle 기준점은 +Y up/+Z forward 관계 유지, 새 기본 좌표 (0,1.914,.035)m. 별도 Node3D를 spine2 실제 키에 따라 계산해 40개 기존과 분리된 전용 채널로 붙인다. Godot 4.3 native 실제 idle/walk/run 24샘플 × 39관절의 로컬 회전 basis 최대 차이 0, saddle 최대 위치 오차 0.237mm 및 basis 최대 0.00000956.
- 키 시점 pelvis 보정 절댓값 최대 idle 0.37mm, walk 13.21mm, run 87.16mm. 원래 최저 발굽 높이와의 수학적 차이 최대 2.3e-9m. Blender 연속 보간 샘플에서 실제 최저점 idle −0.4mm, walk −0.9~4.8mm, run −24~242mm. 원본의 공중 보폭과 지면 침투가 남아 있어 모든 순간 접지/승마 완성이라고 주장하지 않는다.
- 각 9장 총18장 실제 Blender4.3.2 정면/옆/45도 캡처. 원화+마구 및 실제 3시점 비교 2장. 같은 크기의 옆실루엣 비교 2장(회색 원화/금색 실제 투영/백색 공통).
- 모델 2개 면적0 삼각형 0개, 단일 2048×2048 PNG 임베디드 텍스처/재질/UV, 39관절. 외형 원화와의 차이는 남아 있으며, 승마 캐릭터 actual 파지·좌석·관통은 검수 미완료.

## 검증 증거

`output/build_receipt.json` 최종 GLB SHA/원화 SHA; `output/structural_validation.json` 구조 검사; `output/proportion_retarget.json` 실제 rest 위치/회전 보존/접지 보정; `output/silhouette_metrics.json` 동일 스케일 측정; `output/native_godot43.json`, `output/native_blender_*.json`, `output/ground_samples.json` 실제 네이티브 실행 결과. V2 결과인 `output/revision_metrics.json`은 이전 변경 수치 보존용이다. `output/*_motion_contact.jpg`는 18장 실제 3×3 캡처, `output/*_source_vs_actual.jpg`는 원화/실제 비교, `output/*_silhouette_same_scale.jpg`는 동일 크기 외형 비교.

**기술 통과에 한정하며 상용 외형·게임 반영은 감독 승인 대기.** 인간 10종 읽기 전용 판독 보고서는 기존 그대로 유지한다.
