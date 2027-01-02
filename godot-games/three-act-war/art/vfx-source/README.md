# 전장 VFX 원화 (감독 요청)

10/10 PNG 제작 완료. 모든 파일은 source-only / draft이며 게임 연결·타이밍·성능 검수는 별도입니다.

| 파일 | 규격 | 합성 |
|---|---|---|
| `human_lion_sun_circle.png` | 512×512 | Additive (black=0) |
| `undead_skull_rune_circle.png` | 512×512 | Additive (black=0) |
| `slash_gold.png` | 512×512 | Additive (black=0) |
| `slash_teal.png` | 512×512 | Additive (black=0) |
| `ghoul_claw_trails.png` | 512×512 | Additive (black=0) |
| `soul_flame.png` | 512×512 | Additive (black=0) |
| `healing_light.png` | 512×512 | Additive (black=0) |
| `protective_dome.png` | 512×512 | Additive (black=0) |
| `fire_explosion_2x2.png` | 1024×1024 | Additive (black=0) |
| `dust_cloud.png` | 512×512 | Alpha |

폭발은 TL→TR→BL→BR 순서, 4개 독립 512px 셀. 24px 이상 여백 검증. `SOURCE_INDEX.json`에 원본·최종 해시, 실제 픽셀 측정 및 보정 이력.

기존 리치 전용 원화와 게임 데이터/런타임 변경 없음. 감독 Claude가 기존 타격·치유·부활·주문 이벤트에 연결/타이밍/성능 검수.
