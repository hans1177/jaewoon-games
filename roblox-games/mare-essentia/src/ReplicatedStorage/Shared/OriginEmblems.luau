--!strict
-- The title's family chooser and both battle HUDs use the same registered atlas cells.
local Emblems = {}
type Spec = {string | number}
Emblems.Specs = table.freeze({
	farmer = table.freeze({"ency_tab_sheet", 1, 256, 256}), noble = table.freeze({"ui_menu_icons_4", 5, 192, 192}),
	merchant = table.freeze({"ui_menu_icons_3", 1, 192, 192}), sailor = table.freeze({"ui_reserve_icons", 0, 192, 184}),
	soldier = table.freeze({"ui_menu_icons_4", 3, 192, 192}), scholar = table.freeze({"ui_menu_icons_3", 4, 192, 192}),
	cook = table.freeze({"ui_menu_icons_4", 9, 192, 192}), doctor = table.freeze({"ency_tab_sheet", 8, 256, 256}),
	craftsman = table.freeze({"ui_menu_icons_4", 1, 192, 192}), clergy = table.freeze({"ui_reserve_icons", 9, 192, 184}),
} :: {[string]:Spec})

-- These are the public, exact roles in the existing roster, not companion family assignments.
local roleEmblem: {[string]: string} = {
	["성직자"]="clergy", ["수녀"]="clergy", ["승려"]="clergy", ["비구니"]="clergy",
	["항해사"]="sailor", ["조타수"]="sailor", ["부선장"]="sailor", ["갑판장"]="sailor",
	["계절풍 선장"]="sailor", ["석호 항해사"]="sailor", ["동기 도선사"]="sailor",
	["다우선 선원"]="sailor", ["정크선 선원"]="sailor", ["광산 출신 선원"]="sailor",
	["포수"]="soldier", ["포술장"]="soldier", ["해군 포수"]="soldier", ["갤리온 포수"]="soldier",
	["판옥선 수군"]="soldier", ["낭인 무사"]="soldier",
	["의사"]="doctor", ["선박 목수"]="craftsman", ["몰락 귀족"]="noble", ["해류 학자"]="scholar",
	["독립 상인"]="merchant", ["향신료 상인"]="merchant", ["베테랑 대상 상인"]="merchant",
	["후추 농부"]="farmer", ["농부 대표"]="farmer",
}
function Emblems.forRole(role: string?): string?
	return if type(role) == "string" then roleEmblem[role] else nil
end

function Emblems.resolve(originId: string?, assets: {[string]: number}): (number?, number?, number?, number?, number?)
	local spec = if type(originId) == "string" then Emblems.Specs[originId] else nil
	if spec == nil then return nil, nil, nil, nil, nil end
	local id = assets["CardArt/" .. tostring(spec[1])]
	local cell, w, h = tonumber(spec[2]), tonumber(spec[3]), tonumber(spec[4])
	if type(id) ~= "number" or id <= 0 or not cell or not w or not h then return nil, nil, nil, nil, nil end
	return id, cell % 4 * w, math.floor(cell / 4) * h, w, h
end

-- The caller supplies its native UI vector and fit mode; registry and crop math stay engine-independent.
function Emblems.apply<T>(image: any, originId: string?, assets: {[string]: number}, vector: (number, number) -> T, fit: any): boolean
	local id, x, y, w, h = Emblems.resolve(originId, assets)
	if not id or not x or not y or not w or not h then return false end
	image.Image = "rbxassetid://" .. tostring(id)
	image.ScaleType = fit
	image.ImageRectOffset = vector(x, y)
	image.ImageRectSize = vector(w, h)
	return true
end

return table.freeze(Emblems)
