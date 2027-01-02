--!nonstrict
-- 서버 진입점: GameAction(RemoteFunction) 하나로 모든 요청을 받는다.
-- 판정(가격, 전투, 보상, 저장)은 전부 서버가 하고, 클라이언트는 요청과 표시만 한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")

-- [초기화 진단] 서버가 어느 기존 초기화 단계에서 대기하는지 확인한다.
ReplicatedStorage:SetAttribute("MareCoreStartStage", "require-shared")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServicesFolder = script.Parent:WaitForChild("Services")

ReplicatedStorage:SetAttribute("MareCoreStartStage", "require-game-data")
local CropStudy = require(Shared:WaitForChild("PotatoCultivation"))
local D = {
	Ports = require(Shared:WaitForChild("Ports")),
	PortCultures = require(Shared:WaitForChild("PortCultures")),
	AssetIds = require(Shared:WaitForChild("AssetIds")),
	AnimalRegisteredProof = require(Shared:WaitForChild("AnimalRegisteredProof")),
	RareSeaObservation = require(Shared:WaitForChild("RareSeaObservation")),
	SeaLegendEncounter = require(Shared:WaitForChild("SeaLegendEncounter")),
	PortEras = require(Shared:WaitForChild("PortEras")),
	SeaCards = require(Shared:WaitForChild("SeaCards")),
	SeaLifeCaptureCatalog = require(Shared:WaitForChild("SeaLifeCaptureCatalog")),
	SeaLifeCaptureRules = require(Shared:WaitForChild("SeaLifeCaptureRules")),
	-- No exact species has a verified capture-ready model + Universe grant yet.
	SeaLifeCaptureApprovals = table.freeze({}),
	Ships = require(Shared:WaitForChild("Ships")),
	CultureRegions = require(Shared:WaitForChild("CultureRegions")),
	Tech = require(Shared:WaitForChild("Tech")),
	Skills = require(Shared:WaitForChild("Skills")),
	Cards = require(Shared:WaitForChild("KnowledgeCards")),
	Sites = require(Shared:WaitForChild("Sites")),
	PotatoCultivation = CropStudy,
	MaizeCultivation = CropStudy.forGood("maize"),
	AppleOrchardStudy = CropStudy.forGood("apple"),
	FarmCultivationPrograms = require(Shared:WaitForChild("FarmCultivationPrograms")).operations,
	Weapons = require(Shared:WaitForChild("Weapons")),
	Scholars = require(Shared:WaitForChild("Scholars")),
	Quests = require(Shared:WaitForChild("Quests")),
	LifeLog = require(Shared:WaitForChild("LifeLog")),
	RecipeLab = require(Shared:WaitForChild("RecipeLab")),
	AnimalCompanions = require(Shared:WaitForChild("AnimalCompanions")),
	LifeMastery = require(Shared:WaitForChild("LifeMastery")),
	LifeDetail = require(Shared:WaitForChild("LifeDetail")),
	OpeningDrama = require(Shared:WaitForChild("OpeningDrama")),
	LifeHunt = require(Shared:WaitForChild("LifeHunt")),
	LifeFish = require(Shared:WaitForChild("LifeFish")),
	StockholmIronEpisode = require(Shared:WaitForChild("StockholmIronEpisode")),
	TradeMath = require(Shared:WaitForChild("TradeMath")),
	Careers = require(Shared:WaitForChild("Careers")),
	Voyage = require(Shared:WaitForChild("Voyage")),
	Combat = require(Shared:WaitForChild("Combat")),
	ActionCombat = require(Shared:WaitForChild("ActionCombat")),
	BoardingCards = require(Shared:WaitForChild("BoardingCards")),
	CardBook = require(Shared:WaitForChild("CardBook")),
	Bosses = require(Shared:WaitForChild("Bosses")),
	Specialties = require(Shared:WaitForChild("Specialties")),
	CompanionTalk = require(Shared:WaitForChild("CompanionTalk")),
	Narrative = require(Shared:WaitForChild("Narrative")),
	Gear = require(Shared:WaitForChild("Gear")),
	MareWardrobe = require(Shared:WaitForChild("MareWardrobe")),
	OfficialAdvancedRig = require(Shared:WaitForChild("OfficialAdvancedRig")),
	Bounties = require(Shared:WaitForChild("Bounties")),
	Fields = require(Shared:WaitForChild("Fields")),
	Collection = require(Shared:WaitForChild("Collection")),
	CardArt = require(Shared:WaitForChild("CardArt")),
	Facilities = require(Shared:WaitForChild("Facilities")),
	Story = require(Shared:WaitForChild("Story")),
	Harbor = require(Shared:WaitForChild("Harbor")),
	SeaRoutes = require(Shared:WaitForChild("SeaRoutes")),
	Regions = require(Shared:WaitForChild("Regions")),
	KnowledgeTree = require(Shared:WaitForChild("KnowledgeTree")),
	HistoryEvents = require(Shared:WaitForChild("HistoryEvents")),
	WorldChronicle = require(Shared:WaitForChild("WorldChronicle")),
	EconomyBuildings = require(Shared:WaitForChild("EconomyBuildings")),
	DisciplineFacilities = require(Shared:WaitForChild("DisciplineFacilities")),
	CultureRegions = require(Shared:WaitForChild("CultureRegions")),
	ProductionChains = require(Shared:WaitForChild("ProductionChains")),
	Stocks = require(Shared:WaitForChild("Stocks")),
	People = require(Shared:WaitForChild("People")),
	PeopleTalk = require(Shared:WaitForChild("PeopleTalk")),
	PortOrder = require(Shared:WaitForChild("PortOrder")),
	RoomClock = require(Shared:WaitForChild("RoomClock")),
	WonderScenes = require(Shared:WaitForChild("WonderScenes")),
	WorldEvents = require(Shared:WaitForChild("WorldEvents")),
	PortBuildings = require(Shared:WaitForChild("PortBuildings")),
	TradeFun = require(Shared:WaitForChild("TradeFun")),
	Economy = require(Shared:WaitForChild("Economy")),
	FirstTechnologyResearch = require(Shared:WaitForChild("FirstTechnologyResearch")),
	FirstSupplyTransfer = require(Shared:WaitForChild("FirstSupplyTransfer")),
	PlayerSnapshotGuard = require(ServicesFolder:WaitForChild("PlayerSnapshotGuard")),
}

ReplicatedStorage:SetAttribute("MareCoreStartStage", "require-services")
local Registry = require(ServicesFolder:WaitForChild("Registry"))(D)
local S = Registry.S
local QUEST_WATCH = { Explore = true, Hunt = true, ChallengeBoss = true, Research = true, StartResearch = true, Buy = true, ReportKnowledge = true, HistoryChoose = true, StockBuy = true, BuildStage = true, StockSell = true, Present = true, Expo = true, JointPresent = true, BuildLandmark = true, Launch = true, PeopleTalk = true, PeopleClaim = true, OrderPatrol = true }
local handlers = Registry.handlers

-- [중요] DataStore 이름은 게임 이름이 바뀌어도, 유니버스가 바뀌어도 임의로 바꾸지 않는다. 바꾸면 플레이어 저장이 빈 저장소로 읽혀 전부 초기화된다.
-- 2026-11-08 새 유니버스(10792746752)에서 이 이름으로 저장이 시작됐다. 이름을 바꾸려면 기존 저장 이전(마이그레이션)을 먼저 구현한다.
local STORE_NAME = "MareEssentia_v2"
local RATE_LIMIT = 0.1
local AUTOSAVE_INTERVAL = 15 -- DataStore 쓰기 제한(키당 6초에 1회)을 넘지 않도록 변경된 세션만 이 주기로 저장
local MARKET_INTERVAL = 5
local START_YEARS = { [1517] = true, [1600] = true, [1625] = true, [1650] = true, [1700] = true, [1750] = true }

local random = Random.new()
local market = S.MarketClass.new()
local ctx = {
	localRecipeResearchEvidence = require(ServicesFolder:WaitForChild("WorkshopResearchProof")).read,
	mineralRoundId = function() return HttpService:GenerateGUID(false) end,
	mineralIndex = (function()
		local mineralRandom = Random.new() -- Tile patterns never advance the existing world RNG.
		return function(count) return mineralRandom:NextInteger(1, count) end
	end)(),
	mineralSiteReady = function(name, id)
		if D.AssetIds["Terrain/" .. name] ~= id then return false end
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		local terrain = library and library:FindFirstChild("Terrain")
		local model = terrain and terrain:FindFirstChild(name)
		local mesh = model and model:IsA("Model") and model:FindFirstChildWhichIsA("MeshPart", true)
		return not not (mesh and mesh.MeshId ~= "")
	end,
	-- 흥정 시간: 실제 서버 시계는 서버 진입점에서 주입해 서비스의 CLI 검사를 유지한다.
	now = function() return workspace:GetServerTimeNow() end,
	-- Daily practice tokens originate here; clients only receive the one issued to their own session.
	practiceMatchId = function() return HttpService:GenerateGUID(false) end,
	seaLifeCapture = {
		now = os.clock,
		nonce = function() return HttpService:GenerateGUID(false) end,
		seed = function() return random:NextInteger(0, 2147483647) end,
		modelReady = function(key, id)
			if D.AssetIds[key] ~= id then return false end
			local name = key:match("^Animals/([%w_%-]+)$")
			local receipt = D.AnimalRegisteredProof[key]
			local approval
			for cardId in D.SeaLifeCaptureApprovals do
				local candidate = S.SeaLifeCaptureReceipts.approved(D, cardId)
				if candidate and candidate.modelAssetKey == key and candidate.assetId == id then
					if approval then return false end -- ambiguous assignment
					approval = candidate
				end
			end
			if not receipt or not approval or receipt.assetId ~= id or receipt.usePermissionGranted ~= true
				or receipt.sourceSha256 ~= approval.sourceSha256 then return false end
			local library = ReplicatedStorage:FindFirstChild("MareAssets")
			local animals = library and library:FindFirstChild("Animals")
			local model = name and animals and animals:FindFirstChild(name)
			local mesh = model and model:IsA("Model") and model:FindFirstChildWhichIsA("MeshPart", true)
			return not not (mesh and mesh.MeshId ~= "" and model:FindFirstChildWhichIsA("Bone", true)
				and model:GetAttribute("RobloxAiReplacement") ~= true
				and model:GetAttribute("MareNativeSourceAssetKey") == key
				and model:GetAttribute("MareNativeSourceAssetId") == id)
		end,
		resolveEncounter = S.Sailing.resolveCaptureEncounter,
		-- No bird/equipment approval yet. commitCatch is installed below on the same snapshot owner.
	},
	fishSchoolId = function() return HttpService:GenerateGUID(false) end,
	fisheryTrackId = function() return HttpService:GenerateGUID(false) end,
	fisherySchoolReady = function()
		if not D.AssetIds["Cargo/fish-large"] or not D.AssetIds["Animals/discovery_whale"] then return false end
		local models = ReplicatedStorage:FindFirstChild("MareAssets")
		local cargo, animals = models and models:FindFirstChild("Cargo"), models and models:FindFirstChild("Animals")
		local fish, whale = cargo and cargo:FindFirstChild("fish-large"), animals and animals:FindFirstChild("discovery_whale")
		return fish ~= nil and fish:IsA("Model") and fish:FindFirstChildWhichIsA("MeshPart", true) ~= nil
			and whale ~= nil and whale:IsA("Model") and whale:FindFirstChildWhichIsA("MeshPart", true) ~= nil
	end,
	-- A random Kraken must not become the generic ship when the exact source is absent.
	-- The explicit legacy journal challenge and the real wildlife lane are separate.
	krakenModelReady = function()
		local assetId = D.AssetIds["Monsters/kraken"]
		if type(assetId) ~= "number" or assetId <= 0 then return false end
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		local monsters = library and library:FindFirstChild("Monsters")
		local model = monsters and monsters:FindFirstChild("kraken")
		local mesh = model and model:IsA("Model") and model:FindFirstChildWhichIsA("MeshPart", true)
		return not not (mesh and mesh.MeshId ~= "" and model:FindFirstChildWhichIsA("Bone", true))
	end,
	-- Held native legend: exact source receipt and clip binding, no AI model fallback.
	umibozuModelReady = function()
		local rule = D.SeaLegendEncounter
		if not rule.approved(D.AssetIds) then return false end
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		return rule.bind(rule.source(library), D.AssetIds, require(Shared:WaitForChild("AnimalAnimator"))) ~= nil
	end,
	rareSeaId = function() return HttpService:GenerateGUID(false) end,
	rareSeaModelReady = function(key, assetId)
		if not D.AssetIds[key] or D.AssetIds[key] ~= assetId then return false end
		local name = key:match("^Animals/([%w_]+)$")
		local receipt = D.AnimalRegisteredProof[key]
		local approval = name and D.RareSeaObservation.approvals[name]
		if not receipt or not approval or receipt.assetId ~= assetId or receipt.usePermissionGranted ~= true
			or receipt.sourceSha256 ~= approval.sourceSha256 then return false end
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		local animals = library and library:FindFirstChild("Animals")
		local model = name and animals and animals:FindFirstChild(name)
		return model ~= nil and model:IsA("Model")
			and model:FindFirstChildWhichIsA("MeshPart", true) ~= nil
			and model:FindFirstChildWhichIsA("Bone", true) ~= nil
	end,
	marketPermitId = function() return HttpService:GenerateGUID(false) end,
	rng = function()
		return random:NextNumber()
	end,
	market = market,
}

ReplicatedStorage:SetAttribute("MareCoreStartStage", "require-social")
local Social = require(script.Parent:WaitForChild("Social"))(D, S)

-- 플레이어별 세션. state가 nil이면 새 게임 선택 전이다.
local sessions = {}

-- [선장 초상화 연동 복식] 기존 캡틴 초상 ID로 R15에 시대·지역별 외투를 입힌다. 관절·물리·저장은 유지한다.
-- Match only the nation-specific complete garment from the existing asset shelf.
local CAPTAIN_WEARABLE_NATIONS = {
	england = true, netherlands = true, france = true, denmark = true, sweden = true, venice = true,
	spain = true, portugal = true, ottoman = true, swahili = true, malabar = true, japan = true,
	china = true, korea = true, new_spain = true,
}
local CAPTAIN_SEPARATE_SLOTS = {
	{ suffix = "hair", name = "CaptainHair", attachments = { HairAttachment = true } },
	{ suffix = "beard", name = "CaptainBeard" },
	{ suffix = "hat", name = "CaptainHat", attachments = { HatAttachment = true, HairAttachment = true } },
	{ suffix = "accessory", name = "CaptainAccessory", attachments = { NeckAttachment = true, BodyFrontAttachment = true, WaistFrontAttachment = true, WaistCenterAttachment = true, LeftCollarAttachment = true, RightCollarAttachment = true } },
	{ suffix = "shoe_left", name = "CaptainLeftShoe", attachments = { LeftFootAttachment = true }, shoe = true },
	{ suffix = "shoe_right", name = "CaptainRightShoe", attachments = { RightFootAttachment = true }, shoe = true },
}
local function findCaptainWearable(key)
	local registered = D.AssetIds["People/" .. key]
	local library = ReplicatedStorage:FindFirstChild("MareAssets")
	local people = library and library:FindFirstChild("People")
	local source = registered and people and people:FindFirstChild(key)
	local wearable = source and (if source:IsA("Accessory") then source else source:FindFirstChildWhichIsA("Accessory", true))
	local handle = wearable and wearable:FindFirstChild("Handle")
	if not handle or not handle:IsA("MeshPart") or handle.MeshId == "" or handle.Transparency >= 0.95 then return nil end
	return wearable, handle, registered
end

-- The original accessory set contains distinct rigid waist pouches and chest charms.
local CAPTAIN_CHEST_CHARMS = { china = true, japan = true, malabar = true, ottoman = true, swahili = true }
-- These two exact replacements are five-piece waist scabbards, not the older trade charms.
-- Keep legacy chest targets and all unrelated visual accessories unchanged.
local WAIST_ACCESSORY_RULES = {
 swahili={key="captain_source_captain_swahili_accessory_v2",id=76753019518149},
 ottoman={key="captain_source_captain_ottoman_accessory_v2",id=116009855580849},
}
local WAIST_ACCESSORY_MESHES = {
 ["Curved scabbard"]=true, ["Hilt"]=true, ["Hilt cap"]=true,
 ["Scabbard ring"]=true, ["Scabbard ring.001"]=true,
}
local function waistAccessoryMeshes(model)
 if not model or not model:IsA("Model") or model:GetAttribute("RobloxAiReplacement")==true then return nil end
 local meshes={}
 for _,part in model:GetDescendants() do
  if part:IsA("BasePart") and part.Transparency<0.95 then
   if not part:IsA("MeshPart") or not WAIST_ACCESSORY_MESHES[part.Name] or meshes[part.Name]
    or part.MeshId=="" then return nil end
   meshes[part.Name]=part
  elseif part:IsA("Bone") or part:IsA("Accessory") or part:IsA("WrapLayer") then return nil end
 end
 for name in WAIST_ACCESSORY_MESHES do if not meshes[name] then return nil end end
 return meshes
end
local function waistAccessorySourceMeshes(rule)
 if not rule or D.AssetIds["People/"..rule.key]~=rule.id then return nil end
 local library=ReplicatedStorage:FindFirstChild("MareAssets")
 local people=library and library:FindFirstChild("People")
 return waistAccessoryMeshes(people and people:FindFirstChild(rule.key))
end
local function waistAccessoryMounted(character,item,original,rule)
 local waist=character:FindFirstChild("LowerTorso")
 if not rule or not original or not waist or not waist:IsA("BasePart") or not item or item.Parent~=character
  or item:GetAttribute("CaptainSourceKey")~=rule.key
  or item:GetAttribute("RegisteredAssetId")~=rule.id then return false end
 local meshes=waistAccessoryMeshes(item)
 if not meshes then return false end
 for name,part in meshes do
  local src=original[name]
  if not src or part.MeshId~=src.MeshId or part.TextureID~=src.TextureID or part.Anchored then return false end
  local weld=part:FindFirstChildOfClass("WeldConstraint")
  if not weld or not weld.Enabled or weld.Part0~=waist or weld.Part1~=part then return false end
 end
 return true
end

-- The raw garment pieces are welded to the body, not queryable by physics.
-- Find their visible front bounds on the same moving joint at the accessory seat.
local CaptainSpawnAppearance = require(ReplicatedStorage.Shared.CaptainSpawnAppearance)

-- Game-only alternative to layered clothing: put the original mesh sections on the live R15 body.
-- The native Accessory path still takes precedence. These models are never represented as Roblox wearables.
local fitCaptainSource do
	local neutralFit = require(ReplicatedStorage.Shared.CaptainNeutralGarmentFit)
	fitCaptainSource = function(character, key, name, bodyName, wardrobeSpec, garment)
		return neutralFit.source(D, ReplicatedStorage, CaptainSpawnAppearance, {CFrame=CFrame,Vector3=Vector3,Color3=Color3,Enum=Enum,Instance=Instance}, character, key, name, bodyName, wardrobeSpec, garment)
	end
end

-- [기본 헤어 2026-12-23 복장 오류: 선장실에서 머리를 고르지 않은 선장은 대머리 블록 머리로 보였다]
-- 고르지 않았으면 나라 문화권·성별에 맞는 기존 맞춤 헤어(선장실 목록, 실측 맞춤 있음)를 기본으로 씌운다. 모자는 그대로 둔다.
local DEFAULT_CAPTAIN_HAIR = {
	male = { japan = "hair_low_bun", china = "hair_low_bun", korea = "hair_low_bun",
		ottoman = "hair_buzzed", desert = "hair_buzzed", swahili = "hair_buzzed", malabar = "hair_buzzed", wafrica = "hair_buzzed", seasia = "hair_buzzed" },
	female = { korea = "hair_low_bun", -- 1517 조선 여성: 뒤로 낮게 쪽진 머리(땋아 올린 왕관형 아님)
		 china = "hair_buns", japan = "hair_low_bun",
		ottoman = "hair_side_braid", desert = "hair_side_braid", swahili = "hair_side_braid", malabar = "hair_side_braid", wafrica = "hair_side_braid", seasia = "hair_side_braid" },
}
-- [모자 높이 자동 보정 2026-12-23 Studio 착용 검사 run 51258581029: 15국 선장 모자가 눈까지 내려와 얼굴을 덮음]
-- 모자 자산마다 부착 기준점이 달라 높이가 제각각이다. 씌운 뒤 실제 모자 아래 끝을 재서
-- 눈썹 위(머리 중심 + 머리 높이의 15%)보다 낮으면 올리고, 머리 꼭대기보다 0.25 이상 뜨면 내린다. 머리 접합(Weld)의 머리 쪽 값만 옮긴다.
local CAPTAIN_WRAP_WORDS = { "turban", "kofia", "bonnet", "fez", "kerchief", "veil", "hood", "wrap", "coif", "scarf" }
local function captainIsWrap(hat)
	if not hat then return false end
	local key = string.lower(tostring(hat:GetAttribute("CaptainVisualSourceKey") or hat:GetAttribute("CaptainSlotKey") or ""))
	-- The national default wrapped headwear uses a generic key; detect its actual model too.
	if key:match("captain_source_captain_ottoman_hat") or key:match("captain_source_captain_malabar_hat")
		or key:match("captain_source_captain_swahili_hat") then return true end
	for _, word in CAPTAIN_WRAP_WORDS do if key:find(word,1,true) then return true end end
	for _, piece in hat:GetDescendants() do
		if piece:IsA("BasePart") and piece.Transparency < .95 then
			local name=piece.Name:lower()
			for _, word in CAPTAIN_WRAP_WORDS do if name:find(word,1,true) then return true end end
		end
	end
	return false
end
local function captainTopInHead(head, piece)
	local top=-math.huge
	local half=piece.Size/2
	for _,x in {-1,1} do for _,y in {-1,1} do for _,z in {-1,1} do
		top=math.max(top,head.CFrame:PointToObjectSpace(piece.CFrame*Vector3.new(x*half.X,y*half.Y,z*half.Z)).Y)
	end end end
	return top
