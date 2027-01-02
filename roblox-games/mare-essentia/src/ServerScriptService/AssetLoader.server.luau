--!nonstrict
-- 파일명: AssetLoader.server.luau
-- 등록된 상업 이용 가능 모델을 기존 MareAssets 라이브러리에 로드한다.
-- 역할: 항구·시장 필수 모델을 우선, 동시 InsertService 호출을 제한한다.

local InsertService = game:GetService("InsertService")
-- [로블록스 AI 교체] 승인된 교체본이 있으면 기록된 메시·질감·위치로 모델을 다시 조립한다(실패하면 원래 자산).
local AiModels = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("RobloxAiModels"))
-- Specs contain an exact registered candidate, not evidence of a successful asset fetch.
local function finiteNumber(v)
	return type(v) == "number" and v == v and math.abs(v) < math.huge
end
local function vector3Spec(v, positive)
	if type(v) ~= "table" then return false end
	local seen = 0
	for i, n in v do
		if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > 3 or not finiteNumber(n)
			or (positive and n <= 0) then return false end
		seen += 1
	end
	return seen == 3
end
local function assetUri(v)
	if type(v) ~= "string" then return false end
	local id = v:match("^rbxassetid://(%d+)$")
	return id ~= nil and tonumber(id) > 0
end
local function usableAxis(n)
	return finiteNumber(n) and n > 0
end
local function buildAiModel(spec, name)
	local AssetService = game:GetService("AssetService")
	assert(type(spec) == "table" and type(spec.parts) == "table", "AI_SPEC_TYPE")
	local n = #spec.parts
	assert(n > 0, "AI_SPEC_EMPTY")
	local seen = 0
	for i, p in spec.parts do
		assert(type(i) == "number" and i % 1 == 0 and i >= 1 and i <= n and type(p) == "table", "AI_SPEC_DENSE")
		assert(assetUri(p.mesh) and assetUri(p.tex), "AI_SPEC_ASSET_ID")
		assert(vector3Spec(p.size, true) and vector3Spec(p.pos, false) and vector3Spec(p.rot, false), "AI_SPEC_GEOMETRY")
		seen += 1
	end
	assert(seen == n, "AI_SPEC_DENSE")
	-- Own every newly created Instance immediately. Never publish partially built geometry.
	local holder = Instance.new("Model")
	local auditTexture = game:GetService("RunService"):IsStudio()
	local textureReused, textureBound, surfaceCount = 0, 0, 0
	local okBuild, failure = pcall(function()
		local model = Instance.new("Model")
		model.Name = name
		model.Parent = holder
		for i = 1, n do
			local p = spec.parts[i]
			local okPart, part = pcall(function() return AssetService:CreateMeshPartAsync(Content.fromUri(p.mesh)) end)
			assert(okPart, "AI_MESH_CREATE " .. name .. "/" .. i .. " " .. p.mesh .. ": " .. tostring(part))
			assert(typeof(part) == "Instance", "AI_PART_INSTANCE")
			part.Parent = model
			assert(part:IsA("MeshPart"), "AI_PART_TYPE")
			part.Name = "AiPart" .. i
			-- Bind the already-registered image URI only if it is not already present.
			-- Never create/edit a SurfaceAppearance or TexturePack at runtime.
			if part.TextureID == p.tex then
				textureReused += 1
			else
				part.TextureID = p.tex
				textureBound += 1
			end
			if auditTexture and part:FindFirstChildOfClass("SurfaceAppearance") then surfaceCount += 1 end
			part.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
			part.CFrame = CFrame.new(p.pos[1], p.pos[2], p.pos[3]) * CFrame.fromEulerAnglesXYZ(p.rot[1], p.rot[2], p.rot[3])
			part.Anchored = true
			assert(usableAxis(part.Size.X) and usableAxis(part.Size.Y) and usableAxis(part.Size.Z), "AI_PART_SIZE")
		end
		assert(#model:GetChildren() == n, "AI_PART_COUNT")
		local _, bounds = model:GetBoundingBox()
		assert(usableAxis(bounds.X) and usableAxis(bounds.Y) and usableAxis(bounds.Z), "AI_BOUNDS")
		model:SetAttribute("RobloxAiReplacement", true)
		if auditTexture then
			model:SetAttribute("MareAiTextureReused", textureReused)
			model:SetAttribute("MareAiTextureBoundUri", textureBound)
			model:SetAttribute("MareAiSurfaceCount", surfaceCount)
		end
	end)
	if not okBuild then
		holder:Destroy()
		error(failure, 0)
	end
	return holder
end
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local library = ReplicatedStorage:WaitForChild("MareAssets")
-- [초기/전체 분리] 준비 플래그는 입장용, Settled는 모든 등록 요청의 종료용이다.
-- 전체 성공 여부는 기존 실패 기록과 Studio 감사만 판정한다.
ReplicatedStorage:SetAttribute("MareAssetsSettled", false)
local ok, ids = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AssetIds"))
end)
if not ok or type(ids) ~= "table" then
	warn("[MareEssentia] 자산 등록번호를 불러올 수 없음")
	ReplicatedStorage:SetAttribute("MareAssetsSettled", true)
	ReplicatedStorage:SetAttribute("MareAssetsReady", true)
	return
end

local OfficialAdvancedRig = require(ReplicatedStorage.Shared.OfficialAdvancedRig)
ReplicatedStorage:SetAttribute("MareOfficialRigState", "PENDING")
ReplicatedStorage:SetAttribute("MareBlockRigState", "PENDING")

-- [승인된 무료 PBR 원본] 등록 Image ID가 모두 확인된 경우에만 원본 UV 메시의 표면을 보강한다.
-- 원래 TextureID/SurfaceAppearance/MaterialVariant가 있는 메시, 복식 UV 없는 GLB는 손대지 않는다.
-- 모델을 기존 MareAssets에 넣기 전 1회 적용하므로 클론·NPC 거리 갱신 비용은 증가하지 않는다.
local MATERIAL_FINISHES = {
	["Town/house"] = { normal = "mat_wall_plaster_beige_n", rough = "mat_wall_plaster_beige_r" },
	["Town/bench_A"] = { color = "mat_wood_planks_worn_bc", normal = "mat_wood_planks_worn_n", rough = "mat_wood_planks_worn_r" },
	["Town/bench_B"] = { color = "mat_wood_planks_worn_bc", normal = "mat_wood_planks_worn_n", rough = "mat_wood_planks_worn_r" },
	["Town/cobblestones"] = { color = "mat_stone_paving_historic_bc", normal = "mat_stone_paving_historic_n", rough = "mat_stone_paving_historic_r" },
	["Terrain/bridge-stone"] = { normal = "mat_stone_paving_historic_n", rough = "mat_stone_paving_historic_r" },
}

-- [로블록스 선박 재질 복구] 등록된 36척의 원본·모바일 GLB는 같은 팔레트와 재질별 메시를 사용한다.
-- 수입기가 GLB의 baseColorFactor를 흰색으로 놓쳐도 메시 이름 끝의 원본 재질명으로 복원한다.
-- 원본 모델, 기존 텍스처 맵, 자산번호, 외부 업로드 경로는 변경하지 않는다.
local SHIP_V5_COLORS = {
	hull = Color3.fromRGB(98, 59, 36),
	hull2 = Color3.fromRGB(124, 73, 43),
	darkwood = Color3.fromRGB(62, 39, 29),
	wood = Color3.fromRGB(162, 105, 58),
	pine = Color3.fromRGB(189, 138, 81),
	pale = Color3.fromRGB(222, 181, 108),
	deck = Color3.fromRGB(178, 124, 74),
	decklight = Color3.fromRGB(199, 150, 91),
	seam = Color3.fromRGB(83, 55, 35),
	rope = Color3.fromRGB(110, 86, 57),
	rig = Color3.fromRGB(91, 68, 48),
	iron = Color3.fromRGB(67, 76, 81),
	black = Color3.fromRGB(31, 41, 43),
	bronze = Color3.fromRGB(168, 112, 53),
	gold = Color3.fromRGB(223, 178, 78),
	lightgold = Color3.fromRGB(245, 211, 130),
	sail = Color3.fromRGB(241, 220, 173),
	sail2 = Color3.fromRGB(226, 193, 137),
	sailbright = Color3.fromRGB(250, 235, 200),
	ivory = Color3.fromRGB(241, 228, 200),
	sailshade = Color3.fromRGB(194, 169, 133),
	red = Color3.fromRGB(146, 52, 43),
	red2 = Color3.fromRGB(190, 76, 51),
	vermillion = Color3.fromRGB(179, 66, 38),
	blue = Color3.fromRGB(56, 104, 121),
	blue2 = Color3.fromRGB(85, 154, 166),
	teal = Color3.fromRGB(29, 114, 126),
	turquoise = Color3.fromRGB(65, 171, 173),
	mint = Color3.fromRGB(122, 210, 193),
	olive = Color3.fromRGB(80, 100, 73),
	cream = Color3.fromRGB(242, 228, 183),
	ghost = Color3.fromRGB(97, 157, 143),
	ghostdark = Color3.fromRGB(38, 66, 72),
	window = Color3.fromRGB(211, 173, 95),
	reed = Color3.fromRGB(179, 153, 93),
	reed2 = Color3.fromRGB(208, 183, 110),
	white = Color3.fromRGB(245, 241, 224),
	silver = Color3.fromRGB(171, 187, 190),
}
local SHIP_V5_MATERIALS = {
	-- [선체·갑판] 나뭇결과 판재의 미세한 무늬를 Roblox 기본 재질로 표현한다.
	hull = Enum.Material.WoodPlanks, hull2 = Enum.Material.WoodPlanks,
	darkwood = Enum.Material.WoodPlanks, wood = Enum.Material.WoodPlanks,
	pine = Enum.Material.WoodPlanks, pale = Enum.Material.Wood,
	deck = Enum.Material.WoodPlanks, decklight = Enum.Material.WoodPlanks,
	seam = Enum.Material.Wood, reed = Enum.Material.Wood, reed2 = Enum.Material.Wood,
	-- [돛·밧줄] 금속 광택 대신 거친 캔버스·직물 표면을 사용한다.
	sail = Enum.Material.Fabric, sail2 = Enum.Material.Fabric,
	sailbright = Enum.Material.Fabric, sailshade = Enum.Material.Fabric,
	ivory = Enum.Material.Fabric, white = Enum.Material.Fabric,
	cream = Enum.Material.Fabric, rope = Enum.Material.Fabric, rig = Enum.Material.Wood,
	-- [함포·장식] 색이 유지되는 단단한 주조 금속 표면.
	iron = Enum.Material.Metal, black = Enum.Material.Metal,
	bronze = Enum.Material.Metal, gold = Enum.Material.Metal,
	lightgold = Enum.Material.Metal, silver = Enum.Material.Metal,
	window = Enum.Material.Glass,
}
-- 원본 GLB의 재질값과 일치하는 두 등록 버전만 적용한다. 기존 72개 V5 팔레트는 유지한다.
local SHIP_SILHOUETTE = {
	["galleon-silhouette-v1"] = {
		id = "galleon", meshCount = 44,
		tints = {
			darkwood = Color3.fromRGB(69, 43, 28), hull = Color3.fromRGB(130, 89, 56),
			hull2 = Color3.fromRGB(148, 99, 61), bronze = Color3.fromRGB(163, 115, 59),
			sail = Color3.fromRGB(232, 212, 168), sailshade = Color3.fromRGB(171, 143, 99),
		},
	},
	["manila_galleon-silhouette-v1"] = {
		id = "manila_galleon", meshCount = 42,
		tints = {
			darkwood = Color3.fromRGB(61, 48, 31), red = Color3.fromRGB(128, 82, 46),
			hull2 = Color3.fromRGB(150, 115, 66), bronze = Color3.fromRGB(135, 107, 61),
			sail = Color3.fromRGB(219, 209, 181), sailshade = Color3.fromRGB(171, 161, 135),
		},
	},
}

