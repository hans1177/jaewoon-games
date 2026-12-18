--!nonstrict
-- Shipboard water signs only. No models, inventory, eligibility or mode actions.
local Track = {}
local kinds = { shoal = "shoal", capture = "ordinary", rare = "rare" }
local rareSignals = { spout = "spout_ripple", fin = "fin_pair", shadow = "shadow_turn" }
local labels = {
	split = "은빛 갈래", v_wake = "작은 V 물결", spout = "물기둥", fin = "지느러미 자국", shadow = "짙은 수면 그림자",
	spout_ripple = "물기둥 아래 물결", fin_pair = "잇따른 지느러미 자국", shadow_turn = "돌아 나가는 그림자",
}
local entryLabels = { shoal = "어군 추적", ordinary = "낚시 조우", rare = "희귀 조우" }
-- [across, rise, forward]. Every segment is a water sign, not a stand-in animal.
local signs = {
	split = { { -5, 0, -17 }, { 0, 0, -4 }, { 0, 0, 1 }, { -13, 0, 11 }, { 12, 0, 10 },
		edges = { {1,2}, {2,3}, {3,4}, {3,5} }, width = 1.05 },
	v_wake = { { -6, 0, -10 }, { 0, 0, 5 }, { 6, 0, -10 },
		edges = { {1,2}, {2,3} }, width = 0.86 },
	spout = { { 0, 0, 0 }, { -2.5, 10, 1 }, { 2.5, 8, 2 }, { -7, 0, -2 }, { 7, 0, -2 },
		edges = { {1,2}, {1,3}, {4,5} }, width = 0.82 },
	fin = { { -5, 0, -9 }, { -1, 0, 2 }, { 5, 0, -5 }, { 1, 0, 8 },
		edges = { {1,2}, {2,4}, {3,4} }, width = 1.25 },
	shadow = { { -2, 0, -11 }, { 0, 0, 0 }, { 2, 0, 12 },
		edges = { {1,2}, {2,3} }, width = 4.2 },
	spout_ripple = { { -7, 0, -3 }, { -4, 0, 3 }, { 4, 0, 3 }, { 7, 0, -3 },
		edges = { {1,2}, {2,3}, {3,4} }, width = 1.2 },
	fin_pair = { { -4, 0, -9 }, { 0, 0, -4 }, { 3, 0, -2 }, { -3, 0, 0 }, { 1, 0, 5 }, { 4, 0, 7 },
		edges = { {1,2}, {2,3}, {4,5}, {5,6} }, width = 1.4 },
	shadow_turn = { { -6, 0, -5 }, { -1, 0, -2 }, { 2, 0, 4 }, { 7, 0, 8 },
		edges = { {1,2}, {2,3}, {3,4} }, width = 4.7 },
}

local function token(s)
	return type(s) == "string" and #s >= 16 and #s <= 64 and s:match("^[%w%-]+$") ~= nil
end

local function validSignal(row)
	if row.kind == "shoal" then return row.signal == "split" and row.signal or nil end
	if row.kind == "ordinary" then return row.signal == "v_wake" and row.signal or nil end
	if not rareSignals[row.signal] then return nil end
	if row.phase == "second" then
		return rareSignals[row.signal] == row.signal2 and row.signal2 or nil
	end
	return row.signal
end