end
local function captainHatAttached(hat,head)
	if not (hat and head and hat.Parent==head.Parent and hat:GetAttribute("MareCaptainSlot")==true) then return false end
	for _,j in hat:GetDescendants() do
		if j:IsA("Weld") or j:IsA("ManualWeld") or j:IsA("Motor6D") or j:IsA("WeldConstraint") then
			local other=if j.Part0==head then j.Part1 elseif j.Part1==head then j.Part0 else nil
			if other and other:IsDescendantOf(hat) and j.Enabled then return true end
		end
	end
	return false
end
-- Exactly the mounted CaptainHair slot; never hide a beard, a face or an unrelated rig piece.
-- Server Transparency is reversible for every viewer. A different writer's later value is preserved.
local function coverCaptainHairUnderWrap(character)
	local head=character:FindFirstChild("Head")
	local hair=character:FindFirstChild("CaptainHair")
	local hat=character:FindFirstChild("CaptainHat")
	if not (hair and hair:GetAttribute("MareCaptainSlot")==true and head and head:IsA("BasePart")) then return end
	local top=-math.huge
	if captainHatAttached(hat,head) and captainIsWrap(hat) then
		for _,piece in hat:GetDescendants() do
			if piece:IsA("MeshPart") and piece.MeshId~="" and piece.Transparency<.95 then
				top=math.max(top,captainTopInHead(head,piece))
			end
		end
	end
	for _,piece in hair:GetDescendants() do
		if piece:IsA("BasePart") then
			local prev=piece:GetAttribute("MareCaptainBeforeWrap")
			local over=top>-math.huge and captainTopInHead(head,piece)>top+.1
			if over and prev==nil and piece.Transparency<.95 then
				piece:SetAttribute("MareCaptainBeforeWrap",piece.Transparency);piece.Transparency=1
			elseif not over and type(prev)=="number" then
				if piece.Transparency==1 then piece.Transparency=prev end
				piece:SetAttribute("MareCaptainBeforeWrap",nil)
			end
		end
	end
end

