# 인간 전용 특수카드 원화 (감독 검수용)

공식 기획서 `GAME_DESIGN.md` 4절 인간 특수 15종. 기존 `bless.webp`(신성축복), `order.webp`(총공격)은 그대로 두고, 누락 13종의 **별도 실제 원화**를 채웠습니다.

| 원화 키(등록 ID 아님) | 공식 카드명 | 문서 효과 |
|---|---|---|
| [ironwall_formation](ironwall_formation.png) | 철벽진형 | 방어 |
| [kings_command](kings_command.png) | 왕의 명령 | 병과 강화 |
| [holy_purification](holy_purification.png) | 신성정화 | 정화 |
| [emergency_healing](emergency_healing.png) | 응급치료 | 회복 |
| [arrow_rain](arrow_rain.png) | 화살비 | 후방 광역 |
| [focused_bombardment](focused_bombardment.png) | 집중포격 | 밀집 공격 |
| [cavalry_charge](cavalry_charge.png) | 기병돌격 | 재돌격 |
| [reinforcements](reinforcements.png) | 지원군 | 보병 |
| [royal_conscription](royal_conscription.png) | 왕실징집 | 일반 병력 |
| [war_cry](war_cry.png) | 전장의 함성 | 공포 해제 |
| [desperate_resolve](desperate_resolve.png) | 결사항전 | 저체력 강화 |
| [magic_blockade](magic_blockade.png) | 마법봉쇄 | 시전 방해 |
| [final_defensive_line](final_defensive_line.png) | 최후의 방어선 | 위기 보호막 |

- 원화: 각 1254×1254 RGB8 PNG, 개별 생성·시각 검수. 기존 특수 카드 480×480 WebP와 맞는 정사각 구도. 남색·금빛 별 문양과 전장에서 발생할 사건이 읽히도록 설계. 각 이미지는 별도 소스 파일(카드 프레임/글자 없음).
- [manifest.json](manifest.json): 공식 기획서 기준, 원본 SHA256·Git blob·실측 크기·생성 프롬프트·기존 2장 정확 참조. 정확한 생성 모델 영수증은 확인되지 않으므로 확정 주장하지 않음.
- 신규 카드 ID/비용/등급/능력 수치/발동 규칙 또는 게임 등록을 이 PR에서 만들지 않습니다. 자산 검수 승인 후 게임 담당이 480×480 WebP 출력 및 카드 데이터/VFX와 연결. 일반/정예/영웅 유닛 제작이나 공용 특수카드는 범위 밖입니다.
