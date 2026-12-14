--!nonstrict
-- Display-only sealed story reward. The existing journal owns all opening and candidate selection.
local ChestRewardVisual = {}
local looks = {
	{ body = "#955E36", seconds = 0.32, motion = "settle", art = "common" },
	{ body = "#537D4C", seconds = 0.46, motion = "wobble", art = "uncommon" },
	{ body = "#2F6296", seconds = 0.58, motion = "sheen", art = "rare" },
	{ body = "#744692", seconds = 0.82, motion = "lift_turn", art = "epic" },
	{ body = "#C18C34", seconds = 1.40, motion = "slow_rise", art = "legend" },
}

function ChestRewardVisual.sealedTier(view, source)
	if type(source) ~= "string" then return nil end
	local records = view and view.cardAcquisition and view.cardAcquisition.battleChests
	local record = records and records[source]
	-- Candidate rows already opened the box. A knowledge card or quest difficulty is not a chest.
	if type(record) ~= "table" or record.ids ~= nil then return nil end
	local tier = record.tier
	return if type(tier) == "number" and looks[tier] then tier else nil
end

function ChestRewardVisual.mount(parent, source, tier, env)
	local look = looks[tier]
	if not look or not env.names[tier] or parent:FindFirstChild("QuestSealedChest") then return end
	local Instance, Enum, UDim2, Vector2, Color3 = env.Instance, env.Enum, env.UDim2, env.Vector2, env.Color3
	local artId = env.assets["CardArt/ui_chest_" .. look.art]
	-- No green art/model is approved yet: use the closed neutral sprite, not a tinted hardware/whole mesh.
	local fallback = not artId
	artId = artId or env.assets["CardArt/ui_chest_common"]

	local slot = Instance.new("TextLabel")
	slot.Name = "QuestSealedChest"
	slot.Active = false
	slot.BackgroundTransparency = 1
	slot.BorderSizePixel = 0
	slot.LayoutOrder = 3
	slot.Size = UDim2.new(1, 0, 0, if artId then 153 else 35)
	slot.Font = Enum.Font.GothamBold
	slot.TextSize = 15
	slot.TextColor3 = Color3.fromRGB(79, 48, 26)
	slot.TextXAlignment = Enum.TextXAlignment.Center
	slot.TextYAlignment = Enum.TextYAlignment.Bottom
	slot.Text = env.names[tier] .. " 상자 획득 · 닫힘" .. (if fallback then " · 등급 외형 준비 중" else "")
	slot:SetAttribute("RewardSource", source)
	slot:SetAttribute("ChestTier", tier)
	slot:SetAttribute("ChestMotion", if env.reduced then "static" else look.motion)
	slot:SetAttribute("ChestTargetBodyColor", look.body)
	slot:SetAttribute("ChestArtState", if not artId then "UNAVAILABLE" elseif fallback then "NEUTRAL_FALLBACK" else "REGISTERED_CLOSED_SPRITE")
	slot.Parent = parent
	if not artId then return end

	local art = Instance.new("ImageLabel")
	art.Name = "ClosedChestArt"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	local center = 66
	local function position(y) return UDim2.new(0.5, 0, 0, y) end
	art.Position = position(center)
	art.Size = UDim2.fromOffset(128, 128)
	art.BackgroundTransparency = 1
	art.Active = false
	art.ScaleType = Enum.ScaleType.Fit
	-- Four registered atlases and future approved fifth use the identical first/closed 256 px cell.
	art.Image = "rbxassetid://" .. tostring(artId)
	art.ImageRectOffset, art.ImageRectSize = Vector2.new(0, 268), Vector2.new(256, 256)
	art.Parent = slot
	if env.reduced then return end

	local function tween(node, seconds, style, values)
		if node.Parent then env.tween:Create(node, env.TweenInfo.new(seconds, style, Enum.EasingDirection.Out), values):Play() end
	end
	local quad, sine = Enum.EasingStyle.Quad, Enum.EasingStyle.Sine
	local duration = look.seconds
	if look.motion == "settle" then
		art.Position = position(center - 8)
		tween(art, duration, quad, { Position = position(center) })
	elseif look.motion == "wobble" then
		art.Rotation = -5
		tween(art, duration * 0.45, sine, { Rotation = 3 })
		env.delay(duration * 0.45, function() tween(art, duration * 0.55, sine, { Rotation = 0 }) end)
	elseif look.motion == "sheen" then
		local shade = Instance.new("UIGradient")
		shade.Name = "ClosedChestSheen"
		local dark, light = Color3.fromRGB(226, 231, 238), Color3.fromRGB(255, 255, 255)
		local Point = env.ColorSequenceKeypoint.new
		shade.Color = env.ColorSequence.new({
			Point(0, dark), Point(0.481, dark), Point(0.5, light), Point(0.519, dark), Point(1, dark),
		})
		shade.Rotation = 25
		shade.Offset = Vector2.new(-1, 0)
		shade.Parent = art
		tween(shade, duration, sine, { Offset = Vector2.new(1, 0) })
		env.delay(duration, function() if shade.Parent then shade:Destroy() end end)
	elseif look.motion == "lift_turn" then
		art.Rotation = -7
		tween(art, duration * 0.48, quad, { Position = position(center - 9), Rotation = 5 })
		env.delay(duration * 0.48, function()
			tween(art, duration * 0.52, sine, { Position = position(center), Rotation = 0 })
		end)
	elseif look.motion == "slow_rise" then
		art.Position = position(center + 10)
		tween(art, duration * 0.65, sine, { Position = position(center - 9) })
		env.delay(duration * 0.65, function() tween(art, duration * 0.35, sine, { Position = position(center) }) end)
	end
end

return ChestRewardVisual