local function fitCaptainHatHeight(character, hat)
	local head = character:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) or hat:GetAttribute("MareCaptainHatSeat")==true or captainIsWrap(hat) then return end
	local lo = math.huge
	for _, p in hat:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.95 then
			local cf, half = p.CFrame, p.Size / 2
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				lo = math.min(lo, head.CFrame:PointToObjectSpace(cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)).Y)
			end end end
		end
	end
	if lo == math.huge then return end
	-- 머리 기준 좌표(머리가 기울어도 머리 위쪽 축으로만 잰다, ChatGPT 검수 #20950)
	local brow = head.Size.Y * 0.15
	local top = head.Size.Y / 2
	local delta = if lo < brow then brow - lo elseif lo > top + 0.25 then (top - 0.05) - lo else 0
	if math.abs(delta) < 0.03 then return end
	delta = math.clamp(delta, -1.2, 1.2)
	local moved = false
	for _, j in hat:GetDescendants() do
		if j:IsA("Weld") or j:IsA("Motor6D") or j:IsA("ManualWeld") then
			-- 머리 쪽 값 앞에 곱해 머리 local Y 로만 옮긴다(부착점 회전축을 따라 옆으로 새지 않게)
			if j.Part1 == head then j.C1 = CFrame.new(0, delta, 0) * j.C1; moved = true
			elseif j.Part0 == head then j.C0 = CFrame.new(0, delta, 0) * j.C0; moved = true end
		end
	end
	if moved then hat:SetAttribute("CaptainHatLift", math.floor(delta * 100 + 0.5) / 100) end
end

-- Shoes are one transaction: a complete same-version pair, or neither.
-- Never hide the native feet; a failed/late source must not remove a working pair.
local function applyCaptainShoePair(character, human, nationId, garment)
	if not CAPTAIN_WEARABLE_NATIONS[nationId] then return false end
	local prefix = "captain_" .. nationId .. "_shoe_"
	local sides = {
		{ key=prefix .. "left", name="CaptainLeftShoe", body="LeftFoot", point="LeftFootAttachment", kind=Enum.AccessoryType.LeftShoe },
		{ key=prefix .. "right", name="CaptainRightShoe", body="RightFoot", point="RightFootAttachment", kind=Enum.AccessoryType.RightShoe },
	}
	local previous = {}
	for i, side in sides do
		local old = character:FindFirstChild(side.name)
		if old and old:GetAttribute("MareCaptainSlot") ~= true then return false end -- never replace an unrelated slot
		previous[i] = old
	end
	local lib = ReplicatedStorage:FindFirstChild("MareAssets")
	local shelf = lib and lib:FindFirstChild("People")
	local pending = false
	local function mounted(item, side, id)
		local foot = character:FindFirstChild(side.body)
		if not (item and item.Parent == character and foot and foot:IsA("BasePart")
			and item:GetAttribute("RegisteredAssetId") == id) then return false end
		if item:IsA("Accessory") then
			local handle = item:FindFirstChild("Handle")
			local weld = handle and handle:FindFirstChild("AccessoryWeld")
			return handle ~= nil and handle:IsA("MeshPart") and handle.MeshId ~= "" and handle.Transparency < .95
				and CaptainSpawnAppearance.isAttached(item, character) and weld.Enabled
				and ((weld.Part0 == handle and weld.Part1 == foot) or (weld.Part1 == handle and weld.Part0 == foot))
		end
		local visible = false
		for _, part in item:GetDescendants() do
			if part:IsA("MeshPart") and part.MeshId ~= "" and part.Transparency < .95 then
				visible = true
				local attached = false
				for _, weld in part:GetChildren() do
					if weld:IsA("WeldConstraint") and weld.Enabled
						and ((weld.Part0 == foot and weld.Part1 == part) or (weld.Part1 == foot and weld.Part0 == part)) then
						attached = true; break
					end
				end
				if not attached then return false end
			end
		end
		return visible
	end
	local function prepare(side, key, id, native)
		local copy
		local tempName = side.name .. "_PendingPair"
		if native then
			local template, handle = findCaptainWearable(key)
			local foot = character:FindFirstChild(side.body)
			local target = foot and foot:FindFirstChild(side.point)
			local sourcePoint = handle and handle:FindFirstChild(side.point)
			local layer = handle and handle:FindFirstChildOfClass("WrapLayer")
			if not (template and template.AccessoryType == side.kind and target and target:IsA("Attachment")
				and sourcePoint and sourcePoint:IsA("Attachment")) then return nil end
			if layer and not (layer.Enabled and layer.CageMeshId ~= "" and layer.ReferenceMeshId ~= ""
				and foot:FindFirstChildOfClass("WrapTarget")) then return nil end
			copy = template:Clone()
			copy.Name = tempName
			copy:SetAttribute("RegisteredAssetId", id)
			if not pcall(human.AddAccessory, human, copy) then copy:Destroy(); return nil end
		else
			local ok, result = pcall(fitCaptainSource, character, key, tempName, side.body, nil, garment)
			if not ok then
				local partial = character:FindFirstChild(tempName)
				if partial and partial:GetAttribute("RegisteredAssetId") == id then partial:Destroy() end
				return nil
			end
			copy = result
		end
		if not mounted(copy, side, id) then
			if copy then copy:Destroy() end
			return nil
		end
		return copy
	end
	for _, version in { "native", "_v2", "" } do
		local native = version == "native"
		local leftKey = if native then sides[1].key else "captain_source_" .. sides[1].key .. version
		local rightKey = if native then sides[2].key else "captain_source_" .. sides[2].key .. version
		local leftId, rightId = D.AssetIds["People/" .. leftKey], D.AssetIds["People/" .. rightKey]
		if type(leftId) ~= "number" or leftId <= 0 or type(rightId) ~= "number" or rightId <= 0 or leftId == rightId then continue end
		if previous[1] and previous[2]
			and previous[1]:GetAttribute("CaptainSlotKey") == sides[1].key
			and previous[2]:GetAttribute("CaptainSlotKey") == sides[2].key
			and mounted(previous[1], sides[1], leftId) and mounted(previous[2], sides[2], rightId) then
			return pending
		end
		if not (shelf and shelf:FindFirstChild(leftKey) and shelf:FindFirstChild(rightKey)) then
			pending = true; continue
		end
		local left = prepare(sides[1], leftKey, leftId, native)
		if not left then continue end
		local right = prepare(sides[2], rightKey, rightId, native)
		if not right or not mounted(left, sides[1], leftId) or not mounted(right, sides[2], rightId) then
			left:Destroy(); if right then right:Destroy() end
			continue
		end
		-- Both are attached to the correct foot before any old shoe is removed.
		for i, item in {left, right} do
			local side = sides[i]
			item:SetAttribute("MareCaptainSlot", true)
			item:SetAttribute("CaptainSlotKey", side.key)
			if not native then item:SetAttribute("CaptainVisualSourceKey", if i == 1 then leftKey else rightKey) end
		end
		for i, side in sides do
			if previous[i] then previous[i]:Destroy() end
			(if i == 1 then left else right).Name = side.name
		end
		return pending
	end
	-- No verified matched pair: remove only stale owned halves, never alter the rig or bare feet.
	for _, item in previous do if item then item:Destroy() end end
	return pending
end

local queueCaptainAppearanceLater -- 아래에서 정의(착용품 선반 미도착 시 재시도)
-- The actual low_bun one-piece source contains a face/portrait mesh (Studio 51522854347).
-- The exact source rejection is shared with residents; saved choices remain untouched.
local function resolveCaptainHairFallback(character, roomHair)
	if not roomHair or roomHair.key ~= "hair_low_bun" then return roomHair, false, false end
	local library = ReplicatedStorage:FindFirstChild("MareAssets")
	local people = library and library:FindFirstChild("People")
	local source, id = D.MareWardrobe.roomSource(people, D.AssetIds, roomHair.key)
	local old = character:FindFirstChild("CaptainHair")
	local bad = D.MareWardrobe.knownWrongLowBunImport(source, id)
		or (old and old:GetAttribute("MareCaptainSlot") == true
			and D.MareWardrobe.knownWrongLowBunImport(old, old:GetAttribute("RegisteredAssetId")))
	if not bad then return roomHair, false, false end
	-- Never use an unverified female head-shaped hair model as a replacement.
	-- For men the existing short hair was actually worn with the same block head.
	if character:GetAttribute("CaptainResolvedGender") ~= "male" then return nil, true, false end
	local fallback, fallbackId = D.MareWardrobe.roomSource(people, D.AssetIds, "hair_buzzed")
	if fallbackId ~= 86707391410311 then return nil, true, false end
	if not fallback then return nil, true, true end
	local count = 0
	for _, mesh in fallback:GetDescendants() do
		if mesh:IsA("MeshPart") and mesh.MeshId ~= "" and mesh.Transparency < .95 then
			local meshId = tostring(mesh.MeshId):match("^rbxassetid://(%d+)$") or tostring(mesh.MeshId):match("[?&]id=(%d+)")
			if meshId ~= "89823394556030" or mesh.TextureID ~= "" or mesh:FindFirstChildOfClass("SurfaceAppearance") then return nil, true, false end
			count += 1
		end
	end
	if count ~= 1 then return nil, true, false end
	return D.MareWardrobe.roomChoice("hair", "hair_buzzed"), true, false
end

local function applyCaptainSeparateSlots(character, human, nationId, suppressHat, garment, accessoryOnly, wardrobe, year)
	local slotMissing = false
	local roomHair = D.MareWardrobe.roomChoice("hair", wardrobe and wardrobe.roomHair)
	local defaultHair = false
	if not roomHair then
		local gender = character:GetAttribute("CaptainResolvedGender")
		local nation = D.Ports.Nations[nationId or ""]
		local culture = nation and D.PortCultures.REGION[nation.startPort]
		local pick = (gender == "male" or gender == "female") and ((DEFAULT_CAPTAIN_HAIR[gender][culture or ""])
			or (if gender == "male" then "hair_simpleparted" else "hair_low_bun")) or nil
		roomHair = pick and D.MareWardrobe.roomChoice("hair", pick)
		defaultHair = roomHair ~= nil
		-- [기본 머리 색] 고르지 않은 기본 머리는 원본(밝은 금빛)색 대신 문화권 자연 머리색으로 염색한다.
		if defaultHair and not (wardrobe and wardrobe.roomHairColor) then
			local dark = { korea = true, china = true, japan = true, ottoman = true, desert = true, swahili = true,
				malabar = true, wafrica = true, seasia = true, iberia = true, italy = true }
			wardrobe = table.clone(wardrobe or {})
			wardrobe.roomHairColor = if dark[culture or ""] then "dye_ebony" else "dye_umber"
		end
	end
	local blockedLowBun, fallbackPending
	roomHair, blockedLowBun, fallbackPending = resolveCaptainHairFallback(character, roomHair)
	-- Track the current requested room/default hair separately from a successfully mounted slot.
	-- A late People arrival can outlast the bounded retries, especially for unsaved default hair.
	if not accessoryOnly then
		character:SetAttribute("MareRequestedHairKey", if fallbackPending then "hair_buzzed" elseif roomHair then roomHair.key else nil)
	end
	if blockedLowBun then
		defaultHair = true -- a temporary fallback must not suppress the nation's existing hat
		if fallbackPending and not accessoryOnly then slotMissing = true end
		if roomHair and not (wardrobe and wardrobe.roomHairColor) then
			wardrobe = table.clone(wardrobe or {})
			wardrobe.roomHairColor = "dye_ebony"
		end
	end
	local roomBeard = D.MareWardrobe.roomChoice("beard", wardrobe and wardrobe.roomBeard)
	-- [2026-12-24 오너 실기기: 여자 주인공에 콧수염] 여성 선장은 저장된 수염이 있어도 붙이지 않는다(기존 부착물은 아래에서 제거).
	if character:GetAttribute("CaptainResolvedGender") == "female" then roomBeard = nil end
	local roomAccessory = D.MareWardrobe.roomChoice("sharedAccessory", wardrobe and wardrobe.roomAccessory)
	local koreanGender = if nationId == "korea" then character:GetAttribute("CaptainResolvedGender") else nil
	-- [명] 기본 모자(베이지 둥근 모자)는 1517 명 복식과 맞지 않는다 → 기본 헤어(상투·쪽)가 장착되면 모자를 쓰지 않는다.
	local mingGender = if nationId == "china" then character:GetAttribute("CaptainResolvedGender") else nil
	local explicitHat = roomAccessory and roomAccessory.slot == "hat"
	-- These twelve national defaults have distinct registered male and female v2 originals.
	-- A female source that is pending or will not fit must not select an unverified male/generic fallback.
	local femaleHatPair = if not explicitHat and character:GetAttribute("CaptainResolvedGender") == "female"
		and (roomAccessory or not wardrobe or not wardrobe.roomAccessory or wardrobe.roomAccessory == "") then ({
		england = { 87532293820392, 87534761562096 },
		netherlands = { 122184117624519, 78157635044723 },
		france = { 96833784555142, 110800935041953 },
		portugal = { 85956576682362, 98652499792900 },
		spain = { 104527853724306, 77594057604397 },
		venice = { 71296845024151, 132993602395221 },
		sweden = { 84446960629885, 127140167284078 },
		denmark = { 98416776629204, 100684807783306 },
		ottoman = { 92302894934339, 120766763715264 },
		swahili = { 77406765638502, 128092536629953 },
		malabar = { 140087320237304, 132603647728230 },
		new_spain = { 125995071205590, 140209085463408 },
	})[nationId] else nil
	local defaultKoreanHat = if koreanGender == "male" and not explicitHat
		and D.AssetIds["People/acc_korea_gat"] == 124934367570685 then D.MareWardrobe.roomChoice("sharedAccessory", "acc_korea_gat") else nil
	-- Exact default male morion is a later European helmet, not a 1517 indigenous captain's headwear.
	-- Its registered GLB has named Morion brim/bowl/comb and rivets. Do not substitute an unverified legacy hat.
	local earlyNewSpainMorion = nationId == "new_spain" and year == 1517
		and character:GetAttribute("CaptainResolvedGender") == "male" and not explicitHat
		and D.AssetIds["People/captain_source_captain_new_spain_hat_v2"] == 140209085463408
	local sharedHairMounted = false
	for _, slot in CAPTAIN_SEPARATE_SLOTS do
		if slot.shoe then continue end -- paired path below
		if accessoryOnly and slot.suffix ~= "accessory" then continue end
		local old = character:FindFirstChild(slot.name)
		if old and old:GetAttribute("MareCaptainSlot") ~= true then continue end
		if earlyNewSpainMorion and slot.suffix == "hat" then
			-- Clear only this exact owned default; do not touch a saved/custom or otherwise mounted hat.
			if old and old:GetAttribute("CaptainSlotKey") == "captain_new_spain_hat"
				and old:GetAttribute("CaptainVisualSourceKey") == "captain_source_captain_new_spain_hat_v2"
				and old:GetAttribute("RegisteredAssetId") == 140209085463408 then old:Destroy() end
			continue
		end
		if (suppressHat or sharedHairMounted) and slot.suffix == "hat" then
			if old then old:Destroy() end
			continue
		end
		local isHair = slot.suffix == "hair"
		if isHair and old and D.MareWardrobe.knownWrongLowBunImport(old, old:GetAttribute("RegisteredAssetId")) then
			-- A proven wrong whole face mesh must not be retained when new hair is unavailable.
			old:Destroy()
			old = nil
		end
		-- Reuse the original resident model; don't remove the old piece before the new welds are verified.
		local room = if isHair then roomHair elseif slot.suffix == "beard" then roomBeard
			elseif roomAccessory and roomAccessory.slot == slot.suffix then roomAccessory
			elseif slot.suffix == "hat" then defaultKoreanHat else nil
		if slot.suffix == "beard" and not room then
			if old then old:Destroy() end
			continue
		end
		if room and character:GetAttribute("MareOfficialRigJoints") == 52 then
			local fitted
			local runtime = D.MareWardrobe.dyeRuntime({ make = Instance.new, frame = CFrame.new, angles = CFrame.Angles, color = Color3.fromRGB,
				fabric = Enum.Material.Fabric, smoothPlastic = Enum.Material.SmoothPlastic }, wardrobe)
			-- Only an automatic Joseon hairstyle gets a dark natural default. Explicit saved dyes always win.
			if isHair and defaultHair and (koreanGender or mingGender) and not runtime.dye then
				local ebony = D.MareWardrobe.roomChoice("hairColor", "dye_ebony")
				if ebony then runtime.dye, runtime.dyeKey = ebony.rgb, ebony.key end
			end
			if D.MareWardrobe.roomModelMounted(old, character, D.AssetIds, room, runtime.dyeKey) then fitted = old
			else
				local library = ReplicatedStorage:FindFirstChild("MareAssets")
				local people = library and library:FindFirstChild("People")
				local copy = D.MareWardrobe.fitRoomModel(character, people, D.AssetIds, room, slot.name, runtime)
				if copy then
					copy.Parent = character
					if D.MareWardrobe.roomModelMounted(copy, character, D.AssetIds, room, runtime.dyeKey) then fitted = copy else copy:Destroy() end
				end
			end
			if fitted then
				if old and old ~= fitted then old:Destroy() end
				if isHair then
					-- 직접 고른 헤어만 모자를 대신한다. 기본 헤어는 나라 모자와 함께 쓴다.
					sharedHairMounted = not blockedLowBun and (not defaultHair or ((koreanGender == "female" or mingGender ~= nil) and not explicitHat))
					character:SetAttribute("MareSharedHairKey", room.key)
				end
				continue
			end
		end
		if room and character:GetAttribute("MareOfficialRigJoints") == 52 then
			local lib = ReplicatedStorage:FindFirstChild("MareAssets")
			local shelf = lib and lib:FindFirstChild("People")
			if not (shelf and shelf:FindFirstChild(room.key)) then slotMissing = true end
		end
		if slot.suffix == "beard" then continue end -- preserve the previous beard if the replacement is unavailable
		if isHair and blockedLowBun then
			-- Keep any previously safe mounted style; otherwise leave the basic head/hat visible.
			-- Do not allow the generic regional fallback to reintroduce an unverified face mesh.
			character:SetAttribute("MareSharedHairKey", old and old:GetAttribute("CaptainSlotKey") or nil)
			continue
		end
		local key = if isHair then character:GetAttribute("MareSharedHairKey") else "captain_" .. (nationId or "none") .. "_" .. slot.suffix
		if not key then
			-- Keep a previously mounted hairstyle while the requested room source is still arriving.
			if isHair and old and not roomHair then old:Destroy() end
			continue
		end
		if slot.suffix == "accessory" and character:GetAttribute("MareHiddenBundledAccessory") == key then
			if old and (old:GetAttribute("CaptainSlotKey") == key or old:GetAttribute("MareCaptainRoomModel") == true) then old:Destroy() end
			continue
		end
		local femaleDefaultHat = slot.suffix == "hat" and femaleHatPair
			and D.AssetIds["People/captain_source_" .. key .. "_f_v2"] == femaleHatPair[1]
			and D.AssetIds["People/captain_source_" .. key .. "_v2"] == femaleHatPair[2]
		local template, handle, registered
		if CAPTAIN_WEARABLE_NATIONS[nationId] and not femaleDefaultHat then
			template, handle, registered = findCaptainWearable(key)
		end
		-- 호환되는 본체 부착점이나 네이티브 신발만 기존 Accessory 경로로 장착한다.
		local valid = false
		if template and handle then
			for _, child in handle:GetChildren() do
				if child:IsA("Attachment") and slot.attachments[child.Name] then
					for _, body in character:GetChildren() do
						if body:IsA("BasePart") and body:FindFirstChild(child.Name)
							and body:FindFirstChild(child.Name):IsA("Attachment") then
							valid = true
							break
						end
					end
				end
				if valid then break end
			end
		end
		-- 공유 헤어는 실제 HairAttachment가 있는 원본만 착용한다. 모자 피팅으로 머리를 대체하지 않는다.
		local baseVisualKey = if isHair then nil else "captain_source_" .. key
		local visualCandidates = {}
		local jobVisualKey
		local function addVisualCandidate(candidate)
			local id = candidate and D.AssetIds["People/" .. candidate]
			if type(id) == "number" and id > 0 then table.insert(visualCandidates,candidate); return true end
			return false
		end
		if baseVisualKey then
			if slot.suffix == "accessory" then
				local origin = character:GetAttribute("CaptainOrigin")
				if type(origin) == "string" and D.Specialties.OriginById[origin] then
					local jobKey = "captain_source_captain_job_" .. origin
					if origin == "clergy" then
						local nationRow = D.Ports.Nations[nationId or ""]
						local culture = nationRow and D.PortCultures.REGION[nationRow.startPort]
						-- 1517 New Spain indigenous communities: do not assign an anachronistic Christian rosary.
						-- These are plausible default clergy tools, not claims of one religion for all residents.
						local faith = if nationId == "new_spain" then nil
							elseif culture == "ottoman" or culture == "desert" or culture == "swahili" then "islam"
							elseif culture == "malabar" then "hindu"
							elseif culture == "korea" or culture == "china" or culture == "japan" or culture == "seasia" then "buddhist"
							elseif nationId == "england" or nationId == "netherlands" or nationId == "france" or nationId == "portugal" or nationId == "spain" or nationId == "venice" or nationId == "sweden" or nationId == "denmark" then "christian"
							else nil
						jobKey = if faith then jobKey .. "_" .. faith else nil
					end
					if addVisualCandidate(jobKey) then jobVisualKey = jobKey end
				end
			end
			if slot.suffix == "hat" and character:GetAttribute("CaptainResolvedGender") == "female" then
				addVisualCandidate(baseVisualKey .. "_f_v2")
			end
			if not femaleDefaultHat then
				addVisualCandidate(baseVisualKey .. "_v2")
				addVisualCandidate(baseVisualKey)
			end
		end
		local visualKey = visualCandidates[1]
		local visualId = visualKey and D.AssetIds["People/" .. visualKey]
		local activeId = if jobVisualKey then visualId elseif valid then registered else visualId
		local waistRule = if slot.suffix=="accessory"
			and not (roomAccessory and roomAccessory.slot=="accessory")
			and (roomAccessory or not wardrobe or not wardrobe.roomAccessory or wardrobe.roomAccessory=="")
			then WAIST_ACCESSORY_RULES[nationId] else nil
		local waistOriginal = waistRule and waistAccessorySourceMeshes(waistRule)
		local function retainAtCurrentTarget(item, id)
			if not waistOriginal or id~=waistRule.id or item:GetAttribute("MareCaptainRoomModel")==true
				or item:GetAttribute("CaptainVisualSourceKey")~=waistRule.key
				or item:GetAttribute("CaptainSourceKey")~=waistRule.key then return true end
			return waistAccessoryMounted(character,item,waistOriginal,waistRule)
		end
		local fitGarmentId = if slot.suffix == "accessory" then (garment and garment:IsA("Model")
			and garment:GetAttribute("RegisteredAssetId") or 0) else nil
		if old and old:GetAttribute("CaptainSlotKey") == key and old:GetAttribute("RegisteredAssetId") == activeId
			and (not old:IsA("Accessory") or CaptainSpawnAppearance.isAttached(old,character))
			and ((valid and not jobVisualKey) or old:GetAttribute("CaptainAccessoryOverGarment") == fitGarmentId)
			and retainAtCurrentTarget(old,activeId) then continue end
		local fitted
		-- Explicit room accessory was handled above. For default accessories prefer a valid job tool,
		-- then the nation's native/registered fallback, never remove a mounted item before fit works.
		if jobVisualKey then
			fitted = fitCaptainSource(character, jobVisualKey, slot.name, "LowerTorso", nil, garment)
			if fitted and fitGarmentId ~= nil then fitted:SetAttribute("CaptainAccessoryOverGarment", fitGarmentId) end
		end
		if not fitted and valid then
			if old and old:GetAttribute("CaptainSlotKey") == key and old:GetAttribute("RegisteredAssetId") == registered
				and (not old:IsA("Accessory") or CaptainSpawnAppearance.isAttached(old,character)) then continue end
			local copy = template:Clone()
			copy.Name = slot.name
			copy:SetAttribute("RegisteredAssetId", registered)
			local added = pcall(human.AddAccessory, human, copy)
			if added and CaptainSpawnAppearance.isAttached(copy,character) then fitted = copy else copy:Destroy() end
		end
		-- 등록된 네이티브 소품이 아직 준비되지 않았으면 같은 국가의 승인 실물만 사용한다.
		if not fitted and not isHair then
			if old and old:GetAttribute("CaptainSlotKey") == key and old:GetAttribute("RegisteredAssetId") == visualId
				and (not old:IsA("Accessory") or CaptainSpawnAppearance.isAttached(old,character))
				and old:GetAttribute("CaptainAccessoryOverGarment") == fitGarmentId
				and retainAtCurrentTarget(old,visualId) then continue end
			local target = if slot.suffix == "hat" then "Head"
				elseif CAPTAIN_CHEST_CHARMS[nationId] then "UpperTorso" else "LowerTorso"
			for _, candidate in visualCandidates do
				if candidate == jobVisualKey then continue end
				local candidateId = D.AssetIds["People/" .. candidate]
				if old and old:GetAttribute("CaptainSlotKey") == key and old:GetAttribute("RegisteredAssetId") == candidateId
					and (not old:IsA("Accessory") or CaptainSpawnAppearance.isAttached(old,character))
					and old:GetAttribute("CaptainAccessoryOverGarment") == fitGarmentId
					and retainAtCurrentTarget(old,candidateId) then
					fitted = old
					break
				end
				local exactWaist = waistRule and candidate==waistRule.key and candidateId==waistRule.id
				if exactWaist and not waistOriginal then continue end
				fitted = fitCaptainSource(character, candidate, slot.name, if exactWaist then "LowerTorso" else target, nil, garment)
				if exactWaist and fitted and not waistAccessoryMounted(character,fitted,waistOriginal,waistRule) then fitted:Destroy(); fitted=nil end
				if fitted then fitted:SetAttribute("CaptainVisualSourceKey",candidate); break end
			end
			if fitted == old and fitted then continue end
			if fitted and fitGarmentId ~= nil then fitted:SetAttribute("CaptainAccessoryOverGarment", fitGarmentId) end
		end
		if visualKey and type(D.AssetIds["People/" .. visualKey]) == "number" then
			local lib = ReplicatedStorage:FindFirstChild("MareAssets")
			local shelf = lib and lib:FindFirstChild("People")
			if not (shelf and shelf:FindFirstChild(visualKey)) then slotMissing = true end
		end
		if fitted and slot.suffix == "hat" then fitCaptainHatHeight(character, fitted) end
		if fitted then
			fitted:SetAttribute("MareCaptainSlot", true)
			fitted:SetAttribute("CaptainSlotKey", key)
			if old then old:Destroy() end
		elseif femaleDefaultHat and old and old:GetAttribute("MareCaptainRoomModel") ~= true
			and old:GetAttribute("CaptainSlotKey") == key
			and old:GetAttribute("CaptainVisualSourceKey") == baseVisualKey .. "_v2"
			and old:GetAttribute("RegisteredAssetId") == femaleHatPair[2] then
			-- Only an exact owned same-country male default is additionally removed.
			old:Destroy()
		elseif old and old:GetAttribute("CaptainSlotKey") ~= key then
			-- 다른 국가의 소품은 새 실물 실패 때도 잘못 표시하지 않는다.
			old:Destroy()
		end
	end
	if not accessoryOnly and applyCaptainShoePair(character, human, nationId, garment) then slotMissing = true end
	coverCaptainHairUnderWrap(character)
	if slotMissing and queueCaptainAppearanceLater then queueCaptainAppearanceLater(character) end
end

-- [주인공 복장] 등록된 실물 의상만 착용한다. 원화 번호는 기존 저장값 그대로 사용한다.
local function fitCompleteCaptainGarment(character, human, nationId, portrait, sourceName)
	if not CAPTAIN_WEARABLE_NATIONS[nationId] then return nil end
	local key = "outfit_captain_" .. nationId
	local wearable, handle, registered = findCaptainWearable(key)
	if wearable and handle:FindFirstChildWhichIsA("WrapLayer") then
		local copy = wearable:Clone()
		copy.Name = "CaptainOutfit"
		copy:SetAttribute("PortraitId", portrait)
		copy:SetAttribute("CaptainWholeGarment", key)
		copy:SetAttribute("RegisteredAssetId", registered)
		local added = pcall(human.AddAccessory, human, copy)
		if added and CaptainSpawnAppearance.isAttached(copy,character) then return copy end
		copy:Destroy()
	end
	-- 네이티브 착용 실패/미등록 시에도 같은 국가의 등록된 실물 원본만 사용한다.
	local model = fitCaptainSource(character, "captain_source_" .. sourceName, "CaptainOutfit")
	if model then
		model:SetAttribute("PortraitId", portrait)
		model:SetAttribute("CaptainWholeGarment", key)
	end
	return model
end

local function captainMounted(garment, character)
	if not garment or garment.Parent ~= character then return false end
	if garment:IsA("Accessory") then return CaptainSpawnAppearance.isAttached(garment,character) end
	if not garment:IsA("Model") then return false end
	local meshes = 0
	for _, part in garment:GetDescendants() do
		if not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= 0.95 then continue end
		local weld = part:FindFirstChildOfClass("WeldConstraint")
		local target = weld and weld.Part0
		if not target or target.Parent ~= character or weld.Part1 ~= part or part.Anchored then return false end
		meshes += 1
	end
	return meshes > 0
end

local function tryWardrobe(character, human, item, old)
	local sourceId = D.AssetIds["People/" .. item.source]
	local template, handle, nativeId = findCaptainWearable(item.native)
	local nativeReady = template and handle and handle:FindFirstChildWhichIsA("WrapLayer")
		and template.AccessoryType == Enum.AccessoryType.Jacket
	local dyeNow = character:GetAttribute("MareOutfitDye") or ""
	if captainMounted(old,character) and old:GetAttribute("MareWardrobeId") == item.id and (old:GetAttribute("MareOutfitDye") or "") == dyeNow then
		local appliedId = old:GetAttribute("RegisteredAssetId")
		if (nativeReady and old:IsA("Accessory") and appliedId == nativeId and CaptainSpawnAppearance.isAttached(old,character))
			or (not nativeReady and old:IsA("Model") and appliedId == sourceId) then return old end
	end
	local fitted
	if nativeReady then
		local copy = template:Clone()
		copy.Name = "CaptainOutfit"
		copy:SetAttribute("RegisteredAssetId", nativeId)
		local ok = pcall(human.AddAccessory, human, copy)
		if ok and CaptainSpawnAppearance.isAttached(copy,character) then fitted = copy else copy:Destroy() end
	end
	if not fitted and captainMounted(old,character) and old:GetAttribute("MareWardrobeId") == item.id
		and (old:GetAttribute("MareOutfitDye") or "") == dyeNow
		and old:IsA("Model") and old:GetAttribute("RegisteredAssetId") == sourceId then
		return old
	end
	if not fitted then fitted = fitCaptainSource(character, item.source, "CaptainOutfit", nil, item) end
	if fitted and not captainMounted(fitted,character) then fitted:Destroy(); fitted = nil end
	if fitted then
		fitted:SetAttribute("MareWardrobeId", item.id)
		fitted:SetAttribute("MareOutfitDye", dyeNow)
		if old and old ~= fitted then old:Destroy() end
	end
	return fitted
end

local function sevilleV37RuntimePlace()
 return game:GetService("RunService"):IsStudio()
  or (game.GameId == 10792746752 and game.PlaceId == 81948189282449)
end

local function captainWearLog(character, phase, portrait, key, id, garment, reason)
	local model = if garment then garment.Name else "-"
	local stamp = table.concat({phase,tostring(portrait),tostring(key),tostring(id),model,tostring(reason)}, "|")
	if character:GetAttribute("CaptainWearDiagnostic") == stamp then return end
	character:SetAttribute("CaptainWearDiagnostic", stamp)
	local logger = if phase == "FALLBACK" or phase == "SAVE_UNAVAILABLE" then warn else print
	logger("[CaptainWear][Server]",phase,"version",game.PlaceVersion,"portraitKey",portrait,
		"sourceKey",key,"assetId",id,"model",model,"detail",reason)
end

-- Owner 2026-12-24: only the default Roblox face. The shared official block head
-- already has the default smile in its UV texture; a second decal would overlap it.
local function applyCaptainDefaultFace(character, head)
	if not (head and head:IsA("BasePart")) then return end
	local defaultFace = "rbxasset://textures/face.png"
	local sourceName = "official_hip_to_be_square_hiptobesquare_211e9bb3"
	local assets = ReplicatedStorage:FindFirstChild("MareAssets")
	local people = assets and assets:FindFirstChild("People")
	local source = people and people:FindFirstChild(sourceName)
	local sourceHead = source and source:FindFirstChild("Head", true)
	local official = character:GetAttribute("MareOfficialRigSource") == sourceName
		and head:IsA("MeshPart") and sourceHead and sourceHead:IsA("MeshPart")
		and head.MeshId == sourceHead.MeshId and sourceHead.TextureID ~= ""
	if official then
		-- Restore only the verified original head's texture; never substitute another mesh.
		head.TextureID = sourceHead.TextureID
		for _, layer in head:GetChildren() do
			if layer:IsA("Decal") and layer.Face == Enum.NormalId.Front then layer.Transparency = 1 end
		end
		character:SetAttribute("CaptainFaceKey", nil)
		character:SetAttribute("CaptainFaceMode", "official_uv_default")
		return
	end
	-- While the registered block source is arriving, retain its existing UV smile:
	-- previous custom face code always cleared TextureID and recorded CaptainFaceKey.
	if character:GetAttribute("MareOfficialRigSource") == sourceName
		and character:GetAttribute("CaptainFaceKey") == nil
		and not sourceHead and head:IsA("MeshPart") and head.TextureID ~= "" then
		for _, layer in head:GetChildren() do
			if layer:IsA("Decal") and layer.Face == Enum.NormalId.Front then layer.Transparency = 1 end
		end
		character:SetAttribute("CaptainFaceMode", "official_uv_default")
		return
	end
	-- Other/empty heads get one built-in classic Roblox smile, never a regional image.
	-- FaceControls on a non-UV fallback suppress classic decals; keep all bones/joints/mesh.
	local face
	for _, layer in head:GetChildren() do
		if layer:IsA("Decal") and layer.Face == Enum.NormalId.Front then
			if not face and layer.Name == "face" and layer.ClassName == "Decal" then face = layer
			else layer.Transparency = 1 end
		end
	end
	if not face then
		face = Instance.new("Decal")
		face.Name = "face"
		face.Parent = head
	end
	face.Face = Enum.NormalId.Front
	face.Texture = defaultFace
	face.Color3 = Color3.new(1, 1, 1)
	face.Transparency = 0
	face.ZIndex = 5
	if head:IsA("MeshPart") then head.TextureID = "" end
	for _, control in head:GetDescendants() do
		if control:IsA("FaceControls") then control:Destroy() end
	end
	character:SetAttribute("CaptainFaceKey", nil)
	character:SetAttribute("CaptainFaceMode", "classic_default")
end

local function applyCaptainAppearance(player, character, preserveOnFailure)
	local session = sessions[player]
	local state = session and session.state
	local portrait = state and state.captain and state.captain.portrait
	if not character or character ~= player.Character then return end
	if not session or not session.ready then return end -- loadSession queues the current character again after the read.
	if not character.Parent then return "RIG_PENDING" end
	if not state and not session.canSave then
		captainWearLog(character,"SAVE_UNAVAILABLE",nil,nil,nil,nil,"no loaded captain state")
		return
	end
	-- The owning client can diagnose its own authoritative selection before any garment arrives.
	character:SetAttribute("CaptainDesiredPortrait", if type(portrait) == "string" then portrait else nil)
	character:SetAttribute("CaptainLoadedPortrait", if state and state.nationId == "japan" then session.loadedPortraitKey else nil)
	local old = character:FindFirstChild("CaptainOutfit")
	if type(portrait) ~= "string" or portrait == "" then
		-- No portrait chosen yet: still give the bare body skin so it is never the rig's plain gray.
		CaptainSpawnAppearance.paintBody(character, player.UserId, Color3.fromRGB)
		applyCaptainDefaultFace(character, character:FindFirstChild("Head"))
		if old then old:Destroy() end
		for _, slot in CAPTAIN_SEPARATE_SLOTS do
			local piece = character:FindFirstChild(slot.name)
			if piece and piece:GetAttribute("MareCaptainSlot") == true then piece:Destroy() end
		end
		character:SetAttribute("CaptainSevilleV33Pilot", nil)
		character:SetAttribute("MareSevilleOutfitStyle", nil)
		character:SetAttribute("CaptainPortraitLook", nil)
		character:SetAttribute("CaptainDesiredSource", nil)
		character:SetAttribute("CaptainDesiredAsset", nil)
		character:SetAttribute("CaptainWearableStatus", nil)
		character:SetAttribute("MareWardrobeEquipped", nil)
		character:SetAttribute("MareHiddenBundledAccessory", nil)
		character:SetAttribute("MareSharedHairKey", nil)
		character:SetAttribute("MareRequestedHairKey", nil)
		character:SetAttribute("MareCommonCaptainGender", nil)
		return
	end
	local human = character:FindFirstChildOfClass("Humanoid")
	local chest, waist, head = character:FindFirstChild("UpperTorso"), character:FindFirstChild("LowerTorso"), character:FindFirstChild("Head")
	if not human or not chest or not waist or not head then return "RIG_PENDING" end
	if human.RigType ~= Enum.HumanoidRigType.R15 then return end
	-- Before any garment or fallback: head, hands and shins get skin; the body under clothes a plain cloth tone.
	local tone, painted = CaptainSpawnAppearance.paintBody(character, portrait, Color3.fromRGB)
	character:SetAttribute("CaptainSkinTone", tone)
	character:SetAttribute("CaptainBodyPainted", painted)
	local nationId = state.nationId
	if not CAPTAIN_WEARABLE_NATIONS[nationId] then return end
	local bundled = D.MareWardrobe.bundledAccessory(D.AssetIds, state.wardrobe, nationId)
	character:SetAttribute("MareHiddenBundledAccessory", if bundled and bundled.hidden then bundled.slotKey else nil)
	-- Match the shipped Japanese, Venetian, Malabar and Chinese portraits; preserve saved keys and other routing.
	local v2Nation, v2Index = portrait:match("^hv2:([%w_]+):(0[1-6])$")
	local gender = state.captain.gender or character:GetAttribute("AppearanceGender")
	if v2Nation == nationId and v2Index then
		if v2Nation == "japan" or v2Nation == "venice" or v2Nation == "malabar" or v2Nation == "china" then
			gender = if v2Index == "01" or v2Index == "03" or v2Index == "05" then "female" else "male"
		else
			gender = if tonumber(v2Index) <= 3 then "female" else "male"
		end
	end
	-- A reversible common outfit pilot, independent of saved portrait/wardrobe choices.
	-- Japan keeps its own registered Edo garment (CaptainEdoNativeGarment skips any captain marked for the
	-- common pilot), so a Japanese captain is not put into the shared Western vest.
	local nativeEdo = nationId == "japan" and type(D.AssetIds["People/captain_source_edo_" .. (if gender == "female" then "f" else "m")]) == "number"
	-- [복장 2단계 조선] 조선 원본 스킨 의상(에도와 같은 구조)을 에도 방식으로 입힌다.
	-- Studio run 51350508853(남 12조각)·51358856817(여 9조각) SWAP_DONE 확인 → 실서버 적용.
	if not nativeEdo and nationId == "korea"
		and type(D.AssetIds["People/captain_source_joseon_" .. (if gender == "female" then "f" else "m")]) == "number" then
		nativeEdo = true
	end
	-- [복장 2단계 명] 같은 스킨 구조 — Studio run 51376542073(남 9)·51376546479(여 10) SWAP_DONE → 실서버.
	if not nativeEdo and nationId == "china"
		and type(D.AssetIds["People/captain_source_ming_" .. (if gender == "female" then "f" else "m")]) == "number" then
		nativeEdo = true
	end
	-- [12국 스킨 의상 2026-12-24 오너 '복장 몇번을 강조'] 서양·기타 12국 남녀 스킨 의상(west-twelve, 에도와 같은 구조)이
	-- 등록돼 있으면 공용 조끼 대신 그 옷을 입힌다(클라이언트 CaptainEdoNativeGarment 가 스킨 의상으로 교체). 미등록이면 기존 그대로.
	local westSkinName = nil
	-- [안전 2026-12-24 Studio run 51488715848] 스킨 교체가 실패하면 흰 맨몸이 된다 → Studio 검증 통과 전까지 실서버는 기존 공용 복장 유지.
	local westSkinLive = game:GetService("RunService"):IsStudio()
	if westSkinLive and not nativeEdo and nationId ~= "korea" and nationId ~= "china" and nationId ~= "japan" and (gender == "male" or gender == "female") then
		local okProfiles, westProfiles = pcall(require, ReplicatedStorage.Shared.CaptainGarmentSkin)
		local g = if gender == "female" then "f" else "m"
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		local people = library and library:FindFirstChild("People")
		for _, ver in { "skin3", "skin2", "skin" } do -- 블록 몸 맞춤판(skin3) > 디테일판(skin2) > 첫 판
			local candidate = nationId .. "_" .. ver .. "_" .. g
			local candidateKey = "captain_source_" .. candidate
			local candidateId = D.AssetIds["People/" .. candidateKey]
			local sourceModel = people and people:FindFirstChild(candidateKey)
			local profile = okProfiles and type(candidateId) == "number" and candidateId > 0 and westProfiles.westProfile(candidateKey, candidateId)
			-- Keep the available previous verified source/common outfit if this registered model has not arrived or is incomplete.
			if profile and westProfiles.westSourceReady(sourceModel, profile) then
				westSkinName = candidate
				nativeEdo = true
				break
			end
		end
	end
	-- [나라 원본 의상 우선 2026-12-23 Studio 복장 감사] 공용 시험 복장(서양 농민 몸·장화·스페인 모자)이 14국 선장의 나라 원본 의상을
	-- 가려 조선·영국이 똑같이 보였다. 그 나라·성별 원본 의상(captain_source_*)이 등록돼 있으면 공용 복장을 쓰지 않는다.
	local eastKey = ({ korea = "joseon", china = "ming", japan = "edo" })[nationId]
	local nativeKey = "People/captain_source_" .. (if eastKey then eastKey .. (if gender == "female" then "_f" else "_m") else nationId)
	-- 서양·기타 나라 원본은 남녀 구분 없이 한 벌(남성 재단)이라, 여성 선장은 공용(여성 몸·보닛) 경로를 유지한다.
	local nativeSource = type(D.AssetIds[nativeKey]) == "number" and (eastKey ~= nil or gender == "male")
	-- [되돌림 2026-12-23 Studio run 51263356086] 나라 원본(rigid) 의상은 실제 화면에 거의 안 보여 주인공이 살색 맨몸처럼 보였다.
	-- 원본이 스킨 의상으로 제대로 보일 때까지(품질 2단계) 공용 복장을 유지한다. nativeSource 판정은 남겨 둔다.
	local _ = nativeSource
	character:SetAttribute("MareCommonCaptainGender", if (gender == "male" or gender == "female") and not nativeEdo then gender else nil)
	character:SetAttribute("CaptainResolvedGender", if gender == "male" or gender == "female" then gender else nil)
	-- [직업 장신구 2026-12-24 오너 '악세 직업별로 구분'] 출신(직업)을 캐릭터에 기록 → 허리 장신구를 직업 도구로.
	character:SetAttribute("CaptainOrigin", if type(state.origin) == "string" then state.origin else nil)
	applyCaptainDefaultFace(character, head)
	local nation = D.Ports.Nations[nationId]
	local culture = nation and D.PortCultures.REGION[nation.startPort]
	local sharedHair = if character:GetAttribute("MareOfficialRigJoints") == 52 and culture and (gender == "male" or gender == "female")
		then "hair_" .. culture .. "_" .. gender else nil
	character:SetAttribute("MareSharedHairKey", if sharedHair and D.AssetIds["People/" .. sharedHair] then sharedHair else nil)
	local east = ({ korea = "joseon", china = "ming", japan = "edo" })[nationId]
	local sourceName = if westSkinName then westSkinName elseif east then east .. (if gender == "female" then "_f" else "_m") else nationId
	local sourceKey = "captain_source_" .. sourceName
	local garmentKey = "outfit_captain_" .. nationId
	local sourceId = D.AssetIds["People/" .. sourceKey]
	character:SetAttribute("CaptainDesiredSource", sourceKey)
	character:SetAttribute("CaptainDesiredAsset", sourceId)
	local chosenWardrobe = D.MareWardrobe.selected(state.wardrobe)
	if nationId == "japan" then
		local reason = if chosenWardrobe then "WARDROBE_SELECTION"
			elseif v2Nation == "japan" and v2Index then "EXACT_SAVED_V2"
			elseif v2Nation then "V2_NATION_MISMATCH" else "LEGACY_OR_NON_V2_GENDER" 
		local stamp = table.concat({tostring(portrait), tostring(sourceId), reason, tostring(chosenWardrobe and chosenWardrobe.id)}, "|")
		if character:GetAttribute("CaptainWearRoute") ~= stamp then
			character:SetAttribute("CaptainWearRoute",stamp)
			print("[CaptainWear][Server] PORTRAIT_ROUTE", "version",game.PlaceVersion,"rawSavedPortrait",session.loadedPortraitKey,
				"activePortrait",portrait,"gender",gender,"sourceKey",sourceKey,"assetId",sourceId,"reason",reason)
		end
	end
	-- The regional kit and its optional finish follow the wardrobe, not the portrait.
	local sevillePilot = sevilleV37RuntimePlace()
		and D.AssetIds["People/captain_source_spain_v37"] == 133172812435358
		and nationId == "spain" and nation and state.portId == nation.startPort and not chosenWardrobe
	local style = D.MareWardrobe.SevilleDoublet
	character:SetAttribute("CaptainSevilleV33Pilot", if sevillePilot then true else nil)
	local chosenStyle = state.wardrobe and state.wardrobe.roomOutfit
	-- Preserve the already shipped appearance for old saves until a style is chosen.
	local legacySoft = chosenStyle == nil and v2Nation == "spain" and (v2Index == "01" or v2Index == "03")
	character:SetAttribute("MareSevilleOutfitStyle", if sevillePilot
		and (chosenStyle == style.key or legacySoft) and D.AssetIds["People/" .. style.source] == style.asset then style.key else nil)
	if chosenWardrobe then
		character:SetAttribute("MareOutfitDye", (state.wardrobe and state.wardrobe.roomOutfitDye) or "")
		local fitted = tryWardrobe(character, human, chosenWardrobe, old)
		if fitted then
			-- [예복 몸판] Studio 진단(run 50851258703): 예복 조각은 원래 색으로 복원됐지만 블록 몸체보다 작아 안쪽에 묻히고,
			-- 보이는 것은 몸체의 기본 천색(아이보리)이었다. 각 관절에서 가장 큰 예복 조각의 색으로 몸판을 칠한다.
			local best = {}
			for _, piece in fitted:GetDescendants() do
				if piece:IsA("MeshPart") and piece.Transparency < 0.95 then
					local joint = D.MareWardrobe.resolvePiece(piece.Name)
					local volume = piece.Size.X * piece.Size.Y * piece.Size.Z
					if joint and (not best[joint] or volume > best[joint][1]) then best[joint] = { volume, piece.Color } end
				end
			end
			for joint, row in best do
				local body = character:FindFirstChild(joint)
				if body and body:IsA("BasePart") and joint ~= "Head" then body.Color = row[2] end
			end
			captainWearLog(character,"MOUNTED",portrait,chosenWardrobe.source,fitted:GetAttribute("RegisteredAssetId"),fitted,"wardrobe")
			applyCaptainSeparateSlots(character, human, nationId, chosenWardrobe.hideHat, fitted, nil, state.wardrobe, S.State.year(state))
			character:SetAttribute("CaptainPortraitLook", portrait)
			character:SetAttribute("CaptainWearableStatus", if fitted:IsA("Accessory") then "registered_whole_garment" else "registered_game_mesh")
			character:SetAttribute("MareWardrobeEquipped", chosenWardrobe.id)
			return
		end
		if preserveOnFailure then return end
	end
	character:SetAttribute("MareWardrobeEquipped", nil)
	if old and old:GetAttribute("PortraitId") == portrait and old:GetAttribute("CaptainWholeGarment") == garmentKey then
		local native, nativeHandle = findCaptainWearable(garmentKey)
		local nativeReady = native and nativeHandle and nativeHandle:FindFirstChildWhichIsA("WrapLayer")
		if captainMounted(old,character) and ((old:IsA("Accessory") and old:GetAttribute("RegisteredAssetId") == D.AssetIds["People/" .. garmentKey]
			and CaptainSpawnAppearance.isAttached(old,character))
			or (not nativeReady and old:GetAttribute("CaptainSourceKey") == sourceKey
				and old:GetAttribute("RegisteredAssetId") == sourceId)) then
			captainWearLog(character,"MOUNTED",portrait,sourceKey,old:GetAttribute("RegisteredAssetId"),old,"retained current fit")
			applyCaptainSeparateSlots(character, human, nationId, nil, old, nil, state.wardrobe, S.State.year(state))
			return
		end
	end
	local oldMounted = captainMounted(old,character)
	local completeGarment = fitCompleteCaptainGarment(character, human, nationId, portrait, sourceName)
	if captainMounted(completeGarment,character) then
		if old and old ~= completeGarment then old:Destroy() end
		captainWearLog(character,"MOUNTED",portrait,sourceKey,completeGarment:GetAttribute("RegisteredAssetId"),completeGarment,
			if completeGarment:IsA("Accessory") then "layered" else "rigid source")
		applyCaptainSeparateSlots(character, human, nationId, nil, completeGarment, nil, state.wardrobe, S.State.year(state))
		character:SetAttribute("CaptainPortraitLook", portrait)
		character:SetAttribute("CaptainWearableStatus", if completeGarment:IsA("Accessory") then "registered_whole_garment" else "registered_game_mesh")
		return
	end
	-- A selection is not a replacement. Keep the mounted garment (or the untouched base appearance).
	if completeGarment then completeGarment:Destroy() end
	local reason = if completeGarment then "INVALID_MOUNT" else character:GetAttribute("CaptainGarmentFitStage")
	local fallback = if oldMounted then old else nil
	captainWearLog(character,if fallback then "FALLBACK" else "PENDING",portrait,sourceKey,sourceId,fallback,reason)
	-- [원본 장착 실패 대비 2026-12-23 ChatGPT 검수] 나라 원본 의상을 못 입혔고 이전 옷도 없으면 맨몸 대신 공용 복장으로 돌린다.
	if not fallback and (not nativeEdo or westSkinName ~= nil) and (gender == "male" or gender == "female") then
		character:SetAttribute("MareCommonCaptainGender", gender)
	end
	applyCaptainSeparateSlots(character, human, nationId, nil, fallback, nil, state.wardrobe, S.State.year(state))
	character:SetAttribute("CaptainPortraitLook", fallback and fallback:GetAttribute("PortraitId") or nil)
	character:SetAttribute("CaptainWearableStatus", if fallback then "previous_garment_retained" else "whole_garment_pending")
	return "OUTFIT_PENDING"
end

local captainAppearanceQueue = CaptainSpawnAppearance.newQueue(task.defer,task.delay,function(player,character)
	return player.Parent==Players and player.Character==character
end,applyCaptainAppearance)
local function queueCaptainAppearance(player,character)
	captainAppearanceQueue.request(player,character)
end
queueCaptainAppearanceLater = function(character)
	-- 착용품(헤어·모자·신발·장신구) 원본이 아직 선반에 없으면 3초 뒤 다시 입힌다(최대 8번).
	local n = character:GetAttribute("CaptainSlotRetry") or 0
	if n >= 8 then return end
	character:SetAttribute("CaptainSlotRetry", n + 1)
	task.delay(3, function()
		local p = Players:GetPlayerFromCharacter(character)
		if p and p.Character == character and character.Parent then queueCaptainAppearance(p, character) end
	end)
end

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
end

-- [공통 문명 세계] 별도 DataStore에 경제 스냅샷만 저장한다.
-- 플레이어 저장소 MareEssentia_v2와 기존 저장·보상 흐름은 그대로 둔다.
local okWorld, worldStore = pcall(function()
	return DataStoreService:GetDataStore("MareEssentia_EconomyWorld_v1")
end)
if okWorld and S.Econ.bindStore then
	S.Econ.bindStore(worldStore, game.JobId)
end

-- 명성 랭킹 (서버 전체, OrderedDataStore)
local rankStore = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore("MareFameRank")
	end)
	if ok then
		rankStore = result
	end
