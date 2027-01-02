--!strict
-- PremiumCosmetics.luau · 로벅스 치장 상품 목록 (2026-12-24 오너 "유료 나누고 · 만들어 일단")
-- 규칙: 유료는 외형만. 능력치·보상·진행에 영향 없음. productId 는 오너가 Roblox 대시보드에서 개발자 상품을 만든 뒤 채운다.
-- productId 가 없으면 화면에 '상품 등록 대기'로만 보이고 구매 요청을 보내지 않는다.

export type Item = { id: string, name: string, category: string, summary: string, robux: number, productId: number? }

local Categories = {
	{ id = "gear_skin", name = "물품 외형", note = "장착 물품의 겉모습만 바꾼다" },
	{ id = "journal", name = "내 저널 표지", note = "저널 화면의 표지·테두리" },
	{ id = "ship", name = "배 깃발·돛 문양", note = "배 겉모습" },
	{ id = "cabin", name = "선장실 장식", note = "선장실 소품" },
}

local Items: { Item } = {
	{ id = "skin_golden_compass", name = "황금 나침반 외형", category = "gear_skin", summary = "나침반을 금박 장식 외형으로", robux = 79 },
	{ id = "skin_ivory_spyglass", name = "상아 망원경 외형", category = "gear_skin", summary = "망원경을 상아·은 장식 외형으로", robux = 79 },
	{ id = "skin_obsidian_astrolabe", name = "흑요석 아스트롤라베 외형", category = "gear_skin", summary = "아스트롤라베를 흑요석·은 외형으로", robux = 99 },
	{ id = "skin_bone_lantern", name = "고래뼈 등불 외형", category = "gear_skin", summary = "탐험가의 등불을 고래뼈 조각 외형으로", robux = 79 },
	{ id = "journal_bestiary_cover", name = "동물우화집 표지", category = "journal", summary = "목판화 괴물이 새겨진 가죽 표지", robux = 129 },
	{ id = "journal_gilded_cover", name = "금박 사본 표지", category = "journal", summary = "채색 머리글자와 금박 테두리", robux = 129 },
	{ id = "journal_skull_cover", name = "해골 판화 표지", category = "journal", summary = "해적 해골과 모래시계 판화", robux = 129 },
	{ id = "journal_carta_marina", name = "카르타 마리나 지도 테두리", category = "journal", summary = "바다 괴물이 떠다니는 해도 테두리", robux = 149 },
	{ id = "flag_kraken", name = "크라켄 깃발", category = "ship", summary = "촉수 문양 깃발", robux = 99 },
	{ id = "sail_rose_cross", name = "장미 십자 돛 문양", category = "ship", summary = "장미와 십자가 돛 문양", robux = 99 },
	{ id = "sail_sea_dragon", name = "용왕 돛 문양", category = "ship", summary = "동방 용 돛 문양", robux = 99 },
	{ id = "cabin_globe", name = "천구의 장식", category = "cabin", summary = "선장실 책상 위 천구의", robux = 59 },
	{ id = "cabin_curiosity", name = "진기한 물건 진열장", category = "cabin", summary = "선장실 진열장(외형만)", robux = 149 },
}

local ById: { [string]: Item } = {}
for _, it in Items do ById[it.id] = it end

return { Categories = Categories, Items = Items, ById = ById }
