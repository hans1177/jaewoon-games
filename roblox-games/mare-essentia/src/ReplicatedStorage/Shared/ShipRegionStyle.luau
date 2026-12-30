--!nonstrict
-- [선박 지역색 2026-12-24 오너 "선박 재질이 지역·대륙별 특징 없이 모두 비슷"]
-- 모든 v5 선박이 같은 생성기 재질 이름(hull·wood·darkwood·deck·pale·sail·gold…)과 같은 색을 써서 똑같아 보였다.
-- 배 종류 → 지역 → 재질 이름별 색·재질감(Roblox Material)을 덮어쓴다. 질감 지도(TextureID/SurfaceAppearance) 있는 부품은 건드리지 않는다.
-- 연출 전용: 크기·판정·성능 불변.
local M = {}

local C = Color3.fromRGB
local WOOD, PLANK, FABRIC, METAL = Enum.Material.Wood, Enum.Material.WoodPlanks, Enum.Material.Fabric, Enum.Material.Metal

-- 지역 팔레트: 재질 이름 → {색, 재질감}
local PAL = {
	-- 북해: 타르 먹인 검은 참나무 + 빛바랜 삼베 돛
	north_sea = { hull = { C(54, 42, 34), PLANK }, hull2 = { C(70, 54, 40), PLANK }, wood = { C(92, 70, 50), WOOD }, darkwood = { C(36, 28, 24), WOOD },
		deck = { C(120, 98, 72), PLANK }, pale = { C(150, 132, 104), WOOD }, sail = { C(214, 204, 180), FABRIC }, sailshade = { C(176, 166, 146), FABRIC }, gold = { C(150, 120, 70), METAL } },
	-- 대서양 유럽(포르투갈·스페인·잉글랜드): 갈색 참나무 + 황토 띠 + 흰 범포
	atlantic_europe = { hull = { C(96, 62, 38), PLANK }, hull2 = { C(176, 132, 64), WOOD }, wood = { C(128, 84, 50), WOOD }, darkwood = { C(54, 36, 26), WOOD },
		deck = { C(168, 128, 86), PLANK }, pale = { C(200, 170, 120), WOOD }, sail = { C(236, 226, 200), FABRIC }, sailshade = { C(196, 186, 162), FABRIC }, gold = { C(214, 170, 70), METAL } },
	-- 지중해(베네치아·오스만 갤리): 붉은 황토 선체 + 금박 + 줄무늬 돛
	mediterranean = { hull = { C(142, 58, 38), WOOD }, hull2 = { C(40, 50, 70), WOOD }, wood = { C(150, 96, 56), WOOD }, darkwood = { C(66, 34, 26), WOOD },
		deck = { C(186, 146, 96), PLANK }, pale = { C(226, 196, 140), WOOD }, sail = { C(244, 236, 214), FABRIC }, sailshade = { C(170, 60, 50), FABRIC }, gold = { C(236, 190, 80), METAL } },
	-- 홍해·아라비아(다우): 밝은 티크 + 기름 먹인 선체 + 흰 무명 삼각돛
	red_sea = { hull = { C(176, 132, 82), WOOD }, hull2 = { C(140, 100, 60), WOOD }, wood = { C(196, 150, 96), WOOD }, darkwood = { C(98, 66, 42), WOOD },
		deck = { C(212, 176, 124), PLANK }, pale = { C(236, 214, 170), WOOD }, sail = { C(246, 240, 226), FABRIC }, sailshade = { C(214, 204, 184), FABRIC }, gold = { C(200, 160, 90), METAL } },
	-- 남아시아(인도 말라바르): 코코넛 섬유로 꿰맨 티크 + 붉은·초록 칠 + 황백 돛
	south_asia = { hull = { C(150, 104, 62), WOOD }, hull2 = { C(60, 110, 80), WOOD }, wood = { C(180, 128, 76), WOOD }, darkwood = { C(84, 56, 36), WOOD },
		deck = { C(200, 160, 108), PLANK }, pale = { C(230, 200, 150), WOOD }, sail = { C(236, 222, 186), FABRIC }, sailshade = { C(190, 90, 60), FABRIC }, gold = { C(220, 170, 70), METAL } },
	-- 동아프리카(스와힐리 음테페·자하지): 맹그로브 목재 + 야자잎 돗자리 돛
	east_africa = { hull = { C(150, 110, 72), WOOD }, hull2 = { C(120, 84, 54), WOOD }, wood = { C(170, 126, 82), WOOD }, darkwood = { C(80, 56, 38), WOOD },
		deck = { C(186, 150, 104), PLANK }, pale = { C(214, 186, 136), WOOD }, sail = { C(200, 176, 124), FABRIC }, sailshade = { C(170, 146, 100), FABRIC }, gold = { C(190, 150, 90), METAL } },
	-- 서아프리카(통나무 카누): 짙은 조각 목재 + 붉은 흙 문양
	west_africa = { hull = { C(84, 54, 34), WOOD }, hull2 = { C(150, 70, 40), WOOD }, wood = { C(110, 74, 46), WOOD }, darkwood = { C(52, 34, 24), WOOD },
		deck = { C(140, 104, 70), WOOD }, pale = { C(190, 150, 100), WOOD }, sail = { C(206, 186, 140), FABRIC }, sailshade = { C(150, 70, 40), FABRIC }, gold = { C(200, 150, 70), METAL } },
	-- 동아시아(명 정크): 옻칠 붉은 갈색 + 검은 띠 + 대나무 살 황토 돛
	east_asia = { hull = { C(120, 42, 30), WOOD }, hull2 = { C(30, 28, 28), WOOD }, wood = { C(150, 70, 44), WOOD }, darkwood = { C(44, 26, 22), WOOD },
		deck = { C(170, 120, 78), PLANK }, pale = { C(210, 170, 110), WOOD }, sail = { C(196, 128, 66), FABRIC }, sailshade = { C(150, 92, 48), FABRIC }, gold = { C(220, 170, 60), METAL } },
	-- 조선(판옥선·거북선): 자연 소나무 + 검은 띠 + 미색 삼베 돛
	korea = { hull = { C(156, 116, 74), WOOD }, hull2 = { C(40, 36, 34), WOOD }, wood = { C(176, 134, 86), WOOD }, darkwood = { C(70, 50, 36), WOOD },
		deck = { C(196, 160, 112), PLANK }, pale = { C(222, 196, 150), WOOD }, sail = { C(232, 222, 196), FABRIC }, sailshade = { C(190, 180, 156), FABRIC }, gold = { C(180, 150, 90), METAL } },
	-- 일본(세키부네): 짙은 삼나무 + 검은 옻칠 + 흰 무명 돛
	japan = { hull = { C(70, 46, 32), WOOD }, hull2 = { C(26, 24, 24), WOOD }, wood = { C(110, 76, 50), WOOD }, darkwood = { C(36, 26, 22), WOOD },
		deck = { C(176, 140, 96), PLANK }, pale = { C(214, 190, 150), WOOD }, sail = { C(244, 240, 230), FABRIC }, sailshade = { C(200, 196, 186), FABRIC }, gold = { C(200, 160, 70), METAL } },
	-- 동남아(프라우·코티아): 밝게 칠한 선체 + 파란 띠 + 판다누스 돗자리 돛
	southeast_asia = { hull = { C(190, 112, 56), WOOD }, hull2 = { C(50, 90, 140), WOOD }, wood = { C(196, 140, 82), WOOD }, darkwood = { C(90, 60, 38), WOOD },
		deck = { C(206, 170, 116), PLANK }, pale = { C(232, 204, 150), WOOD }, sail = { C(208, 184, 128), FABRIC }, sailshade = { C(176, 150, 100), FABRIC }, gold = { C(220, 170, 70), METAL } },
	-- 아메리카(카리브): 초록·청록 칠 + 흰 범포
	americas = { hull = { C(66, 96, 80), WOOD }, hull2 = { C(200, 180, 120), WOOD }, wood = { C(120, 86, 56), WOOD }, darkwood = { C(48, 40, 32), WOOD },
		deck = { C(176, 140, 96), PLANK }, pale = { C(210, 184, 140), WOOD }, sail = { C(240, 232, 212), FABRIC }, sailshade = { C(196, 190, 172), FABRIC }, gold = { C(210, 170, 70), METAL } },
}

