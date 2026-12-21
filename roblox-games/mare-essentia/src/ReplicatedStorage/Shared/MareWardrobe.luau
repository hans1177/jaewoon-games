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
	beard = {
		{ key = "hair_mustache", name = "콧수염", slot = "beard" },
		{ key = "hair_goatee", name = "턱수염", slot = "beard" },
		{ key = "hair_beard_long", name = "긴 수염", slot = "beard" },
	},
	sharedAccessory = {
		{ key = "acc_sailor_headband", name = "선원 머리띠", slot = "hat" },
		{ key = "acc_pearl_hairpin", name = "진주 머리핀", slot = "hat" },
		{ key = "acc_guild_badge", name = "길드 배지", slot = "accessory" },
	},
}
local roomFields = {hair = "roomHair", beard = "roomBeard", sharedAccessory = "roomAccessory", outfit = "roomOutfit"}
Wardrobe.SevilleBaseStyle = "seville_regional_default"
Wardrobe.SevilleDoublet = {
	key = "seville_soft_doublet", source = "captain_source_spain_v37_soft_motion",
	asset = 109728262550467, name = "세비야 더블릿",
}
function Wardrobe.roomField(category)
	return roomFields[category]
end
function Wardrobe.roomSlotName(item)
	local name = {hair = "CaptainHair", beard = "CaptainBeard", hat = "CaptainHat", accessory = "CaptainAccessory"}
	return item and name[item.slot]
end
function Wardrobe.roomChoice(category, key)
	if category ~= "hair" and category ~= "beard" and category ~= "sharedAccessory" then return nil end
	for _, item in Wardrobe.Room[category] do
		if item.key == key then return item end
	end
	return nil
end
-- Exact resident models also exist as multi-part registered meshes, not Accessory handles.
-- Fit only these catalog entries. Dimensions and the crown/forehead rules follow the resident fits.
local roomFit = {
	-- Existing Iberian fits, now selected independently of the portrait.
	hair_mustache = {.58,.18,.19,0,.06,-.438,"beard",75727312883022,"119623211582055",{57,38,27}},
	hair_goatee = {.43,.32,.22,0,-.135,-.48,"beard",129933152719914,"128111933571340",{57,38,27}},
	hair_beard_long = {.68,.43,.28,0,.02,-.375,"beard",130955439204554,"126684571945710",{123,110,95}},
	hair_simpleparted = {1.15, 1.42, 1.18, 0, 0.65, 0, "short"},
	hair_low_bun = {1.15, 1.68, 1.18, 0, 0.79, 0, "bun"},
	hair_sailor_ponytail = {1.15, 2.20, 1.18, 0, 0.67, 0, "long"},
	acc_sailor_headband = {1.12, 1.12, 1.13, 0, 0.38, 0, "band"},
	acc_pearl_hairpin = {0.36, 0.39, 0.40, 0.32, 0.36, -0.12, "pin"},
	acc_guild_badge = {0.36, 0.38, 0.38, 0.17, -0.31, -0.66, "badge"},
}
function Wardrobe.roomSource(people, ids, key)
	local spec = roomFit[key]
	local id = spec and ids["People/" .. key]
	if spec and spec[8] and id ~= spec[8] then return nil end
	local source = id and people and people:FindFirstChild(key)
	return if source and (source:IsA("Model") or source:IsA("Accessory")) then source else nil, id
end

