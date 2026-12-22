--!nonstrict
-- An ordinary trade item never authorizes a farm by itself. The two seed
-- programs below explicitly accept the real carried crop, and still require
-- a matched local scholar's report, game-day research and a lawful farm.
local C = {}
C.portable = table.freeze({
	potato = table.freeze({
		goodId = "potato", title = "감자", genre = "crop", baseCardId = "am_potato",
		cards = table.freeze({ "am_potato", "bot_potato" }), studyKey = "potatoStudies", invalidKey = "_potatoStudyInvalid",
		questId = "q_farm_local_potato_study", requiredDays = 4, outputQty = 2,
	}),
	maize = table.freeze({
		goodId = "maize", title = "옥수수", genre = "crop", baseCardId = "am_maize_plant",
		cards = table.freeze({ "am_maize_plant" }), studyKey = "maizeStudies", invalidKey = "_maizeStudyInvalid",
		questId = "q_farm_local_maize_study", requiredDays = 4, outputQty = 2,
		plantAsset = "Terrain/crops-cornstagec",
	}),
})
C.orchards = table.freeze({
	apple = table.freeze({
		goodId = "apple", title = "사과", genre = "orchard", baseCardId = "bot_apple",
		cards = table.freeze({ "bot_apple" }), studyKey = "appleOrchardStudies", invalidKey = "_appleOrchardStudyInvalid",
		questId = "q_farm_rouen_apple_orchard", requiredDays = 5, outputQty = 2,
		portId = "rouen", originSite = "norman_orchards", orchard = true,
		minCareDays = 2, growDays = 8, afterCareDays = 3,
		siteAsset = "Terrain/field_norman_orchards", siteAssetId = 137952785190610,
		plantAsset = "Terrain/veg_orchard_apple", plantAssetId = 121274315499023,
		cargoAsset = "Cargo/apple", cargoAssetId = 101771292357210,
	}),
})
local combined = table.clone(C.portable)
for id, model in C.orchards do combined[id] = model end
C.operations = table.freeze(combined)
-- Documentation states only: none of these can be used as a recipe, a new
-- commodity, or permission. Keep the cultivar/propagule separate from harvest.
C.heldEvidence = table.freeze({
	wool = "런던·헐·바르셀로나·테살로니키·이스탄불·예테보리·스톡홀름의 기존 양 원본과 현지 가축 연구 경로 사용. 다른 항구는 동일 종·생산·농장 증빙 필요.",
	milk = "암스테르담·코펜하겐·베네치아 소 방목지 현지 연구·운영 경로 사용. 다른 항구에서 우유나 치즈만으로 가축 운영을 인정하지 않아요.",
	apple = "루앙 기존 과수원 관리·수확 경로. 생과를 심거나 다른 항구에 묘목을 새로 만드는 건 별도 근거 필요.",
	orange = "카디스·마르세유·제노바·리스본·세비야의 현지 조사·서재 연구와 기존 오렌지나무 관리·수확 경로. 새 묘목 생산과 다른 항구 이식은 제외.",
	coconut = "캘리컷·몸바사·잔지바르의 실제 코코넛나무와 수확 화물 코드 연결. 현지 조사·연구·성숙 과수 관리, 묘목 생산은 제외.",
	cocoa = "카카오 꼬투리 백과와 시장 카카오는 별개 · 산 종자나 운영 과수원 확인 전 잠김.",
	dates = "대추야자 현지 생산과 지식 기록 있음 · 실제 과수원 모델 및 번식 가능한 원물 증빙 없음.",
	ginseng = "인삼 지식과 약재가 있음 · 거래하는 약재가 묘삼이라는 증빙 없음.",
	cotton = "목화 지식은 있으나 면화 꾸러미를 재배할 종자로 인정하지 않아요.",
	tea = "차나무 카드와 말린 차는 별개 · 모종·삽수 취득이 필요해요.",
	coffee = "판매품의 볶음·생두 구분이나 심을 재료와 운영 묘판이 확인되지 않았어요.",
	pepper = "후추 덩굴 현장이 있지만 말린 향신료를 살아 있는 묘목으로 인정하지 않아요.",
	vanilla = "바닐라 지식과 향료는 별개 · 살아 있는 덩굴과 승인된 과수원 필요.",
	olive_oil = "올리브유는 가공품 · 기름을 올리브 열매 또는 묘목으로 파종하지 않아요.",
	wine = "포도주는 가공품 · 마시는 포도주를 포도원 파종·수확 화물로 쓰지 않아요.",
	raisins = "건포도는 가공품 · 실제 생포도와 구분해요.",
	sugar = "설탕은 제당품 · 사탕수수 삽수로 대체하지 않아요.",
	cheese = "치즈는 가공품 · 우유나 가축이 아니에요.",
	palm_oil = "기름은 가공품 · 기름야자 종자로 대체하지 않아요.",
	leather = "가죽은 가공 재료 · 가죽으로 실제 사육을 시작하지 않아요.",
	indigo = "염료, 살아 있는 인디고와 종자는 별도로 검증해요.",
})
return table.freeze(C)