-- 배 종류 → 지역(Ships.regions 없는 배·나라 전용 배 포함)
local SHIP_REGION = {
	galley = "mediterranean", xebec = "mediterranean", kadirga = "mediterranean",
	cog = "north_sea", fluyt = "north_sea", east_indiaman = "north_sea",
	carrack = "atlantic_europe", nau = "atlantic_europe", caravel = "atlantic_europe", galleon = "atlantic_europe", frigate = "atlantic_europe", corvette = "atlantic_europe", privateer = "atlantic_europe",
	brigantine = "americas", manila_galleon = "southeast_asia",
	dhow = "red_sea", baghlah = "red_sea", pattamar = "south_asia", kotia = "south_asia",
	mtepe = "east_africa", jahazi = "east_africa", pirogue = "west_africa",
	junk = "east_asia", geobukseon = "korea", panokseon = "korea", sekibune = "japan", kobaya = "japan",
	prau = "southeast_asia",
}

function M.regionOf(shipId)
	return SHIP_REGION[shipId]
end

-- model 안의 '<shipId>_<부위>_<재질>' 메시에 지역 팔레트를 입힌다.
function M.apply(model, shipId)
	local region = SHIP_REGION[shipId]
	local pal = region and PAL[region]
	if not (model and pal) then return 0 end
	local prefix = string.lower(shipId) .. "_"
	local n = 0
	for _, p in model:GetDescendants() do
		if p:IsA("MeshPart") and p.TextureID == "" and not p:FindFirstChildOfClass("SurfaceAppearance") and p.MaterialVariant == "" then
			local name = string.lower(p.Name)
			if string.sub(name, 1, #prefix) ~= prefix and p.Parent then name = string.lower(p.Parent.Name) end
			if string.sub(name, 1, #prefix) == prefix then
				local mat = string.match(string.sub(name, #prefix + 1), "^[%w]+_([%w]+)$")
				local row = mat and pal[mat]
				if row then
					if p:GetAttribute("MareRegionOriginalColor") == nil then p:SetAttribute("MareRegionOriginalColor", p.Color) end
					p.Color, p.Material = row[1], row[2]
					n += 1
				end
			end
		end
	end
	model:SetAttribute("MareShipRegionStyle", region)
	return n
end

return M