end
local rankCache = { at = 0, list = {} }
local nameCache = {}
local function rankingList()
	if os.clock() - rankCache.at < 60 or not rankStore then
		return rankCache.list
	end
	rankCache.at = os.clock()
	local ok, pages = pcall(function()
		return rankStore:GetSortedAsync(false, 10)
	end)
	if not ok then
		return rankCache.list
	end
	local list = {}
	for i, entry in pages:GetCurrentPage() do
		local uid = tonumber(entry.key)
		if uid then
			if not nameCache[uid] then
				local okN, name = pcall(function()
					return Players:GetNameFromUserIdAsync(uid)
				end)
				nameCache[uid] = if okN then name else ("플레이어" .. uid)
			end
			table.insert(list, { rank = i, name = nameCache[uid], fame = entry.value })
		end
	end
	rankCache.list = list
	return list
end

local remote = Instance.new("RemoteFunction")
remote.Name = "GameAction"
remote.Parent = ReplicatedStorage

local function keyFor(player)
	return "P_" .. player.UserId
end

local function loadSession(player)
	if sessions[player] then return end
	ReplicatedStorage:SetAttribute("MareCoreStartStage", "loading-save")
	local session = { state = nil, lastAction = 0, canSave = true, ready = false, dirty = false, saving = false, closing = false, finalSaved = false }
	-- 읽기 중 퇴장하는 경우 PlayerRemoving에서 이 세션을 제거할 수 있어야 한다.
	sessions[player] = session
	if store then
		local ok, saved
		for attempt = 1, 3 do
			ok, saved = pcall(function()
				return store:GetAsync(keyFor(player))
			end)
			if ok then
				break
			end
			task.wait(attempt)
		end
		if ok then
			session.loadedPortraitKey = if saved == nil then "NO_SAVE" else "NO_PORTRAIT"
			if saved ~= nil then
				local rawCaptain = type(saved) == "table" and saved.captain
				local rawPortrait = type(rawCaptain) == "table" and rawCaptain.portrait or nil
				if rawPortrait ~= nil then
					-- Capture the stored identifier before sanitizing; do not log arbitrary saved text.
					session.loadedPortraitKey = if type(rawPortrait) == "string" and #rawPortrait <= 40 and rawPortrait:match("^[%w_:]+$")
						then rawPortrait else "INVALID_KEY"
				end
				local okS, st = pcall(S.State.sanitize, saved)
				if okS and st ~= nil then
					session.state = st
					session.savedCampaign = st.campaignId
					session.marketSaveStamp = S.MarketOperator.stamp(saved)
					st._marketOperatorReady = session.marketSaveStamp ~= nil and not st._marketOperatorInvalid
					session.savedResearchFirst = D.FirstTechnologyResearch.read(st)
				else
					session.canSave = false
					warn("[Core] sanitize failed:", st)
				end
			end
		else
			-- 읽기에 실패했다면 기존 데이터를 덮어쓰지 않도록 이번 접속은 저장하지 않는다.
			session.canSave = false
			warn("[Core] load failed for", player.Name)
		end
	else
		session.canSave = false
	end
	if sessions[player] ~= session or session.closing or player.Parent ~= Players then return end
	session.ready = true
	-- 기존 자격을 가진 선장도 재접속 첫 우편함에서 서버 발신 서신을 볼 수 있게 한다.
	if session.state then
		local state = session.state
		state._firstSupplyReady = store ~= nil and session.canSave == true and not session.saveSuperseded and not state._firstSupplyInvalid
			and S.Econ.firstSupplyLimit ~= nil and S.Econ.settleFirstSupply ~= nil
		state._farmOperatorReady = store ~= nil and session.canSave == true and not state._farmOperatorInvalid
		if session.canSave and not state._firstSupplyInvalid and not (state.municipalSale and state.municipalSale.stage == "reserved")
			and S.Facility.courtInviteNew(state, {}) then session.dirty = true end
	end
	-- [자산 우선순위] 검증된 저장 항구만 서버 전용 속성으로 전달한다.
	script:SetAttribute("MareAssetPort_" .. player.UserId, session.state and session.state.portId or nil)
	ReplicatedStorage:SetAttribute("MareCoreStartStage", "session-ready")
	local captain = session.state and session.state.captain
	if session.state and session.state.nationId == "japan" then
		print("[CaptainWear][Server] PORTRAIT_FROM_SAVE", "version", game.PlaceVersion, "rawSavedPortrait", session.loadedPortraitKey,
			"activePortrait", captain and captain.portrait)
	end
	if player.Character then queueCaptainAppearance(player, player.Character) end
end

-- 수령 증서·코인과 다른 플레이 진행을 기존 한 레코드에 원자적으로 기록한다.
local function writePlayerSnapshot(player, session, data, claim, research, reservation, marketAction, tavernBefore, industryWrite)
	if session.state and session.state._tavernKitchenInvalid then return nil,"tavern_invalid" end
	if session.state and session.state._landHuntReceiptsInvalid then return nil,"hunt_invalid" end
	if session.state and session.state._seaLifeCaptureReceiptsInvalid then return nil,"capture_invalid" end
	if session.state and (session.state._farmOperatorInvalid or session.state._potatoStudyInvalid or session.state._maizeStudyInvalid or session.state._appleOrchardStudyInvalid) then return nil, "farm_invalid" end
	local decision
	data.marketSaveStamp = data.marketSaveStamp or HttpService:GenerateGUID(false)
	local stored = store:UpdateAsync(keyFor(player), function(previous)
		decision = D.PlayerSnapshotGuard.decide(D, S.State, previous, session.savedCampaign, data, claim, research, reservation,
			session.marketSaveStamp, marketAction)
		decision = D.PlayerSnapshotGuard.industryDecision(S.State, S, previous, session.savedCampaign,
			data, session.marketSaveStamp, industryWrite, decision, session.farmRestart)
		if decision == "stale" then return nil end
		if decision == "replay" then return previous end
		if tavernBefore then
			local guarded, kitchenDecision = S.TavernKitchen.applyUpdate(previous, tavernBefore, data)
			if not guarded then decision="tavern_wait"; return nil end
			if kitchenDecision=="ALREADY" then return previous end
			guarded.marketSaveStamp=data.marketSaveStamp
			return guarded
		end
		return data
	end)
	if stored then
		session.savedCampaign = S.State.campaignKey(stored)
		if session.farmRestart and session.savedCampaign == session.farmRestart.to then session.farmRestart = nil end
		session.savedResearchFirst = D.FirstTechnologyResearch.read(stored)
		session.marketSaveStamp = S.MarketOperator.stamp(stored)
		if session.state then session.state._marketOperatorReady = session.marketSaveStamp ~= nil and not session.state._marketOperatorInvalid end
	end
	return stored, decision
end

-- Called only by the server-owned SeaLifeCapture record after its terminal success.
-- Hold the immutable candidate across a lost UpdateAsync acknowledgement.
ctx.seaLifeCapture.commitCatch = function(state, plan)
	local player, session
	for p, current in sessions do
		if current.state == state then player, session = p, current; break end
	end
	if not player or not session or not store or not session.canSave or session.saveSuperseded
		or session.saving or session.closing or session.inFlight ~= 1 or session.savedCampaign ~= state.campaignId
		or not session.marketSaveStamp or state._seaLifeCaptureReceiptsInvalid then return nil end
	local pending = session.pendingSeaLifeCaptureSettlement
	if not pending then
		if D.PlayerSnapshotGuard.hasUnfinishedReceipt(session) then return nil end
		local snapshot, entry = S.SeaLifeCaptureReceipts.prepare(D, S, state, plan)
		if not snapshot then return if entry then "replay" else "rejected" end
		pending = {snapshot=snapshot,entry=entry}
		session.pendingSeaLifeCaptureSettlement = pending
	elseif pending.entry.opId ~= plan.opId or pending.entry.campaignId ~= plan.campaignId
		or pending.entry.voyageRoute ~= plan.voyageRoute or pending.entry.cardId ~= plan.cardId
		or pending.entry.goodId ~= plan.goodId or pending.entry.kind ~= plan.kind or pending.entry.quantity ~= plan.quantity then return nil end
	session.saving = true
	local written, stored, decision = pcall(writePlayerSnapshot, player, session, pending.snapshot, nil, nil, nil, nil, nil,
		{seaLifeCapture=pending.entry})
	session.saving = false
	local receipt = written and S.SeaLifeCaptureReceipts.confirm(D, stored, pending.entry)
	if not receipt or sessions[player] ~= session or session.state ~= state then return nil end
	state.cargo, state.basis = table.clone(stored.cargo), table.clone(stored.basis)
	state.stats.seaLifeCaptureReceipts = S.SeaLifeCaptureReceipts.restore(D, stored.stats.seaLifeCaptureReceipts, state.campaignId)
	session.pendingSeaLifeCaptureSettlement = nil
	session.dirty = false
	return if decision == "replay" then "replay" else "committed"
end

-- [자동저장·종료 저장] 같은 플레이어의 저장 요청은 한 번에 하나만 실행한다.
-- 이전 스냅샷의 지연 완료가 더 최신 탐험 진행을 덮어쓰지 못하도록 기존 저장 함수에서 직렬화한다.
local function saveSession(player, final)
	local session = sessions[player]
	if not session or not session.state or not session.canSave or not store or session.saveSuperseded then
		return
	end
	if S.SeaLifeCapture.hasUnconfirmedSettlement(session.state) or session.pendingWorkshopOperator
		or session.state._workshopOperatorInvalid then return end
	if not final and (session.pendingRoyalGrant or D.PlayerSnapshotGuard.hasUnfinishedReceipt(session)) then return end
	if final then
		session.closing = true
		while session.saving and sessions[player] == session do
			task.wait()
		end
		-- 진행 중인 저장이 멈춘 뒤 재확인한다. 확답이 없는 영수증에 이전 잔액을 쓰지 않는다.
		if sessions[player] ~= session or session.saveSuperseded or D.PlayerSnapshotGuard.hasUnfinishedReceipt(session)
			or S.SeaLifeCapture.hasUnconfirmedSettlement(session.state)
			or (session.finalSaved and not session.dirty) then return end
	elseif session.saving or session.closing or session.state.pendingBattle then
		return -- 진행 중인 해전을 확정하지 않고 dirty를 유지한다. 기존 주기에 다시 저장한다.
	end
	session.saving = true
	session.dirty = false
	local fame
	local ok, err = pcall(function()
		-- 접속 종료 때만 보류 해전을 기존 서버 판정으로 확정한다. 자동저장은 전투를 중단시키지 않는다.
		if final and session.state.pendingBattle then
			local settled, reason = S.Battle.resolve(session.state, ctx, false)
			if not settled then error(reason or "해전 정산 실패") end
		end
		session.state._scholarMailDirty = nil
		session.state._cityInvestmentDirty = nil
		local data = S.State.serialize(session.state)
		fame = math.max(0, math.floor(session.state.fame))
		-- 종료 저장 실패만 같은 스냅샷으로 한 번 재시도한다. 전투 정산을 반복하지 않는다.
		local written, stored = pcall(writePlayerSnapshot, player, session, data)
		if not written and final then
			task.wait(1)
			written, stored = pcall(writePlayerSnapshot, player, session, data)
		end
		if not written then error(stored) end
		if not stored then
			session.saveSuperseded = true
			fame = nil -- 다른 세션의 최신 장부와 랭킹을 이 스냅샷으로 덮지 않는다.
		end
	end)
	if ok and rankStore and fame ~= nil then
		pcall(function()
			rankStore:SetAsync(tostring(player.UserId), fame)
		end)
	end
	if not ok then
		session.dirty = true -- 저장 실패 시 기존 15초 자동저장 루프에서 재시도
		warn("[Core] save failed:", err)
	elseif final then
		session.finalSaved = true
	end
	session.saving = false -- 실패 또는 성공 모두 다음 저장을 허용한다.
