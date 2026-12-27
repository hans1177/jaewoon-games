--!nonstrict
-- BattleButtonFx.luau · 전투 버튼 누름·준비 효과 (2026-11-28 오너 지시: "전투 시 버튼 파티클 시각화 효과 좀 더 크고 확실하게")
-- 해상·지상 공용 버튼 표시. 움직임 줄이기 설정에서는 크기를 고정한다.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Fx = {}

-- The original skill artwork may have its own edge. This removes only
-- the separate visual outline on the button, not the art or meters.
local function disableOuterRings(button)
	if button:GetAttribute("CombatNoOuterRing") ~= true then return false end
	for _, child in button:GetChildren() do
		if child:IsA("UIStroke") then child.Enabled = false end
	end
	local bezel = button:FindFirstChild("UltimateForgedBezel")
	local outerEdge = bezel and bezel:FindFirstChild("OuterBrightEdge")
	if outerEdge then outerEdge.Enabled = false end
	return true
end

-- 대비가 필요한 순간에만 아이콘 내부에서 짧은 반응을 표시한다.
function Fx.press(button, accent)
	if not (button and button.Parent) then return end
	local icon = button:FindFirstChild("FieldButtonIcon") or button:FindFirstChild("NavalButtonArtwork") or button:FindFirstChild("FieldIconMedallion")
		or button:FindFirstChild("FieldUltimateArtwork") or button:FindFirstChild("FieldUltimateSigil")
	if not icon or not icon.Visible then return end
	local old = icon:FindFirstChild("BattleButtonPressRing")
	if old then old:Destroy() end
	local ring = Instance.new("Frame")
	ring.Name = "BattleButtonPressRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.78, 0.78)
	ring.BackgroundTransparency = 1
	ring.Active = false
	ring.ZIndex = icon.ZIndex + 2
	Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke", ring)
	stroke.Color = accent or Color3.fromRGB(255, 214, 110)
	stroke.Thickness = 2
	ring.Parent = icon
	if not GuiService.ReducedMotionEnabled then
		TweenService:Create(ring, TweenInfo.new(0.2), { Size = UDim2.fromScale(0.9, 0.9) }):Play()
	end
	local fade = TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 1 })
	fade.Completed:Once(function() ring:Destroy() end)
	fade:Play()
end

function Fx.ready(button, accent)
	if not (button and button.Parent) then return end
	local icon = button:FindFirstChild("FieldButtonIcon") or button:FindFirstChild("NavalButtonArtwork") or button:FindFirstChild("FieldIconMedallion")
		or button:FindFirstChild("FieldUltimateArtwork") or button:FindFirstChild("FieldUltimateSigil")
	if not icon or not icon.Visible or GuiService.ReducedMotionEnabled then
		Fx.press(button, accent)
		return
	end
	local scale = icon:FindFirstChild("BattleFxScale") or Instance.new("UIScale")
	scale.Name = "BattleFxScale"
	scale.Parent = icon
	scale.Scale = 1.08
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
end

-- 버튼에 한 번 붙이면 누를 때마다 효과
function Fx.attach(button, accent)
	if not button or button:GetAttribute("BattleFxAttached") then return end
	disableOuterRings(button)
	button:SetAttribute("BattleFxAttached", true)
	button.InputBegan:Connect(function(input)
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1)
			and button.Active ~= false and button.Interactable ~= false then
			Fx.press(button, accent)
		end
	end)
end

