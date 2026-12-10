# Game.client.luau 쪼개기 계획

- 전체 22207줄 · 최상위 local 208개 · 구역 132개(80줄 이상 40개)

떼어 내기 쉬운 순서(바깥 local 을 적게 쓰고 작은 구역부터). 떼어 낸 모듈은 필요한 것만 인자/표(ctx)로 넘겨 받는다.

| 순서 | 구역 | 줄 | 크기 | 바깥 local 사용 수 | 사용하는 이름(앞 8개) |
|---|---|---|---|---|---|
| 1 | H.playWonderScene | 19105–19318 | 214 | 6 | AssetIds, H, Sfx, Shared, _, overlayGui |
| 2 | do | 1903–1993 | 91 | 7 | AssetIds, H, PortData, Shared, player, sheetK, view |
| 3 | modelIcon | 687–1055 | 369 | 7 | AssetIds, COLORS, H, ReplicatedStorage, addItemMotion, gui, sheetK |
| 4 | do | 3851–3935 | 85 | 8 | H, _, bubble, card, dock, dockGrid, hud, hudTop |
| 5 | H.statStrip | 6370–6467 | 98 | 8 | H, INK, INK_EDGE, INK_SOFT, UI_BRASS, add, corner, modelIcon |
| 6 | 누르면 작은 말풍선에 항목별(•) 전체 설명을 보여 준다. 제목·숫자·버튼·도감 본문·대화·이야기 장면은 건 | 19992–20145 | 154 | 8 | H, _, corner, currentTab, gear, gui, modelIcon, view |
| 7 | [항해 도구] 아이콘 데이터는 바로 아래 H.hudShortcut 메서드에만 유지한다. | 2470–2727 | 258 | 8 | AssetIds, COLORS, H, UI_BRASS_DARK, _, hudTopGui, modelIcon, view |
| 8 | H.checkNewCards | 14539–14651 | 113 | 9 | H, Shared, _, amount, card, newGameMode, player, sceneHold |
| 9 | H.historyCinematic | 5322–5631 | 310 | 9 | AssetIds, H, PortData, ReplicatedStorage, Sfx, _, corner, player |
| 10 | H.updateHud | 3721–3834 | 114 | 10 | H, PortData, UI_BRASS, _, hudBanner, hudTopGui, hullFill, hullText |
| 11 | mkButton | 1075–1235 | 161 | 10 | AssetIds, COLORS, H, INK, INK_EDGE, Sfx, UI_BRASS, UI_BRASS_DARK |
| 12 | H.questCinematic | 5640–5896 | 257 | 10 | AssetIds, H, PortData, RunService, Sfx, _, corner, hudTop |
| 13 | playEpilogue | 5167–5297 | 131 | 12 | COLORS, PortScene, ReplicatedStorage, _, heroPortrait, mkBox, mkButton, mkLabel |
| 14 | H.tileGrid | 1356–1525 | 170 | 12 | COLORS, H, INK, INK_EDGE, INK_SOFT, PARCHMENT_BOTTOM, PARCHMENT_TOP, UI_BRASS |
| 15 | H.playVoyage | 4480–4666 | 187 | 12 | COLORS, H, MAP_RATIO, RunService, VoyageScene, _, drawLand, geoX |
| 16 | 해설 원고(ENCYCLOPEDIA_BRIEF 2절: latin·summary·looks·facts·trivi | 15581–15951 | 371 | 12 | AssetIds, H, Sfx, _, card, corner, f, mkLabel |
| 17 | confirmSail | 4928–5008 | 81 | 13 | BRASS, COLORS, H, card, corner, mkBox, mkButton, mkLabel |
| 18 | mkRow | 1238–1353 | 116 | 13 | COLORS, H, INK, INK_EDGE, INK_SOFT, PARCHMENT_BOTTOM, PARCHMENT_TOP, UI_BRASS |
| 19 | [첫 경험·실패 이유·한눈에 보기 · 2026-11-28 오너 지시] 글 설명 대신 3단계 그림 카드, 진  | 13445–13660 | 216 | 13 | COLORS, H, UI_BRASS_DARK, add, card, corner, mkButton, mkLabel |
| 20 | H.layoutBook | 2169–2269 | 101 | 14 | H, TAB_NAME, _, captainPlaceholder, content, currentTab, groupOf, headerLabel |
| 21 | H.counselRows | 9173–9287 | 115 | 14 | COLORS, H, TAB_NAME, _, add, amount, call, content |
| 22 | H.renderTabs | 18352–18541 | 190 | 14 | AssetIds, COLORS, H, INK, TAB_NAME, UI_BRASS, UI_BRASS_DARK, _ |
| 23 | H.showCardGain | 11185–11821 | 637 | 14 | AssetIds, GAIN_COLOR, GAIN_RARITY, H, Sfx, Shared, _, card |
| 24 | 역사 사건: 게임 날짜가 실제 사건의 해에 닿으면 선택 창이 뜬다. 고를 때까지 다른 행동은 계속할 수 있다 | 20799–20945 | 147 | 15 | AssetIds, BRASS, COLORS, H, Sfx, _, banner, call |
| 25 | 긴 해설은 '자세히 ▼' 를 눌렀을 때만. 장식·표·지도는 '자세히' 안으로. 데이터·저장·검색 규칙은 기존 | 15956–16353 | 398 | 15 | AssetIds, COLORS, H, Sfx, _, add, bookMaterial, call |
| 26 | [흥정 미니게임 · 오너 확정 5종] 동전·산지·양팔저울·화물·기억. 서버 판정. | 13663–14170 | 508 | 15 | AssetIds, COLORS, H, INK, Sfx, _, banner, call |
| 27 | 최상위 local 을 늘리지 않도록 모두 H 필드로 둔다. 보상·저장값은 건드리지 않는다. | 11960–12618 | 659 | 15 | AssetIds, COLORS, H, Sfx, _, card, corner, hudTop |
| 28 | H.showCardDetail | 10669–11136 | 468 | 16 | COLORS, H, RARITY_NAMES, Shared, _, call, card, corner |
| 29 | 개인 저널 창: 지금 할 일(동료 조언)과 진행 목표(의뢰·직업·도감)를 한 화면에 모아 보여 준다 (오른쪽 | 2865–3511 | 647 | 16 | COLORS, H, SYS_Y, Sfx, Shared, _, card, corner |
| 30 | 새 개별 초상(Portraits/comp_<id>, npc_keeper_<시설>, hero_<국가>)이 등록 | 14176–14537 | 362 | 17 | AssetIds, COLORS, COMPANION_PORTRAIT, FACILITY_ATLAS, FACILITY_TILE, H, Sfx, _ |
| 31 | H.openCabin | 20344–20717 | 374 | 17 | COLORS, H, SHIP_ICON, Shared, Weapons, _, call, corner |
| 32 | H.startField | 10037–10270 | 234 | 21 | AssetIds, COMPANION_PORTRAIT, FieldScene, H, PortScene, Shared, Weapons, _ |
| 33 | 개인 카드 창: 내가 가진 카드(주인공·동료·지식·유물·동물·우군·배)와 지도자 능력을 보여 준다 (오른쪽  | 3514–3706 | 193 | 23 | AssetIds, COLORS, H, NAVY, NAVY2, NavalBattle, SYS_Y, Sfx |
| 34 | renderCodexOverview | 14671–15084 | 414 | 24 | AssetIds, COLORS, H, RARITY_COLOR, RARITY_NAMES, _, add, call |
| 35 | [이야기 흐름 · 2026-11-28 오너 지시] 문제 → 원인 → 할 일 → 바뀌는 것 · 지난 이야기 · | 12956–13442 | 487 | 24 | AssetIds, COLORS, H, INK, Sfx, _, add, amount |
| 36 | sail | 4672–4924 | 253 | 27 | H, PortData, PortScene, RunService, SeaRoutes, Sfx, Shared, VoyageScene |
| 37 | renderYard | 9306–9752 | 447 | 27 | AssetIds, COLORS, H, INK, INK_SOFT, SHIP_ICON, ShipsData, UI_BRASS |
| 38 | call | 4114–4422 | 309 | 28 | DEBUG_LOG, H, NavalBattle, PortData, Sfx, Shared, _, applyView |
| 39 | 최상위 local 을 늘리지 않도록 H 필드만 쓴다. 판정·저장은 서버 그대로. | 12622–12953 | 332 | 29 | AssetIds, COLORS, H, INK, INK_EDGE, PortScene, Sfx, UI_BRASS |
| 40 | openTradeHall | 7991–8698 | 708 | 38 | AssetIds, COLORS, GOOD_ICON, H, INK, INK_EDGE, INK_SOFT, PARCHMENT_TOP |