end

local function reply(state, ok, message)
	local result = { ok = ok, message = message or "" }
	if state then
		S.History.tick(state)
		S.Stock.tick(state)
		S.Econ.advance(state)
		if S.CityInvestment.advance(state) then state._cityInvestmentDirty = true end
		local news = S.World.tick(state)
		local scholarMail = S.ScholarMail.tick(state)
		if scholarMail then table.insert(news, scholarMail) end
		S.ScholarMail.queueScenes(state)
		for _, m in S.Diplomacy.tick(state) do
			table.insert(news, m)
		end
		for _, m in S.Harbor.grow(state) do
			table.insert(news, m)
		end
		-- [빚 30일 튜토리얼] 새로 끝난 단계 보상·기한 실패 알림
		if D.OpeningDrama and D.LifeLog and type(state.stats) == "table" and type(state.stats.drama) == "table" then
			local cooked = type(state.tavernKitchen) == "table" and (tonumber(state.tavernKitchen.xp) or 0) >= 1
			local ok, notes = pcall(D.OpeningDrama.settle, state, function(kind) return D.LifeLog.count(state.stats, kind) end, cooked)
			if ok then for _, m in notes do table.insert(news, m) end end
		end
		if #news > 0 then
			result.message = (if result.message ~= "" then result.message .. "\n" else "") .. table.concat(news, "\n")
		end
		if state.pendingScene then
			result.scene = state.pendingScene
			state.pendingScene = nil
		end
		result.view = S.View.build(state, ctx)
		result.view.seaLifeCapture = if S.FisheryTracks.allowsOrdinary(state) then S.SeaLifeCapture.view(state) else nil
		result.view.fisheryTracks = S.FisheryTracks.view(state)
	end
	return result
end

local function claimRoyalGrant(player, session, state, expectedYear)
	if not store or not session.canSave then return { ok = false, message = "저장 연결이 확인된 서버에서만 후원금을 받을 수 있어요." } end
	if session.saving then return { ok = false, message = "장부 저장 중이에요. 잠시 뒤 다시 눌러 주세요." } end
	local pending = session.pendingRoyalGrant
	if not pending then
		local offer, reason = S.Facility.prepareRoyalGrant(state, expectedYear)
		if not offer then return { ok = false, message = reason, view = S.View.build(state, ctx) } end
		local record = {
			receipt = HttpService:GenerateGUID(false), year = offer.year,
			amount = offer.amount, meritAmount = offer.meritAmount, investedThrough = offer.investedThrough,
		}
		local snapshot = S.State.serialize(state)
		snapshot.coins += record.amount
		snapshot.royalGrant = record
		pending = {
			snapshot = snapshot, receipt = record.receipt,
			previousReceipt = state.royalGrant and state.royalGrant.receipt,
		}
		session.pendingRoyalGrant = pending
	end
	-- 네트워크 응답이 모호하면 같은 증서로만 재요청한다. 중간에 다른 지갑 변경은 받아들이지 않는다.
	session.saving = true
	local ok, stored, decision = pcall(writePlayerSnapshot, player, session, pending.snapshot, pending)
	session.saving = false
	if not ok then
		warn("[Core] royal grant save failed:", stored)
		return { ok = false, message = "아직 입금이 확인되지 않았어요. 같은 후원금 받기 버튼으로 다시 확인해 주세요." }
	end
	session.pendingRoyalGrant = nil
	local record = S.State.royalClaimRecord(stored)
	if not record or record.receipt ~= pending.receipt then
		session.saveSuperseded = true
		return { ok = false, message = "다른 접속에서 장부가 바뀌었어요. 재접속해 수령 내역을 확인해 주세요." }
	end
	if decision == "replay" then
		-- 첫 저장은 성공했지만 응답을 못 받은 경우: 이후 저장된 진행이 있으면 보존한다.
		local resumed = S.State.sanitize(stored)
		if resumed then state = resumed; session.state = resumed end
	else
		state.coins = stored.coins
		state.royalGrant = record
	end
	session.dirty = false
	return {
		ok = true, message = string.format("%d년 왕실 후원금 %d코인을 받았어요.", record.year, record.amount),
		royalGrant = { year = record.year, amount = record.amount, titleAmount = record.titleAmount, meritAmount = record.meritAmount },
		view = S.View.build(state, ctx),
	}
end

-- 최소 두 저장소를 지나므로 서버가 연구 증거를 먼저 개인 장부에 기록한다.
-- 세계 최초권을 받았더라도 코인과 지급 영수증의 같은 UpdateAsync가 확인되기 전에는 입금하지 않는다.
local function settleFirstTechnologyResearch(player, session, state, preferred, insideAction)
	local R = D.FirstTechnologyResearch
	local awaiting = session.pendingFirstResearchSettlement
	local techId, receipt = R.pending(state, awaiting and awaiting.techId or preferred)
	if not techId then return state, "" end
	local queued = if preferred or awaiting then "연구는 완료됐어요. 최초 기록과 후원금은 장부에서 확인 중이에요." else ""
	if not store or not session.canSave or not S.Econ.worldFirstDiscovery or session.saving or session.closing
		or session.pendingRoyalGrant or session.firstResearchBusy or session.saveSuperseded or state.pendingBattle
		or session.pendingMarketOperator or session.supplyBusy or session.pendingSupplyStart or state._firstSupplyInvalid
		or (state.municipalSale and state.municipalSale.stage == "reserved")
		or (session.firstResearchActiveCalls or 0) > (if insideAction then 1 else 0) then return state, queued end
	local now = os.clock()
	session.firstResearchRetry = session.firstResearchRetry or {}
	if now < (session.firstResearchRetry[techId] or 0) then return state, queued end
	session.firstResearchRetry[techId] = now + AUTOSAVE_INTERVAL
	session.firstResearchBusy, session.saving = true, true
	local ok, nextState, result = pcall(function()
		if not S.State.campaignKey(state) then state.campaignId = HttpService:GenerateGUID(false) end
		if not awaiting then
			local durable = session.savedCampaign == state.campaignId and session.savedResearchFirst and session.savedResearchFirst[techId]
			if not (durable and durable.status == "pending" and R.sameEvidence(durable, receipt)) then
				local stored = writePlayerSnapshot(player, session, S.State.serialize(state))
				if not stored then session.saveSuperseded = true; return state, "다른 접속에서 장부가 바뀌었어요. 재접속해 확인해 주세요." end
				durable = session.savedResearchFirst and session.savedResearchFirst[techId]
				if not (durable and durable.status == "pending" and R.sameEvidence(durable, receipt)) then return state, queued end
			end
			local outcome = S.Econ.worldFirstDiscovery(state, receipt.studyId, techId, player.UserId, state.campaignId)
			if outcome ~= "owned" and outcome ~= "other" then return state, queued end
			local amount = if outcome == "owned" then R.ByTech[techId].coins else 0
			if state.coins + amount > 1e9 then return state, queued end -- 지갑 제한 때문에 확인된 후원금을 버리지 않는다.
			local status = if outcome == "owned" then "paid" else "other"
			local snapshot = S.State.serialize(state)
			snapshot.researchFirst[techId].status = status
			snapshot.coins += amount
			-- 응답이 사라지면 이미 지불됐을 수 있다. 같은 영수증/스냅샷으로만 재시도한다.
			awaiting = { techId = techId, status = status, amount = amount, snapshot = snapshot }
			session.pendingFirstResearchSettlement = awaiting
		end
		local stored, decision = writePlayerSnapshot(player, session, awaiting.snapshot, nil, awaiting)
		local written = session.savedResearchFirst and session.savedResearchFirst[techId]
		if not stored or not (written and written.status == awaiting.status and R.sameEvidence(written, receipt)) then
			session.saveSuperseded = true
			session.pendingFirstResearchSettlement = nil
			return state, "다른 접속에서 장부가 바뀌었어요. 재접속해 확인해 주세요."
		end
		if decision == "replay" then
			local recovered = S.State.sanitize(stored)
			if recovered then state = recovered; session.state = recovered else error("research receipt recovery failed") end
		else
			state.coins = stored.coins
			state.researchFirst = session.savedResearchFirst
		end
		session.pendingFirstResearchSettlement = nil
		session.dirty = false
		if awaiting.amount == 0 then return state, if preferred then "이 기술의 최초 연구는 이미 세계 연대기에 기록됐어요." else "" end
		local technology = D.Economy.CIVIL_TECH_BY_ID[techId]
		return state, string.format("%s 최초 연구 · 후원금 +%d코인을 받았어요.", technology.name, awaiting.amount)
	end)
	session.firstResearchBusy, session.saving = false, false
	if not ok then
		session.dirty = true
		warn("[Core] first technology research save pending")
		return state, queued
	end
	return nextState, result
end

local function firstResearchNotice(session, message)
	local notice = session.firstResearchNotice
	session.firstResearchNotice = nil
	if not notice then return message end
	return (if type(message) == "string" and message ~= "" then message .. "\n" else "") .. notice
end

-- 같은 플레이어의 화물 예약과 최종 지급/반환은 기존 개인 저장 키를 쓴다.
-- 세계 원장과 개인 저장 결과 중 하나라도 불확실하면 같은 증서로만 재개한다.
local function settleMunicipalSupply(player, session, payload)
	local state = session.state
	local transfer = D.FirstSupplyTransfer
	if not state or state._firstSupplyInvalid or not store or not session.canSave or session.saveSuperseded
		or not (S.Econ and S.Econ.settleFirstSupply and S.Econ.firstSupplyLimit) then
		return { ok = false, message = "조달 계약의 저장 장부를 확인할 수 없어요." }
	end
	if session.saving or session.supplyBusy or (session.inFlight or 1) > 1 then
		return { ok = false, message = "조달 장부를 확인 중이에요. 잠시 뒤 다시 눌러 주세요." }
	end
	local pending = session.pendingSupplyStart
	local current = state.municipalSale
	if not pending and not (current and current.stage == "reserved") then
		if not transfer.isId(payload.firstSupplyRequestId) or state.pendingBattle then
			return { ok = false, message = "현재 이 조달 계약을 진행할 수 없어요." }
		end
		if current and current.stage == "refunded" and current.requestId == payload.firstSupplyRequestId then
			return { ok = false, supplyTerminal = true, message = "그 계약의 예약 화물은 이미 반환됐어요.", view = S.View.build(state, ctx) }
		end
		local old = current and current.paidRequests[payload.firstSupplyRequestId]
		if old then
			local match = transfer.matchesRequest(old, payload)
			return { ok = match == true, message = if match then "이미 정산한 조달 거래예요."
				else "이미 사용한 조달 확인 번호예요.", view = S.View.build(state, ctx) }
		end
		local quote, why = S.Trade.firstSupplyQuote(state, payload, ctx)
		if not quote then return { ok = false, supplyTerminal = true, message = why, view = S.View.build(state, ctx) } end
		local snapshot, reason = transfer.reserve(S.State.serialize(state), quote, payload.firstSupplyRequestId, HttpService:GenerateGUID(false))
		if not snapshot then
			return { ok = false, message = if reason == "cargo" then "예약할 일반 화물 또는 받을 수 있는 잔고가 부족해요."
				else "조달 화물 예약을 확인할 수 없어요.", view = S.View.build(state, ctx) }
		end
		pending = { snapshot = snapshot, expected = current }
		session.pendingSupplyStart = pending
	end

	session.supplyBusy, session.saving = true, true
	local function stop(ok, message, include)
		session.supplyBusy, session.saving = false, false
		return { ok = ok, message = message, view = if include and sessions[player] == session and not session.closing
			then S.View.build(state, ctx) else nil }
	end
	local function install(stored, replaceState)
		local rec = transfer.restore(stored and stored.municipalSale, D.Ports)
		if not rec then return nil end
		if replaceState then
			local restored = S.State.sanitize(stored)
			if not restored then return nil end
			restored._firstSupplyReady = true
			state, session.state = restored, restored
		else
			state.cargo, state.basis = table.clone(stored.cargo), table.clone(stored.basis)
			state.coins, state.municipalSale = stored.coins, rec
		end
		session.savedCampaign = S.State.campaignKey(stored)
		session.dirty = false
		return rec
	end
	local function complete(rec)
		local reply = stop(rec.stage == "paid", if rec.stage == "paid"
			then string.format("도시 조달 납품 %d개 정산 (+%d코인)", rec.amount, rec.paid)
			else "조달 계약이 닫혀 예약한 화물을 돌려드렸어요.", true)
		reply.supplyTerminal = true
		return reply
	end
	if pending then
		local ok, stored, decision = pcall(writePlayerSnapshot, player, session, pending.snapshot, nil, nil, pending)
		if not ok then return stop(false, "화물 예약 확인 중이에요. 다시 눌러 같은 거래를 확인해 주세요.", false) end
		local rec = type(stored) == "table" and transfer.restore(stored.municipalSale, D.Ports)
		if not rec or rec.opId ~= pending.snapshot.municipalSale.opId then
			session.saveSuperseded = true
			return stop(false, "다른 접속에서 장부가 바뀌었어요. 재접속해 주세요.", false)
		end
		current = install(stored, decision == "replay")
		if not current then return stop(false, "조달 예약을 불러오지 못했어요. 재접속해 주세요.", false) end
		session.pendingSupplyStart = nil
		if current.stage ~= "reserved" then return complete(current) end
	end
	if session.closing or sessions[player] ~= session then return stop(false, "화물은 예약됐어요. 재접속하면 정산을 이어가요.", false) end

	-- UpdateAsync 내부에서만 세계의 실제 화물·기한·남은 수량과 도시 재정을 확정한다.
	local success, outcome, receipt = pcall(S.Econ.settleFirstSupply, state, current)
	if not success or (outcome ~= "settled" and outcome ~= "replay" and outcome ~= "denied") then
		return stop(false, "도시 장부의 정산을 확인 중이에요. 잠시 뒤 같은 거래를 확인해 주세요.", false)
	end
	local changed
	local finishStamp = HttpService:GenerateGUID(false)
	local savedOk, stored = pcall(function()
		return store:UpdateAsync(keyFor(player), function(previous)
			if S.State.campaignKey(previous) ~= session.savedCampaign then return nil end
			local nextSnapshot, finalStatus
			nextSnapshot, finalStatus, changed = transfer.finish(previous, current.opId, outcome, receipt, D.Ports)
			if finalStatus ~= "paid" and finalStatus ~= "refunded" then return nil end
			if not changed then return previous end
			local nextData = table.clone(nextSnapshot)
			nextData.marketSaveStamp = finishStamp
			return nextData
		end)
	end)
	if not savedOk or not stored then
		return stop(false, "화물과 대금의 최종 확인을 기다리고 있어요. 같은 증서로 다시 확인해 주세요.", false)
	end
	local rec = transfer.restore(stored.municipalSale, D.Ports)
	if not rec or rec.opId ~= current.opId or rec.stage == "reserved" then
		session.saveSuperseded = true
		return stop(false, "다른 접속에서 장부가 바뀌었어요. 재접속해 주세요.", false)
	end
	-- Same transaction may have been finalized by a reconnected session before this reply.
	local restored = install(stored, not changed)
	session.marketSaveStamp = S.MarketOperator.stamp(stored)
	state._marketOperatorReady = session.marketSaveStamp ~= nil and not state._marketOperatorInvalid
	if not restored then return stop(false, "지급 결과를 불러오지 못했어요. 재접속해 주세요.", false) end
	return complete(restored)
end

-- The entire retail transition is committed by the existing private player save.
-- A timed-out write keeps this exact snapshot/request until the same marker is recovered.
local function processMarketOperator(player, session, name, payload)
	local state = session.state
	local service = S.MarketOperator
	if session.pendingTavernKitchen then return {ok=false, message="주방 장부 확인 중이에요."} end
	local function answer(ok, message, include)
		return { ok = ok, message = message or "",
			view = if include and state and sessions[player] == session and not session.closing then S.View.build(state, ctx) else nil }
	end
	if not (state and store and session.canSave and session.marketSaveStamp and not state._marketOperatorInvalid)
		or session.saveSuperseded or session.closing or session.saving or session.pendingRoyalGrant
		or session.supplyBusy or session.pendingSupplyStart or state._firstSupplyInvalid
		or (state.municipalSale and state.municipalSale.stage == "reserved")
		or session.firstResearchBusy or session.pendingFirstResearchSettlement or state.pendingBattle
		or S.SeaLifeCapture.hasUnconfirmedSettlement(state)
		or (session.inFlight or 0) > (if name then 1 else 0) then
		return answer(false, "저장 가능한 가판대 장부를 잠시 뒤 다시 확인해 주세요.", false)
	end
	local now = os.clock()
	if now - (session.lastMarketOperatorAttempt or -math.huge) < 6 then
		return answer(false, "가판대 장부를 저장 중이에요. 잠시 뒤 다시 눌러 주세요.", name ~= nil)
	end
	local pending = session.pendingMarketOperator
	if pending and name and (pending.action ~= name or payload.goodId ~= pending.goodId
		or payload.quantity ~= pending.quantity or payload.price ~= pending.price) then
		return answer(false, if pending.action then "직전 거래를 확인 중이에요. 같은 요청을 다시 확인해 주세요."
			else "팔린 물건의 장부를 확인 중이에요. 확인이 끝나면 대금이 표시돼요.", false)
	end
	session.saving, session.marketOperatorBusy = true, true
	local ok, stored, decision = pcall(function()
		if not pending then
			local draft = table.clone(state)
			draft.cargo, draft.basis = table.clone(state.cargo), table.clone(state.basis)
			local changed, message
			if name then changed, message = service.handlers[name](draft, payload, ctx)
			else changed = service.settle(draft, ctx) end
			if not changed then return nil, message or "" end
			pending = { action = name, snapshot = S.State.serialize(draft), message = message or "",
				goodId = payload and payload.goodId, quantity = payload and payload.quantity, price = payload and payload.price }
			session.pendingMarketOperator = pending
		end
		session.lastMarketOperatorAttempt = now
		return writePlayerSnapshot(player, session, pending.snapshot, nil, nil, nil, true)
	end)
	session.saving, session.marketOperatorBusy = false, false
	if not ok then
		return answer(false, "가판대 장부 결과가 아직 확인되지 않았어요. 잠시 뒤 다시 확인해 주세요.", false)
	end
	if not pending then return answer(false, decision, name ~= nil) end
	if not stored or service.stamp(stored) ~= service.stamp(pending.snapshot) then
		session.saveSuperseded = true
		session.pendingMarketOperator = nil
		return answer(false, "다른 접속에서 장부가 바뀌었어요. 재접속해 주세요.", false)
	end
	if sessions[player] ~= session then return answer(false, "", false) end
	state.marketOperator = pending.snapshot.marketOperator
	if pending.action == "MarketOperatorOpen" then state._marketOperatorAudience = nil end
	state.coins, state.cargo, state.basis = stored.coins, table.clone(stored.cargo), table.clone(stored.basis)
	session.pendingMarketOperator = nil
	session.dirty = false
	return answer(true, pending.message, name ~= nil)
end