-- Shared state marker. Status is explicit even when the player cannot distinguish the colors.
function Fx.state(button, state, caption, ratio, top)
	if not button then return end
	if button:GetAttribute("CombatButtonState") ~= state then button:SetAttribute("CombatButtonState", state) end
	local badge = button:FindFirstChild("CombatStateBadge")
	if not badge then
		badge = Instance.new("TextLabel")
		badge.Name = "CombatStateBadge"
		badge.AnchorPoint = Vector2.new(0.5, if top then 0 else 1)
		badge.Position = if top then UDim2.new(0.5, 0, 0, if type(top) == "number" then top else 4) else UDim2.new(0.5, 0, 1, -3)
		badge.Size = UDim2.new(0.92, 0, 0, 15)
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.GothamBold
		badge.TextSize = 10
		badge.TextTruncate = Enum.TextTruncate.AtEnd
		badge.ZIndex = button.ZIndex + 12
		badge.Parent = button
		Instance.new("UICorner", badge).CornerRadius = UDim.new(0, 5)
		local bar = Instance.new("Frame")
		bar.Name = "Fill"
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.fromScale(0, 1)
		bar.BorderSizePixel = 0
		bar.ZIndex = badge.ZIndex + 1
		bar.Parent = badge
	end
	local noOuter = disableOuterRings(button)
	local iconOnly = button:GetAttribute("CombatIconOnly") == true
	badge.Visible = not iconOnly
	local fieldAction = button.Name == "FieldAttack" or button.Name == "FieldDodge" or button.Name == "FieldWeapon"
	local fieldMedal = iconOnly or fieldAction
	local ready = state == "ready"
	local charge = state == "charging"
	local active = state == "active"
	local tint = if ready then Color3.fromRGB(137, 255, 186) elseif charge then Color3.fromRGB(255, 218, 126)
		elseif active then Color3.fromRGB(156, 232, 255) else Color3.fromRGB(228, 219, 222)
	local bg = if ready then Color3.fromRGB(15, 60, 44) elseif charge then Color3.fromRGB(75, 47, 17)
		elseif active then Color3.fromRGB(16, 60, 77) else Color3.fromRGB(51, 36, 41)
	local rimColor = tint
	local outlineAlpha = if ready or charge or active then 0.06 else 0.52
	local target = button
	if fieldMedal then
		-- 이 세 메달에는 이미 금박 원화가 있다. 네온 통용 링 대신 얇은 안쪽 금속선과 작은 준비 핀을 쓴다.
		tint = if ready then Color3.fromRGB(255, 243, 210) elseif charge then Color3.fromRGB(251, 208, 136)
			elseif active then Color3.fromRGB(206, 235, 247) else Color3.fromRGB(214, 204, 205)
		bg = if ready then Color3.fromRGB(50, 37, 33) elseif charge then Color3.fromRGB(67, 44, 35)
			elseif active then Color3.fromRGB(37, 51, 55) else Color3.fromRGB(47, 39, 43)
		rimColor = if ready then Color3.fromRGB(240, 206, 143) elseif charge then Color3.fromRGB(191, 130, 75)
			elseif active then Color3.fromRGB(185, 213, 222) else Color3.fromRGB(124, 106, 109)
		outlineAlpha = if ready then 0.20 elseif charge or active then 0.32 else 0.57
		local inset = button:FindFirstChild("FieldForgedRim")
		if not inset then
			local outer = button:FindFirstChildOfClass("UIStroke")
			if outer then
				outer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				if fieldAction then outer.Enabled = false else outer.Color, outer.Thickness = Color3.fromRGB(87, 55, 41), 1 end
			end
			inset = Instance.new("Frame")
			inset.Name, inset.AnchorPoint = "FieldForgedRim", Vector2.new(0.5, 0.5)
			inset.Position, inset.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.945, 0.945)
			inset.BackgroundTransparency, inset.BorderSizePixel, inset.Active, inset.ZIndex = 1, 0, false, button.ZIndex + 9
			Instance.new("UICorner", inset).CornerRadius = UDim.new(1, 0)
			local pin = Instance.new("Frame")
			pin.Name, pin.AnchorPoint = "ReadyPin", Vector2.new(0.5, 0.5)
			pin.Position, pin.Size = UDim2.fromScale(0.881, 0.244), UDim2.fromScale(0.065, 0.065)
			pin.Rotation, pin.BorderSizePixel, pin.Active, pin.ZIndex = 45, 0, false, inset.ZIndex + 1
			pin.Parent = inset
			inset.Parent = button
		end
		local pin = inset.ReadyPin
		local pinVisible = ready or active
		if pin.Visible ~= pinVisible then pin.Visible = pinVisible end
		if pin.BackgroundColor3 ~= tint then pin.BackgroundColor3 = tint end
		target = inset
	end
	if not fieldAction and not noOuter then
		local outline = target:FindFirstChild("CombatStateOutline")
		if not outline then
			outline = Instance.new("UIStroke")
			outline.Name = "CombatStateOutline"
			outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			outline.Thickness = if fieldMedal then 1.25 else 2.5
			outline.Parent = target
		end
		if outline.Color ~= rimColor then outline.Color = rimColor end
		if outline.Transparency ~= outlineAlpha then outline.Transparency = outlineAlpha end
	end
	if badge.TextColor3 ~= tint then badge.TextColor3 = tint end
	if badge.BackgroundColor3 ~= bg then badge.BackgroundColor3 = bg end
	local visibleCaption = if iconOnly then "" else caption
	if badge.Text ~= visibleCaption then badge.Text = visibleCaption end
	local fill = badge:FindFirstChild("Fill")
	local size = UDim2.new(math.clamp(ratio or 0, 0, 1), 0, 0, 2)
	if fill.Size ~= size then fill.Size = size end
	if fill.BackgroundColor3 ~= tint then fill.BackgroundColor3 = tint end
	local fillVisible = ratio ~= nil and not ready
	if fill.Visible ~= fillVisible then fill.Visible = fillVisible end
