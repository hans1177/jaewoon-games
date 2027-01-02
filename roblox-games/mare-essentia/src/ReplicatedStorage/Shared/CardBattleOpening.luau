-- Presentation only. The caller owns the real opening hand, swaps and first turn.
local Opening = {}

function Opening.show(opts)
	-- Roblox UI constructors are supplied by the real scene; this module can also be analyzed on its own.
	local platform = opts.platform
	local TweenService, TweenInfo = platform.TweenService, platform.TweenInfo
	local Instance, Enum, task = platform.Instance, platform.Enum, platform.task
	local UDim, UDim2, Vector2 = platform.UDim, platform.UDim2, platform.Vector2
	local Color3, ColorSequence = platform.Color3, platform.ColorSequence
	local gold = Color3.fromRGB(214, 170, 106)
	local cream = Color3.fromRGB(246, 224, 188)
	local dim = Color3.fromRGB(187, 194, 190)
	local mint = Color3.fromRGB(146, 225, 189)

	local function edge(parent, tint, radius, thickness, transparency)
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0, radius), parent
		local border = Instance.new("UIStroke")
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.Color, border.Thickness, border.Transparency, border.Parent = tint, thickness, transparency, parent
		return border
	end

	local function lettering(parent, name, value, size, color)
		local line = Instance.new("TextLabel")
		line.Name, line.Text, line.TextSize = name, value, size
		line.TextColor3, line.Font, line.ZIndex = color, Enum.Font.GothamMedium, 65
		line.BackgroundTransparency, line.TextTruncate, line.Parent = 1, Enum.TextTruncate.AtEnd, parent
		return line
	end

	local g, viewport = opts.parent, opts.viewport
	local landscape = viewport.X >= viewport.Y
	local compact = viewport.Y < 490
	local maxWidth = math.min(viewport.X - 14, math.round(viewport.X * (if landscape then 0.85 else 0.96)))
	local panelH = math.min(viewport.Y - 10, math.round(viewport.Y * (if compact then 0.93 else 0.84)))
	local headerH = if compact then 42 else 92
	local footerH = if compact then 51 else 90
	local gutter = if compact then 11 else 40
	local gridH = math.max(90, panelH - headerH - footerH - 9)
	local root = Instance.new("TextButton")
	root.Name, root.Text = "MareOpeningHand", ""
	root.BackgroundColor3, root.BackgroundTransparency = Color3.fromRGB(4, 10, 12), 0.29
	root.AutoButtonColor, root.Active, root.Selectable, root.ZIndex = false, true, false, 60
	root.Size, root.Parent = UDim2.fromScale(1, 1), g

	local panel = Instance.new("Frame")
	panel.Name, panel.AnchorPoint = "OpeningHandPanel", Vector2.new(0.5, 0.5)
	panel.Position, panel.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(maxWidth, panelH)
	panel.BackgroundColor3, panel.ZIndex, panel.Active = Color3.fromRGB(20, 33, 37), 61, true
	panel.Parent = root
	edge(panel, gold, 13, 1.3, 0.32)
	local tint = Instance.new("UIGradient")
	tint.Rotation = 90
	tint.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(207, 220, 227))
	tint.Parent = panel

	local title = lettering(panel, "OpeningTitle", opts.t("첫 손패 교체", "Opening hand"), if compact then 20 else 38, cream)
	title.Font, title.TextXAlignment = Enum.Font.GothamBold, Enum.TextXAlignment.Left
	title.Position, title.Size = UDim2.fromOffset(gutter, if compact then 3 else 19), UDim2.new(0.66, -gutter, 0, if compact then 22 else 43)
	local help = lettering(panel, "OpeningHint", opts.t("바꿀 카드를 선택하세요", "Choose a card to swap"), if compact then 12 else 18, dim)
	help.TextXAlignment = Enum.TextXAlignment.Left
	help.Position, help.Size = title.Position + UDim2.fromOffset(0, if compact then 21 else 42), UDim2.new(0.70, -gutter, 0, if compact then 15 else 24)
	local left = lettering(panel, "OpeningSwapsRemaining", "", if compact then 14 else 21, cream)
	left.TextXAlignment = Enum.TextXAlignment.Right
	left.Position, left.Size = UDim2.new(0.54, 0, 0, if compact then 4 else 23), UDim2.new(0.46, -gutter, 0, if compact then 27 else 47)

	local grid = Instance.new("ScrollingFrame")
	grid.Name, grid.BackgroundTransparency, grid.BorderSizePixel = "OpeningCardGrid", 1, 0
	grid.Position, grid.Size = UDim2.fromOffset(gutter, headerH + 5), UDim2.fromOffset(maxWidth - 2 * gutter, gridH)
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.ScrollBarThickness, grid.ScrollBarImageColor3 = if landscape then 0 else 3, gold
	grid.ZIndex, grid.Parent = 63, panel
	for _, y in { headerH, panelH - footerH } do
		local rule = Instance.new("Frame")
		rule.Size, rule.Position = UDim2.new(1, -2 * gutter, 0, 1), UDim2.fromOffset(gutter, y)
		rule.BackgroundColor3, rule.BackgroundTransparency, rule.BorderSizePixel = gold, 0.63, 0
		rule.ZIndex, rule.Parent = 63, panel
	end

	local function button(name, caption, key, x)
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor = name, "", false
		b.AnchorPoint, b.Position = Vector2.new(1, 0.5), UDim2.new(1, x, 1, -footerH / 2)
		local width = math.floor(math.min(240, maxWidth * (if landscape then 0.25 else 0.40)))
		b.Size, b.BackgroundColor3, b.ZIndex = UDim2.fromOffset(width, if compact then 44 else 50), Color3.fromRGB(48, 79, 65), 65
		b.Parent = panel
		local border = edge(b, gold, 9, 1.5, 0.28)
		local art
		if opts.assets[key] then
			art = Instance.new("ImageLabel")
			art.Size, art.BackgroundTransparency, art.ZIndex = UDim2.fromScale(1, 1), 1, 66
			art.Image, art.ScaleType = "rbxassetid://" .. tostring(opts.assets[key]), Enum.ScaleType.Stretch
			art.Parent = b
			b.BackgroundTransparency, border.Transparency = 1, 1
		end
		local label = lettering(b, "Caption", caption, if compact then 13 else 22, cream)
		label.TextScaled, label.Size, label.Position, label.ZIndex = true, UDim2.fromScale(0.88, 0.59), UDim2.fromScale(0.06, 0.205), 67
		label.Font = Enum.Font.GothamBold
		local maxText = Instance.new("UITextSizeConstraint")
		maxText.MaxTextSize, maxText.Parent = if compact then 15 else 23, label
		return b, label, art, width
	end
	local ready, readyText, readyArt, readyWidth = button("OpeningReady", opts.t("준비 완료", "Ready"), "CardArt/ui_button_green", -gutter)
	local swap, swapText, swapArt = button("OpeningSwap", opts.t("선택 교체", "Swap selected"), "CardArt/ui_button_gold", -gutter - readyWidth - 9)
	local round = lettering(panel, "OpeningRound", opts.t(tostring(opts.round) .. "라운드", "Round " .. tostring(opts.round)), if compact then 12 else 21, gold)
	round.TextXAlignment, round.AnchorPoint = Enum.TextXAlignment.Left, Vector2.new(0, 0.5)
	round.Position, round.Size = UDim2.new(0, gutter, 1, -footerH / 2), UDim2.new(0.18, 0, 0, 23)
	round.Visible = landscape or maxWidth >= 380

	local hand = {}
	for i, card in opts.hand do hand[i] = card end
	local slots, timers, tweens = {}, {}, {}
	local selected, busy, closed = nil, true, false
	local step = 0
	local columns = if landscape then math.max(2, math.ceil(#hand / 2)) else 3
	local rows = math.max(1, math.ceil(#hand / columns))
	local slotH = if landscape then gridH / math.max(2, rows) else math.min(144, grid.AbsoluteSize.X / 3 / 0.70)
	if not landscape and slotH < 70 then slotH = math.max(75, (maxWidth - 2 * gutter) / 3 / 0.70) end
	local cardH = math.floor(math.min(slotH - (if compact then 10 else 18), (maxWidth - 2 * gutter) / columns * 0.72 / 0.70, 176))
	local cardW = math.round(cardH * 0.70)
	grid.CanvasSize = if landscape then UDim2.fromOffset(0, 0) else UDim2.fromOffset(0, math.ceil(rows * slotH))

	local function later(seconds, f)
		local timer = task.delay(seconds, function()
			timers[coroutine.running()] = nil
			if not closed and root.Parent then f() end
		end)
		timers[timer] = true
	end
	local function animate(subject, seconds, goal, easing, callback)
		local prior = tweens[subject]
		if prior then tweens[subject] = nil; prior:Cancel(); prior:Destroy() end
		if opts.reduced then
			for k, v in goal do subject[k] = v end
			if callback then callback() end
			return
		end
		local tween = TweenService:Create(subject, TweenInfo.new(seconds, easing or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), goal)
		tweens[subject] = tween
		tween.Completed:Once(function(state)
			if tweens[subject] ~= tween then return end
			tweens[subject] = nil
			tween:Destroy()
			if not closed and state == Enum.PlaybackState.Completed and callback then callback() end
		end)
		tween:Play()
	end
	local function center(gui)
		return gui.AbsolutePosition + gui.AbsoluteSize * 0.5 - root.AbsolutePosition
	end
	local function setEnabled()
		local remaining = opts.remaining()
		local available = not busy and selected ~= nil and remaining > 0 and opts.canSwap()
		left.Text = opts.t(string.format("남은 교체 %d장", remaining), string.format("%d swaps left", remaining))
			.. "  " .. string.rep("●", remaining)
		swap.Interactable, ready.Interactable = available, not busy
		swapText.Text = if selected then opts.t(opts.cardName(hand[selected]) .. " 교체", "Swap " .. opts.cardName(hand[selected]))
			else opts.t("선택 교체", "Swap selected")
		swapText.TextTransparency, readyText.TextTransparency = if available then 0 else 0.37, if busy then 0.32 else 0
		if swapArt then swapArt.ImageTransparency = if available then 0 else 0.44 end
		if readyArt then readyArt.ImageTransparency = if busy then 0.30 else 0 end
	end
	local function select(index)
		if busy then return end
		local prior = selected
		selected = if selected == index then nil else index
		if prior then
			animate(slots[prior].card, 0.15, { Position = UDim2.fromScale(0, 0) })
			slots[prior].rim.Transparency = 1
		end
		if selected then
			local entry = slots[selected]
			animate(entry.card, 0.16, { Position = UDim2.fromOffset(0, -math.clamp(math.floor(cardH * 0.055), 4, 11)) })
			entry.rim.Transparency = 0.10
		end
		setEnabled()
	end
	local function buildCard(index)
		local entry = slots[index]
		local widget = opts.makeCard(entry.frame, hand[index])
		widget.Name = "OpeningCard"
		widget:SetAttribute("OpeningHandSlot", index)
		widget.Size, widget.Position, widget.ZIndex = UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 65
		widget.AutoButtonColor = false
		for _, child in widget:GetDescendants() do
			if child:IsA("GuiObject") then child.ZIndex += 65 end
		end
		local base = lettering(widget, "OpeningCardName", opts.cardName(hand[index]), if compact then 10 else 15, cream)
		base.Position, base.Size, base.ZIndex = UDim2.fromScale(0.05, 0.83), UDim2.fromScale(0.9, 0.14), 80
		base.Font = Enum.Font.GothamBold
		base.BackgroundColor3, base.BackgroundTransparency = Color3.fromRGB(18, 24, 26), 0.16
		base.TextStrokeTransparency = 0.65
		local state = Instance.new("Frame")
		state.Name, state.BackgroundTransparency, state.ZIndex = "OpeningSelectedRim", 1, 80
		state.Size, state.Parent = UDim2.fromScale(1, 1), widget
		entry.card, entry.rim = widget, edge(state, mint, 5, 2.4, 1)
		widget.Activated:Connect(function() select(index) end)
	end
	for i in hand do
		local r, c = math.floor((i - 1) / columns), (i - 1) % columns
		local rowSize = math.min(columns, #hand - r * columns)
		local stepX = (maxWidth - 2 * gutter) / columns
		local x = (maxWidth - 2 * gutter) / 2 + (c - (rowSize - 1) / 2) * stepX
		local frame = Instance.new("Frame")
		frame.Name = "OpeningSlot" .. i
		frame.AnchorPoint, frame.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(x, r * slotH + slotH / 2)
		frame.Size, frame.BackgroundTransparency, frame.ZIndex, frame.Parent = UDim2.fromOffset(cardW, cardH), 1, 64, grid
		slots[i] = { frame = frame }
		buildCard(i)
	end
	local function fly(widget, from, to, inbound, callback)
		if opts.reduced or not from or not to then if callback then callback() end; return end
		local ghost = widget:Clone()
		ghost.Name, ghost.Active, ghost.Interactable, ghost.Selectable = "OpeningDrawFlight", false, false, false
		ghost.Visible = true
		ghost.AnchorPoint = Vector2.new(0.5, 0.5)
		ghost.Position, ghost.ZIndex = UDim2.fromOffset(from.X, from.Y), 83
		local small = UDim2.fromOffset(math.round(cardW * 0.48), math.round(cardH * 0.48))
		local full = UDim2.fromOffset(cardW, cardH)
		ghost.Size, ghost.Rotation = if inbound then small else full, if inbound then 11 else 0
		for _, child in ghost:GetDescendants() do
			if child:IsA("GuiObject") then child.ZIndex += 20; child.Active = false end
		end
		ghost.Parent = root
		animate(ghost, if inbound then 0.26 else 0.28, {
			Position = UDim2.fromOffset(to.X, to.Y),
			Size = if inbound then full else small,
			Rotation = if inbound then 0 else -11,
		}, Enum.EasingStyle.Quart, function()
			ghost:Destroy()
			if callback then callback() end
		end)
	end

	local function reveal()
		step += 1
		local entry = slots[step]
		if not entry then busy = false; setEnabled(); return end
		if opts.reduced then
			entry.card.Visible = true
			reveal()
			return
		end
		local from = opts.deckCenter(root)
		fly(entry.card, from, center(entry.frame), true, function() entry.card.Visible = true end)
		later(if step == #slots then 0.27 else 0.045, reveal)
	end
	for _, entry in slots do entry.card.Visible = opts.reduced end
	setEnabled()
	if opts.reduced then reveal() else later(0.05, reveal) end

	root.Activated:Connect(function()
		if selected and not busy then select(selected) end
	end)
	swap.Activated:Connect(function()
		if busy or not selected or opts.remaining() <= 0 or not opts.canSwap() then return end
		local index, source = selected, slots[selected]
		busy = true
		setEnabled()
		local start = center(source.card)
		local deck = opts.deckCenter(root)
		source.card.Visible = false
		fly(source.card, start, deck, false, function()
			local incoming = opts.swap(hand[index])
			if not incoming then
				source.card.Visible = true
				busy = false
				select(index)
				return
			end
			hand[index] = incoming
			source.card:Destroy()
			buildCard(index)
			source.card.Visible = false
			fly(source.card, deck, center(source.frame), true, function()
				source.card.Visible = true
				selected, busy = nil, false
				setEnabled()
			end)
		end)
	end)
	ready.Activated:Connect(function()
		if busy or closed then return end
		root:Destroy()
		opts.ready(hand)
	end)
	root.Destroying:Connect(function()
		closed = true
		for subject, tween in tweens do tweens[subject] = nil; tween:Cancel(); tween:Destroy() end
		local running = coroutine.running()
		for timer in timers do
			if timer ~= running and coroutine.status(timer) ~= "dead" then task.cancel(timer) end
		end
		table.clear(tweens)
		table.clear(timers)
	end)
	return root
end

return Opening