local function readOffer(raw, current)
	if type(raw) ~= "table" or not token(raw.id) or (current and raw.id ~= current.id)
		or (raw.status ~= "search" and raw.status ~= "selected" and raw.status ~= "skipped") then return nil end
	if raw.status ~= "search" then
		return current and { id = raw.id, status = raw.status } or nil
	end
	if type(raw.cues) ~= "table" or #raw.cues < 1 or #raw.cues > 2 then return nil end
	local expiresAt = if type(raw.expiresAt) == "number" and raw.expiresAt == raw.expiresAt and raw.expiresAt < math.huge then raw.expiresAt else nil
	local offer = { id = raw.id, status = raw.status, cues = {}, expiresAt = expiresAt }
	local seen = {}
	for i, row in raw.cues do
		if type(i) ~= "number" or i < 1 or i > #raw.cues or i % 1 ~= 0 or type(row) ~= "table"
			or not kinds[row.id] or row.kind ~= kinds[row.id] or seen[row.id]
			or (row.side ~= -1 and row.side ~= 1) or type(row.discovered) ~= "boolean"
			or (row.closed ~= nil and type(row.closed) ~= "boolean") then return nil end
		local phase = row.phase
		if (phase ~= "first" and phase ~= "found" and not (phase == "second" and row.kind == "rare"))
			or row.discovered ~= (phase == "found") then return nil end
		local signal = validSignal(row)
		local previous = current and current.cues[i]
		-- The final ACK need not resend the already-confirmed second sign.
		if previous then
			if row.closed == true or (phase == "found" and row.kind == "rare" and previous.phase == "second") then signal = previous.signal end
		end
		if not signal then return nil end
		local lead = type(row.lead) == "string" and #row.lead <= 96 and not row.lead:match("%c") and row.lead or nil
		seen[row.id] = true
		offer.cues[i] = { id = row.id, kind = row.kind, side = row.side, signal = signal,
			discovered = row.discovered, closed = row.closed == true, lead = row.discovered and lead or nil, phase = row.phase,
			hintSide = if row.hintSide == -1 or row.hintSide == 1 then row.hintSide else nil }
	end
	if current then
		if #offer.cues ~= #current.cues then return nil end
		for i, c in offer.cues do
			local before = current.cues[i]
			if c.id ~= before.id or c.kind ~= before.kind or c.side ~= before.side or (before.discovered and not c.discovered) or (before.closed and not c.closed)
				or (before.phase == "second" and c.phase == "first")
				or (c.signal ~= before.signal and (c.kind ~= "rare" or (c.phase ~= "second" and c.phase ~= "found") or before.phase == "second")) then return nil end
		end
	end
	return offer
end

local function readEntry(row, e)
	if type(e) ~= "table" or e.kind ~= row.kind then return nil end
	if row.kind == "shoal" then
		return type(e.school) == "table" and e.school.stage == "offer" and e.school or nil
	elseif row.kind == "ordinary" then
		return type(e.seaLifeCapture) == "table" and e.seaLifeCapture.status == "offered" and e.seaLifeCapture or nil
	end
	return type(e.rareObservation) == "table" and e.rareObservation.stage == 0 and e.rareObservation or nil
end

