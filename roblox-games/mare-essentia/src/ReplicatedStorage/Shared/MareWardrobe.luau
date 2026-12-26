--!nonstrict
-- Catalog/ownership only: Roblox product IDs and paid receipt entitlement are
-- deliberately absent until native clothing and first-party checkout exist.
local Wardrobe = {}
Wardrobe.Entries = {
	{ id = "admiral_dress", minFame = 80, name = "제독 예복", description = "남색 장포 · 금실 견장과 브레이드",
		previewAssetKey = "CardArt/wardrobe_preview_admiral_dress", source = "captain_source_itembox_admiral_dress",
		native = "outfit_captain_itembox_admiral_dress", hideHat = false,
		frame = { lo = { -0.634076, -0.431713, -0.257118 }, hi = { 0.63066, 1.6, 0.239722 }, bodyBottom = -0.28, bodyTop = 1.54 } },
	{ id = "harbor_evening", minFame = 0, name = "항구 연회복", description = "녹색 양모 · 아이보리 조끼와 자수",
		previewAssetKey = "CardArt/wardrobe_preview_harbor_evening", source = "captain_source_itembox_harbor_evening",
		native = "outfit_captain_itembox_harbor_evening", hideHat = false,
		frame = { lo = { -0.645038, -0.28, -0.265854 }, hi = { 0.641362, 1.6, 0.264012 }, bodyBottom = -0.28, bodyTop = 1.54 } },
	{ id = "explorer_cloak", minFame = 30, name = "탐험가 망토", description = "적갈색 후드 · 청동 걸쇠",
		previewAssetKey = "CardArt/wardrobe_preview_explorer_cloak", source = "captain_source_itembox_explorer_cloak",
		native = "outfit_captain_itembox_explorer_cloak", hideHat = true,
		frame = { lo = { -0.684255, -0.28, -0.26256 }, hi = { 0.679649, 2.049158, 0.508731 }, bodyBottom = -0.28, bodyTop = 1.54 } },
}
-- Exact existing models, same options in every nation; purchases and portraits remain separate.
Wardrobe.Room = {
	hair = {
		{ key = "hair_simpleparted", name = "가르마 머리", slot = "hair" },
		{ key = "hair_court_curls", name = "궁정 곱슬", slot = "hair" },
		{ key = "hair_buzzed", name = "짧게 친 머리", slot = "hair" },
		{ key = "hair_low_bun", name = "낮게 올린 머리", slot = "hair" },
		{ key = "hair_buns", name = "양갈래 올림", slot = "hair" },
		{ key = "hair_braided_crown", name = "땋아 올린 머리", slot = "hair" },
		{ key = "hair_sailor_ponytail", name = "묶은 머리", slot = "hair" },
		{ key = "hair_long", name = "긴 생머리", slot = "hair" },
		{ key = "hair_shoulder_waves", name = "어깨 웨이브", slot = "hair" },
		{ key = "hair_side_braid", name = "옆 땋은 머리", slot = "hair" },
	},
	beard = {
		{ key = "hair_mustache", name = "콧수염", slot = "beard" },
		{ key = "hair_goatee", name = "턱수염", slot = "beard" },
		{ key = "hair_beard", name = "짧은 구레나룻", slot = "beard" },
		{ key = "hair_beard_curly", name = "곱슬 수염", slot = "beard" },
		{ key = "hair_beard_coiled", name = "말린 수염", slot = "beard" },
		{ key = "hair_beard_split", name = "갈래 수염", slot = "beard" },
		{ key = "hair_beard_long", name = "긴 수염", slot = "beard" },
	},
	sharedAccessory = {
		{ key = "acc_europe_tricorn", name = "삼각 모자", slot = "hat" },
		{ key = "acc_feather_hat", name = "깃털 모자", slot = "hat" },
		{ key = "acc_nordic_furhat", name = "모피 모자", slot = "hat" },
		{ key = "acc_ottoman_turban", name = "터번", slot = "hat" },
		{ key = "acc_korea_gat", name = "갓", slot = "hat" },
		{ key = "acc_japan_kasa", name = "삿갓", slot = "hat" },
		{ key = "acc_desert_headscarf", name = "사막 두건", slot = "hat" },
		{ key = "acc_sailor_headband", name = "선원 머리띠", slot = "hat" },
		{ key = "acc_pearl_hairpin", name = "진주 머리핀", slot = "hat" },
		-- [빈 자산 연결] 주민용으로 등록된 지역 모자 8종도 선장실에(ResidentHeadwear 실측 경계 그대로)
		{ key = "acc_china_guanmao", name = "명나라 관모", slot = "hat" },
		{ key = "acc_korea_sakkat", name = "삿갓(조선)", slot = "hat" },
		{ key = "acc_europe_bonnet", name = "보닛", slot = "hat" },
		{ key = "acc_malabar_turban", name = "말라바르 터번", slot = "hat" },
		{ key = "acc_seasia_headcloth", name = "동남아 머릿수건", slot = "hat" },
		{ key = "acc_stone_kokoshnik", name = "코코시니크", slot = "hat" },
		{ key = "acc_swahili_kofia", name = "코피아", slot = "hat" },
		{ key = "acc_wafrica_gele", name = "겔레", slot = "hat" },
		{ key = "acc_guild_badge", name = "길드 배지", slot = "accessory" },
	},
}
-- [선장실 염색] 헤어·수염 공용. 흰·연한 원본 텍스처에 곱하는 배율이라 원본 모델은 그대로다.
Wardrobe.HairColors = {
	{ key = "dye_ebony", name = "흑단", rgb = { 30, 26, 24 } },
	{ key = "dye_umber", name = "짙은 갈색", rgb = { 62, 42, 30 } },
	{ key = "dye_chestnut", name = "밤색", rgb = { 104, 62, 36 } },
	{ key = "dye_auburn", name = "적갈색", rgb = { 128, 54, 32 } },
	{ key = "dye_copper", name = "구릿빛", rgb = { 168, 82, 40 } },
	{ key = "dye_honey", name = "꿀빛 금발", rgb = { 200, 156, 88 } },
	{ key = "dye_ash", name = "잿빛 금발", rgb = { 172, 156, 126 } },
	{ key = "dye_silver", name = "은발", rgb = { 182, 180, 176 } },
	{ key = "dye_snow", name = "백발", rgb = { 226, 222, 214 } },
}
-- [선장 예복 염색] 예복의 겉감(양모)만 다시 물들인다. 자수·금실·조끼·안감은 원래 색 그대로.
Wardrobe.OutfitDyes = {
	{ key = "odye_navy", name = "남색", rgb = { 40, 52, 78 } },
	{ key = "odye_crimson", name = "진홍", rgb = { 128, 30, 36 } },
	{ key = "odye_burgundy", name = "포도주색", rgb = { 92, 32, 46 } },
	{ key = "odye_forest", name = "숲녹색", rgb = { 52, 80, 54 } },
	{ key = "odye_teal", name = "청록", rgb = { 32, 88, 92 } },
	{ key = "odye_rust", name = "적갈색", rgb = { 128, 66, 46 } },
	{ key = "odye_charcoal", name = "먹색", rgb = { 42, 40, 44 } },
	{ key = "odye_ivory", name = "상아색", rgb = { 214, 202, 176 } },
}
local outfitPrimary = { ink_navy_wool = true, forest_wool = true, rust_wool_outside = true }
function Wardrobe.pieceDye(name, dyeKey)
	if type(dyeKey) ~= "string" or dyeKey == "" then return nil end
	local material = string.lower(name):match("^wardrobe_[a-z]+_([a-z_]+)")
	if not material or not outfitPrimary[material] then return nil end
	for _, dye in Wardrobe.OutfitDyes do
		if dye.key == dyeKey then return dye.rgb end
	end
	return nil
