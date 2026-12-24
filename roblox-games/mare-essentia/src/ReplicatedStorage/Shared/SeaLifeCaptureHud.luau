--!nonstrict
-- #2 client-side VoyageScene layer. No eligibility, timing or loot authority.
-- Pass the actual same-camera voyage anchors, exact registry and official server snapshot.
local HUD = {}
local cues = {
	burst = "돌진해요. 줄을 풀어 주세요.", dive = "잠수해요. 당기면 줄이 끊어져요.",
	anchor = "바닥에 버텨요. 움직이는 순간을 기다려요.",
	port = "왼쪽으로 틀었어요.", starboard = "오른쪽으로 틀었어요.",
	tired = "힘이 빠졌어요. 지금 감을 수 있어요.",
	move = "움직였어요. 지금 감을 수 있어요.",
	surface = "수면에 올라왔어요.", steady = "줄의 장력을 살피며 다가가세요.",
}
local terminal = { caught = true, escaped = true, line_broke = true }

function HUD.mount(api, opts, offered)
	if not opts.gui or not opts.scene or not opts.render or type(opts.assets) ~= "table" or type(opts.place) ~= "function"
		or type(opts.request) ~= "function" or type(opts.anchor) ~= "function"
		or type(offered) ~= "table" or offered.status ~= "offered"
		or type(offered.modelAssetKey) ~= "string" then return nil end
	local Instance, UDim2, Vector2 = api.Instance, api.UDim2, api.Vector2
	local Color3, UDim, Enum = api.Color3, api.UDim, api.Enum
	local CFrame, Vector3, task = api.CFrame, api.Vector3, api.task
	if type(opts.assets[offered.modelAssetKey]) ~= "number" then return nil end

	local closed, busy, armed, steering = false, false, false, 0
	local snapshot, fish, bird, shownBirdKey = offered, nil, nil, nil
	local panel = Instance.new("Frame")
	panel.Name = "SeaLifeCapturePanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -28)
	panel.Size = UDim2.new(0.92, 0, 0, 137)
	panel.BackgroundColor3, panel.BackgroundTransparency = Color3.fromRGB(13, 30, 38), 0.08
	panel.BorderSizePixel, panel.Active, panel.ZIndex = 0, true, 51
	panel.Parent = opts.gui
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize, sizeLimit.Parent = Vector2.new(660, 137), panel
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0, 10), panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = panel
	local function label(name, y, h)
		local l = Instance.new("TextLabel")
		l.Name, l.Position, l.Size = name, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, h)
		l.BackgroundTransparency, l.Font, l.TextScaled = 1, Enum.Font.GothamMedium, true
		l.TextColor3, l.TextXAlignment, l.ZIndex = Color3.fromRGB(241, 226, 197), Enum.TextXAlignment.Left, 52
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize, limit.MaxTextSize, limit.Parent = 10, 16, l
		l.Parent = panel
		return l
	end
	local objective = label("CaptureObjective", 7, 25)
	local readout = label("CaptureTension", 35, 21)
	local alert = label("CaptureBirdCue", 55, 20)
	alert.TextColor3 = Color3.fromRGB(248, 184, 120)

	local row = Instance.new("Frame")
	row.Name, row.BackgroundTransparency = "CaptureActions", 1
	row.Position, row.Size = UDim2.fromOffset(0, 80), UDim2.new(1, 0, 0, 48)
	row.ZIndex, row.Parent = 52, panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection, layout.HorizontalFlex = Enum.FillDirection.Horizontal, Enum.UIFlexAlignment.Fill
	layout.Padding, layout.Parent = UDim.new(0, 4), row

	local buttons = {}
	local function button(id, name, fn)
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.Size = id, name, UDim2.fromOffset(46, 48)
		b.Font, b.TextScaled, b.ZIndex = Enum.Font.GothamBold, true, 53
		b.TextColor3, b.BackgroundColor3 = Color3.fromRGB(255, 239, 211), Color3.fromRGB(44, 58, 58)
		b.BorderSizePixel, b.Parent = 0, row
		local r = Instance.new("UICorner")
		r.CornerRadius, r.Parent = UDim.new(0, 7), b
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize, limit.MaxTextSize, limit.Parent = 8, 14, b
		b.Activated:Connect(function() if not busy and not closed then fn() end end)
		buttons[id] = b
	end

	local function updateActor(previous, key, scale)
		if previous then return previous end
		if type(key) ~= "string" or type(opts.assets[key]) ~= "number" then return nil end
		local kind, asset = string.match(key, "^([%w_]+)/([%w_-]+)$")
		local anchor = opts.anchor()
		if not anchor or not kind or not asset then return nil end
		local ok, model = pcall(opts.place, opts.scene, kind, asset, anchor.Position, scale)
		if ok and model and model:IsA("Model") then return model end
		return nil
	end

	local function redraw()
		local st = snapshot
		local active = st.status == "active"
		local ended = terminal[st.status] == true
		local warning = st.bird == "warning" and bird ~= nil
		if not warning then armed = false end
		local objectiveText = "기존 항해를 멈추고 생포를 시작할 수 있어요."
		if active then
			objectiveText = cues[st.cue] or "대상의 움직임을 보며 줄을 조절하세요."
			if armed then objectiveText = "총 조작 중 · 물고기 줄은 잠겨요." end
		elseif st.status == "caught" then
			objectiveText = st.caught == "bird" and "새를 회수할 수 있어요." or "대상을 회수할 수 있어요."
		elseif st.status == "line_broke" then objectiveText = "줄이 끊어졌어요."
		elseif st.status == "escaped" then objectiveText = "대상을 놓쳤어요." end
		objective.Text = st.status == "offered" and "대형 해양동물 포획" or objectiveText
		readout.Text = active and string.format("거리 %d   ·   장력 %d   ·   %d/%d", st.distance, st.tension, st.turn, st.maxTurns) or ""
		alert.Text = warning and (armed and (st.shotReady and "지금 사격!" or "새가 가까워질 때까지 조준.") or "바닷새가 내려와요.")
			or (st.bird == "bait_taken" and "새가 미끼를 낚아챘어요." or "")
		for id, b in pairs(buttons) do
			local show = id == "Exit"
			if st.status == "offered" then show = show or id == "Begin"
			elseif ended then show = show or id == "Finish"
			elseif active then
				show = show or id == "Port" or id == "Starboard"
					or (armed and (id == "Shoot" or id == "AimWait" or id == "SwitchBack"))
					or (not armed and (id == "Pay" or id == "Reel" or id == "Wait"
						or (id == "Haul" and st.distance <= 17) or (id == "SwitchGun" and warning)))
			end
			b.Visible, b.Interactable = show, show and not busy and (id ~= "Shoot" or st.shotReady == true)
		end
		if active then
			buttons.Port.BackgroundColor3 = steering == -1 and Color3.fromRGB(106, 77, 41) or Color3.fromRGB(44, 58, 58)
			buttons.Starboard.BackgroundColor3 = steering == 1 and Color3.fromRGB(106, 77, 41) or Color3.fromRGB(44, 58, 58)
		end
	end

	local connection
	local function close(reason)
		if closed then return end
		closed = true
		if connection then connection:Disconnect() end
		if fish then fish:Destroy() end
		if bird then bird:Destroy() end
		if panel.Parent then panel:Destroy() end
		if opts.onClose then opts.onClose(reason) end
	end

	local function send(action, payload)
		if busy or closed then return end
		busy = true
		redraw()
		task.spawn(function()
			local ok, reply = pcall(opts.request, action, payload)
			if closed then return end
			busy = false
			if ok and type(reply) == "table" then
				if action == "SeaLifeCaptureFinish" and reply.ok then close("finished"); return end
				local nextSnapshot = reply.seaLifeCapture
				if type(nextSnapshot) == "table"
					and nextSnapshot.modelAssetKey == offered.modelAssetKey
					and (snapshot.nonce == nil or nextSnapshot.nonce == snapshot.nonce) then
					snapshot = nextSnapshot
					if snapshot.status == "active" and not fish then
						fish = updateActor(fish, snapshot.modelAssetKey, 19)
						if not fish then close("model_missing"); return end
					end
				end
			end
			redraw()
			if not ok or type(reply) ~= "table" then alert.Text = "응답이 없어요. 다시 눌러 주세요."
			elseif reply.ok == false and type(reply.message) == "string" then alert.Text = reply.message end
		end)
	end

	local function step(line, haul, shoot)
		if snapshot.status ~= "active" or type(snapshot.nonce) ~= "string"
			or (armed and (line ~= 0 or haul)) or (not armed and shoot) then return end
		send("SeaLifeCaptureStep", { nonce = snapshot.nonce, helm = steering, line = line, haul = haul, shoot = shoot })
	end
	button("Begin", "시작", function() send("SeaLifeCaptureBegin", {}) end)
	button("Port", "왼쪽", function() steering = steering == -1 and 0 or -1; redraw() end)
	button("Starboard", "오른쪽", function() steering = steering == 1 and 0 or 1; redraw() end)
	button("Reel", "감기", function() step(1, false, false) end)
	button("Pay", "풀기", function() step(-1, false, false) end)
	button("Wait", "유지", function() step(0, false, false) end)
	button("Haul", "회수", function() step(0, true, false) end)
	button("SwitchGun", "총 조작", function()
		if snapshot.bird == "warning" and bird then armed = true; redraw() end
	end)
	button("SwitchBack", "낚시 조작", function() armed = false; redraw() end)
	button("AimWait", "조준 유지", function()
		if armed then step(0, false, false) end
	end)
	button("Shoot", "사격", function()
		if armed and snapshot.bird == "warning" and snapshot.shotReady == true and bird then step(0, false, true) end
	end)
	button("Finish", "결과 확인", function()
		if terminal[snapshot.status] and type(snapshot.nonce) == "string" then
			send("SeaLifeCaptureFinish", { nonce = snapshot.nonce })
		end
	end)
	button("Exit", "항해 계속", function() close("skip") end)

	local smoothPosition, smoothBird
	connection = opts.render:Connect(function(dt)
		if not panel.Parent or not opts.scene.Parent then close("removed"); return end
		local anchor = opts.anchor()
		if not anchor then return end
		local st = snapshot
		if fish and st.status == "active" then
			local lateral = st.cue == "port" and -19 or (st.cue == "starboard" and 19 or 0)
			local level = st.cue == "dive" and -8 or (st.cue == "anchor" and -4 or 0)
			local desired = anchor.Position + anchor.LookVector * (12 + st.distance * 0.58)
				+ anchor.RightVector * lateral + Vector3.new(0, level, 0)
			smoothPosition = (smoothPosition or desired):Lerp(desired, math.min(1, dt * 4))
			fish:PivotTo(CFrame.lookAt(smoothPosition, smoothPosition + anchor.LookVector))
		end
		if st.status == "active" and st.bird == "warning" and type(st.birdModelAssetKey) == "string" then
			if not bird and shownBirdKey ~= st.birdModelAssetKey then
				shownBirdKey = st.birdModelAssetKey
				bird = updateActor(nil, st.birdModelAssetKey, 5)
				redraw()
			end
			if bird then
				local side = st.birdSide == -1 and -1 or 1
				local target = anchor.Position + anchor.LookVector * 24 + anchor.RightVector * side * 16 + Vector3.new(0, 14, 0)
				smoothBird = (smoothBird or target):Lerp(target, math.min(1, dt * 4))
				bird:PivotTo(CFrame.lookAt(smoothBird, anchor.Position + anchor.LookVector * 20))
			end
		elseif bird then
			bird:Destroy()
			bird, armed, smoothBird = nil, false, nil
			redraw()
		end
	end)
	redraw()
	return { close = close, isClosed = function() return closed end }
end

return HUD