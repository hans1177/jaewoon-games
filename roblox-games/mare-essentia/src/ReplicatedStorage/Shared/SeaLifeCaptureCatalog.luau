--!strict
-- 대형 해양생물의 3D 포획 분류. 이 표 자체는 조우, 포획, 판매, 식량, 보상을 실행하지 않는다.
-- 정본: KnowledgeCards.luau, SeaCards.luau, docs/zoology/card_production.tsv.
-- 한 행은 카드 ID 한 개다. 종·집합·지역 별칭·색 변이·관찰 장면을 새 종으로 합산하지 않는다.
-- habitat/behavior는 연출 분류이며 기존 카드 획득 조건·좌표·해역·시대를 변경하지 않는다.
-- rights가 확인된 배경용 고래/갈매기도 전용 포획 모델이 아니다. 모델이 없으면 대체 스폰 금지.

local SeaCards = require(script.Parent.SeaCards)

export type Behavior = "runner" | "diver" | "lateral" | "bottom"
export type Habitat = "open_water" | "coastal" | "estuary" | "seafloor" | "deep_water" | "ice_edge" | "shore_air"
export type TaxonStatus = "species" | "group" | "scene" | "variant" | "alias"
export type CaptureClass = "large" | "observation"
export type ObservationReason = "ordinary" | "stationary" | "unresolved_size" | "no_existing_encounter"
	| "shore" | "drifter" | "group_scene" | "bird"
export type BirdEncounter = { read mode: "in_game_shot", read requiresInterference: true }
export type Entry = {
	read id: string,
	read taxonStatus: TaxonStatus,
	read habitat: Habitat,
	read behavior: Behavior?,
	read captureClass: CaptureClass,
	read requiredLifeStage: "adult"?,
	read inSeaCards: boolean,
	read observationReason: ObservationReason?,
	read birdEncounter: BirdEncounter?, -- #2 전용 별도 경로. 기존 방해 판정·승인 모델 없이는 비활성.
	read modelStatus: "missing" | "ambient_only",
	read candidateModelAssetKey: string?, -- exact reserved key; never native approval
	read modelAssetKey: string?, -- 종·모션·사용권·실행을 확인한 포획 모델만 허용. 현재 없음.
	read ambientModelAssetKey: string?, -- 이미 쓰는 관찰 외형 기록. 포획에 전달하지 않음.
	read relatedCardId: string?, -- 같은 종 어장 별칭/색 변이 관계. 모델 권한 상속 아님.
}

local byId: { [string]: Entry } = {}
local entries: { Entry } = {}
local inSeaCards: { [string]: boolean } = {}
for _, row in SeaCards.Rows do
	inSeaCards[row.id] = true
end

local SHOT_IF_INTERFERING: BirdEncounter = {
	mode = "in_game_shot",
	requiresInterference = true,
}
table.freeze(SHOT_IF_INTERFERING)

-- Exact existing AnimalRegisteredProof receipts only. These keys reserve candidates
-- for native model/animation/capture review; they do NOT grant a capture approval.
-- The four unresolved/observation rows remain observation-only. No ambient or generic whale proxy.
local registeredCandidates: { [string]: boolean } = {
	am_turtle_green = true,
	zoo_dugong = true,
	zoo_mahi = true,
	zoo_manatee = true,
	zoo_narwhal = true,
	zoo_orca = true,
	zoo_sperm_whale = true,
	zoo_swordfish = true,
	zoo_tuna = true,
	zoo_walrus = true,
	zoo_whale_shark = true,
	zoo_squid_giant = true,
	zoo_barracuda = true,
	zoo_dolphin = true,
	zoo_stingray = true,
}
table.freeze(registeredCandidates)

local function add(id: string, taxonStatus: TaxonStatus, habitat: Habitat, behavior: Behavior?,
	observationReason: ObservationReason?, ambientModelAssetKey: string?, relatedCardId: string?, birdEncounter: BirdEncounter?)
	local row: Entry = {
		id = id,
		taxonStatus = taxonStatus,
		habitat = habitat,
		behavior = behavior,
		captureClass = if observationReason then "observation" else "large",
		requiredLifeStage = if observationReason then nil else "adult",
		inSeaCards = inSeaCards[id] == true,
		observationReason = observationReason,
		birdEncounter = birdEncounter,
		modelStatus = if ambientModelAssetKey then "ambient_only" else "missing",
		candidateModelAssetKey = if registeredCandidates[id] then "Animals/" .. id else nil,
		modelAssetKey = nil,
		ambientModelAssetKey = ambientModelAssetKey,
		relatedCardId = relatedCardId,
	}
	table.freeze(row)
	byId[id] = row
	table.insert(entries, row)
end

-- 성체 대형 추격의 분류 후보. 현재 승인된 포획 모델이 없어 전부 잠김.
add("am_manatee_carib", "group", "estuary", "bottom") -- 카리브 바다소
add("am_turtle_green", "species", "coastal", "lateral") -- 푸른바다거북
add("pac_humpback", "species", "open_water", "diver") -- 혹등고래
add("zoo_blue_whale", "species", "open_water", "diver") -- 흰긴수염고래
add("zoo_dugong", "species", "coastal", "bottom") -- 듀공
add("zoo_mahi", "species", "open_water", "runner") -- 만새기
add("zoo_manatee", "group", "estuary", "bottom") -- 바다소
add("zoo_manta", "group", "open_water", "lateral") -- 만타가오리
add("zoo_narwhal", "species", "ice_edge", "diver") -- 일각고래
add("zoo_orca", "species", "open_water", "diver") -- 범고래
add("zoo_sea_turtle", "group", "open_water", "lateral") -- 바다거북
add("zoo_sperm_whale", "species", "deep_water", "diver") -- 향유고래
add("zoo_swordfish", "species", "open_water", "runner") -- 황새치
add("zoo_tuna", "group", "open_water", "runner") -- 참치
add("zoo_walrus", "species", "ice_edge", "diver") -- 바다코끼리
add("zoo_whale", "group", "open_water", "diver", nil, "Animals/discovery_whale") -- 고래
add("zoo_whale_shark", "species", "open_water", "lateral") -- 고래상어