end
-- [선장실 추천 조합] 한 번에 입는 조합. 각 단계는 기존 서버 검증 요청(SetCaptainRoomStyle·EquipWardrobe)을 그대로 쓴다.
-- outfit은 보유한 예복일 때만 입는다(명성 보상). hat을 쓰는 조합은 공용 헤어를 먼저 벗는다(모자·헤어 하나씩 규칙).
Wardrobe.Presets = {
	{ id = "admiral", name = "제독", detail = "가르마 · 은발 · 콧수염", outfit = "admiral_dress",
		hair = "hair_simpleparted", beard = "hair_mustache", hairColor = "dye_silver" },
	{ id = "corsair", name = "사략선장", detail = "삼각 모자 · 갈래 수염 · 흑단", outfit = "explorer_cloak",
		hat = "acc_europe_tricorn", beard = "hair_beard_split", hairColor = "dye_ebony" },
	{ id = "merchant", name = "대상인", detail = "궁정 곱슬 · 밤색 · 짧은 구레나룻", outfit = "harbor_evening",
		hair = "hair_court_curls", beard = "hair_beard", hairColor = "dye_chestnut" },
	{ id = "explorer", name = "탐험가", detail = "깃털 모자 · 턱수염 · 구릿빛", outfit = "explorer_cloak",
		hat = "acc_feather_hat", beard = "hair_goatee", hairColor = "dye_copper" },
	{ id = "scholar", name = "학자", detail = "긴 생머리 · 긴 수염 · 백발", outfit = "harbor_evening",
		hair = "hair_long", beard = "hair_beard_long", hairColor = "dye_snow" },
	{ id = "sailor", name = "갑판 선장", detail = "묶은 머리 · 선원 머리띠 · 적갈색",
		hair = "hair_sailor_ponytail", hairColor = "dye_auburn", beard = "default" },
	-- [2026-12-24 오너: 여자 주인공에 수염] 여성 선장용 조합. 수염 조합은 여성에게 보이지 않는다(presetsFor).
	{ id = "lady_captain", name = "여선장", detail = "옆 땋은 머리 · 밤색", hair = "hair_side_braid", hairColor = "dye_chestnut", beard = "default", female = true },
	{ id = "lady_noble", name = "귀부인", detail = "낮게 올린 머리 · 흑단", hair = "hair_low_bun", hairColor = "dye_ebony", beard = "default", female = true },
	{ id = "lady_scholar", name = "여학자", detail = "긴 생머리 · 구릿빛", hair = "hair_long", hairColor = "dye_copper", beard = "default", female = true },
}
-- 성별에 맞는 조합만. 여성: 수염 없는 조합만, 남성: 여성 전용 조합 제외.
function Wardrobe.presetsFor(gender)
	local out = {}
	for _, preset in Wardrobe.Presets do
		local hasBeard = preset.beard ~= nil and preset.beard ~= "default"
		if gender == "female" then
			if not hasBeard then table.insert(out, preset) end
		elseif not preset.female then
			table.insert(out, preset)
		end
	end
	return out
