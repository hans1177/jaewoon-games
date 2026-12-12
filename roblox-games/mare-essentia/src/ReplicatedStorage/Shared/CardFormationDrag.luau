--!nonstrict
-- One drag owner per deck editor; ordinary finger movement remains native scrolling.
local UIS = game:GetService("UserInputService")
local Drag = {}

function Drag.new(root, targets, commit, invalid)
	local held, ghost, scroller, oldScrolling
	local suppressed = setmetatable({}, { __mode = "k" })
	local outlines = {}
	local function clearOutlines()
		for widget, stroke in outlines do
			stroke:Destroy()
			outlines[widget] = nil
		end
	end
	local function visible(widget)
		local node = widget
		while node and node ~= root do
			if node:IsA("GuiObject") and not node.Visible then return false end
			node = node.Parent
		end
		return node == root
	end
	local function at(widget, v)
		if not visible(widget) then return false end
		local p, s = widget.AbsolutePosition, widget.AbsoluteSize
		if v.X < p.X or v.Y < p.Y or v.X > p.X + s.X or v.Y > p.Y + s.Y then return false end
		local clip = widget:FindFirstAncestorWhichIsA("ScrollingFrame")
		if clip then
			local cp, cs = clip.AbsolutePosition, clip.AbsoluteWindowSize
			if v.X < cp.X or v.Y < cp.Y or v.X > cp.X + cs.X or v.Y > cp.Y + cs.Y then return false end
		end
		return true
	end
	local function findAt(v, highlight)
		local picked
		for _, target in targets(held.data) do
			local widget = target.widget
			if visible(widget) then
				local inside = at(widget, v)
				if not picked and inside then picked = target end
				if highlight then
					local outline = outlines[widget]
					if not outline then
						outline = Instance.new("UIStroke")
						outline.Name = "FormationDropOutline"
						outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						outline.Parent = widget
						outlines[widget] = outline
					end
					outline.Color = if inside then Color3.fromRGB(255, 224, 142) else Color3.fromRGB(144, 211, 153)
					outline.Thickness = if inside then 3 else 2
				end
			end
		end
		return picked
	end
	local function finish(v)
		if not held then return end
		local previous = held
		local target = if ghost and v and visible(previous.widget) then findAt(v, false) else nil
		local dragged = ghost ~= nil
		if ghost then ghost:Destroy(); ghost = nil end
		clearOutlines()
		if scroller and scroller.Parent then scroller.ScrollingEnabled = oldScrolling end
		scroller, held = nil, nil
		if dragged then
			suppressed[previous.widget] = os.clock() + 0.35
			if target then commit(previous.data, target) elseif v then invalid() end
		end
	end
	local moveConn = UIS.InputChanged:Connect(function(input)
		if not held then return end
		if input ~= held.input and (held.touch or input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
		if not visible(held.widget) then finish(nil); return end
		local v = Vector2.new(input.Position.X, input.Position.Y)
		if not ghost then
			local dist = (v - held.start).Magnitude
			-- Before a touch hold has elapsed, movement belongs to the list.
			if held.touch and os.clock() - held.at < 0.28 then
				if dist > 9 then finish(nil) end
				return
			end
			if dist < 9 then return end
			scroller = held.widget:FindFirstAncestorWhichIsA("ScrollingFrame")
			if scroller then oldScrolling = scroller.ScrollingEnabled; scroller.ScrollingEnabled = false end
			ghost = Instance.new("ImageLabel")
			ghost.Name = "FormationDraggedCard"
			ghost.Active, ghost.Interactable = false, false
			ghost.AnchorPoint = Vector2.new(0.5, 0.5)
			ghost.Size = UDim2.fromOffset(78, 111)
			ghost.BackgroundColor3 = Color3.fromRGB(28, 40, 48)
			ghost.Image = held.image
			ghost.ScaleType = Enum.ScaleType.Fit
			ghost.ZIndex = 48
			ghost.Parent = root
			local border = Instance.new("UIStroke")
			border.Color = Color3.fromRGB(231, 189, 109)
			border.Thickness = 2
			border.Parent = ghost
		end
		local relative = v - root.AbsolutePosition
		ghost.Position = UDim2.fromOffset(relative.X, relative.Y)
		findAt(v, true)
	end)
	local upConn = UIS.InputEnded:Connect(function(input)
		if not held or (input ~= held.input and (held.touch or input.UserInputType ~= Enum.UserInputType.MouseButton1)) then return end
		finish(if input.UserInputState == Enum.UserInputState.Cancel then nil else Vector2.new(input.Position.X, input.Position.Y))
	end)
	local focusConn = UIS.WindowFocusReleased:Connect(function() finish(nil) end)
	root.Destroying:Connect(function()
		finish(nil)
		moveConn:Disconnect()
		upConn:Disconnect()
		focusConn:Disconnect()
	end)
	return {
		bind = function(widget, data, image)
			widget.InputBegan:Connect(function(input)
				local touch = input.UserInputType == Enum.UserInputType.Touch
				if held or (not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
				held = { input = input, widget = widget, data = data, image = image,
					start = Vector2.new(input.Position.X, input.Position.Y), at = os.clock(), touch = touch }
			end)
			widget.Destroying:Connect(function()
				if held and held.widget == widget then finish(nil) end
			end)
		end,
		suppresses = function(widget) return (held and held.widget == widget and ghost ~= nil) or os.clock() < (suppressed[widget] or 0) end,
	}
end

return Drag
