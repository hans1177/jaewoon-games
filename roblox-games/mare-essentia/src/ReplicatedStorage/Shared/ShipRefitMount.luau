--!nonstrict
-- 선박 강화 실물 키트 장착(Roblox 인스턴스 전용). 순수 데이터 Ships.luau와 분리해 로직 검사 환경에서 제외한다.
local ShipDefs = require(script.Parent.Ships)
local Mount = {}

-- [선박 강화 실물 키트] 함종×대포×보강 720개 완성 모델 대신 공용 포신 4종 + 함종별 선체 띠 1개(총 40개)를 붙인다.
-- 좌표는 ShipRefitKit(자동 생성)의 기준 MeshPart 크기 비율이라 배율과 무관하다. 능력치·저장·가격은 바꾸지 않는다.
-- 키트 원본이 아직 로드되지 않았으면 아무것도 하지 않고 기존 색 구분(applyRefitAppearance)만 남는다.
local KIT_LENGTH = { culverin = 1.7, demi = 1.2, carronade = 0.75, steam_gun = 1.15 }
local KIT_PLATE = {
	[1] = { material = "WoodPlanks", color = { 96, 63, 41 } },
	[2] = { material = "Metal", color = { 168, 98, 58 } },
	[3] = { material = "DiamondPlate", color = { 52, 56, 62 } },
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
	if row and row.guns and cannon.id ~= "basic" and naval then
		local template = naval:FindFirstChild("refitkit_cannon_" .. cannon.id)
		local ref = part(row.guns.ref)
		if template and template:IsA("Model") and ref then
			local s = ref.Size
			local swap = (row.guns.refSize[1] >= row.guns.refSize[3]) ~= (s.X >= s.Z)
			local _, tSize = template:GetBoundingBox()
			local tLen = math.max(tSize.X, tSize.Y, tSize.Z)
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
				gun:PivotTo(CFrame.lookAt(center, center - dir))
				for _, piece in gun:GetDescendants() do
					if piece:IsA("BasePart") then
						piece.Anchored = ref.Anchored
						piece.CanCollide, piece.CanQuery, piece.CanTouch, piece.Massless = false, false, false, true
						if not ref.Anchored then
							local weld = Instance.new("WeldConstraint")
							weld.Part0, weld.Part1, weld.Parent = ref, piece, piece
						end
					end
				end
				gun:SetAttribute("ShipRefitKitPart", true)
				gun.Name = "ShipRefitKitCannon"
				gun.Parent = ref.Parent
				placed += 1
			end
			if placed > 0 then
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
	model:SetAttribute("ShipRefitKitKey", key)
	model:SetAttribute("ShipRefitKitParts", placed)
	return placed
end

return Mount