end
-- 조합을 요청 순서로 펼친다: {category, key} 또는 {"outfit", id}.
function Wardrobe.presetSteps(preset, wardrobe)
	local steps = {}
	if preset.hat then
		table.insert(steps, { "hair", "default" })
	else
		table.insert(steps, { "sharedAccessory", "default" })
	end
	if preset.hair then table.insert(steps, { "hair", preset.hair }) end
	if preset.hat then table.insert(steps, { "sharedAccessory", preset.hat }) end
	if preset.beard then table.insert(steps, { "beard", preset.beard }) end
	if preset.hairColor then table.insert(steps, { "hairColor", preset.hairColor }) end
	local owned = type(wardrobe) == "table" and wardrobe.Entries
	if preset.outfit and owned then
		for _, entry in owned do
			if entry.id == preset.outfit and entry.canEquip and not entry.equipped then table.insert(steps, { "outfit", preset.outfit }) end
		end
	end
	return steps
end
local roomFields = {hair = "roomHair", beard = "roomBeard", sharedAccessory = "roomAccessory", outfit = "roomOutfit", hairColor = "roomHairColor", outfitDye = "roomOutfitDye"}
Wardrobe.SevilleBaseStyle = "seville_regional_default"
Wardrobe.SevilleDoublet = {
	key = "seville_soft_doublet", source = "captain_source_spain_v37_soft_motion",
	asset = 126144350055639, name = "세비야 더블릿",
}
function Wardrobe.roomField(category)
	return roomFields[category]
