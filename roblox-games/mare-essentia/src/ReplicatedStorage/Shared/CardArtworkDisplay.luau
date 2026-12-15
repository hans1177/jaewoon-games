--!nonstrict
-- Presentation only. A permitted asset ID does not prove this particular client loaded the picture.
local function fromClient(api)
	local Instance, Vector2, UDim2, Color3, Enum, UDim, task = api.Instance, api.Vector2, api.UDim2, api.Color3, api.Enum, api.UDim, api.task
	local Display = {}

	local function labelFor(parent, status, z)
		local label = Instance.new("TextLabel")
		label.Name = "CardArtworkLoadStatus"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position, label.Size = UDim2.fromScale(0.5, 0.61), UDim2.fromScale(0.88, 0.19)
		label.BackgroundColor3, label.BackgroundTransparency = Color3.fromRGB(35, 29, 24), 0.12
		label.BorderSizePixel, label.ZIndex, label.Active = 0, z, false
		label.Font, label.TextColor3 = Enum.Font.GothamMedium, Color3.fromRGB(244, 226, 190)
		label.Text, label.TextScaled, label.TextWrapped = status, true, true
		local sizing = Instance.new("UITextSizeConstraint")
		sizing.MinTextSize, sizing.MaxTextSize, sizing.Parent = 9, 17, label
		local round = Instance.new("UICorner")
		round.CornerRadius, round.Parent = UDim.new(0, 4), label
		label.Parent = parent
		return label
	end

	-- Callers pass ONLY the exact permitted original or an existing approved grayscale slice.
	-- Never bind the registered card back as the original (it may remain underneath as decoration).
	function Display.observe(parent, artwork, unavailable, z)
		if not artwork then
			labelFor(parent, unavailable == "held" and "원화 검수 중"
				or unavailable == "grayscale" and "흑백 원화 준비 중" or "원화 준비 중", z)
			return
		end
		if artwork.IsLoaded and artwork.Image ~= "" then return end

		local label = labelFor(parent, "원화 불러오는 중", z)
		local lastImage, revision = nil, 0
		local imageConn, loadedConn
		local function update()
			if label.Parent ~= parent or artwork.Parent ~= parent then return end
			local uri = artwork.Image
			if uri ~= "" and artwork.IsLoaded then
				label:Destroy()
				imageConn:Disconnect()
				loadedConn:Disconnect()
				return
			end
			-- Existing grayscale tiles do not request textures until they approach the viewport.
			label.Visible = uri ~= ""
			if lastImage == uri then return end
			lastImage, revision = uri, revision + 1
			if uri == "" then return end
			local boundRevision = revision
			label.Text = "원화 불러오는 중"
			task.delay(5, function()
				if boundRevision == revision and label.Parent == parent and artwork.Parent == parent and artwork.Image == uri then
					if artwork.IsLoaded then update()
					else label.Text = "원화를 불러오지 못했어요" end
				end
			end)
		end
		imageConn = artwork:GetPropertyChangedSignal("Image"):Connect(update)
		loadedConn = artwork:GetPropertyChangedSignal("IsLoaded"):Connect(update)
		update()
	end

	return Display
end

return fromClient
