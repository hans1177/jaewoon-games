# 기능우선 통합 후보 — 감독에게 전달 (실게임 미반영)

감독 #23747 댓글 8315729846, 오너 확정 2:0 즉시 종료 및 1:1 시 3막. 기존 V2 #23756 HEAD c36f1e82615dd47c7579c3d6a91d608f17ed06b5에서 분리한 child draft. 메인/실제 UI/제작기/게임 자산을 바꾸지 않았다. `scripts/battle.gd` 및 `scripts/cards.gd`가 감독의 기능 연결 후보, 그 밖의 파일은 검수용.
 
## 변경
- 2승 즉시 `finished=true`: 2:0이면 tick240/60초, 2개 stage, 각 10장 투입. **3막 step/deploy/이벤트 없음**, `step()` 반복에도 변화 없음. 1:1이면 3막, 최대90초.
- 감독 무승부 **후보**: 첫 2막에 무승부가 끼어 2승이 없다면 3막 진행. 최종 2승 미충족 때 3막 끝 생존 체력+방어막 절반 우위로 승자, 동점이면 무승부. 오너 §7 무승부 경계는 별도 최종 승인 전임. 1승+2무면 3막이 동률이므로 이 후보상 무승부. 2무+3막 승리라면 해당 최종 전력 우위 팀 승리. 2승은 항상 최우선. 승점 바꾸지 않음.
- 원본 26개 행 및 V2 전체 34개 행/14개 특수/6리더/기존 병사 숫자·언데드 배율·기존 능력과 후보 비용 모두 동일. GAME_DESIGN L18 등급 표를 카드 ID별 명시: 일반(common)11, 희귀(rare)17은 최대2; 영웅(hero)4, 전설(legendary)2 최대1. 초기 등급은 기존 비용 구간에서 고정한 편성 희귀도, 영웅 캐릭터 병과 분류와 별개. 향후 비용 수정이 중복 제한을 바꾸지 않음.

## 이벤트 연결 계약
기존 `emit_event(kind, side, card, magnitude=0)` 그대로 5필드 `tick,kind,side,card,value`. 경계 이벤트만 아래로 표준화. `act_score` old review 이벤트를 `act_end`로 대체, 동일 막 점수 중복 이벤트 없음.
| kind | side | card | value |
|--|--|--|--|
| act_start | -1 | act_1/2/3 | 막 번호 |
| act_end | 0/1 승자, -1 무 | act_N | 점수 1 또는 0 |
| match_decided | 0/1 승자, -1 무 | act_N | 실제 승점 최대값 |
| leader_selected / leader_active / leader_passive / leader_passive_heal | 0/1 | LEADERS ID | 대상 수 또는 실제 해당 효과량 |
| spell | 사용 측 | CARDS ID | 기존 0 (실제 성공 1회) |
| special_effect | 사용 측 | CARDS ID | 별도 실제 효과량 (기병 첫 강화 공격 등), 캐스팅 중복으로 연출하지 않기 |
| expire | 사용 측 | CARDS ID | 기존 0 (막 경계에 조건 미충족/침묵 지연 등으로 미발동 카드 1회) |
| spell_delayed_silence | 지연된 측 | CARDS ID | 기존 0, 같은 잠금에 한 번 |
기존 deploy/spawn/hit/death/revive/soul 등 유지. 막 전투 효과와 미사용 카드 expire 후 act_end, 마지막에 match_decided 한 번. terminal 이후 이벤트 추가 금지. `spell`이 발동 연출 trigger, `expire`가 불발 표시다. 불발은 시도마다 스팸하지 않음. UI는 side=-1 lifecycle을 CARDS 인덱싱하지 않는다. 

## 실제 Godot4.3 결과
- 정확한 V2 battle d9dbab332922bedbc8fec0142988fc8b7a887461 / cards 5d375f473f32e7694a5387c1b81381d8437a5f1b 에서 후보 battle 4b8795d8938a933e26af89427ec154e5f8df315a / cards daaeb3b3ac86c45b0df15de6775a8ab88d0147e7. 원본 simulate.gd Git775511dcb639ddc538cc8eb567de634c7f2fd30c unchanged 테스트 exit1 expected: old fixed90초/3막/15+15 assertions. 실제 기본 2:0 60초, deploy10+10, act starts/end 각2, match_decided1. 동적 stage assertions만 고친 `simulate_candidate.gd` 실제 exit0 (그 외 이전 복제·revive·spell·덱 변경 검증 보존).
- 통합 실제 contract **62/62**, 27개 점수 패턴 (2승/세 무승부/1승2무/1승1패1무), 14개 특수 실발동/무대상 또는 조건, 여섯 리더 passives/one active, exact 34 rows, 비용91 거부, 15슬롯·혼합·중복·중립5·막 유닛≥2·잘못된 ID type. 실제 대표13판(기본1+seeded12; seed20270103/20270104)와 기본 replay: 60초12, 90초1, H/U2:0 모두; 1:1 뒤 3막 2:1. Terminal tick/events/units/pending 불변 보장. 이건 기능 검증이지 밸런스 sweep이 아니다.
- UI 정확 main 원본 Git15c4fe3c57193e8548f6f889cedbf8859a15bac2 복사본에서 `UI_ADAPTER.patch` dry-run/apply 성공. 패치에서 필요한 3개 실제 메서드(_show_results/_active_battle_act/_effect) 동일 추출 검증, 실제 engine replay + Control fixtures 결과 PASS, 2행/3행/다시2행 결과 표시, 마지막 실제 막 index1/2/1, 시간·승점 요약, 34개 row 안전 및 새 8개 설명 확인. **전체 게임 UI 씬, 새 카드 원화·FX, leader 선택 화면 연결 검증 아님**. 

## 감독의 실제 게임 UI 연동에 남은 일
- 원본 main.gd 결과 guard(stages.size()!=3), 3행 고정 결과, 60초에 active3 표시와 legacy smoke fixed 360/90/3은 별첨 review patch로 해결할 후보. 즉시 2:0 결과 화면, 3막 panel 숨김, rematch row 복구. 
- 기존 도감 tile 10개와 주문 탭 6장 기준이어서 14특수 중 뒤4장 표시/선택 안 됨. Scroll 금지 원칙대로 종족 특수·공용 탭 또는 페이지화 필요. 원본 full smoke의 6/26 고정도 실제 14/34에 수정. 초기 8특수 원화 연결, 현 `ArenaView.show_events` 기본 spell 처리에 8개 전용 효과 연결, leader 버튼 잠금 해제 및 실제 선택 ID를 `Battle.begin(..., human_leader, undead_leader)`에 넘기는 것은 감독 역할. 새 카드/리더를 실제로 표시·선택하기 전 완전 UI 호환 주장 금지.
- 패치 대상은 위 pinned main 파일; actual main 최신 상태에서 감독 검토/rebase 필요. 기존 우승률 수치는 #23756 그대로, 비용 튜닝과 전술 다양성은 실제 플레이 후. 병사 수치나 다른 기획 변경 없음.

## 실행 재현
이 폴더를 별도 scratch project로 복사하고 .gdignore 제외:
```sh
GODOT=/path/to/Godot_v4.3-stable_linux.x86_64
mkdir -p output
"$GODOT" --headless --path . -s scripts/simulate.gd # expected exit1 (legacy 90s assertion)
"$GODOT" --headless --path . -s scripts/simulate_candidate.gd # expected exit0
"$GODOT" --headless --path . -s scripts/integration_contract.gd # 62/62
"$GODOT" --headless --path . -s scripts/ui_caller_contract.gd # extracted methods, requires contract output
```
