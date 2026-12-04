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

return Fx