-- [게임 스크립트 권한] SurfaceAppearance.ColorMap은 플러그인 권한에서만 읽힌다. 읽기 실패 시 원본 PBR로 보고 보존한다.
local function surfaceHasColorMap(sa: Instance?): boolean
	if not sa then return false end
	local ok, mapped = pcall(function() return (sa :: any).ColorMap ~= "" end)
	return (not ok) or mapped == true
end

local function restoreShipV5Materials(model, assetName)
	local silhouette = SHIP_SILHOUETTE[assetName]
	if not silhouette and not (assetName:match("%-v5$") or assetName:match("%-v5%-mobile$")) then return 0, 0 end
	local restored, unrecognized = 0, 0
	local roles = if silhouette then {} else nil
	for _, piece in model:GetDescendants() do
		if piece:IsA("MeshPart") then
			-- 원본 제작기는 '선박ID_역할_재질'로 모든 개별 메시의 이름을 지정한다.
			local material = piece.Name:lower():match("_([%w]+)$")
			if not SHIP_V5_COLORS[material] and piece.Parent then
				material = piece.Parent.Name:lower():match("_([%w]+)$")
			end
			local role
			if silhouette then
				local prefix = silhouette.id .. "_"
				local label = piece.Name:lower()
				if label:sub(1, #prefix) ~= prefix and piece.Parent then label = piece.Parent.Name:lower() end
				if label:sub(1, #prefix) == prefix then role, material = label:sub(#prefix + 1):match("^(%w+)_(%w+)$") end
			end
			local color = (silhouette and silhouette.tints[material]) or SHIP_V5_COLORS[material]
			if color then
				piece.Color = color
				local surface = piece:FindFirstChildOfClass("SurfaceAppearance")
				local textured = piece.TextureID ~= "" or (surface and surfaceHasColorMap(surface))
					or (silhouette and piece.MaterialVariant ~= "")
				-- [질감 보존] 승인된 PBR ColorMap은 제거하거나 새로 덮지 않는다.
				-- 맵 없는 모델은 목재·천·금속의 기본 재질로 구분해 회색 평면처럼 보이지 않게 한다.
				if not textured then
					local finish = SHIP_V5_MATERIALS[material]
					if not finish and (material == "red" or material == "red2" or material == "vermillion"
						or material == "blue" or material == "blue2" or material == "teal" or material == "turquoise"
						or material == "mint" or material == "olive" or material == "ghost" or material == "ghostdark") then
						local n = piece.Name:lower()
						finish = if n:find("_flags_", 1, true) or n:find("_rigging_", 1, true) then Enum.Material.Fabric
							else Enum.Material.WoodPlanks
					end
					if silhouette and (role == "sails" or role == "flags" or role == "rigging" and material == "rope") then
						finish = Enum.Material.Fabric
					end
					if finish then piece.Material = finish end
					if surface then surface.Color = color end
				end
				if roles and role then roles[role] = true end
				restored += 1
			else
				unrecognized += 1
			end
		end
	end
	if silhouette then
		model:SetAttribute("MareShipSilhouetteReady", restored >= silhouette.meshCount and unrecognized == 0
			and roles.hull == true and roles.sails == true and roles.masts == true)
	end
	return restored, unrecognized
end

-- 메인 화면에서 쓰는 모델부터 로드하고, 나머지는 기존 폴더로 계속 채운다.
local order = { Town = 1, Naval = 2, Cargo = 3, Interior = 4, Terrain = 5, Castle = 6, Relics = 7, People = 8 }
-- [항구·탐험 초반 조경] 먼저 등록된 승인 메시만 기존 로딩 큐의 맨 앞에서 수입한다.
-- 별도 작업 큐나 임시 모델을 만들지 않고, 기존 우선 선박 두 종 다음에 배치한다.
local earlyScenery = { ["Terrain/Grass_Small"] = true, ["Terrain/Bush_Small"] = true, ["Terrain/Rock_2"] = true }
-- [첫 장면] 프롤로그의 실제 범선 후보와 공용 항구 기본 외형만 초기 대기에 포함한다.
-- 지역별 건물·선박·교역품은 기존 전체 큐에서 계속 로드하며 완료 후 항구를 갱신한다.
local startupModels = {
	["Naval/ship-large"] = true, ["Naval/ship-medium"] = true, ["Naval/boat-sail-a"] = true,
	-- 기본 시작 함선의 실제 등록 모델을 첫 장면 로딩 대상에 포함한다.
	["Naval/caravel-v5"] = true, ["Naval/caravel-v5-mobile"] = true,
	["Town/house"] = true, ["Town/house_chimney"] = true, ["Town/house_door"] = true,
	-- [동아시아 항구] 등록된 기단·기와 본체를 서유럽 공용 집과 같은 초기 큐에서 준비한다.
	["Town/eastasia-base"] = true, ["Town/eastasia-roof"] = true,
	["Town/cobblestones"] = true, ["Town/bench_A"] = true, ["Town/bench_B"] = true,
	["Naval/dock-side"] = true, ["Naval/dock-corner"] = true, ["Naval/structure-platform-dock-small"] = true,
	["Cargo/box-open"] = true, ["Cargo/bag"] = true, ["Cargo/barrel"] = true,
}
-- [R15 실물 복식] 현재 주민·동료 프로필이 실제 사용하는 People 메시만 기존 로더에서 앞당긴다.
-- 장면 진입 후 지연 로드 재장착도 유지하며, 새 큐·모델·다운로드 경로를 만들지 않는다.
local earlyMobParts = {
	["People/male_ranger_body"] = true,
	["People/female_ranger_body"] = true,
	["People/male_ranger_head_hood"] = true,
	["People/female_ranger_head_hood"] = true,
	["People/male_ranger_acc_pauldron"] = true,
	["People/female_ranger_acc_pauldrons"] = true,
	["People/male_peasant_body"] = true,
	["People/male_peasant_plain_body"] = true, -- 단정 몸통(가슴 돌출 완화)
	["People/female_peasant_body"] = true,
	["People/male_peasant_arms"] = true,
	["People/male_peasant_legs"] = true,
	["People/female_peasant_arms"] = true,
	["People/female_peasant_legs"] = true,
	["People/captain_source_captain_spain_hat"] = true,
	["People/hair_beard"] = true,
	["People/hair_buns"] = true,
	["People/hair_long"] = true,
	["People/hair_simpleparted"] = true,
	["People/hair_buzzed"] = true,
	["People/hair_buzzedfemale"] = true,
	-- [신규 승인 3D 머리·액세서리] AssetIds에 등록된 경우에만 기존 우선 로딩 큐에 들어간다.
	["People/hair_braided_crown"] = true,
	["People/hair_low_bun"] = true,
	["People/hair_sailor_ponytail"] = true,
	["People/hair_side_braid"] = true,
	["People/hair_shoulder_waves"] = true,
	["People/hair_court_curls"] = true,
	["People/acc_sailor_headband"] = true,
	["People/acc_pearl_hairpin"] = true,
	["People/acc_ribbon_bow"] = true,
	["People/acc_feather_hat"] = true,
	["People/acc_guild_badge"] = true,
	-- [직업용 소지품 선입고] 35개 직업의 22종 등록된 원본 도구를 기존 큐의 People 복식과 함께 적재한다.
	["Cargo/corn"] = true,
	["Relics/rope-bundle-b"] = true,
	["Relics/rope-bundle-a"] = true,
	["Cargo/bag"] = true,
	["Cargo/bucket"] = true,
	["Relics/drafting-compass"] = true,
	["Relics/handplane"] = true,
	["Relics/hammer"] = true,
	["Cargo/linen"] = true,
	["Cargo/bread"] = true,
	["Relics/saw"] = true,
	["Relics/chisel"] = true,
	["Cargo/fish"] = true,
	["Relics/compass-base"] = true,
	["Relics/weapon-spear"] = true,
	["Relics/weapon-sword"] = true,
	["Relics/journal-open"] = true,
	["Relics/key"] = true,
	["Relics/journal-closed"] = true,
	["Relics/magnifying-glass"] = true,
	["Relics/map-rolled"] = true,
	["Cargo/plate"] = true,
	-- [직접 제작 유럽풍 의상] 로블록스 등록된 3D 재단복만 기존 People 큐에서 로드.
	["People/outfit_vest"] = true,
	["People/outfit_coat"] = true,
	["People/outfit_guard"] = true,
	["People/outfit_apron"] = true,
	["People/outfit_sash"] = true,
	["People/outfit_belt"] = true,
	["People/outfit_cuff"] = true,
	["People/outfit_boot"] = true,
	["People/outfit_stole"] = true,
	-- Existing resident models which are shared across multiple region prefixes.
	["People/hair_mustache"] = true,
	["People/hair_goatee"] = true,
	["People/hair_beard_long"] = true,
	["People/hair_beard_split"] = true,
	["People/hair_beard_curly"] = true,
	["People/hair_beard_coiled"] = true,
	["People/acc_europe_bonnet"] = true,
	["People/acc_europe_tricorn"] = true,
}
-- [등록 탐험 원본] 기존 대기열 순서만 조정한다. 프롤로그 대기 대상에는 넣지 않는다.
local encounterOriginals = {
	["Monsters/giant_chief"] = true, ["Monsters/ruin_guardian"] = true, ["Monsters/jungle_beast"] = true,
	["Monsters/boss_g16"] = true, ["Monsters/boss_g42"] = true, ["Monsters/boss_g27"] = true, ["Monsters/boss_g32"] = true,
}
-- [R15 장착 실사] 실제 InsertService 로드 결과로 복식/액세서리 준비 상태를 분리한다.
-- 등록번호의 존재와 실제 3D 모델 장착 가능 상태를 혼동하지 않는다.
local r15GarmentExpected, r15GarmentLoaded, r15AccessoryExpected, r15AccessoryLoaded = 0, 0, 0, 0
-- [외부 무료 실물 검증] 등록 번호가 없는 CC0 원본은 준비 완료로 보고하지 않는다.
local externalExpected, externalLoaded = 0, 0
ReplicatedStorage:SetAttribute("MareR15WearablesState", "LOADING")
ReplicatedStorage:SetAttribute("MareR15ExternalState", "NOT_REGISTERED")
local queue = {}
for key, assetId in ids do
	local kind, name = string.match(key, "^(%w+)/(.+)$")
	-- UI 이미지(메뉴·교역품·초상화·도감/이벤트 원화)는 모델이 아니므로 InsertService에서 제외한다.
	if kind and name and kind ~= "Menu" and kind ~= "Goods" and kind ~= "Portraits" and kind ~= "CardArt" and kind ~= "Materials" and type(assetId) == "number" and assetId > 0 then
		-- 등록된 선장 본체 의상은 일반 장식보다 먼저 로드한다. 시작 필수 모델 예산은 유지한다.
		local captainNation, captainGarment
		if kind == "People" then
			captainNation = name:match("^outfit_captain_(.+)$")
			if captainNation then
				captainGarment = true
			else
				local sourceName = name:match("^captain_source_(.+)$")
				local slotName = name:match("^captain_source_captain_(.+)$")
					or (not sourceName and name:match("^captain_(.+)$"))
				-- [2026-12-24 Studio run 51491095755] v2 모자·신발·장신구·직업 장신구·선장실 헤어가 일반 순서로 늦게 와
				-- 착용 시점에 선반에 없어 머리·모자·신발이 빠졌다 → 선장 착용품은 모두 선장 의상 순서로 앞당긴다.
				if slotName then
					captainGarment = true
					slotName = slotName:gsub("_f_v2$", ""):gsub("_v2$", "")
				elseif sourceName then
					sourceName = sourceName:gsub("_skin[23]?_([mf])$", "")
				elseif name:match("^hair_") or name:match("^acc_") then
					captainGarment = true
				end
				if slotName then
					for _, suffix in { "_shoe_left", "_shoe_right", "_accessory", "_hat" } do
						if slotName:sub(-#suffix) == suffix then
							captainNation = slotName:sub(1, #slotName - #suffix)
							break
						end
					end
				elseif sourceName then
					local east = { joseon = "korea", ming = "china", edo = "japan" }
					local family = sourceName:match("^([a-z]+)_[mf]$") or sourceName
					captainNation = east[family] or sourceName
					captainGarment = true
				end
			end
		end
		table.insert(queue, { kind = kind, name = name, id = assetId, key = key,
			startup = startupModels[key] == true or earlyScenery[key] == true or name == OfficialAdvancedRig.modelName or name == OfficialAdvancedRig.blockModelName,
			captainNation = captainNation, captainGarment = captainGarment })
		if kind == "People" and string.sub(name, 1, 7) == "outfit_" then r15GarmentExpected += 1 end
		if kind == "People" and string.sub(name, 1, 4) == "acc_" then r15AccessoryExpected += 1 end
		if kind == "People" and string.sub(name, 1, 4) == "cc0_" then externalExpected += 1 end
	end
end
-- [생활 소품 2026-12-23] 로블록스 AI 로 새로 만든 생활 소품(Life/*)은 원래 자산 번호가 없다.
-- 승인된 교체본(RobloxAiModels)만으로 MareAssets/Life 에 조립한다. 실패하면 소품 없이 그 장면이 기본 도형을 쓴다.
-- [AI 전용 자산 우선 2026-12-23 Studio run 51278633214: 18초 안에 0/33 적재] 원본 번호 없는 AI 자산(id 0)은 메시 생성만 하므로 큰 원본들보다 먼저 만든다(정렬 0.95).
-- [미등록 자산 자동 채우기 2026-12-23] 부족 자산 장부의 빈자리(Town/Animals/… 이름 그대로)도 같은 방식으로 조립해
-- MareAssets/<종류>/<이름> 에 둔다. 게임은 이름으로 찾으므로 등록 번호 없이도 자동 배치된다.
local AI_NEW_KINDS = { Life = true, Town = true, Animals = true, Relics = true, Naval = true, Cargo = true, Terrain = true, Interior = true, Castle = true, Monsters = true } -- Monsters: 오너 확인 후 등록한 AI 괴수(2026-12-24)
for key, _ in AiModels do
	local kind, name
	if type(key) == "string" then kind, name = string.match(key, "^(%w+)/(.+)$") end
	-- Keep invalid specs in the existing load/failure tally rather than throwing before the worker.
	if kind and AI_NEW_KINDS[kind] and not ids[key] then
		table.insert(queue, { kind = kind, name = name, id = 0, key = key, startup = false })
	end
end
-- [자산 개정판] 2026-12-22 오너 "자동 제작·등록·연결 이후 계속 업데이트": 제작기가 고친 모델은 <이름>_r2.._r9 로 새로 등록되고,
-- 로드되면 같은 선반 이름(<이름>)을 최신 개정판이 차지한다. 게임 코드는 이름만 쓰므로 바꾸지 않아도 새 모델이 연결된다.
-- 원본 등록번호·키는 그대로 남고(되돌리기 = 개정판 키 삭제), 이전 모델은 <이름>__prev 로 선반에 보존한다.
local revisionTop = {}
for key in ids do
	local kind, name = string.match(key, "^(%w+)/(.+)$")
	local base, n = string.match(name or "", "^(.+)_r([2-9])$")
	if kind and base then
		local k = kind .. "/" .. base
		revisionTop[k] = math.max(revisionTop[k] or 0, tonumber(n) :: number)
	end
end
-- 시작 프롤로그에서 사용하는 승인된 실물 범선을 먼저 로드한다.
-- 최초 대기 대상과 실제 수입 순서를 일치시킨다. 기존 전체 큐·동시성은 유지한다.
table.sort(queue, function(a, b)
	if a.startup ~= b.startup then return a.startup end
	local ap = if a.name == OfficialAdvancedRig.blockModelName then -3 elseif a.name == OfficialAdvancedRig.modelName then -2
		elseif a.kind == "People" and (a.name == OfficialAdvancedRig.woodlandTop or a.name == OfficialAdvancedRig.workBoots) then -1.5 elseif a.key == "Naval/ship-large" then -1 elseif a.key == "Naval/ship-medium" then 0 elseif earlyScenery[a.key] then 0.5
		elseif a.kind == "Relics" and string.match(a.name, "^weapon%-") then 0.75
		elseif earlyMobParts[a.key] then 0.8 elseif encounterOriginals[a.key] then 0.87 elseif a.captainGarment then 0.9 elseif a.id == 0 then 0.95 else order[a.kind] or 99
	local bp = if b.name == OfficialAdvancedRig.blockModelName then -3 elseif b.name == OfficialAdvancedRig.modelName then -2
		elseif b.kind == "People" and (b.name == OfficialAdvancedRig.woodlandTop or b.name == OfficialAdvancedRig.workBoots) then -1.5 elseif b.key == "Naval/ship-large" then -1 elseif b.key == "Naval/ship-medium" then 0 elseif earlyScenery[b.key] then 0.5
		elseif b.kind == "Relics" and string.match(b.name, "^weapon%-") then 0.75
		elseif earlyMobParts[b.key] then 0.8 elseif encounterOriginals[b.key] then 0.87 elseif b.captainGarment then 0.9 elseif b.id == 0 then 0.95 else order[b.kind] or 99
	if ap ~= bp then return ap < bp end
	return a.key < b.key
end)

local cursor = 1
local pending, loaded, failed = #queue, 0, 0

-- [현재 항구 우선] 기존 서버 전용 세션 속성으로 아직 요청하지 않은 모델의 순서만 조정한다.
-- 플레이어 여러 명의 항구를 함께 반영하며, 시작 필수 모델과 이미 실행 중인 요청은 건드리지 않는다.
local portPriorityConnection
-- Optional unpublished Studio fish preflight: server-only deadline, no new queue/workers/startup assets.
local qaFishPriorityKey = "MareQaNativeSeaFishPreflight"
local qaFishPriorityAllowed = RunService:IsStudio() and game.GameId == 0 and game.PlaceId == 0
local qaFishIds = { ["Animals/zoo_mahi"] = 131871434859998, ["Animals/zoo_swordfish"] = 111358340954968 }
local core = script.Parent:FindFirstChild("Core")
if core and #queue > 0 then
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local portOk, portData, regions, cultures = pcall(function()
		return require(shared.Ports), require(shared.Regions), require(shared.PortCultures)
	end)
	if portOk then
		local portTiers = {}
		for portId, port in portData.Ports do
			portTiers[portId] = regions.tierOf(portId, port.lat, port.lon)
		end
		-- A player's approved coastal and hunting assets must enter the same queue before
		-- they open an immediate life scene. Derive only from the server-confirmed port:
		-- no client-supplied keys, startup gate, worker or additional InsertService call.
		local lifeOk, lifeFish, lifeHunt = pcall(function()
			return require(shared.LifeFish), require(shared.LifeHunt)
		end)
		local thraceScenery = {
			"Terrain/tree-detailed", "Terrain/tree-oak-dark", "Terrain/kenney_tree_defaultDark",
			"Terrain/kenney_rock_largeB", "Terrain/kenney_rock_largeD", "Terrain/veg_fern",
			"Terrain/veg_woodland_understory", "Terrain/grass-leafs",
		}
		local function regionalLifePriority(activePorts)
			local wanted = {}
			if not lifeOk then return wanted end
			local function registered(key)
				return (type(ids[key]) == "number" and ids[key] > 0) or AiModels[key] ~= nil
			end
			local function add(key)
				if type(key) ~= "string" then return end
				-- Prefer the newest registered revision that actually occupies the base
				-- shelf. Keep the base in the next priority tier as a native fallback.
				local revision = revisionTop[key]
				local latest = if revision then key .. "_r" .. revision else nil
				if latest and registered(latest) then wanted[latest] = 0.88 end
				if registered(key) then wanted[key] = 0.90 end
			end
			for portId in activePorts do
				local port = portData.Ports[portId]
				local fishOk, _, kinds = pcall(lifeFish.seaFor, port.lat or 0, port.lon or 0)
				if fishOk and type(kinds) == "table" then
					for index = 1, #kinds do
						local kindOk, _, key = pcall(lifeFish.visualKind, kinds, index)
						if kindOk then add(key) end
					end
				end
				local huntOk, ground, common, rare = pcall(lifeHunt.groundFor, port.lat or 0, port.lon or 0, portId)
				if huntOk and type(common) == "table" and type(rare) == "table" then
					for _, list in { common, rare } do
						for _, species in list do
							local spec = lifeHunt.Species[species]
							if spec then add(spec.key) end
						end
					end
					-- Exact registered scenery currently requested by HuntShootScene's
					-- existing Thrace-only asynchronous scenery replacement.
					if ground == "트라키아 숲" then for _, key in thraceScenery do add(key) end end
				end
			end
			return wanted
		end
		-- 실제 항해 장면에서 사용하는 등록 소품만 공용 해상 우선 대상으로 삼는다.
		local seaModels = {
			["Naval/ship-medium"] = true, ["Naval/ship-large"] = true, ["Naval/boat-sail-a"] = true,
			["Naval/cannon-ball"] = true,
			["Naval/buoy"] = true, ["Naval/boat-row-small"] = true, ["Naval/palm-detailed-straight"] = true,
			["Naval/ship-ghost"] = true, ["Naval/flag-high"] = true, ["Town/rock-wide"] = true,
			["Naval/barrel"] = true, ["Naval/ship-wreck"] = true,
			["Terrain/cliff-rock"] = true, ["Terrain/campfire-stones"] = true,
			["Terrain/log-stack"] = true, ["Terrain/canoe"] = true,
			["People/Worker_Male"] = true, ["Cargo/fish-large"] = true,
			["Animals/discovery_seagull"] = true, ["Animals/discovery_whale"] = true,
			-- Registered fish school illustrations used by LifeFish.visualKind; keep them near existing sea props.
			["Animals/zoo_cod"] = true, ["Animals/zoo_herring"] = true, ["Animals/zoo_mackerel"] = true,
			["Animals/zoo_salmon"] = true, ["Animals/zoo_tuna"] = true, ["Animals/zoo_swordfish"] = true,
			["Animals/zoo_mahi"] = true, ["Animals/zoo_flying_fish"] = true,
			-- [사냥·조업 실물 2026-12-24 Studio: 사냥 짐승이 늦게 로드돼 대체 상자로 보임] 사냥감·갈매기도 앞당긴다.
			["Animals/deer"] = true, ["Animals/wolf"] = true, ["Animals/brown_bear"] = true, ["Animals/reindeer"] = true,
			["Animals/am_moose"] = true, ["Animals/leopard"] = true, ["Animals/am_jaguar"] = true, ["Animals/zoo_bengal_tiger"] = true,
			["Animals/water_buffalo"] = true, ["Animals/zoo_arctic_fox"] = true, ["Animals/pig"] = true,
			["Animals/pheasant"] = true, ["Animals/quail"] = true, ["Animals/duck_v2"] = true, ["Animals/goose"] = true,
			["Animals/turkey"] = true, ["Animals/guinea_fowl"] = true, ["Animals/zoo_peacock"] = true, ["Animals/muscovy_duck"] = true,
			["Animals/zoo_gull"] = true,
			["Animals/pigeon"] = true, ["Animals/zoo_sea_eagle"] = true, ["Animals/zoo_flamingo"] = true, ["Animals/am_flamingo_carib"] = true,
			["Animals/zoo_pelican"] = true, ["Animals/am_macaw"] = true, ["Animals/am_toucan"] = true, ["Animals/zoo_ostrich"] = true,
			["Animals/lion"] = true, ["Animals/hyena"] = true, ["Animals/cheetah"] = true, ["Animals/am_bison"] = true,
		}
		-- Keep the approved pieces of the same facade kit close together for the
		-- active port. This reorders the existing tail; it never extends startup waiting.
		local facadeModules = {
			["Town/kenney_grey_wall_01"] = true,
			["Town/kenney_grey_window_square_01"] = true,
			["Town/kenney_grey_window_round_01"] = true,
			["Town/kenney_grey_window_narrow_01"] = true,
			["Town/kenney_grey_door_round_01"] = true,
			["Town/kenney_grey_arch_01"] = true,
			["Town/kenney_wood_wall_01"] = true,
			["Town/kenney_wood_window_square_01"] = true,
			["Town/kenney_wood_door_01"] = true,
			["Town/kenney_roof_straight_green_01"] = true,
			["Town/kenney_roof_straight_red_01"] = true,
			["Town/kenney_grey_door_square_01"] = true,
			["Town/kenney_wood_door_round_01"] = true,
			["Town/wall-window-shutters"] = true,
			["Town/roof-gable-end"] = true,
		}
		for index, item in queue do
			item.originalOrder = index
			if item.kind == "Town" then
				-- 긴 항구 식별자(예: cape_town)와 원본 파일의 하이픈을 모두 지원한다.
				local prefix = item.name
				while prefix and not portTiers[prefix] do
					prefix = string.match(prefix, "^(.+)[_-][^_-]+$")
				end
				item.portId = prefix
				if not prefix then item.culture = string.match(item.name, "^([a-z]+)_") end
			elseif item.kind == "People" then
				item.culture = string.match(item.name, "^outfit_([a-z]+)_")
					or string.match(item.name, "^hair_([a-z]+)_") or string.match(item.name, "^acc_([a-z]+)_")
			end
		end
		local qaFishLastDeadline
		local function reorderPending()
			if cursor > #queue then return end
			local qaDeadline = if qaFishPriorityAllowed then core:GetAttribute(qaFishPriorityKey) else nil
			local qaFish = type(qaDeadline) == "number" and qaDeadline > os.clock() and qaDeadline <= os.clock() + 120
			local qaPrioritized = {}
			local activePorts, activeTiers, activeCultures, activeNations = {}, {}, {}, {}
			for key, portId in core:GetAttributes() do
				if string.sub(key, 1, 14) == "MareAssetPort_" and type(portId) == "string" and portTiers[portId] then
					activePorts[portId] = true
					activeTiers[portTiers[portId]] = true
					local nation = portData.Ports[portId].country
					if nation then activeNations[nation] = true end
					-- Portugal shares its exact national shoes and garment sources with its islands.
					if nation == "madeira" or nation == "azores" then activeNations.portugal = true end
					local culture = cultures.REGION[portId]
					if culture then
						activeCultures[culture] = true
						-- 공용 소품 묶음(west_street_lamp 등)도 현재 항구 문화권과 같은 우선순위로 불러온다.
						local group = cultures.PROP_GROUP and cultures.PROP_GROUP[culture]
						if group then activeCultures[group] = true end
					end
				end
			end
			local active = next(activePorts) ~= nil
			local lifePriority = regionalLifePriority(activePorts)
			-- 현재 항구가 공용 원본을 쓰는 문화권이면 해당 헤어도 같은 우선순위로 로드한다.
			-- Pose의 기존 공유 문화권 선택과 동일한 등록 원본만 사용한다.
			local sharedHair = {
				hair_swahili_male = activeCultures.creole, hair_swahili_female = activeCultures.creole,
				hair_hanse_male = activeCultures.pacific or activeCultures.stone,
				hair_colonial_female = activeCultures.stone,
				hair_seasia_male = activeCultures.tropic, hair_med_female = activeCultures.tropic,
			}
			local europeHeadwear = activeCultures.britain or activeCultures.france or activeCultures.iberia
				or activeCultures.italy or activeCultures.brick or activeCultures.hanse or activeCultures.med
				or activeCultures.north or activeCultures.nordic or activeCultures.stone or activeCultures.england
				or activeCultures.portugal or activeCultures.spain or activeCultures.netherlands
			local tail = {}
			for index = cursor, #queue do
				local item = queue[index]
				local exactQaFish = qaFish and qaFishIds[item.key] == item.id and item.id > 0
				if exactQaFish then table.insert(qaPrioritized, item.key) end
				item.priority = if item.startup then 0
					elseif exactQaFish then 0.44
					elseif item.kind == "People" and (item.name == OfficialAdvancedRig.woodlandTop or item.name == OfficialAdvancedRig.workBoots) then 0.45
					-- While the authoritative port is unresolved, leave country-specific
					-- wearables behind the neutral startup/common queue; do not reserve or cancel in-flight work.
					elseif not active then (if item.id ~= 0 and (item.captainNation or (item.captainGarment and not earlyMobParts[item.key])) then 2 else 1)
					elseif item.captainNation and activeNations[item.captainNation] and item.captainGarment then 0.5
					-- Port visual culture and country need not have the same key (Istanbul: desert/ottoman).
					elseif item.id ~= 0 and item.kind == "People" and item.culture and (activeCultures[item.culture] or activeNations[item.culture]) then 0.75
					elseif item.id ~= 0 and item.kind == "People" and not item.captainNation and earlyMobParts[item.key] then 0.8
					elseif lifePriority[item.key] then lifePriority[item.key]
					elseif item.id == 0 then 0.95
					elseif item.captainNation and activeNations[item.captainNation] then 1
					elseif item.portId and activePorts[item.portId] then 1
					elseif item.culture and activeCultures[item.culture] then 1
					elseif item.kind == "People" and (sharedHair[item.name] or (europeHeadwear and
						(item.name == "acc_europe_bonnet" or item.name == "acc_europe_tricorn"))) then 1
					elseif facadeModules[item.key] then 1.5
					elseif item.captainGarment then 2
					elseif seaModels[item.key] then 2
					elseif item.portId and activeTiers[portTiers[item.portId]] then 3
					elseif not item.portId then 4
					else 5 + portTiers[item.portId]
				table.insert(tail, item)
			end
			table.sort(tail, function(a, b)
				if a.priority ~= b.priority then return a.priority < b.priority end
				return a.originalOrder < b.originalOrder
			end)
			for offset, item in tail do queue[cursor + offset - 1] = item end
			if qaFish and qaDeadline ~= qaFishLastDeadline then
				qaFishLastDeadline = qaDeadline
				table.sort(qaPrioritized)
				print("[QA] SEA_NATIVE_FISH_PENDING_PRIORITY", #qaPrioritized, table.concat(qaPrioritized, ","), "cursor", cursor)
			elseif not qaFish then qaFishLastDeadline = nil end
		end
		portPriorityConnection = core.AttributeChanged:Connect(function(key)
			if string.sub(key, 1, 14) == "MareAssetPort_" or (qaFishPriorityAllowed and key == qaFishPriorityKey) then reorderPending() end
		end)
		reorderPending()
	else
		warn("[MareEssentia] 항구 우선순위 자료 확인 실패, 기존 모델 순서 유지")
	end
end
local shipColorModels, shipColorParts, shipUnknownParts, shipColorExpected = 0, 0, 0, 0
-- [스튜디오 실물 재질 점검] 등록 원본 9종을 한 번만 집계한다. 게임 저장/선적/재질은 건드리지 않는다.
local outfitModels, outfitParts, outfitWhite, outfitMapped, outfitMaterialized = 0, 0, 0, 0, 0
local outfitColorMaps, outfitNormalMaps, outfitRoughnessMaps, outfitMetalnessMaps = 0, 0, 0, 0
local outfitMissing = {}
local outfitMapUnreadable, outfitMaterialDetails = 0, {}
for _, item in queue do
	if item.kind == "Naval" and (item.name:match("%-v5$") or item.name:match("%-v5%-mobile$")) then
		shipColorExpected += 1
	end
end
-- [Studio QA] 등록 모델 전체의 실제 로딩 성공·실패를 카운트하며 라이브 저장/동작은 건드리지 않는다.
local studioAudit = RunService:IsStudio()
if studioAudit then
	ReplicatedStorage:SetAttribute("MareAiMalaccaState", if AiModels["Town/malacca_landmark_full"] then "QUEUED" else "UNREGISTERED")
	ReplicatedStorage:SetAttribute("MareAiMalaccaDetail", "")
end
local failedKeys = {}
-- [3D 품질 자동 검사] 로딩된 승인 모델의 실측 공간 크기만 Studio에서 감사한다.
-- 원본 메시/UV/PBR, AssetId, 게임 진행 데이터, 실서버 성능은 변경하지 않는다.
local geometryChecked, geometryInvalid = 0, 0
local geometryIssues = {}
-- [원본 재질 전수 진단] Studio에서만 수입 직후의 재질 상태를 분류한다.
local materialGroups = {}
local materialChecked, materialUnreadable, materialSuspects = 0, 0, 0
if studioAudit then
	ReplicatedStorage:SetAttribute("MareModelGeometryAuditState", "RUNNING")
	ReplicatedStorage:SetAttribute("MareModelAuditState", "RUNNING")
	ReplicatedStorage:SetAttribute("MareModelAuditTotals", "")
	ReplicatedStorage:SetAttribute("MareOutfitMaterialAuditState", "RUNNING")
end
local priorityPending = 0
for _, asset in queue do
	if asset.startup then priorityPending += 1 end
end

if #queue == 0 then ReplicatedStorage:SetAttribute("MareAssetsSettled", true) end
if studioAudit and #queue == 0 then
	ReplicatedStorage:SetAttribute("MareModelAuditTotals", HttpService:JSONEncode({registered = 0, loaded = 0, failed = 0, errors = { "NO_REGISTERED_MODELS" }}))
	ReplicatedStorage:SetAttribute("MareModelAuditState", "FAIL")
	ReplicatedStorage:SetAttribute("MareModelGeometryAuditState", "FAIL")
	ReplicatedStorage:SetAttribute("MareOutfitMaterialAuditState", "FAIL")
end
-- [초기 로딩] 첫 장면 요청이 진행 중이면 후순위 요청은 입장 대기 범위(5초)까지만 양보한다.
-- 지연된 초기 모델이 전체 큐를 막지 않으며 Studio 전체 검증·동시 작업자 수는 유지한다.
local loadStarted = os.clock()
local initialPriorityDeadline = loadStarted + 5
local startupTotal = priorityPending
for _ = 1, 12 do
	task.spawn(function()
		while cursor <= #queue do
			-- [우선순위 유지] 대기 중에는 항목을 예약하지 않아 현재 항구 변경이 큐에 반영된다.
			while priorityPending > 0 and cursor <= #queue and not queue[cursor].startup
				and os.clock() < initialPriorityDeadline do
				task.wait(0.1)
			end
			if cursor > #queue then break end
			local item = queue[cursor]
			cursor += 1
			local captainLoadFinished = false
			if item.captainGarment then
				task.delay(12, function()
					if not captainLoadFinished then
						warn("[CaptainWear][Server] LOAD_DELAY", game.PlaceVersion, item.key, item.id, "LoadAsset pending")
					end
				end)
			end
			local good, container
			local nativeLoaded = false -- only an actual successful InsertService load may establish source identity
			local aiSpec = AiModels[item.key]
			local malaccaAudit = studioAudit and item.key == "Town/malacca_landmark_full"
			if malaccaAudit then ReplicatedStorage:SetAttribute("MareAiMalaccaState", "BUILDING") end
			if aiSpec ~= nil then
				good, container = pcall(buildAiModel, aiSpec, item.name)
				if not good then warn("[MareEssentia] 로블록스 AI 교체본 조립 실패 → 원래 자산", item.key, container) end
			end
			-- 등록 번호 없는 AI 전용(id 0)은 원래 자산이 없으므로 LoadAsset 을 부르지 않고 실패로 둔다.
			if not good and item.id > 0 then
				good, container = pcall(InsertService.LoadAsset, InsertService, item.id)
				nativeLoaded = good == true
			end
			if item.captainGarment and (not good or container == nil) then
				local errorText = string.lower(tostring(container))
				local denied = errorText:find("permission",1,true) or errorText:find("forbidden",1,true)
					or errorText:find("not authorized",1,true) or errorText:find("not allowed",1,true)
					or errorText:find("not approved",1,true) or errorText:match("%f[%d]40[13]%f[%D]")
				local transient = container == nil or errorText:find("timeout",1,true)
					or errorText:find("timed out",1,true) or errorText:find("temporar",1,true)
					or errorText:find("throttl",1,true) or errorText:find("connection reset",1,true)
					or errorText:match("%f[%d]429%f[%D]") or errorText:match("%f[%d]50[234]%f[%D]")
				if transient and not denied then
					warn("[CaptainWear][Server] LOAD_RETRY", game.PlaceVersion, item.key, item.id, tostring(container))
					task.wait(0.75)
					good, container = pcall(InsertService.LoadAsset, InsertService, item.id)
					nativeLoaded = good == true
				end
			end
			captainLoadFinished = true
			if good and typeof(container) == "Instance" then
				local model = container:FindFirstChildWhichIsA("Model") or container
				local group = library:FindFirstChild(item.kind)
				if model:IsA("Model") and model:FindFirstChildWhichIsA("BasePart", true) and group then
					-- [기존 원본 품질 검사] 등록된 모델의 실제 3축 크기만 스튜디오에서 확인.
					-- 메시를 합성하거나 텍스처/스케일을 임의 수정하지 않는다.
					if studioAudit then
						geometryChecked += 1
						local boundsOk, _, bounds = pcall(model.GetBoundingBox, model)
						local valid = boundsOk and bounds
							and bounds.X > 0.0001 and bounds.Y > 0.0001 and bounds.Z > 0.0001
							and bounds.X < math.huge and bounds.Y < math.huge and bounds.Z < math.huge
						if not valid then
							geometryInvalid += 1
							if #geometryIssues < 24 then table.insert(geometryIssues, item.key) end
						end
					end
					-- [원본 재질 전수 진단] 기존 보정 전에 측정하며, 지도 접근 실패와 지도 없음은 구분한다.
					if studioAudit then
						materialChecked += 1
						local detail = { parts = 0, grayPlasticWithoutMap = 0, colorMaps = 0, normalMaps = 0,
							roughnessMaps = 0, metalnessMaps = 0, textureParts = 0, variants = 0, unreadableMaps = 0 }
						for _, piece in model:GetDescendants() do
							if piece:IsA("BasePart") and piece.Transparency < 0.95 then
								detail.parts += 1
								local textured = piece:IsA("MeshPart") and piece.TextureID ~= ""
								for _, child in piece:GetChildren() do
									if child:IsA("SpecialMesh") and child.TextureId ~= "" then textured = true; break end
								end
								if textured then detail.textureParts += 1 end
								local variant = piece.MaterialVariant ~= ""
								if variant then detail.variants += 1 end
								local surface = piece:FindFirstChildOfClass("SurfaceAppearance")
								local colorMapped, colorUnreadable = false, false
								if surface then
									for _, map in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
										local readable, present = pcall(function() return (surface :: any)[map] ~= "" end)
										if not readable then
											detail.unreadableMaps += 1
											if map == "ColorMap" then colorUnreadable = true end
										elseif present then
											if map == "ColorMap" then detail.colorMaps += 1; colorMapped = true
											elseif map == "NormalMap" then detail.normalMaps += 1
											elseif map == "RoughnessMap" then detail.roughnessMaps += 1
											else detail.metalnessMaps += 1 end
										end
									end
								end
								local low = math.min(piece.Color.R, piece.Color.G, piece.Color.B)
								local high = math.max(piece.Color.R, piece.Color.G, piece.Color.B)
								if not textured and not variant and not colorMapped and not colorUnreadable
									and low >= 0.35 and high - low <= 0.10
									and (piece.Material == Enum.Material.Plastic or piece.Material == Enum.Material.SmoothPlastic) then
									detail.grayPlasticWithoutMap += 1
								end
							end
						end
						if detail.grayPlasticWithoutMap > 0 then materialSuspects += 1 end
						materialUnreadable += detail.unreadableMaps
						local category = materialGroups[item.kind]
						if not category then category = {}; materialGroups[item.kind] = category end
						category[item.name] = detail
					end
					-- [항구 우물] Studio 실측에서 콘텐츠 표현이 없는 5개 TextureID만 제거한다.
					-- CC0 원본 모델의 메시·스케일·구조는 보존하며, 라이브러리 복제 전에 재질을 복구한다.
					if item.key == "Town/village-well" then
						local unavailable = {
							["131733628065975"] = true, ["111140593310889"] = true,
							["134307586169558"] = true, ["139141388446795"] = true,
							["118471529732548"] = true,
						}
						local repaired = 0
						for _, mesh in model:GetDescendants() do
							if mesh:IsA("MeshPart") and unavailable[mesh.TextureID:match("%d+") or ""] then
								mesh.TextureID = ""
								mesh.MaterialVariant = ""
								local name = mesh.Name:lower()
								if name:find("stone ring", 1, true) then
									mesh.Material = Enum.Material.Slate
									mesh.Color = Color3.fromRGB(120, 119, 110)
								elseif name:find("bail", 1, true) then
									mesh.Material = Enum.Material.CorrodedMetal
									mesh.Color = Color3.fromRGB(105, 105, 99)
								elseif name:find("rope", 1, true) then
									mesh.Material = Enum.Material.Fabric
									mesh.Color = Color3.fromRGB(161, 148, 117)
								else
									mesh.Material = Enum.Material.Wood
									mesh.Color = Color3.fromRGB(119, 95, 70)
								end
								repaired += 1
							end
						end
						print("[MareEssentia] village-well unavailable textures removed=" .. repaired)
					end
					-- [런던 원본 재질] 실제 GLB의 이름/색상 계수를 대조한 4개 원본만 복원한다.
					-- 선형 RGB를 sRGB로 변환한 원본 색이며, 이름 모르는 복합 메시와 기존 맵은 보존한다.
					local londonSlots = {
						["Town/london_tavern_1"] = { wood = true, rooftiles_red = true, plaster = true, windows = true, wood_light = true, stone_dark = true, stone_light = true },
						["Town/london_trade_1"] = { wood = true, wood_side = true, plaster = true, wood_light = true, windows = true, rooftiles = true, stone_light = true, stone_dark = true, stone = true, rooftiles_red = true, beige = true },
						["Town/london_harbor_1"] = { stone_light = true, stone_dark = true, stone = true, wood = true, wood_side = true },
						["Town/london_house_1"] = { stone_light = true, stone_dark = true, stone = true, wood = true, wood_side = true },
					}
					local slots = londonSlots[item.key]
					if slots then
						local palette = {
							wood = { Color3.fromRGB(98, 66, 38), Enum.Material.Wood },
							wood_side = { Color3.fromRGB(151, 131, 89), Enum.Material.WoodPlanks },
							wood_light = { Color3.fromRGB(127, 86, 50), Enum.Material.Wood },
							rooftiles_red = { Color3.fromRGB(96, 40, 29), Enum.Material.ClayRoofTiles },
							rooftiles = { Color3.fromRGB(33, 88, 96), Enum.Material.RoofShingles },
							plaster = { Color3.fromRGB(158, 154, 119), Enum.Material.Plaster },
							beige = { Color3.fromRGB(158, 154, 119), Enum.Material.Plaster },
							windows = { Color3.fromRGB(47, 47, 47), Enum.Material.Wood },
							stone_dark = { Color3.fromRGB(99, 107, 118), Enum.Material.Slate },
							stone_light = { Color3.fromRGB(117, 127, 132), Enum.Material.Slate },
							stone = { Color3.fromRGB(79, 81, 87), Enum.Material.Slate },
						}
						local restored, unresolved = 0, 0
						for _, piece in model:GetDescendants() do
							if piece:IsA("MeshPart") and piece.Transparency < 0.95 then
								local low = math.min(piece.Color.R, piece.Color.G, piece.Color.B)
								local high = math.max(piece.Color.R, piece.Color.G, piece.Color.B)
								if low >= 0.35 and high - low <= 0.10
									and (piece.Material == Enum.Material.Plastic or piece.Material == Enum.Material.SmoothPlastic) then
									local name = piece.Name:lower()
									local entry = slots[name] and palette[name]
									local mapped = piece.TextureID ~= "" or piece.MaterialVariant ~= "" or piece:FindFirstChildOfClass("SurfaceAppearance") ~= nil
									for _, child in piece:GetChildren() do
										if child:IsA("Decal") or child:IsA("Texture") then mapped = true end
									end
									if entry and not mapped then
										piece.Color, piece.Material, piece.Reflectance = entry[1], entry[2], 0
										restored += 1
									else
										unresolved += 1
									end
								end
							end
						end
						model:SetAttribute("MareLondonSourceColorsRestored", restored)
						model:SetAttribute("MareLondonSourceColorsUnresolved", unresolved)
						if studioAudit then print("[MareEssentia] london original colors " .. item.key .. " restored=" .. restored .. " unresolved=" .. unresolved) end
					end
					-- [36척 선체 색상] 수입 모델을 라이브러리에 넣기 전 한 번만 색·질감을 복원한다.
					-- 항구/해전/조선소는 기존 템플릿을 복제하므로 추가 처리 비용이 없다.
					if item.kind == "Naval" and (item.name:match("%-v5$") or item.name:match("%-v5%-mobile$")) then
						local colored, unknown = restoreShipV5Materials(model, item.name)
						if colored > 0 then shipColorModels += 1 end
						shipColorParts += colored
						shipUnknownParts += unknown
					elseif item.kind == "Naval" and SHIP_SILHOUETTE[item.name] then
						local colored, unknown = restoreShipV5Materials(model, item.name)
						if studioAudit then print("[MareEssentia] ship silhouette " .. item.key .. " restored=" .. colored
							.. " unnamed=" .. unknown .. " ready=" .. tostring(model:GetAttribute("MareShipSilhouetteReady"))) end
					end
					-- [실제 수입 재질 감사] GLB 9종이 Roblox에 들어온 상태 그대로 판별한다.
					-- Runtime 모델에 임의 색을 칠하지 않으며 오직 Studio 진단값만 수집한다.
					if studioAudit and item.kind == "People"
						and string.sub(item.name, 1, 7) == "outfit_" then
						outfitModels += 1
						local detail = { meshParts = 0, whiteParts = 0, colorMaps = 0, normalMaps = 0, roughnessMaps = 0, metalnessMaps = 0, unreadableMaps = 0 }
						outfitMaterialDetails[item.name] = detail
						for _, piece in model:GetDescendants() do
							if piece:IsA("MeshPart") then
								outfitParts += 1
								detail.meshParts += 1
								local color = piece.Color
								if color.R > 0.94 and color.G > 0.94 and color.B > 0.94 then
									outfitWhite += 1
									detail.whiteParts += 1
								end
								if piece.Material == Enum.Material.Metal or piece.Material == Enum.Material.Fabric
									or piece.Material == Enum.Material.Leather then
									outfitMaterialized += 1
								end
								local surface = piece:FindFirstChildOfClass("SurfaceAppearance")
								if piece.TextureID ~= "" or (surface and surfaceHasColorMap(surface)) then
									outfitMapped += 1
								end
								-- [실물 재질 4종] 색만 입힌 플라스틱이 아닌 원본 256px 텍스처 여부를 확인한다.
								if surface then
									-- [권한과 실제 누락 분리] 접근 불가를 빈 맵 또는 정상 맵으로 추정하지 않는다.
									for _, map in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
										local readable, present = pcall(function() return (surface :: any)[map] ~= "" end)
										if not readable then
											outfitMapUnreadable += 1
											detail.unreadableMaps += 1
										elseif present then
											if map == "ColorMap" then outfitColorMaps += 1; detail.colorMaps += 1
											elseif map == "NormalMap" then outfitNormalMaps += 1; detail.normalMaps += 1
											elseif map == "RoughnessMap" then outfitRoughnessMaps += 1; detail.roughnessMaps += 1
											else outfitMetalnessMaps += 1; detail.metalnessMaps += 1 end
										end
									end
								end
							end
						end
					end
					-- [원본 PBR 보존] 로블록스 서버 실행 중 SurfaceAppearance 맵 쓰기는 권한 오류를 낸다.
					-- 기존 등록 모델의 원본 맵/MaterialVariant는 보존하며 런타임에 새 맵을 만들지 않는다.
					-- 승인된 재질 맵 연결은 기존 자산 제작·재등록 경로에서 완료해야 한다.
					if MATERIAL_FINISHES[item.key] then
						local authoredFinish = false
						for _, mesh in model:GetDescendants() do
							if mesh:IsA("MeshPart") and (mesh.TextureID ~= "" or mesh.MaterialVariant ~= ""
								or mesh:FindFirstChildOfClass("SurfaceAppearance")) then
								authoredFinish = true
								break
							end
						end
						if not authoredFinish then
							model:SetAttribute("PBRFinishPending", item.key)
						end
					end
					model.Name = item.name
					-- This exact registrar-approved model uses native skinned pieces and Motor6Ds,
					-- not an accessory cage. Keep the authored graph on the existing asset shelf.
					local nativeEdo = item.key == "People/captain_source_edo_m" and item.id == 122527791720580
						or (item.key == "People/captain_source_edo_f" and item.id == 74431032609272)
						-- [조선 원본 스킨 의상] 에도와 같이 원본 그래프 유지(Studio SWAP_DONE 남녀 확인)
						or (item.key == "People/captain_source_joseon_m" and item.id == 78314310193844)
						or (item.key == "People/captain_source_joseon_f" and item.id == 92763089687628)
						-- [명 원본 스킨 의상] Studio 남녀 SWAP_DONE 확인 → 원본 그래프 유지
						or (item.key == "People/captain_source_ming_m" and item.id == 81093976476253)
						or (item.key == "People/captain_source_ming_f" and item.id == 138723677109704)
						-- [12국 스킨 의상] west-twelve 남녀 24벌도 원본 그래프(뼈·스킨) 유지
						or (string.match(item.key, "^People/captain_source_[%a_]+_skin[23]?_[mf]$") ~= nil and type(item.id) == "number")
					local nativeSevilleSoft = item.key == "People/captain_source_spain_v37_soft_motion"
						and item.id == 126144350055639
					if item.kind == "People" and not nativeEdo and not nativeSevilleSoft then
						-- 동일 등록번호의 실제 원본에 부착점·케이지가 있을 때만 공용 착용 구조로 정규화한다.
						-- 기존 Model 선반 이름은 유지해 주민/선장/몬스터가 같은 원본을 참조한다.
						local convertedOk, converted = pcall(OfficialAdvancedRig.convertWearable, model, item.name, nil, nil, Instance.new, Enum.AccessoryType)
						if convertedOk and converted then
							model.PrimaryPart = nil
							for _, child in model:GetChildren() do child:Destroy() end
							converted.Parent = model
							model:SetAttribute("MareWearableConversion", converted:GetAttribute("MareWearableConversion"))
						end
					end
					if item.kind == "People" and item.name == OfficialAdvancedRig.modelName then
						-- The official sample is an asset-library reference, not Mare's player appearance.
						-- Never install it as StarterCharacter; retain the existing spawn and outfit pipeline.
						local okRig, complete = pcall(OfficialAdvancedRig.isComplete, model)
						if okRig and complete then model:SetAttribute("MareOfficialRigJoints", 52) end
						ReplicatedStorage:SetAttribute("MareOfficialRigState",
							if not okRig then "VALIDATION_ERROR" elseif complete then "READY_52" else "INCOMPLETE_ORIGINAL")
						ReplicatedStorage:SetAttribute("MareOfficialRigScope", "LIBRARY_ONLY")
						if not okRig then warn("[MareEssentia] official R15+ validation error", complete) end
					end
					-- Stamp the exact successful platform load for the server-only Stockholm staging candidate.
					-- A matching shelf name alone is not proof that this registered model was loaded.
					if (item.key == "Animals/am_moose" and item.id == 119371467872322)
						or (item.key == "Terrain/field_stockholm_woods" and item.id == 94035123259140) then
						model:SetAttribute("MareStockholmHuntAssetKey", item.key)
						model:SetAttribute("MareStockholmHuntAssetId", item.id)
					end
					do
						local revBase, revN = string.match(item.name, "^(.+)_r([2-9])$")
						if revBase and tonumber(revN) == revisionTop[item.kind .. "/" .. revBase] then
							local prev = group:FindFirstChild(revBase)
							if prev and not prev:GetAttribute("MareAssetRevision") then prev.Name = revBase .. "__prev" end
							model.Name = revBase
							model:SetAttribute("MareAssetRevision", tonumber(revN))
							model:SetAttribute("MareAssetRevisionKey", item.key)
						elseif not revBase and revisionTop[item.key] then
							local current = group:FindFirstChild(item.name)
							if current and current:GetAttribute("MareAssetRevision") then model.Name = item.name .. "__prev" end
						end
					end
					-- Server-observed platform identity, not a hash or a claim about capture motion.
					-- A revision renamed onto a base shelf keeps the actual source key.
					if item.kind == "Animals" or item.kind == "Monsters" then
						model:SetAttribute("MareNativeSourceAssetKey", if nativeLoaded then item.key else nil)
						model:SetAttribute("MareNativeSourceAssetId", if nativeLoaded then item.id else nil)
					end
					model.Parent = group
					if malaccaAudit then
						ReplicatedStorage:SetAttribute("MareAiMalaccaState", "SHELF_READY")
						ReplicatedStorage:SetAttribute("MareAiMalaccaDetail", model.Name)
					end
					if item.captainGarment then
						print("[CaptainWear][Server] LOAD_OK", game.PlaceVersion, item.key, item.id, model.Name)
					end
					if item.kind == "People" and item.name == OfficialAdvancedRig.blockModelName then
						-- 기존 등록 블록형 원본만 사용한다. 일반 FBX 모델을 완성된 R15+로 오인하지 않는다.
						-- The registered source and the player's installed StarterCharacter have separate lifecycles.
						-- An existing StarterCharacter must stay intact, but must not disqualify the verified NPC source.
						local validOk, complete = pcall(OfficialAdvancedRig.isComplete, model)
						if validOk and complete then model:SetAttribute("MareOfficialRigJoints", 52) end
						local blockOk, status = pcall(OfficialAdvancedRig.installStarter, model, game:GetService("StarterPlayer"), CFrame.identity)
						ReplicatedStorage:SetAttribute("MareBlockRigState", if blockOk then status else "VALIDATION_ERROR")
						if not blockOk or status ~= "READY_52" then warn("[MareEssentia] 블록형 R15+ 신체 미적용", status) end
					end
					if item.kind == "People" and string.sub(item.name, 1, 7) == "outfit_" then r15GarmentLoaded += 1 end
					if item.kind == "People" and string.sub(item.name, 1, 4) == "acc_" then r15AccessoryLoaded += 1 end
					if item.kind == "People" and string.sub(item.name, 1, 4) == "cc0_" then externalLoaded += 1 end
					if model ~= container then container:Destroy() end
					loaded += 1
				else
					container:Destroy()
					failed += 1
					if #failedKeys < 24 then table.insert(failedKeys, item.key .. ":INVALID_MODEL") end
					if malaccaAudit then
						ReplicatedStorage:SetAttribute("MareAiMalaccaState", "INVALID_MODEL")
						ReplicatedStorage:SetAttribute("MareAiMalaccaDetail", "model or Town shelf missing")
					end
					warn("[MareEssentia] 자산 모델 형식 오류", item.key, item.id)
				end
			else
				failed += 1
				if #failedKeys < 24 then table.insert(failedKeys, item.key .. ":LOAD_FAILED") end
				if malaccaAudit then
					ReplicatedStorage:SetAttribute("MareAiMalaccaState", "LOAD_FAILED")
					ReplicatedStorage:SetAttribute("MareAiMalaccaDetail", tostring(container):sub(1, 300))
				end
				if item.captainGarment then
					warn("[CaptainWear][Server] LOAD_FAILED", game.PlaceVersion, item.key, item.id, tostring(container))
				else
					warn("[MareEssentia] 모델 불러오기 실패", item.key, item.id, container)
				end
			end
			pending -= 1
			if item.startup then priorityPending -= 1 end
			-- [진단] 전체 로딩이 느린지 멈췄는지 Studio 검사에서 볼 수 있게 진행 수를 남긴다(25개마다·마지막).
			if pending % 25 == 0 or pending < 5 then
				ReplicatedStorage:SetAttribute("MareAssetsProgress", string.format("%d/%d fail=%d pending=%d t=%.0f", loaded, #queue, failed, pending, os.clock() - loadStarted))
			end
			if item.kind == "People" and item.name == OfficialAdvancedRig.modelName
				and ReplicatedStorage:GetAttribute("MareOfficialRigState") == "PENDING" then
				ReplicatedStorage:SetAttribute("MareOfficialRigState", "LOAD_FAILED")
			end
			if item.kind == "People" and item.name == OfficialAdvancedRig.blockModelName
				and ReplicatedStorage:GetAttribute("MareBlockRigState") == "PENDING" then
				ReplicatedStorage:SetAttribute("MareBlockRigState", "LOAD_FAILED")
			end
			if item.kind == "People" and (string.sub(item.name, 1, 7) == "outfit_"
				or string.sub(item.name, 1, 4) == "acc_") then
				ReplicatedStorage:SetAttribute("MareR15GarmentsLoaded", r15GarmentLoaded)
				ReplicatedStorage:SetAttribute("MareR15AccessoriesLoaded", r15AccessoryLoaded)
			end
			if pending == 0 then
				ReplicatedStorage:SetAttribute("MareAssetsSettled", true)
				print(string.format("[MareEssentia] 모델 전체 로드 %d/%d개, 실패 %d개, 경과 %.2f초", loaded, #queue, failed, os.clock() - loadStarted))
				if portPriorityConnection then portPriorityConnection:Disconnect(); portPriorityConnection = nil end
				local wearablesReady = r15GarmentExpected > 0 and r15AccessoryExpected > 0
					and r15GarmentLoaded == r15GarmentExpected and r15AccessoryLoaded == r15AccessoryExpected
				ReplicatedStorage:SetAttribute("MareR15WearablesState",
					if wearablesReady then "READY" elseif r15GarmentLoaded + r15AccessoryLoaded > 0 then "PARTIAL" else "FAILED")
				ReplicatedStorage:SetAttribute("MareR15WearablesExpected", r15GarmentExpected + r15AccessoryExpected)
				ReplicatedStorage:SetAttribute("MareR15ExternalExpected", externalExpected)
				ReplicatedStorage:SetAttribute("MareR15ExternalLoaded", externalLoaded)
				ReplicatedStorage:SetAttribute("MareR15ExternalState",
					if externalExpected == 0 then "NOT_REGISTERED"
					elseif externalExpected < 25 then "PARTIAL_REGISTERED"
					elseif externalLoaded == externalExpected then "READY"
					elseif externalLoaded > 0 then "PARTIAL_LOAD" else "LOAD_FAILED")
				print(string.format("[MareEssentia] R15 의상 로딩 %d/%d 액세서리 %d/%d 외부CC0 %d/%d",
					r15GarmentLoaded, r15GarmentExpected, r15AccessoryLoaded, r15AccessoryExpected,
					externalLoaded, externalExpected))
			end
			if studioAudit and pending == 0 then
				-- [원본 복식 수입 상태] 재질·텍스처 맵이 실제로 살아 있는지 검증한다.
				-- 9종이 모두 로드돼도 색상이 흰색으로 유실됐다면 성공으로 보고하지 않는다.
				local importedPeople = library:FindFirstChild("People")
				for _, garment in { "outfit_vest", "outfit_coat", "outfit_guard", "outfit_apron",
					"outfit_sash", "outfit_belt", "outfit_cuff", "outfit_boot", "outfit_stole" } do
					if not importedPeople or not importedPeople:FindFirstChild(garment) then
						table.insert(outfitMissing, garment)
					end
				end
				ReplicatedStorage:SetAttribute("MareOutfitMaterialAudit", HttpService:JSONEncode({
					expected = 9, loaded = outfitModels, meshParts = outfitParts,
					whiteParts = outfitWhite, mappedParts = outfitMapped,
					colorMaps = outfitColorMaps, normalMaps = outfitNormalMaps,
					roughnessMaps = outfitRoughnessMaps, metalnessMaps = outfitMetalnessMaps,
					nativeMaterialParts = outfitMaterialized, missing = outfitMissing,
					unreadableMapReads = outfitMapUnreadable, perAsset = outfitMaterialDetails,
				}))
				ReplicatedStorage:SetAttribute("MareOutfitMaterialAuditState",
					if outfitModels == 9 and outfitParts >= 9 and outfitWhite == 0
						and outfitColorMaps >= 9 and outfitNormalMaps >= 9 and outfitRoughnessMaps >= 9
						and outfitMetalnessMaps >= 1 and outfitMapUnreadable == 0 and #outfitMissing == 0 then "PASS" else "FAIL")
				-- [스튜디오 독립 진단] 미복원 메시가 남았는지 확인할 수 있도록 집계만 기록한다.
				ReplicatedStorage:SetAttribute("MareShipV5ColorAudit", HttpService:JSONEncode({
					expected = shipColorExpected, models = shipColorModels,
					restoredParts = shipColorParts, unnamedParts = shipUnknownParts,
				}))
				ReplicatedStorage:SetAttribute("MareShipV5ColorAuditState",
					if shipColorExpected == 72 and shipColorModels == 72 and shipColorParts > 0 and shipUnknownParts == 0 then "PASS" else "FAIL")
				ReplicatedStorage:SetAttribute("MareModelGeometryAudit", HttpService:JSONEncode({
					checked = geometryChecked, invalid = geometryInvalid, affected = geometryIssues,
				}))
				ReplicatedStorage:SetAttribute("MareModelGeometryAuditState",
					if geometryInvalid == 0 and geometryChecked == #queue then "PASS" else "FAIL")
				-- [전체 재질 결과] 종류별로 나누어 Studio 속성 크기를 제한한다. 지도 없는 회색은 의심 후보일 뿐 원본 유실 확정이 아니다.
				for kind, details in materialGroups do
					local group = library:FindFirstChild(kind)
					if group then group:SetAttribute("MareMaterialAudit", HttpService:JSONEncode(details)) end
				end
				ReplicatedStorage:SetAttribute("MareModelAuditTotals", HttpService:JSONEncode({registered = #queue, loaded = loaded, failed = failed, errors = failedKeys,
					materialChecked = materialChecked, materialSuspectModels = materialSuspects, materialUnreadableMaps = materialUnreadable,
					materialEvidence = "IMPORTED_MODEL_ONLY_SOURCE_COMPARISON_REQUIRED"}))
				ReplicatedStorage:SetAttribute("MareModelAuditState", if failed == 0 and loaded == #queue then "PASS" else "FAIL")
			end
		end
	end)
end

local deadline = loadStarted + 30
while priorityPending > 0 and os.clock() < deadline do
	task.wait(0.25)
end
if priorityPending > 0 then
	warn("[MareEssentia] 우선 모델 불러오기 제한시간 도달", priorityPending)
end
print(string.format("[MareEssentia] 모델 초기 로드 %d개, 실패 %d개, 대기 %d개, 필수 요청 종료 %d/%d, 경과 %.2f초", loaded, failed, pending, startupTotal - priorityPending, startupTotal, os.clock() - loadStarted))
ReplicatedStorage:SetAttribute("MareAssetsReady", true)