function Wardrobe.fitRoomModel(character, people, ids, item, slotName, runtime)
	local spec = item and roomFit[item.key]
	if not spec or not character or character:GetAttribute("MareOfficialRigJoints") ~= 52 then return nil end
	local anchor = character:FindFirstChild(if item.slot == "accessory" then "UpperTorso" else "Head")
	local source, id = Wardrobe.roomSource(people, ids, item.key)
	if not anchor or not anchor:IsA("BasePart") or not source then return nil end
	local output = runtime.make("Model")
	output.Name = slotName
	local meshes = {}
	for _, part in source:GetDescendants() do
		if not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= 0.95 or not part.Archivable then continue end
		if #meshes >= 24 then output:Destroy(); return nil end
		if spec[9] then
			local meshId = tostring(part.MeshId):match("^rbxassetid://(%d+)$") or tostring(part.MeshId):match("[?&]id=(%d+)")
			if #meshes ~= 0 or meshId ~= spec[9] then output:Destroy(); return nil end
		end
		local mesh = part:Clone()
		if spec[10] then
			local tint = runtime.color(spec[10][1], spec[10][2], spec[10][3])
			mesh.Color = tint
			if runtime.fabric and runtime.smoothPlastic and mesh.Material == runtime.fabric then mesh.Material = runtime.smoothPlastic end
			local appearance = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if appearance then appearance.Color = tint end
		end
		for _, child in mesh:GetChildren() do
			if not child:IsA("SurfaceAppearance") and not child:IsA("Decal") and not child:IsA("Texture") then child:Destroy() end
		end
		mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.Massless = true, false, false, false, true
		mesh.LocalTransparencyModifier = 0
		mesh.Parent = output
		table.insert(meshes, mesh)
	end
	if #meshes == 0 then output:Destroy(); return nil end
	local _, extent = output:GetBoundingBox()
	if math.min(extent.X, extent.Y, extent.Z) <= 0.0001 then output:Destroy(); return nil end
	local size = anchor.Size
	local ratio = math.min(size.X * spec[1] / extent.X, size.Y * spec[2] / extent.Y, size.Z * spec[3] / extent.Z)
	if not (ratio > 0 and ratio < 100) then output:Destroy(); return nil end
	output:ScaleTo(output:GetScale() * ratio)
	local bounds, fitted = output:GetBoundingBox()
	local y, z, yaw = spec[5] * size.Y, spec[6] * size.Z, 0
	if item.slot == "hair" then
		y -= fitted.Y * 0.5
		if spec[7] == "short" and spec[5] * size.Y - fitted.Y < size.Y * 0.20 then
			z += math.clamp(fitted.Z * 0.5 - z - size.Z * 0.42, 0, size.Z * 0.18)
		elseif spec[7] ~= "short" then
			yaw = math.pi
		end
	elseif spec[7] == "beard" then
		y -= fitted.Y * 0.5
		z -= fitted.Z * 0.5
	elseif spec[7] == "band" then
		y += fitted.Y * 0.5
	elseif spec[7] == "pin" and z - fitted.Z * 0.5 < size.Z * -0.35 then
		y = math.clamp(y - fitted.Y * 0.5, size.Y * 0.20, size.Y * 0.42) + fitted.Y * 0.5
	elseif spec[7] == "badge" then
		z = math.min(z, size.Z * -0.5 - fitted.Z * 0.5 - 0.02)
	end
	local pivot = output:GetPivot()
	output:PivotTo(anchor.CFrame * runtime.frame(spec[4] * size.X, y, z) * runtime.angles(0, yaw, 0) * bounds:ToObjectSpace(pivot))
	for _, mesh in meshes do
		local weld = runtime.make("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = anchor, mesh, mesh
		mesh.Anchored = false
	end
	output:SetAttribute("RegisteredAssetId", id)
	output:SetAttribute("MareCaptainRoomModel", true)
	output:SetAttribute("MareCaptainSlot", true)
	output:SetAttribute("CaptainSlotKey", item.key)
	return output
end

function Wardrobe.roomModelMounted(piece, character, ids, item)
	if not piece or not piece:IsA("Model") or piece.Parent ~= character
		or piece:GetAttribute("MareCaptainRoomModel") ~= true or piece:GetAttribute("CaptainSlotKey") ~= item.key
		or piece:GetAttribute("RegisteredAssetId") ~= ids["People/" .. item.key] then return false end
	local anchor = character:FindFirstChild(if item.slot == "accessory" then "UpperTorso" else "Head")
	if not anchor or not anchor:IsA("BasePart") then return false end
	local count = 0
	for _, mesh in piece:GetChildren() do
		local weld = mesh:FindFirstChildOfClass("WeldConstraint")
		if not mesh:IsA("MeshPart") or mesh.Anchored or mesh.MeshId == "" or not weld
			or not weld.Enabled or weld.Part0 ~= anchor or weld.Part1 ~= mesh then return false end
		count += 1
	end
	return count > 0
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
	local roomBeard = Wardrobe.roomChoice("beard", saved.roomBeard)
	if roomBeard then state.roomBeard = roomBeard.key end
	if saved.roomOutfit == Wardrobe.SevilleDoublet.key or saved.roomOutfit == Wardrobe.SevilleBaseStyle then
		state.roomOutfit = saved.roomOutfit
	end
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

function Wardrobe.view(assetIds, state, sevilleAtHome)
	local active = Wardrobe.selected(state)
	local view = { Entries = {}, equipped = active and active.id or nil, cosmeticOnly = true }
	if type(state) == "table" then
		view.roomHair, view.roomBeard, view.roomAccessory = state.roomHair, state.roomBeard, state.roomAccessory
	end
	local regional = Wardrobe.SevilleDoublet
	if sevilleAtHome and assetIds["People/" .. regional.source] == regional.asset then
		view.regionalOutfit = {
			id = regional.key, name = regional.name, description = "지역 기본 복장 · 부드러운 소매",
			selected = type(state) == "table" and state.roomOutfit == regional.key,
			canSelect = active == nil,
		}
	end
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
