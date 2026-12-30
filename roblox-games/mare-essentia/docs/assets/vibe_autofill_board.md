# 바이브 자동 채우기 라우터

갱신: 2026-12-21 19:12 UTC · `tools/vibe_autofill.py` (6시간마다 `vibe-autofill.yml`)

> 슬롯 이름 = 자산 이름이라 등록되는 순간 게임이 그 이름으로 찾아 연결한다(항구 `PortScene.cultureSlot`, 탐험 `FieldScene`, 해전 `NavalBattle`).

| 경로 | 남은 슬롯 |
|---|---:|
| 가로등 → vibe-town-props(항구 씨앗 변형) | 166 |
| 특산 가판대 → vibe-town-props(진열 품목 그대로) | 923 |
| 광장 → 문화권 묶음 공용으로 이미 채움 | 166 |
| 탐험 지형 → vibe-field-backdrops 3시간 순환 | 512 |
| 바다 원경 → vibe-field-backdrops 3시간 순환 | 81 |
| 건물(집·랜드마크·공방) → 생성기 없음(건물은 마지막) | 2380 |
| 동물 → 생성기 종 추가 필요 | 47 |
| 기타 | 0 |

## 이번 순환에 보낸 것 (0)


## 생성기 종 추가가 필요한 동물

- `am_anaconda`
- `am_cod_grand`
- `am_iguana`
- `am_lobster_spiny`
- `am_manatee_carib`
- `am_manowar_jelly`
- `am_piranha`
- `pac_birdwing`
- `pac_giant_tortoise`
- `pac_great_barrier_fish`
- `pac_humpback`
- `pac_sea_otter`
- `zoo_bird_paradise`
- `zoo_blue_whale`
- `zoo_camel`
- `zoo_chameleon`
- `zoo_cormorant`
- `zoo_crane`
- `zoo_cuttlefish`
- `zoo_dugong`
- `zoo_eider`
- `zoo_flamingo`
- `zoo_flamingo_lake`
- `zoo_frigatebird`
- `zoo_giant_clam`
- `zoo_koi`
- `zoo_lagoon_birds`
- `zoo_lobster_blue`
- `zoo_manatee`
- `zoo_manta`
- `zoo_narwhal`
- `zoo_nautilus`
- `zoo_octopus`
- `zoo_parrot`
- `zoo_pearl_oyster`
- `zoo_pelican`
- `zoo_puffin`
- `zoo_reindeer`
- `zoo_sea_cucumber`
- `zoo_sea_lion`
- `zoo_sea_snake`
- `zoo_sea_turtle`
- `zoo_seahorse`
- `zoo_seal`
- `zoo_skate`
- `zoo_stork`
- `zoo_tern`