function Track.new(gui, folder, terrain, raw, request, native)
	local offer = readOffer(raw, nil)
	if not offer or offer.status ~= "search" or type(request) ~= "function" or type(native) ~= "table" or type(native.pathAhead) ~= "function" then return nil end
	local seaInk, cream = native.color(24, 43, 51), native.color(246, 228, 188)
	local silver, blue, dark = native.color(213, 231, 237), native.color(133, 195, 209), native.color(27, 49, 66)
	local scene = { done = false, active = false, busy = false, generation = 0 }
	local markers, buttons, near, status, tray = {}, {}, {}, nil, nil
	local start, lastUpdate
	local destroying
	local function clearMarkers(i)
		local old = markers[i]
		if not old then return end
		for _, beam in old.beams do beam:Destroy() end
		for _, anchor in old.anchors do anchor:Destroy() end
		markers[i] = nil
	end
	local function close(leave)
		if scene.done then return end
		scene.done = true
		scene.approachTarget, scene.approachId = nil, nil
		scene.generation += 1
		for i = 1, 2 do clearMarkers(i) end
		if destroying then destroying:Disconnect(); destroying = nil end
		if tray then tray:Destroy(); tray = nil end
		if leave then native.spawn(function() pcall(request, offer.id, "skip") end) end
	end
	scene.close = close
	destroying = folder.Destroying:Connect(function() close(true) end)

	local function drawStatus()
		for i, r in offer.cues do
			local b = buttons[i]
			if b then
				local side = if r.side < 0 then "왼쪽" else "오른쪽"
				b.Text = if r.closed then "사라진 흔적" elseif r.discovered then entryLabels[r.kind]
					else side .. " " .. labels[r.signal] .. (if near[r.id] then " 확인" else " 접근")
				b.BackgroundColor3 = if r.discovered then native.color(83, 65, 45) else seaInk
				b.Interactable = not (scene.busy or r.closed)
			end
		end
	end
	local function hint(row)
		if row.hintSide == -1 then return "동물학 단서 · 왼쪽 수면을 보세요." end
		if row.hintSide == 1 then return "동물학 단서 · 오른쪽 수면을 보세요." end
		return nil
	end
	local function send(action, row)
		if scene.done or scene.busy or row.closed then return end
		if (action == "choose" and not row.discovered) or (action == "discover" and not near[row.id]) then return end
		scene.busy = true
		scene.generation += 1
		local ticket = scene.generation
		drawStatus()
		native.delay(3, function()
			if scene.done or scene.generation ~= ticket or not scene.busy then return end
			scene.generation += 1
			scene.busy = false
			status.Text = "응답이 늦어요. 다시 확인할 수 있어요."
			drawStatus()
		end)
		native.spawn(function()
			local ok, response = pcall(request, offer.id, action, row.id)
			if scene.done or scene.generation ~= ticket then return end
			scene.busy = false
			local nextOffer = ok and type(response) == "table" and readOffer(response.fisheryTracks, offer)
			if nextOffer then
				if nextOffer.status == "selected" then
					local entry = action == "choose" and response.ok == true and readEntry(row, response.entry)
					if entry then scene.entry = { kind = row.kind, data = entry } end
					close(false)
					return
				elseif nextOffer.status == "skipped" then
					close(false)
					return
				end
				for i, following in nextOffer.cues do
					if following.signal ~= offer.cues[i].signal then near[following.id] = false end
				end
				offer = nextOffer
				local open = false
				for i, cue in offer.cues do
					if cue.closed then clearMarkers(i) else open = true end
				end
				if not open then close(true); return end
			end
			local latest
			for _, cue in offer.cues do if cue.id == row.id then latest = cue end end
			if latest and latest.closed then
				status.Text = "이 흔적은 사라졌어요. 남은 흔적을 확인하거나 지나가세요."
			elseif nextOffer and response.ok == true and latest then
				status.Text = if latest.discovered then latest.lead or "흔적을 확인했어요. 직접 선택하거나 지나갈 수 있어요."
					else hint(latest) or "다른 흔적이 보여요. 한 번 더 확인해 주세요."
			else
				-- Controls and visible wake stay available; no local success or mode is fabricated.
				status.Text = "흔적을 확인하지 못했어요. 다시 시도하거나 지나갈 수 있어요."
			end
			drawStatus()
		end)
	end
	local function controls()
		tray = native.instance("Frame")
		tray.Name = "VoyageWaterTrack"
		tray.AnchorPoint, tray.Position = native.v2(0.5, 0), native.ud2(0.5, 0, 0, 79)
		tray.Size, tray.BackgroundTransparency = native.ud2(0.94, 0, 0, 77), 1
		tray.Parent = gui
		local limit = native.instance("UISizeConstraint", tray)
		limit.MaxSize = native.v2(490, 77)
		status = native.instance("TextLabel", tray)
		status.Name, status.Size, status.BackgroundTransparency = "TrackHint", native.ud2(1, 0, 0, 29), 1
		status.TextColor3, status.TextStrokeTransparency, status.Font = cream, 0.24, native.bold
		status.TextSize, status.TextWrapped, status.ZIndex = 13, true, 12
		status.Text = "접근 버튼 또는 조타로 흔적에 다가간 뒤 확인하세요."
		for _, r in offer.cues do
			if hint(r) then status.Text = hint(r); break end
		end
		local count = #offer.cues + 1
		for i = 1, count do
			local index = i
			local b = native.instance("TextButton", tray)
			b.Name = if i == count then "TrackSkip" else "TrackCue" .. i
			b.Position, b.Size = native.ud2((i - 1) / count, 2, 0, 31), native.ud2(1 / count, -4, 0, 44)
			b.BackgroundColor3, b.BackgroundTransparency, b.BorderSizePixel = seaInk, 0.12, 0
			b.TextColor3, b.TextSize, b.TextWrapped, b.Font, b.ZIndex = cream, 13, true, native.bold, 12
			native.instance("UICorner", b).CornerRadius = native.ud(0, 6)
			if i == count then
				b.Text = "지나가기"
				b.Activated:Connect(function() close(true) end)
			else
				buttons[i] = b
				b.Activated:Connect(function()
					local r = offer.cues[index]
					if scene.done or scene.busy or r.closed then return end
					if not r.discovered and not near[r.id] then
						scene.approachId = r.id
						scene.approachTarget = r.side * (12 + (index - 1) * 4 + (if r.phase == "second" then 2 else 0)) / 22
						status.Text = "흔적 쪽으로 조타 중 · 확인 버튼이 뜨면 누르세요."
						return
					end
					scene.approachId, scene.approachTarget = nil, nil
					send(if r.discovered then "choose" else "discover", r)
				end)
			end
		end
		drawStatus()
	end
	local function marker(i, signal, distance)
		local existing = markers[i]
		if existing and existing.signal == signal then return existing end
		clearMarkers(i)
		local shape = signs[signal]
		local item = { signal = signal, anchors = {}, beams = {}, visible = nil, startDistance = distance, startTime = os.clock() }
		markers[i] = item
		for _ = 1, #shape do
			local a = native.instance("Attachment", terrain)
			a.Name = "VoyageTrackWater"
			table.insert(item.anchors, a)
		end
		for _, edge in shape.edges do
			local b = native.instance("Beam", folder)
			b.Name, b.Attachment0, b.Attachment1 = "VoyageTrackWake", item.anchors[edge[1]], item.anchors[edge[2]]
			b.Width0, b.Width1, b.FaceCamera = shape.width, shape.width * 0.56, true
			local submerged = signal == "shadow" or signal == "shadow_turn"
			b.LightEmission = if submerged then 0 else 0.24
			b.Color = native.colors(if submerged then dark elseif signal == "v_wake" then blue else silver)
			b.Transparency = native.numbers(if submerged then 0.34 else 0.13)
			b.Enabled = false
			table.insert(item.beams, b)
		end
		return item
	end
	function scene:step(deployed, automatic, shipPosition, distance, waterline)
		if self.done then return end
		if automatic or not (folder.Parent and gui.Parent) then close(true); return end
		if offer.expiresAt and native.serverTime() >= offer.expiresAt then close(true); return end
		if not deployed then return end
		local now = os.clock()
		if not self.active then
			self.active = true
			start, lastUpdate = now, -math.huge
			controls()
		end
		if now - lastUpdate < 0.048 then return end
		lastUpdate = now
		local t, still, refresh = now - start, native.reduced(), false
		for i, row in offer.cues do
			if row.closed then continue end
			local item = marker(i, row.signal, distance)
			local phase = t + i * 0.48
			local drift = if still then 0 elseif row.signal == "split" then 3 * math.sin(phase * 1.35) else 1.5 * math.sin(phase * 0.9)
			local dip = not still and row.signal == "v_wake" and (phase % 3.8) > 2.9
			-- The ship holds course progress while inspecting a wake. Let the distant water indication
			-- naturally approach alongside it; the lateral and physical distance checks still gate confirmation.
			local lead = math.max(24, 68 + (i - 1) * 9 - math.max((distance - item.startDistance) * 0.40, (now - item.startTime) * 12))
			local center, forward = native.pathAhead(lead)
			local right = native.v3(-forward.Z, 0, forward.X)
			-- Stay inside the existing ±22-stud helm band; never derive the wake from the player's lateral movement.
			local across = row.side * (12 + (i - 1) * 4 + (if row.phase == "second" then 2 else 0)) + drift
			local root = native.v3(center.X, waterline + 0.46, center.Z) + right * across
			local gapX, gapZ = root.X - shipPosition.X, root.Z - shipPosition.Z
			local closeEnough = not dip and lead <= 57 and gapX * gapX + gapZ * gapZ <= 58 * 58
				and math.abs(gapX * right.X + gapZ * right.Z) <= 8
			if near[row.id] ~= closeEnough then near[row.id], refresh = closeEnough, true end
			if closeEnough and self.approachId == row.id then
				self.approachId, self.approachTarget = nil, nil
				status.Text = "흔적에 가까워졌어요. 확인한 뒤 조업 대상을 선택하세요."
			end
			-- A split shoal wheels around its central wake; the small V only dips and returns.
			local swing = if not still and row.signal == "split" then 0.44 * math.sin(phase * 1.08) else 0
			local wakeFwd = forward * math.cos(swing) + right * math.sin(swing)
			local wakeRight = right * math.cos(swing) - forward * math.sin(swing)
			for j, point in signs[row.signal] do
				if type(j) == "number" then
					item.anchors[j].WorldPosition = root + wakeRight * point[1] + native.v3(0, point[2], 0) + wakeFwd * point[3]
				end
			end
			if item.visible ~= (not dip) then
				item.visible = not dip
				for _, beam in item.beams do beam.Enabled = item.visible end
			end
		end
		if refresh then drawStatus() end
	end
	return scene
end

return Track
