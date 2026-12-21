--!nonstrict
-- Catalog/ownership only: Roblox product IDs and paid receipt entitlement are
-- deliberately absent until native clothing and first-party checkout exist.
local Wardrobe = {}
Wardrobe.Entries = {
	{ id = "admiral_dress", name = "제독 예복", description = "남색 장포 · 금실 견장과 브레이드",
		previewAssetKey = "CardArt/wardrobe_preview_admiral_dress", source = "captain_source_itembox_admiral_dress",
		native = "outfit_captain_itembox_admiral_dress", hideHat = false,
		frame = { lo = { -0.634076, -0.431713, -0.257118 }, hi = { 0.63066, 1.6, 0.239722 }, bodyBottom = -0.28, bodyTop = 1.54 } },
	{ id = "harbor_evening", name = "항구 연회복", description = "녹색 양모 · 아이보리 조끼와 자수",
		previewAssetKey = "CardArt/wardrobe_preview_harbor_evening", source = "captain_source_itembox_harbor_evening",
		native = "outfit_captain_itembox_harbor_evening", hideHat = false,
		frame = { lo = { -0.645038, -0.28, -0.265854 }, hi = { 0.641362, 1.6, 0.264012 }, bodyBottom = -0.28, bodyTop = 1.54 } },
	{ id = "explorer_cloak", name = "탐험가 망토", description = "적갈색 후드 · 청동 걸쇠",
		previewAssetKey = "CardArt/wardrobe_preview_explorer_cloak", source = "captain_source_itembox_explorer_cloak",
		native = "outfit_captain_itembox_explorer_cloak", hideHat = true,
		frame = { lo = { -0.684255, -0.28, -0.26256 }, hi = { 0.679649, 2.049158, 0.508731 }, bodyBottom = -0.28, bodyTop = 1.54 } },
}
-- Exact existing models, same options in every nation; purchases and portraits remain separate.
Wardrobe.Room = {
	hair = {
		{ key = "hair_simpleparted", name = "가르마 머리", slot = "hair" },
		{ key = "hair_low_bun", name = "낮게 올린 머리", slot = "hair" },
		{ key = "hair_sailor_ponytail", name = "묶은 머리", slot = "hair" },
	},
	sharedAccessory = {
		{ key = "acc_sailor_headband", name = "선원 머리띠", slot = "hat" },
		{ key = "acc_pearl_hairpin", name = "진주 머리핀", slot = "hat" },
		{ key = "acc_guild_badge", name = "길드 배지", slot = "accessory" },
	},
}
function Wardrobe.roomChoice(category, key)
	if category ~= "hair" and category ~= "sharedAccessory" then return nil end
	for _, item in Wardrobe.Room[category] do
		if item.key == key then return item end
	end
	return nil
end
Wardrobe.ById = {}
local assetByName = {}
for _, item in Wardrobe.Entries do
	Wardrobe.ById[item.id] = item
	assetByName[item.source], assetByName[item.native] = item.id, item.id
end

