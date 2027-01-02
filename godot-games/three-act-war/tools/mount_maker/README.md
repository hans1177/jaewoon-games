# 삼막전쟁 말 제작기 — 독립 검토본
**TECHNICAL PASS · VISUAL REVIEW HOLD · 게임/배포 미연결.** 기존 character_maker 및 arena/runtime 불변. 이 폴더만 추가한다.

## 재현
실제 저장소 루트 경로로 먼저 원화를 복사한다. 시스템 의존성은 Python + numpy, scipy, Pillow, Blender4.3, Godot4.3. 소스 Git blob이 하나라도 다르면 중단한다. Python 환경에서 다음을 실행한다.

```sh
python stage_inputs.py /path/to/jaewoon-games
python mount_maker.py
python validate_glb.py
python measure_revision.py --previous /path/to/previous/output
blender -b -t 8 --python render_mounts.py
blender -b -t 4 --python check_ground.py
python compose_preview.py
/path/to/Godot_v4.3-stable_linux.x86_64 --headless --path . --script native_test.gd
```

원화 원본은 저장소 기존 경로에서 읽고 새 파일로 복사할 뿐, 소스 이미지를 중복 저장하지 않는다. `input/`과 각종 진단 로그/임시 캐시 생성물은 이 PR에 포함하지 않는다. `.gdignore`는 런타임 게임 에셋과 분리하기 위한 파일이다. 직접 검증 스크립트 실행만 한다.

## 실제 제작 결과
| 변형 | 삼각형 | 원래 관절 | 전체 기존 모션 | 재질/이미지 |
|---|---:|---:|---:|---:|
| 인간 기병/백마 | 11,978 | 39 | 20 | 1/1 |
| 언데드 기병/해골마 | 10,695 | 39 | 20 | 1/1 |

- `output/cavalry_mount.glb`, `output/knight_mount.glb` 실제 GLB.
- 원본 Sea Ledger horse.glb의 전체 BIN prefix, 원래 39개 관절 또는 780개 기존 애니메이션 채널/샘플러의 순서와 데이터 보존. 해골마는 원래 rig, 재가공 발굽/귀를 쓰고, 크라니움·주둥이 뼈·분리 아래턱·검은 안와/치열·개방 리브/사지 골격을 새로 만든다. 새 saddle reference용 2 채널/clip만 append한다. 원본이 가진 mouth 면적 0인 삼각형 28개를 제거했고, 두 출력의 면적 0 삼각형은 0개이다.
- 원화 색 그대로의 패널 투영 UV + 회색 배경 가장자리 샘플 제거 + 정확한 마구 원화 색/문양을 투영한 2048×2048 임베디드 PNG 1장. 철/가죽/천등을 별개 이미지로 넣지 않는다. 원화 가죽 색을 실제 안장에 투영해 등 높이를 원본 형상으로 계산하고 안장보와 띠를 몸통 단면에 맞추었다. UV 샘플이 다른 팔레트 영역을 가로지르며 발생하던 백색/청록 번짐을 연속 재질별 atlas tile로 개선하였다. 목선을 따르는 16 갈기 뭉치 및 7 꼬리 뭉치, 무릎/발목 경계와 발굽 색/형상, 해골마 눈/볼/턱의 구분을 추가했다.
- `saddle`는 +Y up/+Z forward, 기본 월드 위치 (0, 1.734, .035)m. Godot4.3에 bone child를 직접 추가하면 40번째 관절로 변환되는 현상을 확인하고, 이를 피하여 spine2의 기존 애니메이션 기준점 위치/회전을 정확한 원본 time key에서 계산해 별도 Node3D 채널로 저장했다. 기존 39개 관절에 더 붙이는 관절이 아니다.
- Godot 4.3 headless 네이티브 로드: 39/39 골격 이름/20 애니메이션 이름 동일. idle/walk/run 24 샘플 ×39 관절/말 각각의 원본 대비 bone pose delta 0. saddle 최대 거리 오차 0.237mm, 기준 방향 벡터 최대 오차 0.00000956. Native 검증은 실제 모션을 평가했으며 모든 세 구간 움직임 확인.
- Blender 4.3 실제 GLB 불러오기·동작 평가 후 정면/옆면/45° 3×3 캡처(각 말 9, 총18). 증거의 run side camera framing을 넓혀 꼬리가 잘리지 않게 함. Blender floor world z=-0.001m. 실제 기하 수정 후 발 접촉 검증 (idle -0.4mm, walk 약 -0.9~5.4mm, run -28.5~244.2mm의 원본 공중 phase 포함). 수정으로 원래 모션을 훼손하거나 바닥 위치를 화면마다 이동시키지 않았다.

## 판정
기술 요구(≤12,000 삼각형/1 임베디드 텍스처/39 관절 이름 유지, 3개 기존 모션, 움직이는 saddle Node3D) 통과. 말/해골마는 **검토 후보**이고 상용 품질 승인은 아니다. 원본 모션의 전 관절 경로를 바꾸지 않고 새 꼬리의 distal 혼합 weight를 수정: run .23 시점 꼬리 각도(아래축 기준) 84.92°→46.20°, 수직 낙차 97.95→664.52mm. 24 모션 시점의 안장 밑면-안장보 최근접 거리 중앙값 최대 기병 4.53mm/해골마 11.87mm, 가장자리 최대 17.61/25.02mm. 실제 rider 접촉과 해골마 목/골반, 마구 원화 입체 차이 및 원본 달리기 자세는 여전히 시각 검토가 필요하다. 후속 실제 승마 캐릭터 파지·안장 착석·관통 및 상용 외형 검수는 필요. 게임에 등록하지 않았다.

`output/build_receipt.json`, `output/structural_validation.json`, `output/native_godot43.json`, `output/native_blender_*.json`, `output/ground_samples.json`및 `output/revision_metrics.json`은 실제 실행 결과다. `output/*_motion_contact.jpg` 18실제 캡처, `output/*_source_vs_actual.jpg` 기존 원화와 실제 idle 비교.
