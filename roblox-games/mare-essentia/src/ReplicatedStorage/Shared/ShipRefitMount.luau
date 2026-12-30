--!nonstrict
-- 선박 강화 실물 키트 장착(Roblox 인스턴스 전용). 순수 데이터 Ships.luau와 분리해 로직 검사 환경에서 제외한다.
local ShipDefs = require(script.Parent.Ships)
local Mount = {}

-- [선박 강화 실물 키트] 함종×대포×보강 720개 완성 모델 대신 공용 포신 4종 + 함종별 선체 띠 1개(총 40개)를 붙인다.
-- 좌표는 ShipRefitKit(자동 생성)의 기준 MeshPart 크기 비율이라 배율과 무관하다. 능력치·저장·가격은 바꾸지 않는다.
-- 키트 원본이 아직 로드되지 않았으면 아무것도 하지 않고 기존 색 구분(applyRefitAppearance)만 남는다.
-- Studio 실측(run 50833863229, 갈레온): 기존 배율은 포문 틀(약 1.3 스터드)보다 포신이 너무 작았다 → 2.2배.
local KIT_LENGTH = { culverin = 3.7, demi = 2.6, carronade = 1.65, steam_gun = 2.5 }
local KIT_PLATE = {
	[1] = { material = "WoodPlanks", color = { 96, 63, 41 } },
	[2] = { material = "Metal", color = { 168, 98, 58 } },
	[3] = { material = "CorrodedMetal", color = { 70, 66, 62 } }, -- Studio: 다이아몬드판은 현대 공장 바닥처럼 보여 리벳 철판 느낌의 부식 금속으로
}
function Mount.apply(model: any, shipId: string, cannonId: string?, plating: number?): number
	if model:GetAttribute("MareShipRefitModel") then return 0 end
	local cannon = ShipDefs.CannonById[cannonId or "basic"] or ShipDefs.CannonById.basic
	local level = if ShipDefs.Plating[plating or 0] then (plating or 0) else 0
	local key = shipId .. ":" .. cannon.id .. ":" .. tostring(level)
	if model:GetAttribute("ShipRefitKitKey") == key then return model:GetAttribute("ShipRefitKitParts") or 0 end
	local okData, kitData = pcall(function()
		return require(script.Parent:WaitForChild("ShipRefitKit", 2) :: any)
	end)
	local row = okData and type(kitData) == "table" and kitData[shipId]
	local lib = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets")
	local naval = lib and lib:FindFirstChild("Naval")
	-- 이전 키트 정리 + 숨긴 원본 포신 복구
	for _, child in model:GetDescendants() do
		if child:GetAttribute("ShipRefitKitPart") then child:Destroy()
		elseif child:IsA("BasePart") and child:GetAttribute("ShipRefitKitHidden") then
			child.Transparency = child:GetAttribute("ShipRefitKitHidden")
			child:SetAttribute("ShipRefitKitHidden", nil)
		end
	end
	local placed = 0
	local function part(name: string): any
		for _, piece in model:GetDescendants() do
			if piece:IsA("MeshPart") and (piece.Name:lower() == name or (piece.Parent and piece.Parent.Name:lower() == name)) then return piece end
		end
		return nil
	end
	-- 원본 좌표(glTF X 길이·Y 높이·Z 폭)를 실제 MeshPart 축으로: 수입기가 길이 축을 Z로 돌렸으면 X/Z를 바꾼다.
	local function localOffset(ref: any, f: { number }, swap: boolean): Vector3
		local s = ref.Size
		if swap then return Vector3.new(f[3] * s.X, f[2] * s.Y, f[1] * s.Z) end
		return Vector3.new(f[1] * s.X, f[2] * s.Y, f[3] * s.Z)
	end
	-- 모델 경계 상자 중심을 target에 맞춘다(수입 모델의 피벗 위치와 무관).
	local function placeBox(m: any, target: CFrame)
		local box = m:GetBoundingBox()
		m:PivotTo(target * box:ToObjectSpace(m:GetPivot()))
	end
	local function attach(m: any, ref: any, name: string)
		for _, piece in m:GetDescendants() do
			if piece:IsA("BasePart") then
				piece.Anchored = ref.Anchored
				piece.CanCollide, piece.CanQuery, piece.CanTouch, piece.Massless = false, false, false, true
				if not ref.Anchored then
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1, weld.Parent = ref, piece, piece
				end
			end
		end
		m:SetAttribute("ShipRefitKitPart", true)
		m.Name = name
		m.Parent = ref.Parent
		placed += 1
	end
	-- [포문 덮개] 보강 1단계 이상이면 현측 포문마다 열린 덮개(바깥 타르 참나무·안쪽 붉은 칠·쇠 경첩·줄)를 단다.
	-- 원본 경계(tools/vibe_ship_cannon.py): 폭 1, 경첩=원점, 중심 (0, .5675, .3785).
	if row and row.guns and row.plate and level >= 1 and naval then
		local lid = naval:FindFirstChild("refitkit_portlid")
		local ref = part(row.guns.ref)
		if lid and lid:IsA("Model") and ref then
			local s = ref.Size
			local swap = (row.guns.refSize[1] >= row.guns.refSize[3]) ~= (s.X >= s.Z)
			local _, lSize = lid:GetBoundingBox()
			local up = ref.CFrame.UpVector
			for _, mount in row.guns.mounts do
				if mount.axis ~= "z" then continue end
				local dirLocal = if swap then Vector3.new(mount.side, 0, 0) else Vector3.new(0, 0, mount.side)
				local port = math.max(mount.rad * 2 * s.Y, 0.05) * 2.2
				local origin = ref.CFrame * localOffset(ref, mount.f, swap)
				local dir = ref.CFrame:VectorToWorldSpace(dirLocal)
				local hinge = origin + up * (port * 0.5)
				local center = hinge + up * (0.5675 * port) + dir * (0.3785 * port)
				local copy = lid:Clone()
				copy:ScaleTo(copy:GetScale() * port / math.max(lSize.X, 0.001))
				placeBox(copy, CFrame.lookAt(center, center - dir, up))
				attach(copy, ref, "ShipRefitKitPortLid")
			end
		end
	end
	if row and row.guns and cannon.id ~= "basic" and naval then
		-- v2(상용 디테일 포신)가 등록돼 있으면 우선, 없으면 v1.
		local template = naval:FindFirstChild("refitkit_cannon2_" .. cannon.id) or naval:FindFirstChild("refitkit_cannon_" .. cannon.id)
		local ref = part(row.guns.ref)
		if template and template:IsA("Model") and ref then
			local s = ref.Size
			local swap = (row.guns.refSize[1] >= row.guns.refSize[3]) ~= (s.X >= s.Z)
			local _, tSize = template:GetBoundingBox()
			local tLen = math.max(tSize.X, tSize.Y, tSize.Z)
			local guns = 0
			for _, mount in row.guns.mounts do
				local acrossBeam = mount.axis == "z"
				local dirLocal = if acrossBeam ~= swap then Vector3.new(0, 0, mount.side) else Vector3.new(mount.side, 0, 0)
				local axisSize = if acrossBeam ~= swap then s.Z else s.X
				local length = mount.len * axisSize * (KIT_LENGTH[cannon.id] or 1)
				if length <= 0.01 or tLen <= 0.001 then continue end
				local origin = ref.CFrame * localOffset(ref, mount.f, swap)
				local dir = ref.CFrame:VectorToWorldSpace(dirLocal)
				local center = origin + dir * (length * 0.25)
				local gun = template:Clone()
				gun:ScaleTo(gun:GetScale() * length / tLen)
				placeBox(gun, CFrame.lookAt(center, center - dir, ref.CFrame.UpVector))
				attach(gun, ref, "ShipRefitKitCannon")
				guns += 1
			end
			if guns > 0 then
				ref:SetAttribute("ShipRefitKitHidden", ref.Transparency)
				ref.Transparency = 1
			end
		end
	end
	local look = KIT_PLATE[level]
	if row and row.plate and look and naval then
		local template = naval:FindFirstChild("refitkit_plate_" .. shipId)
		local ref = part(row.plate.ref)
		local source = template and template:FindFirstChildWhichIsA("MeshPart", true)
		if source and ref then
			local band = source:Clone()
			local s = ref.Size
			local scale = row.plate.s
			local swap = s.X < s.Z   -- 선체 띠의 길이 축(glTF X)은 항상 가장 길다
			band.Size = if swap then Vector3.new(scale[3] * s.X, scale[2] * s.Y, scale[1] * s.Z)
				else Vector3.new(scale[1] * s.X, scale[2] * s.Y, scale[3] * s.Z)
			band.CFrame = ref.CFrame * CFrame.new(localOffset(ref, row.plate.f, swap))
			band.Material = (Enum.Material :: any)[look.material]
			band.Color = Color3.fromRGB(look.color[1], look.color[2], look.color[3])
			band.Anchored = ref.Anchored
			band.CanCollide, band.CanQuery, band.CanTouch, band.Massless = false, false, false, true
			if not ref.Anchored then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = ref, band, band
			end
			band:SetAttribute("ShipRefitKitPart", true)
			band.Name = "ShipRefitKitPlate"
			band.Parent = ref.Parent
			placed += 1
		end
	end
	-- [★ 외형] ★4 금박 장식(선수상·선미 조각·창틀), ★5 금박 + 선미 등불(따뜻한 빛). 텍스처 있는 부위는 건드리지 않는다.
	local stars = ShipDefs.refitStars(cannon.id, level)
	-- [★ 띠] 뱃전 아래 가는 띠(제작기가 V5 선체를 84~90% 높이로 잘라 만든 refitkit_trim_<배>): ★3 칠한 띠, ★4 이상 금박.
	if row and row.trim and stars >= 3 and naval then
		local template = naval:FindFirstChild("refitkit_trim_" .. shipId)
		local ref = part(row.trim.ref)
		local source = template and template:FindFirstChildWhichIsA("MeshPart", true)
		if source and ref then
			local strip = source:Clone()
			local s = ref.Size
			local scale = row.trim.s
			local swap = s.X < s.Z
			strip.Size = if swap then Vector3.new(scale[3] * s.X, scale[2] * s.Y, scale[1] * s.Z)
				else Vector3.new(scale[1] * s.X, scale[2] * s.Y, scale[3] * s.Z)
			strip.CFrame = ref.CFrame * CFrame.new(localOffset(ref, row.trim.f, swap))
			strip.Material = if stars >= 4 then Enum.Material.Foil else Enum.Material.WoodPlanks
			strip.Color = if stars >= 4 then Color3.fromRGB(214, 168, 72) else Color3.fromRGB(150, 44, 36)
			strip.Anchored = ref.Anchored
			strip.CanCollide, strip.CanQuery, strip.CanTouch, strip.Massless = false, false, false, true
			if not ref.Anchored then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = ref, strip, strip
			end
			strip:SetAttribute("ShipRefitKitPart", true)
			strip.Name = "ShipRefitKitTrim"
			strip.Parent = ref.Parent
			placed += 1
		end
	end
	local shipPrefix = string.lower(shipId) .. "_"
	for _, piece in model:GetDescendants() do
		if not piece:IsA("MeshPart") then continue end
		local name = string.lower(piece.Name)
		if string.sub(name, 1, #shipPrefix) ~= shipPrefix and piece.Parent then name = string.lower(piece.Parent.Name) end
		if string.sub(name, 1, #shipPrefix) ~= shipPrefix then continue end
		local role = string.match(string.sub(name, #shipPrefix + 1), "^([%w]+)_")
		if role == "sails" then
			-- [★2 새 돛천] 텍스처·문장(SurfaceGui) 없는 돛만 밝은 새 돛천으로. ★1로 내려가면 원래 색.
			local savedSail = piece:GetAttribute("ShipStarSailColor")
			if savedSail then piece.Color = savedSail; piece:SetAttribute("ShipStarSailColor", nil) end
			if stars >= 2 and piece.TextureID == "" and not piece:FindFirstChildOfClass("SurfaceAppearance")
				and not piece:FindFirstChild("MareSailDesign") then
				piece:SetAttribute("ShipStarSailColor", piece.Color)
				piece.Color = piece.Color:Lerp(Color3.fromRGB(250, 246, 234), 0.45)
			end
			continue
		end
		if role ~= "ornament" and not (role == "windows" and stars >= 5) then continue end
		local saved = piece:GetAttribute("ShipStarOriginalColor")
		if saved then piece.Color, piece.Material = saved, (Enum.Material :: any)[piece:GetAttribute("ShipStarOriginalMaterial")] end
		for _, light in piece:GetChildren() do
			if light.Name == "ShipStarLantern" then light:Destroy() end
		end
		if stars < 4 or piece.TextureID ~= "" or piece:FindFirstChildOfClass("SurfaceAppearance") then continue end
		if not saved then
			piece:SetAttribute("ShipStarOriginalColor", piece.Color)
			piece:SetAttribute("ShipStarOriginalMaterial", piece.Material.Name)
		end
		piece.Color = if role == "windows" then Color3.fromRGB(255, 214, 140) else Color3.fromRGB(214, 168, 72)
		piece.Material = if role == "windows" then Enum.Material.Neon else Enum.Material.Foil
		if role == "windows" then
			local light = Instance.new("PointLight")
			light.Name = "ShipStarLantern"
			light.Color, light.Brightness, light.Range = Color3.fromRGB(255, 196, 120), 1.6, 14
			light.Parent = piece
		end
	end
	model:SetAttribute("ShipRefitStars", stars)
	model:SetAttribute("ShipRefitKitKey", key)
	model:SetAttribute("ShipRefitKitParts", placed)
	return placed
end

return Mount
