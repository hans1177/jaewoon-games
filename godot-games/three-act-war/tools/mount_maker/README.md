# 삼막전쟁 말 제작기 V4 — 원화 투영·형상 자동화·실제 네이티브 QA

**TECHNICAL PASS / VISUAL REVIEW HOLD / 게임·런타임·APK 미연결.** 승인된 원화 5종과 Sea Ledger 원본 말 GLB의 해시를 검증한다. 기존 character_maker 및 원화는 읽기 전용. V3 보고서/인간 10종 판독은 보존하고 이 독립 폴더만 변경한다.

## 재현 (단일 명령)

```sh
python run_maker.py --repo /path/to/jaewoon-games \
  --godot /path/to/Godot_v4.3-stable_linux.x86_64 \
  --previous /path/to/confirmed-v3-output
python saddle_contact.py
```

이미 입력 5종을 정확히 staging 했다면 --repo 생략. 실제 실행: Python maker → 비율 retarget → 구조 검증 → 독립 재실행 바이트 비교 → Godot 4.3 움직임·안장·실제 editor LOD import → Blender 4.3.2 18 프레임→ 바닥 검사·원화 비교. 실제 전체 실행 exit 0. 원화나 중간 파일을 중복 저장하거나 게임에 등록하지 않는다. --technical-only는 명시적 기술 검토용이며 시각 검수 증거로 취급하지 않는다.

## 제작기 자체 고도화

- `horse_projection.py` : 실제 픽셀에서 수동 지정된 해부학 영역 12개 × 정면/옆/후면 crop 36개를 단일 2048² atlas에 넣는다. 배경·가림 영역은 같은 원화의 최근접 유효 픽셀로 채우고 각 실제 면의 법선에 따라 시점별 UV를 분리한다. 범용 AI 추론이 아니라 승인된 말 원화 family용 결정적 보조기다.
- `horse_style.py` : 닫힌 한쪽 갈기 연속 볼륨·겹친 곡선 락·큰 꼬리 중심+분리 뭉치, 얇고 굵은 관절머리를 가진 곡선 뼈 샤프트, Bevel 견갑판, 실제 골반 개구부. 해골마 갈비뼈 세로 휨을 키우고 앞뒤 길이 차이를 주었다.
- `proportion_retarget.py` : 원화 정면의 발목/발굽 픽셀 폭 비율 기병 .3902/해골 .4340에 따라 하퇴 수축 계수 각각 .3504/.3351 적용. V3 목/다리/골반 rest 비율 유지, 기존 760 회전 채널/키 바이트 그대로. 기존 39 관절명, 20 모션, 원본 BIN prefix 보존. Rest 위치와 inverse bind, 골반 translation 및 saddle 전용 translation/rotation은 재계산한다. 절대 포즈 동일이라고 주장하지 않는다.
- `maker_qa.py` : 실제 사용 정점의 유한값/단위 법선, UV 범위, 면적, triangle limit, semantic face count, 원본 해시, 실제 재실행 동일성을 검사한다. 원래 귀 압축에서 상쇄되던 232개 zero normal을 실제 면 법선으로 복원, remap 미사용 정점을 제거. 살아 있는 말 본체 rump의 미세면 7개(면 두배 면적 1e-6 미만)만 제거하여 native LOD 경고를 해결했다. 두 출력 모두 최종 GLB 바이트 완전 동일 재실행 확인.
- `audit_native_lods.py` + `lod_probe.gd` : 실제 Godot editor import로 생성한 ArrayMesh의 직렬화 LOD 인덱스를 직접 검사한다. 단순 예상 LOD가 아니다.

## 실제 산출

| 모델 | 삼각형 | 골격 | 원본 클립 | atlas/재질 | 원화 투영면 정면/옆/후면 |
|---|---:|---:|---:|---:|---:|
| 기병마 | 11,723 | 39 | 20 | 1/1 | 267 / 515 / 222 |
| 해골마 | 10,587 | 39 | 20 | 1/1 | 1,964 / 3,249 / 1,907 |

해골마의 ribs, pelvis, shoulder, upper/lower_leg, neck_bone, skull, jaw, joint와 hair에 원화 투영. 기병마 본체는 원래 원화 전신 투영을 유지하고 헤어·꼬리의 새 표면에 독립 시점 투영. 실제 마구 원화의 안장/천/고삐는 V3 유지. 모델 tri ≤ 12k, 면적0 면 0개, 단일 텍스처/재질. 동일 스케일 원화 마스크 IoU 기병 .5255→.5240 (소폭 낮아짐), 해골 .3633→.3782 (개선). 원화는 마구 없는 모습이고 모델의 마구가 포함되어 정확한 상용 승인 점수가 아니다. 외형의 세부 원화 차이, 갈기/꼬리 밀도, 해골 목·턱·갈비뼈 표현은 시각 검수 HOLD.

## 실제 네이티브 검증

- Godot4.3 source-relative rotation basis 최대차 0, 39 관절 이름·20 클립 그대로. 안장 Node3D 위치 오차 최대 .237mm, basis 9.56e-6. 원본 발굽 최저량 보존용 골반 보정 최대 idle .371mm, walk 13.213mm, run 87.172mm. Blender 보간 실측 idle −.4mm, walk −.9…4.8mm, run −24…242mm. 원본 달리기의 공중 구간/침투는 남아 있으며 완전 접지 승인 아님.
- 실제 안장 벽면의 하단 모서리 56개와 안장보 140면 최근접 거리(24 시점): 최대 중앙값 기병 6.75mm/해골 10.87mm, 최대 edge 17.61/25.02mm. unsigned 거리이며 라이더 접촉/관통 완전 검증은 아님.
- 실제 Godot4.3 editor LOD 수준 기병 9/해골 7; 실제 index 범위 오류 0, index degenerate 0, nonfinite-normal 경고 0(직전 1). 기병 본체 8785→6119→3059→1529→765; 해골 골격 7444→4832→2416→1208. 소형 mouth는 LOD 없음. 시각 LOD 승인은 별도. Headless test 종료시 dummy renderer mesh null teardown 메시지 1회는 테스트 실패가 아니며 기록은 native JSON 기준이다.
- 실제 Blender4.3.2 밝은 회색 스튜디오 이미지 18장(대기/걷기/달리기 정면/옆/45°). 원화 대 실제 비교 2장 및 V3 대비 고정 스케일 겹침 비교 2장. CPU Blender의 denoiser 미지원으로 실제 16 samples 원본 캡처 그대로 사용했다.

## 증거 파일

`output/cavalry_mount.glb`, `output/knight_mount.glb` 실제 파일. `build_receipt.json`, `structural_validation.json`, `maker_qa.json`, `proportion_retarget.json`, `native_godot43.json`, `native_blender_*.json`, `native_lod_audit.json`, `ground_samples.json`, `saddle_contact.json`, `silhouette_metrics.json` 모두 실제 실행 결과. `*_motion_contact.jpg` 18 실제 캡처; `*_source_vs_actual.jpg` 2 비교; `*_silhouette_same_scale.jpg` 2 동일 스케일 겹침. V2 `revision_metrics.json` 및 인간 10종 판독은 보존. 게임 등록/병합/상용 승인 미실시.
