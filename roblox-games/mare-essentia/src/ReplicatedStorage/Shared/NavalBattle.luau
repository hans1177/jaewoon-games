--!nonstrict
-- 파일명: NavalBattle.luau
-- 해전 연출 (클라이언트 전용). 서버가 자동 해전을 계산한 뒤 돌려준 전투 기록(log)을
-- 두 배의 포격·접현 장면으로 다시 보여 준다. 결과는 서버가 이미 정했고, 이 장면은 보기용이다.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService") -- [해상 버튼] 교체/준비광 트윈도 기존 클라이언트 서비스만 사용한다.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
-- [모바일 입자 예산] 효과 밀도만 조절한다. 명중·사거리·재사용 대기시간은 변경하지 않는다.
local MOBILE_VFX = game:GetService("UserInputService").TouchEnabled
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
local OriginEmblems = require(script.Parent:WaitForChild("OriginEmblems"))
local MobileUI = require(script.Parent:WaitForChild("MobileUI"))
local NavalFeel = require(script.Parent:WaitForChild("NavalFeel"))
local GuiService = game:GetService("GuiService")
local CardArtModule = require(script.Parent:WaitForChild("CardArt"))
local CardArt = CardArtModule.Art
local Pose = require(script.Parent:WaitForChild("Pose"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local CardTheme = require(script.Parent:WaitForChild("CardTheme"))
local CardSymbols = require(script.Parent:WaitForChild("CardSymbols"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local playNavalSupportShipVFX = require(script.Parent:WaitForChild("NavalSupportShipVFX")).new(RunService, Vector3, CFrame, Color3, Enum, Instance)
local BossDefs = require(script.Parent:WaitForChild("Bosses"))
local SeaAreas = require(script.Parent:WaitForChild("SeaAreas"))
local NavalHullContact = require(script.Parent:WaitForChild("NavalHullContact"))
local ArenaProps = require(script.Parent:WaitForChild("NavalArenaProps"))
local NavalWeather = require(script.Parent:WaitForChild("NavalWeather"))
local VoyageWeather = require(script.Parent:WaitForChild("Voyage"))

local NavalBattle = {}
NavalBattle.ButtonFx = require(script.Parent:WaitForChild("BattleButtonFx"))

-- A shared shape with the field: primary, near defense/maneuver, special, then outer utility.
function NavalBattle.combatSlot(viewport, mobile, slot)
	local compact = mobile and (viewport.X < 520 or viewport.X <= viewport.Y)
	local short = mobile and not compact and viewport.Y < 330
	local size = if compact then MobileUI.AttackCompact elseif short then 60 elseif mobile then MobileUI.AttackNormal else 82
	local x, y = if compact then -112 elseif short then -60 elseif mobile then -66 else -88,
		if compact then -64 elseif short then -58 elseif mobile then -74 else -88
	local maneuver = if compact then MobileUI.DodgeCompact elseif short then 52 elseif mobile then MobileUI.DodgeNormal else 70
	local utility = if compact or short then 44 elseif mobile then 46 else 50
	local side = math.max(0, math.min(18, -x - math.ceil(maneuver * 0.57) - 5))
	local upper = y - math.ceil((size + 20) * 0.5 + maneuver * 0.5 + 8)
	if slot == 1 or slot == 2 then
		x, y = x + side, upper
	elseif slot == 3 then
		x, y = x - 42, upper - math.ceil((maneuver + utility) * 0.5 + 9)
	end
	return x, y, compact, short
end


-- Shared field party proportions; on narrow displays the existing center line has its own row.
local function navalPartyLayout(width, height, hasObjective, count)
	local compact = width < 720
	local short = height < 385
	local scale = if height < 250 then 0.70 elseif height < 500 then 0.76 else 0.82
	local x = MobileUI.BattleEdge + 7
	local step = math.clamp(math.floor((width - x - 12) / math.max(count, 1)), 54, 76)
	local tileW, tileH = math.round(56 * scale), math.round(80 * scale)
	local y = if not compact then 14 elseif hasObjective and not short then 114 else 38
	local captionY = y + tileH + 3
	local statusY = captionY + 20
	local adviceY = statusY + 37
	local partyRight = x + (count - 1) * step + step - 6
	local tightObjective = compact and short and hasObjective and width < 480
	local skipNaturalY = if tightObjective then adviceY + 64 else adviceY + 21
	local skipY = math.min(skipNaturalY, math.max(0, height - 48))
	return {
		x = x, y = y, tileW = tileW, tileH = tileH, step = step, captionY = captionY,
		statusY = statusY, adviceY = adviceY, partyRight = partyRight,
		hullWidth = if compact then 93 else 110,
		adviceWidth = math.min(270, math.max(76, (if width < 480 then width * 0.72 else width * 0.40) - x)),
		-- A very short landscape view cannot move the party below the centered objective.
		objectiveX = if compact and short and width >= 480 then partyRight + 10 elseif tightObjective and skipY < skipNaturalY then x + 64 else 10,
		objectiveY = if tightObjective then adviceY + 20 else 68,
		skipY = skipY,
	}
end

local ORIGIN = Vector3.new(6000, 0, 0)

-- 해상전투에서 사용하는 기존 등록 도감 이미지
local CARD_SEA = "CardArt/event_calm_seas"

-- 파일명: NavalBattle.luau / 해전 카드 원화 목록
-- 백과사전 화풍: 기존 등록 도판을 배경으로 사용하고, 역할과 맞는 승인된 모델·동작만 입힌다.
-- 묘사 대상이 없는 경우 임의 동물/문화권 복식/무기를 생성하지 않고 해당 해역 지도 도판을 쓴다.
-- 이 목록은 BoardingCards.luau 병종·특수 카드의 실제 id를 정확히 따라간다.
-- [오너 지시] 카드 원화 움직임(3D 모델 복제 연출)은 끈다. 추후 제작할 움직이는 원화로 교체할 때 다시 켠다.
local CARD_ART_MOTION = false
local CARD_STAGE = {
	swordsman = { art="CardArt/event_chart_north_sea", prop={"Naval","ship-pirate-small"}, motion="board", scene="소형 공격선 접현" },
	axeman = { art="CardArt/event_chart_west_europe", prop={"Naval","ship-pirate-medium"}, motion="board", scene="중형 공격선 돌격" },
	pikeman = { art="CardArt/event_chart_north_sea", prop={"Naval","ship-small"}, motion="board", scene="소형 범선 선수 돌진" },
	shieldman = { art="CardArt/event_chart_west_europe", prop={"Naval","ship-large"}, motion="guard", scene="대형 함선 방어" },
	boatswain = { art="CardArt/event_chart_world", prop={"Relics","rope-bundle-a"}, motion="command", scene="갑판장의 명령" },
	surgeon = { art="CardArt/event_chart_world", prop={"Cargo","mortar-pestle"}, motion="heal", scene="전장 치료소" },
	musketeer = { art="CardArt/event_chart_north_sea", prop={"Naval","ship-medium"}, motion="fire", scene="함포 엄호선" },
	sharpshooter = { art="CardArt/event_chart_mediterranean", prop={"Naval","ship-pirate-small"}, motion="aim", scene="소형선 정밀 사격" },
	scout = { art="CardArt/event_chart_world", prop={"Naval","boat-sail-a"}, motion="scout", scene="항로 정찰선" },
	gunner = { art="CardArt/event_chart_west_europe", prop={"Naval","cannon"}, motion="fire", scene="함포 발사" },
	swivel = { art="CardArt/event_chart_west_europe", prop={"Naval","cannon-mobile"}, motion="fire", scene="선회포 사격" },
	culverin = { art="CardArt/event_chart_west_europe", prop={"Naval","cannon"}, motion="fire", scene="장거리 함포" },
	hero_blade = { art="CardArt/event_chart_mediterranean", prop={"Naval","ship-pirate-large"}, motion="board", scene="기함 접현 작전" },
	hero_marksman = { art="CardArt/event_chart_north_sea", prop={"Naval","ship-large"}, motion="aim", scene="기함 사격 지휘" },
	hero_cannon = { art="CardArt/event_chart_west_europe", prop={"Naval","ship-large"}, motion="fire", scene="대형 함선 일제포격" },
	hero_spy = { art="CardArt/event_chart_caribbean", prop={"Naval","ship-pirate-small"}, motion="scout", scene="정찰선 비밀 항로" },
	hero_medic = { art="CardArt/event_chart_world", prop={"Cargo","mortar-pestle"}, motion="heal", scene="전장의 명의" },
	hero_captain = { art="CardArt/event_chart_world", prop={"Naval","ship-large"}, motion="command", scene="기함의 선장" },
	ironclad = { art="CardArt/event_chart_west_europe", prop={"Relics","shield-rectangle"}, motion="guard", scene="철갑 방어" },
	sniper = { art="CardArt/event_chart_west_europe", prop={"Naval","ship-small"}, motion="aim", scene="소형선 조준 사격" },
	-- 직접 제작한 고유 도판 5종. 3D 임의 모델 대신 원화 중심의 행동 장면으로 구분한다.
	-- Open Cloud 원화 등록 ID가 AssetIds에 있을 때만 전용 삽화를 사용한다.
	beast = { art="CardArt/event_uluru", newArt="CardArt/event_unit_beast", motion="pounce", scene="파도 헤치며 도약하는 호랑이" },
	-- 문화권별 실제 역할과 장비를 보존하고, 미확인 복식/3D 모델을 임의 대체하지 않는다.
	samurai = { art="CardArt/event_chart_east_asia", prop={"Relics","weapon-sword"}, motion="slash", scene="동아시아 검술" },
	firelance = { art="CardArt/event_chart_east_asia", newArt="CardArt/event_unit_firelance", motion="fire", scene="화창병의 화염 분출" },
	jaguar = { art="CardArt/event_chart_south_america", newArt="CardArt/event_unit_jaguar", motion="pounce", scene="흑요석 검의 재규어 전사" },
	janissary = { art="CardArt/event_chart_mediterranean", newArt="CardArt/event_unit_janissary", motion="aim", scene="오스만 예니체리의 일제 사격" },
	camel = { art="CardArt/event_chart_indian_ocean", newArt="CardArt/event_unit_camel", motion="gallop", scene="모래바람을 가르는 낙타 기병" },
	raider = { art="CardArt/event_chart_north_sea", prop={"Naval","ship-pirate-small"}, motion="board", scene="해상 습격대" },
	-- 특수 카드는 실제 규칙(날씨·소각·순풍·군기·회군)과 같은 사건으로 표현한다.
	scorch = { art="CardArt/event_harbor_fire", prop={"Naval","ship-wreck"}, motion="fire", scene="화염에 휩싸인 갑판" },
	fog = { art="CardArt/event_calm_seas", prop={"Naval","ship-small"}, motion="fog", scene="짙은 해무" },
	storm = { art="CardArt/event_storm", prop={"Naval","ship-pirate-medium"}, motion="storm", scene="거친 폭풍우" },
	melee_fog = { art="CardArt/event_hurricane", prop={"Naval","ship-pirate-small"}, motion="storm", scene="혼전과 시계 불량" },
	clear = { art="CardArt/event_calm_seas", prop={"Naval","boat-sail-a"}, motion="clear", scene="구름 걷힌 바다" },
	wind = { art="CardArt/event_calm_seas", prop={"Naval","boat-sail-b"}, motion="wind", scene="순풍을 받는 돛" },
	horn = { art="CardArt/event_royal_charter", prop={"Naval","flag-high"}, motion="command", scene="선단 군기 신호" },
	decoy = { art="CardArt/event_chart_north_sea", prop={"Naval","ship-pirate-small"}, motion="retreat", scene="후미에서 회군" },
}

-- [지역별 오브젝트 도판] 등록·승인된 개별 카드 그림을 우선하고, 없는 카드는 기존 도판을 보존한다.
local function cardArtworkKey(card)
	return CardArtModule.battleKey(card and card.id)
end

-- The regular encounter may show a contextual illustration; a deck face may not.
local function encounterArtworkKey(card)
	local key, state = cardArtworkKey(card)
	if key or state == "held" then return key, state end
	local spec = CARD_STAGE[card.id] or card.stage
	if not spec then return CARD_SEA end
	if spec.newArt and AssetIds[spec.newArt] then return spec.newArt end
	return spec.art or CARD_SEA
end

-- [카드 덱 표시] 기존 5개 지역 카드 ID만 읽어 테두리와 분류 표식을 구분한다.
local CARD_DECK = {
	eu = { ko = "유럽", en = "Europe", color = Color3.fromRGB(214, 174, 106) },
	ea = { ko = "동아시아", en = "East Asia", color = Color3.fromRGB(94, 192, 167) },
	me = { ko = "중동", en = "Middle East", color = Color3.fromRGB(220, 165, 101) },
	nw = { ko = "신대륙", en = "New World", color = Color3.fromRGB(104, 173, 216) },
	af = { ko = "아프리카", en = "Africa", color = Color3.fromRGB(204, 128, 94) },
	sa = { ko = "남·동남아", en = "South & Southeast Asia", color = Color3.fromRGB(109, 180, 144) },
	lo = { ko = "중립", en = "Neutral", color = Color3.fromRGB(169, 139, 208) },
}

-- [지역 카드 프레임] 원화 ID만 조회하고 카드 능력·저장 데이터는 그대로 유지.
local REGION_FRAME = CardTheme.regionFrames

-- 지도자 얼굴: 등록·업로드된 인물 초상만 연결한다 (없는 지도자는 이름 글자)
local LEADER_FACE = { napoleon = "Portraits/person_napoleon", elizabeth = "Portraits/person_elizabeth1" }
-- [오늘의 원화] 등록된 카드배틀 지도자 초상이 있으면 기존 초상보다 우선한다.
local NEW_LEADER_ART = {
	caesar = "CardArt/leader_caesar", elizabeth = "CardArt/leader_elizabeth",
	yisunsin = "CardArt/leader_yisunsin", pachacuti = "CardArt/leader_pachacuti",
	saladin = "CardArt/leader_saladin", suleiman = "CardArt/leader_suleiman",
	rajaraja = "CardArt/leader_rajaraja", mansa = "CardArt/leader_mansa",
}

function NavalBattle.leaderArtworkKey(id)
	if type(id) ~= "string" then return nil end
	local key = NEW_LEADER_ART[id] or ("CardArt/leader_" .. id)
	if AssetIds[key] then return key end
	local fallback = LEADER_FACE[id]
	return if fallback and AssetIds[fallback] then fallback else nil
end

local PLAYER_SHIP = {
	caravel = "ship-small", fluyt = "ship-medium",
	frigate = if AssetIds["Naval/frigate"] then "frigate" else "ship-large",
	galleon = if AssetIds["Naval/galleon-heritage"] then "galleon-heritage" else "ship-pirate-large",
	paddle_steamer = "ship-medium", ironclad_frigate = "ship-large",
}
-- 대포 종류: 사거리·탄속(비행시간)·포물선 높이·탄 크기가 다르다
local NC = {
	swivel = { name = "선회포", range = 95, dur = 0.34, arc = 5, ball = 1.0, cd = 0.8 },
	demi = { name = "중포", range = 140, dur = 0.5, arc = 14, ball = 1.5, cd = 1.15 },
	culverin = { name = "장포", range = 200, dur = 0.8, arc = 24, ball = 1.7, cd = 1.5 },
	mortar = { name = "구포", range = 130, dur = 1.0, arc = 42, ball = 2.2, cd = 2.0 },
}
local SHIP_CANNON = { caravel = "swivel", fluyt = "swivel", galley = "demi", xebec = "demi", frigate = "culverin", galleon = "mortar" }
-- [함종 원형 보호] 고유 갈레온·프리깃 원본은 본래 함종에만 적용한다.
-- 지역·국가별 visual 별칭은 기존 공용 범선 메시를 사용하여 잘못된 원형 상속을 방지한다.
do
	local ShipsMod = require(script.Parent:WaitForChild("Ships"))
	for id, def in ShipsMod.Ships do
		if def.visual and not PLAYER_SHIP[id] then
			if def.visual == "galleon" then
				PLAYER_SHIP[id] = "ship-large"
			elseif def.visual == "frigate" then
				PLAYER_SHIP[id] = "ship-pirate-medium"
			else
				PLAYER_SHIP[id] = PLAYER_SHIP[def.visual]
			end
		end
	end
end
-- [함종별 고유 선체] 새 모델은 등록번호가 발급된 경우에만 적용한다.
-- 불러오기 전에는 기존 해전 선체를 유지하며 전투 계산·저장에는 영향을 주지 않는다.
local CUSTOM_SHIP_FALLBACK = {
	privateer = "ship-pirate-medium",
	manila_galleon = "ship-pirate-large",
	paddle_steamer = "ship-medium",
	ironclad_frigate = "ship-large",
}
local ShipDefs = require(script.Parent:WaitForChild("Ships"))
for shipId in ShipDefs.Ships do
	local meshName = shipId .. "-custom"
	if AssetIds["Naval/" .. meshName] then
		-- [등록된 함종 전체] 종전 해전 메시를 안전하게 남기고 해당 함종 전용 모델을 우선한다.
		CUSTOM_SHIP_FALLBACK[shipId] = CUSTOM_SHIP_FALLBACK[shipId] or PLAYER_SHIP[shipId] or "ship-medium"
		PLAYER_SHIP[shipId] = meshName
	end
end

-- [7대륙 해전 연출] 기존 설계도의 36척·단계·문화권을 그대로 읽는다.
-- 색·연기·충격파·항적만 결정하며 구매 등급, 대포 성능, 서버 판정에는 관여하지 않는다.
local FX_THEMES = {
	europe = { flash = Color3.fromRGB(255, 199, 110), tracer = Color3.fromRGB(246, 235, 205), smoke = Color3.fromRGB(125, 124, 118), foam = Color3.fromRGB(236, 241, 244), spark = Color3.fromRGB(255, 216, 125) },
	east_asia = { flash = Color3.fromRGB(255, 130, 77), tracer = Color3.fromRGB(255, 193, 143), smoke = Color3.fromRGB(111, 105, 102), foam = Color3.fromRGB(229, 243, 246), spark = Color3.fromRGB(252, 85, 62) },
	new_world = { flash = Color3.fromRGB(255, 184, 105), tracer = Color3.fromRGB(255, 243, 218), smoke = Color3.fromRGB(156, 148, 130), foam = Color3.fromRGB(241, 250, 255), spark = Color3.fromRGB(255, 223, 161) },
	middle_east = { flash = Color3.fromRGB(255, 202, 118), tracer = Color3.fromRGB(255, 226, 166), smoke = Color3.fromRGB(155, 141, 119), foam = Color3.fromRGB(220, 245, 240), spark = Color3.fromRGB(250, 195, 108) },
	southeast_asia = { flash = Color3.fromRGB(255, 180, 114), tracer = Color3.fromRGB(247, 221, 180), smoke = Color3.fromRGB(135, 142, 137), foam = Color3.fromRGB(190, 246, 228), spark = Color3.fromRGB(251, 167, 104) },
	africa = { flash = Color3.fromRGB(255, 197, 135), tracer = Color3.fromRGB(242, 224, 193), smoke = Color3.fromRGB(145, 117, 97), foam = Color3.fromRGB(243, 244, 216), spark = Color3.fromRGB(231, 172, 111) },
	lost = { flash = Color3.fromRGB(108, 228, 236), tracer = Color3.fromRGB(172, 156, 255), smoke = Color3.fromRGB(90, 92, 141), foam = Color3.fromRGB(138, 239, 232), spark = Color3.fromRGB(174, 134, 255) },
}
local FX_PROFILES = {}
local DEFAULT_FX = { faction = "europe", stage = 2, theme = FX_THEMES.europe, rowed = false }
for _, blueprint in ShipDefs.Blueprints do
	local style = { faction = blueprint.faction, stage = blueprint.stage, theme = FX_THEMES[blueprint.faction] or FX_THEMES.europe, rowed = false }
	FX_PROFILES[blueprint.id] = style
	-- [기존 판매 함종] 별도 설계 이름이 있어도 원래 구매 ID에 외형 연출만 연결한다.
	if blueprint.existingId and not FX_PROFILES[blueprint.existingId] then
		FX_PROFILES[blueprint.existingId] = style
	end
end
local REGION_FX = {
	mediterranean = "europe", north_sea = "europe", atlantic_europe = "europe",
	americas = "new_world", east_asia = "east_asia",
	red_sea = "middle_east", south_asia = "southeast_asia", southeast_asia = "southeast_asia",
	east_africa = "africa", west_africa = "africa",
}
local NATION_FX = {
	england = "europe", netherlands = "europe", france = "europe", portugal = "europe",
	ottoman = "middle_east", swahili = "africa", malabar = "southeast_asia",
	japan = "east_asia", new_spain = "new_world",
}
for shipId, definition in ShipDefs.Ships do
	local style = FX_PROFILES[shipId]
	local faction = if style then style.faction elseif definition.nation then NATION_FX[definition.nation]
		elseif definition.regions then REGION_FX[definition.regions[1]] else "europe"
	faction = faction or "europe"
	FX_PROFILES[shipId] = {
		faction = faction,
		stage = if style then style.stage else math.clamp(definition.class or 1, 1, 4),
		theme = FX_THEMES[faction] or FX_THEMES.europe,
		rowed = definition.rowed == true,
	}
end

local function part(parent, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function placeShip(parent, asset, at, length, yaw, tint, assetGroup)
	local lib = ReplicatedStorage:FindFirstChild("MareAssets")
	local group = lib and lib:FindFirstChild(assetGroup or "Naval")
	local tpl = group and group:FindFirstChild(asset)
	local silhouetteShipId = if not assetGroup then asset:match("^(.-)%-silhouette%-v1$") else nil
	if silhouetteShipId and ShipDefs.silhouetteModelName(silhouetteShipId, AssetIds, group, false) ~= asset then
		asset = silhouetteShipId .. "-v5"
		tpl = group and group:FindFirstChild(asset)
		silhouetteShipId = nil
	end
	-- [등록된 36척 V5] 원본 로딩이 지연되면 이전 실제 선체를 사용하고, 흰 도형 임시배로 바꾸지 않는다.
	local refitShipId = string.match(asset:gsub("%-mobile$", ""), "^([%w_]+)%-refit%-[%w_]+%-p[0-3]$")
	local v5ShipId = string.match(asset, "^(.-)%-v5%-mobile$") or string.match(asset, "^(.-)%-v5$") or refitShipId
	if v5ShipId and not (tpl and tpl:IsA("Model")) then
		if refitShipId then
			local fullName, mobileName = v5ShipId .. "-v5", v5ShipId .. "-v5-mobile"
			local preferMobile = Pose.visualTier() <= 2
			local first, second = if preferMobile then mobileName else fullName, if preferMobile then fullName else mobileName
			tpl = group and AssetIds["Naval/" .. first] and group:FindFirstChild(first)
			if not (tpl and tpl:IsA("Model")) then
				tpl = group and AssetIds["Naval/" .. second] and group:FindFirstChild(second)
			end
		else
			-- 같은 함종의 일반판/경량판을 양방향으로 복구한다. 다른 배를 먼저 고르지 않는다.
			local alternate = if asset == v5ShipId .. "-v5-mobile" then v5ShipId .. "-v5" else v5ShipId .. "-v5-mobile"
			tpl = group and AssetIds["Naval/" .. alternate] and group:FindFirstChild(alternate)
		end
		if not (tpl and tpl:IsA("Model")) then
			local custom = v5ShipId .. "-custom"
			tpl = group and AssetIds["Naval/" .. custom] and group:FindFirstChild(custom)
		end
		if not (tpl and tpl:IsA("Model")) then
			local fallback = CUSTOM_SHIP_FALLBACK[v5ShipId] or PLAYER_SHIP[v5ShipId] or "ship-medium"
			tpl = group and group:FindFirstChild(fallback)
		end
		if not (tpl and tpl:IsA("Model")) then
			tpl = group and group:FindFirstChild("ship-medium")
		end
	end
	-- [해전 3D] 상세 갈레온 로딩 지연 시 기존 해전 범선을 그대로 사용한다.
	if asset == "galleon-heritage" and not (tpl and tpl:IsA("Model")) then
		tpl = group and group:FindFirstChild("ship-pirate-large")
	elseif asset == "frigate" and not (tpl and tpl:IsA("Model")) then
		-- [기존 해전 보존] 전용 프리깃 모델 로드 지연 시 원래 대형 범선 외형을 사용한다.
		tpl = group and group:FindFirstChild("ship-large")
	elseif not (tpl and tpl:IsA("Model")) then
		-- [신규 4종 원본 복구] 로딩 중이어도 새 게임과 기존 해전 장면을 계속 표시한다.
		local shipId = string.match(asset, "^(.-)%-custom$")
		if shipId and CUSTOM_SHIP_FALLBACK[shipId] then
			tpl = group and group:FindFirstChild(CUSTOM_SHIP_FALLBACK[shipId])
		end
	end
	-- [선저 형태 보존] 원본 메시가 지연되면 등록된 입체 선체를 먼저 찾는다.
	-- 임시 사각형 선저는 모든 등록 선체가 없는 극단적 상태에서만 사용한다.
	if not (tpl and tpl:IsA("Model")) and group then
		local realHulls = if string.find(asset, "boat-", 1, true)
			then { "boat-row-large", "boat-sail-a", "ship-small" }
			else { "ship-medium", "ship-small", "ship-large" }
		for _, hullName in realHulls do
			local candidate = group:FindFirstChild(hullName)
			if AssetIds["Naval/" .. hullName] and candidate and candidate:IsA("Model") then
				tpl = candidate
				break
			end
		end
	end
	if tpl and tpl:IsA("Model") then
		local m = tpl:Clone()
		-- V5 제작기의 실제 부위_재질 이름과 원본 팔레트로만 유실된 재질을 복원한다.
		local selectedRefit = refitShipId and tpl.Name == asset and AssetIds["Naval/" .. asset]
		if selectedRefit then m:SetAttribute("MareShipRefitModel", asset) end
		local sourceShipId = tpl.Name:match("^(.-)%-v5%-mobile$") or tpl.Name:match("^(.-)%-v5$") or (if selectedRefit then refitShipId else nil)
		local sourcePrefix = if sourceShipId then sourceShipId:lower() .. "_" else nil
		local sourceMaterials = if sourcePrefix then {
			iron = { Enum.Material.Metal, Color3.fromRGB(67, 76, 81) },
			bronze = { Enum.Material.Metal, Color3.fromRGB(168, 112, 53) },
			gold = { Enum.Material.Metal, Color3.fromRGB(223, 178, 78) },
			lightgold = { Enum.Material.Metal, Color3.fromRGB(245, 211, 130) },
			silver = { Enum.Material.Metal, Color3.fromRGB(171, 187, 190) },
			hull = { Enum.Material.WoodPlanks, Color3.fromRGB(98, 59, 36) },
			hull2 = { Enum.Material.WoodPlanks, Color3.fromRGB(124, 73, 43) },
			darkwood = { Enum.Material.Wood, Color3.fromRGB(62, 39, 29) },
			wood = { Enum.Material.Wood, Color3.fromRGB(162, 105, 58) },
			pine = { Enum.Material.Wood, Color3.fromRGB(189, 138, 81) },
			pale = { Enum.Material.Wood, Color3.fromRGB(222, 181, 108) },
			deck = { Enum.Material.WoodPlanks, Color3.fromRGB(178, 124, 74) },
			decklight = { Enum.Material.WoodPlanks, Color3.fromRGB(199, 150, 91) },
			rope = { Enum.Material.Fabric, Color3.fromRGB(110, 86, 57) },
			rig = { Enum.Material.Fabric, Color3.fromRGB(91, 68, 48) },
			sail = { Enum.Material.Fabric, Color3.fromRGB(241, 220, 173) },
			sail2 = { Enum.Material.Fabric, Color3.fromRGB(226, 193, 137) },
			sailbright = { Enum.Material.Fabric, Color3.fromRGB(250, 235, 200) },
			sailshade = { Enum.Material.Fabric, Color3.fromRGB(194, 169, 133) },
			seam = { Enum.Material.Wood, Color3.fromRGB(83, 55, 35) },
			black = { Enum.Material.Wood, Color3.fromRGB(31, 41, 43) },
			ivory = { Enum.Material.Fabric, Color3.fromRGB(241, 228, 200) },
			red = { Enum.Material.Wood, Color3.fromRGB(146, 52, 43) },
			red2 = { Enum.Material.Wood, Color3.fromRGB(190, 76, 51) },
			vermillion = { Enum.Material.Wood, Color3.fromRGB(179, 66, 38) },
			blue = { Enum.Material.Wood, Color3.fromRGB(56, 104, 121) },
			blue2 = { Enum.Material.Wood, Color3.fromRGB(85, 154, 166) },
			teal = { Enum.Material.Wood, Color3.fromRGB(29, 114, 126) },
			turquoise = { Enum.Material.Wood, Color3.fromRGB(65, 171, 173) },
			mint = { Enum.Material.Wood, Color3.fromRGB(122, 210, 193) },
			olive = { Enum.Material.Wood, Color3.fromRGB(80, 100, 73) },
			cream = { Enum.Material.Fabric, Color3.fromRGB(242, 228, 183) },
			ghost = { Enum.Material.SmoothPlastic, Color3.fromRGB(97, 157, 143) },
			ghostdark = { Enum.Material.Wood, Color3.fromRGB(38, 66, 72) },
			window = { Enum.Material.SmoothPlastic, Color3.fromRGB(211, 173, 95) },
			reed = { Enum.Material.Fabric, Color3.fromRGB(179, 153, 93) },
			reed2 = { Enum.Material.Fabric, Color3.fromRGB(208, 183, 110) },
			white = { Enum.Material.Fabric, Color3.fromRGB(245, 241, 224) },
		} else nil
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				-- [선박 소재] 원본 지도·메시 텍스처·재질 변형을 보존한다.
				local textured = d:FindFirstChildOfClass("SurfaceAppearance") ~= nil or d.MaterialVariant ~= ""
					or (d:IsA("MeshPart") and d.TextureID ~= "")
				for _, child in d:GetChildren() do
					if child:IsA("SpecialMesh") and child.TextureId ~= "" then textured = true; break end
					if (child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "" then textured = true; break end
				end
				local low = math.min(d.Color.R, d.Color.G, d.Color.B)
				local high = math.max(d.Color.R, d.Color.G, d.Color.B)
				if not selectedRefit and not textured and d.Transparency < 0.95 and low >= 0.35 and high - low <= 0.10
					and not silhouetteShipId and (d.Material == Enum.Material.Plastic or d.Material == Enum.Material.SmoothPlastic) then
					local role = d.Name:lower()
					local sourceName = role
					if sourcePrefix and sourceName:sub(1, #sourcePrefix) ~= sourcePrefix and d.Parent then
						sourceName = d.Parent.Name:lower()
					end
					local sourceRole, sourceMaterial = nil, nil
					if sourcePrefix and sourceName:sub(1, #sourcePrefix) == sourcePrefix then
						sourceRole, sourceMaterial = sourceName:sub(#sourcePrefix + 1):match("^(%w+)_(%w+)$")
					end
					local original = if sourceMaterials and sourceMaterial then sourceMaterials[sourceMaterial] else nil
					if original then
						-- 포차 목재와 선체 황동 장식처럼 부위명과 재질이 다른 경우도 정확히 구분한다.
						local material = original[1]
						-- 동일한 색이라도 실제 부위에 따라 목재, 금속, 직물을 구분한다.
						if sourceMaterial == "black" and (sourceRole == "cannons" or sourceRole == "armor") then
							material = Enum.Material.Metal
						elseif sourceMaterial == "olive" and (sourceRole == "armor" or (sourceShipId == "geobukseon" and sourceRole == "deck")) then
							material = Enum.Material.Metal
						elseif sourceRole == "sails" and (sourceMaterial == "mint" or sourceMaterial == "turquoise" or sourceMaterial == "ghost" or sourceMaterial == "ghostdark") then
							material = Enum.Material.Fabric
						elseif sourceRole == "flags" and (sourceMaterial == "red" or sourceMaterial == "blue" or sourceMaterial == "olive" or sourceMaterial == "vermillion" or sourceMaterial == "pale" or sourceMaterial == "turquoise" or sourceMaterial == "ghost") then
							material = Enum.Material.Fabric
						end
						d.Material, d.Color = material, original[2]
					elseif sourceMaterial then
						-- 색상만으로는 소재를 확정할 수 없는 원본 부위는 임의 덧칠하지 않는다.
						continue
					elseif role:find("sail", 1, true) or role:find("canvas", 1, true) or role:find("cloth", 1, true) then
						d.Material, d.Color = Enum.Material.Fabric, Color3.fromRGB(216, 207, 182)
					elseif role:find("cannon", 1, true) or role:find("iron", 1, true) or role:find("metal", 1, true) or role:find("anchor", 1, true) then
						d.Material, d.Color = Enum.Material.Metal, Color3.fromRGB(84, 85, 83)
					elseif role:find("rope", 1, true) or role:find("rigging", 1, true) then
					d.Material, d.Color = Enum.Material.Fabric, Color3.fromRGB(144, 118, 80)
				elseif role:find("glass", 1, true) or role:find("windowpane", 1, true) then
					d.Material, d.Color = Enum.Material.Glass, Color3.fromRGB(177, 206, 214)
				elseif role:find("hull", 1, true) or role:find("deck", 1, true) or role:find("mast", 1, true)
						or role:find("wood", 1, true) or role:find("plank", 1, true) or role:find("rudder", 1, true) then
						d.Material, d.Color = Enum.Material.WoodPlanks, tint or Color3.fromRGB(119, 85, 55)
					elseif tint and d:IsA("MeshPart") then
						d.Color = tint
					end
				end
			end
		end
		m.Parent = parent
		local ok = pcall(function()
			local _, ext = m:GetBoundingBox()
			local axis = math.max(ext.X, ext.Z)
			m:ScaleTo(length / math.max(axis, 0.01))
			local _, size = m:GetBoundingBox()
			-- 긴 쪽이 X축(옆면이 카메라를 향함)이 되도록 맞춘다
			if size.Z > size.X then
				m:PivotTo(CFrame.Angles(0, math.pi / 2, 0) * m:GetPivot())
			end
			m:PivotTo(CFrame.Angles(0, yaw, 0) * m:GetPivot())
			local center, sz = m:GetBoundingBox()
			local bottom = Vector3.new(center.Position.X, center.Position.Y - sz.Y / 2, center.Position.Z)
			m:PivotTo(CFrame.new(at - bottom) * m:GetPivot())
		end)
		if ok then
			return m
		end
		m:Destroy()
		if silhouetteShipId then return placeShip(parent, silhouetteShipId .. "-v5", at, length, yaw, tint, assetGroup) end
	end
	if assetGroup then
		-- 요새와 괴물은 등록 원본만 사용한다. 로딩 실패를 가짜 배/도형으로 숨기지 않는다.
		local missing = Instance.new("Model")
		missing.Name = if assetGroup == "Monsters" then "MissingRegisteredCreature" else "MissingRegisteredFort"
		missing.WorldPivot = CFrame.new(at)
		missing.Parent = parent
		parent:SetAttribute(if assetGroup == "Monsters" then "NavalCreatureAssetMissing" else "NavalFortAssetMissing", true)
		return missing
	end
	-- 모델이 없으면 간단한 도형 배
	local m = Instance.new("Model")
	part(m, Vector3.new(length, 4, 9), CFrame.new(at + Vector3.new(0, 2, 0)), Color3.fromRGB(110, 70, 40), Enum.Material.Wood)
	part(m, Vector3.new(1, 22, 1), CFrame.new(at + Vector3.new(0, 14, 0)), Color3.fromRGB(90, 64, 40), Enum.Material.Wood)
	part(m, Vector3.new(0.4, 14, 14), CFrame.new(at + Vector3.new(0, 15, 0)), Color3.fromRGB(240, 236, 226), Enum.Material.Fabric)
	m.Parent = parent
	return m
end

local function label(parent, text, size, color, bold)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.Font = if bold == false then Enum.Font.Gotham else Enum.Font.GothamBold
	l.TextColor3 = color or Color3.fromRGB(250, 236, 200)
	l.TextStrokeTransparency = 1 -- [해전 글씨] 그림자/중복 외곽선 제거: 폰트 자체만 렌더링
	l.Parent = parent
	return l
end

-- 전투 기록을 장면 단위 사건으로 풀어 낸다
local function parseLog(log)
	local events = {}
	for _, line in log do
		local round, who, text = string.match(line, "^%[(%d+)%] (.-): (.+)$")
		if who then
			local hull = tonumber(string.match(text, "선체 %-(%d+)"))
			local crew = tonumber(string.match(text, "선원 %-(%d+)"))
			local melee = string.find(text, "적 선원", 1, true) ~= nil
			table.insert(events, { kind = if melee then "melee" else "fire", player = who == "우리 배", hull = hull or 0, crew = crew or 0, text = line })
		elseif string.find(line, "접현", 1, true) then
			table.insert(events, { kind = "board", text = line })
		elseif string.find(line, "항복", 1, true) or string.find(line, "이탈", 1, true) then
			table.insert(events, { kind = "note", text = line })
		else
			table.insert(events, { kind = "note", text = line })
		end
	end
	return events
end

-- opts: { shipId, enemyName, log, winner, reason, isBoss, onDone }
-- 직접 조종하는 해전: 왼쪽·오른쪽으로 배를 돌리고 가속하면, 사정거리 안에서 대포가 자동으로 나간다.
-- 맞는 순서와 피해량은 서버가 계산한 전투 기록을 따르므로 결과는 서버 판정과 같다.
NavalBattle.cardArtworkKey = cardArtworkKey

-- Only the accepted scene's already-revealed objective may be shown. Later waves,
-- generic requests, and unconfirmed entries deliberately have no intro.
function NavalBattle.objectiveIntroName(action, payload, result)
	if action ~= "WarStart" or type(payload) ~= "table" or type(result) ~= "table" or result.ok ~= true then return nil end
	local view = result.view
	if type(view) ~= "table" or type(view.war) ~= "table" or type(view.player) ~= "table" then return nil end
	local w, b = view.war, view.lastBattle
	local questId = if w.id == "war_ch2" and view.player.portId == "ragusa" then "ch2_3"
		elseif w.id == "war_ch4" and view.player.portId == "nagasaki" then "ch4_3" else nil
	if not questId or payload.id ~= w.id or (payload.questId ~= nil and payload.questId ~= questId)
		or w.wave ~= 1 or w.next ~= false or w.captureRequired ~= false then return nil end
	if type(b) ~= "table" or b.pending ~= true or b.enemyKind ~= nil or b.enemyShipId ~= nil
		or type(b.enemy) ~= "string" or b.enemy == "" or b.enemy ~= w.currentTarget
		or type(b.sim) ~= "table" or type(b.sim.foe) ~= "table" or b.sim.foe.name ~= b.enemy then return nil end
	return b.enemy
end

local function navalFollowView(me, foe, f)
	local sep = foe.pos - me.pos
	local dist = sep.Magnitude
	local focus = ORIGIN + me.pos + sep * 0.5 + Vector3.new(0, 4, 0)
	local side = Vector3.new(-f.Z, 0, f.X)
	local length = math.max(me.length, foe.length)
	local distance = math.clamp(length * 1.7 + dist * 0.52, if MOBILE_VFX then 108 else 116, 340)
	local eye = ORIGIN + me.pos - f * distance + side * math.min(25, 13 + dist * 0.055)
		+ Vector3.new(0, math.clamp(length * 0.68 + dist * 0.09, 36, 86), 0)
	return eye, focus
end

-- Never derive a first-person camera from an arbitrary pivot or a named deck-looking decoration.
-- Import can opt in only with an exact approved hull and one physically supported eye attachment.
local function verifiedNavalDeck(scene, model)
	if model.Parent ~= scene or model:GetAttribute("MareNavalDeckViewVerified") ~= true
		or (tonumber(AssetIds["Naval/" .. model.Name]) or 0) <= 0 then return nil end
	local eye
	for _, node in model:GetDescendants() do
		if node.Name == "MareNavalDeckEye" then
			if eye or not node:IsA("Attachment") then return nil end
			eye = node
		end
	end
	if not eye then return nil end
	local deck = eye.Parent
	if not deck or not deck:IsA("BasePart") or not deck.Anchored
		or deck:GetAttribute("MareNavalWalkDeck") ~= true or deck.Transparency >= 0.95 then return nil end
	local mesh = deck:FindFirstChildOfClass("SpecialMesh")
	if not ((deck:IsA("MeshPart") and deck.MeshId ~= "")
		or (mesh and mesh.MeshType == Enum.MeshType.FileMesh and mesh.MeshId ~= "")) then return nil end
	local p = eye.Position
	local h = deck.Size * 0.5
	if not (math.abs(p.X) <= h.X - 0.15 and math.abs(p.Z) <= h.Z - 0.15
		and p.Y >= h.Y + 0.8 and p.Y <= h.Y + 7) then return nil end
	return eye
end

local function navalDeckFrame(scene, ship, eye, heading)
	if not eye or not eye.Parent or not eye:IsDescendantOf(ship) or ship.Parent ~= scene then return nil end
	local deck = eye.Parent
	if not deck:IsA("BasePart") or not deck.Anchored or deck.Transparency >= 0.95
		or deck.LocalTransparencyModifier >= 0.95 then return nil end
	local frame = eye.WorldCFrame
	local p, look = frame.Position, frame.LookVector
	local aim = Vector3.new(look.X, 0, look.Z)
	if not (p.Y > ORIGIN.Y + 1.2 and aim.Magnitude >= 0.6 and aim.Unit:Dot(heading) >= 0.70) then return nil end
	return CFrame.lookAt(p, p + aim.Unit)
end

local function nextNavalCamera(mode, firstAvailable)
	if mode == "first" then return "third" end
	if mode == "third" then return "far" end
	return if firstAvailable then "first" else "third"
end

local NAVAL_VIEW_TEXT = { first = "1인칭", third = "3인칭", far = "원거리" }

local function objectiveShipPart(scene, model)
	-- These two episodes already render this exact registered asset for wave one.
	-- Never present a temporary hull, escort, unrelated ship or invisible pivot.
	if model.Parent ~= scene or model.Name ~= "ship-pirate-medium"
		or not AssetIds["Naval/ship-pirate-medium"] then return nil end
	local best, bestSize = nil, 0
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Anchored and p.Transparency < 0.95 and p.LocalTransparencyModifier < 0.95 then
			local mesh = p:FindFirstChildOfClass("SpecialMesh")
			if (p:IsA("MeshPart") and p.MeshId ~= "") or (mesh and mesh.MeshType == Enum.MeshType.FileMesh and mesh.MeshId ~= "") then
				local size = p.Size.X * p.Size.Y * p.Size.Z
				if size > bestSize then best, bestSize = p, size end
			end
		end
	end
	return best
end

local function playObjectiveIntro(scene, player, me, foe, title)
	local driver = script.Parent:FindFirstChild("MapObjectiveReveal")
	local cam = workspace.CurrentCamera
	if not driver or not cam then return end
	local target = objectiveShipPart(scene, foe.model)
	if not target then return end
	local character = player.Character
	local function cancelled()
		return scene.Parent ~= workspace or workspace.CurrentCamera ~= cam or player.Character ~= character
			or not target:IsDescendantOf(scene)
	end
	local function restore()
		if scene.Parent ~= workspace or workspace.CurrentCamera ~= cam then return end
		local eye, focus = navalFollowView(me, foe, Vector3.new(math.cos(me.theta), 0, math.sin(me.theta)))
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(eye, focus)
	end
	-- The shared driver owns the optional shot and its cleanup; absence or a
	-- presentation fault is not a combat error. No extra audio is introduced.
	pcall(function()
		if cancelled() then return end
		require(driver).using({
			workspace = workspace, Vector3 = Vector3, CFrame = CFrame, Enum = Enum, Instance = Instance,
			Color3 = Color3, RaycastParams = RaycastParams, RunService = RunService,
			UserInputService = game:GetService("UserInputService"), GuiService = game:GetService("GuiService"),
		}).play({
			scene = scene, target = target, title = title, camera = cam, player = player,
			approachFrom = me.model:GetPivot().Position, frameDistance = math.clamp(foe.length * 1.2, 36, 64),
			cancelled = cancelled, restoreCamera = restore,
		})
	end)
end

function NavalBattle.play(opts)
	-- 일반 해전은 함선 조종·포격·백병전만 실행한다. 카드는 주점의 카드 전용 대결에서만 사용한다.
	if not opts.cardOnly then opts.card = nil end
	local player = Players.LocalPlayer
	local old = workspace:FindFirstChild("BattleScene")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BattleScene"
	folder.Parent = workspace
	local cameraView = { mode = "third" }
	if not opts.cardOnly then
		-- Snapshot before the optional intro can take ownership of the world camera.
		local c = workspace.CurrentCamera
		if c then
			cameraView.original = { camera = c, frame = c.CFrame, focus = c.Focus, fov = c.FieldOfView,
				cameraType = c.CameraType, subject = c.CameraSubject }
		end
		folder.Destroying:Connect(function()
			local original = cameraView.original
			local live = workspace.CurrentCamera
			if cameraView.changed and original and live == original.camera
				and live.CameraType == Enum.CameraType.Scriptable and live.CFrame == cameraView.lastFrame then
				if original.subject and original.subject.Parent then live.CameraSubject = original.subject end
				live.CFrame, live.Focus, live.FieldOfView = original.frame, original.focus, original.fov
				live.CameraType = original.cameraType
			end
		end)
	end

	-- 해전 전용 파도·바람·폭풍 환경음. 포격을 가리지 않도록 배경 음량을 낮춘다.
	local weather = string.lower(tostring(opts.weatherName or ""))
	local roughSeas = opts.weatherId == "storm" or string.find(weather, "폭풍", 1, true) ~= nil
		or string.find(weather, "태풍", 1, true) ~= nil
		or string.find(weather, "폭우", 1, true) ~= nil
		or string.find(weather, "storm", 1, true) ~= nil
		or string.find(weather, "squall", 1, true) ~= nil
	if not opts.cardOnly then
		Sfx.ambient(if roughSeas then { "sfx_ambience_storm", "sfx_waves" } else { "sfx_waves", "sfx_wind" }, 0.55)
	end

	-- [해상전투 배경] 유리판처럼 비치는 가짜 수면을 제거하고 기존 항해 장면의 수면 재질로 통일한다.
	local sea = if opts.cardOnly then nil else part(folder, Vector3.new(2600, 2, 2600), CFrame.new(ORIGIN + Vector3.new(0, -1, 0)), Color3.fromRGB(34, 112, 156), Enum.Material.SmoothPlastic)
	if sea then
		sea.Name = "NavalSeaSurface"
		sea.Transparency = 0
		sea.Reflectance = 0.06
		sea.CastShadow = false
	end


	-- [16해역 통합 연출] 위치·기상·교전 정보에 따라 배경을 고른다. 실제 전투·저장·포격 수치는 건드리지 않는다.
	-- [모바일] 등록된 지형 메시를 우선 재사용하고, 원경·입자·수면 갱신만 경량화한다.
	if sea then
		-- [실제 입체 수면] 기존 항해와 같은 Roblox Terrain 물 재질을 해전 좌표에 생성한다.
		-- 물결은 엔진이 움직이므로 프레임마다 파츠를 복제하지 않는다. 기존 평면은 깊은 해저 백업으로만 남긴다.
		local oceanTerrain = workspace.Terrain
		local oceanSpan = if MOBILE_VFX then 1050 else 1550
		local oceanSize = Vector3.new(oceanSpan, 6, oceanSpan)
		local oceanFrame = CFrame.new(ORIGIN + Vector3.new(0, -2, 0))
		local oldWater = {
			color = oceanTerrain.WaterColor, waveSize = oceanTerrain.WaterWaveSize,
			waveSpeed = oceanTerrain.WaterWaveSpeed, transparency = oceanTerrain.WaterTransparency,
			reflectance = oceanTerrain.WaterReflectance,
		}
		local oceanReady = pcall(function()
			oceanTerrain:FillBlock(oceanFrame, oceanSize, Enum.Material.Water)
		end)
		if oceanReady then
			sea.CFrame = CFrame.new(ORIGIN + Vector3.new(0, -5.2, 0))
			folder:SetAttribute("NavalOceanSurfaceType", "TERRAIN_WATER")
		else
			folder:SetAttribute("NavalOceanSurfaceType", "PLANE_FALLBACK")
		end
		folder.Destroying:Connect(function()
			if oceanReady then
				pcall(function() oceanTerrain:FillBlock(oceanFrame, oceanSize, Enum.Material.Air) end)
			end
			pcall(function()
				oceanTerrain.WaterColor = oldWater.color
				oceanTerrain.WaterWaveSize = oldWater.waveSize
				oceanTerrain.WaterWaveSpeed = oldWater.waveSpeed
				oceanTerrain.WaterTransparency = oldWater.transparency
				oceanTerrain.WaterReflectance = oldWater.reflectance
			end)
		end)
		local coasts = {
			{ id="caribbean", name="카리브 해적 해역", water=Color3.fromRGB(31, 157, 170), sky=Color3.fromRGB(132, 207, 230),
				props={{"platform-beach",175,-453,351},{"tropical-palm-tall",63,-421,327},{"cliff-rock",135,455,-372},{"tropical-palm-short",55,426,-347}} },
			{ id="atlantic_storm", name="북대서양 폭풍", water=Color3.fromRGB(36, 79, 107), sky=Color3.fromRGB(78, 104, 129),
				props={{"cliff-waterfall-rock",167,435,-386},{"cliff-steps-rock",162,-463,353},{"tree-pinedefaulta",56,-432,335},{"cliff-cave-rock",95,467,-365}} },
			{ id="mediterranean", name="지중해 석양", water=Color3.fromRGB(44, 129, 157), sky=Color3.fromRGB(247, 176, 128),
				props={{"cliff-rock",170,-436,-373},{"greek-ruins-a",67,-414,-351},{"cliff-steps-rock",143,460,377},{"greek-column",57,436,352}} },
			{ id="japan", name="일본 열도", water=Color3.fromRGB(44, 116, 148), sky=Color3.fromRGB(171, 196, 211),
				props={{"cliff-steps-rock",169,453,-371},{"north-pine-fall",64,425,-340},{"cliff-rock",153,-454,367},{"tree-pinedefaulta",61,-435,345}} },
			{ id="china", name="중국 남해", water=Color3.fromRGB(35, 139, 139), sky=Color3.fromRGB(168, 218, 212),
				props={{"cliff-waterfall-rock",174,-451,-387},{"east-bamboo-grove",72,-430,-354},{"cliff-steps-rock",168,455,373},{"east-bamboo-grove",60,427,341}} },
			{ id="indian_monsoon", name="인도양 계절풍", water=Color3.fromRGB(30, 121, 142), sky=Color3.fromRGB(119, 174, 179),
				props={{"cliff-waterfall-rock",160,462,-375},{"tropical-palm-tall",61,434,-347},{"platform-beach",156,-461,373},{"tropical-palm-short",51,-434,348}} },
			{ id="north_sea", name="북해 겨울 전투", water=Color3.fromRGB(60, 93, 119), sky=Color3.fromRGB(135, 151, 166),
				props={{"cliff-cave-rock",170,-455,366},{"north-pine-fall",60,-430,342},{"cliff-rock",165,457,-374},{"tree-pinedefaulta",57,430,-350}} },
			{ id="arctic", name="북극 유빙", water=Color3.fromRGB(68, 126, 151), sky=Color3.fromRGB(178, 211, 231),
				props={{"cliff-steps-rock",153,-453,-373},{"cliff-rock",153,465,390},{"cliff-cave-rock",125,438,365},{"cliff-steps-rock",112,-429,-345}} },
			{ id="cape", name="희망봉 격랑", water=Color3.fromRGB(39, 96, 121), sky=Color3.fromRGB(112, 144, 161),
				props={{"cliff-steps-rock",183,444,-387},{"cliff-waterfall-rock",155,-462,368},{"cliff-rock",172,466,375},{"north-pine-fall",54,-433,342}} },
			{ id="volcanic", name="화산섬 해전", water=Color3.fromRGB(46, 80, 91), sky=Color3.fromRGB(147, 104, 100),
				props={{"cliff-rock",205,456,-390},{"cliff-steps-rock",144,435,-366},{"cliff-cave-rock",156,-458,385},{"cliff-rock",110,-431,360}} },
			{ id="tropical", name="열대 무인도", water=Color3.fromRGB(30, 169, 168), sky=Color3.fromRGB(152, 218, 230),
				props={{"platform-beach",190,443,-379},{"tropical-palm-tall",70,422,-352},{"platform-beach",161,-460,382},{"tropical-palm-short",53,-433,357}} },
			{ id="ghost", name="안개 속 유령 해역", water=Color3.fromRGB(49, 83, 100), sky=Color3.fromRGB(100, 121, 133),
				props={{"cliff-cave-rock",178,-454,-377},{"haunted-pine-crooked",60,-427,-352},{"cliff-waterfall-rock",142,467,389},{"haunted-gravestone-broken",49,439,360}} },
			{ id="harbor", name="유럽 항구 봉쇄전", water=Color3.fromRGB(46, 118, 146), sky=Color3.fromRGB(179, 184, 199),
				props={{"cliff-steps-rock",175,450,-380},{"greek-ruins-b",66,424,-351},{"ruins-wall-arched",95,-440,365},{"greek-column",55,-412,346}} },
			{ id="strait", name="좁은 해협 전투", water=Color3.fromRGB(39, 126, 146), sky=Color3.fromRGB(158, 199, 211),
				props={{"cliff-steps-rock",195,-447,-357},{"cliff-rock",202,458,360},{"ruins-pillar-decorated",58,-426,-333},{"cliff-waterfall-rock",119,436,336}} },
			{ id="gold_coast", name="아프리카 황금 해안", water=Color3.fromRGB(41, 133, 145), sky=Color3.fromRGB(226, 169, 124),
				props={{"platform-beach",181,-458,371},{"tropical-palm-tall",64,-430,346},{"cliff-rock",171,450,-378},{"tropical-palm-short",49,426,-349}} },
			{ id="moonlight", name="달빛 해상전", water=Color3.fromRGB(29, 66, 110), sky=Color3.fromRGB(73, 94, 144),
				props={{"cliff-steps-rock",159,458,-384},{"north-pine-fall",57,432,-357},{"cliff-rock",150,-462,375},{"cliff-cave-rock",105,-436,346}} },
		}
		local locationKey = tostring(opts.portId or "") .. "|" .. tostring(opts.shipId or "") .. "|"
			.. tostring(opts.enemyName or "") .. "|" .. tostring(opts.weatherName or "")
		local sceneSeed = 17
		for i = 1, #locationKey do sceneSeed = (sceneSeed * 131 + string.byte(locationKey, i)) % 2147483647 end
		local portLat, portLon = tonumber(opts.portLat), tonumber(opts.portLon)
		-- [지리 배경] 현재 항구의 실제 좌표를 우선하며 해역마다 다른 풍경 풀을 사용한다.
		local regions = {1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16}
		if portLat and portLon then
			if portLat >= 63 then regions = {8,7,2,16}
			elseif portLat >= 50 and portLon > -18 and portLon < 34 then regions = {7,2,13,12}
			elseif portLat >= 8 and portLat < 33 and portLon > -100 and portLon < -54 then regions = {1,11,12,16}
			elseif portLat >= 30 and portLat < 46 and portLon > 127 and portLon < 150 then regions = {4,10,16,14}
			elseif portLat >= 1 and portLat < 32 and portLon > 104 and portLon < 129 then regions = {5,14,10,6}
			elseif portLat >= 30 and portLat < 47 and portLon > -12 and portLon < 43 then regions = {3,13,14,16}
			elseif portLat < -25 and portLon > 12 and portLon < 48 then regions = {9,2,15,14}
			elseif portLat > -7 and portLat < 28 and portLon > -25 and portLon < 23 then regions = {15,11,13,12}
			elseif portLat > -25 and portLat < 30 and portLon > 40 and portLon < 104 then regions = {6,11,14,9}
			elseif portLat > -24 and portLat < 26 and portLon > 95 and portLon < 158 then regions = {10,11,5,6}
			elseif portLat > -25 and portLat < 30 and portLon < -110 then regions = {11,1,16,10}
			elseif portLat >= 38 and portLon > -78 and portLon < 18 then regions = {2,7,13,12}
			end
		end
		-- [해역 시간대] 매 전투마다 낮·밤이 무작위로 바뀌지 않고 해역 분위기를 따른다.
		local phase = "day"
		local weatherProfile, weatherSource = NavalWeather.select(opts, VoyageWeather.season, nil)
		local mode = weatherProfile.mode
		local coastIndex = regions[sceneSeed % #regions + 1]
		-- [해역 지시서] 해전·항해에서 같은 항구→해역 정본을 참조한다.
		local briefSea = SeaAreas.seaOf(opts.portId)
		-- 27해역 전용 원본 확보 전에도 승인 공용 해안은 지역에 맞게 고정한다.
		-- 기존 coasts의 번호만 사용한다. 적·선박·날씨가 바뀌어도 같은 항구의 해안은 유지한다.
		local seaRegions = {
			north_sea = { 7 },
			baltic = { 7 },
			channel = { 7, 13 },
			biscay = { 2 },
			iberian_atlantic = { 3, 9 },
			med_west = { 3 },
			med_east = { 3, 14 },
			red_sea = { 14 },
			arabian = { 14, 6 },
			swahili = { 15, 11 },
			cape = { 9 },
			malabar = { 6 },
			bengal = { 6, 5 },
			malacca = { 5, 14 },
			spice_islands = { 10, 11 },
			south_china = { 5 },
			east_china = { 4, 5 },
			japan_sea = { 4 },
			caribbean = { 1 },
			gulf_mexico = { 1, 11 },
			brazil = { 11, 15 },
			pacific_south_america = { 9, 2 },
			north_atlantic_america = { 7, 2 },
			west_africa = { 15, 11 },
			atlantic_islands = { 10, 9 },
			south_pacific = { 11, 10 },
			north_pacific = { 7, 2 },
		}
		local regionalCoasts = briefSea and seaRegions[briefSea]
		if regionalCoasts then
			local portSeed = 17
			local portKey = tostring(opts.portId)
			for i = 1, #portKey do portSeed = (portSeed * 131 + string.byte(portKey, i)) % 2147483647 end
			coastIndex = regionalCoasts[portSeed % #regionalCoasts + 1]
		elseif not opts.weatherId then
			-- 해역을 확인할 수 없는 기존 호출의 연출만 유지한다.
			if mode == "fog" and sceneSeed % 3 == 0 then coastIndex = 12 end
			if roughSeas and sceneSeed % 4 == 0 then coastIndex = 2 end
		end
		local coast = coasts[coastIndex]
		folder:SetAttribute("NavalBriefSea", briefSea or "")
		-- [해역 고유 정체성] 지중해는 노을, 야간 해역은 달빛, 유령 해역은 해무를 반드시 유지한다.
		if coast.id == "mediterranean" or coast.id == "gold_coast" then phase = "sunset"
		elseif coast.id == "moonlight" or coast.id == "ghost" then phase = "night" end
		weatherProfile, weatherSource = NavalWeather.select(opts, VoyageWeather.season, coast.id)
		mode = weatherProfile.mode
		-- 실제 항구에서 출전할 때는 지역 색상과 현재 시각을 분리한다.
		if type(opts.clockTime) == "number" and opts.clockTime >= 0 and opts.clockTime < 24 then
			phase = if opts.clockTime < 5 or opts.clockTime >= 20 then "night"
				elseif opts.clockTime < 8 then "dawn" elseif opts.clockTime < 17 then "day" else "sunset"
		end
		if mode == "storm" and not roughSeas then
			Sfx.ambient({ "sfx_ambience_storm", "sfx_waves" }, 0.55)
		end
		sea.Color = coast.water:Lerp(Color3.fromRGB(17, 37, 54), 0.12)
		-- [해역별 파고] 잔잔한 물·계절풍·폭풍을 물 표면에 직접 적용한다.
		-- 선박 피해·속도와 포격 판정은 기존 서버/장면 계산을 그대로 사용한다.
		if oceanReady then
			pcall(function()
				oceanTerrain.WaterColor = sea.Color
				oceanTerrain.WaterTransparency = if mode == "fog" then 0.42 else 0.28
				oceanTerrain.WaterReflectance = if phase == "night" then 0.08 else 0.15
				oceanTerrain.WaterWaveSize = weatherProfile.waveSize
				oceanTerrain.WaterWaveSpeed = weatherProfile.waveSpeed
			end)
		end
		folder:SetAttribute("NavalEnvironment", coast.id)
		folder:SetAttribute("NavalEnvironmentName", coast.name)
		folder:SetAttribute("NavalEnvironmentCount", #coasts)
		folder:SetAttribute("NavalTimePhase", phase)
		folder:SetAttribute("NavalWeatherMode", mode)
		folder:SetAttribute("NavalWeatherSource", weatherSource)
		folder:SetAttribute("NavalWeatherNotice", weatherProfile.notice)
		local palette = if phase == "night" then Color3.fromRGB(78, 99, 149)
			elseif phase == "dawn" then Color3.fromRGB(178, 199, 232)
			elseif phase == "sunset" then Color3.fromRGB(255, 190, 142) else Color3.fromRGB(210, 235, 249)
		local skyColor = coast.sky:Lerp(palette, if phase == "night" then 0.60 else 0.32)
		if mode == "snow" then skyColor = skyColor:Lerp(Color3.fromRGB(130, 157, 194), 0.23) end
		local cloudColor = if mode == "storm" then Color3.fromRGB(70, 78, 99)
			elseif mode == "snow" then Color3.fromRGB(133, 153, 183)
			elseif phase == "night" then Color3.fromRGB(110, 124, 157)
			elseif phase == "dawn" then Color3.fromRGB(192, 192, 223)
			elseif phase == "sunset" then Color3.fromRGB(230, 171, 146) else Color3.fromRGB(233, 232, 220)
		local foamColor = if phase == "night" then Color3.fromRGB(123, 163, 198) else Color3.fromRGB(198, 238, 237)
		-- [해전 자연광] 가짜 하늘 벽 대신 실제 Roblox 하늘·대기·구름. 원래 월드 설정은 복원한다.
		local lighting = game:GetService("Lighting")
		local savedLighting = {
			clock = lighting.ClockTime, fogColor = lighting.FogColor,
			fogStart = lighting.FogStart, fogEnd = lighting.FogEnd,
			ambient = lighting.OutdoorAmbient, indoorAmbient = lighting.Ambient, exposure = lighting.ExposureCompensation, shadowSoftness = lighting.ShadowSoftness,
		}
		-- [수평선 실루엣] 기존 태양 방향은 유지하고 물가·돛·절벽의 그림자 경계를 부드럽게 한다.
		lighting.ShadowSoftness = if mode == "storm" or mode == "fog" then 0.48 else 0.30
		lighting.ClockTime = if type(opts.clockTime) == "number" and opts.clockTime >= 0 and opts.clockTime < 24 then opts.clockTime
			elseif phase == "night" then 21.15 elseif phase == "sunset" then 17.45 else 11.8
		lighting.FogColor = skyColor
		-- Keep the dense horizon beyond the gameplay cues; the active Atmosphere uses the bounded profile below.
		lighting.FogStart, lighting.FogEnd = weatherProfile.fogStart, weatherProfile.fogEnd
		lighting.OutdoorAmbient = if phase == "night" then Color3.fromRGB(205, 216, 232)
			elseif mode == "storm" then Color3.fromRGB(101, 117, 130)
			elseif phase == "dawn" then Color3.fromRGB(121, 144, 177)
			else Color3.fromRGB(153, 174, 184)
		lighting.Ambient = if phase == "night" then Color3.fromRGB(185, 199, 218) else savedLighting.indoorAmbient
		lighting.ExposureCompensation = if phase == "night" then math.max(savedLighting.exposure, 1.55) else savedLighting.exposure
		local originalAtmosphere = lighting:FindFirstChildOfClass("Atmosphere")
		local atmosphere = originalAtmosphere or Instance.new("Atmosphere")
		local savedAtmosphere = if originalAtmosphere then {
			density = atmosphere.Density, offset = atmosphere.Offset,
			color = atmosphere.Color, decay = atmosphere.Decay,
			glare = atmosphere.Glare, haze = atmosphere.Haze,
		} else nil
		if not originalAtmosphere then atmosphere.Name = "NavalOceanAtmosphere" end
		atmosphere.Color = skyColor:Lerp(Color3.fromRGB(222, 231, 238), if phase == "night" then 0.2 else 0.35)
		-- [대기 원근] 가까운 선체는 선명하고 수평선 절벽만 푸른 산란광에 묻히게 한다.
		-- 석양 지역의 주황빛과 밤의 차가운 빛은 기존 기상 팔레트를 유지한다.
		atmosphere.Decay = if phase == "sunset" then Color3.fromRGB(216, 153, 120)
			elseif phase == "night" then Color3.fromRGB(90, 125, 170)
			else coast.sky:Lerp(Color3.fromRGB(113, 154, 186), if mode == "storm" then 0.24 else 0.39)
		atmosphere.Density = weatherProfile.density
		atmosphere.Offset = weatherProfile.offset
		atmosphere.Haze = weatherProfile.haze
		atmosphere.Glare = if mode == "storm" or phase == "night" then 0 else 0.22
		if not originalAtmosphere then atmosphere.Parent = lighting end
		local terrain = workspace.Terrain
		local originalClouds = terrain:FindFirstChildOfClass("Clouds")
		local clouds = originalClouds or Instance.new("Clouds")
		local savedClouds = if originalClouds then {
			cover = clouds.Cover, density = clouds.Density, color = clouds.Color,
		} else nil
		if not originalClouds then clouds.Name = "NavalWeatherClouds" end
		clouds.Color = cloudColor
		clouds.Cover = if mode == "storm" then 0.77 elseif mode == "snow" then 0.70 elseif mode == "fog" then 0.56
			elseif mode == "rain" then 0.62 elseif phase == "night" then 0.34 else 0.22
		clouds.Density = if mode == "storm" then 0.74 elseif mode == "snow" then 0.60 elseif mode == "rain" then 0.53 else 0.38
		if not originalClouds then clouds.Parent = terrain end
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "NavalSeaGlow"
		-- [모바일] 햇빛·파도는 엔진 수면으로 표현하고 후처리 블룸은 끈다.
		bloom.Enabled = Pose.visualTier() >= 3
		bloom.Intensity = 0.19 * Pose.visualScale()
		bloom.Size = 18
		bloom.Threshold = 1.4
		bloom.Parent = lighting
		local sunRays = Instance.new("SunRaysEffect")
		sunRays.Name = "NavalSeaSunRays"
		sunRays.Intensity = if mode == "storm" or phase == "night" then 0 else (if MOBILE_VFX then 0.025 else 0.07)
		sunRays.Spread = 0.62
		sunRays.Parent = lighting
		local colorGrade = Instance.new("ColorCorrectionEffect")
		colorGrade.Name = "NavalBattleEnvironmentGrade"
		colorGrade.TintColor = if phase == "night" then Color3.fromRGB(208, 224, 250)
			elseif phase == "dawn" then Color3.fromRGB(205, 219, 245)
			elseif phase == "sunset" then Color3.fromRGB(255, 220, 188) else Color3.fromRGB(241, 249, 255)
		colorGrade.Brightness = if phase == "night" then 0.20 elseif phase == "sunset" then 0.015 else 0.025
		colorGrade.Contrast = if mode == "storm" then 0.09 elseif phase == "night" then 0.015 else 0.035
		colorGrade.Saturation = if mode == "storm" then -0.24 elseif phase == "night" then -0.12 else 0
		colorGrade.Parent = lighting
		-- [수평선 정리] 네모 하늘벽·공 구름·태양 구체·직사각형 파도판을 전부 폐기.
		-- [수면 결] 네이티브 불꽃 입자로 만든 낮은 거품은 보이지 않는 Terrain Attachment만 이용한다.
		local oceanNodes = {}
		for i = 1, (if MOBILE_VFX then 12 else 20) do
			local x, z = (i * 197 % 950) - 475, (i * 283 % 950) - 475
			local anchor = Instance.new("Attachment")
			anchor.Name = "NavalOceanFoam"
			anchor.WorldCFrame = CFrame.new(ORIGIN + Vector3.new(x, 0.18, z))
			anchor.Parent = terrain
			local foam = Instance.new("ParticleEmitter")
			foam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			foam.Color = ColorSequence.new(foamColor, coast.water:Lerp(Color3.fromRGB(234, 251, 253), 0.60))
			foam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.78),
				NumberSequenceKeypoint.new(0.35, 0.52),
				NumberSequenceKeypoint.new(1, 1),
			})
			foam.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.18),
				NumberSequenceKeypoint.new(0.30, if mode == "storm" then 0.85 else 0.48),
				NumberSequenceKeypoint.new(1, 0),
			})
			foam.Lifetime = NumberRange.new(0.52, 0.95)
			foam.Speed = NumberRange.new(0.6, if mode == "storm" then 4.2 else 2.5)
			foam.SpreadAngle = Vector2.new(165, 12)
			foam.EmissionDirection = Enum.NormalId.Top
			foam.Drag = 3.5
			foam.Rate = if MOBILE_VFX then 1.2 else (if mode == "storm" then 3.1 else 1.8)
			foam.LightEmission = 0.28
			foam.Parent = anchor
			table.insert(oceanNodes, anchor)
		end
		-- [연안 물보라] 씨 오브 시브즈의 가까운 포말/먼 해안층 원리만 참고한다.
		-- 새 파츠나 셰이더 없이 기존 내장 입자/Attachment를 재사용하고 모바일은 2곳만 표시한다.
		local coastFoamCount = 0
		for i = 1, math.min(if MOBILE_VFX then 2 else 5, #coast.props) do
			local spec = coast.props[(i * 3 - 1) % #coast.props + 1]
			if AssetIds["Terrain/" .. spec[1]] then
				local surf = Instance.new("Attachment")
				surf.Name = "NavalCoastBreakers"
				surf.WorldCFrame = CFrame.new(ORIGIN + Vector3.new(spec[3] * 0.93, 0.52, spec[4] * 0.93))
				surf.Parent = terrain
				local spray = Instance.new("ParticleEmitter")
				spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
				spray.Color = ColorSequence.new(foamColor, coast.water:Lerp(Color3.fromRGB(239, 250, 251), 0.72))
				spray.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.58),
					NumberSequenceKeypoint.new(0.35, 0.66),
					NumberSequenceKeypoint.new(1, 1),
				})
				spray.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1.6),
					NumberSequenceKeypoint.new(0.5, if mode == "storm" then 7 else 4),
					NumberSequenceKeypoint.new(1, 0),
				})
				spray.Speed = NumberRange.new(0.7, if mode == "storm" then 6 else 3)
				spray.Lifetime = NumberRange.new(0.7, 1.6)
				spray.SpreadAngle = Vector2.new(130, 20)
				spray.EmissionDirection = Enum.NormalId.Top
				spray.Rate = if MOBILE_VFX then 1.2 elseif mode == "storm" then 5 else 2.6
				spray.Drag = 2.5
				spray.Parent = surf
				table.insert(oceanNodes, surf)
				coastFoamCount += 1
			end
		end
		folder:SetAttribute("NavalCoastFoamSources", coastFoamCount)
		local weatherNodes = {}
		local weatherEnv = {
			api={Instance=Instance, Vector3=Vector3, CFrame=CFrame, Color3=Color3, ColorSequence=ColorSequence,
				NumberSequence=NumberSequence, NumberSequenceKeypoint=NumberSequenceKeypoint},
			gui=game:GetService("GuiService"),
			storm=if mode == "storm" then NavalWeather.newLightning(sceneSeed) else nil,
		}
		if weatherProfile.precip then
			local snowfall = weatherProfile.precip == "snow"
			-- [기상 입자] 같은 입자와 두/네 개 소스만 유지. 눈보라는 수평 흩날림으로 비와 구별한다.
			for i = 1, (if MOBILE_VFX then 2 else 4) do
				local source = Instance.new("Attachment")
				source.Name = "NavalWeatherEmitter"
				source.WorldCFrame = CFrame.new(ORIGIN + Vector3.new(-240 + i * 96, 125, -170 + i * 68))
				source.Parent = terrain
				table.insert(weatherNodes, source)
				local rain = Instance.new("ParticleEmitter")
				rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				rain.EmissionDirection = Enum.NormalId.Bottom
				rain.SpreadAngle = if snowfall then Vector2.new(31, 28) else Vector2.new(48, 48)
				rain.LockedToPart = false
				if snowfall then
					local angle = math.rad(tonumber(opts.windAngle) or 0)
					rain.Acceleration = Vector3.new(math.cos(angle)*17, -2, math.sin(angle)*17)
					rain.Drag = 0.4
				end
				rain.Speed = if snowfall then NumberRange.new(8, 14)
					else NumberRange.new(if mode == "storm" then 66 else 45, if mode == "storm" then 84 else 59)
				rain.Lifetime = if snowfall then NumberRange.new(3, 5) else NumberRange.new(1.4, 1.9)
				rain.Size = NumberSequence.new(if snowfall then 0.38 else 0.22)
				rain.Transparency = NumberSequence.new(0.40, 0.90)
				rain.Color = ColorSequence.new(if snowfall then Color3.fromRGB(237, 246, 255) else Color3.fromRGB(176, 216, 231))
				rain.Rate = if snowfall then (if MOBILE_VFX then 16 else 34)
					elseif mode == "storm" then (if MOBILE_VFX then 26 else 62) else (if MOBILE_VFX then 14 else 36)
				rain.Parent = source
			end
		end
		weatherEnv.precipFocus = NavalWeather.followPrecip(weatherNodes, nil, workspace.CurrentCamera, weatherEnv.api)
		-- [해무/특수 해역] 안개는 Atmosphere가 처리한다.
		-- 원형 빙산·네온 화산구·네모 등대는 실물 모델이 없어 새로 만들지 않는다.
		if coast.id == "volcanic" then
			local ashOrigin = Instance.new("Attachment")
			ashOrigin.Name = "NavalVolcanicAsh"
			ashOrigin.WorldCFrame = CFrame.new(ORIGIN + Vector3.new(445, 86, -388))
			ashOrigin.Parent = terrain
			table.insert(oceanNodes, ashOrigin)
			local ash = Instance.new("ParticleEmitter")
			ash.Texture = "rbxasset://textures/particles/smoke_main.dds"
			ash.Rate = if MOBILE_VFX then 3 else 9
			ash.Speed = NumberRange.new(4, 10)
			ash.Lifetime = NumberRange.new(2, 3.5)
			ash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
			ash.Color = ColorSequence.new(Color3.fromRGB(72, 65, 63), Color3.fromRGB(127, 105, 100))
			ash.Transparency = NumberSequence.new(0.67, 1)
			ash.EmissionDirection = Enum.NormalId.Top
			ash.Parent = ashOrigin
		end
		-- [승인된 실물 지형] 라이선스 등록·실제 로딩이 완료된 모델만 복제한다.
		local distantShips = {}
		-- [해안 원근층] CC0 절벽 원본 3종만 각 해역 바깥쪽에 추가한다.
		-- 실제 항구/물가에 존재하던 실물과 같은 수입 경로로 단 한번 로드한다.
		-- [실물 해안선 5차] 기존 승인 자연 메시로 사선 암반과 오목한 절벽 윗턱을 교차한다.
		-- 해역별 해안 모델 수량과 기등록 사용 권한 검사는 그대로 유지한다.
		-- 기존 해역별 5개 모델 예산과 모바일 1개 실물 제한은 유지한다.
		-- [CC0 신규 원경 3층] 기존 5개 실물 해안 슬롯 안에서만 문화권 지형을 교체한다.
		-- AssetIds에 등록·사용권한이 없는 원본은 기존 절벽·지반 메시를 그대로 유지한다.
		local depthCoast = if coast.id == "caribbean" or coast.id == "tropical" or coast.id == "gold_coast" then {
			{ AssetIds["Terrain/cliff-topdiagonal-rock"] and "cliff-topdiagonal-rock" or "cliff-diagonal-rock", 146, -473, -393 },
			{ "tree-palmbend", 70, -444, -353 },
			{ "cliff-cornerinnertop-rock", 124, -471, -388 }, { AssetIds["Terrain/cliff-top-rock"] and "cliff-top-rock" or "cliff-cornertop-rock", 92, 464, 401 },
			{ AssetIds["Terrain/platform-grass"] and "platform-grass" or "rock-largec", 70, 478, 410 },
		} elseif coast.id == "north_sea" or coast.id == "arctic" or coast.id == "cape" or coast.id == "atlantic_storm" then {
			{ AssetIds["Terrain/cliff-cornerinnertop-stone"] and "cliff-cornerinnertop-stone" or "cliff-cornerinnertop-rock", 158, 473, -401 },
			{ AssetIds["Terrain/cliff-stepscorner-rock"] and "cliff-stepscorner-rock" or "cliff-cornerinnerlarge-rock", 125, -472, 395 },
			{ "cliff-diagonal-rock", 137, 489, -425 },
			{ AssetIds["Terrain/cliff-waterfalltop-stone"] and "cliff-waterfalltop-stone" or "cliff-waterfall-stone", 123, -500, 384 },
			{ AssetIds["Terrain/cliff-cave-stone"] and "cliff-cave-stone" or "cliff-cornerlarge-rock", 102, -437, -410 },
		} else {
			{ "cliff-diagonal-rock", 146, -488, 375 }, { AssetIds["Terrain/cliff-blockhalf-rock"] and "cliff-blockhalf-rock" or "cliff-cornerinnertop-rock", 130, 495, -413 },
			{ AssetIds["Terrain/cliff-blockslopewalls-rock"] and "cliff-blockslopewalls-rock" or "cliff-blockslope-rock", 128, -496, 371 },
			{ "cliff-large-stone", 136, 486, -401 },
			{ AssetIds["Terrain/platform-stone"] and "platform-stone" or "rock-largec", 96, 438, 410 },
		}
		folder:SetAttribute("NavalDepthCoastCount", 0)
		task.delay(1.0, function()
			if not folder.Parent then return end
			-- Approved regional meshes may arrive after the initial scene opens.
			-- Wait only for the exact registered layers, then keep the existing fallback.
			if briefSea then
				local deadline = os.clock() + 4
				while folder.Parent do
					local assets = ReplicatedStorage:FindFirstChild("MareAssets")
					local naval = assets and assets:FindFirstChild("Naval")
					local waiting = false
					for _, band in { "near", "mid", "far" } do
						local key = "sea_" .. briefSea .. "_" .. band
						local model = naval and naval:FindFirstChild(key)
						if AssetIds["Naval/" .. key] and not (model and model:IsA("Model")
							and model:FindFirstChildWhichIsA("BasePart", true)) then waiting = true; break end
					end
					if not waiting or os.clock() >= deadline then break end
					task.wait(0.2)
				end
			end
			if not folder.Parent then return end
			local lib = ReplicatedStorage:FindFirstChild("MareAssets")
			-- Terrain이 비어 있어도 승인 Naval 전용 배경은 독립적으로 로드한다.
			if not lib then return end
			local shoreModels = {}
			for index, spec in coast.props do
				if not MOBILE_VFX or index <= 3 then table.insert(shoreModels, spec) end
			end
			local originalCoastCount = #shoreModels
			-- [연안 물결 시차] 물결은 돌출 실물 절벽의 기슭에서만 솟고,
			-- 모바일은 한 곳, PC는 두 곳까지만 쓴다. 장면 종료 시 기존 oceanNodes가 해제한다.
			local shoreBreakCount = 0
			folder:SetAttribute("NavalDepthShoreBreakCount", 0)
			for index, spec in depthCoast do
				if (not MOBILE_VFX or index <= 1) and AssetIds["Terrain/" .. spec[1]] then
					table.insert(shoreModels, spec)
				end
			end
			-- [승인 해역 배경] 기존 해안 배치 반복문에 정확한 원본만 전달한다.
			-- 전투 수치와 충돌을 바꾸지 않고, 실제 복제에 성공한 층만 별도 기록한다.
			if briefSea then
				for _, layer in {
					{ "near", 18, 105, -40 },
					{ "mid", if MOBILE_VFX then 90 else 120, -310, -95 },
					{ "far", if MOBILE_VFX then 350 else 500, 0, if MOBILE_VFX then -475 else -620 },
				} do
					local asset = "sea_" .. briefSea .. "_" .. layer[1]
					if AssetIds["Naval/" .. asset] then
						table.insert(shoreModels, { asset, layer[2], layer[3], layer[4], "Naval", string.upper(layer[1]) })
					elseif RunService:IsStudio() then
						print("[QA] ASSET_SOURCE_DEMAND Naval/" .. asset)
					end
				end
			end
			for index, spec in shoreModels do
				local kind = spec[5] or "Terrain"
				local group = lib:FindFirstChild(kind)
				local template = group and group:FindFirstChild(spec[1])
				if template and template:IsA("Model") and AssetIds[kind .. "/" .. spec[1]] and template:FindFirstChildWhichIsA("BasePart", true) then
					local model = template:Clone()
					local briefBand = spec[6]
					local farShore = index > originalCoastCount and not briefBand or briefBand == "FAR"
					-- [실거리 3층] 원경은 기존 해안선보다 먼 곳에 낮게 배치한다.
					-- 모바일에서는 물 바깥으로 크게 밀리지 않게 거리를 더 적게 늘린다.
					local depthDistance = if farShore and not briefBand then (if MOBILE_VFX then 1.10 else 1.25) else 1
					for _, node in model:GetDescendants() do
						if node:IsA("BasePart") then
							node.Anchored = true
							node.CanCollide, node.CanTouch, node.CanQuery = false, false, false
							-- [해안 소재] 근·중·원경 모두 미채색 기본 플라스틱만 복구한다.
							if farShore then node.CastShadow = false end
							if not node:FindFirstChildOfClass("SurfaceAppearance") and node.MaterialVariant == ""
								and (not node:IsA("MeshPart") or node.TextureID == "") then
								local specialMap = false
								for _, child in node:GetChildren() do
									if child:IsA("SpecialMesh") and child.TextureId ~= "" then specialMap = true; break end
									if (child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "" then specialMap = true; break end
								end
								if not specialMap and node.Transparency < 0.95 then
									-- 전용 지역 원본은 수입기 기본 회색만 복구하고 실제 원색은 유지한다.
									local low = math.min(node.Color.R, node.Color.G, node.Color.B)
									local high = math.max(node.Color.R, node.Color.G, node.Color.B)
									local defaultGray = math.abs(node.Color.R - 163 / 255) <= 1 / 255
										and math.abs(node.Color.G - 162 / 255) <= 1 / 255 and math.abs(node.Color.B - 165 / 255) <= 1 / 255
									if (if briefBand then defaultGray else low >= 0.35 and high - low <= 0.10)
										and (node.Material == Enum.Material.Plastic or node.Material == Enum.Material.SmoothPlastic) then
										local role = node.Name:lower()
										if role:find("trunk", 1, true) or role:find("bark", 1, true) or role:find("branch", 1, true) then
											node.Material, node.Color = Enum.Material.Wood, Color3.fromRGB(116, 83, 53)
										elseif role:find("leaf", 1, true) or role:find("leaves", 1, true) or role:find("grass", 1, true) or role:find("foliage", 1, true) then
											node.Material, node.Color = Enum.Material.Grass, Color3.fromRGB(87, 137, 65)
										elseif role:find("sand", 1, true) or role:find("beach", 1, true) then
											node.Material, node.Color = Enum.Material.Sand, Color3.fromRGB(194, 168, 122)
										elseif role:find("snow", 1, true) or role:find("ice", 1, true) then
											node.Material, node.Color = Enum.Material.Snow, Color3.fromRGB(225, 234, 239)
										elseif role:find("rock", 1, true) or role:find("cliff", 1, true) or role:find("stone", 1, true) then
											node.Material, node.Color = Enum.Material.Rock, Color3.fromRGB(137, 126, 105)
										end
									end
									if farShore and not briefBand then node.Color = node.Color:Lerp(skyColor, if mode == "fog" then 0.34 else 0.22) end
								end
							end
						end
					end
					model.Name = "NavalCoast"
					model:SetAttribute("NavalSceneryBand", briefBand or (if farShore then "FAR" else "MID"))
					if farShore and not briefBand then model:SetAttribute("NavalDepthCliff", true) end
					model.Parent = folder
					local ok = pcall(function()
						local _, dims = model:GetBoundingBox()
						model:ScaleTo(model:GetScale() * spec[2] * (if farShore and not briefBand then 0.82 else 1) / math.max(dims.X, dims.Z, 0.01))
						local box, ext = model:GetBoundingBox()
						local bottom = box.Position - Vector3.new(0, ext.Y * 0.5, 0)
						-- 먼 해안 원본은 수면 경계 안에서 배경 깊이를 유지한다.
						local maxCenter = math.max(0, oceanSpan * 0.5 - ext.Z * 0.5 - 4)
						local z = if briefBand == "FAR" then math.clamp(spec[4] * depthDistance, -maxCenter, maxCenter) else spec[4] * depthDistance
						local target = ORIGIN + Vector3.new(spec[3] * depthDistance, 0, z)
						model:PivotTo(CFrame.new(target - bottom) * model:GetPivot())
					end)
					if not ok then model:Destroy()
					elseif briefBand then
						model:SetAttribute("NavalBriefAssetKey", kind .. "/" .. spec[1])
						folder:SetAttribute("NavalBriefPlaced_" .. briefBand, spec[1])
					elseif index > originalCoastCount then
						folder:SetAttribute("NavalDepthCoastCount", (folder:GetAttribute("NavalDepthCoastCount") or 0) + 1)
						if shoreBreakCount < (if MOBILE_VFX then 1 else 2)
							and string.find(spec[1], "cliff", 1, true) then
							local surf = Instance.new("Attachment")
							surf.Name = "NavalCliffShoreWash"
							surf.WorldCFrame = CFrame.new(ORIGIN + Vector3.new(spec[3] * depthDistance * 0.97,
									0.48, spec[4] * depthDistance * 0.97))
							surf.Parent = workspace.Terrain
							local wash = Instance.new("ParticleEmitter")
							wash.Texture = "rbxasset://textures/particles/smoke_main.dds"
							wash.Color = ColorSequence.new(foamColor, Color3.fromRGB(229, 244, 247))
							wash.Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 0.58),
								NumberSequenceKeypoint.new(0.65, 0.81),
								NumberSequenceKeypoint.new(1, 1),
							})
							wash.Size = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 1.2),
								NumberSequenceKeypoint.new(0.45, if mode == "storm" then 8 else 4.5),
								NumberSequenceKeypoint.new(1, 0),
							})
							wash.Speed = NumberRange.new(0.6, if mode == "storm" then 7 else 3.6)
							wash.Lifetime = NumberRange.new(0.65, 1.4)
							wash.SpreadAngle = Vector2.new(128, 15)
							wash.EmissionDirection = Enum.NormalId.Top
							wash.Rate = if MOBILE_VFX then 2 else (if mode == "storm" then 5 else 3)
							wash.Drag = 2.6
							wash.Parent = surf
							table.insert(oceanNodes, surf)
							shoreBreakCount += 1
							folder:SetAttribute("NavalDepthShoreBreakCount", shoreBreakCount)
						end
					end
				end
			end
			-- [원경 항해선] 실물 범선이 이미 로드된 경우에만 멀리 이동하는 해상 교통을 표현한다.
			local naval = lib:FindFirstChild("Naval")
			if naval and not MOBILE_VFX and coast.id ~= "arctic" then
				for i = 1, 2 do
					local shipName = if i == 1 then "boat-sail-a" else "ship-small"
					local template = naval:FindFirstChild(shipName)
					if template and template:IsA("Model") and AssetIds["Naval/" .. shipName] then
						-- [진짜 원경 실루엣] 두 번째 배가 수면 밖 X=1115로 벗어나던 좌표를 수정한다.
						-- 두 배 모두 물 표면 안쪽 수평선에 작게 배치해 전투 함대와 깊이를 분리한다.
						local distant = placeShip(folder, shipName,
							ORIGIN + Vector3.new(if i == 1 then -360 else 370, 0, -535 - i * 18),
							20 + i * 3, i * 0.45)
						distant.Name = "NavalDistantMerchant"
						distant:SetAttribute("NavalSceneryBand", "FAR")
						table.insert(distantShips, { model=distant, start=distant:GetPivot(), speed=i })
					end
				end
			end
		end)
		-- [연출 갱신] 움직이는 구름·거품·해무·번개만 저빈도로 갱신한다.
		local tickSum = 0
		local elapsed = 0
		local startClock = lighting.ClockTime
		local nextLightAt = 0
		local daylightMix = if phase == "night" then 0 else 1
		local envConnection
		envConnection = RunService.Heartbeat:Connect(function(dt)
			if not folder.Parent then
				envConnection:Disconnect()
				return
			end
			tickSum += dt
			if tickSum < (if Pose.visualTier() <= 2 then 0.20 else 0.10) then return end
			elapsed += tickSum
			tickSum = 0
			local quality = Pose.visualTier()
			local scale = Pose.visualScale()
			weatherEnv.precipFocus = NavalWeather.followPrecip(weatherNodes, weatherEnv.precipFocus, workspace.CurrentCamera, weatherEnv.api)
			bloom.Enabled = quality >= 3
			bloom.Intensity = 0.19 * scale
			sunRays.Intensity = if mode == "storm" or phase == "night" then 0 else daylightMix * 0.07 * scale
			-- [품질별 입자] 기존 종류별 방출량을 유지하고 공통 품질 비율만 적용한다.
			for _, anchor in oceanNodes do
				local emitter = anchor:FindFirstChildOfClass("ParticleEmitter")
				local baseRate = if anchor.Name == "NavalOceanFoam" then (if mode == "storm" then 3.1 else 1.8)
					elseif anchor.Name == "NavalCoastBreakers" then (if mode == "storm" then 5 else 2.6)
					elseif anchor.Name == "NavalCliffShoreWash" then (if mode == "storm" then 5 else 3)
					elseif anchor.Name == "NavalVolcanicAsh" then 9 else nil
				if emitter and baseRate then
					local rate = baseRate * scale
					if emitter.Rate ~= rate then emitter.Rate = rate end
				end
			end
			if oceanReady then oceanTerrain.WaterReflectance = (0.08 + 0.07 * daylightMix) * scale end
			-- [해상 시간 순환] 지상과 같은 12분 주기. 기존 환경 틱에서 0.5초마다 자연광만 갱신한다.
			-- 촬영 등 시각 전달이 없는 기존 호출은 지정된 해역 분위기를 그대로 유지한다.
			if opts.clockTime ~= nil and elapsed >= nextLightAt then
				nextLightAt = elapsed + 0.5
				local clock = (startClock + elapsed * (24 / 720)) % 24
				local daylight = math.clamp(math.sin((clock - 6) * math.pi / 12) * 1.15 + 0.16, 0, 1)
				daylightMix = daylight
				local dawn = math.max(0, 1 - math.abs(clock - 6.5) / 2.5)
				local dusk = math.max(0, 1 - math.abs(clock - 18.5) / 2.5)
				local nextPhase = if clock < 5 or clock >= 20 then "night"
					elseif clock < 8 then "dawn" elseif clock < 17 then "day" else "sunset"
				if phase ~= nextPhase then
					phase = nextPhase
					folder:SetAttribute("NavalTimePhase", phase)
				end
				folder:SetAttribute("NavalClockTime", clock)
				lighting.ClockTime = clock
				local horizon = Color3.fromRGB(78, 99, 149):Lerp(Color3.fromRGB(210, 235, 249), daylight)
					:Lerp(Color3.fromRGB(178, 199, 232), dawn * 0.65)
					:Lerp(Color3.fromRGB(255, 190, 142), dusk * 0.65)
				skyColor = coast.sky:Lerp(horizon, 0.60 - daylight * 0.28)
				if mode == "snow" then skyColor = skyColor:Lerp(Color3.fromRGB(130, 157, 194), 0.23) end
				lighting.FogColor = skyColor
				lighting.OutdoorAmbient = Color3.fromRGB(205, 216, 232):Lerp(
					if mode == "storm" then Color3.fromRGB(101, 117, 130) else Color3.fromRGB(153, 174, 184), daylight)
				lighting.Ambient = Color3.fromRGB(185, 199, 218):Lerp(savedLighting.indoorAmbient, daylight)
				lighting.ExposureCompensation = math.max(savedLighting.exposure, 1.55) * (1 - daylight) + savedLighting.exposure * daylight
				atmosphere.Color = skyColor:Lerp(Color3.fromRGB(222, 231, 238), 0.20 + daylight * 0.15)
				atmosphere.Decay = Color3.fromRGB(90, 125, 170):Lerp(coast.sky:Lerp(Color3.fromRGB(113, 154, 186), 0.39), daylight)
					:Lerp(Color3.fromRGB(216, 153, 120), dusk * 0.65)
				atmosphere.Glare = if mode == "storm" then 0 else daylight * 0.22
				clouds.Color = if mode == "storm" then Color3.fromRGB(70, 78, 99)
					elseif mode == "snow" then Color3.fromRGB(115, 136, 170):Lerp(Color3.fromRGB(154, 172, 202), daylight)
					else Color3.fromRGB(110, 124, 157):Lerp(Color3.fromRGB(233, 232, 220), daylight)
						:Lerp(Color3.fromRGB(192, 192, 223), dawn * 0.65):Lerp(Color3.fromRGB(230, 171, 146), dusk * 0.65)
				sunRays.Intensity = if mode == "storm" then 0 else daylight * 0.07 * scale
				colorGrade.TintColor = Color3.fromRGB(208, 224, 250):Lerp(Color3.fromRGB(241, 249, 255), daylight)
					:Lerp(Color3.fromRGB(205, 219, 245), dawn * 0.65):Lerp(Color3.fromRGB(255, 220, 188), dusk * 0.65)
				colorGrade.Saturation = if mode == "storm" then -0.24 else -0.12 * (1 - daylight)
				colorGrade.Contrast = if mode == "storm" then 0.09 else 0.015 + 0.020 * daylight
				if mode ~= "storm" then colorGrade.Brightness = 0.20 - 0.175 * daylight end
				foamColor = Color3.fromRGB(123, 163, 198):Lerp(Color3.fromRGB(198, 238, 237), daylight)
				if oceanReady then
					oceanTerrain.WaterReflectance = (0.08 + 0.07 * daylight) * scale
					-- 실제 Terrain 수면을 갱신한다. 숨겨진 평면의 색만 바뀌지 않게 한다.
					local tideColor = coast.water:Lerp(Color3.fromRGB(17, 37, 54), 0.12 + (1 - daylight) * 0.24)
					if oceanTerrain.WaterColor ~= tideColor then oceanTerrain.WaterColor = tideColor end
				end
			end
			-- 기본 파도·하늘은 엔진이 움직인다. 매 프레임 사각형/구체를 갱신하지 않는다.
			if #distantShips > 0 then
				-- [원경 항해선] 같은 시간축을 공유하고 기존 항로와 부유 모션은 유지한다.
				local driftTime, bobTime = elapsed * 0.055, elapsed * 1.2
				for _, merchant in distantShips do
					if merchant.model.Parent then
						local pivot = merchant.start * CFrame.new(math.sin(driftTime + merchant.speed) * 50,
							math.sin(bobTime + merchant.speed) * 0.27, 0)
						if merchant.model:GetPivot() ~= pivot then merchant.model:PivotTo(pivot) end
					end
				end
			end
			-- [날씨 갱신] 번개는 가시거리 밖의 단발 배경 효과로만 처리한다.
			local waterColor = coast.water:Lerp(foamColor,
				0.035 + math.sin(elapsed * (if mode == "storm" then 1.5 else 0.6)) * 0.012)
			if sea.Color ~= waterColor then sea.Color = waterColor end
			if weatherEnv.storm then
				local reduced = weatherEnv.gui.ReducedMotionEnabled
				local pulse, serial = NavalWeather.stepLightning(weatherEnv.storm, elapsed, not reduced and quality >= 2)
				if pulse > 0 and not weatherEnv.lightning and workspace.CurrentCamera then
					weatherEnv.lightning = NavalWeather.makeLightning(folder, weatherEnv.api, MOBILE_VFX)
				end
				if weatherEnv.lightning then weatherEnv.lightning:show(pulse, serial, workspace.CurrentCamera) end
				local brightness = 0.20 - 0.175 * daylightMix
				if colorGrade.Brightness ~= brightness then colorGrade.Brightness = brightness end
			end
		end)
		folder.Destroying:Connect(function()
			envConnection:Disconnect()
			-- [전투 종료 복원] 해상전용 하늘/바다 효과를 남기지 않아 탐험·항해 장면을 보호한다.
			for _, anchor in oceanNodes do anchor:Destroy() end
			for _, anchor in weatherNodes do anchor:Destroy() end
			lighting.ClockTime, lighting.FogColor = savedLighting.clock, savedLighting.fogColor
			lighting.FogStart, lighting.FogEnd = savedLighting.fogStart, savedLighting.fogEnd
			lighting.OutdoorAmbient = savedLighting.ambient
			lighting.Ambient, lighting.ExposureCompensation = savedLighting.indoorAmbient, savedLighting.exposure
			lighting.ShadowSoftness = savedLighting.shadowSoftness
			if savedAtmosphere and atmosphere.Parent then
				atmosphere.Density, atmosphere.Offset = savedAtmosphere.density, savedAtmosphere.offset
				atmosphere.Color, atmosphere.Decay = savedAtmosphere.color, savedAtmosphere.decay
				atmosphere.Glare, atmosphere.Haze = savedAtmosphere.glare, savedAtmosphere.haze
			elseif not originalAtmosphere then atmosphere:Destroy() end
			if savedClouds and clouds.Parent then
				clouds.Cover, clouds.Density, clouds.Color = savedClouds.cover, savedClouds.density, savedClouds.color
			elseif not originalClouds then clouds:Destroy() end
			bloom:Destroy()
			sunRays:Destroy()
			colorGrade:Destroy()
		end)
	end

	-- [후미 흰 포말] 환경별 선박 속력만 따라가는 엔진 내장 입자.
	-- 카드 대결은 제외하며 모바일 2척/PC 6척까지, 장면 종료 시 Terrain Attachment를 정리한다.
	local wakeAttachments, wakeCount = {}, 0
	folder.Destroying:Connect(function()
		for _, anchor in wakeAttachments do
			if anchor.Parent then anchor:Destroy() end
		end
	end)
	-- [36척 해전 실물] 선박 구매·저장 ID를 유지하면서 등록된 V5 모델만 우선 수입한다.
	-- 터치 기기에서는 경량판을, 미등록 모델은 기존 원본을 그대로 사용한다.
	local function newShip(asset, length, pos, theta, tint, shipId, assetGroup, refit)
		if shipId and not assetGroup then
			local full, light = shipId .. "-v5", shipId .. "-v5-mobile"
			local fullRegistered, lightRegistered = AssetIds["Naval/" .. full], AssetIds["Naval/" .. light]
			if lightRegistered and (Pose.visualTier() <= 2 or not fullRegistered) then
				asset = light
			elseif fullRegistered then
				local library = ReplicatedStorage:FindFirstChild("MareAssets")
				asset = ShipDefs.silhouetteModelName(shipId, AssetIds,
					library and library:FindFirstChild("Naval"), Pose.visualTier() <= 2) or full
			end
		end
		if shipId and refit and not assetGroup then
			asset = ShipDefs.refitModelName(shipId, refit.cannonId, refit.plating, AssetIds, Pose.visualTier() <= 2) or asset
		end
		-- 카드 전용 모드는 기존 상태 구조의 좌표만 유지한다. 함선 메시나 프록시 파츠를 만들지 않는다.
		local m
		if opts.cardOnly then
			m = Instance.new("Model")
			m.WorldPivot = CFrame.new(ORIGIN + pos)
			m.Parent = folder
		else
			m = placeShip(folder, asset, ORIGIN + pos, length, 0, tint, assetGroup)
		end
		local base = m:GetPivot()
		local rot = base - base.Position
		local wakeAnchor, wakeFoam
		if not assetGroup and not opts.cardOnly and wakeCount < (if MOBILE_VFX then 2 else 6) then
			wakeAnchor = Instance.new("Attachment")
			wakeAnchor.Name = "NavalSternFoam"
			wakeAnchor.WorldCFrame = CFrame.new(ORIGIN + pos)
			wakeAnchor.Parent = workspace.Terrain
			wakeFoam = Instance.new("ParticleEmitter")
			wakeFoam.Texture = "rbxasset://textures/particles/smoke_main.dds"
			wakeFoam.Color = ColorSequence.new(Color3.fromRGB(214, 244, 248), Color3.fromRGB(129, 194, 207))
			wakeFoam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.39),
				NumberSequenceKeypoint.new(0.55, 0.65),
				NumberSequenceKeypoint.new(1, 1),
			})
			wakeFoam.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.9),
				NumberSequenceKeypoint.new(0.4, if MOBILE_VFX then 2.8 else 4.1),
				NumberSequenceKeypoint.new(1, 0),
			})
			wakeFoam.Speed = NumberRange.new(0.8, 2.6)
			wakeFoam.Lifetime = NumberRange.new(0.8, 1.4)
			wakeFoam.SpreadAngle = Vector2.new(85, 18)
			wakeFoam.EmissionDirection = Enum.NormalId.Top
			wakeFoam.Drag = 2.4
			wakeFoam.Enabled = false
			wakeFoam.Rate = 0
			wakeFoam.Parent = wakeAnchor
			table.insert(wakeAttachments, wakeAnchor)
			wakeCount += 1
		end
		folder:SetAttribute("NavalWakeSourceCount", wakeCount)
		local beam = nil
		if not assetGroup and not opts.cardOnly then
			local size = m:GetExtentsSize()
			beam = NavalHullContact.beam(length, math.min(size.X, size.Z))
		end
		return { model = m, pos = pos, theta = theta, speed = 0, rot = rot, y = base.Position.Y - ORIGIN.Y,
			length = length, beam = beam, fx = FX_PROFILES[shipId] or DEFAULT_FX, shipId = shipId,
			wake = wakeAnchor, wakeFx = wakeFoam, wakeNext = 0 }
	end
	local shipDef = ShipDefs.Ships[opts.shipId or ""]
	local myLen = if shipDef then math.clamp(26 + shipDef.hull * 0.1, 30, 52) else 40
	local myTop = (if shipDef then 12 + shipDef.speed * 1.2 else 19)
		* (1 + (opts.sim and opts.sim.me.duty and opts.sim.me.duty.speed or 0))
	local cannon = NC[SHIP_CANNON[opts.shipId or ""] or "demi"]
	local me = newShip(PLAYER_SHIP[opts.shipId] or "ship-medium", myLen, Vector3.new(-80, 0, 50), 0, nil, opts.shipId, nil, opts.shipRefit)
	if not opts.cardOnly then cameraView.deckEye = verifiedNavalDeck(folder, me.model) end
	me.supportCue = function(field, confirmedReceipt)
		if opts.cardOnly then return end
		if not confirmedReceipt then
			local duty = opts.sim and opts.sim.me.duty
			if not duty or type(duty[field]) ~= "number" or duty[field] <= 0 then return end
		end
		pcall(playNavalSupportShipVFX, folder, me, field, MOBILE_VFX)
	end
	if opts.shipRefit and opts.shipId then
		ShipDefs.applyRefitAppearance(me.model, opts.shipId, opts.shipRefit.cannonId, opts.shipRefit.plating, Color3.fromRGB)
		require(script.Parent.Flags).applySailDesign(me.model, opts.shipId, opts.shipRefit.sailDesign, ShipDefs, AssetIds)
	end
	local enemyDef = not opts.isBoss and opts.enemyShipId and ShipDefs.Ships[opts.enemyShipId]
	local enemyAsset = if opts.isBoss then "ship-pirate-large" elseif enemyDef then PLAYER_SHIP[opts.enemyShipId] or "ship-medium" else "ship-pirate-medium"
	local enemyLength = if opts.isBoss then 54 elseif enemyDef then math.clamp(24 + enemyDef.hull * 0.08, 30, 54) else 40
	local foe
	do
		-- 승인 등록된 신화 괴물 원본과 실제 스킨 뼈대가 로딩된 경우만 기존 전투 모델 경로로 연결한다.
		local id = opts.bossId
		if RunService:IsStudio() and opts.isBoss and (id == "kraken" or id == "sea_serpent" or id == "siren")
			and not AssetIds["Monsters/" .. id] then
			print("[QA] ASSET_SOURCE_DEMAND Monsters/" .. id)
		end
		if opts.isBoss and (id == "kraken" or id == "sea_serpent" or id == "siren") and AssetIds["Monsters/" .. id] then
			local library = ReplicatedStorage:FindFirstChild("MareAssets")
			local monsters = library and library:FindFirstChild("Monsters")
			local source = monsters and monsters:FindFirstChild(id)
			if source and source:IsA("Model") and source:FindFirstChildWhichIsA("MeshPart", true)
				and source:FindFirstChildWhichIsA("Bone", true) then
				local creature = newShip(id, enemyLength, Vector3.new(80, 0, -50), math.pi, nil, nil, "Monsters")
				if creature.model:FindFirstChildWhichIsA("MeshPart", true) and creature.model:FindFirstChildWhichIsA("Bone", true) then
					creature.isSeaCreature = true
					foe = creature
				else
					creature.model:Destroy()
				end
			end
		end
		if not foe then
			foe = if opts.enemyKind == "fort" then newShip("fortress", 68, Vector3.new(80, 0, -50), math.pi, nil, nil, "Castle") elseif opts.bossId == "ghost_ship" then newShip("ship-ghost", enemyLength, Vector3.new(80, 0, -50), math.pi, nil, "flying_dutchman") else newShip(enemyAsset, enemyLength, Vector3.new(80, 0, -50), math.pi, nil, if enemyDef then opts.enemyShipId else nil)
		end
		if opts.isBoss then
			folder:SetAttribute("NavalBossCreatureModel", if foe.isSeaCreature then id else "")
		end
	end
	-- Present only the exact committed quest target before any combat input or fire timers.
	if opts.objectiveIntroName and not opts.cardOnly and not opts.isBoss then
		playObjectiveIntro(folder, player, me, foe, opts.objectiveIntroName)
		if folder.Parent ~= workspace then return end
	end
	if opts.escort then
		opts.escort.ship = newShip(PLAYER_SHIP[opts.escort.shipId] or "ship-medium", 38, me.pos + Vector3.new(-45, 0, 28), 0, nil, opts.escort.shipId)
	end
	-- 적 호위선: 기존 퀘스트 종류별 승인 함선만 사용. 장식 호위선은 기존처럼 피해를 주지 않는다.
	local escorts = {}
	local escortCount = if opts.isBoss or opts.cardOnly or opts.enemyKind == "fort" or opts.enemyKind == "smuggler" then 0
		elseif opts.enemyKind == "pirate" or opts.enemyKind == "escort" then 1 else 2
	for i = 1, escortCount do
		local supportId = if opts.enemyKind == "warship" then "frigate" elseif opts.enemyKind == "supply" then "brigantine" else nil
		local e = newShip(if supportId then PLAYER_SHIP[supportId] or "ship-small" else "ship-pirate-small", 28, Vector3.new(80 + i * 40, 0, -70 + i * 80), math.pi + (i - 1.5) * 0.4, nil, supportId)
		e.speed = 5
		table.insert(escorts, e)
	end

	-- 아군 함대: 기함 뒤에서 대형을 짜고 따라오며 함께 포격한다 (연출용, 결과는 서버가 정한 대로)
	local allies = {}
	do
		local ShipsMod = require(script.Parent:WaitForChild("Ships")).Ships
		local fleetIds = table.clone(opts.fleetIds or {})
		-- 구매형 호위함은 기존 보유 수량에서 생성한다. 저장된 선박 ID는 바꾸지 않는다.
		local ownedCount = if opts.sim and opts.sim.me and opts.sim.me.escortCount ~= nil then opts.sim.me.escortCount
			else math.max(0, #(opts.fleet or {}) - #fleetIds)
		if not opts.cardOnly and not opts.card then
			for _ = 1, math.clamp(math.floor(ownedCount), 0, 3) do table.insert(fleetIds, "brigantine") end
		end
		for i, id in fleetIds do
			if i > 7 then break end
			local fd = ShipsMod[id]
			if fd then
				local len = math.clamp(24 + fd.hull * 0.08, 26, 44)
				local side = if i % 2 == 1 then 1 else -1
				local al = newShip(PLAYER_SHIP[id] or "ship-small", len, me.pos + Vector3.new(-26 * math.ceil(i / 2), 0, 22 * side * math.ceil(i / 2)), 0, nil, id)
				al.nc = NC[SHIP_CANNON[id] or "demi"]
				al.cannonCount = fd.cannons
				al.model:SetAttribute("NavalPurchasedEscort", i > #(opts.fleetIds or {}))
				al.slot = Vector3.new(-30 * math.ceil(i / 2), 0, 24 * side * math.ceil(i / 2))
				al.topSpeed = 12 + fd.speed * 1.2
				al.nextFire = os.clock() + 2 + i * 0.6
				table.insert(allies, al)
			end
		end
	end

	-- [야간 조명] 선체 외곽색은 제거하고 기함과 적 기함의 기존 갑판 등불만 유지한다.
	if not opts.cardOnly then
		folder:SetAttribute("NavalAlliedShipCount", #allies)
		for _, group in { { me }, { foe }, allies, escorts } do
			for _, sh in group do
				local enemy = sh == foe or table.find(escorts, sh) ~= nil
				sh.model:SetAttribute("NavalShipRole", if enemy then "enemy" elseif sh == me then "flagship" else "ally")
				if not sh.isSeaCreature then
					if sh == me or sh == foe then
						local rootPart = sh.model.PrimaryPart or sh.model:FindFirstChildWhichIsA("BasePart", true)
						if rootPart then
							local box, size = sh.model:GetBoundingBox()
							local anchor = Instance.new("Attachment")
							anchor.Name = "NavalNightDeckLight"
							anchor.Parent = rootPart
							-- 실촬영 47072340177: 선체·돛이 거의 검게 보였다. 기존 등불 2개만 더 넓게 비춘다.
							anchor.WorldPosition = box.Position + Vector3.new(0, size.Y * 0.32, 0)
							local lamp = Instance.new("PointLight")
							lamp.Color = Color3.fromRGB(240, 232, 211)
							lamp.Range = if MOBILE_VFX then 42 else 55
							lamp.Brightness = 2.6
							lamp.Shadows = false
							lamp.Enabled = folder:GetAttribute("NavalTimePhase") == "night"
							lamp.Parent = anchor
							sh.nightLamp = lamp
						end
					end
				end
			end
		end
	end

	local cam = workspace.CurrentCamera
	if not opts.cardOnly then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = 62
	end

	local battleViewport = cam.ViewportSize -- [상단 HUD] 폰 가로/세로에서 체력·바람·전술을 분리한다.
	local thumbLandscape = MOBILE_VFX and battleViewport.X >= 520 and battleViewport.X > battleViewport.Y
	local lowLandscape = thumbLandscape and battleViewport.Y < MobileUI.ShortHeight
	local gui = Instance.new("ScreenGui")
	gui.Name = "BattleGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = if opts.cardOnly then 56 else 30
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	if opts.cardOnly then
		gui.Enabled = false -- 전용 카드판이 준비되는 동안 해전 HUD를 한 프레임도 그리지 않는다.
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	if opts.cardOnly then
		local backdrop = Instance.new("ScreenGui")
		backdrop.Name = "CardBattleBackdrop"
		backdrop.ResetOnSpawn = false
		backdrop.ScreenInsets = Enum.ScreenInsets.None
		backdrop.ClipToDeviceSafeArea = false
		backdrop.DisplayOrder = 55
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Color3.fromRGB(12, 32, 49)
		fill.BorderSizePixel = 0
		fill.Parent = backdrop
		backdrop.Parent = gui.Parent
		gui.Destroying:Connect(function() backdrop:Destroy() end)
	end

	local party = { members = {} }
	if not opts.cardOnly then
		for index = 1, 3 do
			local data = opts.crewPortraits and opts.crewPortraits[index]
			if data and (type(data[1]) == "number" or type(data[1]) == "string") and (tonumber(data[1]) or 0) > 0 then
				table.insert(party.members, { index = index, data = data })
			end
		end
	end
	local hasParty = #party.members > 0

	if not opts.cardOnly and opts.questObjective then
		require(script.Parent:WaitForChild("ObjectiveHud")).mount(gui, "NavalObjectiveHud", opts.questObjective, {
			z = 24,
			-- 양쪽 선체·함대와 조타 안내 아래의 빈 중앙 줄을 쓴다.
			position = function(width, height)
				local side = if width < 520 or width <= height then 10 else math.floor(width * 0.28)
				if hasParty then
					local layout = navalPartyLayout(width, height, true, #party.members)
					if width < 720 then return layout.objectiveX, 10, layout.objectiveY end
					return math.max(side, layout.partyRight + 10), side, 68
				end
				return side, side, 68
			end,
		}, { Instance = Instance, Enum = Enum, UDim2 = UDim2, Vector2 = Vector2, Color3 = Color3 })
	end

	local function bar(side, name)
		local back = Instance.new("Frame")
		back.AnchorPoint = Vector2.new(if side == "L" then 0 else 1, 0)
		back.Position = UDim2.new(if side == "L" then 0 else 1, if side == "L" then MobileUI.BattleEdge + 56 else -MobileUI.BattleEdge, 0, 8)
		back.Size = UDim2.new(if battleViewport.X < 520 then 0.21 elseif battleViewport.X < 720 then 0.23 else 0.25, 0, 0, 18)
		back.BackgroundColor3 = Color3.fromRGB(26, 34, 40)
		back.BackgroundTransparency = MobileUI.BattlePanelAlpha
		back.BorderSizePixel = 0
		back.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = back
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(214, 170, 82)
		st.Thickness = MobileUI.BattleStroke
		st.Parent = back
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = if side == "L" then Color3.fromRGB(91, 181, 120) else Color3.fromRGB(214, 82, 76)
		fill.BorderSizePixel = 0
		fill.Parent = back
		local c2 = Instance.new("UICorner")
		c2.CornerRadius = UDim.new(0, 8)
		c2.Parent = fill
		local nm = label(gui, name, 14)
		nm.AnchorPoint = Vector2.new(if side == "L" then 0 else 1, 0)
		nm.Position = UDim2.new(if side == "L" then 0 else 1, if side == "L" then MobileUI.BattleEdge else -MobileUI.BattleEdge, 0, 12)
		nm.Size = UDim2.new(if battleViewport.X < 480 then 0.23 elseif battleViewport.X < 720 then 0.27 else 0.33, 0, 0, 20)
		nm.TextTruncate = Enum.TextTruncate.AtEnd
		nm.TextXAlignment = if side == "L" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		nm.TextSize = if battleViewport.X < 480 then 11 else 14
		nm.Visible = false -- 함수 내부 이름 참조만 유지, 양쪽 선체 위 문구 없음
		-- 막대 위에 선체 % 숫자를 크게 표시한다
		local pct = label(back, "100%", 14, Color3.fromRGB(255, 255, 255), true)
		pct.TextStrokeColor3 = Color3.fromRGB(12, 24, 35)
		pct.TextStrokeTransparency = 0.55
		pct.Size = UDim2.fromScale(1, 1)
		pct.ZIndex = 5
		return fill, pct, nm
	end
	local meFill, mePct = bar("L", "우리 배")
	local foeFill, foePct = bar("R", opts.enemyName or "해적선")
	if opts.bossId and BossDefs.Patterns[opts.bossId] then
		foe.bossPhase = 1
		foe.patterns = BossDefs.Patterns[opts.bossId]
		for _, threshold in { 0.15, 0.40, 0.70 } do
			local tick = Instance.new("Frame")
			tick.Size = UDim2.new(0, 2, 1, 0)
			tick.Position = UDim2.fromScale(threshold, 0)
			tick.BackgroundColor3 = Color3.fromRGB(255, 220, 145)
			tick.BorderSizePixel = 0
			tick.ZIndex = 6
			tick.Parent = foeFill.Parent
		end
		foe.phaseLabel = label(gui, "1단계 · " .. foe.patterns[1].name, 18, Color3.fromRGB(255, 218, 142), true)
		foe.phaseLabel.AnchorPoint = Vector2.new(0.5, 0)
		foe.phaseLabel.Position = UDim2.new(0.5, 0, 0, 80)
		foe.phaseLabel.Size = UDim2.fromOffset(math.min(300, battleViewport.X - 32), 28)
		foe.phaseLabel.ZIndex = 25
		gui:SetAttribute("NavalBossPhase", 1)
	end
	if opts.escort then
		local e = opts.escort
		e.label = label(gui, string.format("상선 보호 %d/%d", e.hull, e.maxHull), 18, Color3.fromRGB(160, 235, 190), true)
		e.label.AnchorPoint = Vector2.new(0.5, 0)
		e.label.Position = UDim2.new(0.5, 0, 0, 80)
		e.label.Size = UDim2.fromOffset(math.min(240, battleViewport.X - 32), 26)
		e.label.BackgroundColor3 = Color3.fromRGB(24, 35, 39)
		e.label.BackgroundTransparency = 0.2
		e.label.ZIndex = 25
	end
	-- [함선 버프 표시] 기함 내구 막대의 아래쪽 3픽셀을 실제 스킬 남은 시간 표시로 쓴다.
	local buffFill = Instance.new("Frame")
	buffFill.Name = "ShipSkillBuffProgress"
	buffFill.Position = UDim2.new(0, 0, 1, -3)
	buffFill.Size = UDim2.new(0, 0, 0, 3)
	buffFill.BorderSizePixel = 0
	buffFill.BackgroundColor3 = Color3.fromRGB(160, 226, 255)
	buffFill.ZIndex = 6
	buffFill.Parent = meFill.Parent

	-- 선단 카드: 대항해시대 온라인처럼 우리 배와 적 배를 카드로 늘어놓고, 배마다 선체 막대를 보여 준다
	local function cardRow(anchorX, posX, posY, color)
		local row = Instance.new("Frame")
		row.AnchorPoint = Vector2.new(anchorX, 0)
		row.Position = UDim2.new(posX, if anchorX == 1 then -MobileUI.BattleEdge else MobileUI.BattleEdge + 56, 0, posY)
		row.Size = UDim2.fromOffset(0, 34)
		row.AutomaticSize = Enum.AutomaticSize.X
		row.BackgroundTransparency = 1
		row.Parent = gui
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.Padding = UDim.new(0, 6)
		l.HorizontalAlignment = if anchorX == 1 then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
		l.Parent = row
		return row
	end
	local function card(row, name, color, star)
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(if star then 76 else 62, 34)
		f.BackgroundColor3 = Color3.fromRGB(26, 34, 40)
		f.BackgroundTransparency = 0.15
		f.BorderSizePixel = 0
		f.Parent = row
		f.Visible = star or battleViewport.X >= 720 -- [좁은 화면] 양쪽 함대 카드가 서로 겹치지 않도록 기함 우선.
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = f
		local st = Instance.new("UIStroke")
		st.Color = if star then Color3.fromRGB(240, 205, 120) else Color3.fromRGB(110, 120, 140)
		st.Thickness = if star then 2 else 1
		st.Parent = f
		local nm = label(f, (if star then "★ " else "") .. name, 12, Color3.fromRGB(250, 236, 200))
		nm.Position = UDim2.fromOffset(4, 3)
		nm.Size = UDim2.new(1, -8, 0, 16)
		local back = Instance.new("Frame")
		back.Position = UDim2.new(0, 6, 0, 22)
		back.Size = UDim2.new(1, -12, 0, 6)
		back.BackgroundColor3 = Color3.fromRGB(40, 48, 62)
		back.BorderSizePixel = 0
		back.Parent = f
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 4)
		bc.Parent = back
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = color
		fill.BorderSizePixel = 0
		fill.Parent = back
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(0, 4)
		fc.Parent = fill
		return { frame = f, fill = fill, name = nm, color = color }
	end
	local myCards, foeCards = {}, {}
	do
		local mine = cardRow(0, 0, 32)
		party.fleetRow = mine
		table.insert(myCards, { c = card(mine, opts.shipName or "기함", Color3.fromRGB(91, 181, 120), true), share = 1 })
		for _, f in opts.fleet or {} do
			table.insert(myCards, { c = card(mine, f, Color3.fromRGB(91, 181, 120), false), share = 0.5 })
		end
		local theirs = cardRow(1, 1, 32)
		table.insert(foeCards, { c = card(theirs, opts.enemyName or "해적선", Color3.fromRGB(214, 82, 76), true), share = 1 })
		for i = 1, if opts.isBoss then 0 else 2 do
			table.insert(foeCards, { c = card(theirs, "호위선", Color3.fromRGB(214, 120, 76), false), share = 0.4 })
		end
	end
	-- 돛 조종: 바람을 등지면 빠르고 맞바람이면 느리다 (바람 방향은 화살표와 같다)
	local windRad = math.rad(opts.windAngle or 0)
	local windPower = math.clamp(opts.wind or 1, 0.4, 1.6)
	local function windFactor(theta)
		-- 배의 진행 방향과 바람이 불어가는 방향이 같으면 +1(순풍), 반대면 -1(맞바람)
		local c = math.cos(theta - windRad)
		return 1 + c * 0.32 * windPower
	end
	-- 동료 조언 띠: 항해사·포수 등이 상황을 보고 한마디 (한 번에 하나, 같은 말은 두 번까지)
	local adviceLine = label(gui, "", 14, Color3.fromRGB(48, 34, 22))
	if hasParty then adviceLine.Name = "NavalPartyAdvice" end
	adviceLine.AnchorPoint = Vector2.new(0.5, 0)
	adviceLine.ClipsDescendants = false
	adviceLine.TextXAlignment = Enum.TextXAlignment.Left
	do
		local function layoutAdvice()
			local width = if gui.AbsoluteSize.X > 0 then gui.AbsoluteSize.X else battleViewport.X
			if hasParty then
				local height = if gui.AbsoluteSize.Y > 0 then gui.AbsoluteSize.Y else battleViewport.Y
				local pos = navalPartyLayout(width, height, opts.questObjective ~= nil, #party.members)
				adviceLine.AnchorPoint = Vector2.zero
				adviceLine.Position = UDim2.fromOffset(pos.x, pos.adviceY)
				adviceLine.Size = UDim2.fromOffset(pos.adviceWidth, 18)
				adviceLine.TextSize = if width < 480 then 11 else 13
				return
			end
			local crewCount = math.min(3, math.max(1, #(opts.crewPortraits or {}) - 1))
			local x = MobileUI.BattleEdge + crewCount * (46 + MobileUI.Gap)
			local maxLeft = math.max(128, math.floor(width * 0.57) - x)
			adviceLine.AnchorPoint = if thumbLandscape then Vector2.new(0.5, 1) else Vector2.zero
			adviceLine.Position = if thumbLandscape then UDim2.new(0.5, 0, 1, -12) else UDim2.fromOffset(if width < 520 then MobileUI.BattleEdge else x, if width < 520 then 141 else 73)
			adviceLine.Size = UDim2.fromOffset(if thumbLandscape then math.min(320, math.floor(width * 0.39)) else math.min(220, maxLeft), if MOBILE_VFX then 60 else 66)
		end
		layoutAdvice()
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutAdvice)
	end
	if not hasParty then adviceLine.TextSize = if battleViewport.X < 480 then 12 else 13 end
	adviceLine.ZIndex = 25
	adviceLine.Active = false
	adviceLine.Visible = true -- [상단 중앙] 모바일에서도 동료 길잡이 도움말 표시.
	adviceLine.BackgroundColor3 = Color3.fromRGB(250, 241, 222)
	adviceLine.BackgroundTransparency = 1
	adviceLine.TextTransparency = 1
	adviceLine.TextStrokeTransparency = 1
	adviceLine.TextWrapped = not hasParty
	if hasParty then
		adviceLine.TextTruncate = Enum.TextTruncate.AtEnd
		adviceLine.TextStrokeColor3 = Color3.fromRGB(18, 23, 29)
	else
		local adviceCorner = Instance.new("UICorner")
		adviceCorner.CornerRadius = UDim.new(0, 14)
		adviceCorner.Parent = adviceLine
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode, edge.Color, edge.Thickness, edge.Parent = Enum.ApplyStrokeMode.Border, Color3.fromRGB(150, 110, 60), 1.5, adviceLine
		-- 판정이 끝난 뒤 비어 있는 대화 외곽이 남지 않게 배경 페이드와 같이 숨긴다.
		edge.Transparency = 1
		adviceLine:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function() edge.Transparency = adviceLine.BackgroundTransparency end)
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight, inset.Parent = UDim.new(0, 10), UDim.new(0, 10), adviceLine
	end
	local adviceNext, adviceShown = 0, {}
	local function navalSay(key, text, now, dutyField, receipt, crew, silentWeather)
		-- 일회성 회피 조언은 실제 유효 예고만, 직책은 기존 지원이 다시 발생한 경우만 표시한다.
		local incoming = key == "incoming"
		if hasParty then
			if not dutyField and not crew and not incoming then return false end
			if incoming and adviceShown[key] then return false end
			if not incoming and now < (adviceShown.dodgeUntil or 0) then return false end
		end
		if dutyField then
			if not receipt and (now < (adviceShown[key] or 0) or now < (adviceShown.dutyNext or 0)) then return false end
		elseif not incoming and adviceLine:GetAttribute("NavalDutyActive") then return false
		elseif not crew and (adviceShown[key] or 0) >= 2 then return false end
		if not dutyField and not crew and not incoming and now < adviceNext then return false end
		local support = receipt
		if dutyField then
			if not receipt then
				for _, info in (opts.sim and opts.sim.me.duty and opts.sim.me.duty.entries) or {} do
					if info.field == dutyField then support = info; break end
				end
			end
			if not support then return false end
		end
		local Tw = game:GetService("TweenService")
		-- 실제 직책 지원은 일반 조언 대기시간에 묻히지 않는다. 기존 효과/판정에는 관여하지 않는다.
		if adviceShown.fade then adviceShown.fade:Cancel(); adviceShown.fade = nil end
		if adviceShown.pulse then adviceShown.pulse:Cancel(); adviceShown.pulse = nil end
		local portrait
		local who = if support then support.id elseif crew then crew.memberId else nil
		if who then
			for _, p in gui:GetChildren() do
				if p.Name == "NavalCrewPortrait" and p:GetAttribute("CompanionId") == who then portrait = p; break end
			end
		end
		if dutyField then
			adviceShown[key] = now + (if dutyField == "speed" then 24 else 12)
			adviceShown.dutyNext = now + 3
		elseif not crew then
			adviceShown[key] = (adviceShown[key] or 0) + 1
		end
		adviceShown.serial = (adviceShown.serial or 0) + 1
		local serial = adviceShown.serial
		adviceNext = now + 9
		if incoming then adviceShown.dodgeUntil = now + 0.9 end
		adviceLine:SetAttribute("NavalDutyField", dutyField or "")
		adviceLine:SetAttribute("NavalDutyActive", support ~= nil)
		adviceLine.TextColor3 = if hasParty then Color3.fromRGB(255, 239, 201) else Color3.fromRGB(48, 34, 22)
		local cue = "sfx_bell"
		if support then
			local cues = {
				speed = {Color3.fromRGB(145, 218, 245), "sfx_rope_release"},
				cannon = {Color3.fromRGB(255, 184, 125), "sfx_cannon_reload"},
				melee = {Color3.fromRGB(255, 218, 143), "sfx_horn"},
				pump = {Color3.fromRGB(151, 205, 255), "sfx_metal_clash"},
				repair = {Color3.fromRGB(242, 190, 118), "sfx_workshop_chop"},
				medic = {Color3.fromRGB(150, 230, 176), "sfx_bell"},
				morale = {Color3.fromRGB(225, 208, 255), "sfx_bell"},
				supplies = {Color3.fromRGB(238, 218, 139), "sfx_cargo_drop"},
			}
			local style = cues[dutyField]
			if style then cue = style[2] end
			if portrait and portrait.Visible and not game:GetService("GuiService").ReducedMotionEnabled then
				portrait.DutyPortraitPulse.Scale = 1.08
				adviceShown.pulse = Tw:Create(portrait.DutyPortraitPulse, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
				adviceShown.pulse:Play()
			end
			-- 기존 서버의 보정 비율만 표시한다. 새로운 확률/추가 피해/회복 없음.
			if receipt then
				text = string.format("%s · %s +%d", text, support.name, receipt.amount)
			else
				text = string.format("%s · %s · %s %.1f%%", text, support.name, if dutyField == "pump" then "피해 감소" else "지원 +", (support.rate or 0) * 100)
			end
		end
		local speaker = if silentWeather then "해상 기상" elseif support then support.companionName elseif crew then crew.displayName or crew.name else opts.advisorName
		adviceLine.Text = string.format(if hasParty then "%s · %s" else "%s\n%s", speaker or "동료", text)
		adviceLine.BackgroundTransparency = if hasParty then 1 else 0.04
		adviceLine.TextTransparency = 0
		adviceLine.TextStrokeTransparency = if hasParty then 0.24 else 1
		task.delay(if incoming then 0.75 elseif support then 2.8 elseif crew then 3.2 else 5.5, function()
			if adviceLine.Parent and adviceShown.serial == serial then
				adviceLine:SetAttribute("NavalDutyActive", false)
				adviceShown.fade = Tw:Create(adviceLine, TweenInfo.new(if incoming then 0.15 else 0.6), { BackgroundTransparency = 1, TextTransparency = 1, TextStrokeTransparency = 1 })
				adviceShown.fade:Play()
			end
		end)
		if not crew and not incoming and not silentWeather then Sfx.play(cue, 0.25, if support then 1.1 else 1.4, "sfx_click") end
		return true
	end
	do
		-- 기존 예보는 파티가 없는 방식에서만 한 번 표시한다. 파티 조언에는 넣지 않는다.
		local notice = not hasParty and not opts.cardOnly and folder:GetAttribute("NavalWeatherNotice")
		if notice then navalSay("weather", notice, os.clock(), nil, nil, nil, true) end
	end
	-- [해전 전술 판넬] 실제 적과의 거리·선측 각·장전 시간으로 다음 행동을 시각화한다.
	-- 조타 길잡이는 화면 최상단 중앙에 크게 표시한다.
	local tactic = label(gui, "", 15, Color3.fromRGB(255, 224, 159), true)
	tactic.Name = "BattleTacticalReadout"
	tactic.AnchorPoint = Vector2.new(0.5, 0)
	tactic.Position = UDim2.new(0.5, 0, 0, 4)
	-- [조타 안내] 양쪽 선체 표시 사이에서 한 줄만 사용한다.
    tactic.Size = UDim2.fromOffset(math.min(320, math.floor(battleViewport.X * (if battleViewport.X < 480 then 0.54 elseif battleViewport.X < 720 then 0.46 else 0.34)) - 36), 30)
    tactic.TextSize = if battleViewport.X < 480 then 18 else 22
    tactic.Font = Enum.Font.GothamBold
    tactic.TextScaled = false
    tactic.TextStrokeTransparency = 1
    tactic.TextTruncate = Enum.TextTruncate.AtEnd
    tactic.TextWrapped = false
    tactic.BackgroundColor3 = Color3.fromRGB(21, 29, 35)
    tactic.BackgroundTransparency = 0.04
	tactic.BorderSizePixel = 0
	tactic.Visible = false
	tactic.ZIndex = 28
	tactic.Active = false
	local tacticCorner = Instance.new("UICorner")
	tacticCorner.CornerRadius = UDim.new(0, 9)
	tacticCorner.Parent = tactic
	local tacticStroke = Instance.new("UIStroke")
	-- 전술판 테두리만 그려 한글 획이 두꺼워지는 현상을 막는다.
	tacticStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	tacticStroke.Color = Color3.fromRGB(178, 153, 106)
	tacticStroke.Thickness = 1.5
	tacticStroke.Parent = tactic
	local lastTacticText, lastTacticColor = "", nil
	-- [실전 사거리 나침반] 기존 사거리 원주 조각 재사용: 좌·우 선측포 영역, 회전 탐색광, 장전·포격·명중 펄스.
	-- 판정값은 원래 cannon.range와 각도 그대로 사용하며 장식용 기본 파츠를 추가하지 않는다.
	local rangeRing = { segments = {}, radials = {}, angles = {}, volleyUntil = 0, impactUntil = 0, hitUntil = 0, fade = 1 }
	if not opts.cardOnly then
		local count = if MOBILE_VFX then 28 else 40 -- [깨끗한 탐지 원] 모바일 포각 윤곽을 다듬되 고정 파츠만 재사용
		local segmentLength = 2 * math.pi * cannon.range / count * 0.86
		for i = 1, count do
			local seg = part(folder, Vector3.new(MobileUI.BattleWarningWidth, 0.06, segmentLength), CFrame.new(ORIGIN), Color3.fromRGB(255, 210, 128), Enum.Material.Neon)
			seg.Transparency = 0.78
			rangeRing.segments[i] = seg
			-- 고정 원주 방향은 생성 시 한 번만 계산한다.
			local angle = (i - 1) * (math.pi * 2) / count
			rangeRing.radials[i] = Vector3.new(math.cos(angle), 0, math.sin(angle))
			rangeRing.angles[i] = angle
		end
		-- 기존 등록 선박 메시와 사거리 원주에 광선만 연결한다. 새 Part·선박·외부 에셋은 만들지 않는다.
		local hullPart = me.model:FindFirstChildWhichIsA("BasePart", true)
		if hullPart then
			local origin = Instance.new("Attachment")
			origin.Name = "RangeSweepOrigin"
			origin.Parent = hullPart
			local edge = Instance.new("Attachment")
			edge.Name = "RangeSweepEdge"
			edge.Parent = rangeRing.segments[1]
			local sweep = Instance.new("Beam")
			sweep.Name = "RangeSweepBeam"
			sweep.Attachment0 = origin
			sweep.Attachment1 = edge
			sweep.FaceCamera = true
			sweep.LightEmission = 0.85
			sweep.Width0, sweep.Width1 = 0.035, if MOBILE_VFX then 0.17 else 0.25 -- [탐지 안테나] 얇은 단일 광선으로 정리
			sweep.Color = ColorSequence.new(Color3.fromRGB(160, 235, 215), Color3.fromRGB(255, 217, 139))
			sweep.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.97),
				NumberSequenceKeypoint.new(0.56, 0.89),
				NumberSequenceKeypoint.new(1, 0.66),
			})
			sweep.Enabled = false
			sweep.Parent = folder
			rangeRing.radar = { hull = hullPart, origin = origin, edge = edge, beam = sweep }
		end
	end
	local trajDots = {}
	for i = 1, (if opts.cardOnly then 0 else 14) do
		local d = part(folder, Vector3.new(0.8, 0.8, 0.8), CFrame.new(ORIGIN), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Ball)
		d.Transparency = 1
		trajDots[i] = d
	end
	-- 기동 점수: 포탄 낙하 경고를 피하면 올라간다 (결과와는 별개로 명성 보너스만 준다)
	local flair, combo, dodged = 0, 0, 0
	-- [중앙 연출] 지상전과 같은 글꼴·맥동, 연타와 전투 알림을 하나로 통합.
	local navalHitStreak, navalHitAt = 0, -100
	local navalHitCue = label(gui, "", 54, Color3.fromRGB(255, 226, 120))
	navalHitCue.Name = "NavalHitStreak"
	navalHitCue.AnchorPoint = Vector2.new(0.5, 0.5)
	navalHitCue.Position = UDim2.fromScale(0.5, 0.27)
	navalHitCue.Size = UDim2.new(0.82, 0, 0, math.min(112, math.floor(battleViewport.Y * 0.18)))
	navalHitCue.Font = Enum.Font.Bangers
	navalHitCue.TextStrokeColor3 = Color3.fromRGB(22, 22, 37)
	navalHitCue.TextStrokeTransparency = 1
	navalHitCue.TextTransparency = 1
	navalHitCue.BackgroundTransparency = 1
	navalHitCue.Active = false
	navalHitCue.ZIndex = 29
	navalHitCue.Visible = false
	local navalHitCueScale = Instance.new("UIScale")
	navalHitCueScale.Parent = navalHitCue
	local navalCue = { serial = 0, streak = false, fade = nil, pop = nil, timer = nil }

	local subtitle = label(gui, "", 16)
	subtitle.AnchorPoint = Vector2.new(0.5, 1)
	subtitle.Position = UDim2.new(0.5, 0, 1, -96)
	subtitle.Size = UDim2.new(0.7, 0, 0, 40)
	subtitle.TextWrapped = true
	subtitle.Visible = opts.cardOnly or battleViewport.X >= 1000 -- [전술 화면] 짧은 화면 하단 조작과 설명 자막 분리

	local hint = label(gui, if opts.sim ~= nil and not opts.card and not opts.cardOnly then "배의 옆면을 적선 쪽으로 돌리면 대포가 나가요! 붉은 원은 적 포탄 낙하 지점 — 벗어나서 피하세요. 배의 옆면을 나란히 붙이면 백병전! 해역 가장자리까지 달리면 도망칠 수 있어요." elseif opts.card then "적선 가까이 다가가면 카드 대결이 시작돼요. 카드에서 이기면 전투 승리! 해역 가장자리까지 달리면 도망칠 수 있어요." else "가까이 가면 대포가 자동으로 나가고, 배가 맞닿으면 백병전! 해역 가장자리까지 달리면 도망칠 수 있어요.", 14, Color3.fromRGB(255, 226, 170))
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -150)
	hint.Size = UDim2.new(0.8, 0, 0, 36)
	hint.TextWrapped = true
	hint.Visible = opts.cardOnly or opts.card == true -- [폰트 정돈] 긴 도움말 대신 두 줄 전술 패널을 남긴다.

	local banner = label(gui, "", 44)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.4)
	banner.Size = UDim2.fromOffset(400, 70)
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1
	-- [승패 시네마] 기존 승패 배너 아래에 실제 종료 원인만 표시한다. 임의 보상 금액은 만들지 않는다.
	local endingCaption = label(gui, "", 17, Color3.fromRGB(246, 224, 190), true)
	endingCaption.Name = "NavalOutcomeCaption"
	endingCaption.AnchorPoint = Vector2.new(0.5, 0.5)
	endingCaption.Position = UDim2.fromScale(0.5, 0.53)
	endingCaption.Size = UDim2.new(0.72, 0, 0, 45)
	endingCaption.BackgroundColor3 = Color3.fromRGB(20, 27, 35)
	endingCaption.BackgroundTransparency = 0.18
	endingCaption.TextWrapped = true
	endingCaption.ZIndex = 18
	endingCaption.Visible = false

	-- 카드 지원 표시판: 덱의 지식 카드가 해전을 자동으로 거드는 효과. 발동할 때마다 해당 줄이 번쩍이고 문구가 떠오른다.
	local CH = { chips = {}, shown = {}, popTimers = {} }
	do
		local entries = opts.cardEffects or {}
		if #entries > 0 and not opts.cardOnly then
			-- [카드 지원 겹침 방지] 실제 효과/칩은 모두 유지하고 보이는 높이만 남은 조작 공간에 맞춘다.
			local panel = Instance.new("ScrollingFrame")
			panel.AnchorPoint = Vector2.new(1, 0)
			local supportTop = if battleViewport.X < 480 then 120 elseif battleViewport.X < 720 then 173 else 122
			local supportOffset = 0
			if hasParty and battleViewport.X < 520 then
				local pos = navalPartyLayout(battleViewport.X, battleViewport.Y, opts.questObjective ~= nil, #party.members)
				supportOffset = math.max(0, pos.adviceY + 19 - supportTop)
			end
			panel.Position = UDim2.new(1, -16, 0, supportTop + supportOffset)
			local entriesHeight = 24 + #entries * 30
			-- [세로 폰] 104px 포 사격 버튼의 상단보다 10px 위에서 스크롤 영역을 끝낸다.
			local availableHeight = if battleViewport.X < 480 then math.max(34, battleViewport.Y - 482)
				elseif battleViewport.X < 720 then math.max(54, battleViewport.Y - 405)
				else math.max(54, battleViewport.Y - 330)
			panel.Size = UDim2.fromOffset(if battleViewport.X < 480 then 166 else 190,
				math.min(entriesHeight, math.max(34, availableHeight - supportOffset)))
			panel.CanvasSize = UDim2.fromOffset(0, entriesHeight)
			panel.ScrollingDirection = Enum.ScrollingDirection.Y
			panel.ScrollBarThickness = 3
			panel.ClipsDescendants = true
			panel.Visible = battleViewport.Y >= 380 and (battleViewport.X >= 720 or battleViewport.Y >= 520)
			panel.BackgroundColor3 = Color3.fromRGB(30, 24, 20)
			panel.BackgroundTransparency = 0.35
			panel.BorderSizePixel = 0
			panel.Parent = gui
			local pc = Instance.new("UICorner")
			pc.CornerRadius = UDim.new(0, 8)
			pc.Parent = panel
			local head = label(panel, "🃏 카드 지원 (자동)", 12, Color3.fromRGB(246, 208, 130))
			head.Position = UDim2.fromOffset(8, 3)
			head.Size = UDim2.new(1, -16, 0, 18)
			head.TextXAlignment = Enum.TextXAlignment.Left
			for i, e in entries do
				local chip = Instance.new("Frame")
				chip.Position = UDim2.fromOffset(6, 24 + (i - 1) * 30)
				chip.Size = UDim2.new(1, -12, 0, 26)
				chip.BackgroundColor3 = Color3.fromRGB(70, 56, 42)
				chip.BorderSizePixel = 0
				chip.Parent = panel
				local cc = Instance.new("UICorner")
				cc.CornerRadius = UDim.new(0, 6)
				cc.Parent = chip
				local cn = table.concat(e.cards or {}, "·")
				local t = label(chip, string.format("%s  %s", e.text, cn), 11, Color3.fromRGB(240, 226, 190), false)
				t.Size = UDim2.new(1, -8, 1, 0)
				t.Position = UDim2.fromOffset(6, 0)
				t.TextXAlignment = Enum.TextXAlignment.Left
				t.TextTruncate = Enum.TextTruncate.AtEnd
				CH.chips[e.kind] = { frame = chip, entry = e }
			end
		end
	end
	local KIND_COLOR = { melee = Color3.fromRGB(220, 120, 90), cannon = Color3.fromRGB(240, 180, 80), speed = Color3.fromRGB(110, 190, 230), pump = Color3.fromRGB(110, 200, 160), medic = Color3.fromRGB(150, 220, 130) }
	local KIND_PHRASE = { melee = "접현 카드가 칼날을 벼린다", cannon = "포 카드가 조준을 돕는다", speed = "항해 카드가 바람을 읽는다", pump = "조선 카드가 물을 막는다", medic = "의학 카드가 부상자를 살린다" }
	function CH.flash(kind)
		if not gui.Parent then return end
		local c = CH.chips[kind]
		if not c or CH.shown[kind] and os.clock() - CH.shown[kind] < 2.5 then
			return
		end
		CH.shown[kind] = os.clock()
		local TweenService = game:GetService("TweenService")
		local col = KIND_COLOR[kind] or Color3.fromRGB(240, 200, 100)
		c.frame.BackgroundColor3 = col
		TweenService:Create(c.frame, TweenInfo.new(0.9), { BackgroundColor3 = Color3.fromRGB(70, 56, 42) }):Play()
		-- 화면 가운데 위로 효과 문구가 떠올랐다 사라진다
		local pop = label(gui, string.format("✦ %s · %s", (c.entry.cards or {})[1] or "카드", c.entry.text), 22, col)
		pop.AnchorPoint = Vector2.new(0.5, 0.5)
		pop.Position = UDim2.fromScale(0.5, 0.3)
		pop.Size = UDim2.fromOffset(420, 30)
		pop.ZIndex = 30
		local sub = label(gui, KIND_PHRASE[kind] or "", 14, Color3.fromRGB(240, 230, 200), false)
		sub.AnchorPoint = Vector2.new(0.5, 0.5)
		sub.Position = UDim2.fromScale(0.5, 0.3)
		sub.Size = UDim2.fromOffset(420, 20)
		sub.ZIndex = 30
		sub.Position = UDim2.fromScale(0.5, 0.3) + UDim2.fromOffset(0, 26)
		for _, l in { pop, sub } do
			TweenService:Create(l, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = l.Position - UDim2.fromOffset(0, 40), TextTransparency = 1, TextStrokeTransparency = 1,
			}):Play()
			CH.popTimers[l] = task.delay(1.7, function()
				CH.popTimers[l] = nil
				if l.Parent then l:Destroy() end
			end)
		end
	end
	-- 전투가 시작되면 지원 효과를 차례로 알린다
	CH.introThread = task.delay(1.2, function()
		for _, kind in { "speed", "cannon", "melee", "pump" } do
			if not gui.Parent then break end
			if CH.chips[kind] then
				CH.flash(kind)
				task.wait(0.7)
			end
		end
		CH.introThread = nil
	end)

	local finished = false
	local conns = {}
	-- 모바일: 기본 이동 스틱/점프 버튼이 조종 버튼을 가리므로 해전 중에는 끈다
	local controls = nil
	pcall(function()
		controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
		controls:Disable()
	end)
	local function finish(replay)
		if finished then
			return
		end
		finished = true
		-- [지원 연출 종료] 남은 예약과 화면 참조를 먼저 해제한다.
		if CH.introThread then task.cancel(CH.introThread); CH.introThread = nil end
		for _, timer in CH.popTimers do task.cancel(timer) end
		table.clear(CH.popTimers)
		table.clear(CH.chips)
		table.clear(CH.shown)
		if controls then
			pcall(function()
				controls:Enable()
			end)
		end
		-- [해전 종료 메모리] 한 연결 정리 실패가 다른 자산과 UI의 정리를 막지 않는다.
		for _, c in conns do
			local ok, err = pcall(function()
				if type(c) == "thread" then
					if c ~= coroutine.running() and coroutine.status(c) ~= "dead" then task.cancel(c) end
				else
					c:Disconnect()
				end
			end)
			if not ok then warn("[MareEssentia] 해전 연결 정리 오류", err) end
		end
		table.clear(conns)
		-- 정산 연출 실패와 무관하게 아래의 장면 정리는 반드시 수행한다.
		local settledOk, settledErr = pcall(function()
			if opts.onSettle and not opts.cardOnly then
				local receipts = opts.onSettle()
				if type(receipts) == "table" then
					local lines = { repair = "선체를 고쳤소!", medic = "부상자를 치료했어요!", morale = "용기를 잃지 마세요!", supplies = "비상 보급품을 나눴소!" }
					for _, receipt in receipts do
						if gui.Parent and lines[receipt.field] and type(receipt.amount) == "number" and receipt.amount > 0 then
							me.supportCue(receipt.field, true)
							navalSay("settled_" .. receipt.field, lines[receipt.field], os.clock(), receipt.field, receipt)
							task.wait(2.2)
						end
					end
				end
			end
		end)
		if not settledOk then warn("[MareEssentia] 해전 동료 정산 연출 오류", settledErr) end
		gui:Destroy()
		folder:Destroy()
		if opts.onDone then
			opts.onDone(math.floor(flair), replay == true)
		end
	end

	-- [해전 버튼] 기존 터치·키보드·쿨타임은 유지하고 등록 원화 바깥의 장식만 끈다.
	-- AssetIds 등록 전에는 기존 글자 버튼을 표시하므로 원화 등록 실패 시에도 조작이 살아 있다.
	local function mkBtn(text, pos, size, anchor, iconKey)
		local b = Instance.new("TextButton")
		b.Text = text
		b.AnchorPoint = anchor or Vector2.new(0, 1)
		b.Position = pos
		b.Size = size
		b.BackgroundColor3 = Color3.fromRGB(38, 47, 53)
		b.TextColor3 = Color3.fromRGB(250, 236, 200)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 22
		b.ClipsDescendants = true
		b.BorderSizePixel = 0
		b.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 14)
		c.Parent = b
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(214, 170, 82)
		st.Thickness = 2
        st.Parent = b
        -- [해상 기술] 버튼에 고유 확대 상태를 두고 재사용 완료 순간만 한 번 반짝인다.
        local readyScale = Instance.new("UIScale")
        readyScale.Name = "NavalReadyScale"
        readyScale.Scale = 1
        readyScale.Parent = b
		local assetId = iconKey and AssetIds[iconKey]
		if assetId then
			b:SetAttribute("CombatNoOuterRing", true)
			b:SetAttribute("CombatIconOnly", true)
			st.Enabled = false
			b.BackgroundTransparency = 1
			b.TextTransparency = 1
			b.ClipsDescendants = true
			b.AutoButtonColor = false
			local art = Instance.new("ImageLabel")
			art.Name = "NavalButtonArtwork"
			art.AnchorPoint = Vector2.new(0.5, 0.5)
			art.Position = UDim2.fromScale(0.5, 0.5)
			art.Size = UDim2.new(1, -10, 1, -10)
			art.BackgroundTransparency = 1
			art.Image = "rbxassetid://" .. tostring(assetId)
			art.ScaleType = Enum.ScaleType.Fit
			art.ZIndex = b.ZIndex + 1
			art.Active = false
			art.Parent = b
		end
		NavalBattle.ButtonFx.attach(b)
		-- [해상 기술 쿨타임] 숫자 대신 원형 아이콘 위 음영으로만 남은 비율을 표현한다.
		local cooling = Instance.new("Frame")
		cooling.Name = "NavalCooldownShade"
		cooling.AnchorPoint = Vector2.new(0.5, 0.5)
		cooling.Position = UDim2.new(0.5, 0, 0.5, -7)
		cooling.Size = UDim2.new(1, -16, 1, -16)
		cooling.BackgroundColor3 = Color3.fromRGB(12, 20, 32)
		cooling.BackgroundTransparency = 0.26
		cooling.BorderSizePixel = 0
		cooling.ZIndex = b.ZIndex + 3
		cooling.Visible = false
		cooling.Active = false
		cooling.Parent = b
		local mask = Instance.new("UICorner")
		mask.CornerRadius = UDim.new(1, 0)
		mask.Parent = cooling
		return b
	end
	local steerDir, throttle = 0, 1
	local speedBtn
	do
		local x, y, compact, short = NavalBattle.combatSlot(battleViewport, MOBILE_VFX, 3)
		local size = if compact or short then 44 elseif MOBILE_VFX then 46 else 50
		speedBtn = mkBtn("가속", UDim2.new(1, x, 1, y), UDim2.fromOffset(size, size), Vector2.new(0.5, 0.5), "Menu/naval_speed")
		if not opts.cardOnly then NavalBattle.ButtonFx.state(speedBtn, "ready", "사용 가능", nil, true) end
	end
	speedBtn.TextSize = 12
	speedBtn:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	local skip = mkBtn("건너뛰기", UDim2.new(0, 12, 0, if battleViewport.X < MobileUI.CompanionNarrowWidth then MobileUI.CompanionNarrowTop - 46 else MobileUI.CompanionTop - 48),
		UDim2.fromOffset(if battleViewport.X < 480 then 56 else 76, 44), Vector2.new(0, 0)) -- [좌상단] 전술판·우측 카드 지원·왼쪽 조타와 분리
	skip.TextSize = if battleViewport.X < 480 then 11 else 14
	skip.TextWrapped = battleViewport.X < 480
	skip:FindFirstChildOfClass("UIStroke").ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	skip.Activated:Connect(finish)
	if hasParty then
		for _, member in party.members do
			local index, data = member.index, member.data
			local portrait = Instance.new(if index == 1 then "ImageLabel" else "ImageButton")
			portrait.Name = if index == 1 then "NavalCaptainPortrait" else "NavalCrewPortrait"
			portrait.BackgroundTransparency = 1
			portrait.Image = "rbxassetid://" .. tostring(data[1])
			portrait.ImageRectOffset = data[2] or Vector2.zero
			portrait.ImageRectSize = data[3] or Vector2.zero
			portrait.ScaleType = Enum.ScaleType.Crop
			portrait.ZIndex = 25
			portrait.Parent = gui -- existing support lookup expects the crew button to be a direct child
			member.portrait = portrait
			Instance.new("UICorner", portrait).CornerRadius = UDim.new(0, 2)
			local edge = Instance.new("UIStroke")
			edge.Color, edge.Thickness, edge.Parent = Color3.fromRGB(226, 182, 92), 2, portrait
			local name = data.displayName or data.name
			if type(name) ~= "string" or name == "" then name = if index == 1 then "선장" else "동료" end
			local caption = label(gui, name, 12, Color3.fromRGB(255, 239, 201), true)
			caption.Name = "NavalPartyName"
			caption.TextXAlignment = Enum.TextXAlignment.Left
			caption.TextTruncate = Enum.TextTruncate.AtEnd
			caption.TextStrokeTransparency = 0.24
			caption.TextStrokeColor3 = Color3.fromRGB(18, 23, 29)
			caption.ZIndex = 25
			member.caption = caption
			local emblem = Instance.new("ImageLabel")
			if OriginEmblems.apply(emblem, data.originId, AssetIds, Vector2.new, Enum.ScaleType.Fit) then
				emblem.Name = "NavalPartyOriginEmblem"
				emblem.BackgroundTransparency = 1
				emblem.Size = UDim2.fromOffset(14, 14)
				emblem.ZIndex = 25
				emblem.Parent = gui
				member.emblem = emblem
			else
				emblem:Destroy()
			end
			if portrait:IsA("ImageButton") then
				portrait.AutoButtonColor, portrait.Selectable = false, false
				portrait:SetAttribute("CompanionId", data.memberId)
				local pulse = Instance.new("UIScale")
				pulse.Name, pulse.Parent = "DutyPortraitPulse", portrait
				portrait.Activated:Connect(function()
					local status = tostring(data.role or "동료") .. " · 승선 중"
					for _, duty in (opts.sim and opts.sim.me.duty and opts.sim.me.duty.entries) or {} do
						if duty.id == data.memberId then status = tostring(data.role or "동료") .. " · " .. tostring(duty.name); break end
					end
					navalSay("crew:" .. tostring(data.memberId or index), status, os.clock(), nil, nil, data)
				end)
			end
		end
		local function placeParty()
			local size = gui.AbsoluteSize
			local width, height = if size.X > 0 then size.X else battleViewport.X, if size.Y > 0 then size.Y else battleViewport.Y
			local layout = navalPartyLayout(width, height, opts.questObjective ~= nil, #party.members)
			for i, member in party.members do
				local x = layout.x + (i - 1) * layout.step
				member.portrait.Size = UDim2.fromOffset(layout.tileW, layout.tileH)
				member.portrait.Position = UDim2.fromOffset(x, layout.y)
				local inset = 0
				if member.emblem then
					member.emblem.Position = UDim2.fromOffset(x, layout.captionY)
					inset = 17
				end
				member.caption.Position = UDim2.fromOffset(x + inset, layout.captionY)
				member.caption.Size = UDim2.fromOffset(layout.step - 6 - inset, 15)
				member.caption.TextSize = if width < 480 then 11 else 12
			end
			meFill.Parent.Position = UDim2.fromOffset(layout.x, layout.statusY + 8)
			meFill.Parent.Size = UDim2.fromOffset(layout.hullWidth, 18)
			party.fleetRow.Position = UDim2.fromOffset(layout.x + layout.hullWidth + 8, layout.statusY)
			skip.Position = UDim2.fromOffset(layout.x, layout.skipY)
		end
		placeParty()
		table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeParty))
	end
	local phase = "duel" -- duel → board → end (도주 중엔 fleeing)
	-- [함선 특화 2스킬] 기존 Ships.trait에서 선박 역할을 읽는다. 모든 기함은 포 사격(Q) + 특화(E) 정확히 두 개.
	-- 백병형은 접현 돌진, 철갑·화물보호형은 2초 철벽, 정찰선은 회피, 포격형은 기존 일제사격.
	-- 기존 함종값·저장키·피해 공식은 수정하지 않고, 실시간 해전에서만 방어 판정을 적용한다.
	local SKILLS
	do
		local id = opts.shipId or ""
		local trait = if shipDef then shipDef.trait or {} else {}
		local special = if (trait.melee or 0) >= 0.08 or id == "galley" or id == "kadirga" or id == "privateer" or id == "xebec" then
			{ id = "dash", text = "접현 돌진", key = Enum.KeyCode.E, cd = 22, dur = 2.6, col = Color3.fromRGB(245, 153, 87) }
			elseif (trait.cargoGuard or 0) >= 0.08 or id == "ironclad_frigate" or id == "panokseon" or id == "junk" then
			{ id = "guard", text = "철벽 방어", key = Enum.KeyCode.E, cd = 32, dur = 2, col = Color3.fromRGB(118, 197, 244) }
			elseif (trait.evade or 0) > 0 or (trait.sail or 0) >= 0.10 or (trait.explore or 0) >= 0.08
				or id == "corvette" or id == "brigantine" then
			{ id = "evade", text = "회피 기동", key = Enum.KeyCode.E, cd = 16, dur = 4, col = Color3.fromRGB(70, 168, 198) }
			else
			{ id = "rapid", text = "일제사격", key = Enum.KeyCode.E, cd = 20, dur = 6, col = Color3.fromRGB(198, 105, 70) }
		-- [실제 함종별 조작감] 저장된 함선 이름·종류·행동 성향을 설명과 시청각 표현에 활용한다.
		-- 기술 개수·쿨타임·지속시간과 서버 전투 수치는 모두 기존 값 그대로 둔다.
		if special.id == "dash" then
			if id == "geobukseon" then
				special.text, special.cue = "철갑 돌진", "거북선 선수 돌격"
			elseif shipDef and shipDef.rowed then
				special.text, special.cue = "노선 돌진", "노잡이 일제 가속"
			else
				special.text, special.cue = "접현 돌진", "선수로 접근"
			end
		elseif special.id == "guard" then
			if id == "ironclad_frigate" then
				special.text, special.cue = "철갑 폐쇄", "장갑으로 포탄 방어"
			elseif id == "panokseon" then
				special.text, special.cue = "방패 갑판", "판옥선 방어 태세"
			elseif (trait.cargoGuard or 0) >= 0.08 then
				special.text, special.cue = "화물 격벽", "선창 피해 차단"
			else
				special.text, special.cue = "철벽 방어", "선체 피해 차단"
			end
		elseif special.id == "evade" then
			if id == "mist_seeker" or id == "flying_dutchman" then
				special.text, special.cue = "해무 기동", "안개를 타고 회피"
			elseif shipDef and shipDef.rowed then
				special.text, special.cue = "노선 회피", "빠른 노 방향 전환"
			elseif (trait.wind or 0) >= 0.08 then
				special.text, special.cue = "풍향 회피", "바람을 타고 선회"
			else
				special.cue = "측면 포격 회피"
			end
		elseif special.id == "rapid" then
			if id == "ship_of_line" then
				special.text, special.cue = "전열 일제", "양현 포문 개방"
			elseif id == "galleon" then
				special.text, special.cue = "갈레온 포격", "중포 연속 사격"
			elseif id == "frigate" then
				special.text, special.cue = "프리깃 포격", "장포 집중 사격"
			elseif (trait.cannon or 0) >= 0.08 then
				special.text, special.cue = "집중 일제", "화포 집중 사격"
			else
				special.cue = "포격 속도 증가"
			end
		end
		SKILLS = {
			{ id = "fire", text = "포 사격", cue = cannon.name .. " 발사", key = Enum.KeyCode.Q, cd = 7, dur = 0.7, col = Color3.fromRGB(204, 163, 98) },
			special,
		}
	end
	for i, sk in SKILLS do
		local slot = if i == 1 then 0 elseif sk.id == "evade" or sk.id == "dash" then 1 else 2
		sk.x, sk.y = NavalBattle.combatSlot(battleViewport, MOBILE_VFX, slot)
	end
	local skillPop = function(_text, _color) end -- popText 가 만들어진 뒤 연결된다
	local skillFx = function(_id, _dur) end -- FX 가 만들어진 뒤 연결된다
	local skillUntil, skillReady = { fire = 0, rapid = 0, evade = 0, dash = 0, guard = 0 },
		{ fire = 0, rapid = 0, evade = 0, dash = 0, guard = 0 }
	local fireOrderUntil = 0
	local nextMeFire = os.clock() + 0.9
	local skillBtn = {}
	local function useSkill(sk)
		local now = os.clock()
		if now < skillReady[sk.id] or opts.cardOnly or opts.card or phase ~= "duel" then return end
		if sk.id == "fire" then
			-- [실제 포 사격] 사거리/선측 조건을 만족할 때만 발동. 다음 자동 포격을 즉시 당겨 온다.
			-- 기존 포탄·명중·피해 계산은 원래 해전 책임 함수가 수행한다.
			local target = foe.pos - me.pos
			if target.Magnitude >= cannon.range or target.Magnitude < 0.1 then
				skillPop("사거리 밖!", Color3.fromRGB(255, 188, 112))
				gui:SetAttribute("NavalSkillResult", "fire:range") -- [검증용 읽기 전용] 판정 불변
				return
			end
			local heading = Vector3.new(math.cos(me.theta), 0, math.sin(me.theta))
			if math.abs(heading:Cross(target.Unit).Y) <= 0.5 then
				skillPop("선측을 맞춰!", Color3.fromRGB(255, 188, 112))
				gui:SetAttribute("NavalSkillResult", "fire:angle")
				return
			end
			fireOrderUntil = now + 0.5
			nextMeFire = math.min(nextMeFire, now)
		end
		skillReady[sk.id] = now + sk.cd
		skillUntil[sk.id] = now + sk.dur
		gui:SetAttribute("NavalSkillResult", sk.id .. ":ok")
		gui:SetAttribute("NavalSkillsUsed", (gui:GetAttribute("NavalSkillsUsed") or 0) + 1)
		NavalBattle.ButtonFx.burst(skillBtn[sk.id], sk.col)
		skillPop(sk.text .. " · " .. (sk.cue or "발동") .. "!", sk.col)
		skillFx(sk.id, sk.dur)
		if sk.id == "rapid" or sk.id == "fire" then
			Sfx.play("sfx_skill_rapid", 0.65, 1, "sfx_horn")
			-- 실제 포성은 기존 포탄 발사 함수에서 재생한다. 발동 버튼은 준비음만 낸다.
		elseif sk.id == "guard" then
			Sfx.play("sfx_metal_clash", 0.75, if opts.shipId == "ironclad_frigate" then 0.62 else 0.82, "sfx_hit")
			Sfx.play(if opts.shipId == "panokseon" then "sfx_naval_wood" else "sfx_skill_evade", 0.44, 0.73, "sfx_horn")
		else
			Sfx.play("sfx_skill_evade", 0.8, if sk.id == "dash" then 1.18 else 1, "sfx_sail")
			Sfx.play("sfx_naval_splash", 0.45, 1.2, "sfx_splash")
			if sk.id == "dash" then
				Sfx.play(if shipDef and shipDef.rowed then "sfx_rope_pull" else "sfx_naval_ram", 0.46, 1.1, "sfx_creak")
			elseif opts.shipId == "mist_seeker" or opts.shipId == "flying_dutchman" then
				Sfx.play("sfx_wind", 0.38, 1.28, "sfx_sail")
			end
		end
	end
	for _, sk in SKILLS do
		-- [지상 조작과 동규격] 포 사격=공격, 함선 특화=회피. 기존 위치/키 입력/사거리·쿨타임은 그대로.
		local compact = MOBILE_VFX and (battleViewport.X < 520 or battleViewport.X <= battleViewport.Y)
		local short = MOBILE_VFX and not compact and battleViewport.Y < 330
		local actionSize = if sk.id == "fire" then
			(if compact then MobileUI.AttackCompact elseif short then 60 elseif MOBILE_VFX then MobileUI.AttackNormal else 82)
			elseif sk.id == "evade" or sk.id == "dash" then
				(if compact then MobileUI.DodgeCompact elseif short then 52 elseif MOBILE_VFX then MobileUI.DodgeNormal else 70)
			else (if compact then MobileUI.AuxCompact elseif short then 44 elseif MOBILE_VFX then MobileUI.AuxNormal else 60)
		-- [해상 아이콘] 승인된 기존 그림으로 함선별 기술을 구별한다. 원화가 없으면 등록된 공용 기술 아이콘으로 대체한다.
		local iconKey = if sk.id == "fire" then "Menu/naval_fire"
			elseif sk.id == "dash" then "Menu/chart_anchor"
			elseif sk.id == "guard" then "Menu/cc0_shield"
			elseif sk.id == "evade" then "Menu/field_dodge"
			else "Menu/naval_skill"
		local b = mkBtn("", UDim2.new(1, sk.x, 1, sk.y), UDim2.fromOffset(actionSize, actionSize), Vector2.new(0.5, 0.5), if AssetIds[iconKey] then iconKey else "Menu/naval_skill")
		b:SetAttribute("CombatActionLabel", sk.text)
		b:SetAttribute("CombatIconOnly", true)
		b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		b.BackgroundColor3 = sk.col
		b.Visible = not opts.cardOnly
		b.Name = "NavalSkill_" .. sk.id -- [검증용 이름] 실제 클릭 검사가 기술 버튼을 찾는다(동작 불변).
		b.Activated:Connect(function()
			useSkill(sk)
		end)
		skillBtn[sk.id] = b
	end
	-- 좁거나 낮은 화면에서는 포 사격 버튼에 장전 상태를 붙인다.
	local reloadBack = Instance.new("Frame")
	reloadBack.Name = "NavalReloadGauge"
	reloadBack.AnchorPoint = Vector2.new(0.5, 1)
	reloadBack.Position = UDim2.new(0.5, 0, 1, -18)
	reloadBack.Size = UDim2.fromOffset(if battleViewport.X < 520 then 124 else 190, 18)
	reloadBack.ZIndex = 5
	reloadBack.BackgroundColor3 = Color3.fromRGB(26, 34, 40)
	reloadBack.BackgroundTransparency = 0.15
	reloadBack.BorderSizePixel = 0
	reloadBack.Visible = not opts.cardOnly and not MOBILE_VFX
	reloadBack.Parent = gui
	do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = reloadBack
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(214, 170, 82)
		st.Thickness = 1.5
		st.Parent = reloadBack
	end
	local reloadFill = Instance.new("Frame")
	reloadFill.AnchorPoint = Vector2.new(0, 1)
	reloadFill.Position = UDim2.new(0, 4, 1, -2)
	reloadFill.Size = UDim2.new(0, 0, 0, 3)
	reloadFill.ZIndex = reloadBack.ZIndex + 1
	reloadFill.BackgroundColor3 = Color3.fromRGB(240, 180, 80)
	reloadFill.BorderSizePixel = 0
	reloadFill.Parent = reloadBack
	do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = reloadFill
	end
	local reloadText = label(reloadBack, "포 장전", 12, Color3.fromRGB(255, 255, 255), true)
	reloadText.Size = UDim2.new(1, -4, 1, -4)
	reloadText.Position = UDim2.fromOffset(2, 0)
	reloadText.ZIndex = reloadBack.ZIndex + 2
	-- 적선까지 거리 표시
	local distLabel = label(gui, "", 15, Color3.fromRGB(255, 255, 255))
	distLabel.AnchorPoint = Vector2.new(0.5, 1)
	distLabel.Position = UDim2.new(0.5, 0, 1, if thumbLandscape then -28 else -36)
	distLabel.Size = UDim2.fromOffset(math.min(340, math.max(180, battleViewport.X - (if MOBILE_VFX and battleViewport.Y < MobileUI.ShortHeight then 480 else 440))), 22)
	distLabel.Visible = false -- 이동 안내와 사거리는 전술 표시·화살표로 확인
	-- 적선이 화면 밖이면 가장자리에 방향 화살표
	local foeArrow = label(gui, "➤", 34, Color3.fromRGB(255, 96, 84))
	foeArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	foeArrow.Size = UDim2.fromOffset(40, 40)
	foeArrow.Visible = false
	foeArrow.ZIndex = 18
	local foeArrowTag = label(gui, "", 12, Color3.fromRGB(255, 190, 180))
	foeArrowTag.AnchorPoint = Vector2.new(0.5, 0.5)
	foeArrowTag.Size = UDim2.fromOffset(90, 16)
	foeArrowTag.Visible = false
	foeArrowTag.ZIndex = 18
	-- 가상 스틱: 좌우 = 방향 전환, 위/아래 = 속도 (모바일 중심)
	local stickBase = Instance.new("Frame")
	stickBase.AnchorPoint = Vector2.new(0, 1)
	stickBase.Size = UDim2.fromOffset(if MOBILE_VFX then (if battleViewport.Y < MobileUI.ShortHeight then MobileUI.MapSmall else MobileUI.MapNormal) else 122, if MOBILE_VFX then (if battleViewport.Y < MobileUI.ShortHeight then MobileUI.MapSmall else MobileUI.MapNormal) else 122)
	stickBase.BackgroundColor3 = Color3.fromRGB(20, 34, 54)
	stickBase.BackgroundTransparency = 0.35
	stickBase.BorderSizePixel = 0
	stickBase.Active = true
	stickBase.Parent = gui
	do
		local function layoutStick()
			local size = gui.AbsoluteSize
			local width = if size.X > 0 then size.X else battleViewport.X
			local height = if size.Y > 0 then size.Y else battleViewport.Y
			local top = if width < MobileUI.CompanionNarrowWidth then MobileUI.CompanionNarrowTop else MobileUI.CompanionTop
			if lowLandscape then
				stickBase.Position = UDim2.new(0, 18, 1, -18)
			else
				stickBase.Position = UDim2.new(0, if width > height and width >= MobileUI.CompanionNarrowWidth and height - 18 - stickBase.Size.Y.Offset < top + MobileUI.CompanionPortraitHeight then 220 else 18, 1, -18)
			end
		end
		layoutStick()
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutStick)
	end
	do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = stickBase
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(214, 170, 82)
		st.Thickness = 2
		st.Parent = stickBase
	end
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromScale(0.42, 0.42)
	knob.BackgroundColor3 = Color3.fromRGB(240, 205, 120)
	knob.BorderSizePixel = 0
	knob.Parent = stickBase
	do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = knob
	end
	local stickTouch = nil
	local stickThrottle = nil
	local function stickUpdate(pos)
		local center = stickBase.AbsolutePosition + stickBase.AbsoluteSize / 2
		local d = Vector2.new(pos.X, pos.Y) - center
		local r = math.max(1, stickBase.AbsoluteSize.X / 2)
		if d.Magnitude > r then
			d = d.Unit * r
		end
		knob.Position = UDim2.new(0.5, d.X * 0.58, 0.5, d.Y * 0.58)
		local nx, ny = d.X / r, -d.Y / r
		steerDir = if math.abs(nx) < 0.12 then 0 else nx -- [조타 입력] 화면 오른쪽을 +로 고정하고 실제 화면 방향은 선회 루프에서 보정
		stickThrottle = math.clamp(0.6 + ny * 0.5, 0.1, 1)
	end
	local function stickRelease()
		stickTouch = nil
		stickThrottle = nil
		steerDir = 0
		knob.Position = UDim2.fromScale(0.5, 0.5)
	end
	stickBase.InputBegan:Connect(function(i)
		-- 조타 중 다른 손가락이 닿아도 최초 입력의 소유권을 유지한다.
		if not stickTouch and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
			stickTouch = i
			stickUpdate(i.Position)
		end
	end)
	table.insert(conns, game:GetService("UserInputService").InputChanged:Connect(function(i)
		if stickTouch and (i == stickTouch or (stickTouch.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
			stickUpdate(i.Position)
		end
	end))
	table.insert(conns, game:GetService("UserInputService").InputEnded:Connect(function(i)
		if stickTouch and (i == stickTouch or (stickTouch.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseButton1)) then
			stickRelease()
		end
	end))
	table.insert(conns, game:GetService("UserInputService").WindowFocusReleased:Connect(stickRelease))
	speedBtn.Activated:Connect(function()
		throttle = if throttle >= 1 then 0.45 elseif throttle > 0.4 then 0 else 1
		do -- [해상·지상 통일] 흰 원 섬광 대신 아이콘이 톡 커졌다 돌아온다.
			local art = speedBtn:FindFirstChild("NavalButtonArtwork")
			local pop = art and (art:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", art))
			if pop then
				pop.Scale = 1.14
				TweenService:Create(pop, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
		speedBtn.Text = if throttle >= 1 then "가속" elseif throttle > 0.4 then "순항" else "정지"
		NavalBattle.ButtonFx.burst(speedBtn, Color3.fromRGB(154, 222, 252))
		local art = speedBtn:FindFirstChild("NavalButtonArtwork")
		if art and art:IsA("ImageLabel") then
			art.ImageTransparency = if throttle == 0 then 0.38 elseif throttle < 1 then 0.16 else 0
		end
	end)
	-- 키보드(PC): A/D 또는 방향키
	local UIS = game:GetService("UserInputService")
	table.insert(conns, UIS.InputBegan:Connect(function(i, gp)
		if gp then
			return
		end
		for _, sk in SKILLS do
			if i.KeyCode == sk.key then
				useSkill(sk)
			end
		end
		if stickTouch then return end
		if i.KeyCode == Enum.KeyCode.A or i.KeyCode == Enum.KeyCode.Left then
			steerDir = -1 -- [좌현 조향] 스틱과 키보드 좌측을 일치시킨다
		elseif i.KeyCode == Enum.KeyCode.D or i.KeyCode == Enum.KeyCode.Right then
			steerDir = 1
		end
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(i)
		if not stickTouch and (i.KeyCode == Enum.KeyCode.A or i.KeyCode == Enum.KeyCode.Left or i.KeyCode == Enum.KeyCode.D or i.KeyCode == Enum.KeyCode.Right) then
			steerDir = 0
		end
	end))

	-- 전투 기록: 서로 순서대로 맞는 포격 큐와 마무리 백병전 큐
	local events = parseLog(if opts.sim ~= nil and not opts.card and not opts.cardOnly then {} else (opts.log or {}))
	local meQueue, foeQueue, meleeQueue = {}, {}, {}
	local dmgToMe, dmgToFoe = 0, 0
	for _, e in events do
		if e.kind == "fire" then
			if e.player then
				table.insert(meQueue, e)
				dmgToFoe += e.hull
			else
				table.insert(foeQueue, e)
				dmgToMe += e.hull
			end
		elseif e.kind == "melee" then
			table.insert(meleeQueue, e)
		end
	end
	local meEnd, foeEnd = 1, 1
	if opts.winner == "a" then
		foeEnd = 0
		meEnd = math.clamp(1 - dmgToMe / math.max(1, dmgToMe + dmgToFoe * 0.6), 0.2, 1)
	elseif opts.winner == "b" then
		meEnd = 0
		foeEnd = math.clamp(1 - dmgToFoe / math.max(1, dmgToFoe + dmgToMe * 0.6), 0.2, 1)
	else
		meEnd, foeEnd = 0.45, 0.45
	end
	-- 카드 대결 모드: 승패는 카드 대결이 정한다 (카드에서 이기면 전체 승리). 그 전까지 선체는 멀쩡하게 둔다.
	local cardStarted, cardBusy, cardDone = false, false, false
	if not opts.cardOnly then
		local button = Instance.new("TextButton")
		button.Name = "NavalCameraMode"
		button.BackgroundColor3 = Color3.fromRGB(28, 37, 45)
		button.BorderSizePixel = 0
		button.Size = UDim2.fromOffset(50, 44)
		button.Text = ""
		button.ZIndex = skip.ZIndex + 1
		button.Parent = gui
		Instance.new("UICorner", button).CornerRadius = UDim.new(0, 9)
		local rim = Instance.new("UIStroke", button)
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Color = Color3.fromRGB(216, 173, 95)
		rim.Thickness = 1.5
		local artId = AssetIds["Menu/view"]
		if artId then
			local icon = Instance.new("ImageLabel")
			icon.Name = "NavalCameraArtwork"
			icon.BackgroundTransparency = 1
			icon.Image = "rbxassetid://" .. tostring(artId)
			icon.ScaleType = Enum.ScaleType.Fit
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 2)
			icon.Size = UDim2.fromOffset(26, 26)
			icon.ZIndex = button.ZIndex + 1
			icon.Parent = button
		end
		local caption = label(button, "", 10, Color3.fromRGB(250, 228, 183))
		caption.Name = "NavalCameraModeLabel"
		caption.Position = if artId then UDim2.new(0, 2, 1, -15) else UDim2.fromOffset(2, 2)
		caption.Size = if artId then UDim2.new(1, -4, 0, 13) else UDim2.new(1, -4, 1, -4)
		caption.TextTruncate = Enum.TextTruncate.AtEnd
		caption.ZIndex = button.ZIndex + 2
		cameraView.button = button
		cameraView.sync = function()
			local modeText = NAVAL_VIEW_TEXT[cameraView.mode]
			caption.Text = if artId then modeText else "시점 " .. modeText
			button:SetAttribute("CameraDistance", modeText)
		end
		cameraView.sync()
		local function place()
			local width = if gui.AbsoluteSize.X > 0 then gui.AbsoluteSize.X else battleViewport.X
			local x = skip.Position.X.Offset + skip.Size.X.Offset + 7
			button.Position = UDim2.fromOffset(math.clamp(x, 4, math.max(4, width - button.Size.X.Offset - 4)), skip.Position.Y.Offset)
		end
		place()
		table.insert(conns, skip:GetPropertyChangedSignal("Position"):Connect(place))
		table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
		table.insert(conns, button.Activated:Connect(function()
			if finished or phase ~= "duel" or cardBusy or workspace.CurrentCamera ~= cam then return end
			local heading = Vector3.new(math.cos(me.theta), 0, math.sin(me.theta))
			local validEye = navalDeckFrame(folder, me.model, cameraView.deckEye, heading)
			cameraView.mode = nextNavalCamera(cameraView.mode, validEye ~= nil)
			cameraView.changed = true
			cameraView.sync()
		end))
	end
	if opts.card then
		meEnd, foeEnd = 1, 1
	end
	local meHp, foeHp = 1, 1
	-- 실시간 해전: 두 배의 선체·선원을 장면 안에서 직접 깎는다. 서버는 끝난 뒤 보고만 검사한다.
	local RT = opts.sim ~= nil and not opts.card and not opts.cardOnly
	local rt = nil
	if RT then
		rt = {
			meHull = opts.sim.me.hull, meMax = opts.sim.me.maxHull, meCrew = opts.sim.me.crew,
			foeHull = opts.sim.foe.hull, foeMax = opts.sim.foe.maxHull, foeCrew = opts.sim.foe.crew,
			start = os.clock(), ended = false, contact = 0, shots = 0, hits = 0, feel = NavalFeel.new(),
		}
		meHp = rt.meHull / rt.meMax
		foeHp = rt.foeHull / rt.foeMax
	end
	local meDone, foeDone = 0, 0 -- 소비한 포격 수

	local dmgPop = function(_toPlayer, _amount) end -- 피해 숫자 (popText 근처에서 연결)
	local function applyHit(toPlayer, e)
		dmgPop(toPlayer, e and e.hull or 0)
		if toPlayer then
			meDone += 1
			meHp = math.clamp(1 - (1 - meEnd) * (meDone / math.max(1, #foeQueue)), meEnd, 1)
			if meHp < 0.5 then CH.flash("pump") end
		else
			foeDone += 1
			foeHp = math.clamp(1 - (1 - foeEnd) * (foeDone / math.max(1, #meQueue)), foeEnd, 1)
			if foeDone % 3 == 1 then CH.flash("cannon") end
		end
		subtitle.Text = e.text
	end

	local shake = 0
	-- 접현 카드 전투: 배가 맞닿으면 화면이 카드판으로 바뀐다. 규칙은 BoardingCards (2줄 × 3판 2선승, 한 판 5장).
	-- 전투 결과 자체는 서버 판정 그대로이고, 카드전의 승패는 기동 점수(명성 보너스)에만 반영된다.
local BC = require(script.Parent:WaitForChild("BoardingCards"))
	local boardingOn = false
	-- 능력의 본래 효과를 유지하면서 카드 인장·선택 설명에 동일하게 표시한다.
	local ROW_ICON = { melee = "근접", ranged = "사격", cannon = "포격" }
	-- 카드 종류별 효과음 (공용 CC0 음원 파생). 새 소리가 아직 등록 전이면 기존 소리로 대신한다.
	local function cardSfx(c, side)
		local q = if side == "foe" then 0.8 else 1
		local function s(name, vol, speed, fb, wait)
			if wait then
				task.delay(wait, function()
					if not finished and folder.Parent then Sfx.play(name, vol * q, speed, fb) end
				end)
			else
				Sfx.play(name, vol * q, speed, fb)
			end
		end
		s("sfx_card_place", 0.6, 1, "sfx_boarding_draw")
		local sp = c.special
		if sp == "scorch" then
			s("sfx_card_fire", 0.8, 1, "sfx_naval_cannon")
			s("sfx_naval_hull_hit", 0.6, 0.9, "sfx_hit", 0.25)
		elseif sp == "weather" then
			s("sfx_card_magic", 0.7, 1, "sfx_wind")
			s(if c.row == "cannon" then "sfx_ambience_storm" else "sfx_wind", 0.5, 1, nil, 0.2)
		elseif sp == "clear" then
			s("sfx_card_magic", 0.6, 1.2, "sfx_wind")
			s("sfx_gull", 0.4, 1, nil, 0.3)
		elseif sp == "wind" then
			s("sfx_sail", 0.7, 1, "sfx_sail_fabric", 0.1)
			s("sfx_card_deal", 0.6, 1, "sfx_book_turn", 0.35)
		elseif sp == "horn" then
			s("sfx_horn", 0.7, 1, nil, 0.1)
		elseif sp == "decoy" then
			s("sfx_rope_pull", 0.6, 1, nil, 0.1)
		elseif sp then
			s("sfx_book_turn", 0.6, 1, nil, 0.1)
		else
			if c.row == "ranged" then
				s("sfx_card_volley", 0.7, 1, "sfx_rope_release", 0.08)
			elseif c.row == "cannon" then
				s("sfx_naval_cannon", 0.6, 1.1, "sfx_cannon", 0.08)
			else
				s("sfx_card_swing", 0.7, 1, "sfx_metal_clash", 0.08)
			end
			local ab = c.ability
			if ab == "spy" then s("sfx_ship_cabin_door", 0.6, 1, nil, 0.3)
			elseif ab == "medic" then s("sfx_card_ring", 0.6, 1, "sfx_bell", 0.3)
			elseif ab == "bond" then s("sfx_card_armor", 0.6, 1, "sfx_rope_pull", 0.3)
			elseif ab == "morale" then s("sfx_card_chain", 0.6, 1, "sfx_horn", 0.3)
			elseif ab == "snipe" then s("sfx_naval_cannon", 0.7, 0.9, "sfx_cannon", 0.3) end
			if c.hero then s("sfx_card_blade", 0.6, 1, "sfx_fanfare", 0.15) end
		end
	end
	local function startBoarding(cfg, onEnd, onPlay)
		local CardBattleInspect = if opts.cardOnly then require(script.Parent:WaitForChild("CardBattleInspect")) else nil
		boardingOn = true
		local TweenService = game:GetService("TweenService")
		local rng = function()
			return math.random()
		end
		local m
		local actions = {} -- 내가 한 행동 기록: 서버가 같은 시드로 다시 돌려 승패를 확인한다
		if cfg and cfg.prebuilt then
			BC.useKind("boarding")
			m = cfg.prebuilt()
		elseif cfg then
			BC.useKind(cfg.kind)
			m = BC.build(cfg.kind, cfg.seed, { fighter = cfg.my, deckCards = if cfg.book then nil else (opts.deck and opts.deck.cards), faction = opts.deck and opts.deck.faction, book = cfg.book or (opts.deck and opts.deck.book) }, { fighter = cfg.foe, boss = opts.isBoss == true })
		else
			BC.useKind("boarding")
			local myDeck, myLeader = BC.playerDeck(opts.deck and opts.deck.cards, rng)
			local foeDeck, foeLeader = BC.enemyDeck(opts.isBoss == true, rng)
			m = BC.newMatch(myDeck, myLeader, foeDeck, foeLeader, rng)
		end

		-- [다국어 카드] 원화와 규칙은 공용, 이름·설명·UI만 플레이어 언어로 출력한다.
		local locale = string.lower(tostring(player.LocaleId or "en-us"))
		local english = string.sub(locale, 1, 2) ~= "ko"
		local function t(ko, en) return if english then en else ko end
		local ABIL = { bond="결속", morale="사기", spy="첩자", medic="치료", armor="철갑", snipe="저격" }
		local ABIL_DETAIL = {
			bond="같은 병종 결속 · 최대 3배", morale="같은 줄 강화 · 동아시아 보너스",
			spy="적진에 배치하고 카드 2장 확보 · 신대륙 3장", medic="버린 일반 카드 중 가장 강한 병종 복귀",
			armor="폭풍·안개 등 날씨 감점 무효", snipe="조건을 만족한 적 부대를 저격",
		}

		local englishRows = { melee = "Front", ranged = "Back", cannon = "Back" }
		local englishCategories = { ["선박"] = "Ship", ["유물"] = "Artifact", ["동물"] = "Animal", ["지형·원더"] = "Landmark", ["인물"] = "Person", ["사건"] = "Event", ["기술"] = "Technology", ["병종"] = "Troop", ["전설 생물"] = "Legendary Creature", ["미스터리"] = "Mystery" }
		local englishAbilities = { bond = "Bond", morale = "Morale", spy = "Spy", medic = "Medic", armor = "Armor", snipe = "Snipe" }
		local englishDetails = {
			bond = "Matching units bond together for up to triple strength",
			morale = "Boost units in this row; East Asia gains an extra bonus",
			spy = "Play in the enemy row and draw 2 cards; New World draws 3",
			medic = "Restore the strongest discarded ordinary unit",
			armor = "Unaffected by weather penalties",
			snipe = "Snipe a qualifying enemy unit",
		}
		local englishNames = {
			swordsman = "Swordsman", axeman = "Axeman", pikeman = "Pikeman", shieldman = "Shieldbearer",
			boatswain = "Boatswain", surgeon = "Surgeon", musketeer = "Musketeer", sharpshooter = "Sharpshooter",
			scout = "Scout", gunner = "Gunner", swivel = "Swivel Gun", culverin = "Culverin",
			ironclad = "Armored Guard", sniper = "Sniper", beast = "Wild Beast", samurai = "Samurai",
			firelance = "Fire Lance", jaguar = "Jaguar Warrior", janissary = "Janissary", camel = "Camel Rider",
			raider = "Sea Raider", hero_blade = "Veteran", hero_marksman = "Master Marksman",
			hero_cannon = "Master Gunner", hero_spy = "Master Spy", hero_medic = "Master Healer",
			hero_captain = "Captain", scorch = "Scorch", fog = "Fog", storm = "Storm",
			melee_fog = "Melee Fog", clear = "Clear Weather", wind = "Tailwind",
			horn = "War Horn", decoy = "Decoy", boss_kraken = "Kraken's Tentacle",
			boss_serpent = "Sea Serpent's Fang", boss_siren = "Siren's Song",
		}
		local englishFactions = { europe = "Europe", east_asia = "East Asia", middle_east = "Middle East", new_world = "New World", africa = "Africa" }
		local englishLeaders = { draw = "Command", clear = "Open Sea Route", snipe = "Snipe", napoleon = "Napoleon", caesar = "Caesar", alexander = "Alexander", charlemagne = "Charlemagne", elizabeth = "Elizabeth I", genghis = "Genghis Khan", qinshi = "Qin Shi Huang", yisunsin = "Yi Sun-sin", nobunaga = "Oda Nobunaga", pachacuti = "Pachacuti", montezuma = "Montezuma II", sittingbull = "Sitting Bull", saladin = "Saladin", suleiman = "Suleiman the Magnificent", cyrus = "Cyrus the Great", mansa = "Mansa Musa", hannibal = "Hannibal", shaka = "Shaka Zulu", rajaraja = "Rajaraja I", tranhungdao = "Tran Hung Dao", akbar = "Akbar" }
		local function cardName(c)
			if c.pigForm then return t("돼지", "Pig") end
			if not english then return c.name end
			local en = BC.CardEnglish[c.id]
			return if en then en.name else englishNames[c.id] or c.name
		end
		local function cardLore(c)
			local en = english and BC.CardEnglish[c.id]
			return if en then en.lore else c.lore
		end

		local function rowName(row)
			return if english then englishRows[row] or "" else BC.ROW_NAME[row] or ""
		end
		local function baseCardDescription(c)
			local translation = BC.CardEnglish[c.id]
			local tactic = if translation and translation.text then (if english then translation.text else c.text) else nil
			if c.cause or c.fuse then
				local function nm(id)
					local d = BC.Units[id] or BC.Specials[id]
					local en = BC.CardEnglish[id]
					return if english and en then en.name else (d and d.name or id)
				end
				if c.cause then
					local chain = if english then "Chain: +2 while " .. nm(c.cause) .. " is on your field" else "연쇄: " .. nm(c.cause) .. "이(가) 내 필드에 있으면 +2"
					return if tactic then tactic .. "\n" .. chain else chain
				end
				local fuse = if english then "Fuse: " .. nm(c.fuse[1]) .. " + " .. nm(c.fuse[2]) .. " merge into one, +3, free play" else "합치기: " .. nm(c.fuse[1]) .. " + " .. nm(c.fuse[2]) .. "이(가) 있으면 하나로 합쳐 +3, 낸 수에 안 셈"
				return if tactic then tactic .. "\n" .. fuse else fuse
			end
			if tactic then return tactic end
			if c.refuteKind then
				return if english then "Refute: cut the enemy's " .. c.refuteKind .. " chains" else c.text or "반증"
			end
			if not english then
				if c.special then return c.text or "전술 카드" end
				if c.ability then return ABIL_DETAIL[c.ability] or "" end
				return if c.hero then "영웅 · 날씨와 소각의 영향을 받지 않음" else "병종에 맞는 줄(근접=전열, 사격·포=후열)에 배치"
			end
			if c.special == "weather" then return "Set ordinary units in the " .. rowName(c.row) .. " row to 1 strength" end
			if c.special == "horn" then return "Double the ordinary unit score in your strongest row" end
			if c.special == "wind" then return "Clear weather effects and draw one card" end
			if c.special == "clear" then return "Clear all weather effects" end
			if c.special == "scorch" then return "Remove the strongest non-hero units" end
			if c.special == "decoy" then return "Return a weak field card to your hand" end
			if c.ability then return englishDetails[c.ability] or "Use in its matching combat row" end
			return if c.hero then "Hero · Unaffected by weather or Scorch" else "Use row matchups to deploy this card"
		end
		local function cardDescription(c)
			local description = baseCardDescription(c)
			local role = c.starterRole and BC.StarterText[c.starterRole]
			if role then
				local text = role[if english then 2 else 1]
				if c.cause or c.fuse or c.ability then return text .. "\n" .. description end
				return text
			end
			return description
		end
		local function mine(ok, msg, res, act, card)
			if ok and act then table.insert(actions, act) end
			return ok, msg, res, card, "me"
		end
		if opts.cardOnly then BC.enableVisualCues(m) end
		local TITLE = if english then (if cfg then "Naval Card Battle" else "Boarding Battle") elseif cfg and cfg.title then cfg.title elseif cfg then "해전 카드 대결" else "접현 전투"

		local g = Instance.new("ScreenGui")
		g.Name = "BoardingGui"
		local cardTimers = {}
		local cardAiThread
		g.ResetOnSpawn = false
		g.DisplayOrder = if opts.cardOnly then 57 else 40
		if opts.cardOnly then g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets end
		g.Parent = player:WaitForChild("PlayerGui")
		-- [카드배틀 모바일] 전투 계산은 그대로 두고 표시 구역만 화면 폭에 맞춘다.
		local portraitCardRatio = 7 / 10 -- [카드배틀 카드] 세로 7:10 표준
		local boardCardWidth = math.round(battleViewport.X * 0.082)
		local handCardWidth = math.clamp(math.round(battleViewport.X * 0.16), 96, 180)
		local boardPowerTextSize = math.max(11, math.round(battleViewport.Y * 0.033))
		local handPowerTextSize = math.max(12, math.round(battleViewport.Y * 0.040))
		local screenSize = g.AbsoluteSize
		local cardViewport = if screenSize.X > 0 and screenSize.Y > 0 then screenSize else battleViewport
		local compactCards = opts.cardOnly and (cardViewport.X < 720 or cardViewport.X < cardViewport.Y or cardViewport.Y < 480)
		local landscapeCards = opts.cardOnly and cardViewport.X >= cardViewport.Y
		-- [카드 대전 실조작] 기존 종료 버튼을 카드판 최상위에 표시한다. 전투 판정과 종료 콜백은 그대로 사용한다.
		if opts.cardOnly then
			skip.Parent = g
			-- 카드판 시작 시 원래 해전 GUI를 숨겼으므로 실제 종료 버튼은 이 화면에서 다시 표시해야 한다.
			skip.Visible = true
			skip.Active = true
			skip.Interactable = true
			skip.AnchorPoint = Vector2.zero
			skip.Position = if compactCards then UDim2.new(0.98, -96, 0.012, 0) else UDim2.new(0.98, -112, 0.012, 0)
			skip.Size = if compactCards then UDim2.fromOffset(96, 40) else UDim2.fromOffset(112, 44)
			skip.ZIndex = 30
		end
		table.insert(conns, { Disconnect = function()
			if g.Parent then
				g:Destroy()
			end
		end })
		local paper = if opts.cardOnly then CardTheme.parchment else Color3.fromRGB(224, 205, 163)
		local ink = if opts.cardOnly then CardTheme.ink else Color3.fromRGB(49, 37, 27)
		local brass = if opts.cardOnly then CardTheme.brass else Color3.fromRGB(158, 113, 59)
		local rowIcons = {
			melee = if opts.cardOnly and AssetIds["CardArt/ui_icon_shield"] then "CardArt/ui_icon_shield" else "Menu/cc0_sword",
			ranged = if opts.cardOnly and AssetIds["CardArt/ui_icon_bow"] then "CardArt/ui_icon_bow" else "Menu/cc0_crossbow",
			cannon = "Menu/cc0_fireball",
		}

		local function frameEdge(gui, color, radius)
			local curve = Instance.new("UICorner")
			curve.CornerRadius = UDim.new(0, radius)
			curve.Parent = gui
			local stroke = Instance.new("UIStroke")
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Color = color
			stroke.Parent = gui
			return stroke
		end

		-- Mare's engraved brass UI: two bevel lines, a subdued enamel face and readable numerals.
		local function battlePlate(target, tone, emphasis, radius)
			local stroke = target:FindFirstChildOfClass("UIStroke") or frameEdge(target, Color3.fromRGB(180, 137, 72), radius)
			local curve = target:FindFirstChildOfClass("UICorner")
			if curve then curve.CornerRadius = UDim.new(0, radius) end
			stroke.Color = if emphasis then Color3.fromRGB(241, 200, 123) else Color3.fromRGB(132, 102, 64)
			stroke.Thickness = if emphasis then 1.5 else 1
			target.BackgroundColor3 = Color3.new(1, 1, 1)
			target.BackgroundTransparency = 0
			local face = Instance.new("UIGradient")
			face.Rotation = 90
			face.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, tone:Lerp(Color3.fromRGB(202, 168, 108), 0.14)),
				ColorSequenceKeypoint.new(0.13, tone),
				ColorSequenceKeypoint.new(0.87, tone:Lerp(Color3.new(0, 0, 0), 0.24)),
				ColorSequenceKeypoint.new(1, tone:Lerp(Color3.fromRGB(168, 132, 71), 0.18)),
			})
			-- Apply the gradient to a separate face so it never darkens the numerals.
			local surface = Instance.new("Frame")
			surface.Name = "EngravedBevel"
			surface.Size = UDim2.fromScale(1, 1)
			surface.BorderSizePixel = 0
			surface.BackgroundColor3 = Color3.new(1, 1, 1)
			surface.ZIndex = math.max(1, target.ZIndex - 1)
			surface.Parent = target
			face.Parent = surface
			local edge = Instance.new("UICorner")
			edge.CornerRadius = UDim.new(0, radius)
			edge.Parent = surface
			target.BackgroundColor3 = tone
			-- TextLabel children are drawn above the native glyphs in Sibling mode.
			if target:IsA("TextLabel") then
				local reading = Instance.new("TextLabel")
				reading.Name = "EngravedNumeral"
				reading.BackgroundTransparency = 1
				reading.Size = UDim2.new(1, -4, 1, -2)
				reading.Position = UDim2.fromOffset(2, 1)
				reading.ZIndex = surface.ZIndex + 1
				reading.Font = Enum.Font.GothamBold
				reading.TextScaled = true
				reading.TextColor3 = Color3.fromRGB(255, 239, 204)
				reading.Text = target.Text
				reading.Parent = target
				target.TextTransparency = 1
				target:GetPropertyChangedSignal("Text"):Connect(function() reading.Text = target.Text end)
				target:GetPropertyChangedSignal("TextColor3"):Connect(function() reading.TextColor3 = target.TextColor3 end)
				local size = Instance.new("UITextSizeConstraint")
				size.MaxTextSize = if emphasis then 30 else 22
				size.Parent = reading
			end
			return stroke
		end

		-- 공용 CC0 그림 아이콘(Menu/cc0_*)은 업로드 전이면 예전 단색 아이콘으로 대신한다.
		local LEGACY_ICON = {
			["Menu/cc0_sword"] = "Menu/battle", ["Menu/cc0_crossbow"] = "Menu/chart_compass",
			["Menu/cc0_fireball"] = "Menu/chart_anchor", ["Menu/cc0_shield"] = "Menu/chart_anchor",
			["Menu/cc0_helmet"] = "Menu/chart_compass", ["Menu/cc0_glove"] = "Menu/route",
			["Menu/cc0_yes"] = "Menu/route", ["Menu/cc0_book"] = "Menu/tech",
		}
		local function emblem(parent, assetKey, position, size)
			local colored = false
			if LEGACY_ICON[assetKey] then
				if AssetIds[assetKey] then colored = true else assetKey = LEGACY_ICON[assetKey] end
			end
			local icon = Instance.new("ImageLabel")
			icon.AnchorPoint = Vector2.new(0, 0.5)
			icon.Position = position
			icon.Size = size
			icon.BackgroundColor3 = paper
			icon.BorderSizePixel = 0
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Image = "rbxassetid://" .. AssetIds[assetKey]
			icon.ImageColor3 = if colored then Color3.new(1, 1, 1) else Color3.fromRGB(114, 75, 43)
			icon.Parent = parent
			frameEdge(icon, brass, 4)
			return icon
		end

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		bg.BorderSizePixel = 0
		bg.Parent = g
		TweenService:Create(bg, TweenInfo.new(0.6), { BackgroundColor3 = if opts.cardOnly then CardTheme.inset else Color3.fromRGB(38, 28, 22) }):Play()
		if cfg then
			bg.BackgroundTransparency = if opts.cardOnly then 1 else 0.42 -- 카드판 원화는 전체 컷에서도 시스템 안전 영역 뒤까지 보인다.
		end
		-- 카드 대전판: 짙은 목재 탁자 위에 항해도 문양, 가운데 전선, 네 모서리 황동 장식
		local wood = Instance.new("UIGradient")
		wood.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 48, 34)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(34, 25, 20)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 40, 29)),
		})
		wood.Rotation = 90
		wood.Parent = bg
		-- [전투판 배경] 오너 원화는 기존 CardArt 업로더의 SHA 승인 및 Roblox 등록 후만 표시한다.
		-- 아직 미등록이면 기존 등록 세계 해도를 은은한 바탕으로 사용하며, 카드 규칙은 그대로 둔다.
		local regionBattleArt = {
			europe = "CardArt/battle_europe", east_asia = "CardArt/battle_east_asia",
			middle_east = "CardArt/battle_middle_east", new_world = "CardArt/battle_new_world",
			africa = "CardArt/battle_africa", southeast_asia = "CardArt/battle_southeast_asia",
		}
		local regionArtKey = opts.cardOnly and m.faction and regionBattleArt[m.faction.me]
		local dawnBoardKey = "CardArt/ui_battle_dawn"
		local showDawn = opts.cardOnly and AssetIds[dawnBoardKey] ~= nil
		local showDeckBoard = opts.cardOnly and AssetIds["CardArt/ui_battle_decks"] ~= nil
		local boardArtKey = if showDeckBoard then "CardArt/ui_battle_decks" elseif showDawn then dawnBoardKey
			elseif regionArtKey and AssetIds[regionArtKey] then regionArtKey
			elseif AssetIds["CardArt/battle_board"] then "CardArt/battle_board" else "CardArt/event_chart_world"
		local boardArt = Instance.new("ImageLabel")
		boardArt.Name = "NavalCardBattleBoard"
		boardArt.Size = UDim2.fromScale(1, 1)
		boardArt.BackgroundTransparency = 1
		boardArt.BorderSizePixel = 0
		boardArt.ScaleType = if showDeckBoard then Enum.ScaleType.Stretch else Enum.ScaleType.Crop
		boardArt.Image = if AssetIds[boardArtKey] then "rbxassetid://" .. tostring(AssetIds[boardArtKey]) else ""
		boardArt.ImageTransparency = if showDeckBoard or showDawn then 0 elseif opts.cardOnly then (if regionArtKey and AssetIds[regionArtKey] then 0.25 else 0.9)
			elseif cfg then 0.64 elseif boardArtKey == "CardArt/battle_board" then 0.07 else 0.58
		boardArt.ZIndex = 1
		boardArt.Parent = if opts.cardOnly then gui.Parent:FindFirstChild("CardBattleBackdrop") or bg else bg
		-- [가독성] 6개 카드 줄·손패·버튼은 이미지보다 위의 원래 UI 인스턴스를 사용한다.
		local boardWash = Instance.new("Frame")
		boardWash.Name = "BattleBoardContrast"
		boardWash.Size = UDim2.fromScale(1, 1)
		boardWash.BackgroundColor3 = Color3.fromRGB(15, 24, 40)
		boardWash.BackgroundTransparency = if showDeckBoard then 0.68 elseif showDawn then 0.82 elseif opts.cardOnly then 0.53 elseif cfg then 0.84 else 0.73
		boardWash.BorderSizePixel = 0
		boardWash.ZIndex = 1
		boardWash.Parent = boardArt.Parent
		local boardShade = Instance.new("UIGradient")
		boardShade.Rotation = 90
		boardShade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(0.52, 0.38),
			NumberSequenceKeypoint.new(1, 0.10),
		})
		boardShade.Parent = boardWash
		local chartMark = Instance.new("ImageLabel")
		chartMark.AnchorPoint = Vector2.new(0.5, 0.5)
		chartMark.Position = UDim2.fromScale(0.6, 0.42)
		chartMark.Size = UDim2.fromScale(0.5, 0.78)
		chartMark.BackgroundTransparency = 1
		chartMark.ScaleType = Enum.ScaleType.Fit
		chartMark.Image = "rbxassetid://" .. AssetIds["Menu/chart_compass"]
		chartMark.ImageTransparency = if string.find(boardArtKey, "CardArt/battle_", 1, true) == 1 then 1 else 0.92
		chartMark.ImageColor3 = Color3.fromRGB(214, 170, 96)
		chartMark.Visible = not opts.cardOnly
		chartMark.Parent = bg
		local battleLine = Instance.new("Frame")
		battleLine.AnchorPoint = Vector2.new(0, 0.5)
		battleLine.Position = if compactCards then UDim2.fromScale(0.13, 0.389) else UDim2.fromScale(if opts.cardOnly then 0.02 else 0.2, if opts.cardOnly then 0.39 else 0.42)
		battleLine.Size = UDim2.fromScale(if compactCards then 0.858 elseif opts.cardOnly then 0.76 else 0.78, 0.004)
		battleLine.BackgroundColor3 = Color3.fromRGB(214, 170, 96)
		battleLine.BorderSizePixel = 0
		battleLine.ZIndex = 3
		battleLine.Visible = not opts.cardOnly
		battleLine.Parent = bg
		local lineFade = Instance.new("UIGradient")
		lineFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.9) })
		lineFade.Parent = battleLine

		-- 전투판·왼쪽 지도자·오른쪽 점수/패스·하단 손패의 실제 터치 영역을 분리한다.
		local duelLayout = { top = 48, boardEnd = 0.720, handX = 0.025, handWidth = 0.742 }
		if opts.cardOnly then
			duelLayout.opening = m.round == 1 and not m.over and #m.hand.me > 0
				and (m.played.me or 0) == 0 and (m.played.foe or 0) == 0
			local w, h = math.max(320, cardViewport.X), math.max(240, cardViewport.Y)
			duelLayout.top = math.clamp(math.round(h * 0.046), 13, 40)
			duelLayout.boardEnd = if compactCards then math.clamp(1 - math.max(96, h * 0.315) / h, 0.58, 0.725) else 0.755
			duelLayout.left = math.clamp(math.round(w * 0.111), 51, 165)
			duelLayout.right = math.clamp(math.round(w * (if landscapeCards then 0.145 else 0.198)), 68, 225)
			duelLayout.boardH = math.max(110, math.floor(h * duelLayout.boardEnd) - duelLayout.top - 4)
			duelLayout.boardW = w - duelLayout.left - duelLayout.right
			duelLayout.handTop = math.floor(h * duelLayout.boardEnd)
			duelLayout.detailW = math.clamp(math.round(w * 0.204), 103, 310)
			duelLayout.handX = duelLayout.left + 4
			duelLayout.handWidth = math.max(101, w - duelLayout.handX - duelLayout.right - 5)
			duelLayout.handLift = math.clamp(math.round(h * 0.07), 16, 51)
			duelLayout.railX = math.floor(duelLayout.right * 0.58)
			duelLayout.scoreWidth = math.floor(math.min(duelLayout.right - 14, h * 0.29))
			duelLayout.scoreHeight = math.floor(duelLayout.scoreWidth * 296 / 560)
			duelLayout.scoreSize = math.max(24, math.min(duelLayout.scoreHeight, 92))
			duelLayout.passSize = math.clamp(math.round(h * 0.176), 44, math.min(duelLayout.right - 10, 128))
			local radiusSum = math.ceil((duelLayout.scoreHeight + duelLayout.passSize) / 2)
			duelLayout.enemyY = math.round(h * (if compactCards then 0.268 else 0.239))
			duelLayout.passY = math.max(duelLayout.enemyY + radiusSum + 5, math.round(h * 0.45))
			duelLayout.playerY = math.max(duelLayout.passY + radiusSum + 5, math.round(h * 0.643))
			duelLayout.pileW = math.clamp(math.round(h * 0.103), 24, math.min(74, duelLayout.right - 25))
			duelLayout.pileH = math.round(duelLayout.pileW / portraitCardRatio)
			duelLayout.foePileY = math.max(duelLayout.pileH / 2 + 4, duelLayout.enemyY - duelLayout.scoreHeight / 2 - duelLayout.pileH / 2 - 6)
			duelLayout.minePileY = math.min(h - duelLayout.pileH / 2 - 7, math.max(math.round(h * 0.84), duelLayout.playerY + duelLayout.scoreHeight / 2 + duelLayout.pileH / 2 + 7))
		end
		local titleBar = Instance.new("Frame")
		titleBar.Position = UDim2.fromScale(0.02, 0.012)
		titleBar.Size = UDim2.fromScale(0.96, 0.063)
		titleBar.BackgroundColor3 = paper
		titleBar.BorderSizePixel = 0
		titleBar.Parent = g
		frameEdge(titleBar, brass, 5)
		emblem(titleBar, "Menu/codex", UDim2.fromScale(0.015, 0.5), UDim2.fromScale(0.065, 0.88))
		local header = label(titleBar, "", 18, ink)
		header.Position = UDim2.fromScale(0.09, 0)
		header.Size = if compactCards then UDim2.new(0.89, -84, 1, 0) else UDim2.fromScale(0.89, 1)
		header.TextXAlignment = Enum.TextXAlignment.Left
		header.TextStrokeTransparency = 1
		header.TextScaled = true
		header.TextWrapped = true
		local headerLimit = Instance.new("UITextSizeConstraint")
		headerLimit.MaxTextSize = 18
		headerLimit.Parent = header
		local battleRound, battleTurn
		local displayedScore, displayedRound, scorePulse
		if opts.cardOnly then
			titleBar.Visible = false
			battleRound = label(g, "", 17, CardTheme.cream, true)
			battleRound.Name = "BattleRound"
			battleRound.Position = UDim2.fromOffset(6, 1)
			battleRound.Size = UDim2.fromOffset(duelLayout.left - 9, duelLayout.top - 1)
			battleRound.TextScaled = true
			battleRound.ZIndex = 8
			battleTurn = label(g, "", 15, CardTheme.cream, true)
			battleTurn.Name = "BattleTurn"
			battleTurn.Position = UDim2.fromOffset(5, duelLayout.handTop + 1)
			battleTurn.Size = UDim2.fromOffset(duelLayout.left - 10, 18)
			battleTurn.TextScaled = true
			battleTurn.TextXAlignment = Enum.TextXAlignment.Left
			battleTurn.ZIndex = 10
		end
		-- 안내와 잠깐의 조언은 하단 좌측 여백을 공유한다. 네 전투줄을 가리지 않는다.
		local guidanceSize = if opts.cardOnly then UDim2.fromOffset(duelLayout.detailW - 8, 32) else UDim2.fromScale(0.96, 0.05)
		local info = label(g, "", 15, Color3.fromRGB(250, 236, 200))
		info.Name = "CardBattleGuidance"
		info.Position = if opts.cardOnly then UDim2.fromOffset(5, duelLayout.handTop + 22)
			else UDim2.fromScale(0.02, 0.08)
		info.Size = guidanceSize
		if opts.cardOnly then info.ZIndex, info.Visible = 12, false end
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextTruncate = Enum.TextTruncate.AtEnd
		info.BackgroundTransparency = if opts.cardOnly then 1 else 0.45
		if opts.cardOnly then info.TextWrapped, info.TextSize = true, 12 end
		info.BackgroundColor3 = Color3.fromRGB(46, 40, 34)
		local infoCorner = Instance.new("UICorner")
		infoCorner.CornerRadius = UDim.new(0, 8)
		infoCorner.Parent = info
		local infoPad = Instance.new("UIPadding")
		infoPad.PaddingLeft = UDim.new(0, if opts.cardOnly then 0 else 10)
		infoPad.Parent = info
		-- [라운드 결과] 승리·무승부·패배 원화는 안내 문자 위에 짧게 표시한다.
		local roundResult = Instance.new("ImageLabel")
		roundResult.Name = "CardBattleRoundResult"
		roundResult.AnchorPoint = Vector2.new(0.5, 0)
		roundResult.Position = if compactCards then UDim2.fromScale(0.5, 0.235) else UDim2.fromScale(0.5, 0.13)
		roundResult.Size = UDim2.fromOffset(70, 70)
		roundResult.BackgroundTransparency = 1
		roundResult.ScaleType = Enum.ScaleType.Fit
		roundResult.ZIndex = 27
		roundResult.Visible = false
		roundResult.Parent = g
		local roundResultTick = 0
		local roundRevealUntil = 0
		local passArmedAt = -math.huge
		local reducedCardMotion = opts.cardOnly and game:GetService("GuiService").ReducedMotionEnabled
		local roundBanner = label(g, "", 20, Color3.fromRGB(255, 236, 195), true)
		roundBanner.Name = "CardRoundVerdict"
		roundBanner.AnchorPoint = Vector2.new(0.5, 0.5)
		roundBanner.Position = UDim2.fromScale(0.48, 0.44)
		roundBanner.Size = UDim2.fromScale(0.62, 0.19)
		roundBanner.BackgroundColor3 = Color3.fromRGB(16, 31, 43)
		roundBanner.BackgroundTransparency = 0.06
		roundBanner.BorderSizePixel = 0
		roundBanner.TextScaled = true
		roundBanner.TextWrapped = true
		roundBanner.ZIndex = 28
		roundBanner.Visible = false
		local bannerSize = Instance.new("UITextSizeConstraint")
		bannerSize.MaxTextSize = 22
		bannerSize.Parent = roundBanner
		frameEdge(roundBanner, brass, 7)

		local boardFrame = Instance.new("Frame")
		boardFrame.Position = if opts.cardOnly then UDim2.fromOffset(duelLayout.left, duelLayout.top) else UDim2.fromScale(0.2, 0.14)
		boardFrame.Size = if opts.cardOnly then UDim2.fromOffset(duelLayout.boardW, duelLayout.boardH)
			else UDim2.fromScale(0.78, 0.56)
		boardFrame.BackgroundTransparency = 1
		boardFrame.Parent = g
		-- 왼쪽 정보판: 양쪽 합계 원, 목숨 보석, 멈춤 표시, 날씨
		local panel = Instance.new("Frame")
		panel.Position = if opts.cardOnly then UDim2.fromOffset(5, duelLayout.top) else UDim2.fromScale(0.02, 0.14)
		panel.Size = if opts.cardOnly then UDim2.fromOffset(duelLayout.left - 10, duelLayout.boardH) else UDim2.fromScale(0.17, 0.56)
		panel.BackgroundColor3 = if opts.cardOnly then CardTheme.leather else Color3.fromRGB(30, 23, 19)
		panel.BorderSizePixel = 0
		panel.Parent = g
		if opts.cardOnly then panel.BackgroundTransparency = 1 else frameEdge(panel, brass, 6) end
		local function battleBack(side)
			if not opts.cardOnly then return nil end
			-- The same public side faction shown beside the score; never infer this from a hidden card.
			local faction = m.faction and m.faction[side]
			if faction and regionBattleArt[faction] then
				local back = AssetIds["CardArt/ui_cardback_" .. faction]
				if back then return back end
			end
			return AssetIds["CardArt/ui_card_back_decks"] or AssetIds["CardArt/battle_card_back"]
		end
		local function sidePlate(y, color, side)
			local backId = battleBack(side)
			local plate = Instance.new("Frame")
			plate.Position = if compactCards then UDim2.fromScale(0.04, if y < 0.5 then 0.012 else 0.508) else UDim2.fromScale(0.05, y)
			plate.Size = if compactCards then UDim2.fromScale(0.92, 0.48) else UDim2.fromScale(0.9, 0.4)
			plate.BackgroundColor3 = color
			plate.BorderSizePixel = 0
			plate.Parent = panel
			frameEdge(plate, brass, 5)
			local who = label(plate, "", 14, Color3.fromRGB(250, 236, 200), true)
			who.Position = UDim2.fromScale(0.04, 0.02)
			who.Size = UDim2.fromScale(0.92, 0.2)
			who.TextScaled = true
			if opts.cardOnly then who.ZIndex = 3 end
			local total = label(plate, "0", 30, Color3.fromRGB(46, 33, 22), true)
			total.AnchorPoint = Vector2.new(0.5, 0.5)
			total.Position = UDim2.fromScale(0.5, 0.52)
			total.Size = UDim2.fromScale(0.4, 0.42)
			total.BackgroundColor3 = Color3.fromRGB(232, 194, 120)
			if opts.cardOnly then total.Name, total.ZIndex = "SideHandCount", 3 end
			total.BackgroundTransparency = 0
			total.TextScaled = true
			total.TextStrokeTransparency = 1
			if opts.cardOnly then battlePlate(total, Color3.fromRGB(28, 42, 49), false, 4)
			else frameEdge(total, Color3.fromRGB(255, 226, 150), 99) end
			local gems = label(plate, "", 18, Color3.fromRGB(255, 120, 96), true)
			gems.Position = UDim2.fromScale(0.04, 0.78)
			gems.Size = UDim2.fromScale(0.92, 0.2)
			gems.TextScaled = true
			if opts.cardOnly then gems.ZIndex = 3 end
			-- [카드 전투] 옛 원형 지도자 초상 제거, 비카드 접현전은 기존 기능 유지.
			local leader
			if not opts.cardOnly then
				-- 지도자 초상(왼쪽 원)과 덱 더미(오른쪽 겹친 카드 + 남은 장수)
				leader = label(plate, "", 16, Color3.fromRGB(46, 33, 22), true)
				leader.AnchorPoint = Vector2.new(0, 0.5)
				leader.Position = UDim2.fromScale(0.03, 0.52)
				leader.Size = UDim2.fromScale(0.27, 0.36)
				leader.BackgroundColor3 = Color3.fromRGB(214, 176, 104)
				leader.BackgroundTransparency = 0
				leader.TextScaled = true
				leader.TextStrokeTransparency = 1
				local ar = Instance.new("UIAspectRatioConstraint")
				ar.Parent = leader
				local rc = Instance.new("UICorner")
				rc.CornerRadius = UDim.new(1, 0)
				rc.Parent = leader
				frameEdge(leader, Color3.fromRGB(255, 226, 150), 99)
			end
			local pile = Instance.new("Frame")
			pile.AnchorPoint = Vector2.new(1, 0.5)
			pile.Position = UDim2.fromScale(0.97, 0.52)
			pile.Size = UDim2.fromScale(0.24, 0.4)
			pile.BackgroundTransparency = 1
			pile.Parent = if opts.cardOnly then g else plate
			local pileSheets = {}
			for k = 2, 0, -1 do
				local sheet = Instance.new("Frame")
				sheet.Position = UDim2.fromScale(0.0 + k * 0.08, 0.0 + k * 0.05)
				sheet.Size = UDim2.fromScale(0.72, 0.82)
				sheet.BackgroundColor3 = Color3.fromRGB(34 + k * 8, 56 + k * 8, 84 + k * 8)
				sheet.BorderSizePixel = 0
				sheet.Parent = pile
				pileSheets[k + 1] = sheet
				if backId then sheet.BackgroundTransparency = 1 else frameEdge(sheet, brass, 3) end
				-- [카드 뒷면] 등록된 진영 덱 원화를 각 카드 층에서 재사용한다.
				if backId then
					local backArt = Instance.new("ImageLabel")
					backArt.Name = "CardBackArtwork"
					backArt.Size = UDim2.fromScale(1, 1)
					backArt.BackgroundTransparency = 1
					backArt.ScaleType = if opts.cardOnly then Enum.ScaleType.Fit else Enum.ScaleType.Crop
					backArt.Image = "rbxassetid://" .. tostring(backId)
					backArt.Parent = sheet
					local backCorner = Instance.new("UICorner")
					backCorner.CornerRadius = UDim.new(0, 3)
					backCorner.Parent = backArt
				end
			end
			local deckCount = label(pile, "", 14, Color3.fromRGB(250, 236, 200), true)
			deckCount.Size = UDim2.fromScale(0.72, 0.82)
			deckCount.TextScaled = true
			deckCount.ZIndex = 5
			if opts.cardOnly then
				pile.Name = if y < 0.5 then "RivalDrawPile" else "AlliedDrawPile"
				pile.AnchorPoint = Vector2.new(0.5, 0.5)
				local width, height = duelLayout.pileW, duelLayout.pileH
				local step = math.max(2, math.round(width * 0.067))
				local countWidth = math.max(20, math.min(48, duelLayout.right - width - step * 2 - 8))
				local totalWidth = width + step * 2 + countWidth
				local leftInset = math.clamp(duelLayout.right - totalWidth / 2 - duelLayout.railX - 3, 0,
					math.clamp(math.floor(duelLayout.right * 0.15), 6, 32))
				pile.Position = UDim2.new(1, -(duelLayout.railX + leftInset), 0, if y < 0.5 then duelLayout.foePileY else duelLayout.minePileY)
				pile.Size = UDim2.fromOffset(totalWidth, height + step)
				for index, sheet in pileSheets do
					local offset = (index - 1) * step
					sheet.Size = UDim2.fromOffset(width, height)
					sheet.Position = UDim2.fromOffset(offset, offset / 2)
					sheet.ZIndex = 5 - index
				end
				deckCount.Name = "DrawCount"
				deckCount.Position = UDim2.fromOffset(width + step * 2 + 2, 0)
				deckCount.Size = UDim2.fromOffset(countWidth - 2, height)
				deckCount.Font = Enum.Font.GothamBlack
				deckCount.TextStrokeTransparency = 0.55
				local limit = Instance.new("UITextSizeConstraint")
				limit.MaxTextSize, limit.Parent = math.clamp(math.round(height * 0.30), 13, 30), deckCount
			end
			local score, passMark
			if opts.cardOnly then
				-- 지도자는 좌측 카드, 점수는 우측 독립 메달. 좌측에 구형 점수 열을 남기지 않는다.
				plate.Position = UDim2.fromScale(0, if y < 0.5 then 0.027 else 0.53)
				plate.Size = UDim2.fromScale(1, 0.46)
				plate.BackgroundTransparency = 1
				plate:FindFirstChildOfClass("UIStroke").Transparency = 1
				who.Position, who.Size = UDim2.fromScale(0.02, 0.80), UDim2.fromScale(0.96, 0.12)
				who.TextTruncate = Enum.TextTruncate.AtEnd
				gems.Position, gems.Size = UDim2.fromScale(0.10, 0.91), UDim2.fromScale(0.80, 0.13)

				local foe = y < 0.5
				local center = if foe then duelLayout.enemyY else duelLayout.playerY
				local rim = if foe then Color3.fromRGB(229, 155, 121) else Color3.fromRGB(160, 226, 207)
				score = label(g, "0", 30, rim, true)
				score.Name = if foe then "RivalScoreMedallion" else "AlliedScoreMedallion"
				score.AnchorPoint = Vector2.new(0.5, 0.5)
				score.Position = UDim2.new(1, -duelLayout.railX, 0, center)
				score.Size = UDim2.fromOffset(duelLayout.scoreWidth, duelLayout.scoreSize)
				score.BackgroundColor3, score.BackgroundTransparency = Color3.fromRGB(18, 31, 35), 0.12
				score.TextScaled, score.TextStrokeTransparency, score.ZIndex = true, 0.75, 7
				score.Font = Enum.Font.GothamBlack
				frameEdge(score, rim, 99).Thickness = if compactCards then 1.4 else 2.1
				local inner = Instance.new("Frame")
				inner.AnchorPoint, inner.Position, inner.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86)
				inner.BackgroundTransparency, inner.Active, inner.ZIndex = 1, false, score.ZIndex
				inner.Parent = score
				frameEdge(inner, brass, 99).Transparency = 0.30

				-- 오른쪽에는 진영 합계만. 손패/덱은 각각 실제 카드 더미 옆에 둔다.
				total.Visible = false
				local scoreArtId = AssetIds[if foe then "CardArt/ui_mare_score_rival" else "CardArt/ui_mare_score_allied"]
				if scoreArtId then
					local instrument = Instance.new("Frame")
					instrument.Name = if foe then "RivalScoreInstrument" else "AlliedScoreInstrument"
					instrument.AnchorPoint, instrument.Position = Vector2.new(0.5, 0.5), score.Position
					instrument.Size = UDim2.fromOffset(duelLayout.scoreWidth, duelLayout.scoreHeight)
					instrument.BackgroundTransparency, instrument.Active, instrument.ZIndex = 1, false, 7
					instrument.Parent = g
					local art = Instance.new("ImageLabel")
					art.Name = "OriginalBrassScoreArtwork"
					art.Size, art.BackgroundTransparency, art.ZIndex = UDim2.fromScale(1, 1), 1, 7
					art.Image = "rbxassetid://" .. tostring(scoreArtId)
					art.ScaleType, art.Active, art.Parent = Enum.ScaleType.Fit, false, instrument
					for _, part in score:GetChildren() do part:Destroy() end
					score.Parent = instrument
					score.Position, score.Size = UDim2.fromScale(0.51, 0.61), UDim2.fromScale(0.53, 0.57)
					score.BackgroundTransparency, score.ZIndex = 1, 9
					local caption = label(instrument, if foe then t("상대", "Rival") else t("나", "You"), 13, CardTheme.cream, true)
					caption.Name = "ScoreSideCaption"
					caption.AnchorPoint, caption.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.51, 0.26)
					caption.Size, caption.TextScaled, caption.ZIndex = UDim2.fromScale(0.50, 0.23), true, 9
					local cap = Instance.new("UITextSizeConstraint")
					cap.MaxTextSize, cap.Parent = if compactCards then 11 else 16, caption
				end
				passMark = label(plate, t("패스", "Passed"), 12, Color3.fromRGB(255, 227, 190), true)
				passMark.Name = "SidePassed"
				passMark.Position, passMark.Size = UDim2.fromScale(0.05, 0.61), UDim2.fromScale(0.90, 0.16)
				passMark.TextScaled, passMark.ZIndex, passMark.Visible = true, 12, false
			end
			return { who = who, total = total, gems = gems, plate = plate, leader = leader, deck = deckCount, deckSheets = pileSheets, score = score, passed = passMark, backId = backId }
		end
		local foePlate = sidePlate(0.02, if opts.cardOnly then CardTheme.rival else Color3.fromRGB(88, 58, 50), "foe")
		local mePlate = sidePlate(0.58, if opts.cardOnly then CardTheme.allied else Color3.fromRGB(58, 74, 62), "me")
		if opts.cardOnly and foePlate.backId then
			-- 실제 상대 손패 수에 맞춘 카드 뒷면. 일부만 보이며 덱 더미와 혼동하지 않는다.
			for index = 1, 3 do
				local back = Instance.new("ImageLabel")
				back.Name = "RivalHandBack" .. index
				back.Image = "rbxassetid://" .. tostring(foePlate.backId)
				back.AnchorPoint = Vector2.new(0.5, 1)
				back.Position = UDim2.new(0.5, (index - 2) * math.max(23, math.floor(duelLayout.boardH * 0.17)), 0, duelLayout.top)
				back.Size = UDim2.fromOffset(math.max(24, math.floor(duelLayout.boardH * 0.16)), math.max(34, math.floor(duelLayout.boardH * 0.23)))
				back.Rotation = (index - 2) * 8
				back.ScaleType, back.BackgroundTransparency, back.ZIndex = Enum.ScaleType.Fit, 1, 4
				back.Parent = g
			end
		end
		if opts.cardOnly then
			for _, entry in { { "RivalHandCount", foePlate }, { "AlliedHandCount", mePlate } } do
				local foe = entry[2] == foePlate
				local count = label(g, "", 15, CardTheme.cream, true)
				count.Name = entry[1]
				count.AnchorPoint = Vector2.new(0, if foe then 0 else 0.5)
				count.Position = if foe then UDim2.new(0.5, math.clamp(math.round(duelLayout.boardH * 0.23), 34, 122), 0, 2)
					else UDim2.new(0, 6, 1, -19)
				count.Size = UDim2.fromOffset(math.clamp(math.round(duelLayout.right * 0.24), 25, 48), if compactCards then 16 else 23)
				count.TextScaled, count.TextXAlignment, count.ZIndex = true, Enum.TextXAlignment.Left, 8
				count.TextStrokeTransparency = 0.52
				local limit = Instance.new("UITextSizeConstraint")
				limit.MaxTextSize, limit.Parent = if compactCards then 14 else 20, count
				entry[2].handCount = count
			end
		end
		local weatherTag = label(panel, "", 13, Color3.fromRGB(192, 212, 239), true)
		weatherTag.Position = UDim2.fromScale(0.04, 0.435)
		weatherTag.Size = UDim2.fromScale(0.92, 0.13)
		weatherTag.TextScaled = true
		weatherTag.TextWrapped = true
		weatherTag.Visible = not compactCards and not opts.cardOnly
		-- 동료 조언·적 정찰 말풍선 (한 판에 한 번, 한 전투에 최대 3번)
		-- [조언 표시] 카드 대전에선 중앙 통로의 짧은 알림만 사용하고 상시 안내판을 그리지 않는다.
		local adviceTag = label(g, "", 14, Color3.fromRGB(255, 233, 170), true)
		adviceTag.Name = "CardBattleAdvice"
		adviceTag.Position = info.Position
		adviceTag.Size = guidanceSize
		if opts.cardOnly then
			adviceTag.AnchorPoint = Vector2.new(0.5, 0.5)
			adviceTag.Position = UDim2.fromOffset(duelLayout.left + duelLayout.boardW / 2, duelLayout.top + duelLayout.boardH * 0.498)
			adviceTag.Size = UDim2.fromOffset(math.min(460, duelLayout.boardW - 8), math.min(30, math.floor(duelLayout.boardH * 0.056)))
			adviceTag.TextTruncate = Enum.TextTruncate.AtEnd
		end
		adviceTag.TextScaled = true
		adviceTag.TextWrapped = not opts.cardOnly
		adviceTag.BackgroundColor3 = Color3.fromRGB(40, 33, 26)
		adviceTag.BackgroundTransparency = if opts.cardOnly then 0.28 else 0
		adviceTag.Visible = false
		adviceTag.ZIndex = 20
		local adviceRound, adviceCount, adviceToken = 0, 0, 0

		local function sayAdvice(text, seconds, alreadyLocalized)
			if english and not alreadyLocalized then
				if string.find(text, "정찰:", 1, true) then
					text = "Scout: counter the enemy's weakest row."
				elseif string.find(text, "상대가 멈췄어요. 지금 멈추면", 1, true) then
					text = "The opponent passed. Pass now to win this round!"
				elseif string.find(text, "상대가 멈췄어요. 이기려면", 1, true) then
					text = "The opponent passed. Take the lead before passing."
				elseif string.find(text, "많이 밀려요", 1, true) then
					text = "You are behind. Scorch or Snipe can remove a powerful enemy."
				elseif string.find(text, "점수가 크게 밀려요", 1, true) then
					text = "You are far behind. Consider saving cards for the next round."
				elseif string.find(text, "상성에서 밀려요", 1, true) then
					text = "This row has a disadvantage. Use a more favorable row."
				elseif string.find(text, "손패가 얼마", 1, true) then
					text = "Your hand is almost empty. Consider passing to save cards."
				else
					text = "Check the row matchups before choosing a card."
				end
			end
			adviceToken += 1
			local mine = adviceToken
			adviceTag.Text = text
			info.Visible = false
			adviceTag.Visible = true
			cardTimers[task.delay(seconds or 7, function()
				cardTimers[coroutine.running()] = nil
				if finished or not g.Parent then return end
				if adviceToken == mine and adviceTag.Parent and info.Parent then
					adviceTag.Visible = false
					info.Visible = not opts.cardOnly
				end
			end)] = true
		end
		do
			local sc = BC.scout(cfg and cfg.seed or 1, { boss = opts.isBoss == true })
			cardTimers[task.delay(0.6, function()
				cardTimers[coroutine.running()] = nil
				if finished or not g.Parent then return end
				if adviceTag.Parent then
					sayAdvice(if opts.cardOnly then string.format("정찰: 상대는 %s · %s 덱. 약한 줄은 %s이니 %s 줄 카드가 유리해요.", sc.faction, sc.style, sc.weakName, BC.ROW_NAME[sc.counterRow]) else string.format("정찰: 적은 %s · %s · %s. 약한 줄은 %s이니 %s 줄 카드가 유리해요.", sc.faction, sc.style, sc.sea, sc.weakName, BC.ROW_NAME[sc.counterRow]), 9)
				end
			end)] = true
		end
		-- [손패 받침대] 카드 아이콘·터치 확대 기능은 기존 ScrollingFrame에서 처리한다.
		local handTray = Instance.new("Frame")
		handTray.Name = "NavalCardHandTray"
		handTray.Position = if compactCards then UDim2.fromScale(0.012, 0.705) else UDim2.fromScale(if opts.cardOnly then 0.02 else 0.015, if opts.cardOnly then 0.735 else 0.715)
		handTray.Size = if compactCards then UDim2.fromScale(0.776, 0.285) else UDim2.fromScale(if opts.cardOnly then 0.76 else 0.75, if opts.cardOnly then 0.255 else 0.275)
		if opts.cardOnly then
			handTray.Position = UDim2.fromOffset(duelLayout.handX - 4, duelLayout.handTop)
			handTray.Size = UDim2.new(0, duelLayout.handWidth + 8, 1 - duelLayout.boardEnd, -3)
		end
		handTray.BackgroundColor3 = if opts.cardOnly then CardTheme.leather else Color3.fromRGB(18, 39, 58)
		handTray.BackgroundTransparency = if opts.cardOnly then 1 else 0.27
		handTray.BorderSizePixel = 0
		handTray.Parent = g
		local trayStroke = frameEdge(handTray, Color3.fromRGB(203, 157, 86), 8)
		trayStroke.Thickness = 2
		local trayGradient = Instance.new("UIGradient")
		trayGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 58, 79)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(12, 28, 48)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(27, 55, 72)),
		})
		trayGradient.Rotation = 90
		trayGradient.Parent = handTray
		if opts.cardOnly then
			local rim = handTray:FindFirstChildOfClass("UIStroke")
			if rim then rim.Transparency = 1 end
		end
		local handFrame = Instance.new("ScrollingFrame")
		handFrame.Position = if compactCards then UDim2.fromScale(0.018, 0.709) else UDim2.fromScale(if opts.cardOnly then 0.025 else 0.02, if opts.cardOnly then 0.739 else 0.72)
		handFrame.Size = if compactCards then UDim2.fromScale(0.764, 0.279) else UDim2.fromScale(if opts.cardOnly then 0.75 else 0.74, if opts.cardOnly then 0.249 else 0.26)
		if opts.cardOnly then
			handFrame.Position = UDim2.fromOffset(duelLayout.handX, duelLayout.handTop - duelLayout.handLift)
			handFrame.Size = UDim2.new(0, duelLayout.handWidth, 1 - duelLayout.boardEnd, duelLayout.handLift - 3)
		end
		handFrame.BackgroundTransparency = 1
		handFrame.BorderSizePixel = 0
		handFrame.ScrollingDirection = Enum.ScrollingDirection.X
		handFrame.AutomaticCanvasSize = Enum.AutomaticSize.X
		handFrame.CanvasSize = UDim2.fromOffset(0, 0)
		handFrame.ScrollBarThickness = if landscapeCards then 2 elseif opts.cardOnly then 5 else 4
		handFrame.ElasticBehavior = if opts.cardOnly then Enum.ElasticBehavior.Never else Enum.ElasticBehavior.WhenScrollable
		handFrame.ScrollBarImageColor3 = Color3.fromRGB(186, 141, 73)
		local handPadding = Instance.new("UIPadding")
		handPadding.PaddingTop = UDim.new(0, if opts.cardOnly then duelLayout.handLift else 10)
		handPadding.PaddingBottom = UDim.new(0, if opts.cardOnly then 1 else 8)
		handPadding.PaddingLeft = UDim.new(0, 3)
		handPadding.Parent = handFrame
		handFrame.Parent = g
		local handLay = Instance.new("UIListLayout")
		handLay.FillDirection = Enum.FillDirection.Horizontal
		handLay.SortOrder = Enum.SortOrder.LayoutOrder
		handLay.Padding = UDim.new(0, 5)
		if opts.cardOnly then
			handLay.VerticalAlignment = Enum.VerticalAlignment.Bottom
			handLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		end
		handLay.Parent = handFrame

		local showLeaderCard -- [전투 중 지도자 카드] 기존 카드 확대 UI를 사용한다.
		local function mkSide(text, y, color, assetKey, onClick)
			local b = Instance.new("TextButton")
			b.Text = ""
			if compactCards then
				-- [작은 화면 터치] 버튼 줄(높이 약 23px)을 없애고 손패 오른쪽 세로 칸에 둔다.
				-- 패스는 위, 손패 교체는 아래로 분리해 높이 약 44px 이상을 확보하고 전장·손패에 공간을 돌려준다.
				local lower = y == 0.70 or y == 0.895
				local touchHeight = math.max(44, math.floor((if g.AbsoluteSize.Y > 0 then g.AbsoluteSize.Y else battleViewport.Y) * 0.128))
				-- [실제 촬영 복구] 카메라 높이가 아닌 ScreenGui 하단 기준: 상단 시스템 영역만큼 밀려 잘리지 않는다.
				b.Position = UDim2.new(0.8, 0, 0.99, -(if lower then touchHeight else 2 * touchHeight + 4))
				b.Size = UDim2.new(0.188, 0, 0, touchHeight)
			else
				b.Position = UDim2.fromScale(0.78, y)
				b.Size = UDim2.fromScale(0.2, 0.058)
			end
			b.BackgroundColor3 = color
			b.BorderSizePixel = 0
			b.Parent = g
			-- [실제 조작 버튼] 원화는 배경만 담당하며 기존 클릭 입력을 가리지 않는다.
			local buttonArtId = opts.cardOnly and AssetIds["CardArt/ui_button_ink"]
			if buttonArtId then
				local buttonArt = Instance.new("ImageLabel")
				buttonArt.Name = "CardBattleButtonArtwork"
				buttonArt.Size = UDim2.fromScale(1, 1)
				buttonArt.BackgroundTransparency = 1
				buttonArt.ScaleType = Enum.ScaleType.Stretch
				buttonArt.Image = "rbxassetid://" .. tostring(buttonArtId)
				buttonArt.ImageTransparency = 0.28
				buttonArt.Parent = b
			end
			frameEdge(b, brass, 5)
			local icon = emblem(b, assetKey, UDim2.fromScale(0.05, 0.5), UDim2.fromScale(0.25, 0.78))
			local title = label(b, text, 14, Color3.fromRGB(250, 236, 200))
			title.Name = "Caption"
			if opts.cardOnly then title.ZIndex = 5 end
			title.Position = UDim2.fromScale(0.34, 0)
			title.Size = UDim2.fromScale(0.62, 1)
			title.TextScaled = true
			title.TextWrapped = true
			local limit = Instance.new("UITextSizeConstraint")
			limit.MaxTextSize = 15
			limit.Parent = title
			b.Activated:Connect(onClick)
			return b, icon
		end

		local render
		local auto = false
		local playing = false
		local activeFlightTween
		local selected
		local cardMotions = {}
		-- 모든 카드가 공유하는 단일 프레임 갱신. 손패 10장 + 최근 전장 2장도 모바일에서 관리한다.
		local lastPlayed = { me = nil, foe = nil }
		local cardMotionStep = RunService.RenderStepped:Connect(function(dt)
			for _, moving in cardMotions do moving.step(dt) end
		end)
		g.Destroying:Connect(function()
			cardMotionStep:Disconnect()
			if activeFlightTween then activeFlightTween:Cancel(); activeFlightTween = nil end
			if duelLayout.liftTween then duelLayout.liftTween:Cancel(); duelLayout.liftTween:Destroy(); duelLayout.liftTween = nil end
			-- [카드배틀 종료] 아직 실행되지 않은 화면·음향 예약만 취소한다.
			for timer in cardTimers do task.cancel(timer) end
			table.clear(cardTimers)
			if scorePulse then scorePulse:Cancel(); scorePulse = nil end
			for _, moving in cardMotions do moving.stop() end
			table.clear(cardMotions)
			-- [카드 인공지능 종료] 결과 전달 중인 현재 스레드는 취소하지 않는다.
			if cardAiThread and cardAiThread ~= coroutine.running() and coroutine.status(cardAiThread) ~= "dead" then
				task.cancel(cardAiThread)
			end
			cardAiThread = nil
		end)
		local rowTargets = { me = {}, foe = {} }
		-- 손패 선택·터치 배치·드래그는 모두 동일한 실제 배치 목표를 사용한다.
		local dropGlow
		local forecastGlows = {}
		local function clearDropHint()
			for _, glow in forecastGlows do glow:Destroy() end
			table.clear(forecastGlows)
			if dropGlow then
				if dropGlow.tween then
					dropGlow.tween:Cancel()
					dropGlow.tween:Destroy()
				end
				if dropGlow.target.Parent then dropGlow.target:SetAttribute("CardDropCandidate", nil) end
				dropGlow.surface:Destroy()
				dropGlow = nil
			end
		end
		g.Destroying:Connect(clearDropHint)
		function duelLayout.targetFor(c)
			if c.special then return boardFrame end
			local side = if c.ability == "spy" or c.ability == "defect" or c.ability == "feigned" then "foe" else "me"
			local cards = rowTargets[side][BC.lane(c)]
			return cards and cards.Parent
		end
		function duelLayout.contains(target, pos)
			if not target or not target.Parent or not pos then return false end
			local p, size = target.AbsolutePosition, target.AbsoluteSize
			return pos.X >= p.X and pos.X < p.X + size.X and pos.Y >= p.Y and pos.Y < p.Y + size.Y
		end
		local function dropHint(c)
			local target = duelLayout.targetFor(c)
			if not target then return end
			local tint = if opts.cardOnly then Color3.fromRGB(122, 215, 176) else Color3.fromRGB(255, 218, 120)
			local surface = Instance.new("Frame")
			surface.Name = "DropLaneHighlight"
			surface.Size, surface.BorderSizePixel, surface.Active = UDim2.fromScale(1, 1), 0, false
			surface.BackgroundColor3 = tint
			surface.BackgroundTransparency = if opts.cardOnly and not c.special then 0.87 else 1
			surface.Parent = target
			local st = Instance.new("UIStroke")
			st.Name, st.Color = "DropHint", tint
			st.Thickness = if opts.cardOnly then 2 else 3
			st.Transparency = if opts.cardOnly then 0.34 else 0
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Parent = surface
			local tween = if reducedCardMotion then nil else TweenService:Create(st,
				TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.72 })
			if opts.cardOnly then target:SetAttribute("CardDropCandidate", true) end
			dropGlow = { tween = tween, target = target, surface = surface }
			if tween then tween:Play() end
		end
		local boardCards, previousBoard, previousOrder, previousLeaders = {}, {}, {}, {}
		local deployAbilities = {
			spy = true, medic = true, snipe = true, relay = true, eastWind = true, orleans = true,
			humbaba = true, egyptChariot = true, urChariot = true, mactanGuard = true, anaconda = true,
			apache = true, bachDangLure = true, anansi = true, pigHex = true, sirenSong = true,
			unweave = true, musketeerAid = true, monkeyStrike = true, pigGuard = true, sandCleanse = true, sanzangRelief = true,
			witchCurse = true, witchBind = true, witchGuard = true, rats = true, quixote = true,
			savannaLion = true, savannaElephant = true, savannaGiraffe = true, savannaZebra = true,
			gilgamesh = true, enkidu = true, saladinCavalry = true, ishida = true, chaski = true,
		}
		local deployRoles = {
			pierce = true, survey = true, evacuate = true, vanguard = true,
			rearGuard = true, rally = true, mobilize = true,
		}
		local function cardTiming(c)
			local ability, role, special = c.ability, c.starterRole, c.special
			if role == "raid" then return t("매 내 턴", "Each turn") end
			if ability == "charge" then return t("충전 3회", "3 charges") end
			if ability == "lastOrder" then return t("패스할 때", "On pass") end
			if ability == "supply" then return t("다음 라운드", "Next round") end
			if role == "bombard" or ability == "marathon" or ability == "defect" or ability == "feigned"
				or ability == "amazonJaguar" or special == "strait" then
				return t("다음 내 턴", "Next turn")
			end
			if ability == "stakes" or ability == "counter" or ability == "hittiteChariot" or ability == "lakota"
				or ability == "electricEel" or ability == "cyclops" or ability == "musketeerGuard" or ability == "musketeerShield"
				or ability == "legacy" or role == "reinforce" or special == "ambush" or special == "falseOrder"
				or special == "rallyFlag" or special == "mactanShoal" or special == "kadeshTreaty" then
				return t("조건 발동", "Reaction")
			end
			if ability == "comanche" or role == "coverFire" then return t("이동할 때", "On move") end
			if special or deployAbilities[ability] or deployRoles[role] then return t("내는 즉시", "On play") end
			return nil
		end
		local function cardPlacement(c)
			if c.special then return t("전술", "Tactic") end
			if c.ability == "spy" or c.ability == "defect" or c.ability == "feigned" then
				return t("적군 ", "Enemy ") .. rowName(BC.lane(c))
			end
			return rowName(BC.lane(c))
		end
		local function cardStatus(c, activeChain)
			local states, names = {}, {}
			local eventStatus
			local function add(symbol, name)
				table.insert(states, { symbol = symbol, name = name })
				table.insert(names, name)
				-- A chain transition already has its own board notification.
				if not eventStatus and symbol ~= "🔗" then eventStatus = name end
			end
			if c.pigForm then add("🐷", t("변신", "Transformed")) end
			if c.sealedAbility then add("🔒", t("봉인", "Sealed")) end
			if c.anchored then add("⚓", t("이동 제한", "Pinned")) end
			if c.bachDangRound == m.round then add("↔️", t("썰물 표식", "Ebb mark")) end
			if c.shaken then add("🚫", t("강화 차단", "Boost blocked")) end
			if c.pendingReturn then add("↩️", t("복귀 대기", "Return pending")) end
			if c.cover or c.deployCover then add("🛡️", t("엄호", "Guard")) end
			if activeChain then add("🔗", t("연쇄 발동", "Chain active")) end
			if c.reorganize then add("🔄", t("재정비", "Regrouping")) end
			local power = c.tacticPower or 0
			if power < 0 then add("⬇️", t("약화 ", "Weakened ") .. tostring(power)) end
			if power > 0 then add("⬆️", t("강화 +", "Boosted +") .. tostring(power)) end
			if c.ability == "charge" and (not opts.cardOnly or ((c.charges or 0) > 0 and not c.sealedAbility)) then
				add("⏳", t("충전 ", "Charge ") .. tostring(c.charges or 0) .. "/3")
			end
			return states, if #names > 0 then table.concat(names, " · ") else nil, eventStatus
		end
		local function effectTrace(from, to, tint, at)
			local delta = to - from
			local length = delta.Magnitude
			if length < 4 then return end
			cardTimers[task.delay(at, function()
				cardTimers[coroutine.running()] = nil
				if finished or not g.Parent then return end
				if not bg.Parent then return end
				local trail = Instance.new("Frame")
				trail.Size = UDim2.fromOffset(0, 3)
				trail.Rotation = math.deg(math.atan2(delta.Y, delta.X))
				-- Roblox rotates around the center; set the midpoint once and extend symmetrically.
				local midpoint = from + delta / 2
				trail.AnchorPoint = Vector2.new(0.5, 0.5)
				trail.Position = UDim2.fromOffset(midpoint.X, midpoint.Y)
				trail.BackgroundColor3 = tint
				trail.BorderSizePixel = 0
				trail.ZIndex = 34
				trail.Parent = bg
				TweenService:Create(trail, TweenInfo.new(0.16), {
					Size = UDim2.fromOffset(length, 2), BackgroundTransparency = 1,
				}):Play()
				cardTimers[task.delay(0.18, function()
					cardTimers[coroutine.running()] = nil
					if trail.Parent then trail:Destroy() end
				end)] = true
			end)] = true
		end
		local function effectAt(position, size, caption, tint, delay, style)
			cardTimers[task.delay(delay, function()
				cardTimers[coroutine.running()] = nil
				if finished or not g.Parent then return end
				if not g.Parent or not bg.Parent then return end
				if size.X < 1 or size.Y < 1 then return end
				local burst = Instance.new("Frame")
				burst.AnchorPoint = Vector2.new(0.5, 0.5)
				burst.Position = UDim2.fromOffset(position.X, position.Y)
				burst.Size = if style == "hit" then UDim2.fromOffset(size.X * 0.72, 4)
					elseif style == "heal" then UDim2.fromOffset(size.X * 0.76, size.Y * 0.45)
					else UDim2.fromOffset(size.X, size.Y)
				if style == "hit" then burst.Rotation = -23 end
				if style == "stakes" then
					burst.BackgroundColor3 = Color3.fromRGB(71, 161, 199)
					for tooth = 1, 3 do
						local stake = Instance.new("Frame")
						stake.AnchorPoint = Vector2.new(0.5, 1)
						stake.Position = UDim2.fromScale(tooth / 4, 0.94)
						stake.Size = UDim2.fromScale(0.055, 0)
						stake.BackgroundColor3 = Color3.fromRGB(251, 199, 120)
						stake.BorderSizePixel = 0
						stake.Rotation = -10
						stake.ZIndex = 35
						stake.Parent = burst
						TweenService:Create(stake, TweenInfo.new(0.22), { Size = UDim2.fromScale(0.055, 0.6), BackgroundTransparency = 0.18 }):Play()
					end
				elseif style == "vanish" then
					burst.BackgroundTransparency = 1
				end
				burst.BackgroundColor3 = tint
				burst.BackgroundTransparency = 0.72
				burst.BorderSizePixel = 0
				burst.ZIndex = 35
				burst.Parent = bg
				local rim = frameEdge(burst, tint, if style == "guard" then 12 else 5)
				if style == "vanish" then rim.Thickness = 3 end
				rim.Thickness = if style == "guard" then 3 else 1
				TweenService:Create(rim, TweenInfo.new(0.42), { Transparency = 1 }):Play()
				TweenService:Create(burst, TweenInfo.new(0.42), {
					Size = if style == "hit" then UDim2.fromOffset(size.X + 16, 2) else UDim2.fromOffset(size.X + 10, size.Y + 10), BackgroundTransparency = 1,
				}):Play()
				local flash
				if caption == nil then
					local iconKey = if style == "guard" then "CardArt/ui_icon_shield" elseif style == "chain" then "CardArt/ui_card_tactics_clear" else "CardArt/ui_card_trigger_family"
					local assetId = (style == "guard" or style == "chain" or style == "hold" or style == "turn"
						or style == "reaction" or style == "tactic" or style == "leader") and AssetIds[iconKey]
					if assetId then
						local art = Instance.new("ImageLabel")
						art.Name = "ActualBattleCue"
						art.Image, art.BackgroundTransparency, art.ScaleType = "rbxassetid://" .. tostring(assetId), 1, Enum.ScaleType.Fit
						local cell = if style == "hold" or style == "chain" then 0 elseif style == "turn" then 1
							elseif style == "reaction" then 2 elseif style == "tactic" then 3 elseif style == "leader" then 4 else nil
						if cell ~= nil then
							art.ImageRectSize, art.ImageRectOffset = Vector2.new(128, 128), Vector2.new(cell * 128, 0)
						end
						local iconSize = math.max(14, math.min(33, math.min(size.X, size.Y) * 0.46))
						art.AnchorPoint, art.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(position.X, position.Y - size.Y * 0.18)
						art.Size, art.ZIndex, art.Parent = UDim2.fromOffset(iconSize, iconSize), 36, bg
						TweenService:Create(art, TweenInfo.new(0.42), { ImageTransparency = 1,
							Position = UDim2.fromOffset(position.X, position.Y - size.Y * 0.18 - 12) }):Play()
						flash = art
					end
					cardTimers[task.delay(0.44, function()
						cardTimers[coroutine.running()] = nil
						if flash and flash.Parent then flash:Destroy() end
						if burst.Parent then burst:Destroy() end
					end)] = true
					return
				end
				flash = label(bg, caption, 15, tint, true)
				local captionY = position.Y + (if style == "guard" then 12 elseif style == "hit" then -12 else 0)
				flash.AnchorPoint = Vector2.new(0.5, 0.5)
				flash.Position = UDim2.fromOffset(position.X, captionY)
				local captionLength = utf8.len(caption) or #caption
				flash.Size = if opts.cardOnly then UDim2.fromOffset(math.clamp(captionLength * 9 + 8, 28, if compactCards then 58 else 100),
					math.clamp(math.floor(size.Y * 0.33), 15, 23))
					else UDim2.fromOffset(math.max(62, size.X, captionLength * 10), math.max(22, math.min(32, size.Y)))
				flash.BackgroundColor3 = Color3.fromRGB(38, 28, 22)
				flash.BackgroundTransparency = 0.15
				flash.ZIndex = 36
				flash.TextStrokeTransparency = if opts.cardOnly then 0.28 else 0.7
				if opts.cardOnly then
					flash.BackgroundTransparency = 0.38
					flash.TextSize = if compactCards then 12 else 15
					flash.TextTruncate = Enum.TextTruncate.AtEnd
				end
				frameEdge(flash, tint, 5).Transparency = if opts.cardOnly then 0.54 else 0
				TweenService:Create(flash, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = UDim2.fromOffset(position.X, captionY - 17), BackgroundTransparency = 1, TextTransparency = 1,
				}):Play()
				cardTimers[task.delay(0.5, function()
					cardTimers[coroutine.running()] = nil
					if flash.Parent then flash:Destroy() end
					if burst.Parent then burst:Destroy() end
				end)] = true
			end)] = true
		end
		local function cardCenter(widget)
			if not widget or not widget.Parent or widget.AbsoluteSize.X < 1 then return nil end
			local center = widget.AbsolutePosition + widget.AbsoluteSize / 2
			local lane = widget.Parent
			if center.X < lane.AbsolutePosition.X or center.X > lane.AbsolutePosition.X + lane.AbsoluteSize.X then return nil end
			return center - bg.AbsolutePosition
		end
		-- Interaction cues use real objects that were in a deck, never guessed cards from score changes.
		function duelLayout.drawsSinceRender()
			local draws = { me = {}, foe = {} }
			if not opts.cardOnly or not duelLayout.drawSnapshot then return draws end
			for _, side in { "me", "foe" } do
				for _, card in m.hand[side] do
					if duelLayout.drawSnapshot[side][card] then table.insert(draws[side], card) end
				end
			end
			return draws
		end
		function duelLayout.moveCardVisual(ghost, start, goal, fromSize, goalSize, seconds, done)
			if not ghost or not g.Parent then if done then done() end; return end
			ghost.Name, ghost.Active, ghost.Interactable, ghost.Selectable = "MareBattleTransientCard", false, false, false
			ghost.AnchorPoint, ghost.Visible = Vector2.new(0.5, 0.5), true
			ghost.Size, ghost.Position = UDim2.fromOffset(fromSize.X, fromSize.Y), UDim2.fromOffset(start.X, start.Y)
			ghost.Rotation, ghost.ZIndex, ghost.Parent = 0, 31, bg
			for _, part in ghost:GetDescendants() do
				if part:IsA("GuiObject") then part.Active = false; part.ZIndex = math.max(part.ZIndex, 32) end
			end
			local spring = TweenService:Create(ghost, TweenInfo.new(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(goal.X, goal.Y), Size = UDim2.fromOffset(goalSize.X, goalSize.Y), Rotation = 0,
			})
			spring.Completed:Once(function()
				spring:Destroy()
				if ghost.Parent then ghost:Destroy() end
				if done and not finished and g.Parent then done() end
			end)
			ghost.Destroying:Once(function()
				if spring.PlaybackState == Enum.PlaybackState.Playing then spring:Cancel() end
			end)
			spring:Play()
		end
		function duelLayout.showDraws(draws)
			if reducedCardMotion or finished or not g.Parent then return end
			for _, side in { "me", "foe" } do
				local pile = g:FindFirstChild(if side == "me" then "AlliedDrawPile" else "RivalDrawPile")
				if not pile then continue end
				for i, card in draws[side] do
					local target = if side == "me" then duelLayout.handWidgets[card] else g:FindFirstChild("RivalHandBack" .. math.min(i, #m.hand.foe, 3))
					if not target or not target.Parent or not target.Visible then continue end
					local size = target.AbsoluteSize
					local center = target.AbsolutePosition + size / 2
					if side == "me" and (center.X < handFrame.AbsolutePosition.X
						or center.X > handFrame.AbsolutePosition.X + handFrame.AbsoluteSize.X) then continue end
					if side == "me" then target.Visible = false end
					local source = pile.AbsolutePosition + Vector2.new(duelLayout.pileW / 2, duelLayout.pileH / 2) - bg.AbsolutePosition
					local goal = center - bg.AbsolutePosition
					cardTimers[task.delay((i - 1) * 0.06, function()
						cardTimers[coroutine.running()] = nil
						if finished or not g.Parent or not target.Parent then return end
						local ghost = target:Clone()
						local from = Vector2.new(duelLayout.pileW, duelLayout.pileH)
						if ghost:IsA("GuiButton") then
							duelLayout.moveCardVisual(ghost, source, goal, from, size, 0.27, function()
								if target.Parent then target.Visible = true end
							end)
						else
							-- Only the public faction card back may travel for the opponent.
							local display = Instance.new("TextButton")
							display.Text, display.BackgroundTransparency = "", 1
							ghost.AnchorPoint, ghost.Position, ghost.Size, ghost.Rotation = Vector2.zero, UDim2.new(), UDim2.fromScale(1, 1), 0
							ghost.Parent = display
							duelLayout.moveCardVisual(display, source, goal, from, size, 0.24)
						end
					end)] = true
				end
			end
		end
		local function playBoardEffects(before, order, card, leader, side, cues)
			local damage, aid, other = {}, {}, {}
			local volley = {}
			local source = card and boardCards[card]
			local sourceCenter = cardCenter(source)
			if sourceCenter and not reducedCardMotion then
				effectAt(sourceCenter, source.AbsoluteSize, nil, brass, 0, "deploy")
				local scale = Instance.new("UIScale")
				scale.Scale = 0.9
				scale.Parent = source
				local unfold = TweenService:Create(scale, TweenInfo.new(0.20, Enum.EasingStyle.Back), { Scale = 1 })
				unfold:Play()
				cardTimers[task.delay(0.25, function()
					cardTimers[coroutine.running()] = nil
					if scale.Parent then scale:Destroy() end
				end)] = true
			end
			local placedEffect = 0
			local shown = {}
			for _, cue in cues or {} do
				if placedEffect >= (if compactCards then 5 else 8) then break end
				local anchor = cue.source or cue.target
				if not anchor then continue end
				local widget = boardCards[anchor]
				local at = cardCenter(widget)
				if not at then continue end
				local kind = cue.kind
				if kind == "quixote" then
					local able = cue.ally and boardCards[cue.ally]
					local linkedAt = cardCenter(able)
					if linkedAt then
						effectAt(linkedAt, able.AbsoluteSize, nil, Color3.fromRGB(226, 193, 252), 0.06, "chain")
						if not reducedCardMotion then effectTrace(linkedAt, at, Color3.fromRGB(195, 164, 228), 0.02) end
						placedEffect += 1
					end
				elseif not shown[anchor] then
					shown[anchor] = true
					local tint = if kind == "reaction" then Color3.fromRGB(233, 174, 125)
						elseif kind == "hold" or kind == "pass" then Color3.fromRGB(169, 221, 178)
						else Color3.fromRGB(159, 210, 237)
					effectAt(at, widget.AbsoluteSize, nil, tint, 0.04, if kind == "pass" then "hold" else kind)
					placedEffect += 1
				end
			end
			if card and card.special and not reducedCardMotion and side then
				local marker = if side == "me" then g:FindFirstChild("AlliedHandCount") else g:FindFirstChild("RivalHandCount")
				if marker then
					local at = marker.AbsolutePosition + marker.AbsoluteSize / 2 - bg.AbsolutePosition
					effectAt(at, Vector2.new(38, 38), nil, Color3.fromRGB(221, 181, 122), 0, "tactic")
				end
			end
			if leader and side and not reducedCardMotion then
				local widget = g:FindFirstChild(if side == "me" then "PlayerLeader" else "OpponentLeader", true)
				if widget then
					local at = widget.AbsolutePosition + widget.AbsoluteSize / 2 - bg.AbsolutePosition
					effectAt(at, widget.AbsoluteSize, nil, Color3.fromRGB(238, 203, 136), 0, "leader")
				end
			end
			if leader == "elizabeth" and m.armadaShots then
				for i, shot in m.armadaShots do
					local at = (i - 1) * 0.14
					volley[shot.target] = at + 0.07
					local ship, target = boardCards[shot.ship], boardCards[shot.target]
					local source, destination = cardCenter(ship), cardCenter(target)
					if source then
						effectAt(source, ship.AbsoluteSize, t("포격", "Fire"), Color3.fromRGB(255, 213, 136), at)
						if destination then effectTrace(source, destination, Color3.fromRGB(255, 188, 111), at) end
					end
				end
			end
			for _, unit in order do
				local old, now = before[unit], previousBoard[unit]
				local dst = if now then boardCards[unit] else nil
				local size = if dst then dst.AbsoluteSize else old.size
				local pos = if dst then dst.AbsolutePosition + size / 2 - bg.AbsolutePosition else old.pos
				if dst then
					local row = dst.Parent
					local absolute = dst.AbsolutePosition + size / 2
					if absolute.X < row.AbsolutePosition.X or absolute.X > row.AbsolutePosition.X + row.AbsoluteSize.X then continue end
				end
				local function add(list, name, tint, style)
					table.insert(list, { pos, size, name, tint, style })
				end
				if now then
					local delta = now.power - old.power
					local blocked = now.blocked - old.blocked
					if blocked > 0 then add(aid, nil, Color3.fromRGB(253, 212, 124), "guard") end
					if delta < 0 then
						local tag = if card and card.id == "sa_36" then t("말뚝 ", "Stakes ") elseif leader == "elizabeth" then t("포격 ", "Volley ") else ""
						local caption = tag .. "−" .. tostring(-delta)
						local stain = if card and card.id == "sa_36" then "stakes" else "hit"
						local tint = Color3.fromRGB(255, 143, 120)
						if volley[unit] then effectAt(pos, size, caption, tint, volley[unit], "hit") else add(damage, caption, tint, stain) end
					elseif delta > 0 then
						local tag = if old.penalty < 0 and now.penalty == 0 then t("회복 ", "Heal ") else ""
						add(aid, tag .. "+" .. tostring(delta), Color3.fromRGB(154, 233, 182), "heal")
					end
					if now.status and old.status ~= now.status and blocked == 0 then
						add(other, now.status, Color3.fromRGB(200, 166, 242))
					end
					if now.chain and not old.chain then
						add(other, nil, Color3.fromRGB(226, 186, 249), "chain")
					end
					if old.row ~= now.row or old.side ~= now.side then
						if pos and old.pos and old.visible then effectTrace(old.pos, pos, Color3.fromRGB(140, 211, 242), 0.1) end
						add(other, if unit.bachDangRound == m.round then t("유인", "Lured") else t("이동", "Moved"), Color3.fromRGB(142, 213, 244))
					end
				elseif old.visible then
					add(other, t("전장 이탈", "Left field"), Color3.fromRGB(214, 191, 153))
				end
			end
			local delay = 0
			for _, list in { aid, damage, other } do
				for _, entry in list do
					effectAt(entry[1], entry[2], entry[3], entry[4], delay, entry[5])
					delay = math.min(0.56, delay + (if leader == "elizabeth" then 0.13 else 0.07))
				end
			end
			if card and card.id == "eu_36" then
				local size = boardFrame.AbsoluteSize
				local pos = boardFrame.AbsolutePosition + size / 2 - bg.AbsolutePosition
				effectAt(pos, Vector2.new(100, 30), t("잔 다르크 · 소멸", "Joan of Arc · Vanished"), Color3.fromRGB(255, 216, 132), delay, "vanish")
			end
		end
		local cardLineTurn = 0
		local function afterAction(ok, msg, res, card, side)
			cardLineTurn += 1
			passArmedAt = -math.huge
			if ok and card and not card.special then lastPlayed[side] = card end
			if ok and card and onPlay then onPlay(side, card) end
			if not ok then
				info.Text = if english then "Action unavailable" else msg or ""
				Sfx.play("sfx_error", 0.5, 1)
				return
			end
			if card then
				cardSfx(card, side)
			elseif side == "foe" then
				Sfx.play("sfx_anchor_lower", 0.4, 1.1, "sfx_rope_pull")
			end
			info.Text = if english then (if msg == "멈췄다" then "Passed" else "Card played") else msg or ""
			local line = if card then BC.CardLines[card.leaderId or card.id] else nil
			if opts.cardOnly and not res and line then
				local actionText = info.Text
				local caption = "「" .. line[if english then 2 else 1] .. "」"
				local shownOnTurn = cardLineTurn
				info.Text = caption
				cardTimers[task.delay(1.8, function()
					cardTimers[coroutine.running()] = nil
					if finished or not g.Parent then return end
					if info.Parent and shownOnTurn == cardLineTurn and info.Text == caption then
						info.Text = actionText
					end
				end)] = true
			end
			local drawn = if opts.cardOnly then duelLayout.drawsSinceRender() else nil
			local cues = if opts.cardOnly then BC.takeVisualCues(m) else nil
			if res then
				if opts.cardOnly then
					local resultName = if res.winner == "me" then "ui_result_win" elseif res.winner == "foe" then "ui_result_loss" else "ui_result_draw"
					local resultArtId = AssetIds["CardArt/" .. resultName]
					roundResultTick += 1
					local currentResult = roundResultTick
					roundRevealUntil = os.clock() + 1.6
					local verdict = if res.winner == "me" then t("라운드 승리", "Round won") elseif res.winner == "foe" then t("라운드 패배", "Round lost") else t("라운드 무승부", "Round drawn")
					roundBanner.Text = string.format("%s  ·  %d : %d", verdict, res.me, res.foe)
					roundBanner.Visible = true
					roundResult.Image = if resultArtId then "rbxassetid://" .. tostring(resultArtId) else ""
					roundResult.Visible = resultArtId ~= nil
					roundResult.ImageTransparency = if reducedCardMotion then 0 else 1
					if not reducedCardMotion and roundResult.Visible then
						TweenService:Create(roundResult, TweenInfo.new(0.18, Enum.EasingStyle.Sine), { ImageTransparency = 0 }):Play()
					end
					cardTimers[task.delay(1.6, function()
						cardTimers[coroutine.running()] = nil
						if finished or not g.Parent then return end
						if currentResult ~= roundResultTick then return end
						roundResult.Visible, roundBanner.Visible = false, false
						roundRevealUntil = 0
						if not m.over then
							info.Text = t("다음 라운드 · 손패 보충", "Next round · cards drawn")
							render()
							if drawn then
								local rendered = previousBoard
								cardTimers[task.defer(function()
									cardTimers[coroutine.running()] = nil
									if not finished and g.Parent and rendered == previousBoard then duelLayout.showDraws(drawn) end
								end)] = true
							end
						end
					end)] = true
				end
				info.Text = if english then string.format("Round %d — You %d : Pirates %d %s", res.round, res.me, res.foe,
					if res.winner == "me" then "(Victory!)" elseif res.winner == "foe" then "(Defeat)" else "(Draw)")
					else string.format("%d판 결과 — 우리 %d : 해적 %d  %s", res.round, res.me, res.foe,
						if res.winner == "me" then "(우리가 이겼다!)" elseif res.winner == "foe" then "(해적이 이겼다)" else "(무승부)")
				cardTimers[task.delay(0.5, function()
					cardTimers[coroutine.running()] = nil
					if finished or not g.Parent then return end
					Sfx.play(if res.winner == "me" then "sfx_fanfare" else "sfx_naval_hull_hit", 0.6, 1, "sfx_hit")
					Sfx.play("sfx_metal_clash", 0.5, 1)
				end)] = true
			end
			local before, order = previousBoard, previousOrder
			for unit, widget in boardCards do
				local entry = before[unit]
				entry.size = widget.AbsoluteSize
				entry.pos = widget.AbsolutePosition + entry.size / 2 - bg.AbsolutePosition
				entry.visible = cardCenter(widget) ~= nil
			end
			local leader = if side and not previousLeaders[side] and m.leaderUsed[side] then m.leader[side] else nil
			render()
			if opts.cardOnly and not res then
				local rendered = previousBoard
				cardTimers[task.defer(function()
					cardTimers[coroutine.running()] = nil
					if not finished and g.Parent and rendered == previousBoard then playBoardEffects(before, order, card, leader, side, cues) end
					if drawn and not finished and g.Parent and rendered == previousBoard then duelLayout.showDraws(drawn) end
				end)] = true
			end
		end
		local passBtn, passIcon
		passBtn, passIcon = mkSide(t(if opts.cardOnly then "패스" else "멈추기", "Pass"), 0.765, Color3.fromRGB(97, 55, 42), if opts.cardOnly and AssetIds["CardArt/ui_icon_hourglass"] then "CardArt/ui_icon_hourglass" else "Menu/cc0_shield", function()
			if not duelLayout.opening and not playing and not auto and not finished and m.turn == "me" and not m.over then
				if os.clock() < roundRevealUntil then return end
				-- [패스 오조작 방지] 카드전은 2.5초 안에 한 번 더 눌러야 이번 라운드를 넘긴다.
				if opts.cardOnly and os.clock() - passArmedAt > 2.5 then
					passArmedAt = os.clock()
					local armedAt = passArmedAt
					passBtn.Caption.Text = t("패스 확인", "Confirm pass")
					cardTimers[task.delay(2.5, function()
						cardTimers[coroutine.running()] = nil
						if not finished and g.Parent and passArmedAt == armedAt then
							passArmedAt = -math.huge
							passBtn.Caption.Text = t("패스", "Pass")
						end
					end)] = true
					info.Text = t("한 번 더 누르면 이번 라운드를 패스합니다 · 패스하면 이 라운드에 카드를 더 낼 수 없습니다",
						"Tap again to pass this round · you cannot play more cards this round")
					sayAdvice(t("한 번 더 누르면 이번 라운드를 패스합니다", "Tap again to pass this round"), 2.5, true)
					return
				end
				passArmedAt = 0
				Sfx.play("sfx_anchor_lower", 0.55, 1.1, "sfx_rope_pull")
				local ok, msg, result, card, side = mine(BC.pass(m, "me"))
				if opts.cardOnly and ok and not reducedCardMotion and g.Parent then
					local halo = Instance.new("Frame")
					halo.Name, halo.BackgroundTransparency, halo.ZIndex = "PassConfirmedRim", 1, 6
					halo.AnchorPoint, halo.Position, halo.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9)
					halo.Parent = passBtn
					local rim = frameEdge(halo, Color3.fromRGB(146, 225, 189), 99)
					rim.Thickness = 2
					TweenService:Create(halo, TweenInfo.new(0.28), { Size = UDim2.fromScale(1.10, 1.10) }):Play()
					TweenService:Create(rim, TweenInfo.new(0.28), { Transparency = 1 }):Play()
					cardTimers[task.delay(0.3, function()
						cardTimers[coroutine.running()] = nil
						if halo.Parent then halo:Destroy() end
					end)] = true
				end
				afterAction(ok, msg, result, card, side)
			elseif opts.cardOnly then
				info.Text = if m.turn ~= "me" then t("상대 차례에는 패스할 수 없습니다", "You cannot pass on the opponent's turn")
					elseif auto then t("자동 진행 중입니다", "Auto play is on") else t("지금은 패스할 수 없습니다", "You cannot pass now")
			end
		end)
		if opts.cardOnly then
			passBtn.Name = "CardBattlePass"
			passBtn.AnchorPoint = Vector2.new(0.5, 0.5)
			passBtn.Position = UDim2.new(1, -duelLayout.railX, 0, duelLayout.passY)
			passBtn.Size = UDim2.fromOffset(duelLayout.passSize, duelLayout.passSize)
			passBtn.BackgroundColor3 = Color3.fromRGB(39, 33, 26)
			passBtn:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
			local fill = passBtn:FindFirstChild("CardBattleButtonArtwork")
			if fill then fill.Visible = false end
			passIcon.Visible = false
			passBtn.Caption.Position, passBtn.Caption.Size = UDim2.fromScale(0.12, 0.22), UDim2.fromScale(0.76, 0.56)
			passBtn.Caption.TextXAlignment = Enum.TextXAlignment.Center
			passBtn.Caption.TextWrapped = true
			passBtn.Caption.Font = Enum.Font.GothamBold
			passBtn.Caption:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize = math.clamp(math.floor(duelLayout.passSize * 0.24), 13, 24)
			passBtn.AutoButtonColor = false
			local rim = passBtn:FindFirstChildOfClass("UIStroke")
			local roundAsset = AssetIds["CardArt/ui_mare_pass_round"]
			if rim then
				rim.Color, rim.Thickness = Color3.fromRGB(102, 211, 184), if compactCards then 2 else 3
				rim.Transparency = if roundAsset then 1 else 0.08
			end
			if roundAsset then
				local art = Instance.new("ImageLabel")
				art.Name = "ApprovedRoundPassArtwork"
				art.Image = "rbxassetid://" .. tostring(roundAsset)
				art.Size, art.BackgroundTransparency, art.ZIndex = UDim2.fromScale(1, 1), 1, 4
				art.ScaleType, art.Active, art.Parent = Enum.ScaleType.Fit, false, passBtn
			end
		end
		local leaderBtn, leaderIcon = mkSide(t(if opts.cardOnly then "지도자 카드" else "지도자 능력", if opts.cardOnly then "Leader Card" else "Leader Ability"), 0.83, Color3.fromRGB(89, 67, 46), "Menu/cc0_helmet", function()
			if opts.cardOnly then
				if not finished and showLeaderCard then showLeaderCard("me") end
			elseif not playing and not auto and not finished and m.turn == "me" and not m.over then
				-- 카드 대전이 아닌 접현전은 기존 단일 터치 능력 사용 방식을 보존한다.
				Sfx.play("sfx_card_spell", 0.7, 1, "sfx_horn")
				afterAction(mine(BC.useLeader(m, "me")))
			end
		end)
		local leaderPortrait, foePortrait
		local leaderFrameId = AssetIds["CardArt/ui_ops_leader_frame"] or AssetIds["CardArt/ui_frame_hero"]
		if opts.cardOnly then
			local foeBtn, foeIcon = mkSide(t("상대 지도자", "Opponent Leader"), 0.83, Color3.fromRGB(89, 67, 46), "Menu/cc0_helmet", function()
				if not finished and showLeaderCard then showLeaderCard("foe") end
			end)
			for _, entry in { { "me", leaderBtn, leaderIcon, mePlate.plate }, { "foe", foeBtn, foeIcon, foePlate.plate } } do
				local side, control, icon, scorePlate = table.unpack(entry)
				control.Name = if side == "me" then "PlayerLeader" else "OpponentLeader"
				control.AnchorPoint = Vector2.new(0.5, 0)
				control.Position = UDim2.fromScale(0.5, 0.04)
				control.Size = UDim2.fromScale(0.96, 0.75)
				control.Parent = scorePlate
				control.BackgroundTransparency = 1
				control.Caption.Visible = false
				control:FindFirstChildOfClass("UIStroke").Transparency = 1
				local fill = control:FindFirstChild("CardBattleButtonArtwork")
				if fill then fill.Visible = false end
				icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
				icon.Size = UDim2.fromScale(0.94, 1)
				local ratio = Instance.new("UIAspectRatioConstraint")
				ratio.AspectRatio, ratio.AspectType = portraitCardRatio, Enum.AspectType.FitWithinMaxSize
				ratio.Parent = icon
				local leaderId = m.leader[side]
				local portraitId = AssetIds[NavalBattle.leaderArtworkKey(leaderId)]
				if portraitId then
					icon.Image = "rbxassetid://" .. tostring(portraitId)
					icon.ScaleType = Enum.ScaleType.Crop
				end
				local edge = frameEdge(icon, if side == "me" then Color3.fromRGB(148, 211, 194) else Color3.fromRGB(218, 150, 116), 4)
				edge.Thickness = if compactCards then 1.25 else 2.2
				if leaderFrameId then
					local frame = Instance.new("ImageLabel")
					frame.Name = "OriginalLeaderFrame"
					frame.BackgroundTransparency, frame.ZIndex = 1, icon.ZIndex + 1
					frame.Size, frame.ScaleType, frame.Image = UDim2.fromScale(1, 1), Enum.ScaleType.Stretch, "rbxassetid://" .. tostring(leaderFrameId)
					frame.Parent = icon
					edge.Transparency = 0.30
				end
				if side == "me" then leaderPortrait = icon else foePortrait = icon end
			end
		end
		local mullBtn
		mullBtn = mkSide(t("손패 교체", "Swap Card"), 0.70, Color3.fromRGB(70, 58, 38), "Menu/cc0_glove", function()
			if duelLayout.opening or playing or auto or finished or m.turn ~= "me" or m.over then return end
			if os.clock() < roundRevealUntil then return end
			local idx = selected and selected.Parent and selected:GetAttribute("HandIdx")
			if not idx then
				info.Text = t("바꿀 카드를 먼저 눌러 고르세요", "Tap a card to swap first")
				if opts.cardOnly then sayAdvice(info.Text, 2, true) end
				return
			end
			local ok, msg, _res, act = BC.mulligan(m, "me", idx)
			duelLayout.resetVisual()
			selected = nil
			if ok and act then table.insert(actions, act) end
			if not ok then
				info.Text = if english then "Cannot swap now" else msg or ""
				if opts.cardOnly then render() end
				return
			end
			info.Text = if english then "Swapped one card" else msg or ""
			Sfx.play("sfx_card_deal", 0.6, 1, "sfx_book_turn")
			render()
		end)
		if opts.cardOnly then
			mullBtn.Name = "CardBattleMulligan"
			mullBtn.AnchorPoint = Vector2.new(0, 1)
			mullBtn.Position = UDim2.new(0, 4, 1, -5)
			mullBtn.Size = UDim2.fromOffset(duelLayout.left - 9, 44)
			mullBtn.Caption.TextWrapped = true
		end
		local autoBtn = mkSide(t("자동 진행", "Auto Play"), 0.895, Color3.fromRGB(46, 72, 69), if opts.cardOnly and AssetIds["CardArt/ui_icon_victory"] then "CardArt/ui_icon_victory" else "Menu/cc0_yes", function()
			Sfx.play("sfx_ui_confirm", 0.5, 1, "sfx_click")
			auto = true
		end)

		-- 승인되어 연결된 그림과 아직 연결할 수 없는 그림을 구분한다. 다른 카드의 원화는 대신 쓰지 않는다.
		local cardArtworkBindings = setmetatable({}, { __mode = "k" })
		function duelLayout.bindArtwork(image, key, unavailable)
			local id = key and AssetIds[key]
			local uri = if id then "rbxassetid://" .. tostring(id) else ""
			local old = cardArtworkBindings[image]
			if old and old.connection then old.connection:Disconnect() end
			image.Image = uri
			if not opts.cardOnly then return end
			local binding = {}
			cardArtworkBindings[image] = binding
			image:SetAttribute("CardArtworkKey", if id then key else nil)
			local function showStatus(state)
				image:SetAttribute("CardArtworkState", state)
				local notice = image:FindFirstChild("CardArtworkNotice")
				if state ~= "held" and state ~= "missing" and state ~= "load_unconfirmed" then
					if notice then notice.Visible = false end
					return
				end
				if not notice then
					notice = label(image, "", 12, CardTheme.cream, true)
					notice.Name = "CardArtworkNotice"
					notice.Position, notice.Size = UDim2.fromScale(0.09, 0.36), UDim2.fromScale(0.82, 0.34)
					notice.ZIndex, notice.TextScaled, notice.TextWrapped = image.ZIndex, true, true
					notice.TextStrokeTransparency = 0.65
					Instance.new("UITextSizeConstraint", notice).MaxTextSize = 13
				end
				notice.Text = if state == "held" then t("원화 보류", "Artwork on hold")
					elseif state == "load_unconfirmed" then t("원화 불러오기 지연", "Artwork load delayed")
					else t("원화 미등록", "Artwork unavailable")
				notice.Visible = true
			end
			if not id then showStatus(unavailable or "missing"); return end
			if image.IsLoaded then showStatus("loaded"); return end
			showStatus("loading")
			binding.connection = image:GetPropertyChangedSignal("IsLoaded"):Connect(function()
				if cardArtworkBindings[image] ~= binding or image.Image ~= uri or not image.IsLoaded then return end
				binding.connection:Disconnect()
				binding.connection = nil
				showStatus("loaded")
			end)
			task.delay(5, function()
				if not image.Parent or cardArtworkBindings[image] ~= binding or image.Image ~= uri then return end
				showStatus(if image.IsLoaded then "loaded" else "load_unconfirmed")
			end)
		end

		-- 불투명한 중립 공용 틀(256×256)은 장식 모서리 및 가장자리만 이용한다.
		local function cardRegionBorder(parent, name, frameId, opaque, z)
			if not frameId then return end
			local function strip(x, y, w, h, ox, oy, ow, oh)
				local art = Instance.new("ImageLabel")
				art.Name, art.BackgroundTransparency = name, 1
				art.Image = "rbxassetid://" .. tostring(frameId)
				art.Position, art.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
				if ox then art.ImageRectOffset, art.ImageRectSize = Vector2.new(ox, oy), Vector2.new(ow, oh) end
				art.ScaleType, art.ZIndex, art.Active = Enum.ScaleType.Stretch, z, false
				art.Parent = parent
			end
			if not opaque then strip(0, 0, 1, 1); return end
			local x, y = 0.14, 0.10
			strip(0, 0, x, y, 0, 0, 38, 38)
			strip(1 - x, 0, x, y, 218, 0, 38, 38)
			strip(0, 1 - y, x, y, 0, 218, 38, 38)
			strip(1 - x, 1 - y, x, y, 218, 218, 38, 38)
			strip(x, 0, 1 - x * 2, 0.033, 38, 0, 180, 12)
			strip(x, 0.967, 1 - x * 2, 0.033, 38, 244, 180, 12)
			strip(0, y, 0.044, 1 - y * 2, 0, 38, 12, 180)
			strip(0.956, y, 0.044, 1 - y * 2, 244, 38, 12, 180)
		end

		-- 기존 유럽 원화 프레임의 빈 점수 홈에 실제 계산 숫자를 그린다.
		local function framePower(label, integrated)
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(if integrated then 0.106 else 0.15, if integrated then 0.058 else 0.105)
			label.Size = UDim2.fromScale(if integrated then 0.19 else 0.22, if integrated then 0.103 else 0.135)
			if integrated then
				label.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
				label.BackgroundTransparency, label.TextStrokeTransparency = 1, 0.25
				local rim = label:FindFirstChildOfClass("UIStroke")
				if rim then rim.Transparency = 1 end
			end
		end

		-- 전투판에 내려놓은 카드는 손패와 같은 판화·금박·점수 인장을 쓴다.
		local animateCardArt
		local function chip(parent, c, w, power, moving)
			local f = Instance.new("TextButton")
			f.Text = ""
			f.AutoButtonColor = false
			f.Size = UDim2.new(0, if opts.cardOnly then boardCardWidth else w, 1, 0)
			f.BackgroundColor3 = if c.hero then Color3.fromRGB(121, 76, 41) else Color3.fromRGB(61, 45, 31)
			f.BorderSizePixel = 0
			if opts.cardOnly then
				-- 줄 높이에 맞춰 커지는 세로 카드(퀜트 느낌)
				local chipRatio = Instance.new("UIAspectRatioConstraint")
				chipRatio.AspectRatio = portraitCardRatio
				chipRatio.AspectType = Enum.AspectType.FitWithinMaxSize
				chipRatio.Parent = f
			end
			f.Parent = parent
			-- [전투판 카드] 이미 펼친 소형 카드도 5개 지역의 덱 색상을 유지한다.
			local regionId = if type(c.id) == "string" then BC.cardRegionPrefix(c.id) else nil
			local regionDeck = if regionId then CARD_DECK[regionId] else nil
			frameEdge(f, if c.hero then Color3.fromRGB(246, 209, 120) elseif regionDeck then regionDeck.color else brass, 4)
			local plate = Instance.new("Frame")
			plate.Size = UDim2.fromScale(1, if opts.cardOnly then 1 else 0.8)
			plate.BackgroundColor3 = Color3.fromRGB(90, 68, 46)
			plate.ClipsDescendants = true
			plate.BorderSizePixel = 0
			plate.Parent = f
			local painting = Instance.new("ImageLabel")
			painting.Name = "EncyclopediaPlate"
			painting.AnchorPoint = Vector2.new(0.5, 0.5)
			painting.Position = UDim2.fromScale(0.5, 0.5)
			painting.Size = if opts.cardOnly then UDim2.fromScale(0.99, 0.99) else UDim2.fromScale(0.92, 0.92)
			painting.BackgroundTransparency = 1
			painting.ScaleType = Enum.ScaleType.Fit
			painting.ImageColor3 = if type(c.id) == "string" and AssetIds["CardArt/" .. c.id] then Color3.new(1, 1, 1) else Color3.fromRGB(236, 211, 165)
			local artKey, unavailable = (if opts.cardOnly then cardArtworkKey else encounterArtworkKey)(c)
			duelLayout.bindArtwork(painting, artKey, unavailable)
			painting.Parent = plate
			local frameArtId = regionId and REGION_FRAME[regionId] and AssetIds[REGION_FRAME[regionId]]
			local powerFrameId = if opts.cardOnly and regionId == "eu" and not c.special and type(power or c.power) == "number"
				then AssetIds["CardArt/ui_frame_power_europe"] else nil
			if opts.cardOnly then cardRegionBorder(f, "PlayedCardRegionFrame", powerFrameId or frameArtId, regionId == "lo", 4) end
			if moving and CARD_ART_MOTION and not reducedCardMotion then table.insert(cardMotions, animateCardArt(plate, painting, c)) end
			-- 카드전은 삽화 중심이 판 위에서 그대로 읽혀야 한다. 기존 접현 명암만 남긴다.
			if not opts.cardOnly then
				local blackWash = Instance.new("UIGradient")
				blackWash.Rotation = 90
				blackWash.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.48, 1),
					NumberSequenceKeypoint.new(1, 0.3),
				})
				blackWash.Parent = painting
			end
			local tag = label(f, cardName(c), 11, Color3.fromRGB(255, 237, 188), true)
			tag.Position = UDim2.fromScale(0.03, 0.04)
			tag.Size = UDim2.fromScale(0.94, 0.38)
			tag.TextScaled = true
			-- [배치 카드 식별] 작은 카드도 5대륙과 선박·유물·동물·원더를 원화 위에서 구분한다.
			local category = if c.category then (if english then englishCategories[c.category] or c.category else c.category)
				elseif c.special then t("전술", "Tactic") elseif c.hero and not opts.cardOnly then t("영웅", "Hero") else rowName(c.row)
			local origin = if regionDeck then (if english then string.upper(regionId) else regionDeck.ko) .. " · " else ""
			local identity = label(f, origin .. category, 9, Color3.fromRGB(255, 245, 218), true)
			identity.Name = "PlayedCardIdentity"
			identity.Position = UDim2.fromScale(0.025, 0.48)
			identity.Size = UDim2.fromScale(0.95, 0.16)
			identity.BackgroundColor3 = if regionDeck then regionDeck.color else Color3.fromRGB(75, 56, 40)
			identity.BackgroundTransparency = 0.13
			identity.TextScaled = true
			identity.TextStrokeTransparency = 1
			identity.ZIndex = 8
			local stamp = label(f, tostring(power or c.power or ""), 15, ink, true)
			stamp.AnchorPoint = Vector2.new(0.5, 1)
			stamp.Position = UDim2.fromScale(0.5, 0.97)
			stamp.Size = UDim2.fromScale(0.62, 0.29)
			stamp.TextScaled = true
			stamp.TextStrokeTransparency = 1
			stamp.BackgroundColor3 = paper
			stamp.BackgroundTransparency = 0
			frameEdge(stamp, brass, 4)
			if opts.cardOnly then
				local sizeLimit = Instance.new("UITextSizeConstraint")
				sizeLimit.MaxTextSize = boardPowerTextSize
				sizeLimit.Parent = stamp
			end
			if opts.cardOnly then
				-- 배치 카드는 원화와 모서리 전투력 인장만 유지한다.
				plate.Size = UDim2.fromScale(1, 1)
				tag.Visible = false
				identity.Visible = false
				stamp.Visible = not c.special and type(power or c.power) == "number"
				stamp.AnchorPoint = Vector2.zero
				stamp.Position = UDim2.fromScale(0.038, 0.039)
				stamp.Size = UDim2.fromScale(0.37, 0.25)
				stamp.BackgroundColor3 = if c.hero then Color3.fromRGB(246, 209, 120) else paper
				stamp.ZIndex = 9
			end
			if opts.cardOnly then
				stamp.Font = Enum.Font.GothamBlack
				stamp.TextColor3 = CardTheme.cream
				stamp.BackgroundColor3 = Color3.fromRGB(19, 29, 31)
				stamp:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 3)
				framePower(stamp, powerFrameId ~= nil)
			end
			return f
		end
		-- 선택 전에도 모든 손패 카드에서 움직이는 백과사전 삽화가 동작한다.
		-- 기존 실물 모델만 복제하며 손패 변경/종료 시 재생을 완전히 해제한다.
		animateCardArt = function(art, image, card)
			local spec = CARD_STAGE[card.id] or card.stage or {}
			local assets = ReplicatedStorage:FindFirstChild("MareAssets")
			local function template(key)
				local folder = key and assets and assets:FindFirstChild(key[1])
				local source = folder and folder:FindFirstChild(key[2])
				return if source and source:IsA("Model") and source:FindFirstChildWhichIsA("BasePart", true) then source else nil
			end
			local actorSource, propSource = template(spec.actor), template(spec.prop)
			local view, actor, prop, actorPivot, propPivot, shoulder, camera
			local sceneFailed = false
			-- 모바일 최적화: 손패 전체는 2D 판화로 표시하고, 선택·확대된 카드만 실제 모델을 렌더한다.
			local function releaseScene()
				if view then view:Destroy() end
				view, actor, prop, actorPivot, propPivot, shoulder, camera = nil, nil, nil, nil, nil, nil, nil
			end
			local function ensureScene()
				if view or sceneFailed or (not actorSource and not propSource) then return end
				view = Instance.new("ViewportFrame")
				view.Name = "AnimatedEncyclopedia"
				view.Size = UDim2.fromScale(1, 1)
				view.BackgroundTransparency = 1
				view.Ambient = Color3.fromRGB(131, 108, 85)
				view.LightColor = Color3.fromRGB(250, 222, 171)
				view.LightDirection = Vector3.new(-0.7, -1, -0.3).Unit
				view.ZIndex = image.ZIndex + 1
				view.Parent = art
				local world = Instance.new("WorldModel")
				world.Parent = view
				camera = Instance.new("Camera")
				camera.FieldOfView = 38
				camera.CFrame = CFrame.lookAt(Vector3.new(6, 4.3, 11.5), Vector3.new(0, 2.3, 0))
				camera.Parent = view
				view.CurrentCamera = camera
				local function mount(source, extent, x, y, z, person)
					local model = source:Clone()
					model.Parent = world
					for _, part in model:GetDescendants() do
						if part:IsA("BasePart") then
							part.Anchored = true
							part.CanCollide = false
							part.CanTouch = false
							part.CanQuery = false
						end
					end
					local ok = pcall(function()
						local _, dim = model:GetBoundingBox()
						local maxdim = if person then dim.Y else math.max(dim.X, dim.Y, dim.Z)
						model:ScaleTo(model:GetScale() * extent / math.max(maxdim, 0.05))
						local box = model:GetBoundingBox()
						model:PivotTo(CFrame.new(x, y, z) * CFrame.new(-box.Position) * model:GetPivot())
					end)
					if not ok then model:Destroy(); return nil, nil end
					return model, model:GetPivot()
				end
				if actorSource then
					actor, actorPivot = mount(actorSource, 4.6, if propSource then -1.2 else 0, 2.4, 0, true)
					if actor then shoulder = actor:FindFirstChild("RightShoulder", true) end
				end
				if propSource then
					local ship = (spec.prop and spec.prop[1] == "Naval" and (string.sub(spec.prop[2], 1, 5) == "ship-" or string.sub(spec.prop[2], 1, 5) == "boat-")) or spec.motion == "fog" or spec.motion == "storm" or card.id == "hero_captain" or card.id == "scorch"
					prop, propPivot = mount(propSource, if ship then 5.5 elseif card.row == "cannon" then 3.2 else 2.3,
						if actorSource then 1.95 else 0, if ship then 1.75 else 1.95, if ship then -1.5 else 0.6, false)
				end
				if not actor and not prop then
					sceneFailed = true
					releaseScene()
				end
			end

			-- 판화와 움직이는 오브젝트를 한 카드 내부에 한정한다.
			local wash = Instance.new("Frame")
			wash.Size = UDim2.fromScale(1, 1)
			wash.BackgroundColor3 = if spec.motion == "fire" then Color3.fromRGB(165, 82, 39)
				elseif spec.motion == "storm" then Color3.fromRGB(65, 82, 95)
				else Color3.fromRGB(147, 116, 72)
			wash.BackgroundTransparency = 0.84
			wash.BorderSizePixel = 0
			wash.ZIndex = image.ZIndex + 2
			wash.Parent = art
			local vignette = Instance.new("UIGradient")
			vignette.Rotation = 90
			vignette.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(0.35, 1),
				NumberSequenceKeypoint.new(0.73, 1), NumberSequenceKeypoint.new(1, 0.22),
			})
			vignette.Parent = wash
			local mist = Instance.new("Frame")
			mist.Name = "MovingSeaSpray"
			mist.Position = UDim2.fromScale(-0.25, 0.72)
			mist.Size = UDim2.fromScale(1.5, 0.28)
			mist.BackgroundColor3 = if spec.motion == "fire" then Color3.fromRGB(244, 183, 114)
				else Color3.fromRGB(209, 215, 197)
			mist.BackgroundTransparency = 0.75
			mist.BorderSizePixel = 0
			mist.ZIndex = image.ZIndex + 3
			mist.Parent = art
			local fade = Instance.new("UIGradient")
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.65),
				NumberSequenceKeypoint.new(0.8, 0.33), NumberSequenceKeypoint.new(1, 1),
			})
			fade.Parent = mist
			local shine = Instance.new("Frame")
			shine.Size = UDim2.fromScale(0.19, 1.4)
			shine.Position = UDim2.fromScale(-0.5, -0.2)
			shine.BackgroundColor3 = Color3.fromRGB(255, 229, 160)
			shine.BackgroundTransparency = 0.88
			shine.BorderSizePixel = 0
			shine.Rotation = 23
			shine.ZIndex = image.ZIndex + 4
			shine.Parent = art
			local beam = Instance.new("UIGradient")
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			})
			beam.Parent = shine
			local active, elapsed, sampled = true, 0, 0
			local destroying
			-- 같은 회화풍의 고서 캡션이 그림 위에 겹치되 카드 이름·전투력은 가리지 않는다.
			local inscription = Instance.new("TextLabel")
			inscription.Name = "EngravingCaption"
			inscription.Position = UDim2.fromScale(0.04, 0.03)
			inscription.Size = UDim2.fromScale(0.92, 0.19)
			inscription.BackgroundColor3 = Color3.fromRGB(39, 32, 28)
			inscription.BackgroundTransparency = 0.49
			inscription.BorderSizePixel = 0
			inscription.Text = if english then cardName(card) else spec.scene or card.name
			inscription.TextColor3 = Color3.fromRGB(249, 223, 178)
			inscription.TextSize = 11
			inscription.TextScaled = true
			inscription.Font = Enum.Font.Antique
			inscription.TextStrokeTransparency = 1
			inscription.ZIndex = image.ZIndex + 5
			inscription.Parent = art
			local combatFlash = Instance.new("Frame")
			combatFlash.Name = "WeatherAndMuzzleFlash"
			combatFlash.Position = UDim2.fromScale(0, 0)
			combatFlash.Size = UDim2.fromScale(1, 1)
			combatFlash.BackgroundColor3 = if spec.motion == "fire" then Color3.fromRGB(255, 171, 69)
				elseif spec.motion == "heal" or spec.motion == "clear" then Color3.fromRGB(225, 235, 193)
				elseif spec.motion == "storm" then Color3.fromRGB(185, 207, 247)
				else Color3.fromRGB(237, 204, 136)
			combatFlash.BackgroundTransparency = 1
			combatFlash.BorderSizePixel = 0
			combatFlash.ZIndex = image.ZIndex + 4
			combatFlash.Parent = art
			local function stop()
				if not active then return end
				active = false
				if destroying then destroying:Disconnect() end
				releaseScene()
				wash:Destroy()
				mist:Destroy()
				shine:Destroy()
				inscription:Destroy()
				combatFlash:Destroy()
			end
			local function step(dt)
				if not active then return end
				elapsed += math.min(dt, 0.1)
				local focused = art.Parent and art.Parent:GetAttribute("ArtFocused") == true
				if focused then ensureScene() elseif view then releaseScene() end
				-- [모션] 확대 도판은 실제 렌더 프레임마다, 나머지 카드는 최대 18fps로 갱신한다.
				-- 실제 갱신율은 기기 성능과 Roblox 렌더링에 따른다.
				-- 손패 10장이 모두 같이 움직이면 속성 쓰기가 많아 모바일이 느려진다. 확대하지 않은 카드는 18fps면 충분하다.
				if not focused and elapsed - sampled < 1 / 18 - 0.002 then return end
				sampled = elapsed
				local motion = spec.motion or "wind"
				local wave = math.sin(elapsed * (if motion == "storm" then 3.5 elseif motion == "gallop" then 5.5 else 2.1))
				local wind = math.sin(elapsed * 1.17)
				local beat = (elapsed % (if motion == "storm" then 3.8 else 2.9)) / (if motion == "storm" then 3.8 else 2.9)
				local impact = math.exp(-((beat - 0.48) * 15) ^ 2)
				local prepare = math.exp(-((beat - 0.31) * 6) ^ 2)
				local attack = motion == "slash" or motion == "thrust" or motion == "board"
				local gunshot = motion == "fire" or motion == "aim"
				local leap = motion == "pounce" or motion == "gallop"
				local recoil = if gunshot then 0.46 * impact else 0
				local lunge = if attack then 0.8 * impact elseif motion == "pounce" then 0.9 * impact else 0
				-- 배경은 가볍게 패럴랙스, 캐릭터·무기·함선은 독립된 장면 안에서 실제 동작한다.
				local pan = (if motion == "retreat" then 0.07 else 0.018) * wind
				-- [기존 승인 원화] 카드 틀을 넘는 자동 확대만 제한한다. 파도·안개·광원 모션은 유지한다.
				-- [원화 전체 표시] 카드 애니메이션의 이동을 여백 안에 제한한다. 파도·광원·실물 모션은 유지.
				image.Position = UDim2.fromScale(
					math.clamp(0.5 + (if opts.cardOnly then 0.012 * wind else pan - 0.045 * lunge + 0.02 * recoil), 0.486, 0.514),
					math.clamp(0.5 + (if opts.cardOnly then 0.012 * wave else (if motion == "storm" then 0.039 else 0.019) * wave - 0.015 * impact), 0.486, 0.514))
				image.Rotation = if motion == "storm" then 1.2 * wave elseif motion == "gallop" then 0.8 * wave else 0
				local artZoom = 0.91 + (if focused then 0.005 else 0) + 0.01 * impact
				image.Size = UDim2.fromScale(artZoom, artZoom)
				mist.Position = UDim2.fromScale(-0.25 + math.sin(elapsed * 0.55) * 0.11, 0.72 + wave * 0.038)
				mist.BackgroundTransparency = if motion == "storm" or motion == "fog" then 0.44 + 0.15 * wave
					elseif motion == "fire" then 0.65 - 0.2 * impact
					elseif leap then 0.64 + 0.2 * wave
					elseif motion == "clear" or motion == "wind" then 0.83 + 0.05 * wave
					else 0.75 + 0.05 * wave
				combatFlash.BackgroundTransparency = if gunshot then 1 - 0.65 * impact
					elseif motion == "storm" then if math.sin(elapsed * 0.54) > 0.978 then 0.36 else 1
					elseif attack or motion == "pounce" then 1 - 0.24 * impact
					elseif motion == "heal" or motion == "clear" then 0.94 + 0.05 * wind
					else 1
				shine.Position = UDim2.fromScale((elapsed % 5.5) / 5.5 * 1.8 - 0.5, -0.2)
				shine.BackgroundTransparency = if focused or card.hero then 0.74 else 0.94
				if actor and actorPivot then
					local jump = if motion == "pounce" then 0.95 * impact
						elseif motion == "gallop" then 0.24 * math.abs(wave)
						elseif motion == "heal" then -0.22 * prepare else 0.06 * wave
					local advance = if motion == "retreat" then 0.7 * wind elseif leap then 0.55 * impact else lunge
					local turn = if motion == "scout" then -0.3 * wind
						elseif motion == "guard" then 0.2 * prepare
						elseif attack then -0.55 * impact
						elseif gunshot then 0.12 * impact else 0.05 * wave
					actor:PivotTo(actorPivot * CFrame.new(0, jump, -advance + recoil)
						* CFrame.Angles(if gunshot then 0.16 * impact else 0,
							turn, if motion == "slash" then -0.13 * impact else 0.022 * wave))
					if shoulder and (shoulder:IsA("Motor6D") or shoulder:IsA("AnimationConstraint")) then
						shoulder.Transform = CFrame.Angles(
							if attack then -1.08 * impact + 0.28 * prepare
							elseif motion == "command" then -0.75 * prepare
							elseif gunshot then -0.22 + 0.32 * impact
							elseif motion == "heal" then -0.34 * prepare
							else -0.08 * wave, 0, if motion == "slash" then 0.38 * impact else 0)
					end
				end
				if prop and propPivot then
					local ship = (spec.prop and spec.prop[1] == "Naval" and (string.sub(spec.prop[2], 1, 5) == "ship-" or string.sub(spec.prop[2], 1, 5) == "boat-")) or motion == "storm" or motion == "fog" or motion == "wind" or motion == "retreat" or motion == "clear" or motion == "board"
					local roll = if ship then (if motion == "storm" then 0.3 else 0.13) * wave
						elseif motion == "slash" then -1.05 * impact + 0.36 * prepare
						elseif motion == "thrust" then -0.48 * impact
						elseif motion == "guard" then -0.28 * prepare
						elseif gunshot then 0.16 * impact else 0.08 * wave
					local slide = if motion == "fire" then -0.54 * impact elseif motion == "retreat" then -0.6 * wind elseif attack then -0.3 * impact else 0
					prop:PivotTo(propPivot * CFrame.new(slide, 0.07 * wave, if motion == "thrust" then -0.8 * impact else 0)
						* CFrame.Angles(0, 0.09 * wind, roll))
				end
				if view and camera then
					local shake = if gunshot then 0.15 * impact elseif motion == "storm" then 0.08 * wave else 0
					camera.CFrame = CFrame.lookAt(Vector3.new(6 + shake, 4.3 + 0.08 * wave, 11.5 - 0.18 * impact), Vector3.new(0, 2.3 + 0.07 * wave, 0))
					view.LightColor = if gunshot and impact > 0.5 then Color3.fromRGB(255, 175, 98) else Color3.fromRGB(250, 222, 171)
				end
			end
			destroying = art.Destroying:Connect(stop)
			return { step = step, stop = stop }
		end


		-- 규칙·원화를 읽을 수 있는 확대 도판: 두 번 누르기 조작은 그대로 보존한다.
		local focusFrame = Instance.new("Frame")
		focusFrame.Name = "NavalCardCodexPreview"
		focusFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		focusFrame.Position = UDim2.fromScale(0.5, 0.5)
		focusFrame.Size = UDim2.fromScale(0.9, 0.82)
		local focusBounds = Instance.new("UISizeConstraint")
		focusBounds.MaxSize = Vector2.new(if opts.cardOnly then 870 else 430, 620)
		focusBounds.MinSize = Vector2.new(145, 210)
		focusBounds.Parent = focusFrame
		local focusRatio = Instance.new("UIAspectRatioConstraint")
		focusRatio.AspectRatio = if opts.cardOnly then 1.52 else 0.69
		focusRatio.DominantAxis = Enum.DominantAxis.Height
		focusRatio.Parent = focusFrame
		focusFrame.BackgroundColor3 = if opts.cardOnly then Color3.fromRGB(14, 28, 36) else Color3.fromRGB(50, 35, 25)
		focusFrame.BackgroundTransparency = 0.02
		focusFrame.BorderSizePixel = 0
		focusFrame.ClipsDescendants = true
		focusFrame.Visible = false
		focusFrame.ZIndex = 50
		-- 카드 대전은 하단 왼쪽만 사용한다. 전투판 위의 모달은 접현전에만 유지한다.
		if opts.cardOnly then
			focusBounds.MinSize = Vector2.zero
			focusRatio:Destroy()
			focusFrame.AnchorPoint = Vector2.zero
			focusFrame.Position = UDim2.fromOffset(5, duelLayout.handTop + 19)
			focusFrame.BackgroundTransparency = 0.25
			-- 넓은 전투판에서는 조작 열에서 최근 전황을 펼쳐 본다.
			local logBox = Instance.new("TextLabel")
			logBox.Name = "BattleLog"
			logBox.Position = if compactCards then UDim2.fromScale(0.39, 0.16) else UDim2.fromScale(0.78, 0.19)
			logBox.Size = if compactCards then UDim2.fromScale(0.59, 0.52) else UDim2.fromScale(0.20, 0.50)
			logBox.BackgroundColor3 = CardTheme.leather
			logBox.BackgroundTransparency = 0
			logBox.BorderSizePixel = 0
			logBox.Font = Enum.Font.Gotham
			logBox.TextColor3 = Color3.fromRGB(226, 208, 170)
			logBox.TextSize = 14
			logBox.TextWrapped = true
			logBox.TextXAlignment = Enum.TextXAlignment.Left
			logBox.TextYAlignment = Enum.TextYAlignment.Bottom
			logBox.Text = t("아직 전황 기록이 없어요", "No battle events yet")
			logBox.Parent = g
			logBox.Visible = false
			logBox.ZIndex = 32
			local menu = Instance.new("Frame")
			menu.Name = "BattleActions"
			menu.AnchorPoint = Vector2.new(1, 0)
			menu.Position = UDim2.fromScale(0.98, 0.08)
			menu.Size = UDim2.fromOffset(if compactCards then 166 else 180, 216)
			menu.BackgroundColor3 = CardTheme.leather
			menu.ZIndex = 40
			menu.Visible = false
			menu.Parent = g
			frameEdge(menu, brass, 6)
			-- [메뉴 기능별 정리] 정보(전황·규칙) → 진행(자동) → 나가기 순서로 묶고, 묶음 사이에 구분선을 둔다.
			local lines = {}
			local logMode = "log"
			local RULES_TEXT = t(
				"· 3판 2선승. 판마다 점수가 높은 쪽이 이긴다.\n· 줄: 위 2줄은 상대, 아래 2줄은 나 (전열·후열).\n· 카드를 고른 뒤 강조된 줄을 누르거나 그 줄로 끌어 놓는다.\n· 패스하면 이번 판에 카드를 더 낼 수 없다. 둘 다 패스하면 판 종료.\n· 판마다 손패 교체: 첫 판 3장, 다음 판부터 1장씩 추가(최대 3).\n· 판이 끝나면 카드 3장을 더 뽑는다. 아끼는 것도 전략.",
				"· Best of 3 rounds. Higher score wins each round.\n· Top 2 rows: opponent. Bottom 2 rows: you.\n· Choose a card, then tap the highlighted lane or drag the card there.\n· Passing ends your round. When both pass, the round ends.\n· Swaps: 3 in round 1, +1 each later round (max 3).\n· Draw 3 cards after each round. Saving cards is a strategy.")
			local function showLog(modeName)
				menu.Visible = false
				if logBox.Visible and logMode == modeName then logBox.Visible = false; return end
				logMode = modeName
				logBox.Text = if modeName == "rules" then RULES_TEXT
					elseif #lines > 0 then table.concat(lines, "\n\n") else t("아직 전황 기록이 없어요", "No battle events yet")
				logBox.TextYAlignment = if modeName == "rules" then Enum.TextYAlignment.Top else Enum.TextYAlignment.Bottom
				logBox.Visible = true
			end
			local logBtn = mkSide(t("전황 기록", "Battle Log"), 0.83, CardTheme.leather, "Menu/codex", function() showLog("log") end)
			local rulesBtn = mkSide(t("규칙 보기", "Rules"), 0.83, CardTheme.leather, "Menu/cc0_book", function() showLog("rules") end)
			rulesBtn.Name = "BattleRules"
			local y = 5
			for i, control in { logBtn, rulesBtn, autoBtn, skip } do
				if i == 3 or i == 4 then
					local divider = Instance.new("Frame")
					divider.Name = "MenuDivider"
					divider.Position = UDim2.fromOffset(10, y + 1)
					divider.Size = UDim2.new(1, -20, 0, 1)
					divider.BackgroundColor3 = brass
					divider.BackgroundTransparency = 0.3
					divider.BorderSizePixel = 0
					divider.ZIndex = 41
					divider.Parent = menu
					y += 6
				end
				control.Parent = menu
				control.AnchorPoint = Vector2.zero
				control.Position = UDim2.fromOffset(5, y)
				control.Size = UDim2.new(1, -10, 0, 42)
				control.ZIndex = 41
				for _, child in control:GetDescendants() do
					if child:IsA("GuiObject") then child.ZIndex = 42 end
				end
				y += 46
			end
			skip.BackgroundColor3 = Color3.fromRGB(110, 44, 36)
			local menuBtn, menuIcon = mkSide(t("메뉴", "Menu"), 0.895, CardTheme.leather, "Menu/codex", function()
				if logBox.Visible then logBox.Visible = false; return end
				menu.Visible = not menu.Visible
			end)
			menuBtn.Name = "CardBattleMenu"
			menuBtn.Active, menuBtn.Interactable = true, true
			menuBtn.Position = UDim2.new(1, -47, 0, 2)
			menuBtn.Size = UDim2.fromOffset(44, 44)
			menuIcon:Destroy()
			menuBtn.Caption.Position = UDim2.fromScale(0.08, 0)
			menuBtn.Caption.Size = UDim2.fromScale(0.84, 1)
			duelLayout.menu, duelLayout.logBox = menu, logBox
			menuBtn.ZIndex = 39
			for _, child in menuBtn:GetDescendants() do
				if child:IsA("GuiObject") then child.ZIndex = 40 end
			end
			-- The active opening-hand backdrop covers the whole board. Keep only the
			-- existing menu, its controls (including Leave), and its log reachable above it.
			do
				local original = {}
				for _, root in { menuBtn, menu, logBox } do
					original[root] = root.ZIndex
					for _, child in root:GetDescendants() do
						if child:IsA("GuiObject") then original[child] = child.ZIndex end
					end
				end
				duelLayout.openingMenuLayer = function(opening)
					for item, z in original do item.ZIndex = z + (if opening then 100 else 0) end
				end
			end
			autoBtn.Activated:Connect(function() menu.Visible = false end)
			local logPad = Instance.new("UIPadding")
			logPad.PaddingLeft, logPad.PaddingRight, logPad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 6), UDim.new(0, 6)
			logPad.Parent = logBox
			frameEdge(logBox, brass, 6)
			info:GetPropertyChangedSignal("Text"):Connect(function()
				local txt = info.Text
				if txt == "" or txt == lines[#lines] or string.find(txt, "카드를 눌러", 1, true) or string.find(txt, "Your turn", 1, true) then return end
				table.insert(lines, txt)
				while #lines > 5 do table.remove(lines, 1) end
				if logMode == "log" then logBox.Text = table.concat(lines, "\n\n") end
			end)
		end
		-- [확대 카드] 어두운 배경을 터치하면 선택을 취소하고 기존 카드 대전으로 돌아간다.
		local focusShade = Instance.new("TextButton")
		focusShade.Name = "CardFocusBackdrop"
		focusShade.Size = UDim2.fromScale(1, 1)
		focusShade.BackgroundColor3 = Color3.new(0, 0, 0)
		focusShade.BackgroundTransparency = 1
		focusShade.BorderSizePixel = 0
		focusShade.Text = ""
		focusShade.AutoButtonColor = false
		focusShade.Visible = false
		focusShade.ZIndex = 49
		focusShade.Parent = g
		focusFrame.Parent = g
		local focusScale = Instance.new("UIScale")
		focusScale.Scale = 1
		focusScale.Parent = focusFrame
		local focusTween
		g.Destroying:Connect(function()
			if focusTween then focusTween:Cancel(); focusTween:Destroy(); focusTween = nil end
		end)
		local focusEdge = frameEdge(focusFrame, Color3.fromRGB(224, 179, 99), 7)
		focusEdge.Thickness = 3
		local focusPaper = Instance.new("ImageLabel")
		focusPaper.Size = UDim2.fromScale(1, 1)
		focusPaper.BackgroundTransparency = 1
		local cardParchment = AssetIds["CardArt/ui_parchment"] or AssetIds["CardArt/battle_parchment"]
		focusPaper.Image = if cardParchment then "rbxassetid://" .. tostring(cardParchment)
			elseif AssetIds["Menu/parchment_grain"] then "rbxassetid://" .. tostring(AssetIds["Menu/parchment_grain"]) else ""
		focusPaper.ImageColor3 = if cardParchment then Color3.new(1, 1, 1) else Color3.fromRGB(174, 134, 83)
		focusPaper.ImageTransparency = if cardParchment then 0.12 else 0.43
		focusPaper.ScaleType = Enum.ScaleType.Crop
		focusPaper.ZIndex = 50
		focusPaper.Visible = not opts.cardOnly
		focusPaper.Parent = focusFrame
		local focusBorder = Instance.new("ImageLabel")
		focusBorder.Name = "EnlargedCardRegionFrame"
		focusBorder.Size = UDim2.fromScale(1, 1)
		focusBorder.BackgroundTransparency = 1
		focusBorder.ScaleType = Enum.ScaleType.Stretch
		focusBorder.ZIndex = 54
		focusBorder.Visible = false
		focusBorder.Parent = focusFrame
		local focusArtwork = Instance.new("Frame")
		focusArtwork.Name = "CodexPainting"
		focusArtwork.Position = UDim2.fromScale(0.035, 0.095)
		focusArtwork.Size = UDim2.fromScale(0.93, if opts.cardOnly then 0.60 else 0.64)
		focusArtwork.BackgroundColor3 = if opts.cardOnly then CardTheme.inset else Color3.fromRGB(77, 58, 43)
		focusArtwork.BorderSizePixel = 0
		focusArtwork.ClipsDescendants = true
		focusArtwork.ZIndex = 51
		focusArtwork.Parent = focusFrame
		if opts.cardOnly then
			focusBorder.Parent = focusArtwork
			frameEdge(focusArtwork, brass, 6)
		end
		local focusTap = Instance.new("TextButton")
		focusTap.Name = "UseEnlargedCard"
		focusTap.Size = UDim2.fromScale(1, 1)
		focusTap.BackgroundTransparency = 1
		focusTap.BorderSizePixel = 0
		focusTap.Text = ""
		focusTap.AutoButtonColor = false
		focusTap.ZIndex = 59
		focusTap.Parent = focusArtwork
		local focusImage = Instance.new("ImageLabel")
		focusImage.AnchorPoint = Vector2.new(0.5, 0.5)
		focusImage.Position = UDim2.fromScale(0.5, 0.5)
		focusImage.Size = UDim2.fromScale(0.92, 0.92)
		focusImage.BackgroundTransparency = 1
		focusImage.ScaleType = Enum.ScaleType.Fit
		focusImage.ImageColor3 = Color3.fromRGB(239, 214, 174)
		focusImage.ZIndex = 52
		focusImage.Parent = focusArtwork
		local inspectLabels
		if opts.cardOnly then
			local timing = label(focusFrame, "", 16, Color3.fromRGB(234, 184, 111), true)
			timing.Name, timing.Visible, timing.ZIndex = "InspectTrigger", false, 56
			timing.TextScaled, timing.TextXAlignment = true, Enum.TextXAlignment.Left
			local cap = Instance.new("UITextSizeConstraint")
			cap.MaxTextSize, cap.Parent = 19, timing
			inspectLabels = { timing = timing }
			local stat = label(focusArtwork, "", 23, CardTheme.cream, true)
			stat.Name, stat.Visible, stat.ZIndex = "InspectPower", false, 56
			stat.Position, stat.Size = UDim2.fromScale(0.04, 0.035), UDim2.fromScale(0.16, 0.13)
			stat.BackgroundColor3, stat.BackgroundTransparency = Color3.fromRGB(21, 35, 37), 0.08
			stat.Font, stat.TextScaled = Enum.Font.GothamBlack, true
			frameEdge(stat, brass, 99)
			inspectLabels.power = stat
		end
		local focusName = label(focusFrame, "", 17, Color3.fromRGB(247, 211, 151), true)
		focusName.Position = UDim2.fromScale(0.045, 0.017)
		focusName.Size = UDim2.fromScale(0.8, 0.075)
		focusName.TextStrokeTransparency = 1
		focusName.Font = Enum.Font.Antique
		focusName.ZIndex = 53
		local focusRule = label(focusFrame, "", 14, ink, true)
		focusRule.Position = UDim2.fromScale(0.035, if opts.cardOnly then 0.72 else 0.75)
		focusRule.Size = UDim2.fromScale(0.93, if opts.cardOnly then 0.20 else 0.17)
		focusRule.BackgroundColor3 = if opts.cardOnly then CardTheme.parchment else Color3.fromRGB(233, 213, 170)
		focusRule.BackgroundTransparency = 0.08
		focusRule.BorderSizePixel = 0
		focusRule.TextScaled = true
		focusRule.TextWrapped = true
		focusRule.TextStrokeTransparency = 1
		focusRule.Font = Enum.Font.Antique
		focusRule.ZIndex = 52
		local ruleScroll
		local inspectRows, inspectTimingGlyph
		if opts.cardOnly then
			ruleScroll = Instance.new("ScrollingFrame")
			ruleScroll.Name = "CardEffectDescription"
			ruleScroll.Position = UDim2.fromScale(0.035, 0.72)
			ruleScroll.Size = UDim2.fromScale(0.93, 0.13)
			ruleScroll.BackgroundColor3 = Color3.fromRGB(20, 36, 45)
			ruleScroll.BorderSizePixel = 0
			ruleScroll.ZIndex = 52
			ruleScroll.ScrollingDirection = Enum.ScrollingDirection.Y
			ruleScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			ruleScroll.CanvasSize = UDim2.new()
			ruleScroll.ScrollBarThickness = 4
			ruleScroll.Parent = focusFrame
			frameEdge(ruleScroll, brass, 4)
			inspectRows = Instance.new("Frame")
			inspectRows.Name = "DetailedEffectRows"
			inspectRows.BackgroundTransparency, inspectRows.Visible = 1, false
			inspectRows.Position, inspectRows.Size = UDim2.fromOffset(0, 1), UDim2.new(1, -9, 0, 0)
			inspectRows.AutomaticSize, inspectRows.ZIndex, inspectRows.Parent = Enum.AutomaticSize.Y, 55, ruleScroll
			local rowsLayout = Instance.new("UIListLayout")
			rowsLayout.SortOrder, rowsLayout.Padding, rowsLayout.Parent = Enum.SortOrder.LayoutOrder, UDim.new(0, 7), inspectRows
			focusRule.Parent = ruleScroll
			focusRule.Position = UDim2.fromOffset(6, 5)
			focusRule.Size = UDim2.new(1, -17, 0, 0)
			focusRule.AutomaticSize = Enum.AutomaticSize.Y
			focusRule.BackgroundTransparency = 1
			focusRule.TextScaled = false
			focusRule.TextSize = 14
			focusRule.TextColor3 = Color3.fromRGB(238, 228, 205)
			focusRule.Font = Enum.Font.Gotham
			focusRule.RichText = true
			focusRule.TextXAlignment = Enum.TextXAlignment.Left
			focusRule.TextYAlignment = Enum.TextYAlignment.Top
		else
			frameEdge(focusRule, brass, 4)
		end
		-- 확대 도판에서도 기존 두 번 누르기와 동일한 전투 판정을 호출한다.
		local focusUse = Instance.new("TextButton")
		focusUse.Name = "UseCard"
		focusUse.Position = UDim2.fromScale(0.035, if opts.cardOnly then 0.865 else 0.926)
		focusUse.Size = UDim2.fromScale(0.93, if opts.cardOnly then 0.11 else 0.067)
		focusUse.Text = t("카드 사용", "Play Card")
		focusUse.TextScaled = true
		focusUse.Font = Enum.Font.Antique
		focusUse.TextColor3 = Color3.fromRGB(51, 36, 24)
		focusUse.BackgroundColor3 = Color3.fromRGB(232, 194, 120)
		focusUse.ZIndex = 55
		focusUse.Parent = if opts.cardOnly then g else focusFrame
		focusUse.Visible = not opts.cardOnly
		frameEdge(focusUse, brass, 4)
		local openSelectedInspect
		if opts.cardOnly then
			local more = Instance.new("TextButton")
			more.Name, more.Text = "CardRulesToggle", t("자세히", "Details")
			more.TextSize, more.Font = 15, Enum.Font.GothamBold
			more.TextColor3 = CardTheme.cream
			more.BackgroundColor3, more.BorderSizePixel = Color3.fromRGB(42, 65, 74), 0
			more.ZIndex = 55
			more.Visible = false
			more.Parent = focusFrame
			frameEdge(more, brass, 4)
			more.Activated:Connect(function()
				if openSelectedInspect then openSelectedInspect(); return end
				local show = focusRule:GetAttribute("FullRulesOpen") ~= true
				focusRule:SetAttribute("FullRulesOpen", show)
				focusRule.RichText = show
				focusRule.Text = focusRule:GetAttribute(if show then "FullRulesText" else "ShortRulesText") or ""
				more.Text = if show then t("요약", "Summary") else t("자세히", "Details")
				if ruleScroll then ruleScroll.CanvasPosition = Vector2.zero end
			end)
		end
		local focusClose = Instance.new("TextButton")
		focusClose.Name = "CloseCard"
		focusClose.Position = UDim2.fromScale(0.85, 0.017)
		focusClose.Size = UDim2.fromScale(0.11, 0.075)
		focusClose.BackgroundColor3 = Color3.fromRGB(85, 55, 41)
		focusClose.TextColor3 = Color3.fromRGB(247, 226, 181)
		focusClose.Text = "×"
		focusClose.TextScaled = true
		focusClose.ZIndex = 55
		focusClose.Parent = focusFrame
		frameEdge(focusClose, brass, 4)
		local selectedPlay
		local focusMotion
		local leaderPreviewId
		local detailLines = {
			lo_48 = { "우리 셋은 언제 다시 만나지?", "When shall we three meet again?" },
			lo_49 = { "소란이 가라앉고, 싸움의 승패가 갈릴 때.", "When the hurly-burly’s done, when the battle’s lost and won." },
			lo_50 = { "해가 지기 전이겠군.", "That will be ere the set of sun." },
			eu_59 = { "왔노라, 보았노라, 이겼노라.", "Veni, vidi, vici." },
			caesar = { "왔노라, 보았노라, 이겼노라.", "Veni, vidi, vici." },
		}
		local function escapeDetail(text)
			return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
		end
		local function selectionForecast(card)
			local index = table.find(m.hand.me, card)
			if not opts.cardOnly or not index then return nil end
			local result = BC.previewPlay(m, "me", index)
			if not result then return nil end
			if result.blocked == "stakes" then
				return t("예상 · 말뚝과 후열 유인 대상이 필요해. 이미 발동한 말뚝은 다시 쓸 수 없어.",
					"Preview · Requires unused Stakes and a lured enemy in the back row.")
			end
			if result.random then return t("예상 · 징조가 무작위로 정해져.", "Preview · The omen is random.") end
			if result.roundEnds then return t("예상 · 이 수로 라운드가 끝나.", "Preview · This play ends the round.") end
			local items = {}
			for _, target in (result.targets or {}) do
				local widget = boardCards[target.card]
				local tint = if target.left or (target.delta or 0) < 0 then Color3.fromRGB(245, 130, 112)
					elseif (target.delta or 0) > 0 then Color3.fromRGB(146, 222, 175) else Color3.fromRGB(144, 208, 242)
				if #forecastGlows < 8 and widget and widget.Parent then
					local glow = Instance.new("Frame")
					glow.Name = "ForecastTarget"
					glow.Size = UDim2.fromScale(1, 1)
					glow.BackgroundTransparency = 1
					glow.BorderSizePixel = 0
					glow.Active = false
					glow.ZIndex = 14
					glow.Parent = widget
					local stroke = frameEdge(glow, tint, 4)
					stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
					stroke.Thickness = 2
					if target.delta and target.delta ~= 0 then
						local amount = label(glow, string.format("%+d", target.delta), 14, tint, true)
						amount.Name = "ForecastDelta"
						amount.AnchorPoint = Vector2.new(1, 0.5)
						amount.Position, amount.Size = UDim2.fromScale(0.97, 0.63), UDim2.fromOffset(24, 16)
						amount.BackgroundColor3, amount.BackgroundTransparency = Color3.fromRGB(19, 25, 27), 0.20
						amount.ZIndex = 16
						frameEdge(amount, tint, 3).Transparency = 0.35
					end
					table.insert(forecastGlows, glow)
				end
				if #items < 3 then
					local change = if target.left then t("이탈", "leaves")
						elseif target.moved then rowName(target.row) else ""
					if target.delta and target.delta ~= 0 then
						change ..= (if change == "" then "" else " ") .. string.format("%+d", target.delta)
					end
					table.insert(items, cardName(target.card) .. " " .. change)
				end
			end
			if #items == 0 then return nil end
			return t("예상 · ", "Preview · ") .. table.concat(items, " / ")
				.. (if #result.targets > #items then t(" 외 ", " +") .. tostring(#result.targets - #items) else "")
		end
		-- Only detailed text rows use semantic ability art. Sprite names are not taken from card prose.
		local inspectSprite = {
			move = 0, sword = 1, shield = 2, clean = 3, lock = 4, pin = 5, no = 6, pig = 7,
			returnCard = 8, wait = 9, up = 10, down = 11,
			chain = 100, draw = 101, recall = 102, fire = 103, weather = 104,
		}
		local inspectTriggerSprite = { hold = 0, turn = 1, react = 2, tactic = 3, manual = 4 }
		local inspectSpecific = {
			deploy = "CardArt/ui_card_trigger_deploy",
			turn = "CardArt/ui_icon_hourglass",
			horn = "CardArt/ui_card_effect_horn",
			heal = "CardArt/ui_card_effect_heal",
			steal = "CardArt/ui_card_effect_steal",
		}
		local function detailGlyph(parent, key, size)
			if not key then return nil end
			if key == "target" then
				local mark = Instance.new("Frame")
				mark.BackgroundTransparency, mark.Size, mark.ZIndex = 1, UDim2.fromOffset(size, size), 57
				mark.Name, mark.Parent = "InspectTargetReticle", parent
				local reticle = Instance.new("Frame")
				reticle.AnchorPoint, reticle.Position, reticle.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.59, 0.59)
				reticle.BackgroundTransparency, reticle.ZIndex, reticle.Parent = 1, 58, mark
				frameEdge(reticle, CardTheme.gold, 99).Thickness = 1.15
				for _, p in { { 0.5, 0.13, 0.05, 0.20 }, { 0.5, 0.87, 0.05, 0.20 },
					{ 0.13, 0.5, 0.20, 0.05 }, { 0.87, 0.5, 0.20, 0.05 } } do
					local tick = Instance.new("Frame")
					tick.AnchorPoint, tick.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(p[1], p[2])
					tick.Size, tick.BackgroundColor3 = UDim2.fromScale(p[3], p[4]), CardTheme.gold
					tick.BorderSizePixel, tick.ZIndex, tick.Parent = 0, 58, mark
				end
				return mark
			end
			local cell = inspectSprite[key]
			local timingCell = inspectTriggerSprite[key]
			local columns, id
			if timingCell ~= nil and AssetIds["CardArt/ui_card_trigger_family"] then
				cell, columns, id = timingCell, 5, AssetIds["CardArt/ui_card_trigger_family"]
			elseif cell ~= nil then
				local tactic = cell >= 100
				columns = if tactic then 3 else 4
				if tactic then cell -= 100 end
				id = AssetIds[if tactic then "CardArt/ui_card_tactics_clear" else "CardArt/ui_card_symbols_clear"]
				-- These exactly matching original images are already registered and background-free.
				if not id and (key == "wait" or key == "shield") then
					cell = nil
					id = AssetIds[if key == "wait" then "CardArt/ui_icon_hourglass" else "CardArt/ui_icon_shield"]
				end
			else
				local assetKey = inspectSpecific[key]
				id = if assetKey then AssetIds[assetKey] else nil
			end
			if not id then return nil end
			local image = Instance.new("ImageLabel")
			image.Name = "InspectGlyph_" .. key
			image.BackgroundTransparency, image.ScaleType = 1, Enum.ScaleType.Fit
			image.Size, image.ZIndex = UDim2.fromOffset(size, size), 57
			image.Image = "rbxassetid://" .. tostring(id)
			if cell ~= nil then
				image.ImageRectSize = Vector2.new(128, 128)
				image.ImageRectOffset = Vector2.new((cell % columns) * 128, math.floor(cell / columns) * 128)
			end
			image.Parent = parent
			return image
		end
		local function addDetailRow(i, section, textSize)
			local row = Instance.new("Frame")
			row.BackgroundTransparency, row.AutomaticSize, row.LayoutOrder = 1, Enum.AutomaticSize.Y, i
			row.Size, row.ZIndex, row.Parent = UDim2.new(1, 0, 0, textSize + 3), 56, inspectRows
			local iconSize = math.clamp(textSize + 3, 16, 32)
			local icon = detailGlyph(row, section.glyph, iconSize)
			local inset = if icon then iconSize + 8 else 0
			if icon then
				icon.AnchorPoint, icon.Position = Vector2.new(0, 0.5), UDim2.fromOffset(0, (textSize + 3) / 2)
			end
			local line = label(row, "", textSize, if section.tone == "quote" then Color3.fromRGB(182, 156, 125) else CardTheme.cream, section.tone == "effect")
			line.Font = if section.tone == "quote" then Enum.Font.Antique else line.Font
			line.Position, line.Size = UDim2.fromOffset(inset, 0), UDim2.new(1, -inset, 0, 0)
			line.AutomaticSize, line.TextWrapped, line.ZIndex = Enum.AutomaticSize.Y, true, 56
			line.TextXAlignment, line.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
			line.RichText = true
			line.Text = (if section.heading then '<font color="#e6bf87"><b>' .. escapeDetail(section.heading) .. '</b></font>  ' else "")
				.. escapeDetail(section.text)
		end
		local function showCardCodex(card, readOnly, currentPower, viewedSide)
			duelLayout.detailVersion = (duelLayout.detailVersion or 0) + 1
			clearDropHint()
			openSelectedInspect = nil
			focusRule.Visible = true
			if inspectRows then
				inspectRows.Visible = false
				for _, child in inspectRows:GetChildren() do if child:IsA("Frame") then child:Destroy() end end
			end
			if inspectTimingGlyph then inspectTimingGlyph:Destroy(); inspectTimingGlyph = nil end
			if inspectLabels then
				for _, item in inspectLabels do
					item.Visible = false
					item.Text = ""
				end
			end
			if ruleScroll then ruleScroll.CanvasPosition = Vector2.zero end
			if focusMotion then
				focusMotion.stop()
				for i = #cardMotions, 1, -1 do
					if cardMotions[i] == focusMotion then table.remove(cardMotions, i); break end
				end
				focusMotion = nil
			end
			if focusTween then focusTween:Cancel(); focusTween:Destroy(); focusTween = nil end
			if not card then
				leaderPreviewId = nil
				focusArtwork:SetAttribute("ArtFocused", false)
				focusFrame.Visible = false
				focusShade.Visible = false
				if opts.cardOnly then focusUse.Visible = false end
				return
			end
			-- [지도자 카드] 원화와 능력을 카드 형태로 보여 주고, 사용은 기존 BC.useLeader 흐름을 따른다.
			local leaderProfile = card.leaderId and BC.Leaders[card.leaderId]
			local inspectOpening = opts.cardOnly and readOnly == true
			if opts.cardOnly and not readOnly then
				openSelectedInspect = function() showCardCodex(card, true) end
			end
			leaderPreviewId = if leaderProfile and card.leaderSide == "me" then card.leaderId else nil
			focusUse.Visible = if leaderProfile then (leaderPreviewId ~= nil and m.turn == "me" and not m.over and not m.leaderUsed.me and not playing and not auto)
				else not opts.cardOnly and not readOnly
			focusUse.Text = if leaderProfile then t("지도자 능력 사용", "Use Leader Ability") else t("카드 사용", "Play Card")
			-- [크기] 카드 대전 확대창은 새 세로 7:10 틀을 그대로 사용한다.
			local screenSize = bg.AbsoluteSize
			local ratio = if opts.cardOnly then 1.52 else 0.69
			local height = math.floor(math.max(210, math.min(screenSize.Y * 0.86, screenSize.X * 0.9 / ratio, 620)))
			if inspectOpening then
				-- 눌러서 고르는 플레이 상태와 분리된 읽기. 현재 판은 뒤에 그대로 두고 아이콘·원화·효과만 펼친다.
				height = math.max(160, math.min(screenSize.Y - 24, 486))
				local width = math.max(259, math.min(screenSize.X - 18, math.floor(height * 1.58), 760))
				local portraitTop = 12
				local portraitH = math.max(126, height - 24)
				local portraitW = math.max(94, math.min(math.floor(portraitH * portraitCardRatio), math.floor(width * 0.40)))
				local right = 17 + portraitW
				local paneW = width - right - 8
				focusFrame.AnchorPoint, focusFrame.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
				focusFrame.Size = UDim2.fromOffset(width, height)
				focusFrame.BackgroundTransparency = 1
				focusFrame:FindFirstChildOfClass("UIStroke").Transparency = 1
				focusArtwork.Visible = true
				focusArtwork.Position, focusArtwork.Size = UDim2.fromOffset(8, portraitTop), UDim2.fromOffset(portraitW, portraitH)
				local power = if type(currentPower) == "number" then currentPower else card.power
				inspectLabels.power.Text = tostring(power or "")
				inspectLabels.power.Visible = not leaderProfile and not card.special and type(power) == "number"
				local headingTop = portraitTop
				local headlineH = math.clamp(math.floor(height * 0.13), 26, 53)
				local triggerTop = headingTop + headlineH + 3
				local triggerH = math.clamp(math.floor(height * 0.09), 19, 34)
				local ruleTop = triggerTop + triggerH + 4
				focusName.Position, focusName.Size = UDim2.fromOffset(right, headingTop), UDim2.fromOffset(paneW - 40, headlineH)
				focusName.Font, focusName.TextColor3, focusName.TextSize = Enum.Font.GothamBlack, CardTheme.cream, math.min(47, math.floor(headlineH * 0.88))
				focusName.TextWrapped, focusName.TextTruncate, focusName.TextXAlignment = false, Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Left
				focusName.TextYAlignment = Enum.TextYAlignment.Top
				focusClose.Position, focusClose.Size = UDim2.fromOffset(width - 48, 2), UDim2.fromOffset(44, 44)
				focusClose:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
				ruleScroll.Position, ruleScroll.Size = UDim2.fromOffset(right, ruleTop), UDim2.fromOffset(paneW, math.max(45, height - ruleTop - (if leaderProfile then 49 else 8)))
				ruleScroll.BackgroundTransparency = 1
				focusRule.TextColor3, focusRule.TextSize = CardTheme.cream, math.clamp(math.floor(height * 0.058), 13, 28)
				focusUse.Parent = focusFrame
				focusUse.Position, focusUse.Size = UDim2.fromOffset(right, height - 43), UDim2.fromOffset(paneW, 39)
				local trigger = inspectLabels.timing
				trigger.Position, trigger.Size = UDim2.fromOffset(right, triggerTop), UDim2.fromOffset(paneW, triggerH)
				trigger.TextXAlignment = Enum.TextXAlignment.Left
				local toggle = focusFrame:FindFirstChild("CardRulesToggle")
				if toggle then toggle.Visible = false end
			elseif opts.cardOnly then
				local width = duelLayout.detailW - 5
				height = math.max(71, math.floor(cardViewport.Y) - duelLayout.handTop - 23)
				focusFrame.AnchorPoint, focusFrame.Position = Vector2.zero, UDim2.fromOffset(5, duelLayout.handTop + 19)
				focusFrame.BackgroundTransparency = 0.25
				focusFrame:FindFirstChildOfClass("UIStroke").Transparency = 0
				focusArtwork.Visible = false
				focusUse.Parent = g
				focusName.Position, focusName.Size = UDim2.fromOffset(5, 1), UDim2.fromOffset(width - 40, 23)
				focusName.Font, focusName.TextColor3, focusName.TextSize = Enum.Font.Antique, Color3.fromRGB(247, 211, 151), 17
				focusName.TextWrapped, focusName.TextTruncate = false, Enum.TextTruncate.AtEnd
				focusName.TextYAlignment = Enum.TextYAlignment.Center
				focusClose.Position, focusClose.Size = UDim2.fromOffset(width - 36, 1), UDim2.fromOffset(34, 23)
				focusClose:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 4)
				local tight = duelLayout.boardH < 172
				local footer = if tight then 33 else 25
				ruleScroll.Position, ruleScroll.Size = UDim2.fromOffset(1, 25), UDim2.fromOffset(width - 2, math.max(9, height - 25 - footer))
				ruleScroll.BackgroundColor3, ruleScroll.BackgroundTransparency = Color3.fromRGB(20, 36, 45), 0.43
				focusRule.TextColor3, focusRule.TextSize = CardTheme.cream, if compactCards then 11 else 13
				focusUse.Position = if tight then UDim2.fromOffset(8, duelLayout.handTop + 19 + height - 31)
					else UDim2.new(1, -duelLayout.right + 4, 0, math.max(duelLayout.handTop + 4, duelLayout.playerY + math.floor(duelLayout.scoreSize / 2) + 17))
				focusUse.Size = if tight then UDim2.fromOffset(46, 30) else UDim2.fromOffset(duelLayout.right - 8, 44)
				local ruleToggle = focusFrame:FindFirstChild("CardRulesToggle")
				if ruleToggle then
					ruleToggle.Position, ruleToggle.Size = UDim2.fromOffset(width - 48, height - footer), UDim2.fromOffset(46, footer - 2)
					ruleToggle.Visible = not leaderProfile
					ruleToggle.Text = t("자세히", "Details")
				end
				focusFrame.Size = UDim2.fromOffset(width, height)
			else
				focusFrame.Size = UDim2.fromOffset(math.floor(height * ratio), height)
			end
			focusScale.Scale = if opts.cardOnly and reducedCardMotion then 1 elseif opts.cardOnly then 0.96 else 0.78
			focusShade.BackgroundTransparency = if opts.cardOnly and reducedCardMotion then 0.38 else 1
			focusShade.Visible = not opts.cardOnly or inspectOpening
			focusArtwork:SetAttribute("ArtFocused", true)
			focusFrame.Visible = true
			if not opts.cardOnly or not reducedCardMotion then
				if focusShade.Visible then TweenService:Create(focusShade, TweenInfo.new(0.2), { BackgroundTransparency = if inspectOpening then 0.38 else 0.3 }):Play() end
				focusTween = TweenService:Create(focusScale, TweenInfo.new(0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Scale = 1 })
				focusTween:Play()
			end
			local artKey, unavailable
			if leaderProfile then
				artKey = NavalBattle.leaderArtworkKey(card.leaderId)
			else
				artKey, unavailable = (if opts.cardOnly then cardArtworkKey else encounterArtworkKey)(card)
			end
			duelLayout.bindArtwork(focusImage, artKey, unavailable)
			focusImage.ImageColor3 = if leaderProfile or (type(card.id) == "string" and AssetIds["CardArt/" .. card.id]) then Color3.new(1, 1, 1) else Color3.fromRGB(239, 214, 174)
			-- [등록 원화] 전투판·손패·확대창에서 정사각형과 7:10 원화를 전부 보이고 자르지 않는다.
			focusImage.ScaleType = Enum.ScaleType.Fit
			focusImage.Size = UDim2.fromScale(0.92, 0.92)
			local regionId = if leaderProfile then m.faction[card.leaderSide] elseif type(card.id) == "string" then BC.cardRegionPrefix(card.id) else nil
			local regionDeck = if regionId then CARD_DECK[regionId] else nil
			local regionFrameId = regionId and REGION_FRAME[regionId] and AssetIds[REGION_FRAME[regionId]]
			local powerFrameId = if inspectOpening and not leaderProfile and regionId == "eu" and inspectLabels.power.Visible
				then AssetIds["CardArt/ui_frame_power_europe"] else nil
			local focusFrameArtId = powerFrameId or (leaderProfile and leaderFrameId) or regionFrameId
			focusBorder.Image = if focusFrameArtId then "rbxassetid://" .. tostring(focusFrameArtId) else ""
			focusBorder.Visible = focusFrameArtId ~= nil and (not opts.cardOnly or (inspectOpening and regionId ~= "lo"))
			if opts.cardOnly then
				for _, child in focusArtwork:GetChildren() do
					if child.Name == "InspectNeutralFrameEdge" or child.Name == "InspectPowerTierTrim" then child:Destroy() end
				end
				if inspectOpening and regionId == "lo" then
					cardRegionBorder(focusArtwork, "InspectNeutralFrameEdge", focusFrameArtId, true, 54)
				end
				if inspectOpening and inspectLabels.power.Visible then
					local stat = inspectLabels.power
					local rim = stat:FindFirstChildOfClass("UIStroke")
					if powerFrameId then
						local tierKey = ({ "CardArt/ui_frame_tier_bronze", "CardArt/ui_frame_tier_silver", "CardArt/ui_frame_tier_gold" })[card.tier or 1]
						cardRegionBorder(focusArtwork, "InspectPowerTierTrim", tierKey and AssetIds[tierKey], false, 55)
						stat.AnchorPoint = Vector2.new(0.5, 0.5)
						stat.Position, stat.Size = UDim2.fromScale(0.106, 0.058), UDim2.fromScale(0.20, 0.12)
						stat.FontFace = Font.new("rbxasset://fonts/families/Guru.json", Enum.FontWeight.Bold)
						stat.BackgroundTransparency, stat.TextStrokeTransparency = 1, 0.25
						if rim then rim.Transparency = 1 end
					else
						stat.AnchorPoint = Vector2.zero
						stat.Position, stat.Size = UDim2.fromScale(0.04, 0.035), UDim2.fromScale(0.16, 0.13)
						stat.Font, stat.BackgroundTransparency, stat.TextStrokeTransparency = Enum.Font.GothamBlack, 0.08, 1
						if rim then rim.Transparency = 0 end
					end
				end
			end
			focusEdge.Color = if regionDeck then regionDeck.color else brass
			if inspectOpening then
				-- The same portrait, timing, and scrollable text column reads every card type.
				focusName.Text = if leaderProfile then (if english then englishLeaders[card.leaderId] or leaderProfile.name else leaderProfile.name) else cardName(card)
				local leaderState
				if leaderProfile then
					leaderState = if m.leaderUsed[card.leaderSide] then t("이번 대결에서 사용함", "Used in this match")
						elseif card.leaderSide ~= "me" then t("상대 지도자 · 미사용", "Opponent leader · unused")
						elseif focusUse.Visible then t("사용 가능", "Available")
						else t("현재 사용할 수 없음", "Currently unavailable")
				end
				local states
				if viewedSide then states = cardStatus(card, card.cause ~= nil and BC.chainActive(m, viewedSide, card)) end
				local model = CardBattleInspect.describe(card, {
					english = english,
					leader = leaderProfile,
					leaderState = leaderState,
					abilityCopy = if english then englishDetails else ABIL_DETAIL,
					timing = if leaderProfile then nil else cardTiming(card),
					fallbackDescription = if card.knowledge then cardDescription(card) else nil,
					states = states,
				})
				local timing = inspectLabels.timing
				local deployLabel = model.timing == t("배치", "Deploy")
				timing.Text = if deployLabel then t("배치 카드", "Deploy Card") else model.timing or ""
				timing.Visible = model.timing ~= nil
				if timing.Visible and model.timingGlyph then
					local size = math.clamp(timing.Size.Y.Offset - 2, 17, 29)
					inspectTimingGlyph = detailGlyph(focusFrame, model.timingGlyph, size)
					if inspectTimingGlyph then
						local x, y, rowH, inset = timing.Position.X.Offset, timing.Position.Y.Offset, timing.Size.Y.Offset, size + 8
						inspectTimingGlyph.AnchorPoint, inspectTimingGlyph.Position = Vector2.new(0, 0.5), UDim2.fromOffset(x, y + rowH / 2)
						timing.Position, timing.Size = UDim2.fromOffset(x + inset, y), UDim2.fromOffset(timing.Size.X.Offset - inset, rowH)
					end
				end
				if not timing.Visible then
					local gap = ruleScroll.Position.Y.Offset - timing.Position.Y.Offset
					ruleScroll.Position = UDim2.fromOffset(ruleScroll.Position.X.Offset, timing.Position.Y.Offset)
					ruleScroll.Size = UDim2.fromOffset(ruleScroll.Size.X.Offset, ruleScroll.Size.Y.Offset + gap)
				end
				focusRule.Visible, inspectRows.Visible = false, true
				local fontSize = math.clamp(math.floor(height * 0.058), 13, 25)
				for i, section in model.sections do
					addDetailRow(i, section, if section.tone == "effect" then fontSize else math.max(12, fontSize - 2))
				end
				local key = card.leaderId or card.id
				local quote = detailLines[key] or BC.CardLines[key]
				if quote then addDetailRow(#model.sections + 1, { text = "“" .. quote[if english then 2 else 1] .. "”", tone = "quote" }, math.max(12, fontSize - 4)) end
				return
			end
			if leaderProfile then
				focusName.Text = t("지도자 · ", "Leader · ") .. leaderProfile.name
				local leaderLine = detailLines[card.leaderId] or BC.CardLines[card.leaderId]
				local leaderAccent = "#d6bdeb"
				local conditionAccent = "#a7d3ce"
				local faction = BC.Factions[leaderProfile.faction]
				local region = if faction then (if english then faction.nameEn or faction.name else faction.name) else ""
				local symbol = BC.cardAbilitySymbol(leaderProfile)
				local effect = if english then leaderProfile.textEn or leaderProfile.text else leaderProfile.text
				local used = m.leaderUsed[card.leaderSide]
				local status = if used then t("이번 대결에서 사용함", "Used in this match")
					elseif card.leaderSide ~= "me" then t("상대 지도자 · 미사용", "Opponent leader · unused")
					elseif focusUse.Visible then t("사용 가능", "Available")
					else t("현재 사용할 수 없음", "Currently unavailable")
				local condition = t("자기 차례에 대결당 한 번 사용할 수 있어.", "Use once per match on your turn.")
				local provision = t("덱을 구성할 때 보급 한도 +", "Deck-building provision limit +")
					.. tostring(leaderProfile.provision or 0)
				focusRule.RichText = opts.cardOnly == true
				if opts.cardOnly then
					focusRule.Text = escapeDetail(region)
						.. '\n\n<font color="' .. leaderAccent .. '"><b>' .. escapeDetail(t("지도자 능력", "Leader ability"))
						.. "</b></font>\n" .. escapeDetail(effect)
						.. '\n\n<font color="' .. conditionAccent .. '"><b>' .. t("발동 조건", "Activation")
						.. "</b></font>\n" .. escapeDetail(condition) .. "\n" .. escapeDetail(status)
						.. (if leaderLine then "\n\n「" .. escapeDetail(leaderLine[if english then 2 else 1]) .. "」" else "")
				else
					focusRule.Text = (symbol or "◆") .. " " .. effect .. "\n" .. provision .. "\n" .. status
						.. (if leaderLine then "\n「" .. leaderLine[if english then 2 else 1] .. "」" else "")
				end
			else
				focusName.Text = if opts.cardOnly then cardName(card) elseif regionDeck then (if english then regionDeck.en else regionDeck.ko) .. " · " .. cardName(card) else cardName(card)
				local row = cardPlacement(card)
				local timing = cardTiming(card)
				local category = if card.category then (if english then englishCategories[card.category] or card.category else card.category) .. " · " else ""
				local strength = if card.power then t(" · 전투력 ", " · Power ") .. tostring(card.power) else ""
				local description = cardDescription(card)
				local forecast = if not readOnly then selectionForecast(card) else nil
				local lore = cardLore(card)
				local series = BC.StorySeries[card.id]
				local kind = if card.cause or card.fuse then t("연쇄·조합", "Combo")
					elseif card.special then t("전술", "Tactic") elseif card.hero and not opts.cardOnly then t("영웅", "Hero") else t("능력", "Ability")
				local _, _, status = cardStatus(card)
				if opts.cardOnly then
					local hasTiming = string.match(description, "^낼 때:") or string.match(description, "^낼 때：") or string.match(description, "^On play:")
						or string.match(description, "^Deploy:")
					local rule = description
					if hasTiming then
						rule = description:gsub("^[^:]+: ?","", 1)
						if rule == description then rule = description:gsub("^낼 때：%s*", "", 1) end
					end
					local trigger = if rule ~= description then t("낼 때", "On play") elseif not hasTiming then timing else nil
					-- [해도 탁자] 첫 줄에 발동과 효과, 다음 줄에 연계 조건과 전투 상태를 표시한다.
					local combo
					if card.id == "lo_51" or card.ability == "witchCurse" or card.ability == "witchBind" or card.ability == "witchGuard" then
						local effect, condition = rule:match("^(.-)%.%s+(.+)$")
						if effect then
							rule, combo = effect, condition
							if english and card.id == "lo_51" then
								rule = "Enemy melee non-hero −2"
							end
						end
					end
					local witchName = ({
						witchCurse = t("마녀의 저주", "Witch’s Curse"),
						witchBind = t("마녀의 봉인", "Witch’s Seal"),
						witchGuard = t("마녀의 엄호", "Witch’s Cover"),
					})[card.ability or ""]
					local placement = if card.special then row else row .. t(" 배치", " Deployment")
					local placementText = if card.special then ""
						elseif card.ability == "spy" or card.ability == "defect" or card.ability == "feigned"
						then t("상대 진영에 배치.", "Deploys on the enemy side.")
						else t("내 진영의 지정 열에 배치.", "Deploys to the indicated allied row.")
					if witchName then
						combo = t("서로 다른 마녀 3장이 모이면 발동. 다음 내 턴에 예언의 환영을 소환한다. 라운드당 한 번.",
							"Triggers with three different witches. Summons an apparition next turn, once per round.")
					end
					local line = detailLines[card.id] or BC.CardLines[card.id]
					local abilityName = witchName or kind
					local effectInk = if inspectOpening then "#60335f" else "#d6bdeb"
					local laneInk = if inspectOpening then "#214c4d" else "#a7d3ce"
					local comboInk = if inspectOpening then "#6e4e1b" else "#e6c987"
					focusRule.RichText = true
					focusRule.Text = '<font color="' .. laneInk .. '"><b>' .. escapeDetail(placement .. strength) .. '</b></font>'
						.. (if placementText ~= "" then "\n" .. placementText else "")
						.. '\n\n<font color="' .. effectInk .. '"><b>' .. escapeDetail(abilityName) .. '</b></font>'
						.. (if trigger then "\n" .. escapeDetail(trigger) else "") .. "\n" .. escapeDetail(rule)
						.. (if combo then '\n\n<font color="' .. comboInk .. '"><b>'
							.. (if witchName then t("세 마녀의 회합", "The Witches’ Meeting") else t("연계", "Combo"))
							.. '</b></font>\n' .. escapeDetail(combo)
							elseif series then "\n\n" .. t("이야기 · ", "Story · ") .. escapeDetail(series[if english then 2 else 1]) else "")
						.. (if status then "\n" .. t("상태 · ", "Status · ") .. escapeDetail(status) else "")
						.. (if forecast then "\n" .. escapeDetail(forecast) else "")
						.. (if line then "\n\n「" .. escapeDetail(line[if english then 2 else 1]) .. "」" else "")
					local summary = CardTheme.cardLine(card, if card.special then nil else BC.lane(card), card.power, english)
					if trigger then summary ..= "\n" .. trigger end
					if forecast then summary ..= "\n" .. forecast end
					focusRule:SetAttribute("FullRulesText", focusRule.Text)
					focusRule:SetAttribute("ShortRulesText", summary)
					focusRule:SetAttribute("FullRulesOpen", false)
					if not inspectOpening then
						focusRule.RichText = false
						focusRule.Text = summary
					end
				else
					focusRule.Text = category .. row .. strength .. (if timing then " · " .. timing else "") .. "\n" .. kind .. " · " .. description
						.. (if series then "\n" .. t("이야기 · ", "Story · ") .. series[if english then 2 else 1] elseif lore then "\n" .. t("이야기 · ", "Story · ") .. lore else "")
						.. (if forecast then "\n" .. forecast else "")
						.. (if status then "\n" .. t("상태 · ", "Status · ") .. status else "")
						.. (if BC.CardLines[card.id] then "\n「" .. BC.CardLines[card.id][if english then 2 else 1] .. "」" else "")
				end
				if CARD_ART_MOTION and not opts.cardOnly then
					focusMotion = animateCardArt(focusArtwork, focusImage, card)
					table.insert(cardMotions, focusMotion)
				end
			end
		end
		function duelLayout.resetVisual()
			if duelLayout.liftTween then duelLayout.liftTween:Cancel(); duelLayout.liftTween:Destroy(); duelLayout.liftTween = nil end
			if not selected or not selected.Parent then return end
			selected.Rotation = if opts.cardOnly then selected:GetAttribute("RestAngle") or 0 else 0
			selected.SelectedCardScale.Scale = 1
			selected.UIStroke.Color = selected:GetAttribute("RestRim") or brass
			selected:SetAttribute("ArtFocused", false)
			if opts.cardOnly then
				selected.Position = UDim2.fromScale(0.5, 1)
			end
		end
		function duelLayout.tryDrop(target)
			if not opts.cardOnly or duelLayout.opening or not target or not selectedPlay or not duelLayout.selection or not selected or not selected.Parent
				or m.turn ~= "me" or auto or playing or finished or m.over or m.passed.me or focusFrame.Visible
				or duelLayout.menu.Visible or duelLayout.logBox.Visible or os.clock() < roundRevealUntil
				or target ~= duelLayout.targetFor(duelLayout.selection) or m.hand.me[selected:GetAttribute("HandIdx")] ~= duelLayout.selection then return false end
			local commit = selectedPlay
			-- Consume before invoking the existing animation/action, including overlapping GUI events.
			duelLayout.selection, duelLayout.press, selectedPlay = nil, nil, nil
			commit()
			return true
		end
		local function closeCardCodex()
			clearDropHint()
			duelLayout.resetVisual()
			selected, selectedPlay = nil, nil
			duelLayout.selection, duelLayout.press = nil, nil
			showCardCodex(nil)
		end
		if opts.cardOnly then
			-- The same input must start and finish in the real lane. A horizontal scroll is not a placement.
			local begin = UIS.InputBegan:Connect(function(input)
				if duelLayout.press or not duelLayout.selection or focusFrame.Visible or playing or duelLayout.menu.Visible or duelLayout.logBox.Visible then return end
				if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
				local target = duelLayout.targetFor(duelLayout.selection)
				local p = Vector2.new(input.Position.X, input.Position.Y)
				if not duelLayout.contains(target, p) then return end
				for _, slot in handFrame:GetChildren() do
					if slot.Name == "HandCardSlot" then
						local button = slot:FindFirstChildOfClass("TextButton")
						if button and button.Visible and duelLayout.contains(button, p) then return end
					end
				end
				duelLayout.press = { input = input, target = target, point = p, card = duelLayout.selection, time = os.clock() }
			end)
			local ended = UIS.InputEnded:Connect(function(input)
				local press = duelLayout.press
				if not press or (press.input ~= input and not (press.input.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1)) then return end
				duelLayout.press = nil
				local p = Vector2.new(input.Position.X, input.Position.Y)
				if press.card == duelLayout.selection and (p - press.point).Magnitude <= 12 and os.clock() - press.time < 0.50
					and duelLayout.contains(press.target, p) then
					duelLayout.tryDrop(press.target)
				end
			end)
			g.Destroying:Connect(function() begin:Disconnect(); ended:Disconnect() end)
		end
		function duelLayout.dismissDetails()
			if not opts.cardOnly or reducedCardMotion or not focusFrame.Visible then closeCardCodex(); return end
			if duelLayout.detailClosing then return end
			duelLayout.detailClosing = true
			local version = duelLayout.detailVersion
			local scaleOut = TweenService:Create(focusScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.96 })
			local shadeOut = TweenService:Create(focusShade, TweenInfo.new(0.15), { BackgroundTransparency = 1 })
			scaleOut.Completed:Once(function(state)
				scaleOut:Destroy(); shadeOut:Destroy()
				if state == Enum.PlaybackState.Completed and not finished and g.Parent and version == duelLayout.detailVersion then closeCardCodex() end
				duelLayout.detailClosing = false
			end)
			shadeOut:Play()
			scaleOut:Play()
		end
		focusClose.Activated:Connect(duelLayout.dismissDetails)
		-- [다시 눌러 사용] 확대창 배경이 화면 전체를 덮어 선택한 손패를 다시 눌러도 창만 닫히고 선택이 풀렸다
		-- (Studio 카드배틀 44979385067: 두 번째 클릭 뒤 손패 10→10). 배경 클릭이 선택 카드 위면 기존 사용 흐름으로 낸다.
		focusShade.Activated:Connect(function(input)
			if not opts.cardOnly and selectedPlay and selected and selected.Parent and selected.Visible and input then
				local p = Vector2.new(input.Position.X, input.Position.Y)
				local a, size = selected.AbsolutePosition, selected.AbsoluteSize
				local inset = game:GetService("GuiService"):GetGuiInset()
				for _, q in { p, p - inset } do
					if q.X >= a.X and q.X <= a.X + size.X and q.Y >= a.Y and q.Y <= a.Y + size.Y then
						selectedPlay()
						return
					end
				end
			end
			duelLayout.dismissDetails()
		end)
		focusUse.Activated:Connect(function()
			if leaderPreviewId then
				if duelLayout.opening or playing or auto or finished or m.over or m.turn ~= "me" or m.leaderUsed.me or leaderPreviewId ~= m.leader.me or os.clock() < roundRevealUntil then return end
				Sfx.play("sfx_card_spell", 0.7, 1, "sfx_horn")
				afterAction(mine(BC.useLeader(m, "me")))
			elseif not opts.cardOnly and selectedPlay then
				selectedPlay()
			end
		end)
		showLeaderCard = function(side)
			closeCardCodex()
			showCardCodex({ leaderId = m.leader[side], leaderSide = side }, true)
		end
		focusTap.Activated:Connect(function()
			if not opts.cardOnly and selectedPlay then selectedPlay()
			elseif not opts.cardOnly then closeCardCodex() end
		end)
		render = function()
			if opts.cardOnly then
				duelLayout.handWidgets, duelLayout.drawSnapshot = {}, { me = {}, foe = {} }
				for _, side in { "me", "foe" } do
					for _, card in m.deck[side] do duelLayout.drawSnapshot[side][card] = true end
				end
			end
			boardCards, previousBoard, previousOrder = {}, {}, {}
			previousLeaders = { me = m.leaderUsed.me, foe = m.leaderUsed.foe }
			clearDropHint()
			duelLayout.resetVisual()
			selectedPlay = nil
			duelLayout.selection, duelLayout.press = nil, nil
			showCardCodex(nil)
			-- [실전 검증 표시] 판정과 무관한 읽기 전용 상태. Studio 검사가 실제 카드 사용 결과를 확인한다.
			local boardMine = 0
			for _, row in BC.ROWS do boardMine += #m.rows.me[row] end
			g:SetAttribute("CardBoardMe", boardMine)
			g:SetAttribute("CardHandMe", #m.hand.me)
			g:SetAttribute("CardTurn", tostring(m.turn))
			for _, moving in cardMotions do moving.stop() end
			table.clear(cardMotions)
			selected = nil
			for _, ch in boardFrame:GetChildren() do
				ch:Destroy()
			end
			for _, ch in handFrame:GetChildren() do
				if ch:IsA("TextButton") or ch.Name == "HandCardSlot" then ch:Destroy() end
			end
			local weather = {}
			for _, row in BC.ROWS do
				if m.weather[row] then
					table.insert(weather, "🌦️ " .. rowName(row) .. t(" 약화", " weakened"))
				end
			end
			local foeCulture = m.faction and m.faction.foe and BC.Factions[m.faction.foe]
			local myCulture = m.faction and m.faction.me and BC.Factions[m.faction.me]
			foePlate.who.Text = (if english then "Pirates" else opts.enemyName or "해적")
				.. (if foeCulture then " · " .. (if english then englishFactions[m.faction.foe] or foeCulture.name else foeCulture.name) else "")
				.. (if m.passed.foe then t(" · 멈춤", " · Passed") elseif m.turn == "foe" and not m.over then t(" · 차례", " · Turn") else "")
				.. (if m.plans and m.plans.foe.falseOrder == m.round then t(" · 후열 유인", " · Rear lure") else "")
			mePlate.who.Text = (if english then (if opts.cardOnly then "You" else "Your ship") elseif opts.cardOnly then "나" else opts.shipName or "우리 배")
				.. (if myCulture then " · " .. (if english then englishFactions[m.faction.me] or myCulture.name else myCulture.name) else "")
				.. (if m.passed.me then t(" · 멈춤", " · Passed") elseif m.turn == "me" and not m.over then t(" · 내 차례", " · Your turn") else "")
				.. (if m.plans and m.plans.me.falseOrder == m.round then t(" · 후열 유인", " · Rear lure") else "")
			if opts.cardOnly and m.roundStarter then
				for _, side in { "me", "foe" } do
					local plate = if side == "me" then mePlate else foePlate
					local first = side == m.roundStarter
					plate.who.Text = (if first then t("선공", "First") else t("후공", "Second")) .. " · " .. plate.who.Text
					if compactCards then
						-- 좁은 왼쪽 칸: 이름은 짧게(나/상대 · 선후공). 차례는 테두리 강조와 상단 띠가 알려 준다.
						plate.who.Text = (if side == "me" then t("나", "You") else t("상대", "Rival")) .. " · " .. (if first then t("선공", "1st") else t("후공", "2nd"))
							.. (if m.passed[side] then t(" · 패스", " · Pass") else "")
					end
					plate.who.TextColor3 = if first then Color3.fromRGB(255, 223, 152) else Color3.fromRGB(202, 224, 246)
					local outline = plate.plate:FindFirstChildOfClass("UIStroke")
					if outline then
						local active = m.turn == side and not m.over and not m.passed[side]
						outline.Color = if active then Color3.fromRGB(255, 221, 132) else brass
						outline.Thickness = if active then 2 else 1
					end
				end
			end
			-- [카드전] 점수판의 원형 지도자 표시 제거. 접현전만 기존 초상 유지.
			if not opts.cardOnly then
				foePlate.leader.Text = string.sub(BC.Leaders[m.leader.foe] and BC.Leaders[m.leader.foe].name or "적", 1, 3)
				mePlate.leader.Text = string.sub(BC.Leaders[m.leader.me] and BC.Leaders[m.leader.me].name or "나", 1, 3)
				-- 등록된 인물 초상이 있는 지도자는 글자 대신 얼굴을 보여 준다
				for _, pair in { { mePlate, m.leader.me }, { foePlate, m.leader.foe } } do
					local face = NEW_LEADER_ART[pair[2]]
					local img = face and AssetIds[face]
					if not img then
						face = LEADER_FACE[pair[2]]
						img = face and AssetIds[face]
					end
					local old = pair[1].leader:FindFirstChild("Face")
					if old then old:Destroy() end
					if img then
						pair[1].leader.Text = ""
						local f = Instance.new("ImageLabel")
						f.Name = "Face"
						f.Size = UDim2.fromScale(1, 1)
						f.BackgroundTransparency = 1
						f.ScaleType = Enum.ScaleType.Crop
						f.Image = "rbxassetid://" .. tostring(img)
						local fc = Instance.new("UICorner")
						fc.CornerRadius = UDim.new(1, 0)
						fc.Parent = f
						f.Parent = pair[1].leader
					end
				end
			end
			for _, side in { "foe", "me" } do
				local plate = if side == "foe" then foePlate else mePlate
				local remaining = #(m.deck and m.deck[side] or {})
				plate.deck.Text = tostring(remaining)
				if opts.cardOnly then
					for index, sheet in plate.deckSheets do
						sheet.Visible = index <= remaining
					end
				end
			end
			local myScore, foeScore = BC.total(m, "me"), BC.total(m, "foe")
			if opts.cardOnly then
				foePlate.handCount.Text = string.format("%d/%d", #m.hand.foe, BC.HAND_MAX)
				mePlate.handCount.Text = string.format("%d/%d", #m.hand.me, BC.HAND_MAX)
			else
				foePlate.total.Text, mePlate.total.Text = tostring(foeScore), tostring(myScore)
			end
			if opts.cardOnly then
				battleRound.Text = t(tostring(m.round) .. "라운드", "Round " .. tostring(m.round))
				local score = tostring(myScore) .. ":" .. tostring(foeScore)
				if displayedScore and displayedRound == m.round and displayedScore ~= score then
					if scorePulse then scorePulse:Cancel() end
					local targetScore = if myScore >= foeScore then mePlate.score else foePlate.score
					local scoreRound = m.round
					cardTimers[task.delay(0.34, function()
						cardTimers[coroutine.running()] = nil
						if finished or not g.Parent or displayedScore ~= score or m.round ~= scoreRound or not targetScore.Parent then return end
						if scorePulse then scorePulse:Cancel() end
						targetScore.TextTransparency = 0.20
						scorePulse = TweenService:Create(targetScore, TweenInfo.new(0.35), { TextTransparency = 0 })
						scorePulse:Play()
					end)] = true
				end
				displayedScore, displayedRound = score, m.round
				for index = 1, 3 do
					local back = g:FindFirstChild("RivalHandBack" .. index)
					if back then back.Visible = index <= #m.hand.foe end
				end
				battleTurn.Text = if duelLayout.opening then t("첫 손패 선택", "Opening hand") elseif os.clock() < roundRevealUntil then t("라운드 정산", "Round scoring") elseif m.over then t("종료", "Over") elseif m.turn == "me" then t("내 차례", "Your turn") else t("상대 차례", "Enemy turn")
				battleTurn.TextColor3 = if m.over then Color3.fromRGB(255, 239, 204) elseif m.turn == "me" then Color3.fromRGB(168, 232, 204) else Color3.fromRGB(255, 186, 167)
			end
			for _, pair in { { mePlate, "me", myScore, foeScore }, { foePlate, "foe", foeScore, myScore } } do
				local plate, side, own, rival = pair[1], pair[2], pair[3], pair[4]
				if plate.score then
					plate.score.Text = tostring(own)
					-- 앞선 쪽 총점은 금색, 뒤진 쪽은 흐린 양피지색 (궨트 총점 표시)
					plate.score.TextColor3 = if side == "me" then (if own > rival then Color3.fromRGB(205, 250, 233) else Color3.fromRGB(164, 221, 207))
						else (if own > rival then Color3.fromRGB(255, 218, 180) else Color3.fromRGB(239, 174, 140))
				end
				if plate.passed then plate.passed.Visible = m.passed[side] == true and not m.over end
			end
			foePlate.gems.Text = if opts.cardOnly then string.rep("◆", m.wins.foe) .. string.rep("◇", 2 - m.wins.foe)
				else string.rep("◆", 2 - m.wins.me) .. string.rep("◇", m.wins.me)
			mePlate.gems.Text = if opts.cardOnly then string.rep("◆", m.wins.me) .. string.rep("◇", 2 - m.wins.me)
				else string.rep("◆", 2 - m.wins.foe) .. string.rep("◇", m.wins.foe)
			if opts.cardOnly then
				local foeLead, meLead = BC.Leaders[m.leader.foe], BC.Leaders[m.leader.me]
				foePlate.who.Text = if english then englishLeaders[m.leader.foe] or "Rival leader" else (foeLead and foeLead.name or "상대 지도자")
				mePlate.who.Text = if english then englishLeaders[m.leader.me] or "Your leader" else (meLead and meLead.name or "내 지도자")
			end
			mePlate.gems.TextColor3 = Color3.fromRGB(120, 220, 140)
			weatherTag.Text = (if #weather > 0 then table.concat(weather, " · ") else t(string.format("%d판째", m.round), string.format("Round %d", m.round)))
				.. (if m.sea and m.sea.id ~= "calm" and not english then " · " .. m.sea.name else "")
			if m.turn == "me" and not m.over and adviceRound ~= m.round and adviceCount < 3 then
				local tip = BC.advice(m, "me")
				if tip then
					adviceRound, adviceCount = m.round, adviceCount + 1
					sayAdvice(if english then tip else string.format("%s: %s", opts.advisorName or "동료", tip), 7)
				end
			end
			-- 차례 띠: 내 차례는 초록, 적 차례는 붉은색. 안내 문구가 비어 있으면 할 일을 알려 준다.
			info.BackgroundColor3 = if m.over then Color3.fromRGB(54, 46, 38)
				elseif m.turn == "me" then Color3.fromRGB(34, 84, 52) else Color3.fromRGB(96, 42, 36)
			if info.Text == "" and not m.over then
				info.Text = if m.turn == "me" then (if opts.cardOnly then t("카드를 고르고 밝혀진 줄을 누르세요", "Choose a card, then tap its highlighted row")
					else t("내 차례 — 카드를 눌러 고르세요 (한 번 더 누르면 냅니다)", "Your turn — tap a card, tap again to play"))
					else t("해적이 생각 중…", "Pirates are thinking…")
			end
			if not opts.cardOnly then
				header.Text = if english then string.format("%s · Round %d   You %d : %d Pirates · %s",
					TITLE, m.round, BC.total(m, "me"), BC.total(m, "foe"),
					if m.over then "Battle Over" elseif m.turn == "me" then "Your Turn" else "Enemy Turn")
					else string.format("%s · %d판   우리 %d : %d 해적   ·   %s",
						TITLE, m.round, BC.total(m, "me"), BC.total(m, "foe"),
						if m.over then "전투 종료" elseif m.turn == "me" then "내 차례" else "해적 차례")
				header.Text ..= if english then string.format("   ·   Wins %d:%d   Hand %d:%d%s", m.wins.me, m.wins.foe,
					#m.hand.me, #m.hand.foe, if #weather > 0 then " · " .. table.concat(weather, ", ") else "")
					else string.format("   ·   승리 %d:%d   손패 %d:%d%s", m.wins.me, m.wins.foe,
						#m.hand.me, #m.hand.foe, if #weather > 0 then " · " .. table.concat(weather, ", ") else "")
			end
			-- 줄: 위 2줄은 상대(후열·전열), 아래 2줄은 우리(전열·후열)
			local order = { { "foe", "ranged" }, { "foe", "melee" }, { "me", "melee" }, { "me", "ranged" } }
			for k, o in order do
				local side, row = o[1], o[2]
				local rf = Instance.new("Frame")
				if opts.cardOnly then
					-- 전열 사이에는 양쪽 진영을 구분하는 중앙 통로를 둔다.
					local laneTop = ({ 0, 0.235, 0.527, 0.765 })[k]
					rf.Position = UDim2.fromScale(0, laneTop)
					rf.Size = UDim2.fromScale(1, 0.231)
				else
					rf.Position = UDim2.fromScale(0, (k - 1) / 4)
					rf.Size = UDim2.fromScale(1, 1 / 4 - 0.016)
				end
				-- [4열 고급 전장] 적은 진홍, 아군은 남청으로 표시한다. 전투 위치와 계산은 불변.
				rf.BackgroundColor3 = if opts.cardOnly then (if side == "me" then CardTheme.allied else CardTheme.rival)
					elseif side == "me" then Color3.fromRGB(18, 57, 74) else Color3.fromRGB(65, 35, 54)
				rf.BackgroundTransparency = if opts.cardOnly then 0.96 elseif cfg then 0.53 else 0.32
				rf.BorderSizePixel = 0
				rf.Parent = boardFrame
				local laneGradient = Instance.new("UIGradient")
				laneGradient.Color = if side == "me" then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(21, 68, 91)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(12, 32, 52)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(27, 58, 76)),
				}) else ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(91, 45, 60)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(43, 26, 47)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(74, 34, 53)),
				})
				laneGradient.Rotation = 0
				laneGradient.Parent = rf
				local laneStroke = frameEdge(rf, if opts.cardOnly then CardTheme.brass else Color3.fromRGB(188, 142, 79), 4)
				laneStroke.Transparency = if opts.cardOnly then 0.87 else 0.14
				laneStroke.Thickness = 1
				local laneAccent = Instance.new("Frame")
				laneAccent.Name = "SideLaneAccent"
				laneAccent.Size = UDim2.new(0, 3, 1, 0)
				laneAccent.BackgroundColor3 = if side == "me" then Color3.fromRGB(88, 170, 212) else Color3.fromRGB(214, 115, 110)
				laneAccent.BorderSizePixel = 0
				laneAccent.Visible = not opts.cardOnly
				laneAccent.Parent = rf
				if opts.cardOnly then
					local route = Instance.new("Frame")
					route.Name = "ChartRoute"
					route.Position = UDim2.new(0, 6, 1, -2)
					route.Size = UDim2.new(1, -12, 0, 1)
					route.BackgroundColor3 = CardTheme.brass
					route.BackgroundTransparency = 0.86
					route.BorderSizePixel = 0
					route.Parent = rf
				end
				if not opts.cardOnly and not compactCards then emblem(rf, rowIcons[row], UDim2.new(0, 4, 0.5, 0), UDim2.new(0, 21, 0.8, 0)) end
				local mult, adv, dis = BC.rowMatchup(m, side, row)
				local tag = label(rf, string.format("%s\n%d%s", rowName(row), BC.rowTotal(m, side, row), if adv and dis then " ▲▼" elseif adv then t(" ▲상성", " ▲Adv") elseif dis then t(" ▼불리", " ▼Dis") else "") .. (if BC.activeTactic(m.rows[side][row]) then "\n" .. BC.activeTactic(m.rows[side][row]) else ""), 13, Color3.fromRGB(246, 208, 130))
				tag.Position = if compactCards then UDim2.fromOffset(6, 0) else UDim2.fromOffset(29, 0)
				tag.Size = UDim2.new(0, if compactCards then 36 else 68, 1, 0)
				if compactCards then
					-- 줄 이름은 왼쪽, 점수는 오른쪽, 카드는 가운데에 둔다.
					tag.Text = rowName(row)
					tag.TextSize = 11
					tag.TextWrapped = true
					tag.TextTransparency = 0.08
				end
				if opts.cardOnly and not compactCards then
					tag.Text = rowName(row) .. (if BC.activeTactic(m.rows[side][row]) then "\n" .. BC.activeTactic(m.rows[side][row]) else "")
					tag.TextWrapped = true
				end
				if opts.cardOnly then
					tag.AnchorPoint = Vector2.new(1, 0.5)
					tag.Position = UDim2.new(1, if compactCards then -35 else -51, 0.5, 0)
					tag.Size = UDim2.fromOffset(if compactCards then 31 else 56, if compactCards then 15 else 20)
					tag.Text = (if m.weather[row] then "🌦️ " else "") .. rowName(row)
					tag.TextWrapped = false
				end
				tag.Visible = not opts.cardOnly
				tag.TextXAlignment = if opts.cardOnly then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
				tag.TextColor3 = if adv and not dis then Color3.fromRGB(150, 235, 150) elseif dis and not adv then Color3.fromRGB(240, 150, 130) else Color3.fromRGB(246, 208, 130)
				local cards = if opts.cardOnly then Instance.new("ScrollingFrame") else Instance.new("Frame")
				cards.Position = UDim2.fromOffset(if opts.cardOnly then 4 else 104, if opts.cardOnly then 2 else 3)
				cards.Size = UDim2.new(1, if opts.cardOnly then -8 else -108, 1, if opts.cardOnly then -4 else -6)
				if cards:IsA("ScrollingFrame") then
					cards.BorderSizePixel = 0
					cards.ScrollingDirection = Enum.ScrollingDirection.X
					cards.AutomaticCanvasSize = Enum.AutomaticSize.X
					cards.CanvasSize = UDim2.new()
					cards.ScrollBarThickness = 3
				end
				cards.BackgroundTransparency = 1
				cards.Parent = rf
				rowTargets[side][row] = cards
				local lay = Instance.new("UIListLayout")
				lay.FillDirection = Enum.FillDirection.Horizontal
				lay.Padding = UDim.new(0, if opts.cardOnly then 5 else 4)
				if opts.cardOnly then
					-- A stable leading edge makes new cards and overflow readable in the same order.
					lay.SortOrder = Enum.SortOrder.LayoutOrder
					local space = duelLayout.boardW - 8
					local fitted = math.min(boardCardWidth, duelLayout.boardH * 0.231 * portraitCardRatio)
					lay.HorizontalAlignment = if #m.rows[side][row] * (fitted + 5) <= space then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
					lay.VerticalAlignment = Enum.VerticalAlignment.Center
				end
				lay.Parent = cards
				for idx, c in m.rows[side][row] do
					local power = BC.cardPower(m, side, row, idx)
					local playedCard = chip(cards, c, 62, power, c == lastPlayed.me or c == lastPlayed.foe)
					if opts.cardOnly then
						playedCard.LayoutOrder = idx
						boardCards[c] = playedCard
						local chain = c.cause ~= nil and BC.chainActive(m, side, c)
						local states, _, status = cardStatus(c, chain)
						previousBoard[c] = { power = power, penalty = c.tacticPower or 0, blocked = c.blockedPower or 0, row = row, side = side, status = status, chain = chain, size = Vector2.zero, pos = Vector2.zero }
						table.insert(previousOrder, c)
						-- Registered art only: without a background-free sprite, keep the real state in words.
						local shown = math.min(2, #states)
						for i = 1, shown do
							local state = states[i]
							local mark = label(playedCard, state.name, 10, Color3.fromRGB(255, 243, 221), true)
							mark.Name = "CardStatus"
							mark.TextStrokeTransparency, mark.TextScaled, mark.ZIndex = 0.48, true, 11
							local slotWidth = if shown == 1 then 0.90 else 0.44
							mark.Size, mark.Position = UDim2.fromScale(slotWidth, 0.19), UDim2.fromScale(0.05 + (i - 1) * 0.46, 0.76)
							if state.symbol == "🛡️" and AssetIds["CardArt/ui_icon_shield"] then
								mark.Text = ""
								local shield = Instance.new("ImageLabel")
								shield.BackgroundTransparency, shield.ScaleType = 1, Enum.ScaleType.Fit
								shield.Image = "rbxassetid://" .. tostring(AssetIds["CardArt/ui_icon_shield"])
								shield.Size, shield.ZIndex, shield.Parent = UDim2.fromScale(1, 1), mark.ZIndex + 1, mark
							elseif state.symbol ~= "⏳" and CardSymbols.apply(mark, state.symbol, true) and not mark:FindFirstChildOfClass("ImageLabel") then
								for _, fallback in mark:GetChildren() do fallback:Destroy() end
								mark.Text = state.name
							end
						end
					end
					playedCard.Activated:Connect(function(input)
						if playing or finished or (opts.cardOnly and boardCards[c] ~= playedCard) then return end
						if opts.cardOnly and duelLayout.selection then
							local target = duelLayout.targetFor(duelLayout.selection)
							if target == rf or target == boardFrame then
								-- Pointer gesture is handled by the shared lane input; controller activation needs no drag.
								if input and input.UserInputType == Enum.UserInputType.Gamepad1 then duelLayout.tryDrop(target) end
								return
							end
						end
						closeCardCodex()
						showCardCodex(c, true, power, side)
					end)
				end
			end
			-- 손패 (내 차례에는 카드마다 '추천 수' 점수 변화를 보여 준다)
			local hints, bestHint = {}, nil
			if not opts.cardOnly and m.turn == "me" and not m.over then
				hints, bestHint = BC.hint(m, "me")
			end
			local shownHand = m.hand.me
			if opts.cardOnly and duelLayout.handVisualOrder then
				local order = {}
				for _, card in duelLayout.handVisualOrder do if table.find(m.hand.me, card) then table.insert(order, card) end end
				for _, card in m.hand.me do if not table.find(order, card) then table.insert(order, card) end end
				duelLayout.handVisualOrder = order
				shownHand = order
			end
			for displayIndex, c in shownHand do
				local i = if shownHand == m.hand.me then displayIndex else table.find(m.hand.me, c)
				local b = Instance.new("TextButton")
				local handInset = handPadding.PaddingTop.Offset + handPadding.PaddingBottom.Offset + handFrame.ScrollBarThickness
				local trayHeight = if handFrame.AbsoluteSize.Y > 0 then handFrame.AbsoluteSize.Y
					else cardViewport.Y * handFrame.Size.Y.Scale + handFrame.Size.Y.Offset
				-- Fit a whole hand when the screen permits readable cards; tiny screens still scroll without overlap.
				local availableHeight = math.max(51, math.floor(trayHeight - handInset - 3))
				local idealWidth = math.clamp(math.floor(availableHeight * portraitCardRatio), 44, 190)
				local visibleCount = math.max(1, #shownHand)
				local fitWidth = math.floor((duelLayout.handWidth - 8 - (visibleCount - 1) * 5) / visibleCount)
				local fittedWidth = if opts.cardOnly then math.min(idealWidth, math.max(44, fitWidth)) else idealWidth
				local handHeight = math.floor(fittedWidth / portraitCardRatio)
				b.Size = if opts.cardOnly then UDim2.fromOffset(fittedWidth, handHeight)
					else UDim2.new(0, 140, 1, if compactCards then -3 else -10)
				local cardRatio = Instance.new("UIAspectRatioConstraint")
				cardRatio.AspectRatio = if opts.cardOnly then portraitCardRatio else 0.69
				cardRatio.DominantAxis = Enum.DominantAxis.Height
				if opts.cardOnly then cardRatio.AspectType = Enum.AspectType.FitWithinMaxSize end
				cardRatio.Parent = b
				b.LayoutOrder = displayIndex
				local regionId = if type(c.id) == "string" then BC.cardRegionPrefix(c.id) else nil
				local regionDeck = if regionId then CARD_DECK[regionId] else nil
				b.BackgroundColor3 = if c.hero then Color3.fromRGB(107, 72, 40)
					elseif c.special then Color3.fromRGB(66, 75, 76) else Color3.fromRGB(78, 58, 39)
				b.TextColor3 = Color3.fromRGB(250, 236, 200)
				b.Font = Enum.Font.GothamBold
				b.TextScaled = true
				b.BorderSizePixel = 0
				b.BackgroundTransparency = if m.turn == "me" then 0 else 0.5
				local sub = if c.special then cardDescription(c) else rowName(c.row) .. (if c.ability then " · " .. (if english then englishAbilities[c.ability] or "" else ABIL[c.ability] or "") else "")
				b.Text = ""
				local art = Instance.new("Frame")
				art.Name = "Artwork"
				art.Archivable = opts.cardOnly == true
				art.Position = UDim2.fromOffset(3, 3)
				art.Size = if opts.cardOnly then UDim2.new(1, -6, 1, -6) else UDim2.new(1, -6, 0.69, -3)
				art.BackgroundColor3 = Color3.fromRGB(88, 67, 46)
				art.BorderSizePixel = 0
				art.ClipsDescendants = true
				art.Parent = b
				frameEdge(art, if c.hero then Color3.fromRGB(231, 188, 104) elseif regionDeck then regionDeck.color else Color3.fromRGB(153, 115, 70), 3)
				if regionDeck and not opts.cardOnly then
					local origin = label(b, if english then regionDeck.en else regionDeck.ko, 10, Color3.fromRGB(255, 248, 222), true)
					origin.Name = "CardDeckOrigin"
					origin.Position = UDim2.fromScale(0.57, 0.56)
					origin.Size = UDim2.fromScale(0.4, 0.1)
					origin.BackgroundColor3 = regionDeck.color
					origin.BackgroundTransparency = 0.24
					origin.TextScaled = true
					origin.TextXAlignment = Enum.TextXAlignment.Center
					origin.ZIndex = 8
				end
				local kindText = if c.category then (if english then englishCategories[c.category] or c.category else c.category)
					elseif c.special then t("전술", "Tactic") elseif c.hero then t("영웅", "Hero")
					elseif c.ability then (if english then englishAbilities[c.ability] or "" else ABIL[c.ability] or "")
					else rowName(c.row)
				if not opts.cardOnly then
					local kindLabel = label(b, kindText, 10, if c.hero then Color3.fromRGB(255, 226, 143) else Color3.fromRGB(238, 220, 180), true)
					kindLabel.Position = UDim2.fromScale(0.48, 0.03)
					kindLabel.Size = UDim2.fromScale(0.48, 0.14)
					kindLabel.TextXAlignment = Enum.TextXAlignment.Right
					kindLabel.TextStrokeTransparency = 1
					kindLabel.ZIndex = 8
				end
				-- 정보부는 낡은 양피지 띠, 그림부는 움직이는 판화로 분리한다.
				local parchmentBand = Instance.new("Frame")
				parchmentBand.Name = "ParchmentCaption"
				parchmentBand.Position = UDim2.fromScale(0.025, if opts.cardOnly then 0.76 else 0.69)
				parchmentBand.Size = UDim2.fromScale(0.95, if opts.cardOnly then 0.22 else 0.29)
				parchmentBand.BackgroundColor3 = if c.hero then Color3.fromRGB(243, 215, 153) else paper
				parchmentBand.BorderSizePixel = 0
				parchmentBand.Visible = not opts.cardOnly
				parchmentBand.Parent = b
				frameEdge(parchmentBand, brass, 3)
				local image = Instance.new("ImageLabel")
				image.AnchorPoint = Vector2.new(0.5, 0.5)
				image.Position = UDim2.fromScale(0.5, 0.5)
				image.Size = UDim2.fromScale(0.92, 0.92)
				image.BackgroundTransparency = 1
				image.ScaleType = Enum.ScaleType.Fit
				local artKey, unavailable = (if opts.cardOnly then cardArtworkKey else encounterArtworkKey)(c)
				duelLayout.bindArtwork(image, artKey, unavailable)
				image.ImageColor3 = if type(c.id) == "string" and AssetIds["CardArt/" .. c.id] then Color3.new(1, 1, 1) else Color3.fromRGB(236, 214, 175)
				image.Parent = art
				local handFrameId = regionId and REGION_FRAME[regionId] and AssetIds[REGION_FRAME[regionId]]
				local powerFrameId = if opts.cardOnly and regionId == "eu" and not c.special and type(c.power) == "number"
					then AssetIds["CardArt/ui_frame_power_europe"] else nil
				if opts.cardOnly then cardRegionBorder(b, "HandCardRegionFrame", powerFrameId or handFrameId, regionId == "lo", 3) end
				if CARD_ART_MOTION and not opts.cardOnly then table.insert(cardMotions, animateCardArt(art, image, c)) end
				local caption = label(b, cardName(c), 16, ink, true)
				caption.Position = UDim2.fromScale(if opts.cardOnly then 0.04 else 0.25, if opts.cardOnly then 0.765 else 0.70)
				caption.Size = if opts.cardOnly then UDim2.fromScale(0.92, 0.12) else UDim2.fromScale(0.71, 0.27)
				caption.TextScaled = true
				caption.TextStrokeTransparency = 1
				caption.Font = Enum.Font.Antique
				caption.Visible = not opts.cardOnly
				local iconKey = if c.special then "Menu/cc0_book" elseif c.ability == "spy" then "Menu/explore" else rowIcons[c.row]
				if not opts.cardOnly then emblem(b, iconKey, UDim2.fromScale(0.035, 0.83), UDim2.fromScale(0.20, 0.22)) end
				local power = label(b, if c.special then "◆" else tostring(c.power or ""), 13, ink, true)
				power.Position = UDim2.fromOffset(5, 5)
				power.Size = UDim2.fromOffset(21, 20)
				power.BackgroundColor3 = paper
				power.BackgroundTransparency = 0
				power.TextStrokeTransparency = 1
				power.ZIndex = 4
				frameEdge(power, brass, 5)
				if opts.cardOnly then
					power.Visible = not c.special and type(c.power) == "number"
					power.Position = UDim2.fromScale(0.05, 0.04)
					power.Size = UDim2.fromScale(0.33, 0.23)
					power.TextScaled = true
					local sizeLimit = Instance.new("UITextSizeConstraint")
					sizeLimit.MaxTextSize = handPowerTextSize
					sizeLimit.Parent = power
					power.Font, power.TextColor3 = Enum.Font.GothamBlack, CardTheme.cream
					power.BackgroundColor3 = Color3.fromRGB(18, 30, 33)
					power:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, 3)
					framePower(power, powerFrameId ~= nil)
				end
				if hints[i] then
					local g = hints[i]
					local tipLabel = label(b, string.format("%s%d", if g >= 0 then "+" else "", g), 13, if g > 0 then Color3.fromRGB(150, 235, 150) elseif g < 0 then Color3.fromRGB(240, 150, 130) else Color3.fromRGB(230, 220, 200), true)
					tipLabel.AnchorPoint = Vector2.new(1, 0)
					tipLabel.Position = UDim2.new(1, -4, 0, 5)
					tipLabel.Size = if opts.cardOnly then UDim2.new(0.40, 0, 0, 18)
						else UDim2.fromOffset(if i == bestHint then 40 else 28, 20)
					tipLabel.Text = (if i == bestHint and not opts.cardOnly then t("추천 ", "Best ") else "") .. tipLabel.Text
					tipLabel.TextScaled = opts.cardOnly == true
					tipLabel.TextStrokeTransparency = 1
					tipLabel.BackgroundColor3 = if opts.cardOnly and i == bestHint then Color3.fromRGB(46, 72, 51)
						else Color3.fromRGB(34, 28, 22)
					tipLabel.BackgroundTransparency = 0.2
					tipLabel.ZIndex = 8
				end
				if opts.cardOnly then
					local slot = Instance.new("Frame")
					slot.Name, slot.LayoutOrder = "HandCardSlot", displayIndex
					slot.Size, slot.BackgroundTransparency, slot.Parent = b.Size, 1, handFrame
					b.AnchorPoint, b.Position, b.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 1)
					b.Parent = slot
					duelLayout.handWidgets[c] = b
				else
					b.Parent = handFrame
				end
				b:SetAttribute("HandIdx", i)
				local lift = Instance.new("UIScale")
				lift.Name = "SelectedCardScale"
				lift.Parent = b
				local edge = frameEdge(b, if c.hero then Color3.fromRGB(243, 206, 118) else brass, 6)
				b:SetAttribute("RestRim", edge.Color)

				local function playChosenCard()
					if duelLayout.opening or playing or auto or finished or m.turn ~= "me" or m.over or selected ~= b or not b.Parent
						or m.hand.me[i] ~= c or os.clock() < roundRevealUntil then return end
					duelLayout.selection, duelLayout.press = nil, nil
					if reducedCardMotion then
						showCardCodex(nil)
						afterAction(mine(BC.play(m, "me", i)))
						return
					end
					playing = true
					showCardCodex(nil)
					local side = if c.ability == "spy" or c.ability == "defect" or c.ability == "feigned" then "foe" else "me"
					local target = if c.special then boardFrame else rowTargets[side][BC.lane(c)]
					local flight = b:Clone()
					flight.Active = false
					flight.SelectedCardScale.Scale = 1
					flight.Interactable = false
					flight.AnchorPoint = Vector2.new(0.5, 0.5)
					flight.Size = UDim2.fromOffset(b.AbsoluteSize.X, b.AbsoluteSize.Y)
					local start = b.AbsolutePosition + b.AbsoluteSize / 2 - bg.AbsolutePosition
					local rowWidth = if opts.cardOnly then math.min(boardCardWidth, target.AbsoluteSize.Y * portraitCardRatio) else 62
					local canvasOffset = if target:IsA("ScrollingFrame") then target.CanvasPosition.X else 0
					local placed = if c.special then 0 else #m.rows[side][BC.lane(c)]
					local centerInset = if opts.cardOnly and not c.special
						then math.max(0, (target.AbsoluteSize.X - (placed + 1) * rowWidth - placed * 5) / 2) else 0
					local finishAt = target.AbsolutePosition - bg.AbsolutePosition + Vector2.new(
						if c.special then target.AbsoluteSize.X / 2 else math.clamp(centerInset + rowWidth / 2 + (rowWidth + (if opts.cardOnly then 5 else 4)) * placed - canvasOffset, 0, target.AbsoluteSize.X),
						target.AbsoluteSize.Y / 2
					)
					flight.Position = UDim2.fromOffset(start.X, start.Y)
					flight.ZIndex = 20
					flight.Parent = bg
					art.Parent = flight
					b.Visible = false
					local flightTween = TweenService:Create(flight, TweenInfo.new(0.34, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
						Position = UDim2.fromOffset(finishAt.X, finishAt.Y),
						Size = UDim2.fromOffset(if c.special then 76 else rowWidth, if opts.cardOnly and not c.special then rowWidth / portraitCardRatio else math.min(b.AbsoluteSize.Y, target.AbsoluteSize.Y)),
						Rotation = 0,
					})
					activeFlightTween = flightTween
					flightTween:Play()
					local playbackState = flightTween.Completed:Wait()
					if activeFlightTween == flightTween then activeFlightTween = nil end
					flightTween:Destroy()
					playing = false
					if playbackState ~= Enum.PlaybackState.Completed or finished or not g.Parent then return end
					art.Parent = b
					flight:Destroy()
					b.Visible = true
					afterAction(mine(BC.play(m, "me", i)))
				end
				-- [카드 터치] 사용할 수 없는 상태는 이유를 보여 준다. 판정은 기존 BC.play만 사용한다.
				local function blockedReason()
					if duelLayout.opening then return t("첫 손패 선택 중", "Opening hand selection") end
					if os.clock() < roundRevealUntil then return t("라운드 정산 중", "Round scoring") end
					if finished or m.over then return t("대전이 끝났습니다", "The duel is over") end
					if m.passed.me then return t("이미 패스했습니다", "You already passed") end
					if m.turn ~= "me" then return t("상대 차례입니다 · 잠시 기다리세요", "Opponent's turn · please wait") end
					if auto then return t("자동 진행 중에는 카드를 낼 수 없습니다", "Auto play is on") end
					if playing then return t("카드를 내는 중입니다", "Playing a card") end
					return nil
				end
				local function selectCard()
					duelLayout.resetVisual()
					b:SetAttribute("ArtFocused", true)
					Sfx.play("sfx_ui_select", 0.5, 1, "sfx_click")
					clearDropHint()
					duelLayout.press = nil
					if opts.cardOnly then
						duelLayout.selection = c
						selectionForecast(c)
					else
						showCardCodex(c)
					end
					dropHint(c)
					selected = b
					selectedPlay = playChosenCard
					edge.Color = Color3.fromRGB(255, 215, 126)
					local goal = { Rotation = if opts.cardOnly then 0 else -4 }
					if opts.cardOnly then
						goal.Position = UDim2.new(0.5, 0, 1, -duelLayout.handLift)
					end
					if reducedCardMotion then
						b.Rotation = goal.Rotation
						if goal.Position then b.Position = goal.Position end
					else
						if duelLayout.liftTween then duelLayout.liftTween:Cancel(); duelLayout.liftTween:Destroy() end
						duelLayout.liftTween = TweenService:Create(b, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
						duelLayout.liftTween:Play()
					end
					info.Text = cardName(c) .. " · " .. CardTheme.cardLine(c, if c.special then nil else BC.lane(c), c.power, english)
				end
				-- [드래그 클릭 억제] 예약 스레드 없이 기존 0.25초 유효시간을 유지한다.
				local dragSuppressUntil = 0
				local inspectPressAt
				b.Activated:Connect(function()
					local since = inspectPressAt
					inspectPressAt = nil
					if os.clock() < dragSuppressUntil then dragSuppressUntil = 0 return end
					if opts.cardOnly and since and os.clock() - since >= 0.50 and not playing and not finished and b.Parent then
						closeCardCodex()
						showCardCodex(c, true)
						return
					end
					local reason = blockedReason()
					if reason then info.Text = reason return end
					if selected ~= b then
						selectCard()
						return
					end
					if opts.cardOnly then closeCardCodex() else playChosenCard() end
				end)
				-- [끌어서 놓기] 위로 끌면 카드가 손가락을 따라오고, 놓일 줄이 강조된다.
				-- 맞는 줄에 놓으면 기존 사용 흐름(playChosenCard)을 그대로 호출, 아니면 손패로 돌아간다.
				-- 가로 끌기는 손패 스크롤로 남겨 두어 기존 넘기기와 충돌하지 않는다.
				local dragInput, dragStart, ghost, dragConns = nil, nil, nil, {}
				local function endDrag(pos)
					for _, cn in dragConns do cn:Disconnect() end
					table.clear(dragConns)
					local flightGhost = ghost
					ghost, dragInput, dragStart = nil, nil, nil
					-- 카드가 제거되는 경우 연결과 복제본만 정리한다.
					if not pos or not flightGhost or not b.Parent or finished or not g.Parent then
						if flightGhost then flightGhost:Destroy() end
						return
					end
					b.Visible = true
					dragSuppressUntil = os.clock() + 0.25
					local target = duelLayout.targetFor(c)
					local reason = blockedReason()
					if duelLayout.contains(target, pos) and not reason then
						flightGhost:Destroy()
						if selected ~= b then selectCard() end
						if opts.cardOnly then duelLayout.tryDrop(target) else playChosenCard() end
					else
						if opts.cardOnly then closeCardCodex() end
						if opts.cardOnly and not reducedCardMotion then
							local size = b.AbsoluteSize
							b.Visible = false
							duelLayout.moveCardVisual(flightGhost, pos - bg.AbsolutePosition,
								b.AbsolutePosition + size / 2 - bg.AbsolutePosition, size, size, 0.23, function()
									if b.Parent then b.Visible = true end
								end)
						else
							flightGhost:Destroy()
						end
						info.Text = reason or t("놓을 수 있는 줄이 아닙니다 · 카드는 손패로 돌아왔습니다", "Not a valid row · card returned to hand")
						if opts.cardOnly then sayAdvice(info.Text, 2, true) end
					end
				end
				b.InputBegan:Connect(function(input)
					if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
					inspectPressAt = os.clock()
					if dragInput or blockedReason() then return end
					dragInput, dragStart = input, input.Position
					table.insert(dragConns, UIS.InputChanged:Connect(function(move)
						if not dragInput then return end
						if finished or not g.Parent or not b.Parent then endDrag(nil); return end
						local sameTouch = move == dragInput or (dragInput.UserInputType == Enum.UserInputType.MouseButton1
							and move.UserInputType == Enum.UserInputType.MouseMovement)
						if not sameTouch then return end
						local delta = move.Position - dragStart
						if not ghost then
							-- 위로 18px 이상, 세로 이동이 우세할 때만 끌기로 본다.
							if delta.Y > -18 or math.abs(delta.Y) < math.abs(delta.X) or blockedReason() then return end
							if selected ~= b then selectCard() end
							ghost = b:Clone()
							ghost.Name = "DragGhost"
							ghost.Active, ghost.Interactable = false, false
							ghost.AnchorPoint = Vector2.new(0.5, 0.5)
							ghost.Size = UDim2.fromOffset(b.AbsoluteSize.X, b.AbsoluteSize.Y)
							ghost.Rotation = 0
							ghost.ZIndex = 25
							ghost.Parent = bg
							b.Visible = false
						end
						local at = Vector2.new(move.Position.X, move.Position.Y) - bg.AbsolutePosition
						local position = UDim2.fromOffset(at.X, at.Y)
						if ghost.Position ~= position then ghost.Position = position end
					end))
					table.insert(dragConns, UIS.InputEnded:Connect(function(done)
						if done == dragInput or (dragInput and dragInput.UserInputType == Enum.UserInputType.MouseButton1
							and done.UserInputType == Enum.UserInputType.MouseButton1) then
							endDrag(Vector2.new(done.Position.X, done.Position.Y))
						end
					end))
				end)
				b.Destroying:Connect(function() endDrag(nil) end)
			end
			-- 부채꼴 손패: 가운데 카드는 곧게, 가장자리로 갈수록 기울인다
			do
				local cards = {}
				for _, ch in handFrame:GetChildren() do
					local button = if ch:IsA("TextButton") then ch elseif ch.Name == "HandCardSlot" then ch:FindFirstChildOfClass("TextButton") else nil
					if button then table.insert(cards, button) end
				end
				if opts.cardOnly then
					local naturalWidth, minWidth = 0, math.huge
					for _, card in cards do
						local width = card.Parent.Size.X.Offset
						naturalWidth += width
						minWidth = math.min(minWidth, width)
					end
					local viewWidth = duelLayout.handWidth - handPadding.PaddingLeft.Offset
					local gap = 5
					-- Never cover an adjacent card's power or crop its portrait with negative overlap.
					handLay.Padding = UDim.new(0, gap)
					handLay.HorizontalAlignment = if naturalWidth + math.max(0, #cards - 1) * gap <= viewWidth
						then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
				end
				table.sort(cards, function(a, b2) return a.LayoutOrder < b2.LayoutOrder end)
				local mid = (#cards + 1) / 2
				for idx, ch in cards do
					if ch ~= selected then
						ch.Rotation = if opts.cardOnly then 0 else math.clamp((idx - mid) * 2.2, -9, 9)
						if opts.cardOnly then ch:SetAttribute("RestAngle", ch.Rotation) end
					end
				end
			end
			passBtn.BackgroundTransparency = if m.turn == "me" then 0 else 0.5
			if opts.cardOnly then
				local roundArt = passBtn:FindFirstChild("ApprovedRoundPassArtwork")
				local canPass = not duelLayout.opening and m.turn == "me" and not m.over and not m.passed.me and not auto and os.clock() >= roundRevealUntil
				passBtn.Interactable = canPass
				if roundArt then
					passBtn.BackgroundTransparency = 1
					roundArt.ImageTransparency = if canPass then 0 else 0.43
				else
					local rim = passBtn:FindFirstChildOfClass("UIStroke")
					if rim then rim.Transparency = if canPass then 0.08 else 0.60 end
				end
				if not canPass then passArmedAt = -math.huge end
				passBtn.Caption.Text = if canPass and os.clock() - passArmedAt <= 2.5 then t("패스 확인", "Confirm pass") else t("패스", "Pass")
				passBtn.Caption.TextColor3 = if canPass then Color3.fromRGB(255, 236, 190) else Color3.fromRGB(163, 162, 155)
			end
			do
				local left = if (m.played.me or 0) == 0 then (m.mulligan and m.mulligan.me or 0) else 0
				mullBtn.Caption.Text = if left > 0 then t(string.format("손패 교체 (%d)", left), string.format("Swap Card (%d)", left)) else t("손패 교체 (끝)", "Swap Card (done)")
				mullBtn.BackgroundTransparency = if left > 0 then 0 else 0.6
				if opts.cardOnly then mullBtn.Visible = not duelLayout.opening and left > 0 and m.turn == "me" and not m.over and not auto end
			end
			leaderBtn.Caption.Text = if opts.cardOnly then
				(if m.leaderUsed.me then t("지도자 카드 (사용함)", "Leader Card (Used)")
				else t("지도자 카드 · ", "Leader Card · ") .. (if english then englishLeaders[m.leader.me] or "" else BC.Leaders[m.leader.me].name))
				elseif m.leaderUsed.me then t("지도자 (사용함)", "Leader (Used)")
				else t("지도자: ", "Leader: ") .. (if english then englishLeaders[m.leader.me] or "" else BC.Leaders[m.leader.me].name)
			leaderBtn.BackgroundTransparency = if opts.cardOnly then 1 elseif m.leaderUsed.me then 0.6 else 0
			if leaderPortrait then
				leaderBtn.Caption.Text = if english then englishLeaders[m.leader.me] or "Leader" else BC.Leaders[m.leader.me].name
				leaderPortrait.ImageColor3 = if m.leaderUsed.me then Color3.fromRGB(165, 165, 165) else Color3.new(1, 1, 1)
			end
			if foePortrait then
				foePortrait.ImageColor3 = if m.leaderUsed.foe then Color3.fromRGB(165, 165, 165) else Color3.new(1, 1, 1)
			end
		end
		render()
		if duelLayout.opening then
			local function ready(visualOrder)
				if finished or not g.Parent or not duelLayout.opening then return end
				duelLayout.opening, duelLayout.handVisualOrder = false, visualOrder
				duelLayout.openingMenuLayer(false)
				g:SetAttribute("CardOpeningHand", nil)
				render()
			end
			g:SetAttribute("CardOpeningHand", true)
			duelLayout.openingMenuLayer(true)
			local presented, why = pcall(function()
				local source = script.Parent:FindFirstChild("CardBattleOpening")
				if not source or not source:IsA("ModuleScript") then error("Opening hand presenter unavailable") end
				local opening = require(source)
				opening.show({
					platform = { TweenService = TweenService, TweenInfo = TweenInfo, Instance = Instance, Enum = Enum, task = task,
						UDim = UDim, UDim2 = UDim2, Vector2 = Vector2, Color3 = Color3, ColorSequence = ColorSequence },
					parent = g, viewport = cardViewport, assets = AssetIds, t = t, round = m.round,
					hand = m.hand.me, cardName = cardName, reduced = reducedCardMotion,
					makeCard = function(parent, card) return chip(parent, card, 100, card.power, false) end,
					remaining = function() return (m.mulligan and m.mulligan.me) or 0 end,
					canSwap = function() return not finished and not m.over and #m.deck.me > 0 and duelLayout.opening end,
					deckCenter = function(overlay)
						local pile = g:FindFirstChild("AlliedDrawPile")
						return if pile then pile.AbsolutePosition + Vector2.new(duelLayout.pileW / 2, pile.AbsoluteSize.Y / 2) - overlay.AbsolutePosition
							else Vector2.new(overlay.AbsoluteSize.X * 0.92, overlay.AbsoluteSize.Y * 0.83)
					end,
					swap = function(original)
						if not duelLayout.opening or finished or not g.Parent then return nil end
						local index = table.find(m.hand.me, original)
						if not index then return nil end
						local ok, _, _, action = BC.mulligan(m, "me", index)
						if not ok or not action then return nil end
						action[3] = "opening"
						table.insert(actions, action)
						Sfx.play("sfx_card_deal", 0.55, 0.98, "sfx_book_turn")
						return m.hand.me[#m.hand.me]
					end,
					ready = ready,
				})
			end)
			if not presented then
				warn("[MareEssentia] 카드 첫 손패 연출을 건너뜁니다", why)
				local partial = g:FindFirstChild("MareOpeningHand")
				if partial then partial:Destroy() end
				ready(nil) -- Never submit or alter the match; the real hand and turn already exist.
			end
		end
		info.Text = if english then string.format("Row advantage: Melee > Cannon > Ranged > Melee. Leader: %s",
			englishLeaders[m.leader.me] or "Command")
			else string.format("전열(근접)·후열(사격·포), 한 판 5장. 지도자: %s (%s)", BC.Leaders[m.leader.me].name, BC.Leaders[m.leader.me].text)

		if cfg and cfg.book and cfg.book.practice then
			local names = {}
			for _, id in (BC.PracticeOpening[m.faction] or {}) do
				local card = BC.Units[id] or BC.Specials[id]
				if card then table.insert(names, cardName(card)) end
			end
			if #names > 0 then info.Text = t("연습전 첫 손패 조합 · ", "Practice opening combo · ") .. table.concat(names, " → ") end
		end

		cardAiThread = task.spawn(function()
			while duelLayout.opening and not finished and g.Parent do task.wait(0.10) end
			if finished or not g.Parent then cardAiThread = nil; return end
			task.wait(1.0)
			local guard = 0 -- 실제로 낸 수만 센다 (생각하는 시간은 세지 않는다: 예전엔 60초가 지나면 판이 갑자기 끝났다)
			-- 연습전은 시간제한 없음. 그 밖의 대결은 한 판 10분을 넘기면 "물러남"으로 끝낸다.
			local deadline = if opts.enemyName == "연습전" then math.huge else os.clock() + 600
			while not m.over and not finished and g.Parent and guard < 400 and os.clock() < deadline do
				if playing or os.clock() < roundRevealUntil then
					task.wait(0.1)
				elseif m.turn == "foe" then
					task.wait(0.9)
					if finished or not g.Parent then break end
					if playing or m.turn ~= "foe" or m.over or os.clock() < roundRevealUntil then continue end
					local ok, msg, res, _, playedCard = BC.ai(m, "foe")
					guard += 1
					if ok then
						afterAction(ok, if english then "Pirates" else "해적: " .. (msg or ""), res, playedCard, "foe")
					end
				elseif auto then
					task.wait(0.5)
					if finished or not g.Parent then break end
					if not auto or playing or m.turn ~= "me" or m.over or os.clock() < roundRevealUntil then continue end
					local ok, msg, res, act, playedCard = BC.ai(m, "me")
					guard += 1
					if ok then
						mine(ok, msg, res, act, playedCard)
						afterAction(ok, msg, res, playedCard, "me")
					end
				else
					task.wait(0.1)
				end
			end
			if finished or not g.Parent then
				cardAiThread = nil
				return
			end
			local wonMatch = m.winner == "me"
			if wonMatch then Sfx.play("sfx_quest_reward", 0.7, 1, "sfx_fanfare")
			elseif m.winner == "foe" then Sfx.play("sfx_naval_sink", 0.6, 1, "sfx_hit") end
			flair += m.wins.me * 40 + (if wonMatch then 110 else 0)
			if cfg then
				info.Text = if wonMatch then t("카드 대결에서 이겼다! 전투 승리!", "You won the card battle!")
					elseif m.winner == "foe" then t("카드 대결에서 졌다...", "You lost the card battle.")
					else t("승부가 나지 않았다.", "The battle ended in a draw.")
			else
				info.Text = if wonMatch then t("갑판을 제압했다!", "You seized the deck!")
					elseif m.winner == "foe" then t("갑판에서 밀렸다...", "Your crew was pushed back.")
					else t("승부가 나지 않았다.", "The battle ended in a draw.")
			end
			task.wait(1.8)
			if finished or not g.Parent then return end
			if not opts.cardOnly then
				TweenService:Create(bg, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
				task.wait(0.5)
			end
			if finished or not g.Parent then return end
			cardAiThread = nil
			g:Destroy()
			boardingOn = false
			onEnd(m, actions)
		end)
	end

	-- 실시간 위험 원은 기존에 피해를 판정하는 바로 그 범위를 표시한다.
	-- 과거 전투 재현과 보스 환영은 원래 경고/기록을 유지하며 반격을 열지 않는다.
	local function warnRing(center, onLand, bossRadius, decoy)
		local readable = RT and rt and onLand ~= nil and not decoy
		local diameter = if readable then NavalFeel.radius(bossRadius, os.clock() < skillUntil.evade) * 2
			elseif bossRadius then bossRadius * 2 else 26
		local ring = part(folder, Vector3.new(0.4, diameter, diameter), CFrame.new(ORIGIN + center + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(235, 60, 50), Enum.Material.Neon, Enum.PartType.Cylinder)
		ring.Transparency = 0.45
		local t0, startPosition = os.clock(), me.pos
		local threat = if readable and not opts.isBoss then NavalFeel.beginWarning(rt.feel, t0) else nil
		if hasParty and opts.advisorName and readable and onLand and not decoy and not cardBusy and not rt.ended and phase == "duel"
			and (me.pos - center).Magnitude <= diameter * 0.5 then
			navalSay("incoming", "붉은 원 밖으로 벗어나요!", t0)
		end
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local k = (os.clock() - t0) / 0.9
			if k >= 1 or finished or not folder.Parent or not ring.Parent then
				conn:Disconnect()
				conns[conn] = nil
				if ring.Parent then ring:Destroy() end
				return
			end
			if readable then
				-- Show the exact radius, even while the existing evade skill alters it.
				local width = NavalFeel.radius(bossRadius, os.clock() < skillUntil.evade) * 2
				if width ~= diameter then
					diameter = width
					ring.Size = Vector3.new(0.4, width, width)
				end
				ring.Transparency = 0.64 - k * 0.26
			else
				ring.Transparency = 0.45 + k * 0.5
				ring.Size = if bossRadius then Vector3.new(0.4, diameter, diameter) else Vector3.new(0.4, 26 - k * 8, 26 - k * 8)
			end
		end)
		conns[conn] = conn
		local timer = task.delay(0.9, function()
			conns[coroutine.running()] = nil
			if finished or not folder.Parent then
				return
			end
			if decoy then return end -- 환영은 피해와 회피 점수를 모두 발생시키지 않는다.
			local radius = NavalFeel.radius(bossRadius, os.clock() < skillUntil.evade)
			local missed = (me.pos - center).Magnitude > radius
			if onLand then
				onLand(not missed)
			end
			if threat and not rt.ended and phase == "duel" then
				NavalFeel.resolveWarning(rt.feel, threat, os.clock(), not missed, (me.pos - startPosition).Magnitude)
			end
			if missed then
				dodged += 1
				combo += 1
				flair += 10 + combo * 2
				Sfx.play("sfx_skill_evade", 0.35, 1.15 + math.min(combo, 8) * 0.035, "sfx_click")
			else
				combo = 0
			end
		end)
		conns[timer] = timer
	end
	-- [해전 이펙트] 연기·파편·불꽃·물기둥·항적을 한 목록으로 관리한다 (함수 안 지역 변수 수를 아끼려고 한 표에 모음)
	-- [전투 맵 아이템] 등록된 물병·기뢰·폭발통 원본만 이 장면에 배치한다.
	local FX = { wakeAt = {}, dmgAt = {}, fireStates = {}, boardZoom = 0, cam = nil,
		sink = nil, outcomeReason = nil, items = {}, itemSerial = 0, nextItemAt = os.clock() + 6,
		burstTimers = {}, burstPool = {}, effectTimers = {} }
	-- 지형에 붙인 순간 입자는 장면 폴더의 자손이 아니므로 종료 시 직접 해제한다.
	folder.Destroying:Connect(function()
		for anchor, timer in FX.burstTimers do
			task.cancel(timer)
			anchor:Destroy()
		end
		table.clear(FX.burstTimers)
		for _, node in FX.burstPool do node.anchor:Destroy() end
		table.clear(FX.burstPool)
		for _, timer in FX.effectTimers do task.cancel(timer) end
		table.clear(FX.effectTimers)
		-- [종전 상태 해제] 기존 카메라 보간과 침몰 연출의 참조만 정리한다.
		FX.cam, FX.sink = nil, nil
	end)
	local C_SMOKE, C_DARK, C_WATER = Color3.fromRGB(215, 215, 220), Color3.fromRGB(62, 62, 68), Color3.fromRGB(200, 232, 245)
	-- [해상전투 이펙트] 임의 원통·구·사각 파편과 매 프레임 크기 변경을 폐기한다.
	-- 기존 ParticleEmitter/Attachment를 사용하며 포탄·판정·함선 모델은 건드리지 않는다.
	-- 연기 덩어리 n개 (dark = 불탄 검은 연기)
	function FX.smoke(pos, n, scale, dark)
		-- [연기 재질] 불투명 공 대신 기존 파티클 재사용. 모바일 배출량 상한 유지.
		FX.burst(pos, nil, {
			{ tex = "smoke", c0 = if dark then C_DARK else C_SMOKE, c1 = C_SMOKE,
				s0 = scale * 1.8, s1 = scale * 5, life = 2.4,
				v0 = 5, v1 = 12, spread = 48, n = if MOBILE_VFX then math.min(n + 1, 5) else n * 3,
				a0 = if dark then 0.28 else 0.38, acc = Vector3.new(0, 6, 0), drag = 1.3 },
		})
	end
	-- 나무 파편과 불똥
	function FX.splinters(pos, n)
		-- [선체 파손] 나무 상자 조각을 생성하지 않고 짧은 황갈색 가시 불티가 비산한다.
		local count = math.clamp(n, 1, if MOBILE_VFX then 6 else 18)
		local sizeGain = NavalFeel.effectScale(MOBILE_VFX, GuiService.ReducedMotionEnabled)
		FX.burst(pos, nil, {
			{ tex = "spark", c0 = Color3.fromRGB(240, 185, 112), c1 = Color3.fromRGB(127, 81, 49),
				s0 = 0.30 * sizeGain, s1 = 0.06, life = 0.62, v0 = 13, v1 = 29, spread = 130,
				n = count, glow = 0.33, acc = Vector3.new(0, -34, 0), drag = 1.4, a0 = 0.08 },
			{ tex = "spark", c0 = Color3.fromRGB(255, 222, 145), c1 = Color3.fromRGB(242, 140, 77),
				s0 = 0.22 * sizeGain, s1 = 0.04, life = 0.37, v0 = 20, v1 = 37, spread = 140,
				n = if MOBILE_VFX then 2 else math.max(3, math.floor(count * 0.65)),
				glow = 0.8, acc = Vector3.new(0, -32, 0), a0 = 0.05 },
		})
	end
	-- [침몰 화재] 단순 주황색 구 대신 유기적으로 상승하는 불꽃·그을음 스프라이트.
	function FX.flame(pos, scale, profile)
		local style = profile or DEFAULT_FX
		local theme = style.theme or FX_THEMES.europe
		local stage = math.clamp(style.stage or 2, 1, 6)
		FX.burst(pos + Vector3.new(0, scale * 0.2, 0), nil, {
			{ tex = "fire", c0 = theme.flash, c1 = if style.faction == "lost" then theme.spark else Color3.fromRGB(190, 52, 28),
				s0 = scale * 1.95, s1 = scale * 0.70, life = 1.40, v0 = 6, v1 = 12,
				spread = 35, glow = 1, n = if MOBILE_VFX then 4 else 5 + stage * 2, a0 = 0.04 },
			{ tex = "smoke", c0 = C_DARK, c1 = theme.smoke, s0 = scale * 1.55,
				s1 = scale * (3.1 + stage * 0.24), life = 3.1, v0 = 5, v1 = 12, spread = 32,
				n = if MOBILE_VFX then 3 else 3 + stage, a0 = 0.3 },
		}, { color = theme.flash, bright = if MOBILE_VFX then 1.6 else 2 + stage * 0.2, range = 18, dur = 0.4 })
	end
	-- [4단계 수면 충돌] 기존 등록된 엔진 물 입자만 사용: 수면 충격 → 물기둥 → 낙하 물방울 → 잔여 거품.
	-- 기존 단색 원기둥·구체 물보라를 생성하지 않는다. 위치·규모는 실제 포탄 착탄 좌표로 정한다.
	function FX.splash(pos, profile, power, impactDir)
		-- [4단계 수면 물보라] 큰 네모 연기판 대신 물방울·하얀 포말을 실제 착수점에서 확산한다.
		-- 탄종/선체/침몰 물보라 강도는 기존 power 그대로 유지한다.
		local style = profile or DEFAULT_FX
		local theme = style.theme or FX_THEMES.europe
		local strength = math.clamp(power or 1, 0.65, 3.2)
		local sizeGain, sprayGain = NavalFeel.effectScale(MOBILE_VFX, GuiService.ReducedMotionEnabled)
		local surface = Vector3.new(pos.X, ORIGIN.Y + 0.35, pos.Z)
		local drift = impactDir or Vector3.zero
		-- 1차: 물속 충돌 직후 수면 양옆으로 튀는 미세 거품.
		FX.burst(surface, nil, {
			{ tex = "spark", c0 = Color3.fromRGB(241, 254, 255), c1 = theme.foam,
				s0 = math.min(3.3, 0.75 * strength * sizeGain), s1 = 0.10, life = 0.44,
				v0 = 7, v1 = 16 * strength * sprayGain, spread = 170, glow = 0.35,
				n = if MOBILE_VFX then 8 else 16, a0 = 0.18,
				acc = drift * 13 + Vector3.new(0, -9, 0), drag = 4 },
		})
		-- 2차: 세로 물기둥. 기존 함수는 낙하 운동만 시각화한다.
		FX.waterColumn(surface, style, strength)
		local timer = task.delay(0.20, function()
			conns[coroutine.running()] = nil
			if finished or not folder.Parent then return end
			-- 3차: 물기둥 꼭대기에서 중력으로 떨어지는 빛나는 물방울.
			FX.burst(surface + drift * strength + Vector3.new(0, 4 * strength * sprayGain, 0), Vector3.new(0, 1, 0), {
				{ tex = "spark", c0 = Color3.fromRGB(240, 252, 255), c1 = theme.foam,
					s0 = math.min(1.75, math.min(1.15, 0.58 * strength) * sizeGain), s1 = 0.07,
					life = 0.7 + strength * 0.1, v0 = 6, v1 = 15 * strength,
					spread = 80, n = if MOBILE_VFX then 9 else 19,
					acc = Vector3.new(0, -44, 0), drag = 0.8, a0 = 0.12 },
			})
		end)
		conns[timer] = timer
		local timer = task.delay(0.53, function()
			conns[coroutine.running()] = nil
			if finished or not folder.Parent then return end
			-- 4차: 내려앉은 거품이 수면 위로 퍼지고 투명하게 사라진다.
			FX.burst(surface, nil, {
				{ tex = "spark", c0 = Color3.fromRGB(247, 255, 255), c1 = theme.foam,
					s0 = math.min(1.9, math.min(1.3, 0.8 * strength) * sizeGain), s1 = 0.06, life = 0.95,
					v0 = 3, v1 = 8 * strength, spread = 175,
					n = if MOBILE_VFX then 6 else 12, a0 = 0.35, drag = 6,
					acc = drift * 5 },
			})
		end)
		conns[timer] = timer
	end
	do -- 입자 연출용 지역 변수는 이 블록 안에만 둔다 (함수당 지역 변수 한도 때문)
	local TweenService = game:GetService("TweenService")
	-- [입자 연출] 엔진 입자(ParticleEmitter)를 한 번 터뜨리고 자동으로 치운다. 부품 수를 늘리지 않아 모바일에서도 가볍다.
	local TEX = {
		fire = "rbxasset://textures/particles/fire_main.dds",
		smoke = "rbxasset://textures/particles/smoke_main.dds",
		spark = "rbxasset://textures/particles/sparkles_main.dds",
	}
	local function emitterOn(parent, e, existing)
		local pe = existing or Instance.new("ParticleEmitter")
		pe.Texture = TEX[e.tex] or TEX.smoke
		pe.Color = ColorSequence.new(e.c0, e.c1 or e.c0)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, e.s0), NumberSequenceKeypoint.new(1, e.s1 or e.s0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, e.a0 or 0.1), NumberSequenceKeypoint.new(0.7, e.a1 or 0.5), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(e.life * 0.7, e.life)
		pe.Speed = NumberRange.new(e.v0 or 0, e.v1 or e.v0 or 0)
		pe.SpreadAngle = Vector2.new(e.spreadX or e.spread or 180, e.spreadY or e.spread or 180)
		-- [포탄 방향] 발사 화염/불티는 포신 전방, 물보라·선체 파편은 지면 위로 뿜는다.
		pe.EmissionDirection = if e.axis == "forward" then Enum.NormalId.Front else Enum.NormalId.Top
		pe.Acceleration = e.acc or Vector3.zero
		pe.Drag = e.drag or 0
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-120, 120)
		pe.LightEmission = e.glow or 0
		pe.LockedToPart = false
		pe.Rate = e.rate or 0
		pe.Enabled = (e.rate or 0) > 0
		if pe.Parent ~= parent then pe.Parent = parent end
		return pe
	end
	local function lightFlash(parent, color, bright, range, dur, existing)
		local l = existing or Instance.new("PointLight")
		l.Color = color
		l.Brightness = bright
		l.Range = range
		l.Enabled = true
		if l.Parent ~= parent then l.Parent = parent end
		local tween = TweenService:Create(l, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 })
		tween:Play()
		return l, tween
	end
	function FX.burst(pos, dir, list, light)
		if finished or not folder.Parent then return end
		-- [순간 효과 재사용] 입자가 완전히 끝난 좌표·방출기만 재사용한다. 활성 효과를 빼앗지 않는다.
		local node
		for i = #FX.burstPool, 1, -1 do
			if #FX.burstPool[i].emitters == #list then
				node = table.remove(FX.burstPool, i)
				break
			end
		end
		if not node then
			node = { anchor = Instance.new("Attachment"), emitters = {} }
		end
		local anchor = node.anchor
		anchor.WorldCFrame = if dir then CFrame.lookAt(pos, pos + dir) else CFrame.new(pos)
		anchor.Parent = workspace.Terrain
		local longest = 1
		for i, e in list do
			local pe = emitterOn(anchor, e, node.emitters[i])
			node.emitters[i] = pe
			pe:Emit(math.max(1, math.min(math.ceil((e.n or 8) * Pose.visualScale()), 26)))
			longest = math.max(longest, e.life + 0.2)
		end
		local lightTween
		if light then
			node.light, lightTween = lightFlash(anchor, light.color, light.bright, light.range, light.dur or 0.3, node.light)
		end
		FX.burstTimers[anchor] = task.delay(longest, function()
			FX.burstTimers[anchor] = nil
			if lightTween then lightTween:Cancel(); lightTween:Destroy() end
			if finished or not folder.Parent or #FX.burstPool >= (if (Pose.visualTier() <= 2) then 8 else 16) then
				anchor:Destroy()
				return
			end
			for _, pe in node.emitters do
				pe.Enabled = false
				pe.Rate = 0
				pe:Clear()
			end
			if node.light then node.light.Enabled = false; node.light.Brightness = 0 end
			anchor.Parent = nil
			table.insert(FX.burstPool, node)
		end)
	end
	local ORANGE, YELLOW, RED = Color3.fromRGB(255, 150, 50), Color3.fromRGB(255, 226, 130), Color3.fromRGB(190, 52, 28)
	local GREY, SOOT = Color3.fromRGB(150, 150, 155), Color3.fromRGB(48, 46, 46)
	local FOAM, SEA = Color3.fromRGB(245, 252, 255), Color3.fromRGB(150, 205, 230)
	-- 충격파 고리: 수면 위로 납작하게 퍼지는 링
	function FX.shockRing(pos, color, size, life)
		-- [수면 파문] 기본 원통 파츠 대신 수평으로 번지는 미세 포말·불티.
		-- 이펙트 전용이므로 충돌/타격/선체 데이터에 관여하지 않는다.
		local duration = math.clamp(life or 0.6, 0.2, 1.1)
		local radius = math.clamp(size or 14, 4, 42)
		FX.burst(pos + Vector3.new(0, 0.2, 0), nil, {
			{ tex = "spark", c0 = color, c1 = color:Lerp(Color3.new(1, 1, 1), 0.55),
				s0 = if (Pose.visualTier() <= 2) then 0.30 else 0.42, s1 = 0.03,
				life = duration, v0 = radius * 0.34 / duration,
				v1 = math.min(40, radius * 0.58 / duration), spread = 165,
				n = if (Pose.visualTier() <= 2) then 5 else 12, a0 = 0.10, drag = 4, glow = 0.45,
				acc = Vector3.new(0, -7, 0) },
		})
	end
	-- [지역별 함포] 단계 1은 짧은 포염, 3부터 긴 화약 연기, 4 이상은 추가 분산 섬광.
	-- 동아시아는 화약 불티, 유럽은 진한 포연, 미지의 땅은 신비로운 색 궤적을 강조한다.
	function FX.muzzle(from, dir, profile, cannonProfile)
		-- [포종별 포염] 선회포는 빠른 섬광, 중포는 붉은 화약, 장포는 긴 직선 포화,
		-- 구포는 위로 퍼지는 묵직한 포연. 지역 색은 기존 함선 테마를 그대로 사용한다.
		local style = profile or DEFAULT_FX
		local stage = math.clamp(style.stage or 2, 1, 6)
		local theme = style.theme or FX_THEMES.europe
		local cannon = cannonProfile or NC.demi
		local swivel = cannon.dur <= 0.36
		local mortar = cannon.arc >= 35
		local longGun = cannon.range >= 180
		local density = if (Pose.visualTier() <= 2) then 0.56 else 1
		local spread = if swivel then 14 elseif longGun then 8 elseif mortar then 34
			elseif style.faction == "east_asia" then 30 else 19
		local flash = if swivel then 1.15 elseif longGun then 1.55 elseif mortar then 2.2 else 1.85
		-- Cosmetic signatures for the fitted game asset; do not change trajectory or combat stats.
		local fittedStyle = style.fittedCannonId
		local fitted = if fittedStyle == "culverin" then { scale = .9, spread = .64, color = Color3.fromRGB(255, 219, 147) }
			elseif fittedStyle == "demi" then { scale = 1.26, spread = 1.10, color = Color3.fromRGB(255, 163, 99) }
			elseif fittedStyle == "carronade" then { scale = 1.34, spread = 1.48, color = Color3.fromRGB(255, 140, 84) }
			elseif fittedStyle == "steam_gun" then { scale = 1.12, spread = 1.20, color = Color3.fromRGB(218, 243, 255) }
			else nil
		if fitted then
			flash *= fitted.scale
			spread *= fitted.spread
		end
		local sizeGain = NavalFeel.effectScale(MOBILE_VFX, GuiService.ReducedMotionEnabled)
		flash = math.min(if MOBILE_VFX then 3.4 else 4.0, flash * sizeGain)
		local flashColor = if fitted then fitted.color else theme.flash
		local smokeColor = if fittedStyle == "steam_gun" then Color3.fromRGB(195, 219, 230) else theme.smoke
		FX.burst(from + dir * 0.8, dir, {
			{ tex = "fire", c0 = flashColor, c1 = Color3.fromRGB(232, 95, 37),
				s0 = flash * 0.68, s1 = flash * 1.05, life = if swivel then 0.14 else 0.22,
				v0 = 7, v1 = 15, spread = spread, glow = 0.9, axis = "forward",
				n = if MOBILE_VFX then 2 else 4, a0 = 0.25, a1 = 0.72 },
			{ tex = "spark", c0 = flashColor, c1 = if style.faction == "lost" then theme.spark else Color3.fromRGB(255, 156, 82),
				s0 = flash, s1 = 0.08, life = if swivel then 0.17 elseif mortar then 0.37 else 0.25,
				v0 = if longGun then 35 else 18, v1 = if longGun then 54 else 30 + stage * 2,
				spread = spread, glow = 1, axis = "forward",
				n = math.max(2, math.floor((4 + stage * 1.1) * density)), a0 = 0.01 },
			{ tex = "spark", c0 = theme.spark, c1 = theme.tracer, s0 = (if longGun then 0.53 else 0.35) * sizeGain,
				s1 = 0.04, life = if longGun then 0.48 else 0.30,
				v0 = 27, v1 = if longGun then 62 else 43, spread = spread + 12,
				glow = 1, axis = "forward",
				n = math.floor((5 + stage * 1.6) * density), acc = Vector3.new(0, -18, 0), a0 = 0.03 },
			{ tex = "smoke", c0 = smokeColor, c1 = if style.faction == "lost" then theme.tracer else Color3.fromRGB(160, 151, 139),
				s0 = (if mortar then 2.4 else 1.3) * (1 + (sizeGain - 1) * 0.45), s1 = if mortar then 5.7 else 3.7,
				life = if mortar then 1.8 else 1.1 + stage * 0.09, v0 = 3, v1 = 8,
				spread = if mortar then 58 else 36, axis = "forward",
				n = math.max(1, math.floor((2 + stage * 0.8) * density)),
				a0 = 0.56, drag = 2.5, acc = Vector3.new(0, 4, 0) },
			-- [선측 포연] 포구 앞에서 짧은 그을음이 올라가 배와 화포가 한 몸처럼 보이게 한다.
			{ tex = "smoke", c0 = Color3.fromRGB(108, 106, 106), c1 = theme.smoke,
				s0 = 0.8, s1 = if mortar then 3.3 else 2.4, life = 0.85,
				v0 = 2.0, v1 = 4.3, spread = 68, axis = "forward",
				n = if (Pose.visualTier() <= 2) then 2 else 4, a0 = 0.67,
				drag = 2.7, acc = Vector3.new(0, 4, 0) },
		}, { color = flashColor, bright = if (Pose.visualTier() <= 2) then 1.65 else 2.5 + stage * 0.27,
			range = if mortar then 25 else 19, dur = if swivel then 0.12 else 0.23 })
		if (longGun or mortar) and not (Pose.visualTier() <= 2) then
			FX.burst(from + dir * 3.2, dir, {
				{ tex = "spark", c0 = theme.tracer, c1 = theme.flash,
					s0 = 0.40, s1 = 0.02, life = 0.32,
					v0 = if longGun then 38 else 19, v1 = if longGun then 64 else 43,
					spread = if longGun then 8 else 42, axis = "forward", glow = 0.75,
					n = if longGun then 6 else 9, a0 = 0.06 },
			})
		end
	end
	-- [지역·단계별 명중] 공격이 이미 적중한 프레임에만 파편·매연·충격파를 그린다.
	function FX.impact(pos, power, profile, cannonProfile)
		-- [실제 명중] 선체 화약섬광 → 금속/목재 불티 → 연무 → 입자 충격파.
		-- 선회포는 날렵하고, 장포는 선형 관통, 구포는 무거운 파쇄로만 구별한다.
		local style = profile or DEFAULT_FX
		local stage = math.clamp(style.stage or 2, 1, 6)
		local theme = style.theme or FX_THEMES.europe
		local cannon = cannonProfile or NC.demi
		local density = if (Pose.visualTier() <= 2) then 0.5 else 1
		local heavy = cannon.arc >= 35
		local piercing = cannon.range >= 180
		local quick = cannon.dur <= 0.36
		local force = math.clamp(power or 1, 0.8, 2.5)
		local sizeGain = NavalFeel.effectScale(MOBILE_VFX, GuiService.ReducedMotionEnabled)
		FX.burst(pos, nil, {
			{ tex = "spark", c0 = theme.flash, c1 = if style.faction == "lost" then theme.spark else Color3.fromRGB(237, 126, 75),
				s0 = math.min(3.3, (if heavy then 0.93 else 0.63) * force * sizeGain), s1 = 0.08,
				life = if quick then 0.25 else 0.42, v0 = if piercing then 26 else 12,
				v1 = if piercing then 45 else 27 + stage * 2, spread = if piercing then 42 else 145,
				glow = 1, n = math.max(2, math.floor((4 + stage * 1.6) * density)), a0 = 0.03 },
			{ tex = "spark", c0 = theme.spark, c1 = theme.tracer,
				s0 = (if heavy then 0.65 else 0.38) * sizeGain, s1 = 0.06, life = 0.55,
				v0 = if quick then 24 else 15, v1 = if piercing then 51 else 33 + stage * 2,
				spread = if piercing then 75 else 170, glow = 0.9,
				n = math.floor((7 + stage * 2) * density),
				acc = Vector3.new(0, -42, 0), a0 = 0.08 },
			{ tex = "smoke", c0 = Color3.fromRGB(69, 67, 66), c1 = theme.smoke,
				s0 = if heavy then 2.9 else 1.9, s1 = if heavy then 6.9 else 4.9,
				life = 1.25 + stage * 0.12, v0 = 3, v1 = if heavy then 11 else 7,
				spread = if heavy then 70 else 48,
				n = math.max(2, math.floor((3 + stage * 0.9) * density)),
				a0 = 0.60, acc = Vector3.new(0, 6, 0), drag = 1.8 },
		}, { color = theme.flash, bright = if (Pose.visualTier() <= 2) then 1.8 else 3.1 + stage * 0.3,
			range = 20 + stage * 2, dur = 0.20 + stage * 0.018 })
		FX.shockRing(pos - Vector3.new(0, 4, 0), theme.flash,
			9 + stage * 2.3 + force * (if heavy then 2.2 else 1), 0.40 + stage * 0.03)
		if heavy and not (Pose.visualTier() <= 2) then
			FX.shockRing(pos - Vector3.new(0, 3.7, 0), theme.foam, 12 + stage * 1.8, 0.72)
		end
	end
	-- [상황별 물기둥] 같은 실제 수면 충돌 좌표를 사용한다. 크기는 대포 구경·침몰 단계에만 따른다.
	function FX.waterColumn(pos, profile, power)
		-- [수면 기둥] 파란 사각 스프라이트 대신 작은 물방울 무리가 수직으로 솟아 떨어진다.
		local style = profile or DEFAULT_FX
		local stage = math.clamp(style.stage or 2, 1, 6)
		local theme = style.theme or FX_THEMES.europe
		local strength = math.clamp(power or 1, 0.65, 3.2)
		local sizeGain, sprayGain = NavalFeel.effectScale(MOBILE_VFX, GuiService.ReducedMotionEnabled)
		local spread = if style.faction == "southeast_asia" then 35
			elseif style.faction == "new_world" then 30 else 23
		FX.burst(pos + Vector3.new(0, 1, 0), Vector3.new(0, 1, 0), {
			{ tex = "spark", c0 = Color3.fromRGB(246, 255, 255), c1 = theme.foam,
				s0 = math.min(if MOBILE_VFX then 2.0 else 2.3, math.min(1.5, (0.61 + stage * 0.06) * strength) * sizeGain), s1 = 0.08,
				life = (0.77 + stage * 0.055) * math.sqrt(strength),
				v0 = 13 * strength * sprayGain, v1 = (22 + stage * 1.3) * strength * sprayGain,
				spread = spread, n = if (Pose.visualTier() <= 2) then 12 else math.min(25, math.floor((12 + stage * 2) * strength)),
				a0 = 0.08, acc = Vector3.new(0, -50, 0), drag = 0.5, glow = 0.26 },
			{ tex = "smoke", c0 = Color3.fromRGB(229, 250, 255), c1 = theme.foam,
				s0 = math.min(1.65, 0.65 * strength * sizeGain), s1 = math.min(3.0, 1.9 * strength * sizeGain),
				life = 0.45, v0 = 8 * strength, v1 = 14 * strength,
				spread = spread * 0.7, n = if (Pose.visualTier() <= 2) then 2 else 5,
				a0 = 0.78, acc = Vector3.new(0, -14, 0), drag = 1.5 },
		})
		FX.shockRing(pos, theme.foam, (7 + stage * 1.4) * strength, 0.6 + strength * 0.12)
	end
	-- 스킬 연출: 배에 붙은 입자를 지속시간 동안 켜 두고, 시작 순간 충격파를 낸다
	-- [해상 기술 연출] 포격은 실제 포구, 방어는 실제 피해 차단, 기동은 수면 포말에서만 표현한다.
	function FX.skill(sh, id, dur)
		if id ~= "dash" and id ~= "evade" then return end
		-- [기동 지속] 기존 항적 갱신기가 종료 시간까지 물보라를 강화한다.
		sh.skillWakeUntil = os.clock() + dur
		sh.skillWakeBoost = if id == "dash" then 1.35 else 1.2
		local heading = Vector3.new(math.cos(sh.theta), 0, math.sin(sh.theta))
		local right = Vector3.new(-heading.Z, 0, heading.X)
		local profile = sh.fx or DEFAULT_FX
		local theme = profile.theme or FX_THEMES.europe
		local bow = ORIGIN + sh.pos + heading * sh.length * (if id == "dash" then 0.43 else -0.20) + Vector3.new(0, 0.35, 0)
		for side = -1, 1, 2 do
			FX.burst(bow + right * side * sh.length * 0.13, right * side - heading * 0.5 + Vector3.new(0, 0.6, 0), {
				{ tex = "spark", c0 = FOAM, c1 = theme.foam, s0 = 0.85, s1 = 0.04,
					life = 0.65, v0 = 8, v1 = if id == "dash" then 21 else 15,
					spreadX = 35, spreadY = 32, axis = "forward", n = if Pose.visualTier() <= 2 then 5 else 10,
					a0 = 0.16, drag = 2, acc = Vector3.new(0, -19, 0), glow = 0.12 },
			})
		end
		if id == "evade" and (sh.shipId == "mist_seeker" or sh.shipId == "flying_dutchman") then
			FX.burst(ORIGIN + sh.pos - heading * sh.length * 0.35 + Vector3.new(0, 0.4, 0), nil, {
				{ tex = "smoke", c0 = Color3.fromRGB(205, 216, 220), c1 = Color3.fromRGB(155, 170, 181),
					s0 = 2.5, s1 = 6.2, life = 1.1, v0 = 2, v1 = 7, spread = 85,
					n = if Pose.visualTier() <= 2 then 3 else 7, a0 = 0.52, drag = 2 },
			})
		end
	end
	-- [단계별 화재] 1~2단계 갑판 1지점, 3~4단계 2지점, 5~6단계 3지점.
	-- 로블록스 파티클을 선체의 기존 Part에 붙여 이동 중에도 불길이 떠다니지 않는다.
	function FX.shipFire(sh, key, hp, now)
		local state = FX.fireStates[key]
		-- [화재 갱신] 생성 조건과 기존 갱신 주기를 먼저 확인한다.
		if not state and hp >= 0.62 then return end
		if state and now < state.next then return end
		local profile = sh.fx or DEFAULT_FX
		local stage = math.clamp(profile.stage or 2, 1, 6)
		if not state and hp < 0.62 then
			local theme = profile.theme or FX_THEMES.europe
			local root = sh.model.PrimaryPart or sh.model:FindFirstChildWhichIsA("BasePart", true)
			if not root then return end
			state = { next = 0, vents = {} }
			FX.fireStates[key] = state
			local along = Vector3.new(math.cos(sh.theta), 0, math.sin(sh.theta))
			local rootFrame = root.CFrame
			for i = 1, (if (Pose.visualTier() <= 2) then 1 elseif stage <= 2 then 1 elseif stage <= 4 then 2 else 3) do
				local offset = if i == 1 then -0.23 elseif i == 2 then 0.2 else 0
				local origin = ORIGIN + sh.pos + along * (sh.length * offset) + Vector3.new(0, 7, 0)
				local vent = Instance.new("Attachment")
				vent.Name = "NavalDamageFire"
				vent.Position = rootFrame:PointToObjectSpace(origin)
				vent.Parent = root
				local fire = emitterOn(vent, {
					tex = "fire", c0 = theme.flash,
					c1 = if profile.faction == "lost" then theme.spark else RED,
					s0 = 3.5 + stage * 0.62, s1 = 0.65, life = 1.2, v0 = 3, v1 = 8,
					spread = 24, glow = 1, rate = 0, a0 = 0.05, acc = Vector3.new(0, 7, 0)
				})
				local soot = emitterOn(vent, {
					tex = "smoke", c0 = if profile.faction == "lost" then theme.smoke else SOOT,
					c1 = theme.smoke, s0 = 2.8 + stage * 0.34, s1 = 10.0 + stage * 1.15,
					life = 3.2, v0 = 3, v1 = 11, spread = 26, rate = 0, a0 = 0.38,
					acc = Vector3.new(0, 6, 0), drag = 1.3
				})
				local glow = Instance.new("PointLight")
				glow.Name = "DeckFireLight"
				glow.Color = theme.flash
				glow.Range = 9 + stage * 2
				glow.Brightness = 0
				glow.Parent = vent
				table.insert(state.vents, { fire = fire, soot = soot, glow = glow })
			end
		end
		if not state or now < state.next then return end
		state.next = now + 0.14
		local severity = math.clamp((0.62 - hp) / 0.62, 0, 1)
		-- [화재 공통값] 같은 함선의 모든 배출구는 동일한 계산 결과를 공유한다.
		local sootRate = math.floor(severity * (if (Pose.visualTier() <= 2) then 10 else (7 + stage * 3)))
		local fireRate = if hp < 0.42 then math.floor((0.42 - hp) * (if (Pose.visualTier() <= 2) then 46 else (38 + stage * 9))) else 0
		local sootEnabled, fireEnabled = sootRate > 0, fireRate > 0
		local brightness = if hp < 0.42 then severity * (if (Pose.visualTier() <= 2) then 1.1 else (1.0 + stage * 0.2)) * (0.85 + 0.15 * math.sin(now * 13)) else 0
		for _, vent in state.vents do
			if vent.soot.Rate ~= sootRate then vent.soot.Rate = sootRate end
			if vent.fire.Rate ~= fireRate then vent.fire.Rate = fireRate end
			if vent.soot.Enabled ~= sootEnabled then vent.soot.Enabled = sootEnabled end
			if vent.fire.Enabled ~= fireEnabled then vent.fire.Enabled = fireEnabled end
			if vent.glow.Brightness ~= brightness then vent.glow.Brightness = brightness end
		end
	end
	-- [접현 충돌] 사다리·닻줄이 맞닿는 순간의 물보라·목재 먼지·쇳조각, 시각 효과만 재생한다.
	function FX.boarding()
		FX.boardingActive = true
		local center = ORIGIN + (me.pos + foe.pos) * 0.5
		local theme = me.fx.theme or FX_THEMES.europe
		local stage = math.clamp(me.fx.stage or 2, 1, 6)
		FX.burst(center + Vector3.new(0, 6, 0), nil, {
			{ tex = "spark", c0 = theme.spark, c1 = theme.flash, s0 = 0.6 + stage * 0.08, s1 = 0.1,
				life = 0.55 + stage * 0.03, v0 = 9, v1 = 18 + stage * 2,
				spread = 120, glow = 0.7, n = if (Pose.visualTier() <= 2) then 7 else 8 + stage * 3, a0 = 0.08 },
			{ tex = "smoke", c0 = theme.smoke, c1 = SOOT, s0 = 2 + stage * 0.2, s1 = 5 + stage * 0.6,
				life = 1.35, v0 = 3, v1 = 8, spread = 85,
				n = if (Pose.visualTier() <= 2) then 4 else 5 + stage, a0 = 0.38 },
		})
		FX.waterColumn(Vector3.new(center.X, ORIGIN.Y, center.Z), me.fx, 1.15)
		Sfx.play("sfx_rope_pull", 0.38, 0.95, "sfx_creak")
		Sfx.play("sfx_boarding_draw", 0.35, 0.88, "sfx_metal_clash")
	end
	-- [포탄 비행] 원본 4종 포탄의 속도·사거리·탄도를 유지하며 지역·단계별 궤적만 바꾼다.
	function FX.projectile(ball, nc, profile)
		-- 기존 탄도 파츠는 투명 효과 앵커로만 사용한다. 실제 승인 철제 포탄을 연결한다.
		ball.Transparency = 1
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		local group = library and library:FindFirstChild("Naval")
		local template = group and group:FindFirstChild("cannon-ball")
		if AssetIds["Naval/cannon-ball"] and template and template:IsA("Model") then
			local model = template:Clone()
			local ok = pcall(function()
				local _, size = model:GetBoundingBox()
				local extent = math.max(size.X, size.Y, size.Z)
				assert(extent > 0.01 and model:FindFirstChildWhichIsA("BasePart", true))
				model:ScaleTo(model:GetScale() * nc.ball / extent)
				local box = model:GetBoundingBox()
				model:PivotTo(CFrame.new(ball.Position - box.Position) * model:GetPivot())
				for _, piece in model:GetDescendants() do
					if piece:IsA("BasePart") then
						piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
						piece.Massless, piece.CastShadow = true, false
						local weld = Instance.new("WeldConstraint")
						weld.Part0, weld.Part1 = ball, piece
						weld.Parent = piece
						piece.Anchored = false
					end
				end
				model.Name = "NavalProjectileModel"
				model.Parent = ball
			end)
			if not ok then model:Destroy() end
		end
		-- 원본이 아직 로드되지 않아도 기존 탄도·연기·명중 연출은 유지한다.
		local style = profile or DEFAULT_FX
		local theme = style.theme or FX_THEMES.europe
		local stage = math.clamp(style.stage or 2, 1, 6)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, nc.ball * 0.34, 0)
		a0.Parent = ball
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -nc.ball * 0.34, 0)
		a1.Parent = ball
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.FaceCamera = true
		trail.Lifetime = if (Pose.visualTier() <= 2) then 0.12 + stage * 0.015 else 0.16 + stage * 0.035
		trail.MinLength = 0.08
		trail.Color = ColorSequence.new(theme.tracer, if style.faction == "lost" then theme.spark else theme.smoke)
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if stage >= 4 then 0.08 else 0.27),
			NumberSequenceKeypoint.new(1, 1)
		})
		-- [탄도 잔광] 선회포는 짧고 빠르게, 장포는 가늘고 길게, 구포는 묵직하게.
		-- 네모난 리본 가장자리를 막기 위해 폭을 양 끝에서 0으로 좁힌다.
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.24, math.min(0.95, if nc.dur <= 0.36 then 0.30
				elseif nc.range >= 180 then 0.42 elseif nc.arc >= 35 then 0.82 else 0.58)),
			NumberSequenceKeypoint.new(1, 0)
		})
		trail.Parent = ball
		emitterOn(ball, {
			tex = "smoke", c0 = theme.smoke, c1 = if style.faction == "lost" then theme.tracer else C_SMOKE,
			s0 = 0.5 + stage * 0.1, s1 = 1.5 + stage * 0.32, life = 0.4 + stage * 0.06,
			v0 = 0.1, v1 = 1.8, rate = if (Pose.visualTier() <= 2) then 4 + stage else 7 + stage * 2,
			a0 = 0.46, spread = 45, drag = 2.4
		})
	end
	end
	-- [해역·노선별 항적] 대양 범선은 길고 얇은 흰 줄, 노선은 양측 거품, 미지 선박은 청록빛 잔류 파문.
	function FX.wake(sh, key, now, waveBoost)
		-- [항적·뱃머리 파도] 선박 이동 방향에 맞춰 선수 좌우 물보라와 V자형 포말을 생성한다.
		-- 새로운 3D 물/기본 도형 없이 승인된 선박 모델과 기존 spark 입자만 사용한다.
		local last = FX.wakeAt[key]
		local step = if Pose.visualTier() <= 2 then 0.31 else 0.22
		if last and now - last.t < step then return end
		local moved = last and (sh.pos - last.pos).Magnitude or 0
		-- [항적 상태 재사용] 기존 선박별 기록을 갱신하고 샘플마다 새 표를 만들지 않는다.
		if last then
			last.pos, last.t, last.frame = sh.pos, now, (last.frame or 0) + 1
		else
			last = { pos = sh.pos, t = now, frame = 1 }
			FX.wakeAt[key] = last
		end
		if moved <= 0.35 or (sh.speed or 0) <= 1.5 then return end
		-- [기동 항적] 기존 샘플 주기·입자 개수 유지, 활성 시간에만 물살 강도를 보정한다.
		if now < (sh.skillWakeUntil or 0) then
			waveBoost = math.min(1.8, waveBoost * (sh.skillWakeBoost or 1))
		end
		local profile = sh.fx or DEFAULT_FX
		local theme = profile.theme or FX_THEMES.europe
		local heading = Vector3.new(math.cos(sh.theta), 0, math.sin(sh.theta))
		local right = Vector3.new(-heading.Z, 0, heading.X)
		local rowing = profile.rowed == true
		local drive = math.clamp((sh.speed or 0) / 18, 0.34, 1.75)
		local wakeGain = if GuiService.ReducedMotionEnabled then 1.10 elseif MOBILE_VFX then 1.20 else 1.31
		local stern = ORIGIN + sh.pos - heading * sh.length * 0.49 + Vector3.new(0, 0.27, 0)
		-- [선미] 흰 선형 포말과 조금 굵은 물방울을 겹쳐 물살이 끊기지 않도록 한다.
		FX.burst(stern, Vector3.new(-heading.X, 0.1, -heading.Z), {
			{ tex = "spark", c0 = Color3.fromRGB(245, 255, 255), c1 = theme.foam,
				s0 = (if rowing then 0.76 else 0.62) * waveBoost * wakeGain, s1 = 0.025, life = (if rowing then 0.88 else 0.72) * waveBoost,
				v0 = 2 * drive, v1 = 7 * drive * waveBoost, spreadX = if rowing then 92 else 55, spreadY = 15,
				axis = "forward", n = if (Pose.visualTier() <= 2) then 5 else 9,
				a0 = 0.25, drag = 4.2, acc = Vector3.new(0, -4, 0), glow = 0.13 },
		})
		-- [선수] 좌현·우현 물보라가 배 앞에서 갈라진다. 모바일은 반씩 번갈아 표시한다.
		local bow = ORIGIN + sh.pos + heading * sh.length * 0.43 + Vector3.new(0, 0.33, 0)
		local evenFrame = last.frame % 2 == 0
		local spraySide = if evenFrame then 1 else -1
		for side = -1, 1, 2 do
			if Pose.visualTier() >= 3 or side == spraySide then
				local sprayDir = right * side * 0.72 - heading * 0.35 + Vector3.new(0, 0.7, 0)
				FX.burst(bow + right * side * sh.length * 0.075, sprayDir, {
					{ tex = "spark", c0 = Color3.fromRGB(248, 255, 255), c1 = theme.foam,
						s0 = math.min(1.8, 0.57 * drive * waveBoost * wakeGain), s1 = 0.04,
						life = 0.45 * waveBoost, v0 = 7 * drive, v1 = 15 * drive * waveBoost,
						spreadX = 28, spreadY = 38, axis = "forward",
						n = if (Pose.visualTier() <= 2) then 5 else 9, a0 = 0.11,
						acc = Vector3.new(0, -20, 0), drag = 1.9, glow = 0.25 },
				})
			end
		end
		-- [노선] 실제 노로 젓는 함선은 양쪽에서 짧은 흰 물줄기를 추가한다.
		if rowing and Pose.visualTier() >= 3 and evenFrame then
			for side = -1, 1, 2 do
				local oar = ORIGIN + sh.pos - heading * sh.length * 0.15
					+ right * side * sh.length * 0.22 + Vector3.new(0, 0.30, 0)
				FX.burst(oar, right * side + Vector3.new(0, 0.35, 0), {
					{ tex = "spark", c0 = theme.foam, s0 = 0.45 * wakeGain, s1 = 0.02,
						life = 0.42, v0 = 4, v1 = 10,
						spreadX = 32, spreadY = 40, axis = "forward", n = 5,
						a0 = 0.25, drag = 3.6, acc = Vector3.new(0, -11, 0) },
				})
			end
		end
	end
	-- [선체 손상 단계] 갑판 고정 불꽃과 매연이 피해율에 따라 진해지고 회복 시 사라진다.
	function FX.damage(sh, key, now)
		if sh.isSeaCreature then return end -- 괴물 몸체에는 선박 화재 부착물을 생성하지 않는다.
		FX.shipFire(sh, key, sh.hp or 1, now)
	end

	-- 대포 한 발
	local kick = 0 -- 포격·피격 때 순간적으로 화각이 튀는 정도
	-- [중앙 전투 알림] 지상 showCombo와 같은 맥동과 상승 페이드.
	local function popText(text, color, milestone, isStreak)
		if finished or not navalHitCue.Parent then return end
		navalCue.serial += 1
		local serial = navalCue.serial
		if navalCue.fade then navalCue.fade:Cancel() end
		if navalCue.pop then navalCue.pop:Cancel() end
		if navalCue.timer then
			conns[navalCue.timer] = nil
			task.cancel(navalCue.timer)
			navalCue.timer = nil
		end
		navalCue.streak = isStreak == true
		local size = if #text > 48 then (if MOBILE_VFX then 34 else 42)
			elseif milestone then (if MOBILE_VFX then 63 else 76) else (if MOBILE_VFX then 51 else 60)
		local centerY = if battleViewport.Y < 480 then 0.43 else (if milestone then 0.245 else 0.27)
		navalHitCue.Text = text
		navalHitCue.TextSize = math.min(size, math.max(12, math.floor(battleViewport.X * 0.80 / math.max(1, utf8.len(text) or #text))))
		navalHitCue.TextColor3 = color or Color3.fromRGB(255, 226, 112)
		navalHitCue.TextTransparency = 0
		navalHitCue.TextStrokeTransparency = 0.15
		navalHitCue.Visible = true
		navalHitCue.Position = UDim2.fromScale(0.5, centerY)
		navalHitCueScale.Scale = if milestone then 1.20 else 1.13
		navalCue.pop = TweenService:Create(navalHitCueScale, TweenInfo.new(0.13, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		navalCue.pop:Play()
		navalCue.timer = task.delay(if milestone then 0.75 else 0.43, function()
			conns[coroutine.running()] = nil
			navalCue.timer = nil
			if finished or navalCue.serial ~= serial or not navalHitCue.Parent then return end
			navalCue.fade = TweenService:Create(navalHitCue, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, centerY - 0.045),
			})
			navalCue.fade:Play()
		end)
		conns[navalCue.timer] = navalCue.timer
	end
	skillPop = popText
	skillFx = function(id, dur)
		if not finished then FX.skill(me, id, dur) end
	end
	-- 피해 숫자: 맞은 배 위로 빨간(내 배)·노란(적) 숫자가 떠올랐다 사라진다
	dmgPop = function(toPlayer, amount)
		local sh = if toPlayer then me else foe
		if finished or not sh or amount <= 0 then
			return
		end
		-- [전술 원주 피격 반응] 실제 피해 숫자가 발생했을 때만 펄스를 준다.
		if toPlayer then
			rangeRing.hitUntil = os.clock() + 0.55
		else
			rangeRing.impactUntil = os.clock() + 0.48
		end
		-- [피해 방향] 표시용 실제 피격 방향과 피격 횟수만 기록한다. HP·서버 판정은 바꾸지 않는다.
		local incoming = if toPlayer then foe.pos - me.pos else me.pos - foe.pos
		local facing = Vector3.new(math.cos(sh.theta), 0, math.sin(sh.theta))
		sh.lastHitSide = if facing:Cross(incoming).Y >= 0 then 1 else -1
		sh.damageHits = (sh.damageHits or 0) + 1
		-- [포격 연타] 실제 명중과 기존 3.2초 규칙 유지.
		if not toPlayer and not opts.cardOnly then
			local nowHit = os.clock()
			navalHitStreak = if nowHit - navalHitAt <= 3.2 then navalHitStreak + 1 else 1
			navalHitAt = nowHit
			if navalHitStreak >= 2 then
				local accent = if navalHitStreak >= 10 then Color3.fromRGB(255, 125, 105)
					elseif navalHitStreak >= 5 then Color3.fromRGB(255, 187, 91)
					else Color3.fromRGB(255, 235, 154)
				popText(string.format("포격 %d연타!", navalHitStreak), accent, navalHitStreak % 5 == 0, true)
			end
			if navalHitStreak == 3 or navalHitStreak == 5 or navalHitStreak == 10 then
				Sfx.play(if navalHitStreak >= 10 then "sfx_horn" else "sfx_card_ring",
					if MOBILE_VFX then 0.26 else 0.40,
					if navalHitStreak >= 10 then 1.12 else 1.30, "sfx_bell")
			end
		elseif toPlayer then
			navalHitStreak = 0
			if navalCue.streak then
				navalCue.serial += 1
				if navalCue.fade then navalCue.fade:Cancel() end
				if navalCue.pop then navalCue.pop:Cancel() end
				if navalCue.timer then
					conns[navalCue.timer] = nil
					task.cancel(navalCue.timer)
					navalCue.timer = nil
				end
				navalHitCue.Visible = false
				navalCue.streak = false
			end
		end
		local v, on = cam:WorldToViewportPoint(ORIGIN + sh.pos + Vector3.new((math.random() - 0.5) * 12, 16, 0))
		if not on then
			return
		end
		local inset = game:GetService("GuiService"):GetGuiInset()
		local l = label(gui, "-" .. tostring(amount), 28, if toPlayer then Color3.fromRGB(255, 110, 96) else Color3.fromRGB(255, 226, 110))
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size = UDim2.fromOffset(120, 36)
		l.Position = UDim2.fromOffset(v.X - inset.X, v.Y - inset.Y)
		l.Font = Enum.Font.GothamBold
		l.TextStrokeColor3 = Color3.fromRGB(16, 22, 30)
		l.TextStrokeTransparency = 0.82
		l.ZIndex = 22
		local TS = game:GetService("TweenService")
		TS:Create(l, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = l.Position - UDim2.fromOffset(0, 54), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		local removeTimer = task.delay(1.2, function()
			conns[coroutine.running()] = nil
			if l.Parent then l:Destroy() end
		end)
		conns[removeTimer] = removeTimer
	end
	-- [맵 보급 안내] 실제 보급품과 접촉 위험을 배의 선수 기준 방향과 함께 표시한다.
	local pickupCue = label(gui, "", if battleViewport.X < 480 then 13 else 15, Color3.fromRGB(156, 239, 247))
	pickupCue.Name = "NavalPickupDirection"
	pickupCue.AnchorPoint = Vector2.new(1, 0)
	pickupCue.Position = UDim2.new(1, -12, 0, 94)
	pickupCue.Size = UDim2.fromOffset(if battleViewport.X < 480 then 158 else 200, 27)
	pickupCue.TextXAlignment = Enum.TextXAlignment.Center
	pickupCue.Font = Enum.Font.GothamBlack
	pickupCue.TextStrokeColor3 = Color3.fromRGB(13, 24, 35)
	pickupCue.TextStrokeTransparency = 0.36
	pickupCue.BackgroundColor3 = Color3.fromRGB(18, 36, 48)
	pickupCue.BackgroundTransparency = 0.28
	pickupCue.ZIndex = 18
	pickupCue.Visible = false
	Instance.new("UICorner", pickupCue).CornerRadius = UDim.new(0, 8)

	-- [실시간 해전 소품] 배·발사 판정과 분리된 한 장면의 환경만 관리한다.
	FX.arenaStyles = {
		water = {group="Naval", asset="bottle-large", name="NavalWaterBottle", mark="물병", cue="물병", size=9, color=Color3.fromRGB(149, 239, 255)},
		mine = {group="Relics", asset="weapon-bomb", name="NavalDriftingMine", mark="기뢰 · 접촉 위험", cue="기뢰 주의", size=7, color=Color3.fromRGB(255, 153, 124)},
		barrel = {group="Naval", asset="barrel", name="NavalExplosiveBarrel", mark="폭발통 · 접근 주의", cue="폭발통", size=8, color=Color3.fromRGB(255, 217, 124)},
	}

	function FX.removeArenaProp(i)
		local item = table.remove(FX.items, i)
		if item.marker.Parent then item.marker:Destroy() end
		if item.model.Parent then item.model:Destroy() end
	end

	function FX.clearArenaProps()
		for i = #FX.items, 1, -1 do FX.removeArenaProp(i) end
		if pickupCue.Visible then pickupCue.Visible = false end
	end

	function FX.armArenaBarrel(item, now)
		if not item.model.Parent or not ArenaProps.arm(item, now) then return end
		item.sign.Text = "폭발 임박 · 멀어지세요"
		item.sign.TextColor3 = Color3.fromRGB(255, 152, 122)
		popText("폭발통 작동 · 멀어지세요", Color3.fromRGB(255, 216, 139))
		FX.shockRing(ORIGIN + item.pos, Color3.fromRGB(255, 198, 93), 13, 0.6)
		Sfx.play("sfx_bell", 0.45, 1.10)
	end

	function FX.arenaSplash(to, now)
		-- Existing flagship projectiles can arm a barrel only at the actual water impact.
		-- No targeting override, closest-prop guess, ship-hit diversion or bonus hit count.
		if not RT or not rt or rt.ended or phase ~= "duel" or finished then return end
		for _, item in FX.items do
			if item.kind == "barrel" and item.model.Parent and not item.burstAt then
				local delta = to - item.pos
				if ArenaProps.splashTouches(delta.X, delta.Y, delta.Z, item.radius + 0.7) then
					FX.armArenaBarrel(item, now)
					return
				end
			end
		end
	end

	function FX.spawnArenaProp(kind, now, heading, right)
		for _, item in FX.items do if item.kind == kind then return end end
		local style = FX.arenaStyles[kind]
		local library = ReplicatedStorage:FindFirstChild("MareAssets")
		local group = library and library:FindFirstChild(style.group)
		local tpl = group and group:FindFirstChild(style.asset)
		if not (AssetIds[style.group .. "/" .. style.asset] and tpl and tpl:IsA("Model")) then return end
		local offset = heading * math.random(55, 85) + right * math.random(-38, 38)
		local pos = Vector3.new(math.clamp(me.pos.X + offset.X, -350, 350), 0, math.clamp(me.pos.Z + offset.Z, -350, 350))
		if (pos - me.pos).Magnitude < 31 or (pos - foe.pos).Magnitude <= 24 then return end
		for _, item in FX.items do if (pos - item.pos).Magnitude < 19 then return end end
		local model = tpl:Clone()
		local adorn
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
				local mesh = d:FindFirstChildOfClass("SpecialMesh")
				if not adorn and d.Transparency < 0.95 and ((d:IsA("MeshPart") and d.MeshId ~= "")
					or (mesh and mesh.MeshType == Enum.MeshType.FileMesh and mesh.MeshId ~= "")) then adorn = d end
			end
		end
		if not adorn then model:Destroy(); return end
		model.Name = style.name
		model.Parent = folder
		local size
		local scaled = pcall(function()
			local _, ext = model:GetBoundingBox()
			local longest = math.max(ext.X, ext.Y, ext.Z)
			assert(longest > 0.01)
			model:ScaleTo(model:GetScale() * style.size / longest)
			local box
			box, size = model:GetBoundingBox()
			local bottom = box.Position - Vector3.new(0, size.Y * 0.5, 0)
			model:PivotTo(CFrame.new(ORIGIN + pos + Vector3.new(0, 0.7, 0) - bottom) * model:GetPivot())
		end)
		if not scaled then model:Destroy(); return end
		model:SetAttribute("NavalPickupKind", kind)
		local glow = Instance.new("Highlight")
		glow.FillColor, glow.OutlineColor = style.color, style.color
		glow.FillTransparency, glow.OutlineTransparency = 0.82, 0.17
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Adornee, glow.Parent = model, model
		local mark = Instance.new("BillboardGui")
		mark.Name = "NavalPickupName"
		mark.Adornee = adorn
		mark.Size = UDim2.fromOffset(if MOBILE_VFX then 184 else 202, 35)
		mark.StudsOffsetWorldSpace = Vector3.new(0, math.max(5.3, size.Y * 0.64), 0)
		mark.AlwaysOnTop, mark.MaxDistance = true, 250
		mark.Parent = gui
		local sign = label(mark, style.mark, if MOBILE_VFX then 17 else 18, style.color)
		sign.Size = UDim2.fromScale(1, 1)
		sign.Font = Enum.Font.GothamBlack
		sign.TextStrokeColor3, sign.TextStrokeTransparency = Color3.fromRGB(17, 27, 35), 0.18
		table.insert(FX.items, {
			kind = kind, pos = pos, origin = pos, model = model, marker = mark, sign = sign,
			pivot = model:GetPivot(), expires = now + 30, born = now,
			radius = math.clamp(math.max(size.X, size.Z) * 0.5, 1.5, 4.5),
			-- Predetermined drift, not a homing object. World position is the same for visibility and contact.
			drift = if kind == "mine" then -heading * 6.0 + right * math.random(-1, 1) else Vector3.zero,
			phase = math.random() * 6.28,
		})
	end

	function FX.itemsStep(now)
		if not RT or not rt or rt.ended or phase ~= "duel" or finished then
			FX.clearArenaProps()
			return
		end
		local heading = Vector3.new(math.cos(me.theta), 0, math.sin(me.theta))
		local right = Vector3.new(-heading.Z, 0, heading.X)
		if now >= FX.nextItemAt then
			FX.nextItemAt = now + (if MOBILE_VFX then 13 else 11)
			if #FX.items < 3 then
				FX.itemSerial += 1
				-- Boss, fort and escorted scripted encounters keep the bottle only.
				local kind = if opts.isBoss or opts.enemyKind == "fort" or opts.escort then "water" else ArenaProps.kind(FX.itemSerial)
				FX.spawnArenaProp(kind, now, heading, right)
			end
		end
		local pickupRadius = math.max(12, me.length * 0.25)
		local bobTime = now * 1.9
		for i = #FX.items, 1, -1 do
			local item = FX.items[i]
			if not item.model.Parent or ArenaProps.expired(item, now) then
				FX.removeArenaProp(i)
				continue
			end
			if item.kind == "mine" then
				local nextPos = item.origin + item.drift * math.clamp(now - item.born, 0, 30)
				item.pos = Vector3.new(math.clamp(nextPos.X, -350, 350), 0, math.clamp(nextPos.Z, -350, 350))
			end
			local delta = item.pos - me.pos
			local waterPickup = item.kind == "water" and (me.pos - item.pos).Magnitude <= pickupRadius
			local contact = item.kind ~= "water" and ArenaProps.touches(delta.X, delta.Z, heading.X, heading.Z, me.length, item.radius)
			local burst = item.kind == "barrel" and item.burstAt ~= nil and now >= item.burstAt
			local pos = ORIGIN + item.pos
			if waterPickup or (contact and item.kind == "mine") or burst then
				-- Commit local consumption before any cue. No repeated touch, loss, win or reward request.
				FX.removeArenaProp(i)
				if waterPickup then
					local relief = 0
					for _, sk in SKILLS do
						local was = skillReady[sk.id]
						skillReady[sk.id] = math.max(now, skillReady[sk.id] - 5)
						relief = math.max(relief, was - skillReady[sk.id])
					end
					me.supportCue("energy", true)
					Sfx.play("sfx_card_ring", 0.54, 1.32, "sfx_bell")
					popText(if relief >= 4.95 then "물병 · 재사용 -5초" elseif relief > 0.05 then string.format("물병 · 재사용 -%.1f초", relief)
						else "물병 획득 · 기술 준비 완료", Color3.fromRGB(149, 239, 255))
					FX.burst(pos + Vector3.new(0, 3, 0), nil, {
						{ tex = "spark", c0 = Color3.fromRGB(145, 247, 250), c1 = Color3.fromRGB(240, 255, 255),
							s0 = 0.55, s1 = 0.04, life = 0.55, v0 = 12, v1 = 23,
							spread = 130, glow = 0.9, n = if MOBILE_VFX then 5 else 11 },
					})
				elseif item.kind == "mine" then
					FX.arenaSlowUntil = math.max(FX.arenaSlowUntil or 0, now + 1.2)
					FX.waterColumn(pos, me.fx, 1.15)
					FX.shockRing(pos, Color3.fromRGB(255, 172, 127), 14, 0.45)
					Sfx.play("sfx_naval_ram", 0.56, 0.95, "sfx_naval_splash")
					popText("기뢰 접촉 · 잠시 감속", Color3.fromRGB(255, 175, 144))
				else
					FX.splinters(pos + Vector3.new(0, 2.2, 0), if MOBILE_VFX then 5 else 9)
					FX.smoke(pos + Vector3.new(0, 2, 0), 2, 1.7, true)
					FX.shockRing(pos, Color3.fromRGB(255, 196, 100), 22, 0.57)
					Sfx.play("sfx_naval_ram", 0.62, 0.91, "sfx_creak")
					if ArenaProps.touches(delta.X, delta.Z, heading.X, heading.Z, me.length, 12) then
						local special = SKILLS[2].id
						local before = skillReady[special]
						skillReady[special] = math.max(before, now + 1.8)
						popText(if before < now + 1.8 then "폭발통 · 특화 사용 잠시 지연" else "폭발통 폭발 범위", Color3.fromRGB(255, 217, 124))
					end
				end
			else
				if contact and item.kind == "barrel" then FX.armArenaBarrel(item, now) end
				item.model:PivotTo((item.pivot + (item.pos - item.origin)) * CFrame.new(0, math.sin(bobTime + item.phase) * 0.42, 0)
					* CFrame.Angles(0, math.sin(now + item.phase) * 0.10, 0))
			end
		end
		-- A lit barrel warning takes priority; all other labels reuse the 5 Hz distance calculation.
		if now >= (FX.pickupCueAt or 0) then
			FX.pickupCueAt = now + 0.20
			local closest, nearestDist = nil, math.huge
			for _, entry in FX.items do
				if entry.model.Parent then
					local dist = (entry.pos - me.pos).Magnitude
					local urgent = entry.burstAt ~= nil
					if not closest or (urgent and not closest.burstAt)
						or (urgent == (closest.burstAt ~= nil) and dist < nearestDist) then closest, nearestDist = entry, dist end
				end
			end
			local visible = closest ~= nil
			if pickupCue.Visible ~= visible then pickupCue.Visible = visible end
			if closest then
				local course = closest.pos - me.pos
				local courseUnit = if nearestDist > 0.1 then course.Unit else Vector3.zero
				local front = if nearestDist > 0.1 then courseUnit:Dot(heading) else 1
				local side = courseUnit:Dot(right)
				local direction = if front > 0.55 then "앞" elseif front < -0.55 then "뒤"
					elseif side >= 0 then "우현" else "좌현"
				local style = FX.arenaStyles[closest.kind]
				local text = if closest.burstAt then string.format("%s · 폭발 임박 %.1f초", direction, math.max(0, closest.burstAt - now))
					else string.format("%s · %s %dm", direction, style.cue, math.floor(nearestDist + 0.5))
				local color = if closest.burstAt then Color3.fromRGB(255, 154, 130) else style.color
				if pickupCue.Text ~= text then pickupCue.Text = text end
				if pickupCue.TextColor3 ~= color then pickupCue.TextColor3 = color end
			end
		end
	end

	-- 돛대가 부러져 바다로 쓰러진다 (체력이 크게 줄어든 첫 순간)
	local function dismast(sh)
		sh.dismasted = true
		local base = ORIGIN + sh.pos + Vector3.new(0, 6, 0)
		local dirSide = if math.random() < 0.5 then 1 else -1
		Sfx.play("sfx_creak", 0.7, 0.7)
		FX.splinters(base + Vector3.new(0, 4, 0), 14)
		FX.smoke(base + Vector3.new(0, 3, 0), 3, 3.2, true)
		shake = math.max(shake, 2)
		kick = math.max(kick, 8)
		-- 기존 원통·평판 대신 승인된 돛대/삭구/돛/깃발 원본 전체를 사용한다.
		local lib = ReplicatedStorage:FindFirstChild("MareAssets")
		local naval = lib and lib:FindFirstChild("Naval")
		local template = naval and AssetIds["Naval/mast-ropes"] and naval:FindFirstChild("mast-ropes")
		if not (template and template:IsA("Model")) then
			template = naval and AssetIds["Naval/mast"] and naval:FindFirstChild("mast")
		end
		local rig = if template and template:IsA("Model") then template:Clone() else nil
		local offset, height
		if rig then
			local ok = pcall(function()
				local _, size = rig:GetBoundingBox()
				assert(size.Y > 0.01 and rig:FindFirstChildWhichIsA("MeshPart", true))
				rig:ScaleTo(rig:GetScale() * math.clamp(sh.length * 0.48, 12, 24) / size.Y)
				local box, scaled = rig:GetBoundingBox()
				height = scaled.Y
				local bottom = box.Position - Vector3.new(0, height * 0.5, 0)
				offset = CFrame.new(bottom):ToObjectSpace(rig:GetPivot())
				for _, piece in rig:GetDescendants() do
					if piece:IsA("BasePart") then
						piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery = true, false, false, false
					end
				end
				rig.Name = "NavalDismastedRig"
				rig:PivotTo(CFrame.new(base) * CFrame.Angles(0, -sh.theta, 0) * offset)
				rig.Parent = folder
			end)
			if not ok then rig:Destroy(); rig = nil end
		end
		-- No slowdown for a missing visual, starting damage, or a playback ship.
		if rig and rt and not rt.ended and phase == "duel" then
			NavalFeel.confirmDismast(if sh == me then rt.feel.player else rt.feel.opponent, os.clock())
		end
		local t0 = os.clock()
		local heading = CFrame.Angles(0, -sh.theta, 0)
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if finished or not folder.Parent or (rig and not rig.Parent) then
				conn:Disconnect()
				conns[conn] = nil
				if rig and rig.Parent then rig:Destroy() end
				return
			end
			local k = math.clamp((os.clock() - t0) / 1.6, 0, 1)
			local cf = CFrame.new(base - Vector3.new(0, k * 4, 0)) * heading * CFrame.Angles(0, 0, k * k * 1.45 * dirSide)
			if rig then rig:PivotTo(cf * offset) end
			if k >= 1 then
				conn:Disconnect()
				conns[conn] = nil
				local tip = cf:PointToWorldSpace(Vector3.new(0, (height or 18) * 0.8, 0))
				FX.splash(Vector3.new(tip.X, 0, tip.Z))
				Sfx.play("sfx_naval_splash", 0.7, 0.75)
				shake = math.max(shake, 1.2)
				if rig then
					FX.effectTimers[rig] = task.delay(2.5, function()
						FX.effectTimers[rig] = nil
						if rig.Parent then rig:Destroy() end
					end)
				end
			end
		end)
		conns[conn] = conn
	end
	-- [포격 시네마] 함선 중앙이 아닌 실제 좌·우 선측 포구에서 번갈아 발사한다.
	local function shoot(fromPos, toPos, fx, nc, hitTest, splashScale)
		nc = nc or NC.demi
		local from = ORIGIN + fromPos + Vector3.new(0, 7, 0)
		local shooter = nil
		do
			local nearest = nil
			local nearestDistance = 6
			for _, group in { { me, foe }, allies, escorts } do
				for _, sh in group do
					local gap = (fromPos - sh.pos).Magnitude
					if gap < nearestDistance then nearest, nearestDistance = sh, gap end
				end
			end
			if nearest then
				shooter = nearest
				local heading = Vector3.new(math.cos(nearest.theta), 0, math.sin(nearest.theta))
				local broadside = Vector3.new(-heading.Z, 0, heading.X)
				local aim = toPos - fromPos
				local sign = if broadside:Dot(aim) >= 0 then 1 else -1
				local barrel = (math.random() - 0.5) * nearest.length * 0.55
				from += broadside * sign * math.min(5, nearest.length * 0.11) + heading * barrel
			end
		end
		-- 기존 전투의 실제 명중 판정·피해량을 유지한다. 모델의 비행 경로만 풍부하게 그린다.
		local hullHit = fx ~= nil
		local to = ORIGIN + toPos + Vector3.new(
			(math.random() - 0.5) * 10,
			if hullHit then 6 + math.random() * 3 else 0.4,
			(math.random() - 0.5) * 6
		)
		-- [함종별 포성] 소형선은 날카롭게, 대형함은 낮고 무겁게. 등록된 원본 효과음만 층층이 재생한다.
		local style = if shooter then shooter.fx else DEFAULT_FX
		local stage = math.clamp(style.stage or 2, 1, 6)
		local nearShip = (fromPos - me.pos).Magnitude < 110
		Sfx.play("sfx_naval_cannon", (if nearShip then 0.71 else 0.42) + stage * 0.02,
			1.13 - stage * 0.045 + math.random() * 0.08, "sfx_cannon")
		if stage >= 4 and nearShip and not MOBILE_VFX then
			Sfx.play("sfx_cannon", 0.26 + stage * 0.025, 0.82 - stage * 0.016)
		end
		-- [포탄 비행] 발사 시 확정된 방향 벡터를 비행·피격 연출에서 재사용한다.
		local flightDelta = to - from
		if shooter == me and opts.shipRefit and opts.shipRefit.cannonId then
			style = table.clone(style)
			style.fittedCannonId = opts.shipRefit.cannonId
		end
		FX.muzzle(from, flightDelta.Unit, style, nc)
		-- [실제 포구 반동] 발사한 승인 선체 메시의 포격 방향만 기록한다. 속도·피해·장전은 변경하지 않는다.
		if shooter then
			local fireAxis = toPos - fromPos
			local shipRight = Vector3.new(-math.sin(shooter.theta), 0, math.cos(shooter.theta))
			shooter.recoilAt = os.clock()
			shooter.recoilSide = if shipRight:Dot(fireAxis) >= 0 then -1 else 1
			shooter.recoilForce = math.clamp(nc.ball * 0.11, 0.08, 0.26)
		end
		if nearShip and stage >= 2 and not MOBILE_VFX then
			local timer = task.delay(math.min(0.22, nc.dur * 0.40), function()
				conns[coroutine.running()] = nil
				if not finished then Sfx.play("sfx_sail_fabric", 0.13, 1.35 + stage * 0.025) end
			end)
			conns[timer] = timer
		end
		if stage >= 5 and not MOBILE_VFX then
			local timer = task.delay(0.14, function()
				conns[coroutine.running()] = nil
				if not finished then Sfx.play("sfx_cannon", 0.25, 0.78) end
			end)
			conns[timer] = timer
		end
		shake = math.max(shake, if hullHit then 0.7 else 0.35)
		kick = math.max(kick, nc.ball * 1.6)
		if hullHit then
			local timer = task.delay(0.9, function()
				conns[coroutine.running()] = nil
				if not finished then
					Sfx.play("sfx_cannon_reload", 0.34, 0.95 + math.random() * 0.1)
				end
			end)
			conns[timer] = timer
		end
		-- [발사 펄스] 우리 기함 실제 포구에서 발사된 경우 사거리 나침반이 순간적으로 밝아진다.
		if shooter == me then
			rangeRing.volleyUntil = os.clock() + 0.36
		end
		-- 발사 화염·조명은 FX.muzzle 입자가 담당한다. 구형 광구를 중복 생성하지 않는다.
		local ball = part(folder, Vector3.new(nc.ball, nc.ball, nc.ball), CFrame.new(from), Color3.fromRGB(30, 30, 34), Enum.Material.Metal, Enum.PartType.Ball)
		FX.projectile(ball, nc, style)
		-- 수면 그림자는 PC에서만 표시한다. 모바일에서는 비행 궤적을 우선한다.
		-- [탄도 그림자] 임의 납작한 원통을 만들지 않고 실제 포탄+꼬리만 표시한다.
		local t0 = os.clock()
		local dur = nc.dur
		local conn
		conn = RunService.Heartbeat:Connect(function()
			-- 장면 종료·교체 후에는 이전 포탄의 프레임 계산과 명중 효과를 중단한다.
			if finished or not folder.Parent or not ball.Parent then
				conn:Disconnect()
				conns[conn] = nil
				if ball.Parent then ball:Destroy() end
				return
			end
			local u = math.clamp((os.clock() - t0) / dur, 0, 1)
			local angle = u * math.pi
			local bpos = from:Lerp(to, u) + Vector3.new(0, math.sin(angle) * nc.arc, 0)
			local velocity = flightDelta + Vector3.new(0, math.cos(angle) * nc.arc * math.pi, 0)
			local frame = CFrame.lookAt(bpos, bpos + velocity.Unit)
			if ball.CFrame ~= frame then ball.CFrame = frame end
			if u >= 1 then
				conn:Disconnect()
				conns[conn] = nil
				ball:Destroy()
				if finished then
					return
				end
				-- 실시간 포탄은 기존 명중 판정이 확인된 뒤에만 선체 효과를 낸다.
				local hit = hullHit and (not hitTest or hitTest())
				if shooter == me and not hullHit then FX.arenaSplash(to - ORIGIN, os.clock()) end
				if hit then
					Sfx.play("sfx_naval_hull_hit", 0.72 + stage * 0.026, 1.05 - stage * 0.03 + math.random() * 0.08, "sfx_hit")
					Sfx.play("sfx_naval_wood", 0.45 + stage * 0.025, 1.12 - stage * 0.037, "sfx_creak")
					if math.random() < 0.42 then
						Sfx.play(if stage >= 4 then "sfx_rope_release" else "sfx_creak", 0.25, 0.78 + math.random() * 0.4)
					end
					if stage >= 4 and not MOBILE_VFX then
						Sfx.play("sfx_metal_clash", 0.23, 0.85, "sfx_hit")
					end
				else
					Sfx.play("sfx_naval_splash", 0.50 + nc.ball * 0.11, 1.1 - nc.ball * 0.1, "sfx_splash")
					if nc.ball >= 1.5 then Sfx.play("sfx_splash", 0.22, 1.16 + math.random() * 0.18) end
					if nc.ball >= 1.5 and not MOBILE_VFX then
						local timer = task.delay(0.15, function()
							conns[coroutine.running()] = nil
							if not finished and folder.Parent then Sfx.play("sfx_splash", 0.22, 0.85) end
						end)
						conns[timer] = timer
					end
				end
				if hit then
					-- [선체 피격 무게감] 실제 적중 때만 상대 승인 선체의 표시 Pivot에 감쇠 충격을 전달한다.
					local struck = if shooter == me then foe elseif shooter == foe then me else nil
					if struck then
						local broadside = Vector3.new(-math.sin(struck.theta), 0, math.cos(struck.theta))
						struck.impactAt = os.clock()
						struck.impactSide = if broadside:Dot(flightDelta) >= 0 then 1 else -1
						struck.impactPower = math.clamp(nc.ball * 0.15, 0.09, 0.30)
					end
					FX.splinters(to, if MOBILE_VFX then 5 else 5 + stage * 2)
					FX.impact(to, nc.ball, style, nc)
					shake = math.max(shake, 1.3)
					kick = math.max(kick, 5 + nc.ball)
					if not hitTest and to.Y <= ORIGIN.Y + 9 then
						FX.splash(Vector3.new(to.X, ORIGIN.Y, to.Z), style, nc.ball * 0.78)
					end
				else
					local power = nc.ball * (splashScale or 1)
					if MOBILE_VFX and splashScale and splashScale < 0.8 then
						FX.waterColumn(Vector3.new(to.X, ORIGIN.Y + 0.35, to.Z), style, power)
					else
						local flight = Vector3.new(velocity.X, 0, velocity.Z)
						FX.splash(to, style, power, if flight.Magnitude > 0 then flight.Unit else nil)
					end
				end
				-- 충돌 시 거대한 광구·회색 공 대신 위의 실제 파편·입자 폭발과 물결만 사용한다.
				-- 별도 프레임 연결을 만들지 않아 모바일 부하도 줄인다.
				if hit then
					fx()
				end
			end
		end)
		conns[conn] = conn
	end

	local function forward(theta)
		return Vector3.new(math.cos(theta), 0, math.sin(theta))
	end
	-- sink: nil 또는 { k = 0~1 침몰 진행, side = ±1 기우는 쪽 }
	local function poseShip(sh, t, sink, seaMood)
		if sh.nightLamp and t >= (sh.nextNightAt or 0) then
			sh.nextNightAt = t + 0.5
			sh.nightLamp.Enabled = folder:GetAttribute("NavalTimePhase") == "night" and not sink
		end
		-- 방향을 틀면 바깥쪽으로 기울고(롤), 속도가 붙으면 선수가 살짝 든다. 피해가 쌓이면 한쪽으로 기울며 가라앉는다.
		local dTheta = (sh.theta - (sh.lastTheta or sh.theta) + math.pi) % (math.pi * 2) - math.pi
		sh.lastTheta = sh.theta
		-- [함종별 관성] 작은 배는 조타에 즉시 반응하고, 대형선은 묵직하게 따라온다.
		local hullWeight = math.clamp((sh.length - 26) / 35, 0, 1)
		sh.roll = (sh.roll or 0) + (math.clamp(dTheta * 9, -0.3, 0.3) - (sh.roll or 0)) * (0.15 - hullWeight * 0.07)
		local hp = sh.hp or 1
		local heel = (1 - hp) * 0.28 * (sh.heelSide or 1)
		local pitch = math.clamp((sh.speed or 0) / 90, 0, 0.1) + math.sin(t * 0.9 + sh.length) * 0.03
		-- [발사 순간 반동] 실제 모델 Pivot만 아주 짧게 흔들린 뒤 감쇠한다.
		if sh.recoilAt then
			local age = t - sh.recoilAt
			if age >= 0 and age < 0.50 then
				local pulse = math.exp(-age * 9) * math.sin(age * 23)
				heel += (sh.recoilSide or 1) * (sh.recoilForce or 0.1) * pulse
				pitch += (sh.recoilForce or 0.1) * 0.32 * pulse
			end
		end
		-- [명중 반동] 피해·전투 속도는 그대로 두고 맞은 선체만 잠시 밀렸다 복원된다.
		if sh.impactAt then
			local age = t - sh.impactAt
			if age >= 0 and age < 0.72 then
				local impulse = (sh.impactPower or 0.12) * math.exp(-age * (4.5 + hullWeight)) * math.sin(age * 16)
				heel += (sh.impactSide or 1) * impulse
				pitch -= impulse * 0.58
			end
		end
		local dip, rollAdd, pitchAdd = -(1 - hp) * 1.6, 0, 0
		if sh.bossDiveStart and t < sh.bossDiveStart + 0.9 and not sink then
			local k = math.clamp((t - sh.bossDiveStart) / 0.9, 0, 1)
			dip -= math.sin(k * math.pi) * 16
		end
		if sink then
			-- [5가지 선체 침몰] 기존 승인 모델의 Pivot만 움직인다. 함종·피격 방향·화재 상태를 반영한다.
			local k = sink.k
			local mode = sink.mode or "bow"
			dip -= k * k * (12 + sh.length * 0.24)
			if mode == "bow" then
				pitchAdd, rollAdd = -k * 0.85, sink.side * k * 0.22
			elseif mode == "stern" then
				pitchAdd, rollAdd = k * 0.82, sink.side * k * 0.20
			elseif mode == "capsize" then
				rollAdd, pitchAdd = sink.side * k * 1.85, -k * 0.12
				dip -= math.max(0, k - 0.48) * 9
			elseif mode == "fire" then
				rollAdd, pitchAdd = sink.side * k * 0.62, -k * 0.36
				dip += (1 - k) * k * 3.5
			elseif mode == "mast" then
				rollAdd, pitchAdd = sink.side * k * 1.12, -k * 0.68
			elseif mode == "kraken" then
				rollAdd = math.sin(k * math.pi * 4) * (1 - k) * 0.52
				pitchAdd = -k * 0.42
				dip += math.sin(k * math.pi) * 5
			elseif mode == "sea_serpent" then
				pitchAdd = math.sin(k * math.pi) * 0.85 - k * 0.8
				rollAdd = math.sin(k * math.pi * 2) * 0.35
			elseif mode == "siren" then
				rollAdd = math.sin(k * math.pi * 2) * (1 - k) * 0.22
				dip += math.sin(k * math.pi) * 3
			elseif mode == "ghost_ship" then
				rollAdd, pitchAdd = sink.side * k * 0.24, -k * 0.18
				dip += k * (1 - k) * 6
			end
		end
		-- [다중 파도·함종별 부력] 서로 다른 파동의 위상과 선박 위치를 사용해 물결을 입체적으로 탄다.
		-- 대형선은 작은 파도를 덜 타고, 소형선은 선수·선미가 더 크게 흔들린다. 물리 판정은 불변.
		local swell = if seaMood == "storm" then 1.48 elseif seaMood == "rain" then 0.86 else 0.52
		local rate = if seaMood == "storm" then 1.85 elseif seaMood == "rain" then 1.5 else 1.28
		local swellTime = t * rate + sh.pos.X * 0.016 + sh.pos.Z * 0.013 + sh.length * 0.24
		local crossTime = t * rate * 0.67 - sh.pos.X * 0.011 + sh.pos.Z * 0.019 + sh.length * 0.11
		local buoyancy = 1 - hullWeight * 0.43
		local crossCos = if seaMood == "card" then 0 else math.cos(crossTime)
		local heave = if seaMood == "card" then math.sin(t * 1.3 + sh.length) * 0.5
			else (math.sin(swellTime) * 0.73 + crossCos * 0.27) * swell * buoyancy
		local seaRoll = if seaMood == "card" then 0
			else (math.sin(swellTime * 0.64 + sh.theta) * 0.070 + crossCos * 0.038) * swell * buoyancy
		local seaPitch = if seaMood == "card" then 0
			else (math.cos(swellTime * 0.82) * 0.080 + math.sin(crossTime) * 0.046) * swell * buoyancy
		local bob = CFrame.new(0, heave + dip, 0)
			* CFrame.Angles(-sh.roll + heel + rollAdd + seaRoll, 0, pitch + pitchAdd + seaPitch)
		sh.model:PivotTo(CFrame.new(ORIGIN + Vector3.new(sh.pos.X, sh.y, sh.pos.Z)) * CFrame.Angles(0, -sh.theta, 0) * bob * sh.rot)
		-- [선박 항적] 이미 계산한 위치·속도만 읽고, 포격·선체 충돌·실제 항속은 바꾸지 않는다.
		if sh.wake and sh.wake.Parent and sh.wakeFx and t >= (sh.wakeNext or 0) then
			sh.wakeNext = t + (if MOBILE_VFX then 0.20 else 0.11)
			local heading = Vector3.new(math.cos(sh.theta), 0, math.sin(sh.theta))
			local stern = ORIGIN + sh.pos - heading * sh.length * 0.40 + Vector3.new(0, 0.3, 0)
			local wakeFrame = CFrame.lookAt(stern, stern - heading)
			if sh.wake.WorldCFrame ~= wakeFrame then sh.wake.WorldCFrame = wakeFrame end
			-- [항적 중복 갱신] 속도와 침몰 상태가 같으면 입자 속성을 다시 쓰지 않는다.
			local enabled = (sh.speed or 0) > 2 and not sink
			local rate = math.clamp((sh.speed or 0) * 0.75 * Pose.visualScale(), 1.5, 16 * Pose.visualScale())
			if sh.wakeFx.Enabled ~= enabled then sh.wakeFx.Enabled = enabled end
			if sh.wakeRate ~= rate then
				sh.wakeFx.Rate = rate
				sh.wakeRate = rate
			end
		end
	end

	-- 카드 대결 무대: 두 배 갑판 위에 로블록스 캐릭터 선원이 서 있고, 카드를 낼 때마다 그 줄의 병종이 움직인다
	local crews = { me = {}, foe = {} }
	local crewMode = { me = nil, foe = nil } -- { kind, untilT }
	-- [선원 종료 정리] 장면 소유 모델은 폴더가 제거하고 보관 참조도 함께 비운다.
	folder.Destroying:Connect(function()
		table.clear(crews.me)
		table.clear(crews.foe)
		table.clear(crewMode)
	end)
	local function spawnCrew(sh, side, coat, role)
		if finished or not folder.Parent or not sh.model.Parent then return end
		if sh.isSeaCreature then return end -- 괴물은 갑판 선원 생성 대상이 아니다.
		local box, size = sh.model:GetBoundingBox()
		local deckY = box.Position.Y - size.Y / 2 + size.Y * 0.3
		local along = size.X >= size.Z
		if opts.cardOnly and not sh.tabled then
			sh.tabled = true
			for _, d in sh.model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Transparency = 1
				end
			end
			local slab = part(folder, Vector3.new(size.X + 6, 1.4, size.Z + 6), CFrame.new(box.Position.X, deckY - 0.7, box.Position.Z), Color3.fromRGB(122, 84, 52), Enum.Material.WoodPlanks)
			slab.Name = "TavernTable"
		end
		local pivot = sh.model:GetPivot()
		for i = 1, (if MOBILE_VFX then 2 else 4) do
			if finished or not folder.Parent then return end
			local seed = i * 17 + (if side == "me" then 1 else 99)
			local ok, rig = pcall(Pose.createR15, folder, Vector3.zero, 0, coat, Random.new(seed), role, 5)
			-- 비동기 R15 생성은 중간 취소하지 않고 종료 후 도착한 모델만 해제한다.
			if finished or not folder.Parent then
				if ok and rig then rig:Destroy() end
				return
			end
			if ok and rig then
				for _, d in rig:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanQuery = false
					end
				end
				local slide = (i - 2.5) * (if along then size.X else size.Z) * 0.16
				local side2 = if i % 2 == 0 then 1.6 else -1.6
				local world = Vector3.new(box.Position.X + (if along then slide else side2), deckY + 2.6, box.Position.Z + (if along then side2 else slide))
				table.insert(crews[side], { rig = rig, off = pivot:ToObjectSpace(CFrame.new(world)), idx = i })
			end
		end
	end
	if opts.card and not opts.cardOnly then
		task.spawn(function()
			spawnCrew(me, "me", Color3.fromRGB(60, 87, 107), "Sailor")
			spawnCrew(foe, "foe", Color3.fromRGB(117, 48, 39), "Rogue")
		end)
	end
	local function crewAct(side, card)
		if not card then return end
		local kind = if card.special then "cheer" elseif card.row == "cannon" then "gun" elseif card.row == "ranged" then "shoot" else "melee"
		crewMode[side] = { kind = kind, untilT = os.clock() + 1.6 }
		local from, to = (if side == "me" then me else foe), (if side == "me" then foe else me)
		if kind == "gun" or kind == "shoot" then
			for k = 0, (if kind == "gun" then 2 else 0) do
				local timer = task.delay(0.25 + k * 0.22, function()
					FX.effectTimers[coroutine.running()] = nil
					if not finished then
						shoot(from.pos, to.pos, function() shake = 1.0 end)
					end
				end)
				FX.effectTimers[timer] = timer
			end
		else
			shake = 0.8
			Sfx.play("sfx_hit", 0.5, 1.3 + math.random() * 0.3)
		end
	end
	-- [실제 접현] 기존 R15 선원을 갑판에 재사용하고 검술 동작만 연출한다.
	-- 백병전 피해·승패·카드 상태에 간섭하지 않으며, 중복 소환은 막는다.
	local function updateCrews(now)
		-- [해전 백병전] 갑판에 별도 R15 인형을 만들지 않는다. 접현 연출과 카드 전용 선원만 유지한다.
		if #crews.me == 0 and #crews.foe == 0 then return end
		-- [선원 좌표 재사용] 양쪽 갑판이 이번 갱신의 선체 좌표를 공유한다.
		local mePivot, foePivot = me.model:GetPivot(), foe.model:GetPivot()
		for side, list in crews do
			if #list == 0 then continue end
			local mode = crewMode[side]
			local active = mode and now < mode.untilT
			local shipPivot = if side == "me" then mePivot else foePivot
			local otherPosition = if side == "me" then foePivot.Position else mePivot.Position
			for _, c in list do
				local pos = (shipPivot * c.off).Position
				local look = Vector3.new(otherPosition.X, pos.Y, otherPosition.Z)
				if (look - pos).Magnitude > 1 then
					c.rig:PivotTo(CFrame.lookAt(pos, look))
				end
				if active and mode.kind == "gun" then
					Pose.work(c.rig, "hammer", now + c.idx * 0.3)
				elseif active and (mode.kind == "melee" or mode.kind == "shoot") then
					Pose.makeR15Action(c.rig, if mode.kind == "shoot" then "shoot" else "attack", math.clamp(((now + c.idx * 0.15) % 0.8) / 0.4, 0, 1), now)
				elseif FX.boardingActive then
					Pose.makeR15Action(c.rig, "attack", math.clamp(((now + c.idx * 0.2) % 1.0) / 0.65, 0, 1), now)
				else
					Pose.makeR15Action(c.rig, "idle", 0, now + c.idx)
				end
			end
		end
	end

	local function steerToward(sh, targetTheta, dt, rate)
		local diff = (targetTheta - sh.theta + math.pi) % (math.pi * 2) - math.pi
		sh.theta += math.clamp(diff, -rate * dt, rate * dt)
	end

	local sinkStart = nil
	local loser = if RT then nil elseif opts.winner == "a" then "foe" elseif opts.winner == "b" then "me" else nil
	local fleeProgress, fleeTried = 0, false
	local nextFoeFire = os.clock() + 1.7
	local boardStart = nil
	local endAt = nil
	local melIdx = 0
	local lastT = os.clock()
	local escortFire = os.clock() + 3
	local nextHullSound = os.clock() + 5

	-- ===== 실시간 해전 규칙 =====
	local function rtFinish(w, why, board, boardLog)
		if not rt or rt.ended then
			return
		end
		rt.ended = true
		FX.outcomeReason = why
		local now = os.clock()
		local claim = {
			winner = w, reason = why, elapsed = now - rt.start,
			meHull = rt.meHull, foeHull = rt.foeHull, meCrew = rt.meCrew, foeCrew = rt.foeCrew, board = board,
		}
		local function setWinner(x)
			opts.winner = if x == "a" or x == "b" then x else nil
			loser = if x == "a" then "foe" elseif x == "b" then "me" else nil
			local mh, fh = math.clamp(rt.meHull / rt.meMax, 0.12, 1), math.clamp(rt.foeHull / rt.foeMax, 0.12, 1)
			if x == "a" then
				meEnd, foeEnd = mh, 0
			elseif x == "b" then
				meEnd, foeEnd = 0, fh
			else
				meEnd, foeEnd = mh, fh
			end
		end
		setWinner(w)
		-- 서버에 결과를 알리고, 서버가 확인한 승패를 따른다
		task.spawn(function()
			local res = if opts.onResult then opts.onResult(claim) else nil
			if res ~= nil and not finished then
				setWinner(res)
			end
		end)
		meleeQueue = {}
		for _, e in parseLog(boardLog or {}) do
			if e.kind == "melee" then
				table.insert(meleeQueue, e)
			end
		end
		melIdx = 0
		rt.sunk = board == nil
		boardStart = if board then now else now - 0.3
		phase = "board"
		FX.clearArenaProps()
		hint.Text = ""
		if board then
			subtitle.Text = if FX.boardingPhysical then "두 배가 접현했다! 백병전!" else "맞붙었다! 백병전!"
			Sfx.play("sfx_horn")
			Sfx.play("sfx_boarding_slash", 0.46, 1)
			if FX.boardingPhysical then
				-- Hull sound, recoil, and spray already ran on the actual first contact.
				FX.boardingActive = true
				Sfx.play("sfx_rope_pull", 0.38, 0.95, "sfx_creak")
			else
				FX.boarding() -- original non-ship boss encounter visual
			end
		else
			subtitle.Text = if w == "a" and opts.enemyKind == "fort" then "해안 요새 포대 파괴!" elseif w == "a" then "적선이 침몰한다!" elseif w == "b" then "우리 배가 가라앉는다..." else "서로 물러났다."
		end
	end
	local function rtDamage(toPlayer, amount, directEnemyVolley)
		if not rt or rt.ended or amount <= 0 then return end
		local before = if toPlayer then meHp else foeHp
		-- [2초 철벽] 실시간 해전 중 선체·선원 피해를 일시 차단. 서버 결과 신고에도 실제 남은 HP를 전달한다.
		if toPlayer and os.clock() < skillUntil.guard then
			if os.clock() >= (me.nextGuardCue or 0) then
				me.nextGuardCue = os.clock() + 0.65
				skillPop("철벽 방어!", Color3.fromRGB(149, 226, 255))
				Sfx.play("sfx_metal_clash", 0.48, 0.84, "sfx_hit")
				-- [실제 피해 차단] 공격 방향의 선측에 짧은 금속 불티·충격 파문만 표시한다.
				local right = Vector3.new(-math.sin(me.theta), 0, math.cos(me.theta))
				local side = if right:Dot(foe.pos - me.pos) >= 0 then 1 else -1
				local impact = ORIGIN + me.pos + right * side * math.min(5, me.length * 0.11)
				FX.burst(impact + Vector3.new(0, 6, 0), right * side, {
					{ tex = "spark", c0 = Color3.fromRGB(255, 241, 212), c1 = Color3.fromRGB(164, 158, 149),
						s0 = 0.55, s1 = 0.04, life = 0.30, v0 = 9, v1 = 21,
						spread = 60, axis = "forward", glow = 0.35, n = if MOBILE_VFX then 4 else 8,
						acc = Vector3.new(0, -18, 0) },
				})
				FX.shockRing(impact, Color3.fromRGB(230, 239, 240), 7, 0.28)
			end
			return
		end
		if toPlayer then
			navalSay("duty_pump", "충격을 분산시키겠소!", os.clock(), "pump")
			do
				local reduction = opts.sim.me.pumpReduction or 0
				local assignedPump = (opts.sim.me.duty or {}).pump or 0
				if assignedPump > 0 and math.clamp(reduction, 0, 0.8) > math.clamp(reduction - assignedPump, 0, 0.8) then
					me.supportCue("pump")
				end
			end
			amount = amount * (1 - math.clamp(opts.sim.me.pumpReduction or 0, 0, 0.8))
			rt.meHull = math.max(0, rt.meHull - amount)
			rt.meCrew = math.max(1, rt.meCrew - amount * 0.06)
			meHp = rt.meHull / rt.meMax
			gui:SetAttribute("NavalMeHull", rt.meHull)
			if meHp < 0.5 then CH.flash("pump") end
		else
			rt.foeHull = math.max(0, rt.foeHull - amount)
			rt.foeCrew = math.max(1, rt.foeCrew - amount * 0.06)
			foeHp = rt.foeHull / rt.foeMax
			if foe.patterns and rt.foeHull > 0 then
				local stage = BossDefs.phase(foeHp)
				if stage > foe.bossPhase then
					foe.bossPhase = stage
					foe.phaseLabel.Text = string.format("%d단계 · %s", stage, foe.patterns[stage].name)
					gui:SetAttribute("NavalBossPhase", stage)
					nextFoeFire = math.max(nextFoeFire, os.clock() + 0.5)
					popText(string.format("%d단계 돌입!", stage), Color3.fromRGB(255, 195, 105))
					Sfx.play("sfx_horn", 0.55, 0.8)
				end
			end
			gui:SetAttribute("NavalFoeHull", rt.foeHull) -- [검증용 읽기 전용] 피해 계산 불변
			if rt.hits % 3 == 1 then CH.flash("cannon") end
		end
		if not opts.isBoss and opts.enemyKind ~= "fort" and phase == "duel" then
			-- Local handling response from actual simulated whole-hull loss; never
			-- invent a particular rudder hit, modify HP again, or submit a new key.
			local ship = if toPlayer then me else foe
			NavalFeel.hullHit(if toPlayer then rt.feel.player else rt.feel.opponent, os.clock(),
				before, if toPlayer then meHp else foeHp, not ship.fx.rowed)
		end
		dmgPop(toPlayer, math.max(1, math.floor(amount + 0.5)))
		if toPlayer and directEnemyVolley then
			NavalFeel.cancelCounter(rt.feel)
			-- The enemy shot already shows a water burst at the warning point.
			-- Only this confirmed, unguarded hit reacts on the player's hull.
			local right = Vector3.new(-math.sin(me.theta), 0, math.cos(me.theta))
			local side = if right:Dot(foe.pos - me.pos) >= 0 then 1 else -1
			local sideHit = ORIGIN + me.pos + Vector3.new(0, 5, 0) + right * side * math.min(6, me.length * 0.16)
			me.impactAt, me.impactSide = os.clock(), -side
			me.impactPower = math.clamp((before - meHp) * 1.45, 0.11, 0.28)
			FX.splinters(sideHit, if MOBILE_VFX then 5 else 9)
			Sfx.play("sfx_naval_hull_hit", 0.74, 0.92, "sfx_hit")
		elseif toPlayer or opts.isBoss or opts.enemyKind == "fort" then
			Sfx.play(if toPlayer then "sfx_hit" else "sfx_naval_hull_hit", 0.7, 0.9 + math.random() * 0.2, "sfx_hit")
		end -- ordinary allied hits already play their hull sound in shoot()
		if rt.foeHull <= 0 then
			rt.foeHull = 0
			rtFinish("a", "sunk")
		elseif rt.meHull <= 0 then
			rt.meHull = 0
			rtFinish("b", "sunk")
		end
	end
	local function rtBoard()
		navalSay("duty_melee", "대열을 유지하고 돌격!", os.clock(), "melee")
		local fa = table.clone(opts.sim.me)
		fa.hull, fa.crew = math.max(1, rt.meHull), math.max(1, math.floor(rt.meCrew))
		local fb = table.clone(opts.sim.foe)
		fb.hull, fb.crew = math.max(1, rt.foeHull), math.max(1, math.floor(rt.foeCrew))
		local seed = math.random(1, 2000000000)
		local r2 = Combat.board(fa, fb, seed)
		me.supportCue("melee")
		local board = { seed = seed, meCrew = fa.crew, foeCrew = fb.crew }
		rt.meCrew, rt.foeCrew = r2.a.crew, r2.b.crew
		if r2.winner == "a" then
			rt.foeHull = 0
		elseif r2.winner == "b" then
			rt.meHull = 0
		end
		rtFinish(r2.winner, r2.reason, board, r2.log)
	end

	-- Bounds use the two visible combat hulls; the server claim and hits never see this state.
	FX.hullContact = {held = 0, latched = false, lastBeat = -math.huge}
	function FX.stepHullContact(dt, now)
		FX.hullContact.ready = false
		if not rt or rt.ended or opts.enemyKind == "fort" or not me.beam or not foe.beam
			or (opts.isBoss and opts.bossId ~= "ghost_ship") then return end
		local touch = if now >= (foe.bossDiveUntil or 0) and now >= (foe.bossPhaseUntil or 0)
			then NavalHullContact.sample(me.pos.X, me.pos.Z, me.theta, me.length, me.beam,
				foe.pos.X, foe.pos.Z, foe.theta, foe.length, foe.beam) else nil
		local beat, ready = NavalHullContact.step(FX.hullContact, touch, (foe.pos - me.pos).Magnitude, dt, now)
		FX.hullContact.ready = ready
		if not touch then return end
		local correction = NavalHullContact.separation(touch, dt)
		if correction > 0 then
			local shift = Vector3.new(touch.nx, 0, touch.nz) * (correction * 0.5)
			me.pos -= shift
			foe.pos += shift
		end
		if not beat then return end
		local reduced = game:GetService("GuiService").ReducedMotionEnabled
		local point = ORIGIN + Vector3.new(touch.x, 0.35, touch.z)
		-- Keep the old ram/creak cue, once; no damage, blast, or camera shake.
		Sfx.play("sfx_naval_ram", 0.52, 0.96, "sfx_creak")
		if reduced then
			FX.shockRing(point, Color3.fromRGB(232, 244, 244), 7, 0.28)
			return
		end
		local mSide = if -math.sin(me.theta) * touch.nx + math.cos(me.theta) * touch.nz >= 0 then -1 else 1
		local fSide = if -math.sin(foe.theta) * -touch.nx + math.cos(foe.theta) * -touch.nz >= 0 then -1 else 1
		me.impactAt, me.impactSide, me.impactPower = now, mSide, 0.10
		foe.impactAt, foe.impactSide, foe.impactPower = now, fSide, 0.10
		FX.burst(point, Vector3.new(-touch.nz, 0.45, touch.nx), {
			{ tex = "spark", c0 = Color3.fromRGB(248, 255, 255), c1 = Color3.fromRGB(166, 215, 232),
				s0 = 0.8, s1 = 0.06, life = 0.48, v0 = 13, v1 = 22,
				spread = 145, n = if MOBILE_VFX then 7 else 13, a0 = 0.16,
				acc = Vector3.new(0, -30, 0), drag = 2 },
		})
		FX.shockRing(point, Color3.fromRGB(232, 244, 244), 10, 0.45)
	end

	table.insert(conns, RunService.Heartbeat:Connect(function()
		if finished then
			return
		end
		local now = os.clock()
		local dt = math.min(now - lastT, 0.1)
		lastT = now

		if phase == "duel" or phase == "board" then
			if phase == "board" and FX.boardingPhysical then
				-- Stay at contact; no interpolation toward a fixed world position.
				me.speed, foe.speed = 0, 0
			else
			-- 우리 배: 방향키로 돌리고 가속 설정만큼 앞으로
			-- [화면 기준 조타] 카메라가 접현/침몰 시 반대쪽으로 돌아가도 스틱 우측은 화면 우측 선회.
			local rightTurn = Vector3.new(-math.sin(me.theta), 0, math.cos(me.theta))
			local turnSign = if rightTurn:Dot(cam.CFrame.RightVector) < -0.05 then -1 else 1
			local meSail, meHelm = NavalFeel.mobility(if rt and not rt.ended and phase == "duel" then rt.feel.player else nil, now)
			me.theta += steerDir * turnSign * (if now < skillUntil.evade then 2.6 else 1.5) * dt * meHelm * (if now < (me.bossConfusedUntil or 0) then -1 else 1)
			-- [접현 돌진] 수동 조타 중에는 그 방향 우선. 자동 조타일 때만 실제 적선으로 선수를 향한다.
			if now < skillUntil.dash and phase == "duel" and steerDir == 0 then
				local approach = foe.pos - me.pos
				if approach.Magnitude > 15 then
					steerToward(me, math.atan2(approach.Z, approach.X), dt, 2.6 * meHelm)
				end
			end
			-- 조종 보조: 스틱을 놓고 있으면 적선에 옆면(포 방향)을 자동으로 맞춘다
			if steerDir == 0 and phase == "duel" and now >= skillUntil.dash then
				local dv = foe.pos - me.pos
				if dv.Magnitude < 110 then
					local ang = math.atan2(dv.Z, dv.X)
					local a1, a2 = ang + math.pi / 2, ang - math.pi / 2
					local function gap(t)
						return math.abs((t - me.theta + math.pi) % (math.pi * 2) - math.pi)
					end
					steerToward(me, if gap(a1) < gap(a2) then a1 else a2, dt, 0.8 * meHelm)
				end
			end
			local wf = windFactor(me.theta)
			if not hasParty and phase == "duel" and not opts.cardOnly and not finished then
				local dist = (foe.pos - me.pos).Magnitude
				if RT and (stickThrottle or throttle) > 0 then
					navalSay("duty_helm", "바람을 타고 돌파하겠소!", now, "speed")
				end
				if meHp < 0.35 then
					navalSay("hull", "선체가 위험해요! 회피 기동으로 빠지거나 적선과 거리를 벌려요.", now)
				elseif foeHp < 0.25 then
					navalSay("finish", "적이 거의 무너졌어요. 포격을 이어가요!", now)
				elseif dist > cannon.range * 1.15 then
					navalSay("range", "적이 사거리 밖이에요. 가까이 붙어요 (스틱을 위로).", now)
				elseif SKILLS[2].id == "dash" and dist < 135 and now >= skillReady.dash then
					navalSay("dash", "접현 특화선이에요. 돌진(E)으로 선수를 적에게 맞추고 가까이 붙어요.", now)
				elseif SKILLS[2].id == "guard" and meHp < 0.75 and dist < 110 and now >= skillReady.guard then
					navalSay("guard", "방어 특화선이에요. 적 포탄이 닿기 직전 격벽(E)으로 선체를 지켜요.", now)
				elseif SKILLS[2].id == "rapid" and dist < cannon.range and now >= skillReady.rapid then
					navalSay("rapid", "포격 특화선이에요. 선측을 맞추고 일제사격(E)으로 포문을 열어요.", now)
				elseif SKILLS[2].id == "evade" and dist < 95 and now >= skillReady.evade then
					navalSay("evade", "기동 특화선이에요. 회피(E)로 포탄 낙하 지점을 벗어나요.", now)
				elseif dist < cannon.range and now >= skillReady.fire then
					navalSay("fire", "사거리 안이에요. 선측을 맞춰 포 사격(Q)을 쓰면 좋아요.", now)
				elseif dist < 60 then
					navalSay("close", "너무 가까워요. 옆면을 맞춰 일제 사격하거나 거리를 벌려요.", now)
				end
			end
			me.speed = myTop * (stickThrottle or throttle) * wf * meSail *
				(if now < skillUntil.dash then 2.0 elseif now < skillUntil.evade then 1.3 else 1)
			if now < (me.bossSlowUntil or 0) then me.speed *= 0.65 end
			if cardBusy then me.speed = 0 end
			if now < (FX.arenaSlowUntil or 0) then me.speed *= 0.62 end
			me.pos += forward(me.theta) * me.speed * dt
			if RT and phase == "duel" and me.speed > 0 and dt > 0 then
				me.supportCue("speed")
				if hasParty then navalSay("duty_helm", "바람을 타고 돌파하겠소!", now, "speed") end
			end
			if rt and not rt.ended and now < (me.bossPullUntil or 0) then
				local pull = foe.pos - me.pos
				if pull.Magnitude > 40 then me.pos += pull.Unit * math.min(8 * dt, pull.Magnitude - 40) end
			end
			-- [맵 아이템] 이동 직후 충돌을 계산해 터치·키보드 모두 접근만으로 획득한다.
			FX.itemsStep(now)
			-- 아군 함선은 기함 옆 대형 자리를 향해 따라간다
			for _, al in allies do
				local rot = CFrame.Angles(0, -me.theta, 0)
				local slot = me.pos + rot:VectorToWorldSpace(al.slot)
				local dv = slot - al.pos
				local targetAngle = if dv.Magnitude > 10 then math.atan2(dv.Z, dv.X)
					else math.atan2(foe.pos.Z - al.pos.Z, foe.pos.X - al.pos.X) + math.pi * 0.5
				steerToward(al, targetAngle, dt, 2)
				al.speed = if dv.Magnitude > 10 then math.min(al.topSpeed * 1.3, dv.Magnitude * 1.2) else 0
				al.pos += forward(al.theta) * al.speed * dt
			end

			if opts.escort and opts.escort.hull > 0 then
				local sh = opts.escort.ship
				local slot = me.pos + CFrame.Angles(0, -me.theta, 0):VectorToWorldSpace(Vector3.new(-45, 0, 28))
				local dv = slot - sh.pos
				if dv.Magnitude > 1 then steerToward(sh, math.atan2(dv.Z, dv.X), dt, 1.5) end
				sh.speed = math.min(18, dv.Magnitude * 1.1)
				sh.pos += forward(sh.theta) * sh.speed * dt
			end
			-- 적선: 우리 배와 거리를 유지하며 옆면을 대려고 맴돈다
			local toMe = me.pos - foe.pos
			local dist = toMe.Magnitude
			local bearing = math.atan2(toMe.Z, toMe.X)
			local preferred = if opts.enemyKind == "pirate" then 66 elseif opts.enemyKind == "smuggler" then 108 elseif opts.enemyKind == "supply" then 96 elseif opts.enemyKind == "warship" then 112 else 88
			local want = bearing + (if dist > preferred then 0.15 elseif dist < preferred - 36 then -1.9 else 1.45)
			local foeSail, foeHelm = NavalFeel.mobility(if rt and not rt.ended and phase == "duel" then rt.feel.opponent else nil, now)
			if opts.enemyKind ~= "fort" then steerToward(foe, want, dt, 1.1 * foeHelm) end
			local speedScale = if opts.enemyKind and opts.sim and opts.sim.foe then opts.sim.foe.speed / 7 else 1
			foe.speed = (if dist > preferred then 17 else 11) * speedScale * windFactor(foe.theta) * foeSail
			if cardBusy or opts.enemyKind == "fort" or now < (foe.bossDiveUntil or 0) then foe.speed = 0 end
			foe.pos += forward(foe.theta) * foe.speed * dt
			end
			if phase == "duel" then FX.stepHullContact(dt, now) end
			-- 함선이 파도를 가르는 목재·돛천 소리: 5~9초에 한 번만 재생한다.
			if now >= nextHullSound then
				nextHullSound = now + 5 + math.random() * 4
				if me.speed > 5 then
					Sfx.play(if math.random() < 0.7 then "sfx_creak" else "sfx_sail_fabric",
						0.24, 0.88 + math.random() * 0.16)
				end
			end
			-- 경계 밖으로 나가지 않게 가운데로 되돌린다
			for _, sh in (if opts.canFlee and not fleeTried then { foe } else { me, foe }) do
				if sh.pos.Magnitude > 440 then
					steerToward(sh, math.atan2(-sh.pos.Z, -sh.pos.X), dt, 1.5)
				end
			end

			-- 도주: 해역 가장자리 밖으로 몇 초 버티면 도망 시도 (서버가 성공 여부를 판정)
			if phase == "duel" and opts.canFlee and not fleeTried then
				if me.pos.Magnitude > 400 then
					fleeProgress += dt
					hint.Text = string.format("도주 중... %d%%", math.floor(math.min(1, fleeProgress / 2.5) * 100))
					if fleeProgress >= 2.5 then
						fleeTried = true
						phase = "fleeing"
						subtitle.Text = "돛을 올리고 전속력으로 도주한다!"
						task.spawn(function()
							local ok = opts.onFlee and opts.onFlee()
							if finished then
								return
							end
							if ok then
								phase = "end"
								endAt = os.clock()
								banner.Text = "도망 성공!"
								banner.TextColor3 = Color3.fromRGB(150, 220, 255)
								banner.TextTransparency = 0
								banner.TextStrokeTransparency = 1
								subtitle.Text = ""
							else
								subtitle.Text = "도망 실패! 해적이 따라붙었다"
								me.pos = me.pos * 0.35
								phase = "duel"
								hint.Text = ""
							end
						end)
					end
				else
					fleeProgress = math.max(0, fleeProgress - dt * 2)
					if fleeProgress == 0 and hint.Text:sub(1, #"도주 중...") == "도주 중..." then
						hint.Text = ""
					end
				end
			end
			if phase == "duel" then
				local d = (foe.pos - me.pos).Magnitude
				if d < 45 then CH.flash("melee") end
				if RT and not rt.ended then
					if opts.escort then
						local e = opts.escort
						local hp = Combat.escortHull(now - rt.start)
						if hp < e.hull then
							e.hull = hp
							e.ship.hp = hp / e.maxHull
							e.label.Text = string.format("상선 보호 %d/%d", hp, e.maxHull)
							e.label.TextColor3 = if hp <= 40 then Color3.fromRGB(255, 120, 95) else Color3.fromRGB(160, 235, 190)
							shoot(foe.pos, e.ship.pos, nil)
							if hp == 0 then rtFinish("draw", "stalemate"); subtitle.Text = "호위 상선 침몰! 작전 실패" end
						end
					end
					-- 내 포격: 사정거리 안에서 배의 옆면이 적선을 향할 때 나간다. 적이 움직인 만큼 빗나갈 수 있다.
					local fwdv = forward(me.theta)
					local toFoe = foe.pos - me.pos
					local side = if toFoe.Magnitude > 0.1 then math.abs(fwdv:Cross(toFoe.Unit).Y) else 0
					local inRange = d < cannon.range
					-- Q 포 사격 명령도 기존 실제 선측·사거리·명중 계산을 그대로 통과한다.
					if now < fireOrderUntil and inRange and side > 0.5 then
						nextMeFire = math.min(nextMeFire, now)
						fireOrderUntil = 0
					end
					if inRange and side > 0.5 and now >= nextMeFire then
						nextMeFire = now + cannon.cd * (if now < skillUntil.rapid then 0.4 else 1)
						local lead = foe.pos + forward(foe.theta) * foe.speed * cannon.dur
						local acc = math.clamp((side - 0.3) / 0.7, 0.35, 1) * (1 - 0.3 * d / cannon.range)
						local base = opts.sim.me.cannons * 1.6 * opts.sim.me.cannonMult * (0.85 + 0.3 * math.random()) * Combat.SIM.volley
						-- 서버가 계산한 선단 포격 예산을 실제 호위함 포탄에 분배한다. 추가 피해를 이중 계상하지 않는다.
						local shareLeft = math.max(0, opts.sim.me.cannons - (shipDef and shipDef.cannons or opts.sim.me.cannons))
						for _, al in allies do
							if shareLeft <= 0 then break end
							local target = foe.pos - al.pos
							local angle = if target.Magnitude > 0.1 then math.abs(forward(al.theta):Cross(target.Unit).Y) else 0
							if now >= al.nextFire and target.Magnitude < al.nc.range and angle > 0.5 then
								local guns = math.min(shareLeft, math.max(0, al.cannonCount * 0.6))
								local fraction = guns / math.max(1, opts.sim.me.cannons)
								local amount = base * fraction * acc
								local aim = foe.pos + forward(foe.theta) * foe.speed * al.nc.dur
								al.nextFire = now + al.nc.cd
								shareLeft -= guns
								-- 기준 총 피해는 base로 고정하고 기함 몫에서 실제 지원 포격 몫을 뺀다.
								shoot(al.pos, aim, function()
									rt.hits += 1
									folder:SetAttribute("NavalAlliedHits", (folder:GetAttribute("NavalAlliedHits") or 0) + 1)
									rtDamage(false, amount)
								end, al.nc, function()
									return not rt.ended and os.clock() >= (foe.bossDiveUntil or 0) and os.clock() >= (foe.bossPhaseUntil or 0) and (foe.pos - aim).Magnitude < 26
								end)
							end
						end
						local allyGuns = math.max(0, opts.sim.me.cannons - (shipDef and shipDef.cannons or opts.sim.me.cannons) - shareLeft)
						base *= 1 - allyGuns / math.max(1, opts.sim.me.cannons)
						rt.shots += 1
						local counterShot = NavalFeel.armCounterShot(rt.feel, now)
						-- 대형 포격선은 포문 수에 맞춰 추가 포탄 궤적 한 발만 표현한다. 피해 판정은 마지막 포탄 1회 그대로.
						local volley = if now < skillUntil.rapid then (if shipDef and shipDef.cannons >= 14 and not MOBILE_VFX then 4 else 3) else 2
						for k = 0, volley - 1 do
							local volleyTimer = task.delay(k * 0.08, function()
								conns[coroutine.running()] = nil
								if finished or rt.ended then
									return
								end
								if k == volley - 1 then
									shoot(me.pos, lead, function()
										shake = 1.2
										rt.hits += 1
										navalSay("duty_gunner", "조준 완료, 명중이다!", os.clock(), "cannon")
										local counterHit = base * acc > 0 and NavalFeel.confirmCounterHit(rt.feel, counterShot)
										if base * acc > 0 then me.supportCue("cannon") end
										rtDamage(false, base * acc)
										-- Show the actual hit after the ordinary hit-streak cue.
										if counterHit and not finished then
											popText("회피 후 반격 명중!", Color3.fromRGB(166, 243, 208))
										end
									end, cannon, function()
										return not rt.ended and os.clock() >= (foe.bossDiveUntil or 0) and os.clock() >= (foe.bossPhaseUntil or 0) and (foe.pos - lead).Magnitude < 26
									end)
								else
									-- [포격 연출] 추가 탄은 적선 앞·뒤·바깥쪽 수면에 엇갈려 떨어진다.
									local along = forward(foe.theta)
									local across = Vector3.new(-along.Z, 0, along.X)
									local side = if k % 2 == 0 then 1 else -1
									local near = k == 0
									local offset = along * (foe.length * (if near then 0.42 else 0.8) * side)
										+ across * (foe.length * (if near then 0.6 else 0.95) * -side)
									shoot(me.pos, lead + offset, nil, cannon, nil, if near then 1.15 else 0.7)
								end
							end)
							conns[volleyTimer] = volleyTimer
						end
					end
					if now - rt.start > 9 and hint.Text:sub(1, #"배의 ") == "배의 " then
						hint.Text = "" -- 처음 안내는 잠깐만 보여 준다
					end
					local cue = NavalFeel.cue(rt.feel, now)
					if cue and fleeProgress <= 0 then
						if hint.Text ~= cue then hint.Text = cue end
					elseif fleeProgress <= 0 then
						if NavalFeel.isCue(hint.Text) then hint.Text = "" end
						if inRange and side <= 0.5 and (hint.Text == "" or hint.Text == "⚓ 배의 옆면을 적선 쪽으로 돌리세요!") then
							hint.Text = "⚓ 배의 옆면을 적선 쪽으로 돌리세요!"
						elseif hint.Text == "⚓ 배의 옆면을 적선 쪽으로 돌리세요!" then
							hint.Text = ""
						end
					end
					-- 적의 포격: 낙하 지점에 붉은 원이 뜨고, 그 안에 있으면 맞는다
					if d < 105 and now >= nextFoeFire then
						local attackPhase = foe.bossPhase
						local pattern = foe.patterns and foe.patterns[attackPhase]
						nextFoeFire = now + (if pattern then pattern.interval else 2.6)
						local ringC = me.pos + forward(me.theta) * me.speed * (if pattern then pattern.lead else 0.9)
						if pattern then
							gui:SetAttribute("NavalBossSkill", pattern.name)
							popText(pattern.name .. "!", Color3.fromRGB(255, 150, 105))
							if opts.bossId == "sea_serpent" and attackPhase == 3 then
								foe.bossDiveStart, foe.bossDiveUntil = now, now + 0.9
								rt.contact = 0
								FX.splash(ORIGIN + foe.pos, foe.fx, 1.1)
							elseif opts.bossId == "siren" and attackPhase == 3 then
								local cross = Vector3.new(-math.sin(me.theta), 0, math.cos(me.theta))
								for _, side in { -1, 1 } do
									local illusion = ringC + cross * (pattern.radius * 2.2 * side)
									warnRing(illusion, nil, pattern.radius, true)
									FX.smoke(ORIGIN + illusion, 1, 1.4, false)
								end
							elseif opts.bossId == "ghost_ship" and attackPhase == 2 then
								foe.bossPhaseUntil = now + 0.9
								rt.contact = 0
							end
						end
						local foeBase = opts.sim.foe.cannons * 1.6 * opts.sim.foe.cannonMult * (0.85 + 0.3 * math.random()) * Combat.SIM.volley
						warnRing(ringC, function(hit)
							if rt.ended then
								return
							end
							if pattern and opts.bossId == "sea_serpent" and attackPhase == 3 then
								local opposite = me.pos - (foe.pos - me.pos)
								foe.pos = Vector3.new(math.clamp(opposite.X, -350, 350), 0, math.clamp(opposite.Z, -350, 350))
								FX.splash(ORIGIN + foe.pos, foe.fx, 1.1)
							end
							if hit then
								shake = 1.6
								rtDamage(true, foeBase, not pattern)
								if pattern and not rt.ended and os.clock() >= skillUntil.guard then
									local hitAt = os.clock()
									if opts.bossId == "kraken" and attackPhase == 3 then
										me.bossPullUntil = hitAt + 2
										popText("소용돌이 끌림", Color3.fromRGB(130, 210, 255))
									elseif opts.bossId == "kraken" and attackPhase == 4 then
										FX.smoke(ORIGIN + me.pos + Vector3.new(0, 3, 0), 2, 3, true)
									elseif opts.bossId == "sea_serpent" and attackPhase == 2 then
										me.bossSlowUntil = hitAt + 2
										popText("휘감기 · 감속", Color3.fromRGB(130, 210, 255))
									elseif opts.bossId == "siren" and attackPhase == 2 then
										me.bossConfusedUntil = hitAt + 2
										popText("혼란 · 조타 반전 2초", Color3.fromRGB(255, 170, 220))
									end
								end
							end
						end, pattern and pattern.radius)
						shoot(foe.pos, ringC, nil)
					end
					-- Preserve the special non-ship encounters; ordinary ships must actually come alongside.
					local specialBoard = opts.isBoss and opts.bossId ~= "ghost_ship"
					if specialBoard then
						if d < 30 and now >= (foe.bossDiveUntil or 0) and now >= (foe.bossPhaseUntil or 0) then
							rt.contact += dt
						else
							rt.contact = math.max(0, rt.contact - dt)
						end
					end
					local physicalBoard = not specialBoard and FX.hullContact.ready
					if not rt.ended and opts.enemyKind ~= "fort" and (physicalBoard or specialBoard and rt.contact >= 1.2) then
						FX.boardingPhysical = physicalBoard == true
						rtBoard()
					elseif now - rt.start > 200 then
						rtFinish("draw", "stalemate")
					end
				end
				-- 자동 포격: 사정거리 안이면 쿨타임마다 한 발씩 기록을 소비한다
				if now < fireOrderUntil and not RT and d < cannon.range then
					nextMeFire = math.min(nextMeFire, now)
					fireOrderUntil = 0
				end
				if not opts.card and not RT and d < cannon.range and now >= nextMeFire and meDone + 0 < #meQueue and foeDone + meDone >= 0 then
					nextMeFire = now + cannon.cd * (if now < skillUntil.rapid then 0.4 else 1)
					local idx = #meQueue - (#meQueue - (meDone - (0)) ) -- 순서대로
					local e = meQueue[math.min(foeDone, #meQueue) + 0 > 0 and (foeDone + 0 == 0 and 1 or foeDone) or 1]
					e = meQueue[math.min(#meQueue, (foeDone + 1))]
					local volley = math.clamp(math.floor((e and e.hull or 8) / 8) + 1, 1, 4)
					if volley >= 3 then
						popText(if volley >= 4 then "일제 사격!!" else "일제 사격!", Color3.fromRGB(255, 200, 90))
					end
					for k = 0, volley - 1 do
						local volleyTimer = task.delay(k * 0.08, function()
							conns[coroutine.running()] = nil
							if not finished then
								shoot(me.pos, foe.pos, if k == volley - 1 then function()
									shake = 1.2
									applyHit(false, e)
								end else nil, cannon)
							end
						end)
						conns[volleyTimer] = volleyTimer
					end
				end
				if not opts.card and not RT and d < 95 and now >= nextFoeFire and meDone < #foeQueue then
					nextFoeFire = now + 1.45
					warnRing(me.pos + forward(me.theta) * me.speed * 0.9)
					local e = foeQueue[math.min(#foeQueue, meDone + 1)]
					local volley = math.clamp(math.floor((e and e.hull or 8) / 8) + 1, 1, 4)
					for k = 0, volley - 1 do
						local volleyTimer = task.delay(k * 0.08, function()
							conns[coroutine.running()] = nil
							if not finished then
								shoot(foe.pos, me.pos, if k == volley - 1 then function()
									shake = 1.6
									applyHit(true, e)
								end else nil)
							end
						end)
						conns[volleyTimer] = volleyTimer
					end
				end
				-- 두 배가 맞닿으면 바로 접현 (백병전)
				if opts.card and not cardStarted and (d < 95 or opts.cardOnly) then
					cardStarted, cardBusy = true, true
					hint.Text = ""
					if opts.cardOnly then
						-- 순수 카드 대결: 해전 표시(체력줄·바람·조타·함대칸)는 모두 숨긴다
						for _, c in gui:GetChildren() do
							pcall(function()
								c.Visible = false
							end)
						end
						for _, segment in rangeRing.segments do segment.Transparency = 1 end
					end
					if not opts.cardOnly then
						subtitle.Text = "사정거리 안! 카드 대결 시작!"
						shake = 1.6
						Sfx.play("sfx_horn")
						Sfx.play("sfx_naval_ram", 0.5, 1.05, "sfx_creak")
					end
					local boardingTimer = task.delay(if opts.cardOnly then 0 else 1.0, function()
						conns[coroutine.running()] = nil
						if finished or not gui.Parent or not folder.Parent then return end
						startBoarding(opts.card, function(m, acts)
							-- 서버가 기록을 다시 돌려 확정한 승패를 따른다 (서버가 거부하면 서버의 기존 판정)
							local okCards, res, rewardId = true, nil, nil
							if opts.onCards then
								okCards, res, rewardId = pcall(opts.onCards, acts) -- 서버 호출이 실패해도 장면이 멈추지 않게
								if not okCards then
									-- 연습전은 서버 판정이 없으면 현지 화면의 승리를 확정하지 않는다.
									res = if opts.cardOnly and type(opts.card) == "table" and opts.card.book and opts.card.book.practice then "unverified" else nil
								end
							end
							-- 서버 결과는 그대로 처리하되 종료된 장면에는 다시 접근하지 않는다.
							if finished or not gui.Parent or not folder.Parent then return end
							local w = res or (if m.winner == "me" then "a" elseif m.winner == "foe" then "b" else "draw")
							if opts.cardOnly and not finished then
								local korean = string.sub(string.lower(player.LocaleId), 1, 2) == "ko"
								local result = Instance.new("Frame")
								result.Name = "CardBattleResult"
								result.Size = UDim2.fromScale(1, 1)
								result.BackgroundColor3 = Color3.fromRGB(12, 32, 49)
								result.BorderSizePixel = 0
								result.Active = true
								result.Parent = gui
								gui.Enabled = true
								local sea = Instance.new("ImageLabel")
								sea.BackgroundTransparency = 1
								sea.Size = UDim2.fromScale(1, 1)
								sea.ScaleType = Enum.ScaleType.Crop
								local seaId = AssetIds["CardArt/ui_battle_dawn"]
								sea.Image = if seaId then "rbxassetid://" .. tostring(seaId) else ""
								sea.Parent = result

								local verdict = if w == "unverified" then (if korean then "결과 확인 실패" else "Result not verified")
									elseif w == "a" then (if korean then "승리" else "Victory")
									elseif w == "b" and m.winner ~= "draw" then (if korean then "패배" else "Defeat")
									else (if korean then "무승부" else "Draw")
								local title = label(result, verdict, 36)
								title.Position = UDim2.fromScale(0.18, 0.07)
								title.Size = UDim2.fromScale(0.64, 0.13)
								title.TextScaled = true
								for i, side in { "me", "foe" } do
									local x = if i == 1 then 0.33 else 0.67
									local leader = m.leader[side]
									local artId = AssetIds[NavalBattle.leaderArtworkKey(leader)]
									local portrait = Instance.new("ImageLabel")
									portrait.AnchorPoint = Vector2.new(0.5, 0)
									portrait.Position = UDim2.fromScale(x, 0.24)
									portrait.Size = UDim2.fromScale(0.26, 0.42)
									portrait.BackgroundTransparency = 1
									portrait.ScaleType = Enum.ScaleType.Fit
									portrait.Image = if artId then "rbxassetid://" .. tostring(artId) else ""
									portrait.Parent = result
									local who = if korean then (if i == 1 then "나" else "상대")
										else (if i == 1 then "You" else "Opponent")
									local score = label(result, if korean then string.format("%s · %d판 승리", who, m.wins[side])
										else string.format("%s · %d round wins", who, m.wins[side]), 18)
									score.AnchorPoint = Vector2.new(0.5, 0)
									score.Position = UDim2.fromScale(x, 0.68)
									score.Size = UDim2.fromScale(0.31, 0.09)
									score.TextScaled = true
								end
								if w == "unverified" then
									local notice = label(result, if korean then "서버 응답을 확인하지 못했어요. 상자 장부를 확인하거나 다시 연습해 주세요."
										else "No server confirmation. Check your chest ledger or try again.", 14)
									notice.Name = "CardBattleSettlementNotice"
									notice.Position, notice.Size = UDim2.fromScale(0.10, 0.775), UDim2.fromScale(0.80, 0.045)
									notice.TextScaled = true
								end
								local rewardCard = if type(rewardId) == "string" then BC.Units[rewardId] or BC.Specials[rewardId] else nil
								if rewardCard and w == "a" then
									local reveal = Instance.new("ImageButton")
									reveal.Name = "CardRewardReveal"
									reveal.AnchorPoint = Vector2.new(0.5, 0)
									reveal.Position = UDim2.fromScale(0.5, 0.30)
									reveal.Size = UDim2.fromScale(0.17, 0.31)
									reveal.BackgroundColor3 = Color3.fromRGB(24, 48, 72)
									reveal.BorderSizePixel = 0
									reveal.ScaleType = Enum.ScaleType.Fit
									local back = AssetIds["CardArt/ui_card_back_decks"] or AssetIds["CardArt/battle_card_back"]
									reveal.Image = if back then "rbxassetid://" .. tostring(back) else ""
									reveal.Parent = result
									local caption = label(result, if korean then "보상 카드 뒤집기" else "Reveal Reward Card", 14)
									caption.AnchorPoint = Vector2.new(0.5, 0)
									caption.Position = UDim2.fromScale(0.5, 0.62)
									caption.Size = UDim2.fromScale(0.17, 0.15)
									caption.TextScaled = true
									caption.TextWrapped = true
									reveal.Activated:Once(function()
										-- 보상 앞면에는 지급된 카드 자신의 등록 원화만 사용한다.
										local art = CardArt[rewardId]
										local name = if korean then rewardCard.name else rewardCard.nameEn or rewardCard.name
										reveal.Image = if art then art.image else ""
										caption.Text = if art then name else name .. (if korean then " · 원화 준비 중" else " · Artwork pending")
										Sfx.play("sfx_card_deal", 0.6, 1, "sfx_book_turn")
									end)
								end
								local retryCaption = if w == "unverified" then (if korean then "다시 연습" else "Practice Again")
									else (if korean then "다시 출항" else "Sail Again")
								for i, caption in { if korean then "작전실로" else "Operations Room", retryCaption } do
									local replay = i == 2
									local action = Instance.new("TextButton")
									action.Position = UDim2.fromScale(if replay then 0.52 else 0.18, 0.82)
									action.Size = UDim2.fromScale(0.30, 0.12)
									action.Text = caption
									action.TextScaled = true
									action.Font = Enum.Font.GothamBold
									action.TextColor3 = if replay then Color3.fromRGB(25, 36, 48) else Color3.fromRGB(250, 236, 200)
									action.BackgroundColor3 = if replay then Color3.fromRGB(240, 221, 183) else Color3.fromRGB(17, 39, 59)
									action.BorderSizePixel = 0
									action.Parent = result
									local limits = Instance.new("UITextSizeConstraint")
									limits.MaxTextSize = 22
									limits.Parent = action
									action.Activated:Connect(function() finish(replay) end)
								end
								return
							end
							opts.winner = if w == "a" or w == "b" then w else nil
							loser = if w == "a" then "foe" elseif w == "b" then "me" else nil
							if w == "a" then
								foeEnd, meEnd = 0, math.clamp(1 - 0.25 * m.wins.foe, 0.3, 1)
							elseif w == "b" then
								meEnd, foeEnd = 0, math.clamp(1 - 0.25 * m.wins.me, 0.3, 1)
							else
								meEnd, foeEnd = 0.45, 0.45
							end
							cardBusy, cardDone = false, true
							melIdx = #meleeQueue
							boardStart = os.clock() - 100
							phase = "board"
							subtitle.Text = if w == "a" then "적선이 항복하고 가라앉는다!" elseif w == "b" then "우리 배가 무너진다..." else "서로 물러났다."
						end, function(side, card)
							if not opts.cardOnly then crewAct(side, card) end
						end)
					end)
					conns[boardingTimer] = boardingTimer
				end
				if not opts.card and not RT and (d < 30 or (foeDone >= #meQueue and meDone >= #foeQueue)) then
					phase = "board"
					boardStart = now
					hint.Text = ""
					-- The replay consumes the original result, never faking a hull hit at a distance.
					subtitle.Text = if opts.reason == "boarded" or #meleeQueue > 0 then "전투 기록 · 이어진 백병전" else ""
				end
			else
				-- 백병전: 남은 기록을 차례로 보여 준다
				if boardingOn then
					-- 카드 대결 장면이 진행 중이다
				elseif now - boardStart > 0.7 + melIdx * 0.55 and melIdx < #meleeQueue then
					melIdx += 1
					local e = meleeQueue[melIdx]
					shake = 1.4
					-- 칼날 부딪히는 소리: 효과음 한 가지를 높낮이를 바꿔 겹쳐 백병전 소리로 쓴다
					Sfx.play("sfx_hit", 0.9, 1.25 + math.random() * 0.35)
					local timer = task.delay(0.14, function()
						FX.effectTimers[coroutine.running()] = nil
						if not finished then
							Sfx.play("sfx_hit", 0.7, 1.55 + math.random() * 0.4)
						end
					end)
					FX.effectTimers[timer] = timer
					if melIdx % 2 == 0 then
						Sfx.play("sfx_creak", 0.5, 1.2)
					end
					subtitle.Text = e.text
					if e.player then
						foeHp = math.max(foeEnd, foeHp - 0.05)
					else
						meHp = math.max(meEnd, meHp - 0.05)
					end
				end
				if melIdx >= #meleeQueue and now - boardStart > 1.6 + #meleeQueue * 0.55 then
					phase = "end"
					endAt = now
					meHp, foeHp = meEnd, foeEnd
					local reason = FX.outcomeReason or opts.reason or ""
					local captured = reason == "boarded" or reason == "surrender" or reason == "fled"
						or reason == "escaped" or reason == "stalemate" or opts.card ~= nil or opts.cardOnly
					if loser and not captured and not (loser == "foe" and opts.enemyKind == "fort") then
						-- [상태 기반 침몰] 실제 패배함의 함종 크기·피격횟수·돛대 손상에 따라 다섯 장면을 분기한다.
						local sunk = if loser == "me" then me else foe
						local modes = { "bow", "stern", "capsize", "fire", "mast" }
						local seed = math.floor(sunk.length) + (sunk.damageHits or 0) * 7
							+ #(sunk.shipId or opts.enemyName or "")
						local mode = modes[seed % #modes + 1]
						if mode == "mast" and not sunk.dismasted then mode = "bow" end
						if mode == "fire" and (sunk.hp or 1) > 0.45 then mode = "stern" end
						-- 신화 보스 격파: 기존 모델의 연출만 분기한다. 판정과 정산은 변경하지 않는다.
						local myth = loser == "foe" and opts.isBoss and (opts.bossId == "kraken"
							or opts.bossId == "sea_serpent" or opts.bossId == "siren" or opts.bossId == "ghost_ship")
						if myth then mode = opts.bossId end
						FX.sink = { mode = mode, side = sunk.lastHitSide or 1, myth = myth,
							duration = if sunk.length >= 48 then 6.6 elseif sunk.length >= 38 then 5.2 else 3.9,
							nextSplash = now + 0.4, nextSound = now + 0.9,
							nextSmoke = now + 0.18, lastSplash = false }
						sinkStart = now
						if myth then
							gui:SetAttribute("NavalBossDefeat", mode)
							shake = math.max(shake, if mode == "kraken" then 2.4 else 1.2)
							Sfx.play("sfx_waves", 0.65, if mode == "sea_serpent" then 0.82 else 0.95)
						else
							Sfx.play("sfx_naval_sink", 0.64 + math.min(sunk.length / 200, 0.2), if sunk.length > 45 then 0.77 else 0.95, "sfx_splash")
						end
					end
					banner.Text = if opts.winner == "a" and opts.enemyKind == "fort" then "요새 포대 파괴!" elseif opts.winner == "a" and opts.isBoss then "신화 보스 격파!" elseif opts.winner == "a" then "승리!" elseif opts.winner == "b" then "패배..." else "물러났다"
					CH.flash("medic")
					banner.TextColor3 = if opts.winner == "a" then Color3.fromRGB(255, 214, 120) elseif opts.winner == "b" then Color3.fromRGB(230, 110, 100) else Color3.fromRGB(220, 220, 230)
					banner.TextTransparency = 0
					banner.TextStrokeTransparency = 1
					if opts.winner == "a" then
						Sfx.play("sfx_fanfare", 0.74, 1.0, "sfx_quest_reward")
						local timer = task.delay(0.28, function()
							FX.effectTimers[coroutine.running()] = nil
							if not finished then Sfx.play("sfx_horn", 0.42, 1.08) end
						end)
						FX.effectTimers[timer] = timer
					elseif opts.winner == "b" then
						Sfx.play("sfx_event_danger", 0.54, 0.87, "sfx_horn")
						Sfx.play("sfx_creak", 0.50, 0.68)
					else
						Sfx.play("sfx_waves", 0.24, 0.95)
					end
					if not opts.cardOnly then
						endingCaption.Text = if opts.isBoss and opts.winner == "a" then tostring(opts.enemyName or "신화 괴물") .. " 제압 · 항구에서 정산 결과를 확인해."
							elseif captured and opts.winner == "a" then "접현·항복으로 적선을 제압했어."
							elseif captured and opts.winner == "b" then "기함이 제압됐어. 남은 승조원을 확인해."
							elseif FX.sink and opts.winner == "a" then "적선 침몰 · 승전 나팔과 함께 함대를 확인해."
							elseif FX.sink and opts.winner == "b" then "기함 침몰 · 패배 결과를 확인해."
							elseif opts.winner == "a" then "해전 승리 · 전투 결과를 확인해."
							elseif opts.winner == "b" then "해전 패배 · 피해 상태를 확인해."
							else "전투 종료 · 함선 상태를 확인해."
						endingCaption.Visible = true
					end
					subtitle.Text = ""
				end
			end
		elseif phase == "end" then
			-- [승패 카메라 길이] 침몰은 함종별 장면이 끝날 때까지 보여 주되 전투 판정은 이미 확정돼 있다.
			local outroDuration = if FX.sink then FX.sink.duration + 0.6 elseif opts.cardOnly then 2.4 else 3.5
			if now - endAt > outroDuration then
				finish()
				return
			end
		end

		-- 호위선: 적 주변을 돌며 가끔 대포를 쏜다 (연출)
		for i, e in escorts do
			local center = foe.pos + Vector3.new(math.cos(now * 0.2 + i * 2.4) * 80, 0, math.sin(now * 0.2 + i * 2.4) * 80)
			steerToward(e, math.atan2(center.Z - e.pos.Z, center.X - e.pos.X), dt, 0.5)
			e.pos += forward(e.theta) * 6 * dt
		end
		if now >= escortFire and #escorts > 0 and phase == "duel" then
			escortFire = now + 2.8
			local e = escorts[math.random(1, #escorts)]
			if (e.pos - me.pos).Magnitude < 150 then
				shoot(e.pos, me.pos + Vector3.new((math.random() - 0.5) * 60, 0, (math.random() - 0.5) * 60), nil)
			end
		end

		if phase == "duel" and not opts.card and not RT then
			for _, al in allies do
				if now >= al.nextFire and (foe.pos - al.pos).Magnitude < al.nc.range then
					al.nextFire = now + al.nc.cd * 2.2 + math.random()
					shoot(al.pos, foe.pos, nil, al.nc)
				end
			end
		end
		-- [침몰 5종] 서버 확정 결과 이후 기존 함선 모델의 움직임·포말·선체 파열을 단계별로 재현한다.
		me.hp, foe.hp = meHp, foeHp
		local meSink, foeSink
		if sinkStart and FX.sink then
			local sink = FX.sink
			local k = math.clamp((now - sinkStart) / sink.duration, 0, 1)
			local pose = { k = k, side = sink.side, mode = sink.mode }
			local sunk = if loser == "me" then me else foe
			if loser == "me" then meSink = pose else foeSink = pose end
			local forwardShip = forward(sunk.theta)
			local along = if sink.mode == "stern" then -1 else 1
			local endPos = sunk.pos + forwardShip * sunk.length * 0.25 * along
			if sink.myth then
				if sink.mode == "kraken" then
					local angle = k * math.pi * 4
					endPos = sunk.pos + Vector3.new(math.cos(angle), 0, math.sin(angle)) * sunk.length * 0.30 * (1 - k)
				elseif sink.mode == "sea_serpent" then
					endPos = sunk.pos + forwardShip * sunk.length * (0.4 - k * 0.8)
				else
					endPos = sunk.pos
				end
			end
			if now >= sink.nextSplash and k < 0.95 then
				sink.nextSplash = now + (if MOBILE_VFX then 0.85 else 0.50)
				FX.splash(ORIGIN + Vector3.new(endPos.X, 0, endPos.Z), sunk.fx,
					math.clamp(1.1 + k * 1.5 + sunk.length / 90, 1.0, 3.0))
				if sink.myth then
					FX.shockRing(ORIGIN + endPos, if sink.mode == "siren" then Color3.fromRGB(153, 220, 220)
						elseif sink.mode == "ghost_ship" then Color3.fromRGB(135, 195, 231)
						else Color3.fromRGB(213, 238, 250), 18 + k * 20, 0.8)
				end
				-- [침수선] 뱃전 양옆 포말이 함선과 함께 커진다. 새로운 원통·네모 도형은 사용하지 않는다.
				local beam = Vector3.new(-forwardShip.Z, 0, forwardShip.X)
				local foamTint = (sunk.fx and sunk.fx.theme and sunk.fx.theme.foam) or Color3.fromRGB(238, 248, 252)
				for side = -1, 1, 2 do
					FX.burst(ORIGIN + sunk.pos + beam * (side * sunk.length * 0.17)
						+ Vector3.new(0, 0.26, 0), beam * side + Vector3.new(0, 0.20, 0), {
						{ tex = "spark", c0 = Color3.fromRGB(246, 255, 255), c1 = foamTint,
							s0 = 0.45 + k * 0.25, s1 = 0.03, life = 0.61,
							v0 = 3, v1 = 8 + k * 5, spread = 65, axis = "forward",
							n = if MOBILE_VFX then 4 else 8, a0 = 0.23, drag = 3,
							acc = Vector3.new(0, -11, 0) },
					})
				end
				if k > 0.3 and not MOBILE_VFX and not sink.myth then
					FX.splinters(ORIGIN + sunk.pos + Vector3.new(0, 4 - k * 6, 0), 4)
				end
			end
			-- [선체 침몰 연무] 진행 위치마다 큰 검은 매연을 솟게 한다. 모바일은 1초당 5개 상한.
			if now >= sink.nextSmoke and k < 0.93 then
				sink.nextSmoke = now + (if MOBILE_VFX then 1.05 else 0.65)
				local mist = (sunk.fx and sunk.fx.theme) or FX_THEMES.europe
				local mistColor = if sink.myth then (if sink.mode == "kraken" then Color3.fromRGB(45, 65, 83)
					elseif sink.mode == "siren" then Color3.fromRGB(160, 210, 217)
					elseif sink.mode == "ghost_ship" then Color3.fromRGB(105, 161, 199)
					else Color3.fromRGB(195, 224, 235)) else C_DARK
				FX.burst(ORIGIN + sunk.pos + Vector3.new(0, 7 - k * 7, 0), nil, {
					-- [침몰 구도] 큰 연기가 선박 전체를 가리지 않도록 연기 입자의 크기와 불투명도를 줄인다.
					{ tex = "smoke", c0 = mistColor, c1 = if sink.myth then mistColor:Lerp(Color3.new(1, 1, 1), 0.25) else mist.smoke, s0 = 3.8 + k * 2, s1 = 11 + k * 9,
						life = 2.35, v0 = 5, v1 = 11, spread = 48, n = if MOBILE_VFX then 4 else 9,
						a0 = 0.43, acc = Vector3.new(0, 5, 0), drag = 1.6 },
				})
			end
			if sink.mode == "fire" and now >= (FX.sinkFlameAt or 0) and k < 0.88 then
				FX.sinkFlameAt = now + (if MOBILE_VFX then 1.0 else 0.5)
				FX.flame(ORIGIN + sunk.pos + Vector3.new(0, 6 - k * 8, 0), 4.8, sunk.fx)
			end
			if now >= sink.nextSound and k < 0.85 then
				sink.nextSound = now + (if MOBILE_VFX then 1.45 else 0.9)
				if sink.myth then
					Sfx.play("sfx_splash", 0.48, if sink.mode == "kraken" then 0.72 else 1.0)
				else
					Sfx.play("sfx_naval_wood", 0.48 + k * 0.2, 0.95 - k * 0.23, "sfx_creak")
					if not MOBILE_VFX and k > 0.48 then
						Sfx.play("sfx_rope_release", 0.26, 0.78, "sfx_creak")
					end
				end
			end
			if k >= 0.93 and not sink.lastSplash then
				sink.lastSplash = true
				FX.splash(ORIGIN + Vector3.new(sunk.pos.X, 0, sunk.pos.Z), sunk.fx,
					if sunk.length >= 48 then 3.1 else 2.35)
				Sfx.play("sfx_naval_splash", 0.78, if sunk.length >= 48 then 0.72 else 0.91, "sfx_splash")
				Sfx.play("sfx_splash", 0.34, if sunk.length >= 48 then 0.74 else 1.05) -- [침몰] 이중 물결 효과음
			end
		end
		-- 손상 연출: 체력이 줄수록 연기, 더 줄면 불길이 오른다
		for _, side in { { me, meHp, loser == "me" }, { foe, foeHp, loser == "foe" } } do
			local sh, hp = side[1] :: any, side[2] :: number
			if not side[3] and hp < 0.5 and not sh.dismasted and not (sh == foe and opts.enemyKind == "fort") and not sh.isSeaCreature then
				dismast(sh)
				popText(if sh == me then "돛대가 부러졌다!" else "적선의 돛대가 부러졌다!", if sh == me then Color3.fromRGB(255, 130, 110) else Color3.fromRGB(255, 226, 120))
			end
			-- 부유하는 임의 불덩이 대신 FX.damage에서 선체 고정 화재를 갱신한다.
		end
		do
			-- [함대 파도] 같은 프레임의 해역 날씨를 모든 함선에 공유한다.
			local seaMood = if opts.cardOnly then "card" else (folder:GetAttribute("NavalWeatherMode") or "clear")
			poseShip(me, now, meSink, seaMood)
			if opts.enemyKind ~= "fort" then poseShip(foe, now, foeSink, seaMood) end
			if opts.bossId == "ghost_ship" then
				local phased = rt ~= nil and not rt.ended and now < (foe.bossPhaseUntil or 0)
				if foe.bossPhased ~= phased then
					foe.bossPhased = phased
					for _, obj in foe.model:GetDescendants() do
						if obj:IsA("BasePart") then obj.LocalTransparencyModifier = if phased then 0.65 else 0 end
					end
				end
			end
			if opts.escort then poseShip(opts.escort.ship, now, if opts.escort.hull <= 0 then { k = 1, side = 1 } else nil, seaMood) end
			updateCrews(now)
			for _, e in escorts do
				poseShip(e, now, nil, seaMood)
			end
			for _, al in allies do
				poseShip(al, now, nil, seaMood)
			end
		end
		do
			-- [해전 사거리 레이더] 실제 함선 위치/방위·실측 사거리로 반경이 움직인다.
			-- 기존 원주 조각을 재활용해 좌현·우현 포격 호, 8초 회전 스캔, 장전 진행, 적선 방위와 명중 펄스를 표시한다.
			local direction = foe.pos - me.pos
			local dd = direction.Magnitude
			local inRange = dd < cannon.range
			local heading = Vector3.new(math.cos(me.theta), 0, math.sin(me.theta))
			local broadside = if dd > 0.1 then math.abs(heading:Cross(direction.Unit).Y) else 0
			local aligned = broadside > 0.5
			-- [조향 가이드] 실제 명중 판정을 바꾸지 않고 가장 가까운 좌/우 선측 90° 위치만 안내한다.
			local enemyBearing = if dd > 0.1 then math.atan2(direction.Z, direction.X) else me.theta
			local turnLeft = (enemyBearing + math.pi / 2 - me.theta + math.pi) % (math.pi * 2) - math.pi
			local turnRight = (enemyBearing - math.pi / 2 - me.theta + math.pi) % (math.pi * 2) - math.pi
			local turnNeeded = if math.abs(turnRight) < math.abs(turnLeft) then turnRight else turnLeft
			local steerCue = if turnNeeded >= 0 then "우현으로 조타" else "좌현으로 조타"
			local tau = math.pi * 2
			local scanAngle = (now * 2.45) % tau -- [탐지광] 약 2.6초/회전, 조각 잔광은 점진적으로 감쇠
			local cd = cannon.cd * (if now < skillUntil.rapid then 0.4 else 1)
			local reloadProgress = if opts.card or not inRange then 0 else 1 - math.clamp((nextMeFire - now) / math.max(0.1, cd), 0, 1)
			local firing = now < rangeRing.volleyUntil
			local broadsideReady = phase == "duel" and not opts.card and not opts.cardOnly
				and inRange and aligned and nextMeFire - now <= 0.35 and not firing
			local enemySide = heading:Cross(direction).Y
			local hitFoe = now < rangeRing.impactUntil
			local hitMe = now < rangeRing.hitUntil
			rangeRing.fade = math.clamp(rangeRing.fade + (if phase == "duel" then dt * 3.5 else -dt * 3.5), 0, 1)
			local enemyAngle = if dd > 0.1 then enemyBearing else 0
			-- [해전 원주] 위치와 사거리가 그대로면 고정 원주 좌표를 다시 계산하지 않는다.
			local ringMoved = rangeRing.lastPos ~= me.pos or rangeRing.lastRange ~= cannon.range
			local pulse = 0.5 + 0.5 * math.sin(now * 6)
			for i, seg in rangeRing.segments do
				local angle = rangeRing.angles[i]
				local radial = rangeRing.radials[i]
				if ringMoved then
					local tangent = Vector3.new(-radial.Z, 0, radial.X)
					local at = ORIGIN + me.pos + radial * cannon.range + Vector3.new(0, 0.2, 0)
					seg.CFrame = CFrame.lookAt(at, at + tangent)
				end
				-- 좌·우 선측: 실제 조준 기준인 교차곱 0.5 이상인 방향만 두껍고 밝게.
				local sideY = heading:Cross(radial).Y
				local sideArc = math.abs(sideY) > 0.5
				local charged = ((angle - me.theta + tau) % tau) / tau <= reloadProgress
				local trailAngle = (scanAngle - angle + tau) % tau
				local trail = if trailAngle < 1.45 then (1 - trailAngle / 1.45) ^ 1.25 else 0 -- [잔광] 좁은 원주 잔상, 뒤쪽만 남는다
				local enemyGap = math.abs((angle - enemyAngle + math.pi) % tau - math.pi)
				local onEnemy = enemyGap < math.pi / #rangeRing.segments * 1.3
				local tint = if sideArc then (if inRange and aligned then Color3.fromRGB(100, 216, 158) else Color3.fromRGB(230, 178, 104))
					else Color3.fromRGB(94, 127, 138)
				local alpha = if sideArc then (if charged then 0.43 else 0.66) else 0.84
				if trail > 0 then
					tint = tint:Lerp(Color3.fromRGB(150, 247, 220), trail)
					alpha = math.min(alpha, 0.83 - 0.63 * trail)
				end
				if onEnemy then
					tint = if inRange and aligned then Color3.fromRGB(114, 255, 177) else Color3.fromRGB(255, 155, 115)
					alpha = math.min(alpha, 0.3 - pulse * 0.19)
				end
				if now < skillUntil.guard and sideArc then
					tint, alpha = Color3.fromRGB(120, 220, 255), 0.12
				elseif now < skillUntil.dash and sideArc then
					tint, alpha = Color3.fromRGB(255, 190, 116), 0.22
				elseif now < skillUntil.rapid and sideArc then
					tint, alpha = Color3.fromRGB(255, 220, 116), 0.13
				elseif firing and sideArc then
					tint, alpha = Color3.fromRGB(255, 231, 136), 0.06
				elseif hitFoe and onEnemy then
					tint, alpha = Color3.fromRGB(255, 243, 192), 0.02
				elseif hitMe then
					tint, alpha = Color3.fromRGB(255, 119, 100), math.min(alpha, 0.34)
				end
				-- [준비 표시] 적이 있는 선측만 황동빛으로 표시하고, 발사하면 기존 섬광으로 넘긴다.
				if broadsideReady and not hitMe and not hitFoe and now >= skillUntil.guard and now >= skillUntil.dash then
					local readyArc = sideArc and sideY * enemySide > 0
					tint = if readyArc then Color3.fromRGB(249, 201, 126) else Color3.fromRGB(94, 127, 138)
					alpha = if readyArc then 0.25 else 0.9
				end
				if seg.Color ~= tint then seg.Color = tint end
				-- 비조준 영역은 숨기고 실제 선측과 적 방향만 절제된 밝기로 남긴다.
				alpha = if not sideArc and not onEnemy then 1 else math.max(alpha, 0.48)
				local transparency = if opts.cardOnly then 1 else 1 - rangeRing.fade * (1 - alpha)
				if seg.Transparency ~= transparency then seg.Transparency = transparency end
			end
			rangeRing.lastPos, rangeRing.lastRange = me.pos, cannon.range
			-- [회전 탐색광] 새 물체를 만들지 않고 기존 선박 메시·원주 Attachment 위치만 이동.
			if rangeRing.radar then
				local radar = rangeRing.radar
				local center = ORIGIN + me.pos + Vector3.new(0, 0.3, 0)
				local rim = center + Vector3.new(math.cos(scanAngle), 0, math.sin(scanAngle)) * cannon.range
				local originPosition = radar.hull.CFrame:PointToObjectSpace(center)
				local edgePosition = rangeRing.segments[1].CFrame:PointToObjectSpace(rim)
				if radar.origin.Position ~= originPosition then radar.origin.Position = originPosition end
				if radar.edge.Position ~= edgePosition then radar.edge.Position = edgePosition end
				local enabled = not opts.cardOnly and not broadsideReady and inRange and rangeRing.fade > 0.08 and phase == "duel"
				if radar.beam.Enabled ~= enabled then radar.beam.Enabled = enabled end
				local ready = inRange and aligned
				if radar.ready ~= ready then
					radar.beam.Color = ColorSequence.new(Color3.fromRGB(135, 223, 210),
						if ready then Color3.fromRGB(120, 255, 170) else Color3.fromRGB(255, 211, 136))
					radar.ready = ready
				end
			end
			-- 진입과 선측 조타만 안내한다. 재장전·포격 가능 여부는 기존 장전 막대에 표시한다.
			local messageText = if phase == "duel" and not opts.card and not opts.cardOnly
				then (if not inRange then "적선에 접근" elseif not aligned then steerCue else "") else ""
			local tone = if not inRange then Color3.fromRGB(255, 205, 130) else Color3.fromRGB(255, 185, 123)
			local visible = messageText ~= ""
			if tactic.Visible ~= visible then tactic.Visible = visible end
			if messageText ~= lastTacticText then
				tactic.Text, lastTacticText = messageText, messageText
			end
			if tone ~= lastTacticColor then
				tactic.TextColor3, tacticStroke.Color = tone, tone
				lastTacticColor = tone
			end
			local aim = phase == "duel" and not opts.card and dd < cannon.range * 1.25
			local a0 = ORIGIN + me.pos + Vector3.new(0, 8, 0)
			local a1 = ORIGIN + foe.pos + Vector3.new(0, 6, 0)
			-- [탄도 표시] 같은 프레임의 색상·투명도·간격을 모든 점에서 공유한다.
			local alpha = if not aligned then 0.88 elseif inRange then 0.3 else 0.78
			local tint = if inRange and aligned then Color3.fromRGB(130, 235, 150) else Color3.fromRGB(255, 166, 106)
			local dotDivisor = #trajDots + 1
			for i, dot in trajDots do
				if aim then
					local u = i / dotDivisor
					local frame = CFrame.new(a0:Lerp(a1, u) + Vector3.new(0, math.sin(u * math.pi) * cannon.arc, 0))
					if dot.CFrame ~= frame then dot.CFrame = frame end
					if dot.Transparency ~= alpha then dot.Transparency = alpha end
					if dot.Color ~= tint then dot.Color = tint end
				elseif dot.Transparency ~= 1 then
					dot.Transparency = 1
				end
			end
		end
		do
			-- [함대 항적] 같은 프레임의 날씨와 모바일 교대 위상을 모든 함선에 공유한다.
			local wakeMood = folder:GetAttribute("NavalWeatherMode") or "clear"
			local waveBoost = if wakeMood == "storm" then 1.45 elseif wakeMood == "rain" then 1.18 else 1
			FX.wake(me, "me", now, waveBoost)
			FX.wake(foe, "foe", now, waveBoost)
			for i, e in escorts do
				FX.wake(e, "e" .. i, now, waveBoost)
			end
			-- [아군 함대 포말] 기함과 동일한 물살/선수 물보라를 호출하고 모바일은 교대로 경량화한다.
			local wakePhase = math.floor(now * 3)
			for i, al in allies do
				if not MOBILE_VFX or (i + wakePhase) % 2 == 0 then
					FX.wake(al, "a" .. i, now, waveBoost)
				end
			end
		end
		FX.damage(me, "me", now)
		FX.damage(foe, "foe", now)
		-- [전투 HUD] 실제 표시 값이 바뀌는 경우만 속성을 갱신한다.
		do
			local meSize, foeSize = UDim2.fromScale(meHp, 1), UDim2.fromScale(foeHp, 1)
			if meFill.Size ~= meSize then meFill.Size = meSize end
			if foeFill.Size ~= foeSize then foeFill.Size = foeSize end
		end
		if not opts.cardOnly then
			local dv = (foe.pos - me.pos).Magnitude
			local inRange = dv < cannon.range
			-- [거리 표시] 실제 정수 거리와 사거리 상태가 같은 경우 속성을 다시 쓰지 않는다.
			do
				local distanceText = string.format("적선 %d m · %s", math.floor(dv), if inRange then "사정거리 안 — 포격 중" elseif dv < cannon.range * 1.4 then "조금만 더 접근!" else "사정거리 밖")
				local distanceColor = if inRange then Color3.fromRGB(130, 235, 150) elseif dv < cannon.range * 1.4 then Color3.fromRGB(255, 226, 120) else Color3.fromRGB(255, 255, 255)
				if distLabel.Text ~= distanceText then distLabel.Text = distanceText end
				if distLabel.TextColor3 ~= distanceColor then distLabel.TextColor3 = distanceColor end
			end
			local cdNow = cannon.cd * (if now < skillUntil.rapid then 0.4 else 1)
			local prog = if opts.card or not inRange then 0 else 1 - math.clamp((nextMeFire - now) / math.max(0.1, cdNow), 0, 1)
			do
				local reloadSize = UDim2.new(prog, -8 * prog, 0, 3)
				local reloadColor = if now < skillUntil.rapid then Color3.fromRGB(255, 120, 70) elseif prog >= 1 then Color3.fromRGB(130, 235, 150) else Color3.fromRGB(240, 180, 80)
				if reloadFill.Size ~= reloadSize then reloadFill.Size = reloadSize end
				if reloadFill.BackgroundColor3 ~= reloadColor then reloadFill.BackgroundColor3 = reloadColor end
			end
			do
				local reloadCaption = if not inRange then "사거리 밖"
					elseif prog >= 1 then "장전 완료"
					else "장전 중"
				if reloadText.Text ~= reloadCaption then reloadText.Text = reloadCaption end
			end
			local v = cam:WorldToViewportPoint(ORIGIN + foe.pos)
			local vp = cam.ViewportSize
			local onScr = v.Z > 0 and v.X > 40 and v.X < vp.X - 40 and v.Y > 90 and v.Y < vp.Y - 90
			if foeArrow.Visible ~= not onScr then foeArrow.Visible = not onScr end
			if foeArrowTag.Visible ~= not onScr then foeArrowTag.Visible = not onScr end
			if not onScr then
				local c0 = vp / 2
				local dir = Vector2.new(v.X, v.Y) - c0
				if v.Z < 0 then
					dir = -dir
				end
				if dir.Magnitude < 1 then
					dir = Vector2.new(1, 0)
				end
				dir = dir.Unit
				local kx = if math.abs(dir.X) > 1e-3 then (vp.X / 2 - 60) / math.abs(dir.X) else math.huge
				local ky = if math.abs(dir.Y) > 1e-3 then (vp.Y / 2 - 120) / math.abs(dir.Y) else math.huge
				local pt = c0 + dir * math.min(kx, ky)
				local inset = game:GetService("GuiService"):GetGuiInset()
				local arrowPosition = UDim2.fromOffset(pt.X - inset.X, pt.Y - inset.Y)
				local arrowRotation = math.deg(math.atan2(dir.Y, dir.X))
				local tagPosition = UDim2.fromOffset(pt.X - inset.X - dir.X * 34, pt.Y - inset.Y - dir.Y * 28)
				if foeArrow.Position ~= arrowPosition then foeArrow.Position = arrowPosition end
				if foeArrow.Rotation ~= arrowRotation then foeArrow.Rotation = arrowRotation end
				if foeArrowTag.Position ~= tagPosition then foeArrowTag.Position = tagPosition end
				local arrowText = string.format("적선 %dm", math.floor(dv))
				if foeArrowTag.Text ~= arrowText then foeArrowTag.Text = arrowText end
			end
		end
		do
			local meText = if rt then string.format("%d / %d", math.ceil(meHp * rt.meMax), rt.meMax) else string.format("%d%%", math.ceil(meHp * 100))
			local foeText = if rt then string.format("%d / %d", math.ceil(foeHp * rt.foeMax), rt.foeMax) else string.format("%d%%", math.ceil(foeHp * 100))
			if mePct.Text ~= meText then mePct.Text = meText end
			if foePct.Text ~= foeText then foePct.Text = foeText end
		end
		local hullColor = if meHp < 0.3 then Color3.fromRGB(214, 82, 76) elseif meHp < 0.6 then Color3.fromRGB(226, 178, 80) else Color3.fromRGB(91, 181, 120)
		local allyFlash = math.clamp((rangeRing.hitUntil - now) / 0.55, 0, 1)
		local enemyFlash = math.clamp((rangeRing.impactUntil - now) / 0.48, 0, 1)
		do
			local meColor = hullColor:Lerp(Color3.fromRGB(255, 155, 131), allyFlash)
			local foeColor = Color3.fromRGB(214, 82, 76):Lerp(Color3.fromRGB(255, 218, 153), enemyFlash)
			if meFill.BackgroundColor3 ~= meColor then meFill.BackgroundColor3 = meColor end
			if foeFill.BackgroundColor3 ~= foeColor then foeFill.BackgroundColor3 = foeColor end
		end
		-- [선체 숫자 선명도] 버프 문구 때문에 폰트가 10px까지 줄던 문제를 막는다.
		-- 선체 체력은 항상 14px로, 기존 활성 스킬 시간은 아래 3px 상태 막대로만 표현한다.
		do
			local buffVisible = false
			if mePct.TextSize ~= 14 then mePct.TextSize = 14 end
			for _, sk in SKILLS do
				local remaining = math.max(0, skillUntil[sk.id] - now)
				if remaining > 0 and sk.id ~= "fire" then
					local buffSize = UDim2.new(math.clamp(remaining / sk.dur, 0, 1), 0, 0, 3)
					if buffFill.BackgroundColor3 ~= sk.col then buffFill.BackgroundColor3 = sk.col end
					if buffFill.Size ~= buffSize then buffFill.Size = buffSize end
					buffVisible = true
					break
				end
			end
			if buffFill.Visible ~= buffVisible then buffFill.Visible = buffVisible end
		end
		for _, sk in SKILLS do
			local b = skillBtn[sk.id]
			local left = skillReady[sk.id] - now
			local active = now < skillUntil[sk.id]
			local ready = left <= 0
			local ratio = math.clamp(left / math.max(sk.cd, 0.1), 0, 1)
			if not opts.cardOnly then
				local inset = 4
				if phase ~= "duel" or opts.card then NavalBattle.ButtonFx.state(b, "locked", "사용 불가", nil, inset)
				elseif active then NavalBattle.ButtonFx.state(b, "active", "사용 중", nil, inset)
				elseif not ready then NavalBattle.ButtonFx.state(b, "cooldown", "재사용 대기", 1 - ratio, inset)
				elseif sk.id == "fire" then
					local target = foe.pos - me.pos
					local heading = Vector3.new(math.cos(me.theta), 0, math.sin(me.theta))
					if target.Magnitude >= cannon.range or target.Magnitude < 0.1 then
						NavalBattle.ButtonFx.state(b, "locked", "거리 밖", nil, inset)
					elseif now < nextMeFire then
						NavalBattle.ButtonFx.state(b, "cooldown", "장전 중", math.clamp((nextMeFire - now) / math.max(0.01, cannon.cd * (if now < skillUntil.rapid then 0.4 else 1)), 0, 1), inset)
					elseif math.abs(heading:Cross(target.Unit).Y) <= 0.5 then
						NavalBattle.ButtonFx.state(b, "locked", "선측 맞추기", nil, inset)
					else NavalBattle.ButtonFx.state(b, "ready", "포격 가능", nil, inset) end
				else NavalBattle.ButtonFx.state(b, "ready", "사용 가능", nil, inset) end
			end
			local art = b:FindFirstChild("NavalButtonArtwork")
			local shade = b:FindFirstChild("NavalCooldownShade")
			if shade then
				-- [해상·지상 통일] 원화가 있으면 원 음영 대신 아이콘만 어두워진다.
				local visible = not ready and art == nil
				local transparency = 0.22 + (1 - ratio) * 0.70
				if shade.Visible ~= visible then shade.Visible = visible end
				if shade.BackgroundTransparency ~= transparency then shade.BackgroundTransparency = transparency end
			end
			-- [한글 선명도] 초 숫자·그림자 제거. 아이콘은 어두운 상태에서 점점 원래 색으로 복귀한다.
			local buttonColor = sk.col:Lerp(Color3.fromRGB(49, 59, 75), ratio)
			if b.BackgroundColor3 ~= buttonColor then b.BackgroundColor3 = buttonColor end
			if art and art:IsA("ImageLabel") then
				local transparency = if ready then 0 else ratio * 0.28
				if art.ImageTransparency ~= transparency then art.ImageTransparency = transparency end
			end
			if not ready then
				if not b:GetAttribute("NavalWasCooling") then b:SetAttribute("NavalWasCooling", true) end
			elseif b:GetAttribute("NavalWasCooling") then
				b:SetAttribute("NavalWasCooling", false)
				b:SetAttribute("NavalReadyPulseUntil", now + 0.55)
				do
					local okFx, ButtonFx = pcall(function() return require(script.Parent:FindFirstChild("BattleButtonFx")) end)
					if okFx and ButtonFx then ButtonFx.ready(b) end
				end
                local readyScale = b:FindFirstChild("NavalReadyScale")
                if readyScale and readyScale:IsA("UIScale") then
                    readyScale.Scale = 1.12
                    game:GetService("TweenService"):Create(readyScale, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
                end
			end
			local interactable = ready and phase == "duel" and not opts.cardOnly and not opts.card
			if b.Interactable ~= interactable then b.Interactable = interactable end
			if b.Active ~= interactable then b.Active = interactable end
			if b.AutoButtonColor ~= interactable then b.AutoButtonColor = interactable end
			local rim = b:FindFirstChildOfClass("UIStroke")
			-- Readiness is an icon effect even when the separate outer ring is removed.
			local pulse = math.clamp(((b:GetAttribute("NavalReadyPulseUntil") or 0) - now) / 0.55, 0, 1)
			-- [준비광] 기본색과 준비광을 합성한 최종색만 기록한다.
			if art and art:IsA("ImageLabel") then
				local color = Color3.fromRGB(255, 255, 255):Lerp(Color3.fromRGB(84, 96, 110), ratio)
				if pulse > 0 then color = color:Lerp(Color3.fromRGB(255, 232, 143), pulse * 0.9) end
				if art.ImageColor3 ~= color then art.ImageColor3 = color end
			end
			if rim and rim.Enabled then
				local baseColor = if active then Color3.fromRGB(255, 234, 148)
					elseif ready then Color3.fromRGB(190, 244, 198) else Color3.fromRGB(96, 108, 123)
				local color = baseColor:Lerp(Color3.fromRGB(255, 248, 164), pulse)
				local thickness = 2.2 + 2.6 * pulse
				local transparency = if ready or active then 0.06 else 0.28
				if rim.Color ~= color then rim.Color = color end
				if rim.Thickness ~= thickness then rim.Thickness = thickness end
				if rim.Transparency ~= transparency then rim.Transparency = transparency end
			end
		end
		-- 배 카드: 기함은 전체 막대를, 선단 배는 피해의 절반만 받은 것으로 보여 준다
		for _, mc in myCards do
			local v = 1 - (1 - meHp) * mc.share
			local size = UDim2.fromScale(math.clamp(v, 0, 1), 1)
			local color = if v < 0.35 then Color3.fromRGB(214, 82, 76) else mc.c.color
			if mc.c.fill.Size ~= size then mc.c.fill.Size = size end
			if mc.c.fill.BackgroundColor3 ~= color then mc.c.fill.BackgroundColor3 = color end
			if loser == "me" and sinkStart and mc.share == 1 and mc.c.frame.BackgroundTransparency ~= 0.6 then
				mc.c.frame.BackgroundTransparency = 0.6
			end
		end
		for _, fc in foeCards do
			local v = 1 - (1 - foeHp) * fc.share
			local size = UDim2.fromScale(math.clamp(v, 0, 1), 1)
			if fc.c.fill.Size ~= size then fc.c.fill.Size = size end
			if loser == "foe" and sinkStart and fc.share == 1 and fc.c.frame.BackgroundTransparency ~= 0.6 then
				fc.c.frame.BackgroundTransparency = 0.6
			end
		end

		if not opts.cardOnly then -- 카드 전용 화면은 월드 카메라를 변경하지 않는다.
			-- [접현 시네마] 포격 중에는 2척을 넓게, 백병전 중에는 갑판 높이로 부드럽게 줌인한다.
			-- 카드판과 침몰 연출은 종전 카메라 흐름을 유지한다. 화면 효과로만 쓰인다.
			shake = math.max(0, shake - 3.6 * dt)
			shake = math.min(shake, MobileUI.BattleShakeMax)
			local killZoom = if sinkStart then -math.clamp((now - sinkStart) / 1.4, 0, 1) * 8 else 0
			kick *= 0.86 ^ (dt * 60)
			local boardingView = phase == "board" and FX.boardingPhysical and not cardBusy and not sinkStart
				and not game:GetService("GuiService").ReducedMotionEnabled
			FX.boardZoom += ((if boardingView then 1 else 0) - FX.boardZoom) * (1 - math.exp(-dt * 4.2))
			-- Keep impact on the hull in live combat instead of jumping the camera.
			-- Non-interactive replay, boarding and the end shot keep their old framing.
			local liveDuel = RT and phase == "duel"
			local reduced = (liveDuel or FX.boardingPhysical == true) and GuiService.ReducedMotionEnabled
			local cx, cy, fovPulse
			if liveDuel or reduced then
				cx, cy, fovPulse = NavalFeel.camera(now, shake, kick, reduced)
			else
				cx, cy, fovPulse = (math.random() - 0.5) * shake, (math.random() - 0.5) * shake,
					-kick * 0.6 + math.min(shake, 2.5) * 2
			end
			local cameraFov = (if opts.cardOnly then (if MOBILE_VFX then 73 else 75) else (if MOBILE_VFX then 69 else 71)) + fovPulse + (if reduced then 0 else (me.speed / myTop) * 5) + killZoom - FX.boardZoom * (17 + math.clamp(me.fx.stage or 2, 1, 6) * 0.6)
			local sep = foe.pos - me.pos
			local heading = forward(me.theta)
			local camPos, focus = navalFollowView(me, foe, heading)
			local manualView = phase == "duel" and not cardBusy and not sinkStart and FX.boardZoom <= 0.01 and workspace.CurrentCamera == cam
			if cameraView.button and cameraView.button.Visible ~= manualView then
				cameraView.button.Visible = manualView
			end
			local firstFrame
			if manualView and cameraView.mode == "first" then
				firstFrame = navalDeckFrame(folder, me.model, cameraView.deckEye, heading)
				if not firstFrame then
					cameraView.mode = "third"
					cameraView.sync()
				end
			end
			if manualView and cameraView.mode == "far" then
				-- Widen distance and height, preserving the original horizontal camera bearing for steering.
				camPos = focus + (camPos - focus) * 1.29 + Vector3.new(0, 14, 0)
			end
			if cardBusy then
				local mid = (me.pos + foe.pos) / 2
				local perp = Vector3.new(-sep.Z, 0, sep.X)
				perp = if perp.Magnitude > 0.1 then perp.Unit else Vector3.new(0, 0, 1)
				focus = ORIGIN + mid + Vector3.new(0, 2, 0)
				camPos = ORIGIN + mid + perp * 112 + Vector3.new(0, 40, 0)
			elseif FX.boardZoom > 0.01 then
				local mid = (me.pos + foe.pos) / 2
				local perp = Vector3.new(-sep.Z, 0, sep.X)
				perp = if perp.Magnitude > 0.1 then perp.Unit else Vector3.new(0, 0, 1)
				local closePos = ORIGIN + mid + perp * (if MOBILE_VFX then 69 else 58) + Vector3.new(0, if MOBILE_VFX then 28 else 23, 0)
				local closeFocus = ORIGIN + mid + Vector3.new(0, 7, 0)
				camPos = camPos:Lerp(closePos, FX.boardZoom)
				focus = focus:Lerp(closeFocus, FX.boardZoom)
			end
			if phase == "end" and not opts.cardOnly and endAt then
				-- [종전 시네마] 초반에는 침몰 함선, 후반에는 승리한 함대를 낮은 각도로 보여 준다.
				-- 항복·접현 승리는 침몰을 연출하지 않고 두 함선을 보여 준다.
				local damaged = if loser == "me" then me else foe
				local winnerShip = if opts.winner == "a" then me elseif opts.winner == "b" then foe else me
				-- [침몰 시네마] 배가 수면 밑으로 사라질 때까지 선체를 따라 내려보고 이후 승전함으로 전환한다.
				local sinkingTime = if FX.sink then math.clamp((now - endAt) / FX.sink.duration, 0, 1) else 0
				local showingSinking = FX.sink and sinkingTime < 0.91
				local focusShip = if showingSinking then damaged else winnerShip
				local shot = ORIGIN + focusShip.pos + Vector3.new(0,
					if showingSinking then math.max(1, 7 - sinkingTime * 5) else 9, 0)
				local retreat = forward(focusShip.theta)
				local desired = shot - retreat * (if showingSinking then 95 - sinkingTime * 12 else 110)
					+ Vector3.new(35, if showingSinking then 27 - sinkingTime * 8 else 36, 22)
				if showingSinking and FX.sink.myth then
					local arc = math.sin(sinkingTime * math.pi) * (if MOBILE_VFX then 12 else 24)
					desired += Vector3.new(-retreat.Z, 0, retreat.X) * arc
				end
				focus = focus:Lerp(shot, 0.92)
				camPos = camPos:Lerp(desired, if MOBILE_VFX then 0.78 else 0.91)
				cameraFov = 66 - (if showingSinking then 7 else 3) * math.clamp((now - endAt) / 1.5, 0, 1)
			end
			-- [카메라 화각] 종전 시네마까지 확정한 최종 화각만 한 번 기록한다.
			if cam.FieldOfView ~= cameraFov then cam.FieldOfView = cameraFov end
			-- [수면 시점] 수평선은 안정적으로 유지하고 근거리 카메라에만 작은 물결 시차를 적용한다.
			if not opts.cardOnly and not cardBusy and phase == "duel" and not reduced then
				local mood = folder:GetAttribute("NavalWeatherMode")
				local cameraSwell = if mood == "storm" then 0.65 elseif mood == "rain" then 0.38 else 0.20
				camPos += Vector3.new(0, math.sin(now * 1.15) * cameraSwell, 0)
			end
			local a = 1 - math.exp(-dt * (if cardBusy then 6 else 2.6))
			-- 카메라 보간 상태를 재사용해 프레임마다 새 테이블을 만들지 않는다.
			if FX.cam then
				FX.cam.pos = FX.cam.pos:Lerp(camPos, a)
				FX.cam.focus = FX.cam.focus:Lerp(focus, a)
			else
				FX.cam = { pos = camPos, focus = focus }
			end
			local followFrame = CFrame.lookAt(FX.cam.pos + Vector3.new(cx, cy, 0), FX.cam.focus)
			local cameraFrame = firstFrame or followFrame
			if cam.CFrame ~= cameraFrame then cam.CFrame = cameraFrame end
			if cameraView.changed then cameraView.lastFrame = cam.CFrame end
		end
	end))

	-- 일정 시간 안에 끝나지 않으면 자동으로 마무리한다
	do
		local timeout = task.delay(130, function()
			while cardBusy and not finished do -- 카드 대결 중에는 시간을 재촉하지 않는다
				task.wait(1)
			end
			if not finished then
				finish()
			end
		end)
		-- [종료된 장면 참조 해제] 자동 종료가 스스로 finish를 호출하면 현재 스레드는 취소하지 않는다.
		table.insert(conns, { Disconnect = function()
			if timeout ~= coroutine.running() and coroutine.status(timeout) ~= "dead" then
				task.cancel(timeout)
			end
		end })
	end

	return { finish = finish }
end

return NavalBattle
