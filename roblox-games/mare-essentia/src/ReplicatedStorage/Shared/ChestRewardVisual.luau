--!nonstrict
-- Display-only sealed story reward. The existing journal owns all opening and candidate selection.
local ChestRewardVisual = {}
local looks = {
	{ seconds = 0.32, motion = "settle", art = "common", edge = {161, 115, 70}, edgeSize = 132, edgeAlpha = 0.68 },
	{ seconds = 0.46, motion = "wobble", art = "common", neutral = true, edge = {174, 178, 183}, edgeSize = 134, edgeAlpha = 0.58 },
	{ seconds = 0.58, motion = "sheen", art = "rare", edge = {89, 152, 220}, edgeSize = 136, edgeAlpha = 0.56 },
	{ seconds = 0.82, motion = "lift_turn", art = "epic", edge = {176, 116, 220}, edgeSize = 137, edgeAlpha = 0.52 },
	{ seconds = 1.40, motion = "slow_rise", art = "legend", edge = {242, 191, 70}, edgeSize = 138, edgeAlpha = 0.48 },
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
	-- The four existing 2.5D grades have no distinct Uncommon artwork. Keep its real label and motion.
	local fallback = look.neutral or not artId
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
	slot.Text = env.names[tier] .. " 상자 획득 · 닫힘"
	slot:SetAttribute("RewardSource", source)
	slot:SetAttribute("ChestTier", tier)
	slot:SetAttribute("ChestMotion", if env.reduced then "static" else look.motion)
	slot:SetAttribute("ChestArtState", if not artId then "UNAVAILABLE" elseif fallback then "NEUTRAL_FALLBACK" else "REGISTERED_CLOSED_SPRITE")
	slot.Parent = parent
	if not artId then return end

	local pose = Instance.new("Frame")
	pose.Name = "ClosedChestPose"
	pose.AnchorPoint = Vector2.new(0.5, 0.5)
	local center = 66
	local function position(y) return UDim2.new(0.5, 0, 0, y) end
	pose.Position, pose.Size = position(center), UDim2.fromOffset(128, 128)
	pose.BackgroundTransparency, pose.Active = 1, false
	pose.ZIndex = slot.ZIndex
	pose.Parent = slot

	-- Tint only a slightly wider copy of the same transparent silhouette.
	-- The unmodified chest art above masks its interior: no frame behind it.
	local function sprite(name, size, z)
		local image = Instance.new("ImageLabel")
		image.Name, image.AnchorPoint = name, Vector2.new(0.5, 0.5)
		image.Position, image.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(size, size)
		image.BackgroundTransparency, image.Active = 1, false
		image.ScaleType, image.ZIndex = Enum.ScaleType.Fit, z
		image.Image = "rbxassetid://" .. tostring(artId)
		-- Both layers sample the original closed 256 px cell.
		image.ImageRectOffset, image.ImageRectSize = Vector2.new(0, 268), Vector2.new(256, 256)
		return image
	end
	local edgeColor = Color3.fromRGB(look.edge[1], look.edge[2], look.edge[3])
	local edge = sprite("ClosedChestTierEdge", look.edgeSize, pose.ZIndex)
	edge.ImageColor3, edge.ImageTransparency = edgeColor, look.edgeAlpha
	edge.Parent = pose
	local art = sprite("ClosedChestArt", 128, pose.ZIndex + 1)
	art.Parent = pose
	if env.reduced then return end

	local function tween(node, seconds, style, values)
		if node.Parent then env.tween:Create(node, env.TweenInfo.new(seconds, style, Enum.EasingDirection.Out), values):Play() end
	end
	local quad, sine = Enum.EasingStyle.Quad, Enum.EasingStyle.Sine
	local duration = look.seconds
	-- One soft fade, no flash or repeat. The final grade edge remains readable.
	edge.ImageTransparency = math.max(0.34, look.edgeAlpha - 0.14)
	tween(edge, duration, sine, { ImageTransparency = look.edgeAlpha })
	if look.motion == "settle" then
		pose.Position = position(center - 8)
		tween(pose, duration, quad, { Position = position(center) })
	elseif look.motion == "wobble" then
		pose.Rotation = -5
		tween(pose, duration * 0.45, sine, { Rotation = 3 })
		env.delay(duration * 0.45, function() tween(pose, duration * 0.55, sine, { Rotation = 0 }) end)
	elseif look.motion == "sheen" then
		local shade = Instance.new("UIGradient")
		shade.Name = "ClosedChestSheen"
		local dark, light = Color3.fromRGB(226, 231, 238), edgeColor:Lerp(Color3.fromRGB(255, 255, 255), 0.67)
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
		pose.Rotation = -7
		tween(pose, duration * 0.48, quad, { Position = position(center - 9), Rotation = 5 })
		env.delay(duration * 0.48, function()
			tween(pose, duration * 0.52, sine, { Position = position(center), Rotation = 0 })
		end)
	elseif look.motion == "slow_rise" then
		pose.Position = position(center + 10)
		tween(pose, duration * 0.65, sine, { Position = position(center - 9) })
		env.delay(duration * 0.65, function() tween(pose, duration * 0.35, sine, { Position = position(center) }) end)
	end
end

return ChestRewardVisual
