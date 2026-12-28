--!nonstrict
-- 국가 국기: UI 도형만으로 그린 단순한 상징 (실제 국기의 간략화 표현이며 외부 이미지는 쓰지 않는다)
-- 도형: { x, y, w, h, 색 } 비율(0~1) 사각형, 원은 { "o", cx, cy, 지름비, 색 }

local W, R, B = Color3.fromRGB(240, 240, 236), Color3.fromRGB(190, 40, 50), Color3.fromRGB(40, 70, 150)

-- [1517 깃발 고증 2026-12-23 ChatGPT G4 #20742 댓글 7979599944] 근현대 국기(부산 태극기 등) 제거, 당시 왕실·군기·항만 문장 근사.
-- 1517: 왕실/군기/항만 문장 작은 UI 근사. 사료 부족 항목은 무문 천 대체.
local G = Color3.fromRGB(230,187,74)
local K = Color3.fromRGB(31,30,29)
local LINEN = Color3.fromRGB(215,202,175)
local PARCHMENT = Color3.fromRGB(231,218,191)
local OCHRE = Color3.fromRGB(210,174,76)
local DEEPRED = Color3.fromRGB(162,39,44)
local ROYALBLUE = Color3.fromRGB(39,69,131)
local function crossMarks(out,x,y)
 table.insert(out,{"r",x,y,.115,.055,45,W})
 table.insert(out,{"r",x,y,.115,.055,-45,W})
end
local function fleur(out,x,y)
 table.insert(out,{"r",x,y-.025,.037,.19,0,G})
 table.insert(out,{"r",x-.034,y-.026,.045,.13,-31,G})
 table.insert(out,{"r",x+.034,y-.026,.045,.13,31,G})
 table.insert(out,{x-.062,y+.034,.124,.035,G})
 table.insert(out,{"r",x-.025,y+.10,.032,.10,34,G})
 table.insert(out,{"r",x+.025,y+.10,.032,.10,-34,G})
end
local function crown(out,x,y)
 table.insert(out,{x-.077,y+.043,.154,.040,G})
 table.insert(out,{"r",x-.057,y-.020,.033,.12,-13,G})
 table.insert(out,{"r",x,y-.033,.035,.15,0,G})
 table.insert(out,{"r",x+.057,y-.020,.033,.12,13,G})
 table.insert(out,{x-.071,y+.011,.142,.045,G})
end
local FLAGS = {
 england = {{0,0,1,1,W},{.43,0,.14,1,R},{0,.40,1,.20,R}},
 netherlands = {{0,0,1,1,R},{.36,0,.28,1,K}}, -- Amsterdam 항만 표지, 독립국기 아님
 france = {{0,0,1,1,ROYALBLUE}}, -- 왕실 청지 금백합
 portugal = {{0,0,1,1,W},{.42,.14,.16,.72,R},{.24,.38,.52,.24,R},{.470,.23,.06,.54,W},{.30,.455,.40,.09,W}}, -- 항해 돛의 그리스도기사단 표지
 spain = {{0,0,1,1,W},{"r",.5,.5,1.13,.13,34,R},{"r",.5,.5,1.13,.13,-34,R},{"r",.29,.18,.09,.13,-35,R},{"r",.71,.82,.09,.13,-35,R},{"r",.29,.82,.09,.13,35,R},{"r",.71,.18,.09,.13,35,R}}, -- 부르고뉴 군기
 venice = {{0,0,1,1,DEEPRED},{.03,.05,.94,.035,G},{.03,.915,.94,.035,G},{.045,.085,.023,.83,G},{.932,.085,.023,.83,G},
  {"r",.38,.29,.35,.11,-27,G},{"r",.40,.34,.31,.085,-17,G},{"r",.42,.38,.27,.07,-7,G},
  {"r",.46,.55,.40,.18,0,G},{"o",.68,.43,.13,G},{"r",.72,.46,.12,.075,0,G},
  {"r",.67,.57,.07,.17,-13,G},{"r",.60,.68,.055,.20,-15,G},{"r",.33,.69,.055,.18,15,G},{"r",.40,.69,.055,.18,-12,G},
  {"r",.25,.49,.07,.19,-36,G},{"r",.20,.40,.07,.13,30,G},{.69,.60,.21,.17,G},{.704,.615,.086,.14,W},{.800,.615,.086,.14,W}}, -- 성마르코 날개사자 문장 근사
 denmark = {{0,0,1,1,R},{.29,0,.13,1,W},{0,.42,1,.18,W}},
 sweden = {{0,0,1,1,ROYALBLUE}}, -- 중세 삼왕관
 ottoman = {{0,0,1,1,DEEPRED}}, -- 1517 셀림 군기 적색 기록
 swahili = {{0,0,1,1,LINEN}}, -- 단일 왕국 국기 근거 없음
 malabar = {{0,0,1,1,PARCHMENT}},
 china = {{0,0,1,1,OCHRE}}, -- 명 황실색, 황룡 국기 아님
 korea = {{0,0,1,1,W}}, -- 1474 의장기와 현대 태극기 구분, 1517 군영/수군기 원형 확인 전 무문
 japan = {{0,0,1,1,W},{"o",.50,.50,.45,K},{.326,.365,.348,.105,W},{.326,.53,.348,.105,W}}, -- 아시카가 두 줄 가문 문장
 new_spain = {{0,0,1,1,Color3.fromRGB(194,180,154)}}, -- 1517 미성립
}
for _,y in {.22,.50,.78} do crossMarks(FLAGS.netherlands,.50,y) end
fleur(FLAGS.france,.34,.30)
fleur(FLAGS.france,.66,.30)
fleur(FLAGS.france,.50,.68)
crown(FLAGS.sweden,.34,.31)
crown(FLAGS.sweden,.66,.31)
crown(FLAGS.sweden,.50,.68)
local FALLBACK = { { 0, 0, 1, 1, Color3.fromRGB(60, 80, 120) } }

local Flags = {}

function Flags.build(parent, nationId, w, h)
	local root = Instance.new("Frame")
	root.Name = "NationFlag"
	root.Size = UDim2.fromOffset(w, h)
	root.BackgroundColor3 = W
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = root
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(214, 170, 82)
	st.Thickness = 2
	st.Parent = root
	for _, sh in FLAGS[nationId] or FALLBACK do
		if sh[1] == "star" then
			local star = Instance.new("TextLabel")
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Position = UDim2.fromScale(sh[2], sh[3])
			star.Size = UDim2.fromOffset(sh[4] * w, sh[4] * w)
			star.BackgroundTransparency = 1
			star.Text = "★"
			star.Font = Enum.Font.GothamBold
			star.TextColor3 = sh[5]
			star.TextScaled = true
			star.Parent = root
			continue
		end
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		if sh[1] == "r" then
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(sh[2], sh[3])
			f.Size = UDim2.fromOffset(sh[4] * w, sh[5] * h)
			f.Rotation = sh[6]
			f.BackgroundColor3 = sh[7]
		elseif sh[1] == "o" then
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(sh[2], sh[3])
			f.Size = UDim2.fromOffset(sh[4] * w, sh[4] * w)
			f.BackgroundColor3 = sh[5]
			local rc = Instance.new("UICorner")
			rc.CornerRadius = UDim.new(0.5, 0)
			rc.Parent = f
		else
			f.Position = UDim2.fromScale(sh[1], sh[2])
			f.Size = UDim2.fromScale(sh[3], sh[4])
			f.BackgroundColor3 = sh[5]
		end
		f.Parent = root
	end
	root.Parent = parent
	return root
end

-- [돛 문장] 기존 원화와 제한된 문장 기호만 그린다. 외부 입력 이미지나 신규 3D 파츠 없음.
function Flags.drawSailDesign(parent, raw, defs, ids, preview, material, onSail, sails)
	local design = defs.sanitizeSailDesign(raw)
	if not design then return end
	local function color(id)
		local c = defs.SailColors[id]
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	local panel = Instance.new("Frame")
	panel.Name = "SailDesignCanvas"
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundColor3 = color(design.base)
	panel.BackgroundTransparency = if preview then 0 else 1
	panel.BorderSizePixel = 0
	panel.ClipsDescendants = true
	panel.Parent = parent
	-- 사각형 하나(중심 x,y · 크기 w,h · 회전 · 원형 여부)를 그린다. 모든 문장은 이 기하만 쓴다.
	local function rect(host, x, y, w, h, rot, c, z, round)
		local shape = Instance.new("Frame")
		shape.BorderSizePixel = 0
		shape.BackgroundColor3 = c
		shape.AnchorPoint = Vector2.new(.5, .5)
		shape.Position = UDim2.fromScale(x, y)
		shape.Size = UDim2.fromScale(w, h)
		shape.Rotation = rot
		shape.ZIndex = z
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(.5, 0)
			corner.Parent = shape
		end
		shape.Parent = host
		return shape
	end
	-- [바탕 분할] 문장학 분할을 두 번째 색으로 칠한다(문양 아래 층).
	-- 실제 돛 면(onSail)은 SurfaceGui가 메시 윤곽이 아닌 경계 상자에 그려져 분할이 허공에 뜬다(Studio 50846952443).
	-- 분할은 미리보기와 돛대 깃발에만 그린다.
	if design.division and not onSail then
		local dc = color(design.divColor)
		local split = Instance.new("Frame")
		split.Name = "SailDivision"
		split.Size, split.BackgroundTransparency, split.ZIndex = UDim2.fromScale(1, 1), 1, 1
		split.ClipsDescendants = true
		split.Parent = panel
		local d = design.division
		if d == "pale" then rect(split, .75, .5, .5, 1, 0, dc, 1)
		elseif d == "fess" then rect(split, .5, .75, 1, .5, 0, dc, 1)
		elseif d == "quarterly" then rect(split, .75, .25, .5, .5, 0, dc, 1); rect(split, .25, .75, .5, .5, 0, dc, 1)
		elseif d == "bend" then rect(split, .5, .5, 1.6, .26, 35, dc, 1)
		elseif d == "chief" then rect(split, .5, .14, 1, .28, 0, dc, 1)
		elseif d == "bordure" then
			rect(split, .5, .04, 1, .08, 0, dc, 1); rect(split, .5, .96, 1, .08, 0, dc, 1)
			rect(split, .04, .5, .08, 1, 0, dc, 1); rect(split, .96, .5, .08, 1, 0, dc, 1)
		elseif d == "stripes" then rect(split, .5, .2, 1, .2, 0, dc, 1); rect(split, .5, .8, 1, .2, 0, dc, 1)
		elseif d == "saltire" then rect(split, .5, .5, 1.6, .16, 32, dc, 1); rect(split, .5, .5, 1.6, .16, -32, dc, 1)
		elseif d == "cross" then rect(split, .5, .5, 1, .18, 0, dc, 1); rect(split, .42, .5, .12, 1, 0, dc, 1)
		end
	end
	local fieldColor = if design.base == "original" then Color3.fromRGB(255, 245, 222) else color(design.base)
	-- [낱돛 배치] sails = {{캔버스 x, 캔버스 y, 폭, 높이}, ...}: 합쳐진 돛 메시의 각 돛 위에 같은 문양을 그린다.
	local hosts = { panel }
	if sails and #sails > 0 then
		hosts = {}
		for k, sail in sails do
			local host = Instance.new("Frame")
			host.Name = "SailPanel_" .. k
			host.BackgroundTransparency = 1
			host.AnchorPoint = Vector2.new(.5, .5)
			host.Position = UDim2.fromScale(sail[1], sail[2])
			host.Size = UDim2.fromScale(sail[3] * .7, sail[4] * .55)
			host.Parent = panel
			table.insert(hosts, host)
		end
	end
	for _, host in hosts do
	for i, layer in design.layers do
		if layer.target and layer.target ~= material then continue end
		local artId = if layer.pattern == "anchor" then ids["Menu/chart_anchor"] elseif layer.pattern == "compass" then ids["Menu/chart_compass"] else nil
		local item
		if artId then
			item = Instance.new("ImageLabel")
			item.Image = "rbxassetid://" .. tostring(artId)
			item.ImageColor3 = color(layer.color)
			item.ScaleType = Enum.ScaleType.Fit
		elseif layer.pattern == "sun" or layer.pattern == "moon" or layer.pattern == "star" or layer.pattern == "trident"
			or layer.pattern == "crown" or layer.pattern == "ring" or layer.pattern == "bezant" or layer.pattern == "compass_rose" then
			-- [문장 도형 v2] 글꼴 기호 대신 실제 문장 형태를 기하로 짓는다.
			item = Instance.new("Frame")
			local c, z, pat = color(layer.color), i + 1, layer.pattern
			if pat == "sun" then
				for k = 0, 11 do rect(item, .5, .5, .09, .98, k * 15, c, z) end
				rect(item, .5, .5, .56, .56, 0, c, z + 1, true)
			elseif pat == "moon" then
				rect(item, .5, .5, .86, .86, 0, c, z, true)
				rect(item, .66, .42, .74, .74, 0, fieldColor, z + 1, true)
			elseif pat == "star" then
				for k = 0, 4 do
					local a = math.rad(k * 72)
					rect(item, .5 + .2 * math.sin(a), .53 - .2 * math.cos(a), .22, .48, k * 72, c, z)
					rect(item, .5 + .34 * math.sin(a), .53 - .34 * math.cos(a), .1, .22, k * 72, c, z)
				end
				rect(item, .5, .53, .42, .42, 0, c, z, true)
			elseif pat == "trident" then
				rect(item, .5, .58, .08, .84, 0, c, z)
				rect(item, .5, .3, .6, .07, 0, c, z)
				for _, x in {.2, .5, .8} do rect(item, x, .17, .08, .28, 0, c, z) end
			elseif pat == "crown" then
				rect(item, .5, .74, .8, .16, 0, c, z)
				rect(item, .5, .6, .8, .1, 0, c, z)
				for _, x in {.18, .5, .82} do rect(item, x, .46, .2, .2, 45, c, z); rect(item, x, .26, .12, .12, 0, c, z, true) end
			elseif pat == "ring" then
				local ring = rect(item, .5, .5, .82, .82, 0, c, z, true)
				ring.BackgroundTransparency = 1
				local edge = Instance.new("UIStroke")
				edge.Color, edge.Thickness, edge.ApplyStrokeMode = c, 6, Enum.ApplyStrokeMode.Border
				edge.Parent = ring
			elseif pat == "bezant" then
				rect(item, .5, .5, .8, .8, 0, c, z, true)
				rect(item, .5, .5, .58, .58, 0, c:Lerp(Color3.new(0, 0, 0), .25), z + 1, true)
				rect(item, .5, .5, .44, .44, 0, c, z + 2, true)
			else -- compass_rose: 8방위 침 + 중앙 원
				for k = 0, 7 do
					local long = k % 2 == 0
					rect(item, .5, .5, if long then .12 else .08, if long then 1 else .66, k * 45, c, z)
				end
				rect(item, .5, .5, .26, .26, 0, fieldColor, z + 1, true)
				rect(item, .5, .5, .14, .14, 0, c, z + 2, true)
			end
		elseif layer.pattern == "cross" or layer.pattern == "diamond" or layer.pattern == "chevron" or layer.pattern == "stripe" then
			-- 문장 도형을 기존 UI 기하로 구성한다. 외부 이미지·글꼴 의존 없음.
			item = Instance.new("Frame")
			local bars = if layer.pattern == "cross" then {{.5,.5,.24,.9,0},{.5,.5,.9,.24,0}}
				elseif layer.pattern == "diamond" then {{.5,.5,.58,.58,45}}
				elseif layer.pattern == "chevron" then {{.33,.48,.56,.17,-45},{.67,.48,.56,.17,45}}
				else {{.5,.5,.9,.26,-45}}
			for _, rect in bars do
				local shape = Instance.new("Frame")
				shape.BorderSizePixel = 0
				shape.BackgroundColor3 = color(layer.color)
				shape.AnchorPoint = Vector2.new(.5,.5)
				shape.Position = UDim2.fromScale(rect[1],rect[2])
				shape.Size = UDim2.fromScale(rect[3],rect[4])
				shape.Rotation = rect[5]
				shape.ZIndex = i + 1
				shape.Parent = item
			end
		end
		if item then
			item.Name = "SailLayer_" .. i
			item.BackgroundTransparency = 1
			item.AnchorPoint = Vector2.new(.5, .5)
			item.Position = UDim2.fromScale(layer.x / 100, layer.y / 100)
			item.Size = UDim2.fromScale(layer.size / 100, layer.size / 100)
			item.Rotation = layer.rotation
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = 1
			aspect.AspectType = Enum.AspectType.FitWithinMaxSize
			aspect.Parent = item
			item.ZIndex = i + 1
			item.Parent = host
		end
	end
	end
	return panel
end

-- 승인 선박의 실제 돛 메시 복제본만 처리한다. UV/텍스처 원본은 변경하지 않는다.
-- 평면 투영 가능한 얇은 돛에만 문장을 표시한다. 굴곡이 큰 합쳐진 돛은 원본 유지.
function Flags.applySailDesign(model, shipId, raw, defs, ids)
	-- [돛대 깃발] 36척 모두: 기존 깃발 천(<배>_flags_<색>, 평면 페넌트)을 숨기고 같은 자리에 문장 깃발을 단다.
	-- 돛 면 투영은 얇은 평면 돛 19척에만.
	local design = defs.sanitizeSailDesign(raw)
	local key = shipId .. "|" .. defs.sailDesignKey(design)
	if model:GetAttribute("SailDesignKey") == key then return end
	local flagCount = 0
	do
		local flagPrefix = shipId:lower() .. "_flags_"
		for _, piece in model:GetDescendants() do
			if piece:IsA("BasePart") and piece.Name == "MareSailEnsign" then piece:Destroy()
			elseif piece:IsA("BasePart") and piece:GetAttribute("MareEnsignHidden") ~= nil then
				piece.Transparency = piece:GetAttribute("MareEnsignHidden")
				piece:SetAttribute("MareEnsignHidden", nil)
			end
		end
		for _, piece in (if design then model:GetDescendants() else {}) do
			if not piece:IsA("MeshPart") or flagCount >= 3 then continue end
			local name = piece.Name:lower()
			if name:sub(1, #flagPrefix) ~= flagPrefix and piece.Parent then name = piece.Parent.Name:lower() end
			if name:sub(1, #flagPrefix) ~= flagPrefix then continue end
			local material = name:sub(#flagPrefix + 1)
			if material == "wood" or material == "gold" or material == "hull2" or material == "lightgold" then continue end
			local s = piece.Size
			local thinZ = s.Z <= s.X
			local long = if thinZ then s.X else s.Z
			if long < 0.5 or math.min(s.X, s.Z) > long * 0.2 then continue end
			-- 페넌트 길이를 폭으로, 3:2 깃발. 깃대 쪽 윗변을 페넌트 윗변에 맞춘다.
			local w = long * 1.05
			local h = w * 0.64
			local flag = Instance.new("Part")
			flag.Name = "MareSailEnsign"
			flag.Size = if thinZ then Vector3.new(w, h, 0.04) else Vector3.new(0.04, h, w)
			flag.CFrame = piece.CFrame * CFrame.new(0, s.Y * 0.5 - h * 0.5, 0)
			flag.Color = Color3.fromRGB(240, 232, 214)
			flag.Material = Enum.Material.Fabric
			flag.Anchored = piece.Anchored
			flag.CanCollide, flag.CanQuery, flag.CanTouch, flag.Massless = false, false, false, true
			flag.CastShadow = false
			if not piece.Anchored then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = piece, flag, flag
			end
			for _, face in (if thinZ then {Enum.NormalId.Front, Enum.NormalId.Back} else {Enum.NormalId.Left, Enum.NormalId.Right}) do
				local gui = Instance.new("SurfaceGui")
				gui.Name = "MareSailDesign"
				gui.Face = face
				gui.Adornee = flag
				gui.LightInfluence = 1
				gui.CanvasSize = Vector2.new(300, 192)
				gui.Parent = flag
				Flags.drawSailDesign(gui, design, defs, ids, true, nil)
			end
			flag.Parent = piece.Parent
			piece:SetAttribute("MareEnsignHidden", piece.Transparency)
			piece.Transparency = 1
			flagCount += 1
		end
	end
	model:SetAttribute("SailEnsignCount", flagCount)
	if not defs.SailShips[shipId] then design = nil end
	local prefix = shipId:lower() .. "_"
	local count = 0
	for _, piece in model:GetDescendants() do
		if not piece:IsA("MeshPart") then continue end
		local name = piece.Name:lower()
		if name:sub(1,#prefix) ~= prefix and piece.Parent then name = piece.Parent.Name:lower() end
		if name:sub(1,#prefix) ~= prefix then continue end
		local role, material = name:sub(#prefix+1):match("^([%w]+)_([%w]+)$")
		if role ~= "sails" or not table.find({"sail","sail2","sailbright","ivory","cream","white","mint","turquoise"}, material) then continue end
		for _, child in piece:GetChildren() do
			if child:IsA("SurfaceGui") and child.Name == "MareSailDesign" then child:Destroy() end
		end
		local original = piece:GetAttribute("SailOriginalColor")
		if original then piece.Color = original end
		local surface = piece:FindFirstChildOfClass("SurfaceAppearance")
		-- 지도 없는 돛의 바탕색만 가공한다. 기존 PBR 및 TextureID 보존.
		if design and design.base ~= "original" and not surface and piece.TextureID == "" and piece.MaterialVariant == "" then
			if not original then piece:SetAttribute("SailOriginalColor", piece.Color) end
			local c = defs.SailColors[design.base]
			piece.Color = Color3.fromRGB(c[1],c[2],c[3])
		end
		if not design or #design.layers == 0 or count >= 8 then continue end
		local hasLayer = false
		for _, layer in design.layers do
			if not layer.target or layer.target == material then hasLayer = true; break end
		end
		if not hasLayer then continue end
		local s = piece.Size
		local thinX = s.X <= s.Z
		local thin = if thinX then s.X else s.Z
		local wide = if thinX then s.Z else s.X
		if thin > math.min(wide, s.Y) * .35 then continue end
		local faces = if thinX then {Enum.NormalId.Left,Enum.NormalId.Right} else {Enum.NormalId.Front,Enum.NormalId.Back}
		-- 낱돛 위치(SailPanels, 메시 경계 비율)를 면별 캔버스 좌표로: 뒤/왼쪽 면은 좌우가 뒤집힌다(Studio 실측).
		local okPanels, panelData = pcall(function() return require(script.Parent:WaitForChild("SailPanels", 2) :: any) end)
		local rows = okPanels and type(panelData) == "table" and panelData[shipId] and panelData[shipId][material]
		for _, face in faces do
			local sails
			if rows then
				sails = {}
				local mirrored = face == Enum.NormalId.Back or face == Enum.NormalId.Left  -- Studio 50873377866: 다우 낱돛 문양이 서로 바뀌어 보임 → 반전 면 교정
				for _, r in rows do
					table.insert(sails, { if mirrored then 1 - r[1] else r[1], 1 - r[2], r[3], r[4] })
				end
			end
			local gui = Instance.new("SurfaceGui")
			gui.Name = "MareSailDesign"
			gui.Face = face
			gui.Adornee = piece
			gui.AlwaysOnTop = false
			gui.LightInfluence = 1
			gui.CanvasSize = Vector2.new(math.clamp(math.floor(256 * wide / math.max(s.Y, .01)), 64, 512), 256)
			gui.Parent = piece
			Flags.drawSailDesign(gui, design, defs, ids, false, material, true, sails)
		end
		count += 1
	end
	model:SetAttribute("SailDesignKey", key)
	model:SetAttribute("SailDesignMeshCount", count)
end

Flags.Ids = FLAGS

return Flags