local function processTavernKitchen(player, session, state, action, payload)
	local service = S.TavernKitchen
	local pending = session.pendingTavernKitchen
	if not store or not session.canSave or not session.marketSaveStamp or session.closing or session.saving
		or session.pendingRoyalGrant or session.pendingMarketOperator or session.firstResearchBusy
		or session.pendingFirstResearchSettlement or session.supplyBusy or session.pendingSupplyStart
		or state._firstSupplyInvalid or state._tavernKitchenInvalid or state.pendingBattle
		or (state.municipalSale and state.municipalSale.stage=="reserved") or (session.inFlight or 0)>1
		or S.SeaLifeCapture.hasUnconfirmedSettlement(state) then
		return {ok=false,message="저장할 수 있는 항구 상태에서 다시 확인해 주세요."}
	end
	if type(payload.revision)~="number" then return {ok=false,message="주방 기록을 먼저 다시 열어 주세요."} end
	for key in payload do if key~="revision" then return {ok=false,message="잘못된 주방 요청이에요."} end end
	if pending and (pending.action~=action or pending.revision~=payload.revision) then
		return {ok=false,message="확인 중인 같은 주방 작업을 다시 눌러 주세요."}
	end
	local now=os.clock()
	if now-(session.lastTavernAttempt or -math.huge)<6 then return {ok=false,message="주방 장부 저장 후 잠시 뒤 다시 눌러 주세요."} end
	local before, draft
	if not pending then
		before=S.State.serialize(state)
		local status
		local function kitchenQuote(_,port,id)
			local good=D.Ports.Goods[id]
			if not good or port~=state.portId then return nil end
			local ev=ctx.market:eventMult(port,id)*S.History.mult(state,port,id)*S.Econ.marketFactor(state,port,id)
			return D.TradeMath.getPrice(port,id,ctx.market:get(port,id),ev*S.Knowledge.supplyMult(state,port,id))
		end
		draft,status=service.prepare(before,{action=action,revision=payload.revision,id=HttpService:GenerateGUID(false)},{
			validQuest=function(id,port,kind,goodId)
				local q=D.Quests.ById[id]
				return q~=nil and q.portId==port and q.kind==kind and (not goodId or (q.goodId==goodId and q.amount==1))
			end,
			canVisit=function(_,port)
				return state.portId==port and D.PortEras.isOpen(port,S.State.year(state)) and not state.pendingBattle
					and not state._voyageSchool and state.voyageChoice==nil
					and (port=="amsterdam" or D.Facilities.has("tavern",port,S.Harbor.level(state)))
			end,
			validGood=function(id)
				local good=D.Ports.Goods[id]
				return good~=nil and good.id==id
			end,
			quote=kitchenQuote,
			order=function(snapshot,port,dish)
				return service.marketOrder(snapshot,port,dish,kitchenQuote)
			end,
			removeCargo=S.State.removeCargo,
		})
		if not draft or status~="READY" then
			local reasons={RECIPE_QUEST_REQUIRED="주점 레시피 의뢰를 먼저 완료해 주세요.",PERMIT_QUEST_REQUIRED="첫 손님 의뢰를 완료해야 운영권이 열려요.",
				MISSING_INGREDIENTS_OR_QUOTE="치즈와 우유 또는 현재 현지 시세를 확인해 주세요.",CAPACITY_OR_MARKET="주방에 완성된 요리를 먼저 확인해 주세요.",
				NO_ORDER="오늘 주문을 이미 냈거나 준비된 수프가 없어요.", ORDER_UNVERIFIED="현재 주문 시세를 확인할 수 없어요.",
				NO_PENDING_PAYOUT="받을 매출이 없거나 코인 보유 한도에 도달했어요.",
				MISSING_REGIONAL_INGREDIENTS="현지 조리법에 필요한 화물을 먼저 준비해 주세요.",
				REGIONAL_LESSON_ONLY="이 주점은 조리법과 첫 무료 시식만 열려 있어요.",REGIONAL_SAMPLE_LIMIT="이 조리법의 첫 시식을 이미 준비했어요."}
			return {ok=false,message=reasons[status] or "주방 기록이나 현재 조건을 다시 확인해 주세요.",view=S.View.build(state,ctx)}
		end
		pending={action=action,revision=payload.revision,before=before,snapshot=draft}
		session.pendingTavernKitchen=pending
	end
	session.saving,session.lastTavernAttempt=true,now
	local ok,stored,decision=pcall(writePlayerSnapshot,player,session,pending.snapshot,nil,nil,nil,nil,pending.before)
	session.saving=false
	if not ok then return {ok=false,message="저장 결과를 확인 중이에요. 같은 주방 버튼으로 다시 확인해 주세요."} end
	if not stored then
		session.pendingTavernKitchen=nil
		return {ok=false,message=if decision=="tavern_wait" then "이전 화물·퀘스트 기록이 저장되면 다시 눌러 주세요." else "다른 저장 이후 주방 기록을 다시 열어 주세요."}
	end
	local confirmed=stored.tavernKitchen
	if sessions[player]~=session or not confirmed or confirmed.lastRequest~=pending.snapshot.tavernKitchen.lastRequest then
		session.saveSuperseded=true
		return {ok=false,message="주방 기록이 현재 접속과 달라요. 다시 접속해 주세요."}
	end
	session.pendingTavernKitchen=nil
	state.tavernKitchen=confirmed
	if action=="TavernCook" then
		state.cargo,state.basis,state.stats=stored.cargo,stored.basis,stored.stats
		-- 생활 기록: 주점 요리 한 번 (생활 퀘스트·빚 튜토리얼이 센다)
		if D.LifeLog then pcall(D.LifeLog.record, state.stats, "cook", state.portId or "dish", 1) end
	end
	if action=="TavernCollect" then state.coins=stored.coins end
	local recipe=service.recipeForPort(state.portId)
	if recipe then
		local beforeKitchen=pending.before.tavernKitchen
		local gained=confirmed.xp-(beforeKitchen and beforeKitchen.xp or 0)
		local regionalNote=if action=="TavernCook" then recipe.dishName.." 한 그릇 완성"..(if gained>0 then " · 요리 경험치 +"..tostring(gained) else "")
			else "첫 손님에게 무료로 대접했어요. 운영권이나 매출은 추가되지 않아요."
		return {ok=true,message=regionalNote,view=S.View.build(state,ctx)}
	end
	if action=="TavernServeGuest" then
		-- Loading/Claim may reconstruct this one progress marker from the same persisted receipt.
		if S.Quest.recordTavernGuest(state) then session.dirty=true end
	end
	local note=if action=="TavernCook" then "치즈 우유 수프 한 그릇 완성 · 요리 경험치 +1"
		elseif action=="TavernServeGuest" then "손님에게 한 그릇을 대접했어요. 주점에서 운영권 의뢰를 완료하세요."
		elseif action=="TavernServeOrder" then "오늘 유료 주문을 대접했어요. 매출이 주방 장부에 기록됐어요."
		elseif action=="TavernCollect" then "주방 매출을 받았어요."
		else "암스테르담 주방 운영권 등록 · 하루 한 건의 유료 주문을 받을 수 있어요."
	return {ok=true,message=note,view=S.View.build(state,ctx)}
end

-- Independent private workshop transition: no world stock, commerce or reward writes.
-- On timeout retry the same snapshot/operation on the same original player key.
local function processWorkshopOperator(player, session, action, payload)
	local state = session.state
	local service = S.WorkshopOperator
	local pending = session.pendingWorkshopOperator
	local selection = {}
	if action and type(payload) == "table" then
		for _, name in { "recipeId", "inputId", "extraId" } do
			local supplied = payload[name]
			if supplied ~= nil then
				if type(supplied) ~= "string" or #supplied > 64 or not string.match(supplied, "^[a-z][a-z0-9_]*$") then
					return { ok = false, message = "공방 가공품 또는 원료 선택을 확인해 주세요." }
				end
				selection[name] = supplied
			end
		end
		local batch = payload.batch
		if batch ~= nil then
			if action ~= "WorkshopProcess" or type(batch) ~= "number" or not (batch >= 1 and batch <= service.maxBatch and batch % 1 == 0) then
				return { ok = false, message = "공방 가공 수량을 확인해 주세요." }
			end
			selection.batch = batch
		end
	end
	local function answer(ok, message, include)
		return { ok = ok, message = message or "",
			view = if include and sessions[player] == session and not session.closing then S.View.build(state, ctx) else nil }
	end
	if not (state and store and session.canSave) or state._workshopOperatorInvalid or session.saveSuperseded
		or session.closing or session.saving or session.pendingRoyalGrant or D.PlayerSnapshotGuard.hasUnfinishedReceipt(session)
		or session.firstResearchBusy or state.pendingBattle or state.voyageChoice or state._voyageSchool
		or S.SeaLifeCapture.hasUnconfirmedSettlement(state)
		or (session.inFlight or 0) > (if action then 1 else 0) then
		return answer(false, "공방 장부를 지금 저장할 수 없어요. 잠시 뒤 다시 확인해 주세요.", false)
	end
	if pending and action and (pending.action ~= action or pending.recipeId ~= selection.recipeId
		or pending.inputId ~= selection.inputId or pending.extraId ~= selection.extraId or pending.batch ~= selection.batch) then
		return answer(false, "직전 공방 장부를 확인하는 중이에요. 같은 작업을 다시 눌러 주세요.", false)
	end
	if not action and not pending then return answer(false, "", false) end
	local now = os.clock()
	if pending and now - (session.lastWorkshopAttempt or -math.huge) < 6 then
		return answer(false, "공방 장부를 확인 중이에요. 잠시 뒤 다시 눌러 주세요.", false)
	end
	session.saving, session.workshopOperatorBusy = true, true
	local ok, stored, decision = pcall(function()
		if not pending then
			local draft = table.clone(state)
			draft.cargo, draft.basis = table.clone(state.cargo), table.clone(state.basis)
			local context = table.clone(ctx)
			context.operationId = HttpService:GenerateGUID(false)
			local changed, note = service.apply(draft, action, context, selection)
			if not changed then return nil, note end
			pending = { action = action, snapshot = S.State.serialize(draft), message = note,
				expected = service.stamp(state), operation = context.operationId,
				recipeId = selection.recipeId, inputId = selection.inputId, extraId = selection.extraId, batch = selection.batch }
			session.pendingWorkshopOperator = pending
		end
		session.lastWorkshopAttempt = now
		return writePlayerSnapshot(player, session, pending.snapshot, nil, nil, nil, nil, nil, { workshopAction = pending })
	end)
	session.saving, session.workshopOperatorBusy = false, false
	if not ok then return answer(false, "공방 저장 결과를 확인 중이에요. 같은 작업을 다시 눌러 주세요.", false) end
	if not pending then return answer(false, decision, action ~= nil) end
	if not stored or service.stamp(stored) ~= service.stamp(pending.snapshot) then
		session.saveSuperseded = true
		session.pendingWorkshopOperator = nil
		return answer(false, "다른 접속에서 공방 장부가 바뀌었어요. 다시 접속해 주세요.", false)
	end
	if sessions[player] ~= session then return answer(false, "", false) end
	state.workshopOperator = stored.workshopOperator
	state.coins, state.cargo, state.basis = stored.coins, table.clone(stored.cargo), table.clone(stored.basis)
	session.pendingWorkshopOperator = nil
	session.dirty = false
	return answer(true, pending.message, action ~= nil)
end

local processFarmOperations = require(ServicesFolder.FarmOperationTransaction)({
	current = function(player) return sessions[player] end,
	clock = os.clock,
	prepare = S.FarmOperations.prepare,
	serialize = S.State.serialize,
	view = function(state) return S.View.build(state, ctx) end,
	available = function(session, name)
		local state = session.state
		return store and session.canSave == true and not session.saveSuperseded and not session.closing and not session.saving
			and not session.industryBusy and (session.inFlight or 0) <= (if name then 1 else 0)
			and not (session.pendingRoyalGrant or session.pendingTavernKitchen or session.pendingMarketOperator
				or session.marketOperatorBusy or session.workshopOperatorBusy or session.pendingWorkshopOperator
				or session.firstResearchBusy or session.pendingFirstResearchSettlement
				or session.supplyBusy or session.pendingSupplyStart or state._firstSupplyInvalid or state._tavernKitchenInvalid
				or state._marketOperatorInvalid or state._workshopOperatorInvalid or state.pendingBattle or state.voyageChoice or state._voyageSchool)
			and not (state.municipalSale and state.municipalSale.stage == "reserved")
			and not S.SeaLifeCapture.hasUnconfirmedSettlement(state)
	end,
	write = function(player, session, snapshot, industryWrite)
		return writePlayerSnapshot(player, session, snapshot, nil, nil, nil, nil, nil, industryWrite)
	end,
	confirm = function(stored, prior)
		return S.MarketOperator.stamp(stored) == S.MarketOperator.stamp(prior.snapshot)
			and S.FarmOperations.matches(stored.farmOperator, prior.marker)
	end,
	apply = function(state, stored, action, siteId)
		state.farmOperator = S.FarmOperations.restore(stored.farmOperator)
		if action == "FarmTend" then state.ship.supplies = stored.ship.supplies end
		if action == "FarmHarvest" or (action == "FarmStartBatch" and siteId:match("^[%w_]+:[%w_]+$")) then
			state.cargo, state.basis = stored.cargo, stored.basis
			if action == "FarmStartBatch" then state.stats = stored.stats end
		end
	end,
})

