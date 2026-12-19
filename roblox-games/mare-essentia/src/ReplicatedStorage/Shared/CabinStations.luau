--!strict
-- The blueprint is a schematic, not a live 3D NPC position tracker.
local CabinStations = {}

local posts = {
	helm = { 0.69, 0.35, "선미 조타대" },
	mate = { 0.825, 0.53, "선미 지휘실" },
	boatswain = { 0.38, 0.42, "주돛대 옆" },
	gunner = { 0.385, 0.59, "포갑판" },
	surgeon = { 0.72, 0.78, "치료칸" },
	scholar = { 0.59, 0.57, "기록대" },
}
-- CardArt/ui_cabin_broadside: measured in the 1024×576 art itself, not the scroll viewport.
-- Keep the cards in their distinct compartments instead of looking for a nearby space in the water.
local cutawayPosts = {
	helm = { 0.685, 0.405, "선미 조타대" },
	mate = { 0.865, 0.527, "선미 지휘실" },
	boatswain = { 0.43, 0.485, "주돛대 옆" },
	gunner = { 0.22, 0.535, "포갑판" },
	surgeon = { 0.667, 0.716, "선실 치료 자리" },
	scholar = { 0.435, 0.735, "기록대" },
}
local zones = {
	watch = { "상갑판", 0.20, 0.34 },
	repair = { "수리대", 0.19, 0.61 },
	cargo = { "화물·장부", 0.36, 0.79 },
	study = { "관측·기록", 0.47, 0.26 },
	common = { "공용 선실", 0.53, 0.79 },
}
local roleZone: { [string]: string } = {}
local rolesByZone: { [string]: { string } } = {
	watch = { "항해사", "포수", "조타수", "부선장", "갑판장", "포술장", "계절풍 선장", "항해학교 수석", "해군 포수", "석호 항해사", "동기 도선사", "다우선 선원", "낭인 무사", "정크선 선원", "갤리온 포수", "판옥선 수군", "광산 출신 선원", "explorer", "soldier", "privateer", "pirate" },
	repair = { "선박 목수" },
	cargo = { "회계사", "독립 상인", "향신료 상인", "후추 농부", "은광 감독", "장부원", "베테랑 대상 상인", "농부 대표", "merchant" },
	study = { "필사자", "해류 학자", "지식 여행자", "관측 조수" },
	common = { "의사", "성직자", "수녀", "승려", "비구니", "순례자", "몰락 귀족", "옛 영지 시종", "pilgrim" },
}
for zone, names in rolesByZone do
	for _, role in names do roleZone[role] = zone end
end

function CabinStations.posts(ship: { class: number?, steam: boolean?, rowed: boolean? }, cutaway: boolean?)
	if cutaway then
		local result = table.clone(cutawayPosts)
		if (ship.class or 1) <= 1 then
			result.gunner = { 0.22, 0.535, "상갑판 포좌" }
		end
		return result
	end
	local result = table.clone(posts)
	if (ship.class or 1) <= 1 or ship.rowed then
		result.gunner = { 0.61, 0.44, "상갑판 포좌" }
		result.surgeon = { 0.72, 0.74, "선실 치료 자리" }
	end
	if ship.steam then
		result.boatswain = { 0.38, 0.42, "중앙 갑판" }
	end
	return result
end

function CabinStations.zone(def: { role: string?, disciplines: { string }? }): string
	if def.role then return roleZone[def.role] or "common" end
	for _, field in def.disciplines or {} do
		if field == "shipbuilding" or field == "architecture" then return "repair" end
	end
	return "study"
end

CabinStations.Zones = zones
return CabinStations
