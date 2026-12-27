--!nonstrict
-- Read-only objective line shared by land and naval quest scenes.
local ObjectiveHud = {}

function ObjectiveHud.mount(parent, name, data, bounds, engine)
	local Instance, Enum = engine.Instance, engine.Enum
	local UDim2, Vector2, Color3 = engine.UDim2, engine.Vector2, engine.Color3
	local row = Instance.new("Frame")
	row.Name = name .. "Row"
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Active = false -- Display only; never takes combat input or changes existing return/rewards.
	row.ZIndex = bounds.z or 9
	row:SetAttribute("QuestId", data.id)
	row.Parent = parent

	local icon = Instance.new("ImageLabel")
	icon.Name = "ObjectiveIcon"
	icon.BackgroundTransparency = 1
	icon.Image = "rbxassetid://" .. tostring(data.iconId)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(20, 20)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 0, 0.5, 0)
	icon.ZIndex = row.ZIndex + 1
	icon.Parent = row

	local function line(key)
		local label = Instance.new("TextLabel")
		label.Name = key
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(255, 239, 201)
		label.TextStrokeColor3 = Color3.fromRGB(18, 23, 29)
		label.TextStrokeTransparency = 0.16
		label.Font = Enum.Font.GothamBold
		label.TextWrapped = false
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = row.ZIndex + 1
		label.Parent = row
		return label
	end
	local caption, counter = line(name), line("ObjectiveCounter")
	counter.TextXAlignment = Enum.TextXAlignment.Right

	local countText = ""
	local function layout()
		local viewport = parent.AbsoluteSize
		local left, right, top = bounds.position(viewport.X, viewport.Y)
		local space = math.max(0, viewport.X - left - right)
		local width = math.min(420, space)
		row.Visible = width >= 120
		row.Position = UDim2.fromOffset(left + math.floor((space - width) * 0.5), top)
		row.Size = UDim2.fromOffset(width, 44)
		local size = if viewport.X < 520 then 13 else 15
		local value = countText
		local reserve = if value == "" then 0 else math.max(43, #value * 8 + 6)
		caption.TextSize, counter.TextSize = size, size
		caption.Position, caption.Size = UDim2.fromOffset(25, 0), UDim2.new(1, -25 - reserve, 1, 0)
		counter.Position, counter.Size = UDim2.new(1, -reserve, 0, 0), UDim2.new(0, reserve, 1, 0)
		counter.Text, counter.Visible = value, value ~= ""
	end
	local function update(text, done, total)
		local nextText = text:gsub("[%c]+", " ")
		local nextCount = if type(done) == "number" and type(total) == "number" and total > 0
			then string.format("%d/%d", math.clamp(math.floor(done), 0, math.floor(total)), math.floor(total)) else ""
		if caption.Text == nextText and countText == nextCount then return end
		caption.Text, countText = nextText, nextCount
		layout()
	end
	local resize = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	row.Destroying:Connect(function() resize:Disconnect() end)
	update(data.text, data.progress, data.amount)
	return { caption = caption, update = update }
end

return ObjectiveHud
