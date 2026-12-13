--!strict
-- A fictional personal story. The registered forest is scenery, not evidence of a historical incident.
local F = {
	id = "forest_path_bell", title = "숲길 종소리",
	portId = "gothenburg", siteId = "gothenburg_forest", minYear = 1621,
	backdrop = "field_gothenburg_forest",
	-- Existing FieldScene origin is x=3000. Only this personal observation uses these coordinates.
	x = 3008, z = 42, radius = 13,
}

export type Receipt = { version: number, siteId: string, fieldDay: number, witnessDay: number? }

local function readDay(value: unknown, lastDay: number): number?
	if type(value) ~= "number" then return nil end
	if value >= 0 and value <= lastDay and value % 1 == 0 then return value end
	return nil
end

function F.restore(value: any, lastDay: number): Receipt?
	if type(value) ~= "table" then return nil end
	local record: { [string]: any } = value
	if record.version ~= 1 or record.siteId ~= F.siteId then return nil end
	local fieldDay = readDay(record.fieldDay, lastDay)
	if not fieldDay then return nil end
	local witnessDay = readDay(record.witnessDay, lastDay)
	if witnessDay and witnessDay < fieldDay then witnessDay = nil end
	return { version = 1, siteId = F.siteId, fieldDay = fieldDay, witnessDay = witnessDay }
end

function F.near(x: number, y: number, z: number): boolean
	local dx, dz = x - F.x, z - F.z
	return y >= -2 and y <= 24 and dx * dx + dz * dz <= F.radius * F.radius
end

F.witness = {
	id = "forest_path_bell_witness", title = F.title, chapter = "예테보리의 기록", art = "tavern", npc = "숲길을 오가는 장작꾼",
	lines = {
		"당신은 갈림목에서 적어 온 종끈 매듭과 나무 홈을 보여 준다. 장작꾼은 그 기록부터 받아 읽는다.",
		"“어제는 내가 종을 울렸소. 마을로 오라는 뜻이 아니었어요. 안개에 길을 잃은 사람에게 숲길 안쪽에서 기다리라는 뜻이었지.”",
		"종이 달린 자리와 장작꾼이 들려준 이유는 다른 기록이다. 징표만 보고 마을로 가는 샛길이라고 단정할 수 없다.",
	},
	choices = { { index = 1, text = "장작꾼의 증언을 현장 기록과 따로 남긴다" } },
}
return F
