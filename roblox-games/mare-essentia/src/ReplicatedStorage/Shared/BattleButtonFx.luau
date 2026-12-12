--!nonstrict
-- BattleButtonFx.luau · 전투 버튼 누름·준비 효과 (2026-11-28 오너 지시: "전투 시 버튼 파티클 시각화 효과 좀 더 크고 확실하게")
-- 해상·지상 공용 버튼 표시. 움직임 줄이기 설정에서는 크기를 고정한다.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Fx = {}

-- 대비가 필요한 순간에만 아이콘 내부에서 짧은 반응을 표시한다.
function Fx.press(button, accent)
	if not (button and button.Parent) then return end
	local icon = button:FindFirstChild("FieldButtonIcon") or button:FindFirstChild("NavalButtonArtwork") or button:FindFirstChild("FieldIconMedallion")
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
	local ready = state == "ready"
	local charge = state == "charging"
	local active = state == "active"
	local tint = if ready then Color3.fromRGB(137, 255, 186) elseif charge then Color3.fromRGB(255, 218, 126)
		elseif active then Color3.fromRGB(156, 232, 255) else Color3.fromRGB(228, 219, 222)
	local bg = if ready then Color3.fromRGB(15, 60, 44) elseif charge then Color3.fromRGB(75, 47, 17)
		elseif active then Color3.fromRGB(16, 60, 77) else Color3.fromRGB(51, 36, 41)
	local outline = button:FindFirstChild("CombatStateOutline")
	if not outline then
		outline = Instance.new("UIStroke")
		outline.Name = "CombatStateOutline"
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Thickness = 2.5
		outline.Parent = button
	end
	if outline.Color ~= tint then outline.Color = tint end
	local outlineAlpha = if ready or charge or active then 0.06 else 0.52
	if outline.Transparency ~= outlineAlpha then outline.Transparency = outlineAlpha end
	if badge.TextColor3 ~= tint then badge.TextColor3 = tint end
	if badge.BackgroundColor3 ~= bg then badge.BackgroundColor3 = bg end
	if badge.Text ~= caption then badge.Text = caption end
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

return Fx