end
function Wardrobe.roomSlotName(item)
	local name = {hair = "CaptainHair", beard = "CaptainBeard", hat = "CaptainHat", accessory = "CaptainAccessory"}
	return item and name[item.slot]
end
function Wardrobe.roomChoice(category, key)
	if category == "outfitDye" then
		for _, dye in Wardrobe.OutfitDyes do
			if dye.key == key then return dye end
		end
		return nil
	end
	if category == "hairColor" then
		for _, dye in Wardrobe.HairColors do
			if dye.key == key then return dye end
		end
		return nil
	end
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
	hair_mustache = {.58,.18,.19,0,.06,-.438,"beard",138788066514256,"119623211582055",{57,38,27}},
	hair_goatee = {.43,.32,.22,0,-.135,-.48,"beard",84104904492221,"128111933571340",{57,38,27}},
	hair_beard_long = {.76,.94,.35,0,.02,-.375,"beard",129160896219392,"126684571945710",{123,110,95}},
	hair_simpleparted = {1.15, 1.42, 1.18, 0, 0.65, 0, "short"},
	hair_low_bun = {1.15, 1.68, 1.18, 0, 0.79, 0, "bun"}, -- [2026-12-24 Studio run 51478776093] 180° 회전 시 쪽머리가 얼굴 앞(콧수염처럼)에 붙음 → 회전 제거
	hair_sailor_ponytail = {1.15, 2.20, 1.18, 0, 0.67, 0, "long", back = true},
	acc_sailor_headband = {1.12, 1.12, 1.13, 0, 0.38, 0, "band"},
	acc_pearl_hairpin = {0.36, 0.39, 0.40, 0.32, 0.36, -0.12, "pin"},
	acc_guild_badge = {0.36, 0.38, 0.38, 0.17, -0.31, -0.66, "badge"},
	-- 추가 헤어: 기존 3종과 같은 정수리·뒷머리 규칙(짧은 머리 / 올림 / 긴 머리).
	hair_court_curls = {1.15, 1.42, 1.18, 0, 0.65, 0, "short"},
	hair_buzzed = {1.13, 1.30, 1.16, 0, 0.62, 0, "short"},
	hair_buns = {1.15, 1.68, 1.18, 0, 0.79, 0, "bun"},
	hair_braided_crown = {1.15, 1.68, 1.18, 0, 0.79, 0, "bun"},
	hair_long = {1.15, 2.20, 1.18, 0, 0.67, 0, "long"},
	hair_shoulder_waves = {1.15, 2.20, 1.18, 0, 0.67, 0, "long"},
	hair_side_braid = {1.15, 2.20, 1.18, 0, 0.67, 0, "long"},
	-- 추가 수염: 주민 수염 상한(NPC_BEARD_FIT)과 같은 크기, 윗경계는 기존 선장 수염과 같은 +0.19 보정.
	hair_beard = {.76, .58, .74, 0, -.10, -.42, "beard", nil, nil, {57, 38, 27}},
	hair_beard_curly = {.56, .40, .28, 0, -.10, -.43, "beard", nil, nil, {57, 38, 27}},
	hair_beard_coiled = {.82, .48, .36, 0, .02, -.43, "beard", nil, nil, {57, 38, 27}},
	hair_beard_split = {.50, .88, .22, 0, -.08, -.46, "beard", nil, nil, {57, 38, 27}},
	-- 모자: ResidentHeadwear(주민 실측 경계)와 같은 값. {minX,minY,minZ,maxX,maxY,maxZ,원본 이음선,머리 이음선}
	acc_europe_tricorn = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.950, .275, -1.030, .950, .945, .753, .345, .37, {40, 39, 37}, {30, 27, 26}}},
	acc_feather_hat = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.653, .150, -.571, .653, 1.445, .571, .295, .37},
		-- 흰 텍스처 × glTF 색 배율 원본: Roblox 수입이 배율을 버려 회색으로 보인다(Studio 실측). 부위별 배율 복원.
		-- 수입 이름이 원본 메시 이름과 달라(Studio 재촬영 50842327521에서도 회색) 부위를 모양 비율로 찾는다.
		factorShapes = { {.418, .872, .148, {161, 107, 38}}, {.958, .135, .894, {110, 31, 46}},
			{.489, .581, .237, {204, 191, 158}}, {1.306, .62, 1.142, {79, 51, 31}} }},
	acc_nordic_furhat = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.570, .260, -.541, .570, .857, .541, .315, .34, {47, 65, 83}, {108, 76, 50}}},
	acc_ottoman_turban = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.649, .280, -.621, .607, .980, .633, .330, .35, {201, 193, 174}}},
	acc_korea_gat = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.975, .274, -.975, .975, 1.019, .975, .354, .38, {39, 36, 34}, {30, 27, 26}}, tint = true},
	acc_japan_kasa = {0, 0, 0, 0, 0, 0, "headwear", hat = {-1.094, .297, -1.094, 1.094, .731, 1.094, .346, .40, {160, 129, 75}, {113, 84, 48}}},
	acc_desert_headscarf = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.746, -.942, -.357, .742, .940, .767, .510, .44, {201, 193, 174}}},
	acc_china_guanmao = {0, 0, 0, 0, 0, 0, "headwear", hat = {-1.090, .320, -.469, 1.090, .939, .469, .329, .35, {39, 36, 34}, {30, 27, 26}}},
	acc_korea_sakkat = {0, 0, 0, 0, 0, 0, "headwear", hat = {-1.010, .218, -1.010, 1.010, .990, 1.010, .275, .36, {160, 129, 75}, {113, 84, 48}}},
	acc_europe_bonnet = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.610, -.750, -.296, .610, .891, .574, .500, .43, {201, 193, 174}}},
	acc_malabar_turban = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.552, .290, -.544, .575, .839, .550, .335, .34, {197, 185, 160}}},
	acc_seasia_headcloth = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.511, .295, -.467, .511, .755, .545, .335, .34, {96, 74, 48}}},
	acc_stone_kokoshnik = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.548, .310, -.515, .548, 1.265, .457, .338, .34, {131, 64, 54}}},
	acc_swahili_kofia = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.487, .328, -.458, .487, .790, .458, .350, .35, {200, 191, 171}}},
	acc_wafrica_gele = {0, 0, 0, 0, 0, 0, "headwear", hat = {-.566, .290, -.589, .685, 1.171, .621, .340, .35, {66, 76, 100}}},
}
function Wardrobe.roomSource(people, ids, key)
	local spec = roomFit[key]
	local id = spec and ids["People/" .. key]
	if spec and spec[8] and id ~= spec[8] then return nil end
	local source = id and people and people:FindFirstChild(key)
	return if source and (source:IsA("Model") or source:IsA("Accessory")) then source else nil, id