end

-- Four reusable sparks, fired only on an accepted action; no world particles or extra hit logic.
function Fx.burst(button, tint)
	if not button or not button.Parent then return end
	local sparks = button:FindFirstChild("CombatActionSparks")
	if not sparks then
		sparks = Instance.new("Frame")
		sparks.Name = "CombatActionSparks"
		sparks.BackgroundTransparency = 1
		sparks.Size = UDim2.fromScale(1, 1)
		sparks.ZIndex = button.ZIndex + 14
		sparks.Parent = button
		for i = 1, 4 do
			local dot = Instance.new("Frame")
			dot.Name = tostring(i)
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Size, dot.Rotation, dot.BorderSizePixel = UDim2.fromOffset(4, 4), 45, 0
			dot.ZIndex = sparks.ZIndex + 1
			dot.Parent = sparks
		end
	end
	local reduced = GuiService.ReducedMotionEnabled
	for _, dot in sparks:GetChildren() do
		local a = math.rad(25 + tonumber(dot.Name) * 90)
		local x, y = math.cos(a), math.sin(a)
		dot.Position = UDim2.fromScale(0.5 + x * 0.24, 0.5 + y * 0.24)
		dot.BackgroundColor3 = tint or Color3.fromRGB(255, 224, 142)
		dot.BackgroundTransparency = 0.05
		local goal = { BackgroundTransparency = 1 }
		if not reduced then goal.Position = UDim2.fromScale(0.5 + x * 0.49, 0.5 + y * 0.49) end
		TweenService:Create(dot, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	end
end


-- 전용 필살기: 일반 버튼 배지를 재사용하지 않고 금속 이중 테두리, 검의 인장,
-- 충전 진행 링을 한 번만 만든다. 입력 크기·활성 조건은 호출부가 그대로 관리한다.
local ultimatePalettes = {
	charging = { rim = Color3.fromRGB(154, 105, 64), inset = Color3.fromRGB(87, 56, 45), crest = Color3.fromRGB(222, 176, 117), light = Color3.fromRGB(242, 215, 177), ring = Color3.fromRGB(244, 183, 101), face = Color3.fromRGB(48, 39, 42), ink = Color3.fromRGB(255, 226, 184), label = "필살 충전" },
	ready = { rim = Color3.fromRGB(255, 216, 129), inset = Color3.fromRGB(221, 143, 67), crest = Color3.fromRGB(255, 215, 117), light = Color3.fromRGB(255, 249, 219), ring = Color3.fromRGB(255, 233, 167), face = Color3.fromRGB(83, 37, 30), ink = Color3.fromRGB(255, 244, 197), label = "필살 가능" },
	cooldown = { rim = Color3.fromRGB(112, 101, 112), inset = Color3.fromRGB(68, 65, 79), crest = Color3.fromRGB(156, 153, 176), light = Color3.fromRGB(218, 212, 225), ring = Color3.fromRGB(195, 190, 218), face = Color3.fromRGB(37, 36, 49), ink = Color3.fromRGB(231, 224, 236), label = "재사용 대기" },
	locked = { rim = Color3.fromRGB(112, 96, 97), inset = Color3.fromRGB(61, 54, 60), crest = Color3.fromRGB(135, 122, 126), light = Color3.fromRGB(172, 157, 159), ring = Color3.fromRGB(121, 108, 112), face = Color3.fromRGB(38, 35, 39), ink = Color3.fromRGB(212, 201, 202), label = "사용 불가" },
}

local ultimateSegments = 12

local function crestPart(parent, name, x, y, w, h, rotation, tint, z)
	local piece = Instance.new("Frame")
	piece.Name, piece.AnchorPoint = name, Vector2.new(0.5, 0.5)
	piece.Position, piece.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	piece.Rotation, piece.BackgroundColor3 = rotation, tint
	piece.BorderSizePixel, piece.Active, piece.ZIndex = 0, false, z
	piece.Parent = parent
	return piece
end

local function crestRim(frame, name, tint, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Name = name
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color, stroke.Thickness = tint, thickness
	stroke.Parent = frame
	return stroke
end

function Fx.ultimate(button, dial, imageId)
	local z = button.ZIndex
	local palette = ultimatePalettes.charging
	button.BackgroundColor3 = Color3.fromRGB(29, 21, 25)
	button.ClipsDescendants = false
	local outer = button:FindFirstChildOfClass("UIStroke")
	if outer then
		outer.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		if button.Name == "FieldUltimate" then outer.Enabled = false else outer.Color, outer.Thickness = Color3.fromRGB(43, 27, 29), 1.5 end
	end
	local previous = button:FindFirstChildOfClass("UIGradient")
	if previous then previous:Destroy() end
	local trim = crestPart(button, "UltimateForgedBezel", 0.5, 0.5, 0.95, 0.95, 0, palette.rim, z + 2)
	Instance.new("UICorner", trim).CornerRadius = UDim.new(1, 0)
	crestRim(trim, "OuterBrightEdge", palette.rim, 1.15)
	local metal = Instance.new("UIGradient")
	metal.Rotation = 38
	metal.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 221)),
		ColorSequenceKeypoint.new(0.32, Color3.fromRGB(235, 203, 166)),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(115, 76, 62)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(242, 218, 186)),
	})
	metal.Parent = trim
	local face = crestPart(trim, "UltimateRecess", 0.5, 0.5, 0.87, 0.87, 0, palette.face, z + 3)
	Instance.new("UICorner", face).CornerRadius = UDim.new(1, 0)
	crestRim(face, "InsetRim", palette.inset, 1)
	local enamel = Instance.new("UIGradient")
	enamel.Rotation = 90
	enamel.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(118, 110, 123))
	enamel.Parent = face

	local ring = crestPart(button, "UltimateChargeArc", 0.5, 0.5, 1, 1, 0, palette.ring, z + 4)
	ring.BackgroundTransparency = 1
	ring.ZIndex = z + 8
	for index = 1, ultimateSegments do
		local angle = math.rad(150 + (index - 1) * 240 / (ultimateSegments - 1))
		crestPart(ring, tostring(index), 0.5 + math.cos(angle) * 0.364, 0.461 + math.sin(angle) * 0.350,
			0.046, 0.100, math.deg(angle) + 90, palette.ring, z + 9)
	end

	-- 스케일되는 검 실루엣. 문자·이모지 대신 날, 칼등, 가드와 자루를 그린다.
	dial.AnchorPoint = Vector2.new(0.5, 0.5)
	dial.Position, dial.Size = UDim2.fromScale(0.5, 0.436), UDim2.fromScale(0.56, 0.56)
	dial.Rotation, dial.BorderSizePixel, dial.BackgroundTransparency = 31, 0, 1
	dial.Active, dial.ZIndex, dial.Parent = false, z + 4, button
	local shade = Color3.fromRGB(30, 21, 31)
	crestPart(dial, "ShadowBlade", 0.51, 0.37, 0.28, 0.56, 0, shade, z + 4)
	crestPart(dial, "Blade", 0.5, 0.36, 0.20, 0.53, 0, palette.crest, z + 5)
	crestPart(dial, "Point", 0.5, 0.115, 0.142, 0.142, 45, palette.crest, z + 5)
	crestPart(dial, "BladeLight", 0.465, 0.344, 0.057, 0.46, 0, palette.light, z + 6)
	crestPart(dial, "GuardShadow", 0.5, 0.64, 0.65, 0.17, 0, shade, z + 4)
	crestPart(dial, "Guard", 0.5, 0.617, 0.60, 0.113, 0, palette.crest, z + 6)
	crestPart(dial, "Hilt", 0.5, 0.755, 0.124, 0.20, 0, palette.crest, z + 5)
	crestPart(dial, "Pommel", 0.5, 0.88, 0.13, 0.13, 45, palette.crest, z + 6)
	crestPart(button, "UltimateGemLeft", 0.277, 0.469, 0.07, 0.07, 45, palette.crest, z + 5)
	crestPart(button, "UltimateGemRight", 0.723, 0.469, 0.07, 0.07, 45, palette.crest, z + 5)

	-- 공식 등록 전 또는 로딩 실패 시에도 배경 안에 그린 인장을 표시한다.
	-- 투명 윤곽을 가진 자체 원화가 올라오면 그 아래 인장을 덮는다.
	if imageId then
		-- Keep the art, charge ticks and state plate; drop the duplicate outer stroke.
		if button.Name == "FieldUltimate" then trim.OuterBrightEdge.Enabled = false end
		local art = Instance.new("ImageLabel")
		art.Name, art.AnchorPoint = "FieldUltimateArtwork", Vector2.new(0.5, 0.5)
		art.Position, art.Size = UDim2.fromScale(0.5, 0.488), UDim2.fromScale(0.91, 0.91)
		art.Image = "rbxassetid://" .. tostring(imageId)
		art.ScaleType, art.BackgroundTransparency = Enum.ScaleType.Fit, 1
		art.Active, art.ZIndex, art.Parent = false, z + 7, button
	end

	local label = Instance.new("TextLabel")
	label.Name, label.AnchorPoint = "UltimateStatePlate", Vector2.new(0.5, 0.5)
	label.Position, label.Size = UDim2.fromScale(0.5, 0.788), UDim2.fromScale(0.80, 0.225)
	label.BackgroundColor3, label.BorderSizePixel = Color3.fromRGB(30, 23, 31), 0
	label.Font, label.TextColor3, label.TextScaled = Enum.Font.GothamBold, palette.ink, true
	label.Text, label.Active, label.ZIndex = palette.label, false, z + 10
	Instance.new("UICorner", label).CornerRadius = UDim.new(0.38, 0)
	local limits = Instance.new("UITextSizeConstraint")
	limits.MinTextSize, limits.MaxTextSize, limits.Parent = 7, 12, label
	crestRim(label, "NameplateEdge", palette.inset, 0.7)
	label.Parent = button
	disableOuterRings(button)
