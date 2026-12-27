--!nonstrict
-- PlacementOverrides.luau · 자동 배치 보정표 (2026-11-28 오너 지시: 자동 배치·자동 수정)
-- 키 "<그룹>/<이름>" → { scale = 배율, yaw = 도, y = 높이 보정(스터드), disabled = 배치 제외, mobileHide = 폰에서 숨김, reason = 이유 }
-- tools/devloop/placement_autofix.py 가 Studio 자동 점검 결과(크기·무질감·뜸)로 채운다. 사람이 고쳐도 된다.
-- 항구(PortScene)·지상(FieldScene, 발견물 포함)·항해(PortScene.placeModel) 배치 함수가 모두 이 표를 따른다.
local PlacementOverrides = {}

PlacementOverrides.DATA = {
	-- AUTO:BEGIN (placement_autofix.py 가 씀)
	-- AUTO:END
	-- 예: ["Town/lisbon_house_2"] = { scale = 1.2, yaw = 90, y = -0.3 },
}

function PlacementOverrides.get(kind: string, asset: string)
	return PlacementOverrides.DATA[tostring(kind) .. "/" .. tostring(asset)]
end

-- 배치된 모델에 회전·높이 보정을 적용한다(크기는 배치 전에 desired 에 곱한다).
function PlacementOverrides.apply(m, ov)
	if not (m and ov) then return m end
	local pivot = m:GetPivot()
	if ov.y then pivot = pivot + Vector3.new(0, ov.y, 0) end
	if ov.yaw then pivot = pivot * CFrame.Angles(0, math.rad(ov.yaw), 0) end
	m:PivotTo(pivot)
	m:SetAttribute("PlacementOverride", true)
	return m
end

-- [겹침·길 피하기] 자동 슬롯 모델이 다른 건물·길(이름에 Road/Street/Path)과 겹치면 주변 후보 위치에서 비킨다.
-- 끝까지 겹치면 제자리에 둔다(기존 배치 흐름을 깨지 않음). 결과는 속성 PlacementNudge 로 남긴다.
local function overlapCount(m, cf, size)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { m }
	local n = 0
	for _, part in workspace:GetPartBoundsInBox(cf, size + Vector3.new(0.6, 0, 0.6), params) do
		local isPath = string.find(part.Name, "Road", 1, true) or string.find(part.Name, "Street", 1, true) or string.find(part.Name, "Path", 1, true)
		local l = string.lower(part.Name)
		local flat = string.find(l, "ground", 1, true) or string.find(l, "floor", 1, true) or string.find(l, "water", 1, true)
		local solidish = (part.CanCollide or part.Transparency < 0.6) and part.Size.Magnitude > 4 and part.Size.Y > 2 and not flat
		if part.Anchored and (isPath or solidish) then n += 1 end
	end
	return n
end

-- 마을은 workspace 밖에서 지어진 뒤 붙는다. 공간 질의는 workspace 안에서만 되므로 그 전에는 줄 세워 두고
-- 마을이 붙은 직후 flush() 로 한꺼번에 처리한다(2026-11-28: 예전엔 검사가 늘 0건이라 겹침이 그대로였음).
PlacementOverrides.pending = {}
function PlacementOverrides.flush()
	local list = PlacementOverrides.pending
	PlacementOverrides.pending = {}
	for _, m in list do
		if m.Parent and m:IsDescendantOf(workspace) then PlacementOverrides.avoidOverlap(m) end
	end
end

function PlacementOverrides.avoidOverlap(m)
	if not (m and m.Parent) then return end
	if not m:IsDescendantOf(workspace) then
		table.insert(PlacementOverrides.pending, m)
		return
	end
	local ok, cf, size = pcall(function() return m:GetBoundingBox() end)
	if not ok then return end
	if overlapCount(m, cf, size) == 0 then return end
	local base = m:GetPivot()
	local best, bestN = nil, math.huge
	for _, d in { Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, 4), Vector3.new(0, 0, -4), Vector3.new(6, 0, 6), Vector3.new(-6, 0, -6), Vector3.new(6, 0, -6), Vector3.new(-6, 0, 6), Vector3.new(9, 0, 0), Vector3.new(-9, 0, 0), Vector3.new(0, 0, 9), Vector3.new(0, 0, -9) } do
		local n = overlapCount(m, cf + d, size)
		if n < bestN then best, bestN = d, n end
		if n == 0 then break end
	end
	if best and bestN == 0 then
		m:PivotTo(base + best)
		m:SetAttribute("PlacementNudge", tostring(best))
	else
		-- 이동으로 해결되지 않는 독립 장식은 기존 필지의 통로와 건축 본체를 우선한다.
		-- 구조물은 호출 단계에서 제외되므로 숨기거나 철거하지 않는다.
		m:SetAttribute("PlacementNudge", "blocked")
	end
end

-- [지역색] 지정된 항구의 벽·지붕 팔레트만 사용한다. 원본 재질·색상·부위 구분은 보존한다.
function PlacementOverrides.regionTint(m, portId: string)
	local identity = require(script.Parent.PortIdentity).get(portId)
	if not identity then return end
	local facade, tiles = identity.facade, identity.roofTint
	local wallTone = Color3.fromRGB(facade[1], facade[2], facade[3])
	local roofTone = Color3.fromRGB(tiles[1], tiles[2], tiles[3])
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95
			and not d:FindFirstChildOfClass("SurfaceAppearance") and d.MaterialVariant == ""
			and not (d:IsA("MeshPart") and d.TextureID ~= "")
			and (d.Material == Enum.Material.Plastic or d.Material == Enum.Material.SmoothPlastic) then
			local role = d.Name:lower()
			local low = math.min(d.Color.R, d.Color.G, d.Color.B)
			local high = math.max(d.Color.R, d.Color.G, d.Color.B)
			-- 이미 복원된 재질과 원래 색이 있는 표면은 다시 물들이지 않는다.
			if low < 0.35 or high - low > 0.10 then continue end
			local tone
			if role:find("roof", 1, true) or role:find("tile", 1, true) or role:find("shingle", 1, true) then
				tone = roofTone
			elseif role:find("wall", 1, true) or role:find("plaster", 1, true) or role:find("facade", 1, true) then
				tone = wallTone
			end
			if not tone then continue end
			-- 원본 특수 메시·데칼·텍스처도 지역색을 덮지 않는다.
			local textured = false
			for _, child in d:GetChildren() do
				if (child:IsA("SpecialMesh") and child.TextureId ~= "")
					or ((child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "") then
					textured = true
					break
				end
			end
			if not textured then d.Color = d.Color:Lerp(tone, 0.12) end
		end
	end
	m:SetAttribute("RegionTint", portId)
end

return PlacementOverrides
