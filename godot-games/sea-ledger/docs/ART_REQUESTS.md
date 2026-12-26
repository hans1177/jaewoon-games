# 제작 요청서 (자동 생성 · tools/art_requests.py)

순서는 오너 지시(2026-12-26 13:01): **지식카드 그림 완료 → 그 그림을 원화로 3D 괴물 제작.**
지식카드 그림은 ChatGPT 직접 제작만 허용. 완성본은 `roblox-games/mare-essentia/assets/cardart/<id>.png` + `.license.json`(PROJECT_ORIGINAL_ART).

## 괴물 원화 규격
- 파일 이름 `mon_<id>.png`. 엮인 카드는 대부분 유물·유적 그림이라 괴물 모습이 없다 → 괴물이 직접 나오는 카드 그림을 따로 그린다.
- 카드 그림 한 장이 그대로 원화다: 전신이 다 보이게, 3/4 정면, 배경은 사는 곳. 무엇인지 알아볼 특징(뿔·꼬리·무늬)을 가리지 않는다.
- 3D 는 그림의 실루엣·대표색 5개·특징 3개를 맞춘다. 동작 7개(Idle·Walk·Run·Attack·Attack_Heavy·Hit·Death), 삼각형 1만 안팎, 표면은 색칠 한 겹이 아니라 색·요철·거칠기 그림(1024) 세 장. 도형을 이어 붙인 티, 한 덩어리 색은 불합격(기존 15종이 이래서 전부 뺐다).
- 사람 모습인 것은 옷을 다 갖춰 입힌다(노출 없음).

## ① 지식카드 그림 571장
괴물이 걸린 것 → 의뢰에 많이 나오는 것 → 등급 순.