local function onInvoke(player, action, payload)
	local session = sessions[player]
	if session and session.closing then
		return { ok = false, message = "게임을 저장하고 있어요" }
	end
	if not session or not session.ready then
		return { ok = false, message = "불러오는 중이에요", loading = true }
	end
	-- 실제 서버에서 읽기 실패를 빈 저장으로 해석하지 않는다. Studio의 저장 없는 테스트는 유지한다.
	if not session.canSave and not game:GetService("RunService"):IsStudio() then
		return { ok = false, message = "저장 데이터를 불러오지 못했어요. 재접속해 주세요.", saveLoadFailed = true }
	end
	if type(action) ~= "string" then
		return { ok = false, message = "잘못된 요청" }
	end
	local captureHandler = S.SeaLifeCapture.handlers[action]
	if type(payload) ~= "table" then
		if captureHandler then return { ok = false, message = "잘못된 포획 요청" } end
		payload = {}
	end

	if session.saveSuperseded then
		return { ok = false, message = "다른 접속에서 저장이 갱신됐어요. 다시 접속해 주세요." }
	end
	if session.state and session.state._landHuntReceiptsInvalid then
		return {ok=false,message="사냥 장부를 안전하게 읽지 못했어요. 기존 저장은 수정하지 않았어요."}
	end
	if session.state and session.state._seaLifeCaptureReceiptsInvalid then
		return {ok=false,message="포획 장부를 안전하게 읽지 못했어요. 기존 저장은 수정하지 않았어요."}
	end
	if session.pendingSeaLifeCaptureSettlement and action ~= "SeaLifeCaptureFinish" then
		return {ok=false,message="포획 장부 확인 중이에요. 같은 정산을 다시 확인해 주세요."}
	end
	if session.pendingLandHuntSettlement and action ~= "LandHunt" then
		return {ok=false,message="사냥 재료 장부 확인 중이에요. 직전 정산을 다시 확인해 주세요."}
	end
	if session.state and session.state._tavernKitchenInvalid then
		return {ok=false,message="주방 장부를 안전하게 읽지 못했어요. 기존 저장은 수정하지 않았어요."}
	end
	if session.state and (session.state._farmOperatorInvalid or session.state._potatoStudyInvalid or session.state._maizeStudyInvalid or session.state._appleOrchardStudyInvalid) then
		return { ok = false, message = "농장 장부를 안전하게 읽지 못했어요. 기존 저장은 수정하지 않았어요." }
	end
	if session.industryBusy or session.pendingIndustry then
		-- A lost farm acknowledgement leaves one immutable draft; never tick
		-- unrelated world/quest writers while the same account is uncertain.
		if not session.industryBusy and session.pendingIndustry and session.pendingIndustry.kind == "farm"
			and S.FarmOperations.actions[action] then
			return processFarmOperations(player, session, action, payload)
		end
		return { ok = false, message = "직전 농장 작업의 저장을 확인 중이에요." }
	end
	if session.pendingTavernKitchen and action~=session.pendingTavernKitchen.action then
		return {ok=false,message="주방 장부 확인 중이에요. 같은 작업을 다시 확인해 주세요."}
	end
	if session.state and session.state._marketOperatorInvalid then
		return { ok = false, message = "예약한 시장 화물을 안전하게 읽지 못했어요. 기존 장부는 수정하지 않았어요." }
	end
	if session.state and session.state._workshopOperatorInvalid then
		return { ok = false, message = "공방 화물 기록을 확인하지 못했어요. 기존 장부를 변경하지 않았어요." }
	end
	if session.workshopOperatorBusy or (session.pendingWorkshopOperator and not S.WorkshopOperator.handlers[action]) then
		return { ok = false, message = "공방 장부를 확인 중이에요. 잠시 뒤 다시 눌러 주세요." }
	end
	if session.pendingRoyalGrant and action ~= "RoyalGrantClaim" then
		return { ok = false, message = "왕실 장부 정산 중이에요. 후원금 받기를 다시 누르면 확인할 수 있어요." }
	end
	if session.supplyBusy then return { ok = false, message = "조달 장부 정산 중이에요." } end
	if session.marketOperatorBusy or (session.pendingMarketOperator and not S.MarketOperator.handlers[action]) then
		return { ok = false, message = "가판대 장부를 확인 중이에요. 잠시 뒤 다시 눌러 주세요." }
	end
	if action ~= "SeaLifeCaptureFinish" and S.SeaLifeCapture.hasUnconfirmedSettlement(session.state) then
		return { ok = false, message = "포획품 장부 정산 중이에요. 같은 포획 기록으로 확인해 주세요." }
	end
	if session.firstResearchBusy or (session.pendingFirstResearchSettlement and action ~= "State") then
		return { ok = false, message = "연구 후원 장부를 확인 중이에요. 입금이 확인되면 이어서 플레이할 수 있어요." }
	end

	local now = os.clock()
	-- 화면 갱신용 읽기 요청(State)은 속도 제한에서 뺀다: 이것이 직전 클릭을 "너무 빨라요"로 막던 원인
	-- 시작 안내(Intro*)는 한 번만 되는 검증된 동작이라 제한에서 뺀다: 다른 요청과 겹쳐도 막히지 않게
	if action ~= "State" and string.sub(action, 1, 5) ~= "Intro" then
		if now - session.lastAction < RATE_LIMIT then
			if captureHandler then return { ok = false, message = "잠시 뒤 다시 눌러 주세요." } end
			if action == "HaggleRhythmInput" or action == "HaggleCaptureInput" or action == "HaggleStairInput" or action == "HaggleBoardInput" then return { ok = false, message = "너무 빨라요" } end
			if action == "RoyalGrantClaim" or session.pendingMarketOperator or session.pendingSupplyStart or (session.state and (session.state._firstSupplyInvalid
				or (session.state.municipalSale and session.state.municipalSale.stage == "reserved"))) then
				return { ok = false, message = "잠시 뒤 다시 눌러 주세요." }
			end
			return reply(session.state, false, "너무 빨라요")
		end
		session.lastAction = now
	end

	local supplyState = session.state
	if supplyState and supplyState._firstSupplyInvalid then
		return { ok = false, message = "조달 예약 장부를 안전하게 읽지 못했어요. 기존 저장은 수정하지 않았어요." }
	end
	if session.supplyBusy or session.pendingSupplyStart or (supplyState and supplyState.municipalSale
		and supplyState.municipalSale.stage == "reserved") or (action == "Sell" and payload.firstSupplyId ~= nil) then
		return settleMunicipalSupply(player, session, payload)
	end

	-- 새 게임: 나라와 시작 연도 선택
	if action == "NewGame" then
		if session.state and payload.restart ~= true then
			return reply(session.state, false, "이미 진행 중인 게임이 있어요")
		end
		local nationId = payload.nationId
		-- 모든 게임은 1517년에 시작한다 (시대 선택 없음). 요청의 startYear 는 무시한다.
		local year = 1517
		if type(nationId) ~= "string" or not D.Ports.Nations[nationId] or not START_YEARS[year] then
			return { ok = false, message = "잘못된 선택이에요" }
		end
		local originId = if type(payload.origin) == "string" and D.Specialties.OriginById[payload.origin] then payload.origin else "merchant"
		local newState = S.State.new(nationId, year, originId)
		newState.campaignId = HttpService:GenerateGUID(false)
		if D.Specialties.OriginById[originId].supplies then
			newState.ship.supplies += D.Specialties.OriginById[originId].supplies
		end
		if payload.room == true then
			-- 방 시계: 이미 열린 방이 있으면 그 시대로만 들어갈 수 있다
			local info = S.Room.info
			if info and info.startYear ~= year then
				return { ok = false, message = string.format("지금 열린 방은 %d년 시대예요. 같은 시대를 고르거나 혼자 하기를 선택하세요", info.startYear), room = S.Room.publicInfo() }
			end
			S.Room.join(newState)
		end
		newState._firstSupplyReady = store ~= nil and session.canSave == true and not session.saveSuperseded
			and S.Econ.firstSupplyLimit ~= nil and S.Econ.settleFirstSupply ~= nil
		local old = session.state
		if old and payload.restart == true and S.State.campaignKey(old) == session.savedCampaign then
			session.farmRestart = { from = session.savedCampaign, to = S.State.campaignKey(newState) }
		end
		newState._farmOperatorReady = store ~= nil and session.canSave == true
		session.state = newState
		script:SetAttribute("MareAssetPort_" .. player.UserId, newState.portId)
		queueCaptainAppearance(player, player.Character)
		session.dirty = true
		return reply(session.state, true, string.format("%d년, %s에서 항해를 시작합니다!%s", S.State.year(newState), D.Ports.Ports[newState.portId].name, if newState.room then " (같이 하기: 시대가 현실 시간으로 흘러요)" else ""))
	end

	local state = session.state
	if not state then
		return { ok = false, message = "먼저 나라를 선택하세요", needsNewGame = true, room = S.Room.publicInfo() }
	end
	state._firstSupplyReady = store ~= nil and session.canSave == true and not session.saveSuperseded and not state._firstSupplyInvalid
		and S.Econ.firstSupplyLimit ~= nil and S.Econ.settleFirstSupply ~= nil
	if captureHandler then
		local canWrite = store ~= nil and session.canSave and not session.saving and not session.closing and session.inFlight == 1
			and session.savedCampaign == state.campaignId and session.marketSaveStamp ~= nil
			and (session.pendingSeaLifeCaptureSettlement ~= nil or not D.PlayerSnapshotGuard.hasUnfinishedReceipt(session))
		if not S.FisheryTracks.allowsOrdinary(state) then
			return { ok = false, message = "이 항로의 포획 흔적을 발견한 뒤 조업을 골라 주세요." }
		end
		local ok, success, message, capture = pcall(captureHandler, state, payload, ctx, canWrite)
		if not ok then
			warn("[Core] sea life capture error:", action, success)
			return { ok = false, message = "포획 요청을 확인하지 못했어요." }
		end
		return { ok = success, message = message or "", seaLifeCapture = capture }
	end
	if action == "CaptainPortraitChange" then
		local ok, message, changed = S.Intro.changePortrait(state, payload)
		if changed then
			session.dirty = true -- use the same protected snapshot/autosave as the original selection
			queueCaptainAppearance(player, player.Character)
		end
		if state.nationId == "japan" then
			print("[CaptainWear][Server] PORTRAIT_SELECTION", "version", game.PlaceVersion,
				"accepted", ok, "changed", changed == true, "portraitKey", state.captain.portrait)
		end
		return reply(state, ok, message)
	end
	if action == "SetCaptainRoomStyle" then
		-- Only the owner's established captain, exact free cosmetic keys, and the existing save.
		local function roomReply(ok, message)
			return { ok = ok, message = message, wardrobe = D.MareWardrobe.view(D.AssetIds, state.wardrobe, state.nationId == "spain" and state.portId == D.Ports.Nations.spain.startPort) }
		end
		local captain = state.captain
		local localFit = game.GameId == 0 and game:GetService("RunService"):IsStudio()
		if not captain or S.Intro.step(state) ~= "done" or not captain.portrait
			or (not session.canSave and not localFit) or session.saveSuperseded or session.closing then
			return roomReply(false, "저장할 수 있는 선장으로 접속한 뒤 선택해 주세요.")
		end
		local category = payload.category
		local field = D.MareWardrobe.roomField(category)
		local key = payload.key
		local choice = D.MareWardrobe.roomChoice(category, key)
		if not field or (category ~= "outfit" and not choice and key ~= "default") then
			return roomReply(false, "등록된 꾸미기만 선택할 수 있어요.")
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or not character.Parent or humanoid.RigType ~= Enum.HumanoidRigType.R15
			or character:GetAttribute("MareOfficialRigJoints") ~= 52 then
			return roomReply(false, "선장의 블록 몸체가 준비된 뒤 선택해 주세요.")
		end
		if category == "beard" and key ~= "default" and character:GetAttribute("CaptainResolvedGender") == "female" then
			return roomReply(false, "여성 선장은 수염을 고를 수 없어요.")
		end
		local wardrobe = state.wardrobe or { owned = {} }
		if category == "outfit" then
			local style = D.MareWardrobe.SevilleDoublet
			if state.nationId ~= "spain" or state.portId ~= D.Ports.Nations.spain.startPort then
				return roomReply(false, "세비야 선장실에서 고를 수 있는 지역 복장이에요.")
			end
			if key ~= "default" then
				if key ~= style.key or D.MareWardrobe.selected(wardrobe)
					or character:GetAttribute("CaptainSevilleV33Pilot") ~= true then
					return roomReply(false, "기본 지역 복장으로 돌아간 뒤 선택해 주세요.")
				end
				local shelf = ReplicatedStorage:FindFirstChild("MareAssets")
				local people = shelf and shelf:FindFirstChild("People")
				local original = people and people:FindFirstChild(style.source)
				if D.AssetIds["People/" .. style.source] ~= style.asset or not original or not original:IsA("Model") then
					return roomReply(false, "등록 복장이 아직 준비되지 않았어요.")
				end
			end
			local before = wardrobe.roomOutfit
			local previousStyle = character:GetAttribute("MareSevilleOutfitStyle")
			local desired = if key == "default" then nil else style.key
			state.wardrobe = wardrobe
			wardrobe.roomOutfit = desired or D.MareWardrobe.SevilleBaseStyle
			-- The existing client fitter replaces only the regional garment after readiness checks.
			character:SetAttribute("MareSevilleOutfitStyle", desired)
			if player.Character ~= character then
				wardrobe.roomOutfit = before
				character:SetAttribute("MareSevilleOutfitStyle", previousStyle)
				return roomReply(false, "선장이 다시 나타난 뒤 선택해 주세요.")
			end
			if session.canSave and before ~= wardrobe.roomOutfit then session.dirty = true end
			return roomReply(true, if desired then "복장 스타일을 골랐어요. 불러오지 못하면 기본 복장을 유지해요." else "기본 지역 복장으로 돌아가요.")
		end
		if category == "outfitDye" then
			-- [예복 염색] 예복 겉감만. 입은 예복이 있으면 다시 입혀 실제 색 속성을 확인한 뒤 저장한다.
			local old = wardrobe.roomOutfitDye
			state.wardrobe = wardrobe
			wardrobe.roomOutfitDye = choice and choice.key or nil
			local wearing = D.MareWardrobe.selected(wardrobe)
			if wearing then
				local ok = pcall(applyCaptainAppearance, player, character, true)
				local outfit = character:FindFirstChild("CaptainOutfit")
				if not ok or not outfit or (outfit:GetAttribute("MareOutfitDye") or "") ~= (wardrobe.roomOutfitDye or "") then
					wardrobe.roomOutfitDye = old
					pcall(applyCaptainAppearance, player, character, true)
					return roomReply(false, "예복 색을 확인하지 못해 이전 색을 유지했어요.")
				end
			end
			if session.canSave and old ~= wardrobe.roomOutfitDye then session.dirty = true end
			return roomReply(true, if not choice then "예복을 원래 색으로 돌렸어요."
				elseif wearing then choice.name .. "으로 물들였어요." else choice.name .. " 색을 저장했어요. 예복을 입으면 이 색으로 보여요.")
		end
		if category == "hairColor" then
			-- [선장실 염색] 공용 헤어·수염에만 곱하는 색. 착용 중인 실물에 실제로 다시 붙었는지 확인한 뒤 저장한다.
			local old = wardrobe.roomHairColor
			state.wardrobe = wardrobe
			wardrobe.roomHairColor = choice and choice.key or nil
			local ok = pcall(applyCaptainAppearance, player, character, true)
			local dyeKey = D.MareWardrobe.dyeRuntime({}, wardrobe).dyeKey
			local function dyed(category2, field2)
				local item = D.MareWardrobe.roomChoice(category2, wardrobe[field2])
				if not item then return true end
				local piece = character:FindFirstChild(D.MareWardrobe.roomSlotName(item))
				return D.MareWardrobe.roomModelMounted(piece, character, D.AssetIds, item, dyeKey)
			end
			if not ok or not dyed("hair", "roomHair") or not dyed("beard", "roomBeard") then
				wardrobe.roomHairColor = old
				pcall(applyCaptainAppearance, player, character, true)
				return roomReply(false, "염색을 확인하지 못해 이전 색을 유지했어요.")
			end
			if session.canSave and old ~= wardrobe.roomHairColor then session.dirty = true end
			local hasStyle = wardrobe.roomHair or wardrobe.roomBeard
			return roomReply(true, if not choice then "원래 머리색으로 돌아갔어요."
				elseif hasStyle then choice.name .. "으로 염색했어요."
				else choice.name .. " 색을 저장했어요. 공용 헤어·수염을 고르면 이 색으로 보여요.")
		end
		local other = D.MareWardrobe.roomChoice("sharedAccessory", wardrobe.roomAccessory)
		if choice and ((category == "hair" and other and other.slot == "hat")
			or (choice.slot == "hat" and wardrobe.roomHair)) then
			return roomReply(false, "머리 장신구와 공용 헤어는 하나씩만 착용할 수 있어요.")
		end
		local old = wardrobe[field]
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		if choice and not D.MareWardrobe.roomSource(library and library:FindFirstChild("People"), D.AssetIds, choice.key) then
			return roomReply(false, "아직 실제 모델을 불러오지 못했어요.")
		end
		state.wardrobe = wardrobe
		wardrobe[field] = choice and choice.key or nil
		local ok = pcall(applyCaptainAppearance, player, character, true)
		local function hasChoice(item)
			local piece = character:FindFirstChild(D.MareWardrobe.roomSlotName(item))
			return D.MareWardrobe.roomModelMounted(piece, character, D.AssetIds, item)
		end
		local previous = D.MareWardrobe.roomChoice(category, old)
		if not ok or (choice and not hasChoice(choice)) or (not choice and previous and hasChoice(previous)) then
			wardrobe[field] = old
			pcall(applyCaptainAppearance, player, character, true)
			return roomReply(false, "부착을 확인하지 못해 이전 선택을 유지했어요.")
		end
		if session.canSave and old ~= wardrobe[field] then session.dirty = true end
		if not session.canSave then
			return roomReply(true, if choice then "이 테스트에서만 착용했어요. 저장하지 않았어요." else "이 테스트의 기본 외형으로 돌아갔어요.")
		end
		return roomReply(true, if choice then "착용했어요." else "기본 외형으로 돌아갔어요.")
	end
	if action == "SetBundledAccessoryVisible" then
		-- This sets visibility for the one existing accessory, not a new equip grant.
		local bundled = D.MareWardrobe.bundledAccessory(D.AssetIds, state.wardrobe, state.nationId)
		local function accessoryReply(success, message)
			return { ok = success, message = message,
				wardrobeAccessory = D.MareWardrobe.bundledAccessory(D.AssetIds, state.wardrobe, state.nationId) }
		end
		if not bundled or type(payload.visible) ~= "boolean" then return accessoryReply(false, "선택할 수 있는 기본 장신구가 없어요.") end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or not character.Parent or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
			return accessoryReply(false, "선장이 나타난 뒤 다시 선택해 주세요.")
		end
		local function mounted()
			local slot = character:FindFirstChild("CaptainAccessory")
			local sourceId = D.AssetIds[bundled.assetKey]
			local nativeId = D.AssetIds["People/" .. bundled.slotKey]
			local liveId = slot and slot:GetAttribute("RegisteredAssetId")
			return if slot and slot:GetAttribute("MareCaptainSlot") == true and slot:GetAttribute("CaptainSlotKey") == bundled.slotKey
				and liveId and (liveId == sourceId or liveId == nativeId) then slot else nil
		end
		if payload.visible and not bundled.hidden and mounted() then return accessoryReply(true, "기본 장신구가 표시 중이에요.") end
		if not payload.visible and bundled.hidden then return accessoryReply(true, "기본 장신구가 숨겨져 있어요.") end
		local live = mounted()
		if not payload.visible and not live then return accessoryReply(false, "등록 장신구의 장착을 확인한 뒤 다시 선택해 주세요.") end
		state.wardrobe = state.wardrobe or { owned = {} }
		if payload.visible then
			local portrait = state.captain and state.captain.portrait
			if type(portrait) ~= "string" or portrait == "" or not character:FindFirstChild("UpperTorso")
				or not character:FindFirstChild("LowerTorso") or not character:FindFirstChild("Head") then
				return accessoryReply(false, "선장이 나타난 뒤 다시 선택해 주세요.")
			end
			local previous = state.wardrobe.hiddenBundledNation
			state.wardrobe.hiddenBundledNation = nil
			character:SetAttribute("MareHiddenBundledAccessory", nil)
			-- The current registered accessory can be ready before the chosen coat.
			-- Fit only that slot over what is actually worn; do not replace other clothes.
			local ok = pcall(applyCaptainSeparateSlots, character, humanoid, state.nationId, nil,
				character:FindFirstChild("CaptainOutfit"), true)
			if not ok or player.Character ~= character or not mounted() then
				state.wardrobe.hiddenBundledNation = previous
				if character.Parent then
					character:SetAttribute("MareHiddenBundledAccessory", if previous == state.nationId then bundled.slotKey else nil)
				end
				return accessoryReply(false, "장신구가 아직 이 선장에게 장착되지 않았어요.")
			end
		else
			state.wardrobe.hiddenBundledNation = state.nationId
			character:SetAttribute("MareHiddenBundledAccessory", bundled.slotKey)
			live:Destroy()
		end
		session.dirty = true
		return accessoryReply(true, if payload.visible then "기본 장신구를 표시했어요." else "기본 장신구를 숨겼어요.")
	end

	if action == "EquipWardrobe" then
		-- Own cosmetics only. Never call the normal action reward hook, the
		-- market, gear, checkout or any entitlement grant from this route.
		local function wardrobeReply(success, message)
			-- The general reply() advances markets, diplomacy and pending scenes.
			-- A wearable operation returns only the owner-safe cosmetic snapshot.
			return { ok = success, message = message, wardrobe = D.MareWardrobe.view(D.AssetIds, state.wardrobe, state.nationId == "spain" and state.portId == D.Ports.Nations.spain.startPort) }
		end
		local id = type(payload) == "table" and payload.id or nil
		local granted
		state.wardrobe, granted = D.MareWardrobe.grantEarned(state.wardrobe, state.fame)
		if granted and session.canSave then session.dirty = true end
		local ok, reason = D.MareWardrobe.requireOwned(state.wardrobe, id, D.AssetIds)
		if not ok then return wardrobeReply(false, reason) end
		local before = state.wardrobe and state.wardrobe.equipped or nil
		local desired = if id == "default" then nil else id
		if desired and not player.Character then return wardrobeReply(false, "선장이 나타난 뒤 다시 입어 주세요.") end
		state.wardrobe = state.wardrobe or { owned = {} }
		state.wardrobe.equipped = desired
		local fitted = pcall(applyCaptainAppearance, player, player.Character, true)
		if desired and (not fitted or not player.Character or player.Character:GetAttribute("MareWardrobeEquipped") ~= desired) then
			state.wardrobe.equipped = before
			if player.Character then queueCaptainAppearance(player, player.Character) end
			return wardrobeReply(false, "등록 의상이 아직 이 선장에게 준비되지 않았어요.")
		end
		if before ~= desired then session.dirty = true end
		return wardrobeReply(true, if desired then "의상을 입었어요." else "기본 선장 의상으로 돌아갔어요.")
	end
	-- Compact optional field game: no standard quest/economy/reward pipeline per tile.
	if action == "MineralDiscoveryInput" then
		local ok, success, note, changed = pcall(S.MineralDiscovery.input, state, payload, ctx)
		if ok and changed then session.dirty = true end
		return { ok = ok and success == true, message = if ok then note else "발굴을 이어가지 못했어요.",
			mineralSync = true, mineralPort = state.portId, mineralDiscovery = S.MineralDiscovery.view(state, ctx),
			stockholmIronEpisode = S.Quest.stockholmIronView(state,ctx) }
	end
	S.Room.sync(state)
	state._marketOperatorReady = store ~= nil and session.canSave == true and session.marketSaveStamp ~= nil
		and not state._marketOperatorInvalid
	if S.WorkshopOperator.handlers[action] then return processWorkshopOperator(player, session, action, payload) end
	if action == "MarketOperatorPermitStart" then
		-- Permit audience is session-only; the Open choice below is the durable grant.
		if session.saving or session.pendingMarketOperator or state.pendingBattle or (session.inFlight or 0) > 1 then
			return { ok = false, message = "현재 거래소 심사를 받을 수 없어요." }
		end
		local ok, note = S.MarketOperator.handlers[action](state, payload, ctx)
		return { ok = ok, message = note, view = S.View.build(state, ctx) }
	end
	if S.FarmOperations.actions[action] then return processFarmOperations(player, session, action, payload) end
	if S.MarketOperator.handlers[action] then return processMarketOperator(player, session, action, payload) end
	if S.TavernKitchen.actions[action] then
		return processTavernKitchen(player,session,state,action,payload)
	end
	if action=="Claim" and payload.questId=="q_tavern_amsterdam_first_order" then S.Quest.recordTavernGuest(state) end

	if action == "RoyalGrantClaim" then
		return claimRoyalGrant(player, session, state, payload.year)
	end
	-- [조업 갑판] start: 물고기 떼 토큰 / finish: 그물질 검증 → 생선 + 지역 귀한 해산물. 생활 기록(잡기)에 잡힌다(LifeLog DeckFish).
	if action == "DeckFishing" then
		local LF = D.LifeFish
		local port = D.Ports.Ports[state.portId]
		if not port or state.pendingBattle or type(payload) ~= "table" then return reply(state, false, "항구 부두에서 어선을 탈 수 있어요.") end
		if payload.verb == "start" then
			local rec = state.stats.deckFishing
			if type(rec) ~= "table" or rec.day ~= (state.day or 0) then rec = { day = state.day or 0, n = 0 } end
			if rec.n >= LF.PER_DAY then return reply(state, false, "오늘은 물때가 끝났어요. 하루 지나면 다시 나갈 수 있어요.") end
			rec.n += 1
			state.stats.deckFishing = rec
			local seaName, kinds = LF.seaFor(port.lat or 0, port.lon or 0)
			local seed = math.floor((os.clock() * 1000) % 1e6) + (state.day or 0) * 7919
			local schools = LF.schools(seed)
			local token = HttpService:GenerateGUID(false)
			session.deckFishing = { token = token, started = os.clock(), schools = schools, rareRoll = (seed % 100) }
			session.dirty = true
			local r = reply(state, true, nil)
			r.fishing = { token = token, sea = seaName, kinds = kinds, schools = schools, duration = LF.DURATION }
			return r
		end
		if payload.verb == "finish" then
			local fs = session.deckFishing
			if not fs or payload.token ~= fs.token then return reply(state, false, "조업 기록이 맞지 않아요.") end
			session.deckFishing = nil
			local elapsed = math.min(os.clock() - fs.started, LF.DURATION + 15)
			local fish, hauls = LF.validate(fs.schools, payload.hauls, elapsed)
			local _, _, rareGood, rareChance = LF.seaFor(port.lat or 0, port.lon or 0)
			local got = {}
			local function put(goodId, n)
				local free = math.max(0, S.State.cargoCapacity(state) - S.State.cargoUsed(state))
				local k = math.min(n, free)
				if k > 0 and D.Ports.Goods[goodId] then
					local old = state.cargo[goodId] or 0
					state.basis[goodId] = ((state.basis[goodId] or 0) * old) / (old + k)
					state.cargo[goodId] = old + k
					table.insert(got, D.Ports.Goods[goodId].name .. " " .. k)
				end
				return n - k
			end
			local lost = if fish > 0 then put("fish", fish) else 0
			if rareGood and hauls >= 3 and fs.rareRoll < rareChance * 2 then lost += put(rareGood, 1) end
			session.dirty = true
			local msg = if hauls == 0 then "빈 그물이다. 새 떼가 모이는 곳을 노려 보자."
				else string.format("그물질 %d번 · %s", hauls, if #got > 0 then table.concat(got, ", ") else "화물칸이 가득 찼다")
			if lost > 0 then msg ..= string.format(" (화물칸이 모자라 %d마리는 바다로 돌려보냈다)", lost) end
			local r = reply(state, true, msg)
			r.fishResult = { hauls = hauls, goods = got }
			return r
		end
		return reply(state, false, "잘못된 조업 요청이에요.")
	end
	-- [사냥 사격] start: 등장 목록 토큰 / finish: 명중 검증 → 가죽·털·보급품. 이름이 LandHunt 로 시작해 생활 기록(사냥)에 잡힌다.
	if action == "LandHuntShoot" then
		local LH = D.LifeHunt
		local port = D.Ports.Ports[state.portId]
		if not port or state.pendingBattle or type(payload) ~= "table" then return reply(state, false, "항구에서 사냥터로 나갈 수 있어요.") end
		if payload.verb == "start" then
			local rec = state.stats.huntShoot
			if type(rec) ~= "table" or rec.day ~= (state.day or 0) then rec = { day = state.day or 0, n = 0 } end
			if rec.n >= LH.PER_DAY then return reply(state, false, "오늘은 사냥터가 조용해요. 하루 지나면 다시 짐승이 돌아와요.") end
			rec.n += 1
			state.stats.huntShoot = rec
			local groundName, common, rare = LH.groundFor(port.lat or 0, port.lon or 0, state.portId)
			local seed = math.floor((os.clock() * 1000) % 1e6) + (state.day or 0) * 7919
			local spawns = LH.spawnList(seed, common, rare)
			local token = HttpService:GenerateGUID(false)
			session.huntShoot = { token = token, started = os.clock(), spawns = spawns }
			session.dirty = true
			local r = reply(state, true, nil)
			r.hunt = { token = token, ground = groundName, spawns = spawns, duration = LH.DURATION }
			return r
		end
		if payload.verb == "finish" then
			local hs = session.huntShoot
			if not hs or payload.token ~= hs.token then return reply(state, false, "사냥 기록이 맞지 않아요.") end
			session.huntShoot = nil
			local elapsed = math.min(os.clock() - hs.started, LH.DURATION + 15)
			local valid = LH.validate(hs.spawns, payload.kills, elapsed)
			local goods, food = LH.loot(valid)
			local got, lost = {}, 0
			for goodId, n in goods do
				local free = math.max(0, S.State.cargoCapacity(state) - S.State.cargoUsed(state))
				local put = math.min(n, free)
				lost += n - put
				if put > 0 and D.Ports.Goods[goodId] then
					local old = state.cargo[goodId] or 0
					state.basis[goodId] = ((state.basis[goodId] or 0) * old) / (old + put)
					state.cargo[goodId] = old + put
					table.insert(got, D.Ports.Goods[goodId].name .. " " .. put)
				end
			end
			if food > 0 then state.ship.supplies = math.min(S.State.maxSupplies(), (state.ship.supplies or 0) + food) end
			-- 새만 잡아 화물이 안 늘어도 사냥 기록은 남긴다 (화물 증가분은 invokeTracked 가 따로 센다)
			if #valid > 0 and #got == 0 and D.LifeLog then D.LifeLog.record(state.stats, "hunt", "game", #valid) end
			-- [요리 개발] 직접 잡은 종 기록(사냥 고기 재료·귀한 사냥 기록). 종 id 는 서버가 만든 spawns 에서만 온다.
			if #valid > 0 then
				local hunted = (state.stats :: any).hunted or {}
				for _, k in valid do if type(k.id) == "string" then hunted[k.id] = math.min((hunted[k.id] or 0) + 1, 1e6) end end
				(state.stats :: any).hunted = hunted
			end
			session.dirty = true
			local msg = if #valid == 0 then "빈손으로 돌아왔다. 바람을 등지고 천천히 다가가 보자."
				else string.format("사냥 성공 %d마리! %s%s", #valid, if #got > 0 then table.concat(got, ", ") .. " · " else "",
					if food > 0 then "고기로 보급품 +" .. food else "")
			if lost > 0 then msg ..= string.format(" (화물칸이 가득 차 %d개는 두고 왔다)", lost) end
			local r = reply(state, true, msg)
			r.huntResult = { kills = #valid, goods = got, food = food }
			return r
		end
		return reply(state, false, "잘못된 사냥 요청이에요.")
	end
	-- [첫 시작 드라마] 압류 장면의 선택을 저장하고 빚(30일)을 건다. 한 번만. 저장은 stats.drama(기존 stats 저장 경로).
	if action == "OpeningChoice" then
		if type(state.stats.drama) == "table" then return reply(state, true, nil) end
		local choice = if type(payload) == "table" and payload.choice == "who" then "who" else "repay"
		local spec = D.OpeningDrama and D.OpeningDrama.forNation(state.nationId) or { debt = 3000, days = 30 }
		state.stats.drama = { choice = choice, debt = spec.debt or 3000, deadlineDay = (state.day or 0) + (spec.days or 30),
			clues = if choice == "who" then 1 else 0, rival = if choice == "who" then -1 else 0, honor = if choice == "repay" then 1 else 0,
			creditorPort = state.portId, baseWins = tonumber(state.stats.battlesWon) or 0 }
		session.dirty = true
		return reply(state, true, if choice == "who" then "단서 하나: 라이벌의 붉은 닻 문양을 기억했다." else "빚을 갚겠다고 약속했다. 30일.")
	end
	-- [빚 30일 사건] 장면을 본 뒤 대기열에서 뺀다.
	if action == "OpeningEventSeen" then
		local dr = state.stats.drama
		if type(dr) == "table" and type(dr.pendingEvents) == "table" and type(payload) == "table" then
			for i, id in dr.pendingEvents do
				if id == payload.id then table.remove(dr.pendingEvents, i); session.dirty = true; break end
			end
		end
		return reply(state, true, nil)
	end
	-- 빚 갚기: 처음 출항한 항구(빚쟁이 항구)에서, 금화가 충분할 때.
	if action == "OpeningPayDebt" then
		local dr = state.stats.drama
		if type(dr) ~= "table" or dr.paid then return reply(state, false, "갚을 빚이 없어요.") end
		if state.portId ~= dr.creditorPort then return reply(state, false, "빚은 처음 떠난 항구의 빚쟁이에게 갚아야 해요.") end
		if (state.coins or 0) < (dr.debt or 0) then return reply(state, false, string.format("금화 %d이 필요해요.", dr.debt or 0)) end
		state.coins -= dr.debt
		dr.paid = true
		dr.paidDay = state.day or 0
		dr.late = dr.deadlineDay ~= nil and (state.day or 0) > dr.deadlineDay
		session.dirty = true
		return reply(state, true, if dr.late then "늦게나마 빚을 갚았다. 하지만 집은 이미 넘어갔다." else "빚을 갚았다! 빚쟁이의 얼굴이 굳는다. 장부 끝에 붉은 닻이 보였다.")
	end
	if action == "State" then
		local updated, note = settleFirstTechnologyResearch(player, session, state, nil, true)
		if session.pendingFirstResearchSettlement then return { ok = true, message = note } end
		return reply(updated, true, firstResearchNotice(session, note))
	end

	if Social[action] then
		local ok, success, message, extra = pcall(Social[action], player, state, payload)
		if not ok then
			warn("[Core] social error:", action, success)
			return reply(state, false, "오류가 발생했어요")
		end
		if success and (action == "MailSend" or action == "MailClaim" or action == "MarketPost" or action == "MarketBuy" or action == "MarketCancel") then
			session.dirty = true
		end
		local result = reply(state, success, message)
		if extra then
			for k, v in extra do
				result[k] = v
			end
		end
		return result
	end

	if action == "Ranking" then
		local result = reply(state, true, "")
		result.ranking = rankingList()
		return result
	end

	if action == "VoyageFisheryTrack" then
		local ok, success, message, tracks, entry, changed = pcall(S.FisheryTracks.input, state, payload, ctx)
		if ok and changed then session.dirty = true end
		return { ok = ok and success == true, message = if ok then message or "" else "흔적을 확인하지 못했어요.",
			fisheryTracks = if ok then tracks else nil, entry = if ok then entry else nil }
	end
	-- Hunting uses only the existing server-owned exact encounter/settlement contract.
	-- ctx.landHunt is intentionally absent until a verified private arena and durable provider exist.
	if action == "LandHunt" then
		if not ctx.landHunt or not S.LandHuntOperations then
			return {ok = false, message = "정확한 야생동물·사냥 현장 및 정산 연결을 기다리고 있어요."}
		end
		if not store or not session.canSave or session.saveSuperseded or session.saving or session.closing
			or session.inFlight ~= 1 or (not session.pendingLandHuntSettlement and D.PlayerSnapshotGuard.hasUnfinishedReceipt(session)) then
			return {ok = false, message = "사냥 결과의 저장을 확인할 수 없어요."}
		end
		if type(payload) == "table" and payload.verb == "status" then
			return reply(state, true, "")
		end
		local host = table.clone(ctx.landHunt)
		host.settleOnce = function(current, plan)
			if current ~= state or plan.disposition ~= "materials" then return nil end
			local pending = session.pendingLandHuntSettlement
			if not pending then
				local snapshot, entry = S.LandHuntMaterials.prepare(D, S, current, plan)
				if not snapshot then return entry end -- exact already-durable receipt or nil
				pending = {snapshot = snapshot, entry = entry}
				session.pendingLandHuntSettlement = pending
			elseif pending.entry.captureId ~= plan.captureId then return nil end
			session.saving = true
			local written, stored = pcall(writePlayerSnapshot, player, session, pending.snapshot, nil, nil, nil, nil, nil,
				{landHunt = pending.entry})
			session.saving = false
			local receipt = written and S.LandHuntMaterials.confirm(D, stored, pending.entry)
			if not receipt or sessions[player] ~= session then return nil end
			current.cargo, current.basis = table.clone(stored.cargo), table.clone(stored.basis)
			current.stats.landHuntReceipts = S.LandHuntMaterials.restore(D, stored.stats.landHuntReceipts, current.campaignId)
			session.pendingLandHuntSettlement = nil
			session.dirty = false
			return receipt
		end
		-- No direct client reward claim: only the contract can invoke the above settlement
		-- after obtaining a matching provider-owned encounter result.
		local ok, success, receipt = pcall(S.LandHuntOperations.input, state, payload, host)
		if not ok then warn("[Core] land hunt provider:", success) end
		local response = reply(state, ok and success == true,
			if not ok then "사냥 현장을 확인하지 못했어요." elseif not success then
			"사냥을 진행할 수 없어요 · " .. tostring(receipt) else "사냥 진행 상태를 확인했어요.")
		response.landHuntReceipt = if ok and success then receipt else nil
		return response
	end
	-- Optional land tracks do not run the generic quest/economy/save action loop.
	if action == "FieldWildlifeDecision" then
		local ok, success, message, selected = pcall(S.FieldWildlifeTracks.decide, state, payload, ctx)
		return { ok = ok and success == true, message = if ok then message or "" else "지상 흔적을 확인하지 못했어요.",
			fieldWildlifeTrack = if ok then selected else nil }
	end
	local handler = handlers[action]
	if not handler then
		return reply(state, false, "알 수 없는 요청")
	end

	-- Observation is transient, has no reward and does not run quest/market/save on each input.
	if action == "VoyageRareObservation" then
		local ok, success, message, observation = pcall(handler, state, payload, ctx)
		return { ok = ok and success == true, message = if ok then message or "" else "관찰을 이어가지 못했어요.", observation = if ok then observation else nil }
	end
	local previousCheckpoint = if action == "FieldCheckpoint" then state.stats.fieldCheckpoint else nil
	local questEvidence=S.Quest.actionEvidence(state,action)
	local ok, success, message, fieldRunId, fieldEncounter = pcall(handler, state, payload, ctx)
	if not ok then
		warn("[Core] handler error:", action, success)
		return reply(state, false, "오류가 발생했어요")
	end
	if action == "Sail" and success then
		local quietObservation = state.voyageEvent and state.voyageEvent.rareObservation ~= nil
		local canPrepare = payload.fishSchool == true and not quietObservation and S.FisheryTracks.allowOrdinaryPreparation(state)
		local captureOk, captureError = pcall(S.SeaLifeCapture.noteSail, state, ctx.seaLifeCapture, canPrepare)
		if captureOk then S.FisheryTracks.includeOrdinary(state, ctx)
		else warn("[Core] sea life offer skipped:", captureError) end
	end
	if action == "VoyageFishSchool" then
		-- Small scene input receipt only: do not rerender the harbor or run world
		-- ticks every time a player clears a lead, cast or recall stage.
		if success then session.dirty = true end
		local school = state.voyageEvent and state.voyageEvent.school
		return { ok = success, message = message or "", school = if school and school.id == payload.id then school else nil }
	end
	if action == "HaggleBoardInput" then
		return { ok = success, message = message or "", board = fieldRunId }
	end
	if action == "HaggleStairInput" then
		return { ok = success, message = message or "", stairs = fieldRunId }
	end
	if action == "HaggleCaptureInput" then
		return { ok = success, message = message or "", capture = fieldRunId }
	end
	if action == "HaggleRhythmInput" then
		-- 기존 원격 호출·속도 제한 사용. 입력마다 전체 시장 스냅샷이나 저장·퀘스트 갱신을 만들지 않는다.
		return { ok = success, message = message or "", rhythm = fieldRunId }
	end
	if action == "FieldCheckpoint" then
		-- 같은 단계의 재전송은 기존 서버 기록을 확인할 뿐, 추가 저장을 예약하지 않는다.
		if success and state.stats.fieldCheckpoint ~= previousCheckpoint then session.dirty = true end
		if success and fieldRunId == true then session.dirty = true end -- 왕궁 의뢰는 검증된 첫 현장 행동에서만 일지에 생성한다.
		return { ok = success, message = message or "" } -- 기존 자동저장만 사용, 보상/세계 틱을 단계마다 실행하지 않음
	end
	if success then
		-- [자산 우선순위] 서버가 확정한 항구 이동만 반영한다. 저장·원격 요청 계약은 그대로다.
		local portAttribute = "MareAssetPort_" .. player.UserId
		if script:GetAttribute(portAttribute) ~= state.portId then
			state._marketOperatorAudience = nil
			script:SetAttribute(portAttribute, state.portId)
			if sevilleV37RuntimePlace() and state.nationId == "spain" and player.Character then
				queueCaptainAppearance(player, player.Character)
			end
		end
		-- [숙련 입장] 임시 입장 확인은 영구 상태를 바꾸지 않아 저장하지 않는다.
		if action ~= "FieldPracticeBegin" then
			session.dirty = true -- 저장은 자동저장 루프가 모아서 한다 (응답을 막지 않는다)
		end
		if action == "IntroPortrait" then queueCaptainAppearance(player, player.Character) end
		-- 탐험·전투·연구 등으로 퀘스트 조건을 채우면 바로 알려 준다
		local extra = {}
		if QUEST_WATCH[action] then
			S.Quest.autoDeliver(state, extra)
		end
		-- A genuine successful action may complete eligible progress; requests
		-- that only display content do not create quest state or rewards.
		S.Quest.autoReport(state,extra,action,questEvidence)
		if action ~= "FieldPracticeBegin" then S.Facility.courtInviteNew(state, extra) end -- eligibility notice, not a reward or an accepted quest
		if action == "StudyKnowledgeCard" then
			local link = D.FirstTechnologyResearch.ByStudy[payload.cardId]
			if link then
				local note
				state, note = settleFirstTechnologyResearch(player, session, state, link.techId, true)
				if note ~= "" then table.insert(extra, note) end
			end
		end
		if #extra > 0 then
			message = (message and message ~= "" and (message .. "\n") or "") .. table.concat(extra, "\n")
		end
	end
	-- 저장 응답이 모호할 때는 다음 장부 확인 전까지 틱이 지갑/진도를 바꾸지 않는다.
	local response = if session.pendingFirstResearchSettlement then { ok = success, message = message or "" }
		else reply(state, success, firstResearchNotice(session, message))
	if action == "FieldPracticeBegin" and success then
		response.fieldRunId = fieldRunId
		response.fieldEncounter = fieldEncounter
	elseif action == "CardTavern" and success and fieldRunId then
		-- 새 결제 응답에만 토큰이 있다. 저장된 상자 다시 열기/중복 주문에는 연출하지 않는다.
		response.cardBoxOpenedToken = fieldRunId
	elseif action == "GearBoxOpen" and success and fieldRunId then
		response.itemBoxOpenedToken = fieldRunId
	end
	return response
end
-- 이미 시작된 액션이 진행 중일 때 후원 저장 스냅샷을 고정하지 않는다.
local LifeLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LifeLog"))
local function invokeTracked(player, action, payload)
	local session = sessions[player]
	if not session then return onInvoke(player, action, payload) end
	session.firstResearchActiveCalls = (session.firstResearchActiveCalls or 0) + 1
	session.inFlight = (session.inFlight or 0) + 1
	-- [생활 콘텐츠 기록] 사냥·잡기·농장·공방 행동 전후의 실제 화물 증가만 직접 활동으로 센다(퀘스트 진행용).
	local lifeKind = type(action) == "string" and LifeLog.kindForAction(action,
		S.FarmOperations.actions[action] ~= nil, S.WorkshopOperator.handlers[action] ~= nil,
		S.SeaLifeCapture.handlers[action] ~= nil) or nil
	local before = lifeKind and session.state and session.state.cargo and table.clone(session.state.cargo) or nil
	local ok, result = pcall(onInvoke, player, action, payload)
	session.inFlight -= 1
	session.firstResearchActiveCalls -= 1
	if not ok then error(result, 0) end
	if before and type(result) == "table" and result.ok ~= false and session.state and session.state.cargo and session.state.stats then
		pcall(LifeLog.recordCargoGain, session.state.stats, lifeKind, before, session.state.cargo)
		-- [생활 디테일] 첫 기록·도구 손때·계절/날씨 손맛을 결과 문구 아래에 붙인다(보상 불변).
		local st = session.state
		local okN, notes = pcall(function()
			local w = D.Voyage.weather(st.day or 0, st.portId or "")
			return D.LifeDetail.noteGains(st.stats, lifeKind, before, st.cargo, st.day, w and w.id, D.Ports.Goods)
		end)
		if okN and type(notes) == "table" and #notes > 0 then
			result.lifeNotes = notes
			if type(result.message) == "string" then result.message = result.message .. "\n" .. table.concat(notes, "\n") end
		end
	end
	return result
end
remote.OnServerInvoke = invokeTracked
ReplicatedStorage:SetAttribute("MareCoreStartStage", "remote-ready")

-- Studio 전용: 자동 점검(StudioQA)이 같은 서버 함수를 호출할 수 있게 하는 통로. 라이브 서버에는 만들지 않는다.
if game:GetService("RunService"):IsStudio() then
	local qa = Instance.new("BindableFunction")
	qa.Name = "StudioQAInvoke"
	local function qaInvoke(player, action, payload)
		local session = sessions[player]
		if session then
			session.lastAction = -100 -- 점검은 요청 간격 제한을 받지 않는다
			if action == "QAKnowledge" and session.state then
				-- 개발 캡처용: 지식 트리·학술 행사 화면을 채워서 보여 주기 위한 상태 (Studio 전용)
				local st = session.state
				st.coins, st.fame = 1e9, math.max(st.fame or 0, 1000)
				st.portId = "london"
				script:SetAttribute("MareAssetPort_" .. player.UserId, st.portId)
				st.harbor.london = 99999
				st.reported = st.reported or {}
				for _, id in { "phi_skepticism", "phi_atomism", "phi_utopia", "phi_rationalism", "phi_empiricism", "phy_buoyancy", "phy_lever", "phy_pendulum", "phy_barometer", "phy_refraction", "ast_polaris", "ast_orion", "chem_dye", "chem_indigo", "geo_trade_winds", "nav_compass_rose" } do
					st.discovered[id] = true
					st.reported[id] = true
				end
				for _, id in { "bot_herbarium", "art_oil_painting", "med_anatomy", "nav_cross_staff" } do
					st.discovered[id] = true
				end
				st.portTech = { london = { physics = 20, art = 7 } }
				st.cargo.indigo = 6
				return { ok = true, message = "knowledge staged" }
			end
			if action == "QAOriginStage" and session.state then
				-- 개발 캡처용: 서막을 마친 상태 + 출신 지정(출신 이야기·저널 촬영, Studio 전용)
				local st = session.state
				local origin = type(payload) == "table" and payload.origin or "merchant"
				st.origin = origin
				for i = 1, 4 do st.quests.done["pr_" .. tostring(st.nationId) .. "_" .. i] = true end
				st.coins = math.max(st.coins or 0, 50000)
				return { ok = true, message = "origin staged " .. tostring(origin) }
			end
			if action == "QAGrant" and session.state then
				session.state.coins = 1e9
				session.state.fame = math.max(session.state.fame or 0, 1000)
				return { ok = true, message = "granted" }
			end
		end
		return invokeTracked(player, action, payload)
	end
	qa.OnInvoke = qaInvoke
	qa.Parent = game:GetService("ServerStorage")
	-- Studio 녹화가 플레이 서버에 직접 닿지 않을 때(PLAYSERVER unreachable)도 클라이언트에서 QA 준비를 부를 수 있게 한다(Studio 전용).
	remote.OnServerInvoke = function(player, action, payload)
		if type(action) == "string" and string.sub(action, 1, 2) == "QA" then
			return qaInvoke(player, action, payload)
		end
		return invokeTracked(player, action, payload)
	end
end

local function startPlayerSession(player)
	-- Custom StarterCharacter may not fire CharacterAppearanceLoaded. Use CharacterAdded for both,
	-- then wait a bounded time for the current R15 joints/approved originals, regardless of attribute timing.
	player.CharacterAdded:Connect(function(character)
		queueCaptainAppearance(player,character)
	end)
	player.CharacterAppearanceLoaded:Connect(function(character)
		queueCaptainAppearance(player,character)
	end)
	player.CharacterRemoving:Connect(function(character)
		captainAppearanceQueue.cancel(player,character)
	end)
	task.spawn(loadSession, player)
end
Players.PlayerAdded:Connect(startPlayerSession)
for _, player in Players:GetPlayers() do startPlayerSession(player) end

-- 선장 의상은 전체 항구/선박 로딩 종료까지 기다리지 않고 기존 People 선반에 입고되는 순간 적용한다.
do
	local people = ReplicatedStorage:WaitForChild("MareAssets"):WaitForChild("People")
	people.ChildAdded:Connect(function(asset)
		local assetName = asset.Name
		if not D.AssetIds["People/" .. assetName] then return end
		if not (assetName:match("^captain_") or assetName:match("^outfit_captain_") or assetName:match("^hair_")
			or assetName:match("^acc_") or assetName:match("^cc0_")) then return end
		for player, session in sessions do
			local state = session.state
			local nation = state and state.nationId
			if not nation or not player.Character then continue end
			local family = ({ korea = "joseon", china = "ming", japan = "edo" })[nation]
			if player.Character:GetAttribute("MareSharedHairKey") == assetName
				or player.Character:GetAttribute("MareRequestedHairKey") == assetName
				or (state.wardrobe and (state.wardrobe.roomHair == assetName or state.wardrobe.roomBeard == assetName or state.wardrobe.roomAccessory == assetName))
				or D.MareWardrobe.matchesAsset(state.wardrobe and state.wardrobe.equipped, assetName)
				or assetName == "outfit_captain_" .. nation or assetName == "captain_source_" .. nation
				or assetName == "captain_source_" .. nation .. "_skin_m" or assetName == "captain_source_" .. nation .. "_skin_f"
				or assetName == "captain_source_" .. nation .. "_skin2_m" or assetName == "captain_source_" .. nation .. "_skin2_f"
				or assetName == "captain_source_" .. nation .. "_skin3_m" or assetName == "captain_source_" .. nation .. "_skin3_f"
				or (type(state.origin) == "string" and assetName == "captain_source_captain_job_" .. state.origin)
				or (state.origin == "clergy" and assetName:find("captain_source_captain_job_clergy_",1,true)==1)
				or (family and (assetName == "captain_source_" .. family .. "_m" or assetName == "captain_source_" .. family .. "_f"))
				or assetName:find("captain_" .. nation .. "_", 1, true) == 1
				or assetName:find("captain_source_captain_" .. nation .. "_", 1, true) == 1 then
				queueCaptainAppearance(player, player.Character)
			end
		end
	end)
end

ReplicatedStorage:GetAttributeChangedSignal("MareAssetsSettled"):Connect(function()
	if ReplicatedStorage:GetAttribute("MareAssetsSettled") then
		for _, player in Players:GetPlayers() do
			if player.Character then queueCaptainAppearance(player, player.Character) end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	captainAppearanceQueue.cancel(player)
	-- 마지막 이용자가 나가면 빈 서버가 종료되기 전에 세계경제 기록을 확정한다.
	local lastPlayer = true
	for other in sessions do
		if other ~= player then lastPlayer = false; break end
	end
	local session = sessions[player]
	if session then session.closing = true end
	if lastPlayer and session and session.state then
		S.Econ.sync(session.state, true)
	end
	saveSession(player, true)
	sessions[player] = nil
	script:SetAttribute("MareAssetPort_" .. player.UserId, nil)
end)

game:BindToClose(function()
	-- [영구 세계] 마지막 연구·교역이 5분 주기 저장 전에 유실되지 않게 1회 확정한다.
	local worldSaved = false
	for player, session in sessions do
		if not worldSaved and session.state then
			S.Econ.sync(session.state, true)
			worldSaved = true
		end
		saveSession(player, true)
	end
end)

-- 자동 저장
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player, session in sessions do
			local state = session.state
			if state and (state._scholarMailDirty or state._cityInvestmentDirty) then session.dirty = true end
			local awaiting = session.pendingFirstResearchSettlement
			local techId = state and D.FirstTechnologyResearch.pending(state, awaiting and awaiting.techId)
			local retryAt = techId and session.firstResearchRetry and session.firstResearchRetry[techId] or 0
			if session.pendingIndustry then
				if session.pendingIndustry.kind == "farm" and not session.saving and not session.closing and (session.inFlight or 0) == 0 then
					task.spawn(processFarmOperations, player, session)
				end
			elseif state and session.pendingWorkshopOperator and not session.saving and not session.closing and (session.inFlight or 0) == 0 then
				task.spawn(processWorkshopOperator, player, session)
			elseif techId and store and S.Econ.worldFirstDiscovery and session.canSave and not session.saveSuperseded and not session.pendingRoyalGrant
				and not (session.pendingMarketOperator or session.pendingTavernKitchen)
				and not state.pendingBattle and not session.saving and not session.closing
				and (session.firstResearchActiveCalls or 0) == 0 and os.clock() >= retryAt then
				task.spawn(function()
					local updated, note = settleFirstTechnologyResearch(player, session, state)
					if note ~= "" and not D.FirstTechnologyResearch.pending(updated, techId) and not session.saveSuperseded then
						session.firstResearchNotice = note
					end
				end)
			elseif state and not session.saving and not session.closing and (session.inFlight or 0) == 0
				and (session.pendingMarketOperator or (state._marketOperatorReady and S.MarketOperator.hasListings(state))) then
				task.spawn(function()
					processMarketOperator(player, session)
					if session.dirty and not session.pendingMarketOperator then saveSession(player) end
				end)
			elseif session.dirty and not session.saving and not session.closing then
				task.spawn(saveSession, player)
			end
		end
	end
end)

-- 항구 가격은 시간이 지나면 기준으로 돌아온다
task.spawn(function()
	while true do
		task.wait(MARKET_INTERVAL)
		market:recover(MARKET_INTERVAL)
	end
end)

-- 시장 사건 (풍년·흉작 등): 1분마다 갱신
task.spawn(function()
	local portIds, goodIds = {}, {}
	for id in D.Ports.Ports do
		table.insert(portIds, id)
	end
	for id, good in D.Ports.Goods do
		if not good.captureOnly then table.insert(goodIds, id) end
	end
	table.sort(portIds)
	table.sort(goodIds)
	while true do
		task.wait(60)
		market:tickEvents(ctx.rng, portIds, goodIds)
		-- [문명 경제시계] 기존 1분 세계 틱에서 실시간 도시 발전을 갱신한다.
		-- 플레이어 날짜·저장 키는 변경하지 않고 Econ.advance의 45일 상한을 재사용한다.
		for _, session in sessions do
			if session.state then
				S.Econ.advance(session.state)
				S.Econ.sync(session.state)
				break
			end
		end
	end
end)