end

-- Exact registered sailor ponytail: four material primitives; the smallest near-cube is
-- a burgundy ribbon, not hair. The original color/texture must survive the selected hair dye.
-- Source GLB ed1ef33671206856855faa889609066538de7c58 / registered 82767649781463.
local PONYTAIL_RIBBON_ASSET = 82767649781463
local PONYTAIL_PART_DIMENSIONS = {
	{ 0.96416054, 0.09815178, 0.90175297 },
	{ 0.91713914, 1.32865226, 1.11716880 },
	{ 0.48536833, 0.74641447, 0.26328471 },
	{ 0.24, 0.20, 0.24 }, -- source material-7, ribbon; retain imported material unmodified
}
local function normalizedDimensions(x, y, z)
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number"
		or not (x > 0 and y > 0 and z > 0) then return nil end
	local d = { x, y, z }
	table.sort(d) -- import may permute the local part axes
	local magnitude = math.sqrt(x*x + y*y + z*z)
	if not (magnitude > 0 and magnitude < math.huge) then return nil end
	return { d[1]/magnitude, d[2]/magnitude, d[3]/magnitude }, magnitude
end
-- Match every source primitive uniquely, within a shared import scale. Unknown or
-- merged imports retain the existing dye/mount path, but never claim ribbon preservation.
function Wardrobe.ponyTailRibbonPart(parts)
	if type(parts) ~= "table" or #parts ~= #PONYTAIL_PART_DIMENSIONS then return nil end
	local matched = {}
	local minScale, maxScale = math.huge, 0
	for _, part in parts do
		local size = part.Size
		local shape, magnitude = normalizedDimensions(size.X, size.Y, size.Z)
		if not shape or type(magnitude) ~= "number" then return nil end
		local matchIndex = nil
		local matchScale: number = 0
		for index, dims in PONYTAIL_PART_DIMENSIONS do
			local expected, sourceMagnitude = normalizedDimensions(dims[1], dims[2], dims[3])
			if not expected or type(sourceMagnitude) ~= "number" then return nil end
			local errorSquared = (shape[1]-expected[1])^2 + (shape[2]-expected[2])^2 + (shape[3]-expected[3])^2
			if errorSquared < 0.001 then
				if matchIndex or matched[index] then return nil end
				matchIndex, matchScale = index, magnitude/sourceMagnitude
			end
		end
		if not matchIndex or not (matchScale > 0 and matchScale < math.huge) then return nil end
		matched[matchIndex] = part
		minScale, maxScale = math.min(minScale, matchScale), math.max(maxScale, matchScale)
	end
	if maxScale / minScale > 1.15 then return nil end
	return matched[4]