| # | id | 이름 | 분야 | 등급 | 의뢰 | 괴물 |
|--|--|--|--|--|--|--|
| 1 | relic_amphora | 고대 암포라 | Relic | Uncommon | 5 | 라미아 |
| 2 | relic_mosaic | 모자이크 조각 | Relic | Rare | 4 | 키클롭스 |
| 3 | relic_dhow_model | 다우선 모형 | Relic | Uncommon | 4 | 로크 |
| 4 | relic_buddha_head | 불상 머리 | Relic | Rare | 3 | 강시 |
| 5 | relic_ming_vase | 명대 자기 | Relic | Rare | 3 | 강시 |
| 6 | relic_rune_stone | 룬 문자 비석 | Relic | Rare | 3 | 드라우그 |
| 7 | relic_samurai_helm | 무사의 투구 | Relic | Rare | 3 | 오니 |
| 8 | relic_sundial | 아랍식 해시계 | Relic | Rare | 3 | 그리핀 |
| 9 | site_great_wall | 만리장성 | Site | Rare | 3 | 강시 |
| 10 | site_port_royal | 포트로열 | Site | Rare | 3 | 해골 해적 |
| 11 | relic_prayer_beads | 염주 | Relic | Common | 3 | 구울 |
| 12 | myth_brendan | 성 브렌던의 항해 | Myth | Epic | 2 | 켈피 |
| 13 | relic_ogham_stone | 오검 문자 돌 | Relic | Rare | 2 | 밴시 |
| 14 | relic_kente | 켄테 직물 | Relic | Uncommon | 2 | 모켈레음벰베 |
| 15 | relic_mask | 나무 가면 | Relic | Uncommon | 2 | 모켈레음벰베 |
| 16 | myth_ghost_light | 바다의 도깨비불 | Myth | Common | 2 | 도깨비불 |
| 17 | mys_antikythera | 안티키테라의 기계 | Mystery | Epic | 1 | 청동 거인 탈로스 |
| 18 | myth_charybdis | 카리브디스 | Myth | Epic | 1 | 스킬라 |
| 19 | site_herculaneum | 헤르쿨라네움 | Site | Epic | 1 | 바실리스크 |
| 20 | mys_greenland_norse | 사라진 그린란드 정착민 | Mystery | Rare | 1 | 드라우그 |
| 21 | myth_lyonesse | 잃어버린 땅 라이어네스 | Myth | Rare | 1 | 검은 개 섁 |
| 22 | myth_st_elmo | 성 엘모의 불 | Myth | Rare | 1 | 타라스크 |
| 23 | myth_ys | 가라앉은 도시 이스 | Myth | Rare | 1 | 코리건 |
| 24 | relic_cuneiform | 쐐기문자 점토판 | Relic | Rare | 1 | 청동 거인 탈로스 |
| 25 | relic_mughal_miniature | 무굴 세밀화 | Relic | Rare | 1 | 디브 |
| 26 | site_arles_arena | 아를 원형경기장 | Site | Rare | 1 | 타라스크 |
| 27 | site_paestum | 파이스툼의 신전 | Site | Rare | 1 | 케르베로스 |
| 28 | site_tower_london | 런던탑 | Site | Rare | 1 | 와이번 |
| 29 | site_uppsala_mounds | 웁살라 왕릉 언덕 | Site | Rare | 1 | 숲 트롤 |
| 30 | mys_green_children | 울피트의 초록 아이들 | Mystery | Uncommon | 1 | 검은 개 섁 |
| 31 | relic_hansa_cog | 한자 코그선 모형 | Relic | Uncommon | 1 | 골렘 |
| 32 | relic_roman_coin | 로마 동전 | Relic | Common | 1 | 바실리스크 |
| 33 | mys_gevaudan | 제보당의 짐승 | Mystery | Rare | 0 | 늑대인간 |
| 34 | relic_hanseatic_seal | 한자 도시 인장 | Relic | Rare | 0 | 골렘 |
| 35 | relic_jolly_roger | 해적 깃발 | Relic | Uncommon | 0 | 해골 해적 |
| 36 | relic_icon | 정교회 성화 | Relic | Rare | 6 |  |
| 37 | geo_strait_gibraltar | 헤라클레스의 기둥 | Geography | Rare | 4 |  |
| 38 | relic_astrolabe_arab | 아랍 천체관측의 | Relic | Rare | 4 |  |
| 39 | bot_kola | 콜라 열매 | Botany | Uncommon | 4 |  |
| 40 | geo_mozambique_channel | 모잠비크 해협 | Geography | Uncommon | 4 |  |
| 41 | min_copper_ore | 구리 광석 | Mineral | Uncommon | 4 |  |
| 42 | relic_cutlass | 커틀러스 | Relic | Uncommon | 4 |  |
| 43 | bot_acacia | 아카시아 | Botany | Common | 4 |  |
| 44 | bot_grape | 포도 | Botany | Common | 4 |  |
| 45 | bot_dragon_tree | 용혈수 | Botany | Rare | 3 |  |
| 46 | zoo_orangutan | 오랑우탄 | Zoology | Rare | 3 |  |
| 47 | zoo_squid_giant | 대왕오징어 | Zoology | Rare | 3 |  |
| 48 | geo_south_china_sea | 남중국해 | Geography | Uncommon | 3 |  |
| 49 | geo_trade_winds | 무역풍 | Geography | Uncommon | 3 |  |
| 50 | bot_bamboo | 대나무 | Botany | Common | 3 |  |
| 51 | geo_tidal_flat | 갯벌 | Geography | Common | 3 |  |
| 52 | relic_lostchart | 잃어버린 해도 | Relic | Legendary | 2 |  |
| 53 | myth_dutchman | 떠도는 유령선 | Myth | Epic | 2 |  |
| 54 | am_amber_dominican | 도미니카 호박 | Mineral | Rare | 2 |  |
| 55 | geo_doldrums | 적도 무풍대 | Geography | Rare | 2 |  |
| 56 | geo_great_barrier | 거대 산호초 지대 | Geography | Rare | 2 |  |
| 57 | geo_niger_delta | 니제르 삼각주 | Geography | Rare | 2 |  |
| 58 | med_lime_scurvy | 괴혈병과 라임 | Medicine | Rare | 2 |  |
| 59 | relic_lostchart_1 | 잃어버린 해도 조각 (첫째) | Relic | Rare | 2 |  |
| 60 | relic_lostchart_2 | 잃어버린 해도 조각 (둘째) | Relic | Rare | 2 |  |
| 61 | relic_lostchart_3 | 잃어버린 해도 조각 (셋째) | Relic | Rare | 2 |  |
| 62 | relic_royal_charter | 학회 후원 증서 | Relic | Rare | 2 |  |
| 63 | site_bazaar_grand | 대시장 | Site | Rare | 2 |  |
| 64 | site_cartagena_walls | 카르타헤나 성벽 | Site | Rare | 2 |  |
| 65 | site_fortress_morro | 엘모로 요새 | Site | Rare | 2 |  |
| 66 | zoo_sperm_whale | 향유고래 | Zoology | Rare | 2 |  |
| 67 | zoo_whale | 고래 | Zoology | Rare | 2 |  |
| 68 | am_brazilwood_tree | 브라질나무 | Botany | Uncommon | 2 |  |
| 69 | am_logwood_tree | 로그우드 | Botany | Uncommon | 2 |  |
| 70 | am_pearl_carib | 카리브 진주 | Mineral | Uncommon | 2 |  |
| 71 | am_pirate_code | 해적 계약서 | Relic | Uncommon | 2 |  |
| 72 | am_rubber_tree | 고무나무 | Botany | Uncommon | 2 |  |
| 73 | bot_cedar_lebanon | 레바논 삼나무 | Botany | Uncommon | 2 |  |
| 74 | bot_date_palm | 대추야자 | Botany | Uncommon | 2 |  |
| 75 | bot_indigo_plant | 인디고 풀 | Botany | Uncommon | 2 |  |
| 76 | bot_papyrus | 파피루스 | Botany | Uncommon | 2 |  |
| 77 | geo_ganges_delta | 갠지스 삼각주 | Geography | Uncommon | 2 |  |
| 78 | geo_humboldt | 훔볼트 해류 | Geography | Uncommon | 2 |  |
| 79 | geo_inside_passage | 내부 항로 | Geography | Uncommon | 2 |  |
| 80 | geo_labrador_current | 래브라도 해류 | Geography | Uncommon | 2 |  |
| 81 | geo_mississippi | 미시시피 강 | Geography | Uncommon | 2 |  |
| 82 | geo_rio_plata | 라플라타 강 | Geography | Uncommon | 2 |  |
| 83 | geo_sugarloaf | 슈거로프 산 | Geography | Uncommon | 2 |  |
| 84 | med_plague_quarantine | 검역 | Medicine | Uncommon | 2 |  |
| 85 | pac_bounty_nail | 바운티호 쇠못 | Relic | Uncommon | 2 |  |
| 86 | pac_sandalwood_hawaii | 하와이 백단나무 | Botany | Uncommon | 2 |  |
| 87 | relic_amber_room | 호박 조각 상자 | Relic | Uncommon | 2 |  |
| 88 | relic_greek_vase | 그리스 도기 | Relic | Uncommon | 2 |  |
| 89 | ship_galleon_design | 갈레온의 설계 | Shipbuilding | Uncommon | 2 |  |
| 90 | site_acapulco_fort | 아카풀코 요새 | Site | Uncommon | 2 |  |
| 91 | site_batavia_canal | 바타비아 운하 | Site | Uncommon | 2 |  |
| 92 | site_casablanca_mosque | 하산 모스크 | Site | Uncommon | 2 |  |
| 93 | site_castillo_havana | 아바나 항구 요새 | Site | Uncommon | 2 |  |
| 94 | site_dry_dock | 건선거 | Site | Uncommon | 2 |  |
| 95 | site_goa_church | 봄 예수 성당 | Site | Uncommon | 2 |  |
| 96 | site_golden_gate | 골든게이트 | Site | Uncommon | 2 |  |
| 97 | site_independence_hall | 독립 회관 | Site | Uncommon | 2 |  |
| 98 | site_panama_viejo | 옛 파나마 | Site | Uncommon | 2 |  |
| 99 | site_valletta_walls | 발레타 대성채 | Site | Uncommon | 2 |  |
| 100 | zoo_tuna | 참치 | Zoology | Uncommon | 2 |  |
| 101 | am_colonial_deed | 식민지 토지 문서 | Relic | Common | 2 |  |
| 102 | am_tomato | 토마토 | Botany | Common | 2 |  |
| 103 | ast_polaris | 북극성 | Astronomy | Common | 2 |  |
| 104 | bot_mulberry | 뽕나무 | Botany | Common | 2 |  |
| 105 | bot_pine_resin | 소나무 송진 | Botany | Common | 2 |  |
| 106 | chem_distillation | 증류 | Chemistry | Common | 2 |  |
| 107 | geo_estuary | 강 하구 | Geography | Common | 2 |  |
| 108 | lost_terra_incognita | 미지의 땅 | Lost | Common | 2 |  |
| 109 | med_herb_garden | 약초원 | Medicine | Common | 2 |  |
| 110 | min_lead | 납 | Mineral | Common | 2 |  |
| 111 | min_rock_salt | 암염 | Mineral | Common | 2 |  |
| 112 | min_saltpeter | 초석 | Mineral | Common | 2 |  |
| 113 | pac_coral_white | 흰 산호 | Mineral | Common | 2 |  |
| 114 | pac_eucalyptus | 유칼립투스 | Botany | Common | 2 |  |
| 115 | relic_hourglass | 모래시계 | Relic | Common | 2 |  |
| 116 | site_castle_ruin | 무너진 성 | Site | Common | 2 |  |
| 117 | site_customs_house | 세관 | Site | Common | 2 |  |
| 118 | site_old_north_church | 올드 노스 교회 | Site | Common | 2 |  |
| 119 | site_sitka_church | 싯카 러시아 교회 | Site | Common | 2 |  |
| 120 | site_sugar_mill | 제당소 | Site | Common | 2 |  |
| 121 | myth_sea_serpent | 바다뱀 | Myth | Legendary | 1 |  |
| 122 | bot_binomial | 이명법 | Botany | Epic | 1 |  |
| 123 | bot_plant_anatomy | 식물 해부도 | Botany | Epic | 1 |  |
| 124 | che_air_pump | 공기 펌프 실험 | Chemistry | Epic | 1 |  |
| 125 | mys_mary_celeste | 마리 셀레스트호의 비밀 | Mystery | Epic | 1 |  |
| 126 | myth_leviathan | 리바이어던 | Myth | Epic | 1 |  |
| 127 | ship_steam_engine | 선박용 증기기관 | Shipbuilding | Epic | 1 |  |
| 128 | zoo_surinam_insects | 수리남의 곤충 도감 | Zoology | Epic | 1 |  |
| 129 | am_spanish_galleon_chest | 갈레온 보물상자 | Relic | Rare | 1 |  |
| 130 | lost_antillia | 안티아일리아 섬 | Lost | Rare | 1 |  |
| 131 | lost_blessed_isles | 축복받은 섬 | Lost | Rare | 1 |  |
| 132 | lost_hy_brasil | 하이 브라실 | Lost | Rare | 1 |  |
| 133 | med_inoculation | 천연두 접종 | Medicine | Rare | 1 |  |
| 134 | min_gold_nugget | 금 알갱이 | Mineral | Rare | 1 |  |
| 135 | mys_oak_island | 오크 아일랜드의 구덩이 | Mystery | Rare | 1 |  |
| 136 | mys_piri_reis | 피리 레이스의 지도 | Mystery | Rare | 1 |  |
| 137 | myth_sea_monk | 바다 수도사 | Myth | Rare | 1 |  |
| 138 | phi_scientific_method | 과학적 방법 | Philosophy | Rare | 1 |  |
| 139 | relic_inca_gold | 잉카의 금붙이 | Relic | Rare | 1 |  |
| 140 | relic_treasure_map | 보물 지도 | Relic | Rare | 1 |  |
| 141 | ship_copper_sheathing | 구리 피복 | Shipbuilding | Rare | 1 |  |
| 142 | ship_dry_dock | 건선거 | Shipbuilding | Rare | 1 |  |
| 143 | site_mont_saint_michel | 몽생미셸 | Site | Rare | 1 |  |
| 144 | art_theater | 극장 | Art | Uncommon | 1 |  |
| 145 | chem_acid_base | 산과 염기 | Chemistry | Uncommon | 1 |  |
| 146 | chem_gunpowder_refine | 화약 정제법 | Chemistry | Uncommon | 1 |  |
| 147 | geo_polder | 운하와 간척지 | Geography | Uncommon | 1 |  |
| 148 | lang_dictionary | 사전 편찬 | Language | Uncommon | 1 |  |
| 149 | lang_translation | 번역서 | Language | Uncommon | 1 |  |
| 150 | lost_edge_dragons | 여기에 용이 있다 | Lost | Uncommon | 1 |  |
| 151 | med_anatomy | 해부학 | Medicine | Uncommon | 1 |  |
| 152 | mys_stone_circle | 거석 원의 수수께끼 | Mystery | Uncommon | 1 |  |
| 153 | relic_doubloon | 스페인 금화 | Relic | Uncommon | 1 |  |
| 154 | relic_pewter_plate | 백랍 접시 | Relic | Uncommon | 1 |  |
| 155 | relic_scrimshaw | 고래뼈 조각 | Relic | Uncommon | 1 |  |
| 156 | ship_fluyt_design | 플루트선의 설계 | Shipbuilding | Uncommon | 1 |  |
| 157 | ship_lateen | 삼각돛 | Shipbuilding | Uncommon | 1 |  |
| 158 | site_bordeaux_quay | 보르도 포도주 부두 | Site | Uncommon | 1 |  |
| 159 | wx_halo | 달무리 | Weather | Uncommon | 1 |  |
| 160 | arch_windmill | 풍차 | Architecture | Common | 1 |  |
| 161 | bot_fig | 무화과 | Botany | Common | 1 |  |
| 162 | bot_lavender | 라벤더 | Botany | Common | 1 |  |
| 163 | med_ship_surgeon | 선상 의사 | Medicine | Common | 1 |  |
| 164 | min_basalt | 현무암 | Mineral | Common | 1 |  |
| 165 | min_chalk | 백악 절벽 | Mineral | Common | 1 |  |
| 166 | nav_compass_rose | 나침반 장미 | Navigation | Common | 1 |  |
| 167 | recipe_tavern_amsterdam | 치즈 우유 수프 조리법 | Goods | Common | 1 |  |
| 168 | recipe_tavern_busan | 생선 쌀죽 조리법 | Goods | Common | 1 |  |
| 169 | recipe_tavern_calicut | 후추 생선 커리 조리법 | Goods | Common | 1 |  |
| 170 | recipe_tavern_canton | 생선 찜과 쌀밥 조리법 | Goods | Common | 1 |  |
| 171 | recipe_tavern_copenhagen | 소금 절인 청어 조리법 | Goods | Common | 1 |  |
| 172 | recipe_tavern_gothenburg | 소금 절인 생선 조리법 | Goods | Common | 1 |  |
| 173 | recipe_tavern_istanbul | 사프란 쌀밥 조리법 | Goods | Common | 1 |  |
| 174 | recipe_tavern_lisbon | 올리브유 소금 생선 조리법 | Goods | Common | 1 |  |
| 175 | recipe_tavern_london | 우유 생선 스튜 조리법 | Goods | Common | 1 |  |
| 176 | recipe_tavern_nagasaki | 소금 생선 주먹밥 조리법 | Goods | Common | 1 |  |
| 177 | recipe_tavern_rouen | 포도주 생선 냄비 조리법 | Goods | Common | 1 |  |
| 178 | recipe_tavern_seville | 올리브 포도주 생선 조리법 | Goods | Common | 1 |  |
| 179 | recipe_tavern_venice | 석호 생선 국물 조리법 | Goods | Common | 1 |  |
| 180 | recipe_tavern_veracruz | 옥수수 타말과 카카오 음료 조리법 | Goods | Common | 1 |  |
| 181 | recipe_tavern_zanzibar | 생선 쌀밥 조리법 | Goods | Common | 1 |  |
| 182 | wx_sea_breeze | 해륙풍 | Weather | Common | 1 |  |
| 183 | lost_astheria_heart | 일곱 번째 대륙의 해도 (가상) | Lost | Legendary | 0 |  |
| 184 | lost_astheria_ruins | 아스테리아의 옛 도시 (가상) | Lost | Legendary | 0 |  |
| 185 | mil_hannibal_elephants | 한니발의 전투 코끼리 | Military | Legendary | 0 |  |
| 186 | mil_kheshig | 몽골 케식 | Military | Legendary | 0 |  |
| 187 | mil_saladin_guard | 살라딘의 친위대 | Military | Legendary | 0 |  |
| 188 | arch_dome | 돔 지붕 | Architecture | Epic | 0 |  |
| 189 | bot_pacific_plants | 남태평양 식물 채집 | Botany | Epic | 0 |  |
| 190 | lang_hieroglyph | 이집트 상형문자 | Language | Epic | 0 |  |
| 191 | lost_astheria_shore | 아스테리아 해안 (가상) | Lost | Epic | 0 |  |
| 192 | lost_cibola | 시볼라의 일곱 도시 | Lost | Epic | 0 |  |
| 193 | lost_el_dorado | 엘도라도 | Lost | Epic | 0 |  |
| 194 | lost_hyperborea | 히페르보레아 | Lost | Epic | 0 |  |
| 195 | lost_prester_john | 프레스터 존의 왕국 | Lost | Epic | 0 |  |
| 196 | mil_eagle_warrior | 독수리 전사 | Military | Epic | 0 |  |
| 197 | mil_great_bombard | 오스만 대형 포 | Military | Epic | 0 |  |
| 198 | mil_macedonian_phalanx | 마케도니아 팔랑크스 | Military | Epic | 0 |  |
| 199 | mys_franklin | 프랭클린 탐험대의 실종 | Mystery | Epic | 0 |  |
| 200 | myth_atlantis | 가라앉은 대륙의 전설 | Myth | Epic | 0 |  |
| 201 | phi_monadology | 단자론 | Philosophy | Epic | 0 |  |
| 202 | phy_savery_pump | 세이버리의 증기 펌프 | Physics | Epic | 0 |  |
| 203 | wx_hurricane | 대서양 폭풍 | Weather | Epic | 0 |  |
| 204 | am_blackbeard_flag | 검은 수염의 깃발 | Relic | Rare | 0 |  |
| 205 | am_ceiba | 세이바나무 | Botany | Rare | 0 |  |
| 206 | am_cinchona | 기나나무 | Botany | Rare | 0 |  |
| 207 | am_emerald_colombia | 콜롬비아 에메랄드 | Mineral | Rare | 0 |  |
| 208 | am_feather_cloak | 깃털 망토 | Relic | Rare | 0 |  |
| 209 | am_gold_nugget_am | 아메리카 금덩이 | Mineral | Rare | 0 |  |
| 210 | am_jade_maya | 마야 옥 | Mineral | Rare | 0 |  |
| 211 | am_victoria_lily | 거대 수련 | Botany | Rare | 0 |  |
| 212 | arch_garden_palace | 궁전 정원 | Architecture | Rare | 0 |  |
| 213 | arch_star_fort | 별 모양 요새 | Architecture | Rare | 0 |  |
| 214 | arch_stave_church | 스타브 교회 | Architecture | Rare | 0 |  |
| 215 | art_map_painting | 그림 지도 | Art | Rare | 0 |  |
| 216 | art_organ | 파이프 오르간 | Art | Rare | 0 |  |
| 217 | art_violin | 바이올린 | Art | Rare | 0 |  |
| 218 | ast_mars_opposition | 화성의 충 | Astronomy | Rare | 0 |  |
| 219 | bot_baobab | 바오바브 | Botany | Rare | 0 |  |
| 220 | bot_giant_kelp | 거대 켈프 | Botany | Rare | 0 |  |
| 221 | bot_rafflesia | 라플레시아 | Botany | Rare | 0 |  |
| 222 | bot_vanilla | 바닐라 | Botany | Rare | 0 |  |
| 223 | chem_phosphorus | 인의 발견 | Chemistry | Rare | 0 |  |
| 224 | geo_gulf_stream | 멕시코 만류 | Geography | Rare | 0 |  |
| 225 | geo_gulfstream | 멕시코 만류 | Geography | Rare | 0 |  |
| 226 | geo_hurricane | 허리케인 | Geography | Rare | 0 |  |
| 227 | geo_kilauea | 킬라우에아 | Geography | Rare | 0 |  |
| 228 | geo_kuroshio | 쿠로시오 해류 | Geography | Rare | 0 |  |
| 229 | geo_maelstrom | 말스트룀 | Geography | Rare | 0 |  |
| 230 | geo_maldives_atoll | 몰디브 환초 | Geography | Rare | 0 |  |
| 231 | geo_niagara | 거대한 폭포 | Geography | Rare | 0 |  |
| 232 | geo_pacific_vast | 태평양 | Geography | Rare | 0 |  |
| 233 | geo_roaring_forties | 울부짖는 40도 | Geography | Rare | 0 |  |
| 234 | good_cocoa | 카카오 | Goods | Rare | 0 |  |
| 235 | lang_cipher | 암호문 | Language | Rare | 0 |  |
| 236 | lang_lingua_franca | 지중해 공용어 | Language | Rare | 0 |  |
| 237 | lang_ogham | 오검 문자 | Language | Rare | 0 |  |
| 238 | lang_printing_press | 활판 인쇄 | Language | Rare | 0 |  |
| 239 | lost_lemuria | 레무리아 가설 | Lost | Rare | 0 |  |
| 240 | lost_terra_australis | 남방 대륙의 가설 | Lost | Rare | 0 |  |
| 241 | med_circulation | 혈액 순환 | Medicine | Rare | 0 |  |
| 242 | mil_conquistador | 정복자 총병 | Military | Rare | 0 |  |
| 243 | mil_greek_fire | 그리스의 불 | Military | Rare | 0 |  |
| 244 | mil_hwacha | 화차 | Military | Rare | 0 |  |
| 245 | mil_knight | 중세 기사 | Military | Rare | 0 |  |
| 246 | mil_mali_horse | 말리 제국 기병 | Military | Rare | 0 |  |
| 247 | mil_mamluk | 맘루크 기병 | Military | Rare | 0 |  |
| 248 | mil_mongol_archer | 몽골 궁기병 | Military | Rare | 0 |  |
| 249 | mil_samurai_bushi | 사무라이 무사 | Military | Rare | 0 |  |
| 250 | mil_siege_tower | 공성탑 | Military | Rare | 0 |  |
| 251 | mil_tercio | 스페인 테르시오 | Military | Rare | 0 |  |
| 252 | min_alum | 명반 | Mineral | Rare | 0 |  |
| 253 | min_amber_insect | 벌레 든 호박 | Mineral | Rare | 0 |  |
| 254 | min_diamond_cut | 세공 다이아몬드 | Mineral | Rare | 0 |  |
| 255 | min_diamond_raw | 원석 다이아몬드 | Mineral | Rare | 0 |  |
| 256 | min_emerald | 에메랄드 | Mineral | Rare | 0 |  |
| 257 | min_jade_raw | 원석 옥 | Mineral | Rare | 0 |  |
| 258 | min_lodestone | 자철석 | Mineral | Rare | 0 |  |
| 259 | min_meteorite | 운석 | Mineral | Rare | 0 |  |
| 260 | min_ruby | 루비 | Mineral | Rare | 0 |  |
| 261 | mys_flannan | 플래넌 제도 등대지기 실종 | Mystery | Rare | 0 |  |
| 262 | mys_roanoke | 사라진 로어노크 식민지 | Mystery | Rare | 0 |  |
| 263 | mys_rongorongo | 롱고롱고 문자 | Mystery | Rare | 0 |  |
| 264 | mys_voynich | 보이니치 필사본 | Mystery | Rare | 0 |  |
| 265 | myth_selkie | 물개 처녀 셀키 | Myth | Rare | 0 |  |
| 266 | pac_black_pearl | 검은 진주 | Mineral | Rare | 0 |  |
| 267 | pac_cook_chart | 쿡 선장의 해도 | Relic | Rare | 0 |  |
| 268 | pac_gold_ballarat | 호주 금덩이 | Mineral | Rare | 0 |  |
| 269 | pac_maori_cloak | 마오리 깃털 망토 | Relic | Rare | 0 |  |
| 270 | pac_moai | 모아이 | Relic | Rare | 0 |  |
| 271 | pac_navigation_stick | 마셜 제도 해도 | Relic | Rare | 0 |  |
| 272 | pac_opal | 오팔 | Mineral | Rare | 0 |  |
| 273 | pac_redwood | 거대 삼나무 | Botany | Rare | 0 |  |
| 274 | relic_aeolipile | 헤론의 증기구 (기록) | Relic | Rare | 0 |  |
| 275 | relic_chinese_vase | 청화 항아리 | Relic | Rare | 0 |  |
| 276 | relic_chronometer | 해상 시계 | Relic | Rare | 0 |  |
| 277 | relic_compass_old | 옛 나침반 | Relic | Rare | 0 |  |
| 278 | relic_thor_hammer | 토르의 망치 부적 | Relic | Rare | 0 |  |
| 279 | relic_world_globe | 지구의 | Relic | Rare | 0 |  |
| 280 | relic_world_map_old | 옛 세계 지도 | Relic | Rare | 0 |  |
| 281 | ship_longship | 바이킹 롱십 | Shipbuilding | Rare | 0 |  |
| 282 | site_alhambra | 알함브라 | Site | Rare | 0 |  |
| 283 | site_amsterdam_canals | 암스테르담 운하 고리 | Site | Rare | 0 |  |
| 284 | site_antwerp_cathedral | 안트베르펀 대성당 | Site | Rare | 0 |  |
| 285 | site_bergen_wharf | 베르겐 브뤼겐 부두 | Site | Rare | 0 |  |
| 286 | site_colosseum | 원형경기장 | Site | Rare | 0 |  |
| 287 | site_easter_island | 이스터 섬 | Site | Rare | 0 |  |
| 288 | site_edinburgh_castle | 에든버러 성 | Site | Rare | 0 |  |
| 289 | site_fort_jesus | 예수 요새 | Site | Rare | 0 |  |
| 290 | site_gdansk_crane | 그단스크 항구 크레인 | Site | Rare | 0 |  |
| 291 | site_giralda | 히랄다 탑 | Site | Rare | 0 |  |
| 292 | site_kronborg | 크론보르 성 | Site | Rare | 0 |  |
| 293 | site_nazca | 나스카 선 | Site | Rare | 0 |  |
| 294 | site_potosi_mine | 부유한 산 | Site | Rare | 0 |  |
| 295 | site_st_peter_fortress | 페트로파블롭스크 요새 | Site | Rare | 0 |  |
| 296 | site_uluru | 붉은 바위 | Site | Rare | 0 |  |
| 297 | site_visby_walls | 비스뷔 성벽 | Site | Rare | 0 |  |
| 298 | wx_storm_glass | 폭풍 유리 | Weather | Rare | 0 |  |
| 299 | wx_waterspout | 용오름 | Weather | Rare | 0 |  |
| 300 | zoo_barbary_ape | 바버리 원숭이 | Zoology | Rare | 0 |  |
| 301 | zoo_dugong | 듀공 | Zoology | Rare | 0 |  |
| 302 | zoo_giant_panda | 대왕판다 | Zoology | Rare | 0 |  |
| 303 | zoo_orca | 범고래 | Zoology | Rare | 0 |  |
| 304 | zoo_polar_bear | 북극곰 | Zoology | Rare | 0 |  |
| 305 | zoo_walrus | 바다코끼리 | Zoology | Rare | 0 |  |
| 306 | am_agave | 용설란 | Botany | Uncommon | 0 |  |
| 307 | am_bald_eagle | 흰머리수리 | Zoology | Uncommon | 0 |  |
| 308 | am_coca | 코카 | Botany | Uncommon | 0 |  |
| 309 | am_pineapple | 파인애플 | Botany | Uncommon | 0 |  |
| 310 | am_ship_bell | 배 종 | Relic | Uncommon | 0 |  |
| 311 | am_totem | 토템 기둥 | Relic | Uncommon | 0 |  |
| 312 | am_wampum | 왐펌 띠 | Relic | Uncommon | 0 |  |
| 313 | am_white_pine | 백송 | Botany | Uncommon | 0 |  |
| 314 | arch_baroque | 바로크 건축 | Architecture | Uncommon | 0 |  |
| 315 | arch_canal_house | 운하 주택 | Architecture | Uncommon | 0 |  |
| 316 | arch_cathedral | 대성당 | Architecture | Uncommon | 0 |  |
| 317 | arch_town_hall | 시청사 | Architecture | Uncommon | 0 |  |
| 318 | art_baroque_music | 바로크 음악 | Art | Uncommon | 0 |  |
| 319 | art_delft_tile | 델프트 타일 | Art | Uncommon | 0 |  |
| 320 | art_marine_painting | 바다 그림 | Art | Uncommon | 0 |  |
| 321 | art_oil_painting | 유화 | Art | Uncommon | 0 |  |
| 322 | art_tapestry | 태피스트리 | Art | Uncommon | 0 |  |
| 323 | ast_milky_way | 은하수 | Astronomy | Uncommon | 0 |  |
| 324 | bot_cherry | 벚나무 | Botany | Uncommon | 0 |  |
| 325 | bot_cinnamon_tree | 계피나무 | Botany | Uncommon | 0 |  |
| 326 | bot_cocoa | 카카오 | Botany | Uncommon | 0 |  |
| 327 | bot_ebony_tree | 흑단나무 | Botany | Uncommon | 0 |  |
| 328 | bot_hops | 홉 | Botany | Uncommon | 0 |  |
| 329 | bot_kelp | 켈프 | Botany | Uncommon | 0 |  |
| 330 | bot_mahogany | 마호가니 | Botany | Uncommon | 0 |  |
| 331 | bot_pomegranate | 석류 | Botany | Uncommon | 0 |  |
| 332 | bot_poppy | 양귀비 | Botany | Uncommon | 0 |  |
| 333 | bot_sandalwood_tree | 백단나무 | Botany | Uncommon | 0 |  |
| 334 | bot_teak | 티크 | Botany | Uncommon | 0 |  |
| 335 | chem_vitriol | 황산염 | Chemistry | Uncommon | 0 |  |
| 336 | geo_baltic_ice | 발트해의 결빙 | Geography | Uncommon | 0 |  |
| 337 | geo_cold_current | 한류 | Geography | Uncommon | 0 |  |
| 338 | geo_doldrums_pacific | 태평양 무풍대 | Geography | Uncommon | 0 |  |
| 339 | geo_etna | 에트나 화산 | Geography | Uncommon | 0 |  |
| 340 | geo_fiord_nz | 뉴질랜드 피오르 | Geography | Uncommon | 0 |  |
| 341 | geo_florida_strait | 플로리다 해협 | Geography | Uncommon | 0 |  |
| 342 | geo_great_lakes | 오대호 | Geography | Uncommon | 0 |  |
| 343 | geo_guinea_gulf | 기니 만 | Geography | Uncommon | 0 |  |
| 344 | geo_med_currents | 지중해의 해류 | Geography | Uncommon | 0 |  |
| 345 | geo_midnight_sun | 백야 | Geography | Uncommon | 0 |  |
| 346 | geo_orinoco_delta | 오리노코 삼각주 | Geography | Uncommon | 0 |  |
| 347 | geo_south_pacific_gyre | 남태평양 환류 | Geography | Uncommon | 0 |  |
| 348 | geo_st_elmo | 성 엘모의 불 | Geography | Uncommon | 0 |  |
| 349 | geo_tasman_sea | 태즈먼 해 | Geography | Uncommon | 0 |  |
| 350 | geo_torres_strait | 토레스 해협 | Geography | Uncommon | 0 |  |
| 351 | geo_trade_wind_route | 무역풍 항로 | Geography | Uncommon | 0 |  |
| 352 | geo_white_cliffs | 하얀 절벽 | Geography | Uncommon | 0 |  |
| 353 | good_amber_trade | 호박 무역 | Goods | Uncommon | 0 |  |
| 354 | good_cinnamon | 계피 | Goods | Uncommon | 0 |  |
| 355 | good_fur | 모피 | Goods | Uncommon | 0 |  |
| 356 | good_silk | 비단 | Goods | Uncommon | 0 |  |
| 357 | good_sugar | 설탕 | Goods | Uncommon | 0 |  |
| 358 | goods_whale_oil | 고래기름 램프 | Goods | Uncommon | 0 |  |
| 359 | lang_hanse_trade | 한자 상업어 | Language | Uncommon | 0 |  |
| 360 | lang_old_norse | 고대 노르드어 | Language | Uncommon | 0 |  |
| 361 | lost_thule | 툴레 | Lost | Uncommon | 0 |  |
| 362 | med_diet | 식이요법 | Medicine | Uncommon | 0 |  |
| 363 | med_surgery | 외과 수술 | Medicine | Uncommon | 0 |  |
| 364 | mil_army_surgeon | 군의관 | Military | Uncommon | 0 |  |
| 365 | mil_ashanti_musket | 아산테 머스킷병 | Military | Uncommon | 0 |  |
| 366 | mil_ballista | 노포 | Military | Uncommon | 0 |  |
| 367 | mil_berber_raider | 베르베르 약탈대 | Military | Uncommon | 0 |  |
| 368 | mil_crossbowman | 석궁병 | Military | Uncommon | 0 |  |
| 369 | mil_fire_lance | 화창병 | Military | Uncommon | 0 |  |
| 370 | mil_han_crossbow | 한나라 쇠뇌병 | Military | Uncommon | 0 |  |
| 371 | mil_iroquois | 이로쿼이 전사 | Military | Uncommon | 0 |  |
| 372 | mil_janissary | 예니체리 | Military | Uncommon | 0 |  |
| 373 | mil_legionary | 로마 군단병 | Military | Uncommon | 0 |  |
| 374 | mil_macuahuitl | 마쿠아우이틀 전사 | Military | Uncommon | 0 |  |
| 375 | mil_marine | 해병 | Military | Uncommon | 0 |  |
| 376 | mil_ming_musket | 명 조총병 | Military | Uncommon | 0 |  |
| 377 | mil_naval_gunner | 해군 포수 | Military | Uncommon | 0 |  |
| 378 | mil_songhai_cavalry | 송가이 기병 | Military | Uncommon | 0 |  |
| 379 | mil_swiss_pike | 스위스 창병 | Military | Uncommon | 0 |  |
| 380 | mil_viking_raider | 바이킹 전사 | Military | Uncommon | 0 |  |
| 381 | min_basalt_column | 현무암 기둥 | Mineral | Uncommon | 0 |  |
| 382 | min_cinnabar | 진사 | Mineral | Uncommon | 0 |  |
| 383 | min_coral_red | 붉은 산호 | Mineral | Uncommon | 0 |  |
| 384 | min_jet | 흑옥 | Mineral | Uncommon | 0 |  |
| 385 | min_lapis | 청금석 | Mineral | Uncommon | 0 |  |
| 386 | min_malachite | 공작석 | Mineral | Uncommon | 0 |  |
| 387 | min_mercury | 수은 | Mineral | Uncommon | 0 |  |
| 388 | min_obsidian | 흑요석 | Mineral | Uncommon | 0 |  |
| 389 | min_obsidian_blade | 흑요석 칼날 | Mineral | Uncommon | 0 |  |
| 390 | min_pearl_raw | 천연 진주 | Mineral | Uncommon | 0 |  |
| 391 | min_pumice | 부석 | Mineral | Uncommon | 0 |  |
| 392 | min_sulfur | 유황 | Mineral | Uncommon | 0 |  |
| 393 | min_tin | 주석 | Mineral | Uncommon | 0 |  |
| 394 | min_tin_ore | 주석 광석 | Mineral | Uncommon | 0 |  |
| 395 | min_turquoise | 터키석 | Mineral | Uncommon | 0 |  |
| 396 | myth_mermaid | 인어 | Myth | Uncommon | 0 |  |
| 397 | nav_pilot_book | 수로 안내서 | Navigation | Uncommon | 0 |  |
| 398 | pac_breadfruit | 빵나무 열매 | Botany | Uncommon | 0 |  |
| 399 | pac_greenstone | 녹옥 | Mineral | Uncommon | 0 |  |
| 400 | pac_kelp_forest | 해중림 | Botany | Uncommon | 0 |  |
| 401 | pac_obsidian_easter | 이스터 섬 흑요석 | Mineral | Uncommon | 0 |  |
| 402 | pac_outrigger_model | 아웃리거 카누 모형 | Relic | Uncommon | 0 |  |
| 403 | pac_tiki | 티키 조각상 | Relic | Uncommon | 0 |  |
| 404 | pac_totem_pole | 토템 폴 | Relic | Uncommon | 0 |  |
| 405 | phi_empiricism | 경험론 | Philosophy | Uncommon | 0 |  |
| 406 | phi_mechanical | 기계적 세계관 | Philosophy | Uncommon | 0 |  |
| 407 | phy_barometer | 기압계 | Physics | Uncommon | 0 |  |
| 408 | phy_lever | 지레와 도르래 | Physics | Uncommon | 0 |  |
| 409 | relic_cannon_old | 옛 대포 | Relic | Uncommon | 0 |  |
| 410 | relic_egypt_scarab | 스카라베 | Relic | Uncommon | 0 |  |
| 411 | relic_figurehead | 뱃머리 조각상 | Relic | Uncommon | 0 |  |
| 412 | relic_flintlock | 부싯돌 권총 | Relic | Uncommon | 0 |  |
| 413 | relic_hanse_cog | 한자 코그선 모형 | Relic | Uncommon | 0 |  |
| 414 | relic_logbook | 낡은 항해일지 | Relic | Uncommon | 0 |  |
| 415 | relic_quadrant | 사분의 | Relic | Uncommon | 0 |  |
| 416 | relic_runestone_small | 작은 룬석 | Relic | Uncommon | 0 |  |
| 417 | relic_slave_fort_key | 요새 열쇠 | Relic | Uncommon | 0 |  |
| 418 | relic_stained_glass | 스테인드글라스 조각 | Relic | Uncommon | 0 |  |
| 419 | relic_telescope_brass | 놋쇠 망원경 | Relic | Uncommon | 0 |  |
| 420 | ship_figurehead | 선수상 | Shipbuilding | Uncommon | 0 |  |
| 421 | site_canal_house | 운하 가옥 | Site | Uncommon | 0 |  |
| 422 | site_floating_market | 수상 시장 | Site | Uncommon | 0 |  |
| 423 | site_hamburg_speicher | 함부르크 창고 거리 | Site | Uncommon | 0 |  |
| 424 | site_lighthouse_eddy | 에디스톤 등대 | Site | Uncommon | 0 |  |
| 425 | site_louisbourg | 루이스버그 요새 | Site | Uncommon | 0 |  |
| 426 | site_minaret | 첨탑 | Site | Uncommon | 0 |  |
| 427 | site_muscat_forts | 무스카트 쌍성 | Site | Uncommon | 0 |  |
| 428 | site_opera_cove | 시드니 코브 | Site | Uncommon | 0 |  |
| 429 | site_pagoda | 불탑 | Site | Uncommon | 0 |  |
| 430 | site_pitcairn | 핏케언 섬 | Site | Uncommon | 0 |  |
| 431 | site_quebec_citadel | 퀘벡 성채 | Site | Uncommon | 0 |  |
| 432 | site_riga_guild | 리가 길드 회관 | Site | Uncommon | 0 |  |
| 433 | site_roman_aqueduct | 로마 수도교 | Site | Uncommon | 0 |  |
| 434 | site_roman_baths | 로마 목욕장 | Site | Uncommon | 0 |  |
| 435 | site_spice_market | 향신료 시장 | Site | Uncommon | 0 |  |
| 436 | site_stave_church | 목조 교회 | Site | Uncommon | 0 |  |
| 437 | site_torii | 바다 위 도리이 | Site | Uncommon | 0 |  |
| 438 | wx_doldrums | 무풍대 | Weather | Uncommon | 0 |  |
| 439 | wx_monsoon | 계절풍 | Weather | Uncommon | 0 |  |
| 440 | zoo_beaver | 비버 | Zoology | Uncommon | 0 |  |
| 441 | zoo_dolphin | 돌고래 | Zoology | Uncommon | 0 |  |
| 442 | zoo_gannet | 가넷 | Zoology | Uncommon | 0 |  |
| 443 | zoo_oryx | 오릭스 | Zoology | Uncommon | 0 |  |
| 444 | zoo_sea_eagle | 흰꼬리수리 | Zoology | Uncommon | 0 |  |
| 445 | zoo_stingray | 노랑가오리 | Zoology | Uncommon | 0 |  |
| 446 | am_buccaneer_grill | 부카니에 훈제틀 | Relic | Common | 0 |  |
| 447 | am_chili | 고추 | Botany | Common | 0 |  |
| 448 | am_cranberry_bog | 늪 크랜베리 | Botany | Common | 0 |  |
| 449 | am_dreamcatcher | 드림캐처 | Relic | Common | 0 |  |
| 450 | am_maize_plant | 옥수수 | Botany | Common | 0 |  |
| 451 | am_mangrove_red | 붉은 맹그로브 | Botany | Common | 0 |  |
| 452 | am_maple | 단풍나무 | Botany | Common | 0 |  |
| 453 | am_potato | 감자 | Botany | Common | 0 |  |
| 454 | am_pottery_native | 원주민 토기 | Relic | Common | 0 |  |
| 455 | am_saltpeter_chile | 칠레 초석 | Mineral | Common | 0 |  |
| 456 | arch_castle | 중세 성 | Architecture | Common | 0 |  |
| 457 | arch_dutch_gable | 네덜란드 박공 | Architecture | Common | 0 |  |
| 458 | arch_gothic_arch | 고딕 아치 | Architecture | Common | 0 |  |
| 459 | arch_stone_bridge | 석조 다리 | Architecture | Common | 0 |  |
| 460 | art_engraving | 동판화 | Art | Common | 0 |  |
| 461 | art_landscape | 풍경화 | Art | Common | 0 |  |
| 462 | art_portrait | 초상화 | Art | Common | 0 |  |
| 463 | art_still_life | 정물화 | Art | Common | 0 |  |
| 464 | art_woodcut | 목판화 | Art | Common | 0 |  |
| 465 | ast_moon_phases | 달의 위상 | Astronomy | Common | 0 |  |
| 466 | bot_almond | 아몬드 | Botany | Common | 0 |  |
| 467 | bot_aloe | 알로에 | Botany | Common | 0 |  |
| 468 | bot_apple | 노르망디 사과 | Botany | Common | 0 |  |
| 469 | bot_barley | 보리 | Botany | Common | 0 |  |
| 470 | bot_busan_paddy_cultivation | 부산 논의 직파와 물길 | Botany | Common | 0 |  |
| 471 | bot_cactus | 선인장 | Botany | Common | 0 |  |
| 472 | bot_charleston_rice_specimen | 찰스턴 쌀밭 관찰기 | Botany | Common | 0 |  |
| 473 | bot_cotton_plant | 목화 | Botany | Common | 0 |  |
| 474 | bot_cranberry | 크랜베리 | Botany | Common | 0 |  |
| 475 | bot_dune_grass | 해안사구 풀 | Botany | Common | 0 |  |
| 476 | bot_heather | 히스 | Botany | Common | 0 |  |
| 477 | bot_lemon | 레몬 | Botany | Common | 0 |  |
| 478 | bot_mango | 망고 | Botany | Common | 0 |  |
| 479 | bot_oil_palm | 기름야자 | Botany | Common | 0 |  |
| 480 | bot_olive | 올리브 나무 | Botany | Common | 0 |  |
| 481 | bot_orange | 오렌지 | Botany | Common | 0 |  |
| 482 | bot_rosemary | 로즈메리 | Botany | Common | 0 |  |
| 483 | bot_rye | 호밀 | Botany | Common | 0 |  |
| 484 | bot_samphire | 함초 | Botany | Common | 0 |  |
| 485 | bot_sugarcane | 사탕수수 | Botany | Common | 0 |  |
| 486 | bot_thyme | 타임 | Botany | Common | 0 |  |
| 487 | chem_alcohol | 독한 술 | Chemistry | Common | 0 |  |
| 488 | chem_dye | 천연 염료 | Chemistry | Common | 0 |  |
| 489 | chem_saltpeter | 초석 | Chemistry | Common | 0 |  |
| 490 | geo_cape | 곶 | Geography | Common | 0 |  |
| 491 | geo_caribbean_sea | 카리브 해 | Geography | Common | 0 |  |
| 492 | geo_chesapeake | 체서피크 만 | Geography | Common | 0 |  |
| 493 | geo_coromandel_coast | 코로만델 해안 | Geography | Common | 0 |  |
| 494 | geo_headland | 갑 | Geography | Common | 0 |  |
| 495 | geo_north_sea_swell | 북해의 너울 | Geography | Common | 0 |  |
| 496 | geo_tidal_flats | 갯벌 | Geography | Common | 0 |  |
| 497 | good_beer | 맥주 | Goods | Common | 0 |  |
| 498 | good_herring | 청어 절임 | Goods | Common | 0 |  |
| 499 | lang_gaelic | 게일어 | Language | Common | 0 |  |
| 500 | lang_latin | 라틴어 | Language | Common | 0 |  |
| 501 | lang_sea_slang | 뱃사람 은어 | Language | Common | 0 |  |
| 502 | med_bloodletting | 사혈 | Medicine | Common | 0 |  |
| 503 | med_hospital | 항구 병원 | Medicine | Common | 0 |  |
| 504 | med_pharmacy | 약방 | Medicine | Common | 0 |  |
| 505 | mil_ashigaru | 아시가루 | Military | Common | 0 |  |
| 506 | mil_atlatl | 아틀라틀 투창병 | Military | Common | 0 |  |
| 507 | mil_battering_ram | 통나무 파성퇴 | Military | Common | 0 |  |
| 508 | mil_camel_rider | 낙타 기병 | Military | Common | 0 |  |
| 509 | mil_choi_cannon | 고려 화포 | Military | Common | 0 |  |
| 510 | mil_ethiopian_spear | 에티오피아 창병 | Military | Common | 0 |  |
| 511 | mil_hoplite | 중장보병 | Military | Common | 0 |  |
| 512 | mil_inca_sling | 잉카 투석병 | Military | Common | 0 |  |
| 513 | mil_jaguar_warrior | 재규어 전사 | Military | Common | 0 |  |
| 514 | mil_joseon_archer | 조선 궁병 | Military | Common | 0 |  |
| 515 | mil_longbowman | 장궁병 | Military | Common | 0 |  |
| 516 | mil_manjaniq | 만자니크 | Military | Common | 0 |  |
| 517 | mil_nubian_archer | 누비아 궁병 | Military | Common | 0 |  |
| 518 | mil_saracen_archer | 사라센 궁병 | Military | Common | 0 |  |
| 519 | mil_scout_party | 척후대 | Military | Common | 0 |  |
| 520 | mil_stone_thrower | 대형 투석 장치 | Military | Common | 0 |  |
| 521 | mil_trebuchet | 투석기 | Military | Common | 0 |  |
| 522 | min_alabaster | 설화석고 | Mineral | Common | 0 |  |
| 523 | min_coal_seam | 탄층 | Mineral | Common | 0 |  |
| 524 | min_flint | 부싯돌 | Mineral | Common | 0 |  |
| 525 | min_flint_arrow | 부싯돌 화살촉 | Mineral | Common | 0 |  |
| 526 | min_granite | 화강암 | Mineral | Common | 0 |  |
| 527 | min_gypsum | 석고 | Mineral | Common | 0 |  |
| 528 | min_iron_ore | 철광석 | Mineral | Common | 0 |  |
| 529 | min_kaolin | 고령토 | Mineral | Common | 0 |  |
| 530 | min_laterite | 붉은 라테라이트 | Mineral | Common | 0 |  |
| 531 | min_lead_ore | 납 광석 | Mineral | Common | 0 |  |
| 532 | min_peat | 이탄 | Mineral | Common | 0 |  |
| 533 | min_salt_crystal | 암염 결정 | Mineral | Common | 0 |  |
| 534 | min_sandstone | 사암 | Mineral | Common | 0 |  |
| 535 | nav_buoy | 부표 | Navigation | Common | 0 |  |
| 536 | nav_lead_line | 측심줄 | Navigation | Common | 0 |  |
| 537 | pac_boomerang | 부메랑 | Relic | Common | 0 |  |
| 538 | pac_coconut_palm | 야자나무 | Botany | Common | 0 |  |
| 539 | pac_conch_horn | 소라 나팔 | Relic | Common | 0 |  |
| 540 | pac_fur_trade_pelt | 해달 가죽 | Relic | Common | 0 |  |
| 541 | pac_guano_lump | 구아노 덩이 | Mineral | Common | 0 |  |
| 542 | pac_lava_glass | 용암 유리 | Mineral | Common | 0 |  |
| 543 | phi_atomism | 원자론 | Philosophy | Common | 0 |  |
| 544 | relic_message_bottle | 유리병 편지 | Relic | Common | 0 |  |
| 545 | relic_ship_in_bottle | 병 속의 배 | Relic | Common | 0 |  |
| 546 | relic_viking_ship_nail | 바이킹 배 못 | Relic | Common | 0 |  |
| 547 | ship_anchor | 닻 | Shipbuilding | Common | 0 |  |
| 548 | ship_caulking | 코킹 | Shipbuilding | Common | 0 |  |
| 549 | ship_keel | 용골 | Shipbuilding | Common | 0 |  |
| 550 | ship_mast | 돛대 | Shipbuilding | Common | 0 |  |
| 551 | ship_rudder | 키 | Shipbuilding | Common | 0 |  |
| 552 | ship_square_sail | 가로돛 | Shipbuilding | Common | 0 |  |
| 553 | site_copacabana | 코파카바나 해안 | Site | Common | 0 |  |
| 554 | site_salt_pans | 염전 | Site | Common | 0 |  |
| 555 | site_stilt_house | 수상 가옥 | Site | Common | 0 |  |
| 556 | site_windmill | 풍차 | Site | Common | 0 |  |
| 557 | study_amsterdam_milk_cheese_local | 암스테르담 유가공 기록 대조 | Goods | Common | 0 |  |
| 558 | study_london_wool_cloth_1517 | 런던 양모 직조 기록 대조 | Goods | Common | 0 |  |
| 559 | wx_cirrus | 새털구름 | Weather | Common | 0 |  |
| 560 | wx_cumulus | 뭉게구름 | Weather | Common | 0 |  |
| 561 | wx_fog | 바다 안개 | Weather | Common | 0 |  |
| 562 | wx_frost | 서리 | Weather | Common | 0 |  |
| 563 | wx_gale | 강풍 | Weather | Common | 0 |  |
| 564 | wx_rainbow | 무지개 | Weather | Common | 0 |  |
| 565 | zoo_flying_fish | 날치 | Zoology | Common | 0 |  |
| 566 | zoo_gull | 갈매기 | Zoology | Common | 0 |  |
| 567 | zoo_herring | 북해 청어 | Zoology | Common | 0 |  |
| 568 | zoo_lobster | 바닷가재 | Zoology | Common | 0 |  |
| 569 | zoo_macaque | 붉은 원숭이 | Zoology | Common | 0 |  |
| 570 | zoo_mackerel | 고등어 | Zoology | Common | 0 |  |
| 571 | zoo_oyster | 굴 | Zoology | Common | 0 |  |