local R15 = {}
for _, joint in { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
	"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do
	R15[string.lower(joint)] = joint
end

-- Original PBR palette in sRGB for recovery only if an import has no material at all.
local restore = {
	ink_navy_wool = { 44, 56, 77 }, dark_lapis_facing = { 58, 75, 98 },
	aged_gold_thread = { 208, 159, 77, true }, pale_linen = { 221, 204, 175 },
	forest_wool = { 55, 81, 56 }, olive_brocade = { 151, 131, 85, true },
	old_ivory_brocade = { 223, 208, 175 }, warm_black_lining = { 67, 55, 42 },
	rust_wool_outside = { 128, 67, 48 }, worn_rust_seams = { 157, 101, 68 },
	dark_rust_lining = { 83, 52, 45 }, antiqued_bronze_clasp = { 161, 114, 67, true },
	moss_under_tunic = { 91, 95, 70 }, dark_coal_breeches = { 67, 68, 71 },
	parchment_cravat = { 231, 219, 194 },
}
function Wardrobe.resolvePiece(name)
	local joint, material = string.lower(name):match("^wardrobe_([a-z]+)_([a-z_]+)")
	if not joint then return nil end
	return R15[joint], restore[material]
end

-- These exact nations already include a separate bundled captain slot.
-- This preference is only a visibility setting, not acquisition or ownership.
local captainAccessoryNations = {
	england = true, netherlands = true, france = true, denmark = true, sweden = true, venice = true,
	spain = true, portugal = true, ottoman = true, swahili = true, malabar = true, japan = true,
	china = true, korea = true, new_spain = true,
}

function Wardrobe.sanitize(saved)
	local state = { owned = {} }
	if type(saved) ~= "table" or type(saved.owned) ~= "table" then return state end
	-- Only a server-loaded save with the exact catalog IDs can name owned pieces.
	-- Neither a Client view nor the equip request ever creates an entitlement.
	for _, item in Wardrobe.Entries do
		if saved.owned[item.id] == true then state.owned[item.id] = true end
	end
	if type(saved.equipped) == "string" and state.owned[saved.equipped] then state.equipped = saved.equipped end
	if type(saved.hiddenBundledNation) == "string" and captainAccessoryNations[saved.hiddenBundledNation] then
		state.hiddenBundledNation = saved.hiddenBundledNation
	end
	local roomHair = Wardrobe.roomChoice("hair", saved.roomHair)
	local roomAccessory = Wardrobe.roomChoice("sharedAccessory", saved.roomAccessory)
	if roomHair then state.roomHair = roomHair.key end
	if roomAccessory and (not roomHair or roomAccessory.slot ~= "hat") then state.roomAccessory = roomAccessory.key end
	return state
end

function Wardrobe.selected(state)
	local id = type(state) == "table" and state.equipped
	return if type(id) == "string" and type(state.owned) == "table" and state.owned[id] == true then Wardrobe.ById[id] else nil
end

function Wardrobe.matchesAsset(id, assetName)
	return id ~= nil and assetByName[assetName] == id
end

function Wardrobe.requireOwned(state, id, assetIds)
	if type(id) ~= "string" then return false, "선택한 의상이 없어요." end
	if id == "default" then return true end
	local row = Wardrobe.ById[id]
	if not row or type(state) ~= "table" or type(state.owned) ~= "table" or state.owned[id] ~= true then
		return false, "보유한 의상만 착용할 수 있어요."
	end
	if not (assetIds["People/" .. row.source] or assetIds["People/" .. row.native]) then
		return false, "등록된 의상 원본이 아직 없어요."
	end
	return true
end

function Wardrobe.view(assetIds, state)
	local active = Wardrobe.selected(state)
	local view = { Entries = {}, equipped = active and active.id or nil, cosmeticOnly = true }
	if type(state) == "table" then view.roomHair, view.roomAccessory = state.roomHair, state.roomAccessory end
	local owned = type(state) == "table" and type(state.owned) == "table" and state.owned or {}
	for _, item in Wardrobe.Entries do
		local sourceAvailable = (assetIds["People/" .. item.source] or assetIds["People/" .. item.native]) ~= nil
		table.insert(view.Entries, {
			id = item.id, name = item.name, description = item.description,
			previewAssetKey = item.previewAssetKey,
			modelAssetKey = if assetIds["People/" .. item.source] then "People/" .. item.source else nil,
			owned = owned[item.id] == true, canEquip = owned[item.id] == true and sourceAvailable,
			equipped = active ~= nil and active.id == item.id,
			availability = "pending", saleEnabled = false,
		})
	end
	return view
end

function Wardrobe.bundledAccessory(assetIds, state, nationId)
	if type(nationId) ~= "string" or not captainAccessoryNations[nationId] then return nil end
	local slotKey = "captain_" .. nationId .. "_accessory"
	local model = "captain_source_" .. slotKey
	local assetKey = "People/" .. model
	local registered = assetIds[assetKey]
	if type(registered) ~= "number" or not (registered > 0 and registered <= 9007199254740991)
		or registered % 1 ~= 0 then return nil end
	return { name = "기본 선장 장신구", model = model, slotKey = slotKey, assetKey = assetKey,
		hidden = type(state) == "table" and state.hiddenBundledNation == nationId }
end

return Wardrobe
