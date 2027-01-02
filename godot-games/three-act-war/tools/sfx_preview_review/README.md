# 절제된 전장 효과음 시험 (대사 없음)

오너 01:18 KST 음성 제거·효과음 대체, 01:22 과한 연출 금지 및 캐릭터 제작 우선 지시. 이 변경은 검토용 독립 draft이며 실제 게임 메인에 반영되지 않았습니다. AI 대사, 외부 보이스, 배경음악 또는 다른 게임의 음원을 포함하지 않습니다. 기존 합성음성 검토 PR #23677은 별도 비활성 기록으로 보존합니다.

## 듣기
전투 진입 → 조작 펼치기 → **효과음 OFF** 버튼을 눌러 ON. 앱 시작 기본 OFF이며 시험용 선택 상태는 현재 실행 동안 유지됩니다. 끄기, 전투 정지, 결과, 덱으로 복귀 시 현재 효과음 중단. 각 재전투는 재생 제한 상태 초기화. 전투 화면의 평상시 접힌 조작 영역은 유지합니다.

## 실제 카드/전투 이벤트 대응
| 소리 | 기존 이벤트 |
|---|---|
| 금속·충격, 원거리 적중, 돌격 병종의 묵직한 접촉 | 기존 `hit`와 이미 등록된 병과 (tank/melee/spear 등 → metal, ranged → ranged, charge → charge) |
| 신성축복 보호막 | 성공한 `spell:bless` |
| 총공격, 화염구, 정화, 집단부활, 부패의 안개 | 성공한 `spell:order/fire/cleanse/revive/mist` |
| 부활, 치유 | 실제 엔진의 `revive`, `heal` |

독립 block/charge 특수 판정을 새로 만들지 않습니다. 일반 병종 충돌도 실제 hit 시에만. 새로 스폰되는 병사별, 주문 만료, 카드 배치, 영웅 대사, 사망, 루프 음원은 재생하지 않습니다. 전투 엔진/카드 규칙은 그대로입니다.

효과음 한 개만 재생, 일반 효과는 벽시계 360ms 제한, 특수 650ms, 치유 1500ms. 특수카드 성공 시 진행 중인 일반 충격의 짧은 꼬리만 교체 가능(동시 재생 없음). 큐와 재생 지연 보충 없음. 단일 플레이어 -7dB, 0.24~0.60초, 83,751바이트 OGG 10개.

## 원본/권리
프로젝트를 위해 독립적인 노이즈·필터·감쇠 공명·짧은 충격 레이어를 합성했습니다. 외부 음원, 성우, 음성 모델, 음악, 샘플팩, 다른 게임 리소스 사용 없음. 무료 로컬 NumPy/SciPy/FFmpeg 생성; 외부 음원 이용료 없음. 원본 생성 스크립트 `tools/generate_sfx_preview.py`, 실제 OGG SHA-256·FFmpeg 디코딩 결과 `receipt.json`. 음원 및 스크립트는 검토 전용 제출; 휴대폰 청감/상용 음질은 오너 확인 필요.

## Native 검증
- 베이스 main 64b1c25b97b94164faefe7ada36f8da7459d5640, 프로젝트 실행 파일/자산 74개를 blob SHA·크기 정확 일치 확인. Godot 4.3 official.77dcf97d8, 실행 바이너리 SHA256 6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd.
- 실제 OGG 10/10 디코드, peak 0.76204 이하, clipping 없음. 실제 Godot import exit 0.
- `godot --headless --path . --resolution 1280x720 --script res://tools/sfx_preview_smoke.gd` 실제 메인 장면 시작/로딩/전장, UI 버튼, 오디오 재생 위치 진행, 90초 종료, 카드·전투 결과/이벤트 배열이 기존 엔진 별도 실행과 완전히 동일, 3개 유효 덱의 실제 이벤트 10/10, 순차 재생·제한·중단·초기화 검증: 49 checks true, 실패0, exit0.
- 메인 기존 Korean smoke `godot --headless --path . --resolution 1280x720 -- --smoke`: 26 카드, 3막, HUD, 360 카메라 체크, 결과/리셋 검증 true, exit0.
- Headless Dummy renderer 종료 `mesh_get_surface_count` 오류 5회는 손대지 않은 원본에서도 동일 5회 재현. 명시적 SceneTree 검사 harness는 종료 시 ObjectDB/resource 경고를 추가로 출력; 표준 main smoke에는 해당 resource 경고 없음. 실제 휴대폰/스피커 출력과 상용 품질, 장시간 실기기 검증 미실시. 
- 실제 로그 `sfx_smoke.log`, `baseline.log`, `main_smoke.log` 보존. 가용한 소리 10개 이상 확대하지 않음. 검토 후에도 캐릭터 개발 우선.
