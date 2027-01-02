# 게임에 들어간 캐릭터 모델
파일 이름 = 카드 이름. `scripts/models.gd` 가 `idle walk attack hit death` 를 모두 가진 파일만 쓸 수 있다고 본다.

| 파일 | 원본 | 승인 |
|---|---|---|
| `sword.glb` | `art/review/character-maker-20270102/lite/a_sword_cast.glb` | 마감 84점(기준 70), 구조 검수 통과 |
| `spear.glb` | `recipes/a_spear.json` 로 제작기가 만든 게임용 모델 | 마감 80점(기준 70), 구조 검수 통과 |
| `archer.glb` | `recipes/a_archer.json` 로 제작기가 만든 게임용 모델 | 마감 76점(기준 70), 구조 검수 통과. 남은 흠: 앞에서 보이는 머리 묶음 끈이 빠짐 |
| `bones.glb` | `tools/undead_maker/structural_review/bones_structural.glb` | 최종 외형 승인(#20742, 게임 거리), 구조 검수 통과 |
| `bone_archer.glb` | `tools/undead_maker/structural_review/bone_archer_structural.glb` | 최종 외형 승인(#20742, 게임 거리), 구조 검수 통과 |
| `bone_shield.glb` | `tools/undead_maker/bone_shield/output/bone_shield.glb` | 최종 외형 승인(#20742, 게임 거리), 구조 검수 통과 |
| `knight.glb` | `tools/undead_maker/knight/output/knight.glb` (#23674) | 최종 외형 승인(#20742, 게임 거리), 구조 검수 통과. 탄 사람의 몸통 길이로 크기를 맞춘다 |
| `ghoul.glb` | `tools/undead_maker/ghoul/output/ghoul_v4_final.glb` (#23694, 45c2d3c) | 전장 촬영으로 게임 거리 합격, 구조 검수 통과. 남은 흠: 원화보다 다리가 조금 짧음 |
| `zombie.glb` | `tools/undead_maker/zombie/output/zombie_back_weights.glb` (#23703, V7에서 등판 가중치만 고침) | 전장 촬영으로 게임 거리 합격, 구조 검수 통과. 남은 흠: 가져올 때 먼 거리용 면 경고 1회 |
| `soul.glb` | `tools/undead_maker/soul/output/soul.glb` (#23706, 51b8bfe) | 게임 거리 합격, 구조 검수 통과. 남은 흠: 쓰러질 때 랜턴이 뒤집힘 |
| `necromancer.glb` | `tools/undead_maker/necromancer/output/necromancer_attached.glb` (#23708, 75b8910) | 게임 거리 합격, 구조 검수 통과. 남은 흠: 어깨가 각짐, 쓰러질 때 지팡이 끝이 바닥 아래로 들어감 |
| `lich.glb` | `tools/undead_maker/lich/output/lich.glb` (#23713) | 게임 거리 합격, 구조 검수 통과 |
| `morden.glb` | `tools/undead_maker/morden/output/morden_attached.glb` (#23711, 96cdd1f) | 게임 거리 합격, 구조 검수 통과. 남은 흠: 허리띠 무늬가 단순하고 가져올 때 먼 거리용 면 경고 |
| `royal.glb` | `tools/undead_maker/royal/side_review/royal_side.glb` (#23721, GPT) | 전장 촬영으로 게임 거리 합격, 구조 검수 통과. 전투 동작은 모션 제작기로 입힘. 1.15배로 세움. 남은 흠: 허리판·자락이 크게 움직일 때 조금 뜸 |
| `standard.glb` | 몸 `tools/undead_maker/standard` (#23746, GPT) + 머리 캐릭터 제작기 `a_standard` | `head_swap.py` 로 합침. 깃발은 옆 화면에서 보이게 돌림. 전장 촬영으로 확인, 1.12배. 남은 흠: 깃발이 바람에 따로 펄럭이지 않음, 쓰러질 때 깃대 끝이 바닥 아래 약 43mm |
| `paladin.glb` | 몸 `tools/undead_maker/paladin` (#23748, GPT) + 머리 캐릭터 제작기 `a_paladin` | `head_swap.py` 로 합침, 사망 동작은 모션 제작기로 부드럽게(초당 815→390도). 남은 흠: 대기 자세가 낮아 작아 보임 |
| `cavalry.glb` | `tools/undead_maker/cavalry` (#23751, GPT) | 말+기수 두 뼈대(`rider_`). 전장 촬영으로 확인. 남은 흠: 말 입 조각이 구조 검사에 걸림(승인된 말 원본 그대로), 달릴 때 고삐와 손이 약 3cm 벌어짐, 전투 추가 동작 없음 |
| `shield.glb` | 몸 `tools/undead_maker/shieldman` (#23757, GPT) + 머리 `a_shieldman` | 합침 도구로 목을 깃 속으로 오므림. 남은 흠: 공격·사망 때 칼과 방패 끝이 바닥 아래로 조금 들어감, 깃 안쪽 목이 어두움 |
| `priest.glb` | 몸 `tools/undead_maker/priest` (#23759, GPT) + 머리 `a_priest` | 남은 흠: 쓰러질 때 치마와 지팡이가 바닥 아래로 약 10cm 들어감, 치유 전용 동작 없음(지팡이 공격 동작을 씀) |
| `leon.glb` | 몸·말 `tools/undead_maker/leon` (#23762, GPT) + 머리 `a_leon` | 말+기수 두 뼈대. 엇나간 고삐 이음 조각은 뗌(경기병도 같이). 남은 흠: 말 입 조각이 구조 검사에 걸림(원본 그대로), 전투 추가 동작 없음 |
- 병사 키는 `arena_view.gd` 의 체격표 `BUILD` 로 맞춘다. 정수리 높이를 재서 정한 값이다
- 만드는 법: `tools/character_maker/game_models.py`. 해골 병사들의 `hit` `death` 는 같은 뼈대인 인간 병사에서 옮겼다
- 2027-01-02 오너 지시로 합격한 모델만 넣음. 실제 휴대폰 속도는 아직 재지 않았다
- 인간 병사에는 `tools/character_maker/battle_clips.sh` 로 전투 동작 13가지를 더했다(쓰러짐 death2~4, knockdown, getup, parry, counter, clash, stagger, roll, slip). 없는 모델은 기본 동작을 쓴다
- 해골 셋의 death2·clash·knockdown·getup 은 GPT 동작(#23709 #23714)이고 해골궁수·방패병에는 옮겨 넣었다. 쓰러지는 동작은 모두 `death_clips.py`(언데드는 `ONLY=soften`)로 초당 400도 안팎까지 부드럽게 했다. 죽음의 기사는 #23735 의 부드러운 사망 동작을 쓴다