end

function Fx.ultimateState(button, state, ratio)
	local trim, dial = button:FindFirstChild("UltimateForgedBezel"), button:FindFirstChild("FieldUltimateSigil")
	if not trim or not dial then return end
	local oldState = button:GetAttribute("CombatButtonState")
	local segments = if state == "ready" then ultimateSegments else math.floor(math.clamp(ratio or 0, 0, 1) * ultimateSegments)
	if oldState == state and button:GetAttribute("UltimateArcStep") == segments then return end
	local palette = ultimatePalettes[state] or ultimatePalettes.locked
	local rimFill = trim.UltimateRecess
	if oldState ~= state then
		button:SetAttribute("CombatButtonState", state)
		trim.BackgroundColor3 = palette.rim
		trim.OuterBrightEdge.Color = palette.rim
		rimFill.InsetRim.Color, rimFill.BackgroundColor3 = palette.inset, palette.face
		for _, name in { "Blade", "Point", "Guard", "Hilt", "Pommel" } do
			dial[name].BackgroundColor3 = palette.crest
		end
		dial.BladeLight.BackgroundColor3 = palette.light
		button.UltimateGemLeft.BackgroundColor3 = palette.crest
		button.UltimateGemRight.BackgroundColor3 = palette.crest
		local art = button:FindFirstChild("FieldUltimateArtwork")
		if art then
			art.ImageColor3 = if state == "ready" then Color3.fromRGB(255, 255, 255)
				elseif state == "charging" then Color3.fromRGB(213, 178, 149)
				elseif state == "cooldown" then Color3.fromRGB(156, 155, 174) else Color3.fromRGB(120, 112, 117)
		end
		local label = button.UltimateStatePlate
		local iconOnly = button:GetAttribute("CombatIconOnly") == true
		label.Visible = not iconOnly
		label.Text, label.TextColor3, label.NameplateEdge.Color = if iconOnly then "" else palette.label, palette.ink, palette.inset
		if state == "ready" and oldState and not GuiService.ReducedMotionEnabled then
			Fx.ready(button, palette.ring)
		end
	end
	button:SetAttribute("UltimateArcStep", segments)
	for _, tick in button.UltimateChargeArc:GetChildren() do
		local full = tonumber(tick.Name) <= segments
		tick.BackgroundColor3 = if full then palette.ring else palette.inset
		tick.BackgroundTransparency = if full then 0 else 0.48
	end
end

return Fx
