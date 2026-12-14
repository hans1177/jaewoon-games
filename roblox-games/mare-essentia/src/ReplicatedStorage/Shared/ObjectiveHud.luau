--!nonstrict
-- Read-only objective line shared by land and naval quest scenes.
local ObjectiveHud = {}

function ObjectiveHud.mount(parent, name, data, bounds)
	local hit = Instance.new("TextButton")
	hit.Name = name .. "Control"
	hit.BackgroundTransparency = 1
	hit.BorderSizePixel = 0
	hit.AutoButtonColor = false
	hit.Text = ""
	hit.ZIndex = bounds.z or 9
	hit:SetAttribute("QuestId", data.id)
	hit.Parent = parent

	local icon = Instance.new("ImageLabel")
	icon.Name = "ObjectiveIcon"
	icon.BackgroundTransparency = 1
	icon.Image = "rbxassetid://" .. tostring(data.iconId)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(20, 20)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 0, 0.5, 0)
	icon.ZIndex = hit.ZIndex + 1
	icon.Parent = hit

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
		label.ZIndex = hit.ZIndex + 1
		label.Parent = hit
		return label
	end
	local caption, counter = line(name), line("ObjectiveCounter")
	counter.TextXAlignment = Enum.TextXAlignment.Right

	local queued, countText = false, ""
	local function layout()
		local viewport = parent.AbsoluteSize
		local left, right, top = bounds.position(viewport.X, viewport.Y)
		local space = math.max(0, viewport.X - left - right)
		local width = math.min(420, space)
		hit.Visible = width >= 120
		hit.Position = UDim2.fromOffset(left + math.floor((space - width) * 0.5), top)
		hit.Size = UDim2.fromOffset(width, 44)
		local size = if viewport.X < 520 then 13 else 15
		local value = if queued then "귀환 후 저널" else countText
		local reserve = if value == "" then 0 elseif queued then 88 else math.max(43, #value * 8 + 6)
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
	hit.Activated:Connect(function()
		if not queued and data.requestJournal() then
			queued = true
			layout()
		end
	end)
	local resize = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	hit.Destroying:Connect(function() resize:Disconnect() end)
	update(data.text, data.progress, data.amount)
	return { caption = caption, update = update }
end

return ObjectiveHud