-- 일반/소형·저서·정착·미확정 생물. 기존 낚시·도감 관찰과 별도, 대형 추격 아님.
add("am_manowar_jelly", "group", "open_water", nil, "drifter") -- 고깔해파리
add("zoo_squid_giant", "species", "deep_water", "diver", "no_existing_encounter") -- 대왕오징어
add("am_cod_grand", "alias", "seafloor", "bottom", "ordinary", nil, "zoo_cod") -- 그랜드뱅크 대구
add("am_lobster_spiny", "group", "seafloor", "bottom", "ordinary") -- 가시바닷가재
add("pac_sea_otter", "species", "coastal", "lateral", "ordinary") -- 해달
add("zoo_cod", "species", "seafloor", "bottom", "ordinary") -- 대서양 대구
add("zoo_crab_hermit", "group", "seafloor", "bottom", "ordinary") -- 소라게
add("zoo_cuttlefish", "group", "seafloor", "bottom", "ordinary") -- 갑오징어
add("zoo_flying_fish", "group", "open_water", "runner", "ordinary") -- 날치
add("zoo_herring", "species", "open_water", "lateral", "ordinary") -- 북해 청어
add("zoo_lobster", "group", "seafloor", "bottom", "ordinary") -- 바닷가재
add("zoo_lobster_blue", "variant", "seafloor", "bottom", "ordinary", nil, "zoo_lobster") -- 푸른 바닷가재
add("zoo_mackerel", "group", "open_water", "runner", "ordinary") -- 고등어
add("zoo_nautilus", "group", "deep_water", "diver", "ordinary") -- 앵무조개
add("zoo_salmon", "species", "estuary", "runner", "ordinary") -- 대서양 연어
add("zoo_sea_cucumber", "group", "seafloor", "bottom", "ordinary") -- 해삼
add("zoo_sea_snake", "group", "coastal", "lateral", "ordinary") -- 바다뱀
add("zoo_seahorse", "group", "coastal", "bottom", "ordinary") -- 해마
add("pac_marine_iguana", "species", "coastal", "bottom", "shore") -- 바다이구아나
add("zoo_polar_bear", "species", "ice_edge", nil, "shore") -- 북극곰
add("zoo_giant_clam", "group", "seafloor", "bottom", "stationary") -- 대왕조개
add("zoo_oyster", "group", "seafloor", "bottom", "stationary") -- 굴
add("zoo_pearl_oyster", "group", "seafloor", "bottom", "stationary") -- 진주조개
add("zoo_barracuda", "group", "open_water", "runner", "unresolved_size") -- 바라쿠다
add("zoo_dolphin", "group", "open_water", "lateral", "unresolved_size") -- 돌고래
add("zoo_octopus", "group", "seafloor", "bottom", "unresolved_size") -- 문어
add("zoo_sea_lion", "group", "coastal", "diver", "unresolved_size") -- 바다사자
add("zoo_seal", "group", "coastal", "diver", "unresolved_size") -- 바다표범
add("zoo_skate", "group", "seafloor", "bottom", "unresolved_size") -- 가오리
add("zoo_stingray", "group", "seafloor", "bottom", "unresolved_size") -- 노랑가오리

-- 바닷새·연안 조류, 여러 개체가 함께 묘사된 관찰 장면. 수중·그물 대상 아님. 일부 비행 해양 조류만 실제 방해 감지 이후의 별도 #2 경로 후보.
add("am_flamingo_carib", "group", "shore_air", nil, "bird") -- 카리브 홍학
add("zoo_albatross", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 알바트로스
add("zoo_cormorant", "group", "shore_air", nil, "bird") -- 가마우지
add("zoo_eider", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 솜털오리
add("zoo_flamingo", "group", "shore_air", nil, "bird") -- 홍학
add("zoo_frigatebird", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 군함조
add("zoo_gannet", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 가넷
add("zoo_gull", "group", "shore_air", nil, "bird", "Animals/discovery_seagull", nil, SHOT_IF_INTERFERING) -- 갈매기
add("zoo_pelican", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 펠리컨
add("zoo_penguin", "species", "shore_air", nil, "bird") -- 아프리카펭귄
add("zoo_puffin", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 퍼핀
add("zoo_sea_eagle", "species", "shore_air", nil, "bird") -- 흰꼬리수리
add("zoo_tern", "group", "shore_air", nil, "bird", nil, nil, SHOT_IF_INTERFERING) -- 제비갈매기
add("pac_great_barrier_fish", "scene", "coastal", nil, "group_scene") -- 산호초 물고기
add("zoo_lagoon_birds", "scene", "shore_air", nil, "group_scene") -- 석호의 물새

return table.freeze({
	byId = table.freeze(byId),
	entries = table.freeze(entries),
})