## ② 괴물 카드 그림(원화) 72장 → ③ 3D 괴물 72종 (원화가 끝난 것부터)

| id | 이름 | 몸 | 키(m) | 엮인 이야기 카드 | 원화 | 그림 주문 |
|--|--|--|--|--|--|--|
| troll | 숲 트롤 | GIANT | 7.0 | site_uppsala_mounds | - | a Scandinavian forest troll with mossy grey skin, long nose and birch branch club, game creature |
| draugr | 드라우그 | GIANT | 3.4 | mys_greenland_norse, relic_viking_ship, relic_rune_stone | - | a draugr, an undead Viking warrior with rusted helmet and frost-covered armor, Norse legend, game creature |
| ghoul | 구울 | GIANT | 3.3 | relic_prayer_beads, relic_astrolabe | - | a desert ghoul from Arabian folklore, gaunt grey skin, long claws, tattered robes, game creature |
| oni | 오니 | GIANT | 5.5 | relic_samurai_helm | - | a red oni ogre with horns, tiger-skin loincloth and iron kanabo club, Japanese legend, game creature |
| kappa | 갓파 | GIANT | 1.6 | relic_woodblock | - | a kappa river imp with turtle shell, beak and water-filled dish on its head, Japanese folklore, game creature |
| jiangshi | 강시 | GIANT | 2.0 | site_great_wall, relic_buddha_head, relic_fan, relic_ming_vase | - | a jiangshi hopping vampire in Qing official robes with a paper talisman on its forehead, Chinese folklore, game creature |
| skeleton_mage | 해골 마법사 | GIANT | 3.3 | mys_antikythera | - |  |
| black_shuck | 검은 개 섁 | QUADRUPED | 2.8 | mys_green_children, myth_lyonesse | - | Black Shuck, a giant shaggy black ghost dog with glowing red eyes, English folklore, game creature |
| kelpie | 켈피 | QUADRUPED | 3.0 | myth_brendan | - | a kelpie, a dark water horse with a dripping seaweed mane, Scottish folklore, game creature |
| minotaur | 미노타우로스 | GIANT | 6.5 | relic_amphora, relic_mosaic | - | a minotaur, a bull-headed giant warrior with a bronze double axe, Cretan legend, game creature |
| djinn | 진(정령) | GIANT | 6.0 | site_petra | - | a smokeless-fire djinn rising from swirling smoke, golden armbands, Arabian legend, game creature |
| naga | 나가 | GIANT | 5.0 | site_shwedagon, relic_brahma_statue | - | a naga, half human half great serpent, multi-hooded cobra crown, Indian and Khmer temple legend, game creature |
| manticore | 만티코어 | QUADRUPED | 3.4 | site_persepolis | - | a manticore from Persian legend, lion body, human-like bearded face, bat wings and a scorpion tail with spikes, game creature |
| legion_wraith | 제9군단 망령병 | GIANT | 3.2 | site_hadrian_wall | - | a ghostly Roman legionary soldier wraith, translucent pale green armor, lorica segmentata, rectangular shield with IX, red cloak in tatters, game creature |
| talos | 청동 거인 탈로스 | GIANT | 7.0 | mys_antikythera, relic_cuneiform | - | Talos the bronze giant from Greek myth, tall bronze automaton man with glowing seams and a single bronze nail at the ankle, game creature |
| rangda | 랑다 | GIANT | 3.6 | relic_gamelan | - | Rangda, Balinese demon queen mask figure, long white wild hair, bulging eyes, long tongue and claws, colorful temple costume, game creature |
| will_o_wisp | 도깨비불 | GIANT | 2.0 | myth_ghost_light | - | a will-o'-the-wisp swamp spirit, floating pale blue flame with a faint ghostly face over marsh water, game creature |
| korrigan | 코리건 | GIANT | 1.4 | site_carnac, myth_ys | - | a korrigan, small Breton dwarf spirit dancing around standing stones, dark wrinkled skin, glowing red eyes, ragged cloak, game creature |
| scylla | 스킬라 | GIANT | 6.0 | myth_charybdis | - | Scylla, Greek sea monster with a woman's torso and six snarling dog heads on long necks rising from a sea cave, game creature |
| banshee | 밴시 | GIANT | 3.0 | relic_ogham_stone | - | an Irish banshee, wailing pale woman spirit with long silver hair and grey hooded cloak, floating, game creature |
| skeleton_pirate | 해골 해적 | GIANT | 3.0 | site_port_royal, relic_jolly_roger | - | a skeleton pirate, bony undead buccaneer in torn coat and tricorn hat holding a cutlass, game creature |
| tarasque | 타라스크 | QUADRUPED | 4.5 | site_arles_arena, myth_st_elmo | - | the Tarasque, dragon of Provence legend, turtle shell with spikes, lion head, six bear-like legs and scaly tail, game creature |
| loup_garou | 늑대인간 | GIANT | 3.4 | mys_gevaudan | - | a loup-garou werewolf of French legend, tall wolf-headed man with grey fur and torn peasant clothes, game creature |
| golem | 골렘 | GIANT | 6.0 | relic_hansa_cog, relic_hanseatic_seal | - | the Golem of Prague, huge clay humanoid with the Hebrew word emet on its forehead, cracked brown clay body, game creature |
| basilisk | 바실리스크 | QUADRUPED | 2.0 | relic_roman_coin, site_herculaneum | - | a basilisk of medieval bestiaries, serpent-rooster creature with a crown crest and deadly gaze, game creature |
| roc | 로크 | GIANT | 6.0 | relic_dhow_model, relic_swahili_door | - | the Roc, a gigantic bird of prey from Arabian tales, huge wings and talons able to lift an elephant, game creature |
| nue | 누에 | QUADRUPED | 3.0 | relic_lacquer_box | - | a nue, Japanese chimera with monkey face, tanuki body, tiger legs and a snake tail, game creature |
| haetae | 해태 | QUADRUPED | 3.0 | relic_fan | - | a haetae, Korean mythical lion-like guardian beast with a single horn and scales, stone-palace guardian colors, game creature |
| mokele_mbembe | 모켈레음벰베 | QUADRUPED | 5.0 | relic_kente, relic_mask | - | Mokele-mbembe, legendary long-necked river creature of central African swamps, elephant-like body and long neck, game creature |
| persian_div | 디브 | GIANT | 5.0 | relic_mughal_miniature, site_persepolis | - | a div, Persian demon from the Shahnameh, horned giant with spotted skin and tusks, game creature |
| griffin | 그리핀 | QUADRUPED | 4.0 | relic_sundial | - | a griffin, eagle head and wings with a lion body, golden-brown feathers and fur, guarding gold, game creature |
| cyclops | 키클롭스 | GIANT | 7.0 | relic_mosaic | - | a cyclops, one-eyed giant blacksmith from Greek myth, leather apron, hammer, rugged skin, game creature |
| harpy | 하르피이아 | GIANT | 2.6 | relic_astrolabe | - | a harpy from Greek myth, bird body with large dark wings, sharp talons and a fierce woman's face, game creature |
| tikbalang | 티크발랑 | GIANT | 4.0 | site_manila_intramuros | - | a tikbalang, Philippine forest trickster, tall lanky creature with a horse head and long limbs, game creature |
| wyvern | 와이번 | QUADRUPED | 4.0 | site_tower_london | - | a wyvern, two-legged winged dragon of English heraldry, green scales, barbed tail, game creature |
| cerberus | 케르베로스 | QUADRUPED | 4.0 | site_paestum | - | Cerberus, three-headed giant black hound guarding the underworld, serpent tail, game creature |
| lamia | 라미아 | GIANT | 3.4 | relic_amphora | - | a lamia, mythic creature with a woman's upper body and a long serpent tail, ancient Libyan ruins, game creature |
| aswang | 아스왕 | GIANT | 2.8 | zoo_pearl_oyster | - | an aswang, Philippine night creature with bat-like wings and long tongue, pale gaunt figure, game creature |
| frost_wolf | 서리 늑대 | QUADRUPED | 4.9 |  | - |  |
| siren | 세이렌 | GIANT | 3.2 |  | - |  |
| sphinx_guardian | 스핑크스 수호자 | QUADRUPED | 6.5 |  | - | a living stone sphinx guardian with a lion body and pharaoh head, sandstone, Egyptian legend, game creature |
| mangrove_croc | 맹그로브 악어 | QUADRUPED | 3.0 |  | - |  |
| rakshasa | 락샤사 | GIANT | 5.5 |  | - | a rakshasa demon with tiger face, fangs and ornate armor, Indian epic legend, game creature |
| gumiho | 구미호 | QUADRUPED | 3.6 |  | - |  |
| jungle_king | 정글 짐승 왕 | QUADRUPED | 5.3 |  | - |  |
| snow_bear | 설원 곰 | QUADRUPED | 5.5 |  | - |  |
| volcano_colossus | 화산재 거상 | GIANT | 8.5 |  | - |  |
| goblin_band | 고블린 약탈자 | GIANT | 1.6 |  | - |  |
| kraken | 크라켄 | SEA | 0.0 |  | - | the Kraken, a colossal sea monster with huge tentacles rising from dark waves, Norse sea legend, game creature |
| umibozu | 우미보즈 | SEA | 0.0 |  | - |  |
| wolf_pack_alpha | 늑대 무리 우두머리 | QUADRUPED | 2.6 |  | - | a large grey European wolf pack leader, snarling, realistic proportions, game creature |
| gevaudan_beast | 제보당의 짐승 | QUADRUPED | 3.4 |  | - | the Beast of Gevaudan, a huge wolf-like beast with reddish fur and a dark stripe along its back, 18th century French legend, game creature |
| wild_boar | 거대 멧돼지 | QUADRUPED | 1.9 |  | - | a huge wild boar with long tusks and bristly dark fur, European forest, game creature |
| lion_pride | 사자 우두머리 | QUADRUPED | 2.4 |  | - | a male African lion with a dark mane, prowling, realistic proportions, game creature |
| hippo_bull | 성난 하마 | QUADRUPED | 2.2 |  | - | an aggressive bull hippopotamus with open jaws, river mud, game creature |
| anansi | 거미 정령 아난시 | QUADRUPED | 3.0 |  | - | Anansi, a giant clever spider spirit with patterned kente-colored markings, West African folklore, game creature |
| ninki_nanka | 닌키 난카 | QUADRUPED | 4.5 |  | - | Ninki Nanka, a swamp dragon with a horse-like head, crocodile body and crest of horns, West African legend, game creature |
| bengal_tiger | 벵골 호랑이 | QUADRUPED | 2.2 |  | - | a Bengal tiger stalking through tall grass, realistic proportions, game creature |
| king_cobra | 킹코브라 | QUADRUPED | 1.6 |  | - | a giant king cobra raised with hood spread, olive and black scales, game creature |
| komodo | 코모도 왕도마뱀 | QUADRUPED | 1.4 |  | - | a Komodo dragon with forked tongue and heavy scaly body, game creature |
| korean_tiger | 백두산 호랑이 | QUADRUPED | 2.4 |  | - | an Amur (Korean) tiger in snowy pine forest, thick orange and black fur, game creature |
| bulgasari | 불가사리 | QUADRUPED | 4.5 |  | - | Bulgasari, an iron-eating beast with bear body, elephant trunk and needle-like iron fur, Korean legend, game creature |
| tengu | 덴구 | GIANT | 2.6 |  | - | a tengu mountain goblin with red long-nosed face, crow wings and yamabushi robes, Japanese legend, game creature |
| jaguar | 재규어 | QUADRUPED | 1.9 |  | - | a jaguar with rosette spots crouched on a jungle branch, game creature |
| grizzly | 회색곰 | QUADRUPED | 2.8 |  | - | a grizzly bear standing on hind legs, roaring, North American forest, game creature |
| wendigo | 웬디고 | GIANT | 6.0 |  | - | a wendigo, a towering gaunt frost spirit with antlers, Algonquian legend, game creature |
| curupira | 쿠루피라 | GIANT | 2.2 |  | - | Curupira, a forest guardian with flaming red hair and backward-facing feet, Brazilian folklore, game creature |
| taniwha | 타니화 | QUADRUPED | 5.0 |  | - | a taniwha, a great reptilian water guardian with carved Maori spiral patterns, game creature |
| sea_serpent | 바다뱀 | SEA | 0.0 |  | - | a giant sea serpent with a long coiled body, fin crest and barnacles, old sailors' legend, game creature |
| ghost_ship | 유령선 | SEA | 0.0 |  | - | a ghostly 17th century galleon with torn glowing sails and green mist, Flying Dutchman legend, game ship |
| charybdis | 카리브디스 소용돌이 | SEA | 0.0 |  | - | Charybdis, a monstrous whirlpool with a gaping toothed maw at its center, Greek legend, game sea hazard |
| imugi | 이무기 | SEA | 0.0 |  | - | an imugi, a giant serpent-dragon not yet ascended, rising from stormy sea, Korean legend, game creature |