end
-- Studio 51519960567 steps 39/57 and 51522854347: a single baked red hair/face overlay
-- was imported for the authored low-bun model. Reject that exact mesh/texture pair only.
-- A corrected import with the same registered asset ID remains eligible.
function Wardrobe.knownWrongLowBunImport(candidate, assetId)
	if not candidate or assetId ~= 121382706262870 then return false end
	local found = nil
	for _, part in candidate:GetDescendants() do
		if part:IsA("MeshPart") then
			if found then return false end
			found = part
		end
	end
	return found ~= nil and found.Name == "AiPart1"
		and found.MeshId:match("(%d+)$") == "97759959139480"
		and found.TextureID:match("(%d+)$") == "80404225091589"
end
function Wardrobe.fitRoomModel(character, people, ids, item, slotName, runtime)
	local spec = item and roomFit[item.key]
	if not spec or not character or character:GetAttribute("MareOfficialRigJoints") ~= 52 then return nil end
	local anchor = character:FindFirstChild(if item.slot == "accessory" then "UpperTorso" else "Head")
	local source, id = Wardrobe.roomSource(people, ids, item.key)
	if not anchor or not anchor:IsA("BasePart") or not source then return nil end
	if item.key == "hair_low_bun" and Wardrobe.knownWrongLowBunImport(source, id) then return nil end
	local ribbonPart, ribbonStatus = nil, nil
	if item.key == "hair_sailor_ponytail" and runtime.dye then
		ribbonStatus = "unverified"
		if id == PONYTAIL_RIBBON_ASSET then
			local candidates = {}
			for _, part in source:GetDescendants() do
				if part:IsA("MeshPart") and part.MeshId ~= "" and part.Transparency < 0.95 and part.Archivable then
					table.insert(candidates, part)
				end
			end
			ribbonPart = Wardrobe.ponyTailRibbonPart(candidates)
			if ribbonPart then ribbonStatus = "preserved" end
		end
	end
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
		local dyeRgb = if (item.slot == "hair" or item.slot == "beard") and part ~= ribbonPart then runtime.dye else nil
		local tintRgb = dyeRgb or spec[10]
		if tintRgb then
			local tint = runtime.color(tintRgb[1], tintRgb[2], tintRgb[3])
			mesh.Color = tint
			if runtime.fabric and runtime.smoothPlastic and mesh.Material == runtime.fabric then mesh.Material = runtime.smoothPlastic end
			local appearance = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if appearance then appearance.Color = tint end
		end
		local hatSpec = spec.hat
		local factor
		if spec.factorShapes then
			local sz = mesh.Size
			local m = math.max(sz.Magnitude, 1e-6)
			local best = math.huge
			for _, shape in spec.factorShapes do
				local sm = math.sqrt(shape[1] ^ 2 + shape[2] ^ 2 + shape[3] ^ 2)
				local d = (sz.X / m - shape[1] / sm) ^ 2 + (sz.Y / m - shape[2] / sm) ^ 2 + (sz.Z / m - shape[3] / sm) ^ 2
				if d < best then best, factor = d, shape[4] end
			end
		end
		if factor then
			local tint = runtime.color(factor[1], factor[2], factor[3])
			mesh.Color = tint
			local appearance = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if appearance then appearance.Color = tint end
		elseif hatSpec and hatSpec[9] and spec.tint then
			-- 흰 원본 텍스처로 수입되는 모자(갓): 주민과 같은 천색을 곱한다. 원본 텍스처는 그대로.
			local tint = runtime.color(hatSpec[9][1], hatSpec[9][2], hatSpec[9][3])
			mesh.Color = tint
			local appearance = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if appearance then appearance.Color = tint end
		elseif hatSpec and hatSpec[9] and mesh.TextureID == "" and not mesh:FindFirstChildOfClass("SurfaceAppearance")
			and math.max(mesh.Color.R, mesh.Color.G, mesh.Color.B) - math.min(mesh.Color.R, mesh.Color.G, mesh.Color.B) < 0.06 then
			-- 텍스처 없는 기본 회색 수입본만: 주민 모자와 같은 원래 천색·테두리색으로 되돌린다.
			local label = string.lower(mesh.Name)
			local trim = hatSpec[10] and (label:find("binding", 1, true) or label:find("band", 1, true) or label:find("edge", 1, true))
			local rgb = if trim then hatSpec[10] else hatSpec[9]
			mesh.Color = runtime.color(rgb[1], rgb[2], rgb[3])
			if runtime.smoothPlastic then mesh.Material = runtime.smoothPlastic end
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
	local hat = spec.hat
	local ratio
	if hat then
		-- 주민 모자와 같은 균일 배율: 챙·늘어진 천을 유지하고 얕은 R15 머리 깊이에 눌리지 않게 한다.
		ratio = math.min(size.X * (hat[4] - hat[1]) * 1.04 / extent.X, size.Y * (hat[5] - hat[2]) * 1.10 / extent.Y,
			size.Z * (hat[6] - hat[3]) * 1.10 / extent.Z)
	elseif item.slot == "hair" and (spec[7] == "bun" or spec[7] == "long") then
		-- [2026-12-24 Studio run 51481962924] 쪽머리·긴 머리는 뒤로 튀어나온 부분 때문에 깊이(Z)로 배율이 정해져
		-- 머리 덮개 전체가 두상 안으로 작아져 묻혔다(앞머리 조각만 얼굴에 삐죽). 폭·높이로만 배율을 정하고 뒤로 민다(아래).
		ratio = math.min(size.X * spec[1] / extent.X, size.Y * spec[2] / extent.Y)
	else
		ratio = math.min(size.X * spec[1] / extent.X, size.Y * spec[2] / extent.Y, size.Z * spec[3] / extent.Z)
	end
	if not (ratio > 0 and ratio < 100) then output:Destroy(); return nil end
	output:ScaleTo(output:GetScale() * ratio)
	local bounds, fitted = output:GetBoundingBox()
	local y, z, yaw = spec[5] * size.Y, spec[6] * size.Z, 0
	local offsetX = spec[4] * size.X
	if item.slot == "hair" then
		y -= fitted.Y * 0.5
		if spec[7] == "short" and spec[5] * size.Y - fitted.Y < size.Y * 0.20 then
			z += math.clamp(fitted.Z * 0.5 - z - size.Z * 0.42, 0, size.Z * 0.18)
		elseif spec[7] == "bun" or spec[7] == "long" then
			-- 앞선(이마)은 두상 앞면에 맞추고 남는 깊이는 뒤(+Z)로 보낸다.
			z += math.max(0, fitted.Z - size.Z * spec[3]) * 0.5
			if spec.back then yaw = math.pi end
		elseif spec.back then
			-- 원본이 뒤를 보고 수입된 두 헤어만(주민 RESIDENT_BACK_HAIR_YAW와 같은 목록).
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
	elseif hat then
		local dx, dy, dz = hat[4] - hat[1], hat[5] - hat[2], hat[6] - hat[3]
		local cx, cy, cz = (hat[1] + hat[4]) * 0.5, (hat[2] + hat[5]) * 0.5 - hat[7], (hat[3] + hat[6]) * 0.5
		y = size.Y * hat[8] + cy * fitted.Y / dy
		z = cz * fitted.Z / dz
		offsetX = cx * fitted.X / dx
	end
	local pivot = output:GetPivot()
	output:PivotTo(anchor.CFrame * runtime.frame(offsetX, y, z) * runtime.angles(0, yaw, 0) * bounds:ToObjectSpace(pivot))
	for _, mesh in meshes do
		local weld = runtime.make("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = anchor, mesh, mesh
		mesh.Anchored = false
	end
	output:SetAttribute("RegisteredAssetId", id)
	output:SetAttribute("MareCaptainRoomModel", true)
	output:SetAttribute("MareCaptainSlot", true)
	output:SetAttribute("CaptainSlotKey", item.key)
	output:SetAttribute("CaptainSlotDye", if (item.slot == "hair" or item.slot == "beard") and runtime.dyeKey then runtime.dyeKey else "")
	if ribbonStatus then output:SetAttribute("MarePonytailRibbonStatus", ribbonStatus) end
	return output
end

function Wardrobe.roomModelMounted(piece, character, ids, item, dyeKey)
	if not piece or not piece:IsA("Model") or piece.Parent ~= character
		or piece:GetAttribute("MareCaptainRoomModel") ~= true or piece:GetAttribute("CaptainSlotKey") ~= item.key
		or (dyeKey ~= nil and (item.slot == "hair" or item.slot == "beard") and (piece:GetAttribute("CaptainSlotDye") or "") ~= dyeKey)
		or piece:GetAttribute("RegisteredAssetId") ~= ids["People/" .. item.key] then return false end
	if item.key == "hair_low_bun" and Wardrobe.knownWrongLowBunImport(piece, ids["People/" .. item.key]) then return false end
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
-- 저장된 염색을 fitRoomModel runtime 값으로: dye(rgb 표)·dyeKey(검증용 "" = 원본색).
function Wardrobe.dyeRuntime(runtime, state)
	local dye = type(state) == "table" and Wardrobe.roomChoice("hairColor", state.roomHairColor)
	runtime.dye = dye and dye.rgb or nil
	runtime.dyeKey = dye and dye.key or ""
	return runtime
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
	local roomDye = Wardrobe.roomChoice("hairColor", saved.roomHairColor)
	if roomDye then state.roomHairColor = roomDye.key end
	local outfitDye = Wardrobe.roomChoice("outfitDye", saved.roomOutfitDye)
	if outfitDye then state.roomOutfitDye = outfitDye.key end
	if saved.roomOutfit == Wardrobe.SevilleDoublet.key or saved.roomOutfit == Wardrobe.SevilleBaseStyle then
		state.roomOutfit = saved.roomOutfit
	end
	if roomAccessory and (not roomHair or roomAccessory.slot ~= "hat") then state.roomAccessory = roomAccessory.key end
	return state
end

-- [선장 복장 명성 보상] 2026-12-22 오너: "주인공 복장 너무 구리다". 판매 경로가 아직 없어 아무도 못 입던
-- 등록 의상 3벌을 명성 단계로 영구 지급한다(연회복 즉시·탐험가 망토 30·제독 예복 80). 결제가 열리면 조기 해금으로 쓸 수 있다.
function Wardrobe.grantEarned(state, fame)
	if type(state) ~= "table" then state = { owned = {} } end
	if type(state.owned) ~= "table" then state.owned = {} end
	local changed = false
	for _, item in Wardrobe.Entries do
		if item.minFame and type(fame) == "number" and fame >= item.minFame and state.owned[item.id] ~= true then
			state.owned[item.id] = true
			changed = true
		end
	end
	return state, changed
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
		view.roomHairColor = state.roomHairColor
		view.roomOutfitDye = state.roomOutfitDye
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
			equipped = active ~= nil and active.id == item.id, minFame = item.minFame,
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