## ④ 사냥 동물 다시 만들기 31종 (기존 것은 전부 불합격 → 뺐음. 합격한 것을 data/animal_ready.json 에 적으면 그 동물부터 사냥이 열림)

털·근육·발·눈이 보이게, 색이 튀지 않게(호랑이가 새빨갛고 늑대 다리가 꺾여 있음). 먼저: 불곰, 멧돼지, 재규어, 사자, 호랑이, 늑대. 다음: 아메리카들소, 물소, 카리브 홍학, 치타, 사슴, 머스코비오리, 홍학, 여우, 기러기, 뿔닭, 하이에나, 표범, 금강앵무, 말코손바닥사슴, 타조, 공작, 사다새, 꿩, 산비둘기, 자고새, 순록, 흰꼬리수리, 큰부리새, 칠면조, 청둥오리

## ⑤ 그 밖의 모델

- `boar`: 멧돼지(사냥터)·거대 멧돼지 — 지금은 곰 모델이 대신 섬
- `frigate`: 프리깃(배) — 모델 없음, 캐러크가 대신 뜸
- `brigantine`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `privateer`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `corvette`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `east_indiaman`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `fluyt`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `galley`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `junk`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `xebec`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `ironclad_frigate`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `paddle_steamer`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
- `ship-pirate-small`: 배 — 장난감처럼 각진 모형이라 불합격. 같은 갈래의 다른 배가 대신 뜸(scripts/ship_feel.gd STAND_IN)
