--!nonstrict
-- 파일명: VoyageScene.luau
-- 항해 장면 (3D 바다). 항구에서 멀리 떨어진 빈 공간에 바다를 만들고,
-- 내 배가 항로(위도·경도 점들)를 따라 실제로 달린다. 카메라가 배를 돌며 비춘다.
-- 낮에서 해질녘으로 시간이 흐르고, 구름·갈매기·물보라가 따라온다. 화면을 누르면 건너뛴다.

local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local VoyageScene = {}
local MobileUI = require(script.Parent:WaitForChild("MobileUI"))
local Voyage = require(script.Parent:WaitForChild("Voyage"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local HelmPhys = require(script.Parent:WaitForChild("Helm"))
local Rings = require(script.Parent:WaitForChild("Rings"))
local Pose = require(script.Parent:WaitForChild("Pose"))

local ORIGIN = Vector3.new(0, 0, 20000) -- 항구와 겹치지 않는 먼 곳
local SPEED = 70 -- 스터드/초

local function part(parent, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- 항로를 월드 좌표 점들로 바꾼다. 전체 길이가 time*SPEED 가 되도록 늘리거나 줄인다.
local function worldPath(path, length)
	local pts = {}
	if type(path) == "table" and #path >= 2 then
		local lat0 = path[1][1]
		local k = math.cos(math.rad(lat0))
		for _, p in path do
			-- 동쪽 = +X, 북쪽 = -Z
			table.insert(pts, Vector3.new((p[2] - path[1][2]) * k, 0, -(p[1] - path[1][1])))
		end
	else
		pts = { Vector3.zero, Vector3.new(1, 0, -0.2) }
	end
	local total = 0
	for i = 2, #pts do
		total += (pts[i] - pts[i - 1]).Magnitude
	end
	if total < 1e-6 then
		pts = { Vector3.zero, Vector3.new(1, 0, 0) }
		total = 1
	end
	local scale = length / total
	local cum = { 0 }
	for i = 1, #pts do
		pts[i] = ORIGIN + pts[i] * scale
		if i > 1 then
			cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude
		end
	end
	return pts, cum, cum[#cum]
end

local function positionAt(pts, cum, d)
	for i = 1, #pts - 1 do
		if d <= cum[i + 1] or i == #pts - 1 then
			local seg = cum[i + 1] - cum[i]
			local f = if seg > 0 then math.clamp((d - cum[i]) / seg, 0, 1) else 1
			local dir = (pts[i + 1] - pts[i])
			return pts[i]:Lerp(pts[i + 1], f), dir.Unit
		end
	end
	return pts[#pts], Vector3.new(1, 0, 0)
end

local function yawOf(dir)
	-- 뱃머리는 모델의 +X 쪽
	return math.atan2(-dir.Z, dir.X)
end

-- 항해 사건 소품과 수생 관절의 프레임 갱신. 긴 play 함수의 레지스터를 분리한다.
local function updateEventProps(props, pos, fwd, right, yaw, k, total, t, ek, active, near, eventCenter)
	for _, pr in props do
		if pr.schoolWhale then continue end -- driven by the actual school clock below
		if pr.always then
			-- [해역 배경] 항해 내내 앞에서 다가와 옆으로 지나가고, 지나가면 다시 앞에서 나타난다.
			local front = ((pr.loop - k * total * 0.35) % 1700) - 520
			local p = pos + fwd * front + right * pr.side
			pr.m:PivotTo(CFrame.new(p.X, pr.y, p.Z) * CFrame.Angles(0, yaw + pr.yaw, 0))
			continue
		end
		local target = pr.follow or pr
		local front = (eventCenter - k) * total * target.along
		local p = pos + fwd * front + right * target.side
		-- 고래 부상·잠수와 분수의 시간을 동일 사건 진행률로 맞춘다.
		local surface = if active then math.sin(ek * math.pi) ^ 0.7 else 0
		if pr.spray then
			local enabled = active and (not pr.whaleSpray or (ek > 0.34 and ek < 0.62))
			if pr.spray.Enabled ~= enabled then pr.spray.Enabled = enabled end
		end
		if near then
			local y = pr.y + math.sin(t * 1.4 + target.side) * 0.3
			local pitch = 0
			if pr.legendMotion then
				local dt = math.clamp(t - (pr.legendLast or t), 0, 0.1)
				pr.legendLast = t
				if active then
					if not pr.legendStarted then
						pr.legendMotion.play("surfacerise", 1, true)
						pr.legendStarted = true
					elseif pr.legendMotion.done then
						pr.legendMotion.play("idle", 1, false)
					end
					pr.legendMotion.step(dt)
					y -= pr.legendDepth * (1 - surface)
				else
					if pr.legendStarted and not pr.legendEnding then
						pr.legendMotion.play("dissolve", 1, true)
						pr.legendEnding = true
					end
					pr.legendMotion.step(dt)
					y -= pr.legendDepth
				end
			end
			if pr.swimDepth then
				y -= pr.swimDepth * (1 - surface)
				pitch = if active then math.cos(ek * math.pi) * 0.12 else 0
				-- 고래는 수평 좌우 흔들림 대신 꼬리의 상하 진행파로 추진한다.
				-- 부상/잠수 양끝에서 기준 자세로 이어지고 원본 메시·텍스처는 그대로 둔다.
				for _, joint in pr.swimJoints or {} do
					local angle = math.sin(t * 2.6 - joint.phase) * joint.amplitude * surface
					joint.bone.Transform = joint.rest * CFrame.fromAxisAngle(joint.axis, angle)
				end
			end
			pr.m:PivotTo(CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, yaw + pr.yaw, 0) * CFrame.fromAxisAngle(pr.swimPitchAxis or Vector3.xAxis, pitch))
		else
			pr.m:PivotTo(CFrame.new(p.X, -500, p.Z))
		end
	end
end

-- Manual school: actual existing steering selects a lead lane. The server
-- owns the clock, net and catch; this controller only displays them.
local function schoolControls(gui, offer, send)
	local panel = Instance.new("Frame")
	panel.Name = "VoyageSchoolControls"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.fromScale(0.5, 0.32)
	panel.Size = UDim2.new(0.88, 0, 0, 108)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	panel.Parent = gui
	local bound = Instance.new("UISizeConstraint", panel)
	bound.MaxSize = Vector2.new(450, 108)
	local cap = Instance.new("TextLabel")
	cap.Name = "SchoolSignal"
	cap.BackgroundTransparency = 1
	cap.Size = UDim2.new(1, 0, 0, 34)
	cap.TextWrapped = true
	cap.TextColor3 = Color3.fromRGB(255, 237, 194)
	cap.TextStrokeTransparency = 0.1
	cap.Font = Enum.Font.GothamBold
	cap.TextSize = 14
	cap.ZIndex = 12
	cap.Parent = panel
	-- Keep server acknowledgements visible even while the next action is available.
	local receipt = Instance.new("TextLabel")
	receipt.Name = "SchoolReceipt"
	receipt.Position = UDim2.new(0, 0, 0, 81)
	receipt.Size = UDim2.new(1, 0, 0, 27)
	receipt.BackgroundTransparency = 1
	receipt.TextColor3 = Color3.fromRGB(255, 232, 167)
	receipt.TextStrokeTransparency = 0.15
	receipt.Font = Enum.Font.GothamBold
	receipt.TextSize = 12
	receipt.TextWrapped = true
	receipt.ZIndex = 12
	receipt.Parent = panel
	local function button(name, x, w)
		local b = Instance.new("TextButton")
		b.Name, b.Position, b.Size = name, UDim2.new(x, 0, 0, 35), UDim2.new(w, -4, 0, 44)
		b.BackgroundColor3 = Color3.fromRGB(29, 47, 55)
		b.TextColor3 = Color3.fromRGB(255, 237, 194)
		b.BorderSizePixel, b.TextSize = 0, 13
		b.TextWrapped, b.Font, b.ZIndex = true, Enum.Font.GothamBold, 12
		b.Parent = panel
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		return b
	end
	local action, leave = button("SchoolAction", 0, 0.66), button("SchoolLeave", 0.67, 0.33)
	local cargo = if offer.cargoChoice == true then button("SchoolCargo", 0.33, 0.34) else nil
	if cargo then cargo.Text, cargo.Visible = "생선 적재", false end
	local control = { status = offer, busy = false, stopped = false }
	-- A tap requests only a local steering target, never a fishing action or reward.
	function control:selectSteerSide(direction)
		if self.status.manualOnly and self.status.stage == "active" and self.seenAt
			and not (self.stopped or self.silent or self.finishUntil or self.timedOut)
			and workspace:GetServerTimeNow() < self.status.untilTime then
			self.steerSide = direction
		end
	end
	local lane, intent, side, pace
	local function finish(confirmed, message)
		if not offer.manualOnly or control.silent then control.stopped = true; return end
		control.finishUntil = os.clock() + 3.5
		control.finishConfirmed, control.finishMessage = confirmed, message
	end
	local function request(verb, chosen, speed, use, netId)
		if control.busy or control.stopped or control.finishUntil or not gui.Parent
			or os.clock() < (control.retryAt or 0) then return end
		if verb == "leave" then control.steerSide = nil end
		control.busy = true
		control.sent = (control.sent or 0) + 1
		local sent = control.sent
		task.delay(3, function()
			if not gui.Parent or sent ~= control.sent or not control.busy then return end
			control.busy = false
			control.note, control.noteUntil = "응답이 늦어요. 기존 그물을 다시 확인할 수 있어요.", os.clock() + 3
			if verb == "leave" then finish(false, "종료 응답 미확인") end
		end)
		task.spawn(function()
			local ok, result = pcall(send, offer.id, verb, chosen, speed, use, netId)
			if not gui.Parent or sent ~= control.sent then return end
			control.busy = false
			if ok and result then
				local fresh = result.school
				if fresh and fresh.id == offer.id then control.status = fresh end
				control.note = result.message
				control.noteUntil = os.clock() + 3
				if fresh and fresh.id == offer.id and fresh.stage == "done" then
					finish(true, result.message)
				elseif verb == "leave" and not offer.manualOnly then
					control.stopped = true
				elseif result.ok ~= true then
					if verb == "leave" then
						finish(false, result.message or "종료 응답 미확인")
					else
						control.retryAt = os.clock() + 0.6
					end
				elseif verb == "leave" then
					finish(false, "최종 회수 상태 미확인")
				end
			elseif verb == "leave" then
				finish(false, "종료 응답 미확인") -- normal sail exit retries the same bound offer
			else
				control.note, control.noteUntil = "응답이 늦어요. 다시 시도하거나 조업을 끝낼 수 있어요.", os.clock() + 3
			end
		end)
	end
	action.Activated:Connect(function()
		if intent then
			local r = control.status
			request(intent, side, pace, if intent == "begin" and cargo then "supply" else nil,
				if intent == "recall" and (r.use == "cargo" or r.manualOnly) then r.netId else nil)
		end
	end)
	if cargo then
		cargo.Activated:Connect(function()
			if cargo.Visible and cargo.Interactable and control.status.stage == "offer" then request("begin", nil, nil, "cargo") end
		end)
	end
	leave.Activated:Connect(function() request("leave") end)
	function control:step(active, automatic, steer)
		if self.stopped then panel.Visible = false; return false end
		if automatic then
			self.silent = true
			panel.Visible = false
			request("leave")
			return false
		end
		if self.finishUntil then
			if os.clock() >= self.finishUntil then self.stopped = true; panel.Visible = false; return false end
			local kind = if self.status.use == "cargo" then "적재 생선" else "확보 보급품"
			cap.Text = if self.finishConfirmed then
				(if self.status.saved > 0 then "조업 완료" elseif self.timedOut then "시간 종료 · 회수한 그물 없음" else "조업 종료 · 회수한 그물 없음")
				else "조업 종료 · 최종 결과 확인 못함"
			receipt.Text = if self.finishConfirmed then string.format("%s %d", kind, self.status.saved or 0)
				else string.format("%s · 마지막 확인 %s %d", self.finishMessage or "최종 응답 미확인", kind, self.status.saved or 0)
			action.Text, action.Interactable, leave.Interactable = "항로 복귀 중", false, false
			if cargo then cargo.Visible = false end
			panel.Visible = true
			return true
		end
		if active and not self.seenAt then self.seenAt = os.clock() end
		local r = self.status
		local now = workspace:GetServerTimeNow()
		if not self.seenAt then return false end
		if r.stage == "done" or (r.stage == "active" and now >= r.untilTime)
			or (r.stage == "offer" and os.clock() - self.seenAt > (if r.manualOnly then 20 else 8)) then
			if r.manualOnly then self.timedOut = r.stage ~= "done" end
			request("leave")
			if r.manualOnly then
				cap.Text = "조업 시간 종료 · 실제 회수 기록 확인 중"
				receipt.Text = if self.note and os.clock() < (self.noteUntil or 0) then self.note else "서버 응답 대기"
				action.Interactable, leave.Interactable = false, false
				if cargo then cargo.Interactable = false end
				panel.Visible = true
				return true
			end
			panel.Visible = false
			return false
		end
		lane = if steer < -0.42 then -1 elseif steer > 0.42 then 1 else nil
		intent, side, pace = nil, nil, nil
		leave.Text = if r.stage == "offer" then (if r.manualOnly then "보상 없이 건너뛰기" else "선원에게 맡기기") else "조업 끝내기"
		local signal
		local storage = if r.use == "cargo" then "적재 생선" else "확보 보급품"
		if cargo then
			cargo.Visible = r.stage == "offer"
			cargo.Interactable = cargo.Visible and not self.busy
			action.Size = UDim2.new(if cargo.Visible then 0.33 else 0.66, -4, 0, 44)
		end
		if r.stage == "offer" then
			signal = if r.manualOnly then "생계 조업 · 직접 그물을 회수해야 보급품을 얻어요" elseif cargo then "어군 발견 · 회수한 그물은 한 가지 용도로만 써요" else "어군 발견 · 앞질러 두 갈래로 몰아 보세요"
			intent, action.Text = "begin", if cargo then "보급 조업" else "직접 조업"
		elseif now >= r.dive and now < r.recover and not (r.manualOnly and r.net == "small") then
			signal = if r.tookLarge then "고래가 물속으로 잠겼어요. 회수한 그물은 안전해요." else "고래가 회수하지 못한 큰 떼를 삼켰어요!"
			action.Text = "잠수 경고"
		elseif r.net and not (r.net == "large" and now >= r.dive) then
			-- During the livelihood dive the server drops only the large net. Keep a valid small net actionable.
			signal = if r.manualOnly and r.net == "small" and now >= r.dive and now < r.recover then "고래가 잠수 중이에요. 작은 떼의 그물은 회수할 수 있어요."
				elseif now >= r.spout and now < r.dive then "고래가 물을 뿜어요! 잠수 전에 그물을 회수하세요"
				else (if r.use == "cargo" then "그물을 회수하면 생선을 화물칸에 실어요" else "그물을 배로 끌어올려야 보급품으로 확보돼요")
			intent, action.Text = if now >= r.netReady then "recall" else nil, "그물 회수"
		elseif now >= r.recover then
			local target = -r.largeSide
			signal = (if target < 0 then "왼쪽" else "오른쪽") .. " · 살아남은 떼에 그물을 한 번 더 던질 수 있어요"
			if r.survivorUsed or (r.use == "cargo" and r.cargoRemaining == 0) then
				signal = string.format("조업 완료 · %s %d", storage, r.saved)
				intent, action.Text = "leave", "길을 계속 갑니다"
			else
				intent, side, action.Text = if lane == target then "cast" else nil, target, "남은 떼에 그물"
			end
		elseif r.primaryUsed then
			signal = string.format("회수 완료 · %s %d. 고래가 지나가면 남은 떼를 볼 수 있어요", storage, r.saved)
			action.Text = "남은 떼 기다리기"
		elseif r.target then
			signal = if now >= r.spout then "고래가 물을 뿜어요! 잠수 전에 회수하세요" else "어군의 진행 방향 앞 길목에서 기다리세요"
			local reached = lane == r.target and now >= r.readyAt
			intent, side, action.Text = if reached then "cast" else nil, r.target, "그물 던지기"
		else
			local big = if r.largeSide < 0 then "왼쪽" else "오른쪽"
			local small = if r.largeSide > 0 then "왼쪽" else "오른쪽"
			signal = if r.manualOnly then big .. " 큰 떼 / " .. small .. " 작은 떼 · 화면을 누른 채 좌우로 밀어 조타해요."
				else big .. " 큰 떼: 가속 · " .. small .. " 작은 떼: 서행. 먼저 원하는 쪽으로 조타하세요."
			local large = lane == r.largeSide
			if lane then intent, side, pace = "lead", lane, if large then "fast" else "steady" end
			action.Text = if lane then (if large then "가속해 큰 떼 앞막기" else "서행해 작은 떼 앞막기") else "양쪽 중 한 곳으로 조타"
			if now >= r.spout then signal = "고래 물기둥! " .. signal end
		end
		cap.Text = signal
		local remaining = if r.stage == "active" then math.max(0, math.ceil(r.untilTime - now)) else nil
		local countdown = if remaining then string.format("남은 %d초 · ", remaining) else ""
		local ack = if self.busy then "서버 확인 중" elseif self.note and os.clock() < (self.noteUntil or 0) then self.note
			else string.format("%s %d", storage, r.saved or 0)
		receipt.Text = countdown .. ack
		action.Interactable = not self.busy and intent ~= nil
		action.TextTransparency = if action.Interactable then 0 else 0.38
		leave.Interactable = not self.busy
		panel.Visible = true
		return true
	end
	return control
end

-- 해역별 날씨 표현. 확률은 연출용이며 항해 예보·사건 판정은 서버에서 정한다.
local SEA_WEATHER = {
	clear = { name = "맑음", fog = Color3.fromRGB(176, 205, 232), sea = Color3.fromRGB(28, 88, 140), visibility = 2600, rock = 0 },
	mist = { name = "해무", fog = Color3.fromRGB(199, 214, 219), sea = Color3.fromRGB(71, 104, 117), visibility = 175, rock = 0.12 },
	haze = { name = "건조 연무", fog = Color3.fromRGB(225, 180, 125), sea = Color3.fromRGB(61, 98, 111), visibility = 670, rock = 0.18 },
	shower = { name = "햇빛 속 소나기", kind = "rain", rate = 110, fog = Color3.fromRGB(173, 199, 216), sea = Color3.fromRGB(47, 102, 126), visibility = 950, rock = 0.22 },
	monsoon = { name = "계절풍 폭우", kind = "rain", rate = 200, fog = Color3.fromRGB(99, 128, 131), sea = Color3.fromRGB(23, 73, 82), visibility = 340, rock = 0.68 },
	storm = { name = "뇌우", kind = "rain", rate = 235, fog = Color3.fromRGB(80, 91, 116), sea = Color3.fromRGB(20, 44, 66), visibility = 260, rock = 1, thunder = true },
	hail = { name = "우박 돌풍", kind = "hail", rate = 140, fog = Color3.fromRGB(133, 155, 184), sea = Color3.fromRGB(38, 64, 93), visibility = 510, rock = 0.72, thunder = true },
	snow = { name = "눈보라", kind = "snow", rate = 120, fog = Color3.fromRGB(219, 231, 240), sea = Color3.fromRGB(62, 94, 120), visibility = 185, rock = 0.42 },
}

local SEASON_LIGHT = {
	{ name = "겨울", tint = Color3.fromRGB(216, 231, 252), rays = 0.05, brightness = -0.025, sea = Color3.fromRGB(35, 76, 111) },
	{ name = "봄", tint = Color3.fromRGB(235, 251, 235), rays = 0.13, brightness = 0.015, sea = Color3.fromRGB(35, 111, 129) },
	{ name = "여름", tint = Color3.fromRGB(255, 234, 194), rays = 0.27, brightness = 0.065, sea = Color3.fromRGB(31, 110, 151) },
	{ name = "가을", tint = Color3.fromRGB(255, 220, 178), rays = 0.12, brightness = 0.01, sea = Color3.fromRGB(38, 88, 113) },
}

local function weatherAt(path, cum, total, progress, day, rng)
	local lat, lon = 0, 0
	if type(path) == "table" and #path == #cum then
		local distance = total * progress
		for i = 1, #cum - 1 do
			if distance <= cum[i + 1] then
				local alpha = (distance - cum[i]) / math.max(0.001, cum[i + 1] - cum[i])
				lat = path[i][1] + (path[i + 1][1] - path[i][1]) * alpha
				local deltaLon = (path[i + 1][2] - path[i][2] + 180) % 360 - 180
				lon = (path[i][2] + deltaLon * alpha + 180) % 360 - 180
				break
			end
		end
	end
	local season = Voyage.season(day or 0, lat)
	local latitude = math.abs(lat)
	local region, choices
	if latitude >= 48 then
		region = if lat >= 0 then "북쪽 냉해역" else "남쪽 냉해역"
		choices = if season == 1 then { "snow", "snow", "hail", "mist", "clear" } else { "mist", "mist", "hail", "shower", "clear" }
	elseif lat < -37 then
		region = "남반구 서풍대"
		choices = if season == 1 then { "storm", "hail", "snow", "mist", "clear" } else { "storm", "hail", "shower", "clear" }
	elseif lon >= 35 and lon <= 125 and latitude < 29 then
		region = "인도양·아시아 계절풍 해역"
		choices = if season == 3 or season == 4 then { "monsoon", "monsoon", "storm", "shower", "clear" } else { "clear", "haze", "shower", "monsoon" }
	elseif latitude < 25 and lon > -100 and lon < -50 then
		region = "카리브·열대 서대서양"
		choices = { "shower", "shower", "clear", "clear", "storm" }
	elseif latitude < 30 and lon >= -30 and lon <= 25 then
		region = "동대서양 무역풍 해역"
		choices = { "haze", "haze", "clear", "shower" }
	elseif latitude < 27 then
		region = "열대 외해"
		choices = { "shower", "clear", "clear", "storm" }
	else
		region = "온대 해역"
		choices = if season == 1 then { "hail", "mist", "storm", "clear" }
			elseif season == 3 then { "clear", "clear", "shower", "storm" }
			else { "mist", "shower", "storm", "clear" }
	end
	return region, SEASON_LIGHT[season], SEA_WEATHER[choices[rng:NextInteger(1, #choices)]]
end

-- A verified server offer can use the existing route camera and its registered native models.
-- Non-participating/automatic voyages remain the standard scene.
local function playSeaLifeCapture(info, gui, folder, anchor, stillHere, offer)
	local ready, capture = pcall(function() return require(script.Parent:WaitForChild("SeaLifeCaptureHud", 2)) end)
	if not ready then return end
	local assetsOk, assets = pcall(function() return require(script.Parent:WaitForChild("AssetIds", 2)) end)
	if not assetsOk or not stillHere() then return end
	local ok, hud = pcall(capture.mount, {
		Instance = Instance, UDim2 = UDim2, Vector2 = Vector2, Color3 = Color3, UDim = UDim,
		Enum = Enum, CFrame = CFrame, Vector3 = Vector3, task = task,
	}, {
		gui = gui, scene = folder, assets = assets, place = info.place,
		request = info.seaLifeCaptureAction, render = RunService.RenderStepped,
		anchor = function() return anchor end,
	}, offer)
	if not ok or not hud then return end
	local camera = workspace.CurrentCamera
	local oldCamera = camera and camera.CFrame
	local aimed = CFrame.lookAt(anchor.Position - anchor.LookVector * 54 + anchor.RightVector * 16 + Vector3.new(0, 28, 0),
		anchor.Position + anchor.LookVector * 32 + Vector3.new(0, 5, 0))
	local started = os.clock()
	local played, err = pcall(function()
		while stillHere() and not hud.isClosed() and os.clock() - started < 55 do
			local dt = RunService.Heartbeat:Wait()
			if stillHere() and camera and camera == workspace.CurrentCamera then
				camera.CFrame = camera.CFrame:Lerp(aimed, 1 - math.exp(-dt * 4))
			end
		end
	end)
	hud.close("voyage_resume")
	if camera and oldCamera and camera == workspace.CurrentCamera then camera.CFrame = oldCamera end
	if not played then warn("[VoyageScene] sea life capture skipped:", err) end
end

-- No added setup locals: the existing frame forwards an unconsumed offer exactly once.
local function takeSeaLifeOffer(info, gui, folder, pos, dir, waterline, manual, stillHere)
	local offer = info.seaLifeCapture
	info.seaLifeCapture = nil
	if not manual or type(offer) ~= "table" or offer.status ~= "offered"
		or type(info.seaLifeCaptureAction) ~= "function" or not stillHere() then return end
	local start = Vector3.new(pos.X, waterline, pos.Z)
	local facing = Vector3.new(dir.X, 0, dir.Z)
	if facing.Magnitude <= 0.01 then return end
	playSeaLifeCapture(info, gui, folder, CFrame.lookAt(start, start + facing), stillHere, offer)
end

-- info: { shipId, steam, days, path, fromName, toName, makeShip, event = { kind, won } }
function VoyageScene.play(info)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	-- [수동 항해 시간 2배 · 2026-11-29 오너: "수동항해 시간 늘려 2배로"] 바람 고리 항해·직접 조종일 때만
	-- 항로 길이(=걸리는 시간)를 두 배로. 자동 항해·첫 출항 연출은 그대로.
	local manualLength = if (info.rings == true or info.helm == true) and not info.intro then 2 else 1
	local duration = math.clamp(12 + info.days * 1.1, 16, 32) * manualLength
	local pts, cum, total = worldPath(info.path, duration * SPEED * (if info.steam then 1.25 else 1))
	local speedNow = total / duration
	local ev = info.event or { kind = "none" }
	if ev.kind == "tailwind" then
		speedNow *= 1.25
	elseif ev.kind == "calm" then
		speedNow *= 0.8
	end

	local folder = Instance.new("Folder")
	folder.Name = "VoyageScene"
	folder.Parent = workspace

	-- 화면 UI
	local gui = Instance.new("ScreenGui")
	gui.Name = "VoyageHud"
	gui.DisplayOrder = 30
	gui.IgnoreGuiInset = true
	if not info.intro then gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local skip = Instance.new("TextButton")
	skip.Size = UDim2.fromScale(1, 1)
	skip.BackgroundTransparency = 1
	skip.Text = ""
	skip.ZIndex = 1
	skip.Parent = gui
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 32)
	title.Size = UDim2.new(0.75, 0, 0, 22)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Text = string.format("%s  →  %s", info.fromName, info.toName)
	title.ZIndex = 2
	title.Parent = gui
	local brass = Color3.fromRGB(227, 185, 100)
	local seaInk = Color3.fromRGB(14, 28, 37)
	local cream = Color3.fromRGB(255, 239, 205)
	local function nauticalEdge(obj, radius, transparency)
		local border = Instance.new("UIStroke")
		border.ApplyStrokeMode, border.Color, border.Thickness, border.Transparency = Enum.ApplyStrokeMode.Border, brass, 1, transparency
		border.Parent = obj
		local c = Instance.new("UICorner")
		c.CornerRadius, c.Parent = UDim.new(0, radius), obj
	end
	local dayLabel = title:Clone()
	dayLabel.Position = UDim2.new(0.5, 0, 0, 54)
	dayLabel.Size = UDim2.new(0.8, 0, 0, 18)
	dayLabel.TextSize = 16
	dayLabel.TextScaled = true
	local dayTextLimit = Instance.new("UITextSizeConstraint")
	dayTextLimit.MinTextSize = 11
	dayTextLimit.MaxTextSize = 13
	dayTextLimit.Parent = dayLabel
	dayLabel.Font = Enum.Font.Gotham
	dayLabel.Parent = gui
	local barBack = Instance.new("Frame")
	barBack.Position = UDim2.new(0.1, 0, 1, -44)
	barBack.Size = UDim2.new(0.8, 0, 0, 6)
	barBack.BackgroundColor3 = Color3.fromRGB(20, 50, 80)
	barBack.BackgroundTransparency = 0.3
	barBack.BorderSizePixel = 0
	barBack.ZIndex = 2
	barBack.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(224, 170, 69)
	bar.BorderSizePixel = 0
	bar.ZIndex = 3
	bar.Parent = barBack
	if not info.intro then
		-- 상단 항해 장부. 배·바람 고리·좌우 시야는 그대로 드러난다.
		local route = Instance.new("Frame")
		route.Name, route.AnchorPoint = "VoyageRouteHud", Vector2.new(0.5, 0)
		route.Position, route.Size = UDim2.new(0.5, 0, 0, 9), UDim2.new(0.88, 0, 0, 62)
		route.BorderSizePixel, route.BackgroundColor3, route.BackgroundTransparency = 0, seaInk, 0.18
		route.ZIndex, route.Parent = 2, gui
		local width = Instance.new("UISizeConstraint")
		width.MaxSize, width.Parent = Vector2.new(520, 62), route
		nauticalEdge(route, 6, 0.25)
		title.ZIndex, title.Parent = 3, route
		title.Position, title.Size = UDim2.new(0.5, 0, 0, 4), UDim2.new(1, -20, 0, 25)
		title.TextColor3, title.TextSize, title.TextStrokeTransparency = cream, 19, 0.75
		dayLabel.ZIndex, dayLabel.Parent = 3, route
		dayLabel.Position, dayLabel.Size = UDim2.new(0.5, 0, 0, 30), UDim2.new(1, -20, 0, 18)
		dayLabel.TextColor3, dayLabel.TextStrokeTransparency = cream, 0.8
		barBack.ZIndex, barBack.Parent = 3, route
		barBack.Position, barBack.Size = UDim2.new(0, 12, 1, -10), UDim2.new(1, -24, 0, 4)
		barBack.BackgroundColor3, barBack.BackgroundTransparency = Color3.fromRGB(84, 98, 100), 0.18
		bar.ZIndex, bar.BackgroundColor3 = 4, brass
	end
	local hint = title:Clone()
	hint.Position = UDim2.new(0.5, 0, 1, -32)
	hint.Size = UDim2.new(1, -24, 0, 26)
	hint.TextSize = 12
	hint.TextWrapped = true
	hint.TextTruncate = Enum.TextTruncate.None
	hint.Font = Enum.Font.Gotham
	hint.Text = "화면을 누르면 건너뛰어요"
	hint.Parent = gui
	if not info.intro then hint.TextColor3, hint.TextStrokeTransparency = cream, 0.15 end
	local fade = Instance.new("Frame")
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BorderSizePixel = 0
	fade.ZIndex = 10
	fade.Parent = gui
	local skipped = false
	skip.Activated:Connect(function()
		skipped = true
	end)

	-- 직접 항해: 바람 띠 안에 배를 두면 점수가 오른다 (A/D·←/→ 또는 화면 버튼). 화면 도형만 쓴다.
	local manual = info.rings == true and not info.intro
	local lat, latV = 0, 0
	local helmConns = {}
	local held = { l = false, r = false }
	local dragTarget = nil -- 막대를 손가락으로 끌 때 가고 싶은 위치(-1~1)
	local bandFrame, bandMark, shipMark, scoreLabel
	local LATSCALE = 22
	local ringList, ringParts, nextRing = {}, {}, 1
	local itemList: { any }, itemParts, nextItem = {}, {}, 1
	local currentList: { any }, currentStrips, curState = {}, {}, nil
	local shakeAmp, fovBoost = 0, 0
	local goShown, resultShown = false, false
	local bankRoll, lastSteerDir, lastWhoosh, lastAmbLevel = 0, 0, 0, -1
	local crewRm, crewHeal = 1, 0
	local firstVisitFlag = info.firstVisit == true
	local ringPopup = function(_text: string, _color: Color3) end
	local redFlash = function() end
	local burstAt = function(_pos: Vector3, _color: Color3, _count: number) end
	local ringPulse = {}
	local s_speedLines = nil
	local s_comboGlow = nil
	local sideBtns = {}
	local s_guide = nil
	local tally = Rings.newTally()
	local autoRing = false -- 직접 항해 중 언제든 자동으로 바꿀 수 있다(처음 가는 항구는 제외)
	if manual then
		skip.Visible = false
		hint.Text = if UserInputService.TouchEnabled then "좌우 버튼 또는 조타 막대 · 금빛 바람 고리를 통과하세요" else "A·D / ←·→ · 금빛 바람 고리를 통과하세요"
		local track = Instance.new("Frame")
		track.AnchorPoint = Vector2.new(0.5, 1)
		track.Name = "VoyageRingTrack"
		track.Position = UDim2.new(0.5, 0, 1, -34)
		track.Size = UDim2.new(1, -172, 0, math.max(48, MobileUI.TouchMin))
		do
			local limit = Instance.new("UISizeConstraint")
			limit.MaxSize = Vector2.new(430, math.max(48, MobileUI.TouchMin))
			limit.Parent = track
		end
		track.BackgroundColor3 = seaInk
		track.BackgroundTransparency = 0.25
		track.BorderSizePixel = 0
		track.ZIndex = 5
		track.Parent = gui
		nauticalEdge(track, 7, 0.35)
		-- 모바일: 막대를 손가락으로 끌면 배가 그쪽으로 향한다 (스틱 대신)
		track.Active = true
		local function dragTo(x)
			local rel = (x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1)
			dragTarget = math.clamp((rel - 0.5) / 0.45, -1, 1)
		end
		local dragInput: InputObject? = nil
		track.InputBegan:Connect(function(input)
			if not dragInput and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
				dragInput = input
				dragTo(input.Position.X)
			end
		end)
		table.insert(helmConns, UserInputService.InputChanged:Connect(function(input)
			if dragInput and (input == dragInput or (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
				dragTo(input.Position.X)
			end
		end))
		table.insert(helmConns, UserInputService.InputEnded:Connect(function(input)
			if input == dragInput then
				dragInput, dragTarget = nil, nil
			end
		end))
		table.insert(helmConns, UserInputService.WindowFocusReleased:Connect(function()
			dragInput, dragTarget = nil, nil
			held.l, held.r = false, false
		end))
		bandFrame = Instance.new("Frame")
		bandFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		bandFrame.Size = UDim2.new(0.3, 0, 1, 0)
		bandFrame.BackgroundColor3 = Color3.fromRGB(68, 146, 137)
		bandFrame.BackgroundTransparency = 0.25
		bandFrame.BorderSizePixel = 0
		bandFrame.ZIndex = 6
		bandFrame.Parent = track
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0, 9)
		bc.Parent = bandFrame
		shipMark = Instance.new("Frame")
		shipMark.AnchorPoint = Vector2.new(0.5, 0.5)
		shipMark.Size = UDim2.fromOffset(10, 26)
		shipMark.BackgroundColor3 = brass
		shipMark.BorderSizePixel = 0
		shipMark.ZIndex = 7
		shipMark.Parent = track
		scoreLabel = Instance.new("TextLabel")
		scoreLabel.BackgroundTransparency = 1
		scoreLabel.AnchorPoint = Vector2.new(0.5, 1)
		scoreLabel.Position = UDim2.new(0.5, 0, 0, -4)
		scoreLabel.Size = UDim2.new(1, 0, 0, 28)
		scoreLabel.TextWrapped = true
		scoreLabel.Font = Enum.Font.GothamBold
		scoreLabel.TextSize = 14
		scoreLabel.TextColor3 = cream
		scoreLabel.TextStrokeTransparency = 0.4
		scoreLabel.ZIndex = 7
		scoreLabel.Parent = track
		for _, side in { "l", "r" } do
			local b = Instance.new("TextButton")
			b.AnchorPoint = Vector2.new(0.5, 1)
			b.Name = if side == "l" then "VoyageRingLeft" else "VoyageRingRight"
			b.Position = UDim2.new(if side == "l" then 0 else 1, if side == "l" then 42 else -42, 1, -34)
			b.Size = UDim2.fromOffset(62, math.max(48, MobileUI.TouchMin))
			b.BackgroundColor3 = seaInk
			b.BackgroundTransparency = 0.14
			b.Text = if side == "l" then "◀" else "▶"
			b.TextSize = 21
			b.TextColor3 = cream
			b.Font = Enum.Font.GothamBold
			b.ZIndex = 8
			-- [하단 금지 2026-12-24 오너 "하단 좌우 버튼 제거 · 모바일은 패드로"] 버튼은 숨기고(입력 상태만 유지) 패드·A/D·드래그로 조타.
			b.Visible = false
			b.Parent = gui
			sideBtns[side] = b
			nauticalEdge(b, 7, 0.25)
			b.MouseButton1Down:Connect(function() held[side] = true end)
			b.MouseButton1Up:Connect(function() held[side] = false end)
			b.MouseLeave:Connect(function() held[side] = false end)
		end
		-- 항로를 따라 날아오는 금색 바람 고리 (표지 효과이므로 반투명 원판)
		do
			local seed = 17
			for i = 1, #(info.fromName .. info.toName) do
				seed = (seed * 31 + string.byte(info.fromName .. info.toName, i)) % 2147483647
			end
			local rs = seed
			local function rng(): number
				rs = (rs * 1103515245 + 12345) % 2147483648
				return rs / 2147483648
			end
			ringList = Rings.build(rng, info.days, info.event and info.event.kind, info.level, manualLength)
			-- 동료 효과: 항해 속도 보너스 1%당 고리 판정 +2% (최대 +50%)
			local crewSpeed = if info.crew then math.max(0, info.crew.speed or 0) else 0
			local rookie = if info.crew then math.max(0, info.crew.rookie or 0) else 0
			crewRm = (1 + math.min(0.5, crewSpeed * 2)) * (1 + rookie)
			crewHeal = math.max(if info.crew then math.clamp(info.crew.heal or 0, 0, 0.8) else 0, math.min(0.8, rookie * 2))
			if rookie > 0 then
				local badge = Instance.new("TextLabel")
				badge.BackgroundColor3 = Color3.fromRGB(40, 90, 60)
				badge.BackgroundTransparency = 0.25
				badge.AnchorPoint = Vector2.new(0, 0)
				badge.Position = UDim2.new(0, 10, 0, if camera.ViewportSize.Y < 360 then 76 else 160)
				badge.Size = UDim2.fromOffset(148, 24)
				badge.TextWrapped = true
				badge.Font = Enum.Font.GothamBold
				badge.TextSize = 11
				badge.TextColor3 = Color3.fromRGB(190, 255, 200)
				badge.Text = "🍀 순풍의 가호 · 초보 선장 우대"
				badge.ZIndex = 6
				badge.Parent = gui
				local badgeCorner = Instance.new("UICorner")
				badgeCorner.Parent = badge
			end
			for _, r0 in ringList do
				r0.rm = crewRm
			end
			for _, r in ringList do
				local p, d = positionAt(pts, cum, r.at * total)
				local c = p + Vector3.new(-d.Z, 0, d.X) * r.lat * LATSCALE
				local rad = Rings.radius(r) * LATSCALE * 1.25
				if r.hazard then
					-- 암초: 에셋 바위 모델 (도형으로 만들지 않는다)
					local kindAsset = if r.kind == "barrel" then { "Naval", "barrel", 6, 0.2 }
						elseif r.kind == "pirate" then { "Naval", "ship-pirate-small", 16, -0.5 }
						elseif r.kind == "ghost" then { "Naval", "ship-ghost", 16, -0.5 }
						else { "Town", "rock-wide", 14, -2.5 }
					local rock = info.place and info.place(folder, kindAsset[1], kindAsset[2], ORIGIN, kindAsset[3])
					if rock then
						rock:PivotTo(CFrame.new(c.X, kindAsset[4], c.Z) * CFrame.Angles(0, r.at * 40, 0))
					end
					table.insert(ringParts, rock or false)
					continue
				end
				-- 바람 고리: 작은 빛 구슬 16개가 원을 이루고, 안쪽은 옅게 빛난다. 가까워질수록 맥동한다.
				local grp = Instance.new("Model")
				grp.Name = "WindRing"
				local right = Vector3.new(d.X, 0, d.Z).Unit
				local center = c + Vector3.new(0, rad * 0.9 + 1, 0)
				local col = if r.bonus then Color3.fromRGB(120, 230, 255) else Color3.fromRGB(255, 205, 80)
				for bi = 1, 16 do
					local ang = bi / 16 * math.pi * 2
					local bead = Instance.new("Part")
					bead.Shape = Enum.PartType.Ball
					bead.Size = Vector3.one * (rad * 0.24)
					bead.CFrame = CFrame.new(center + Vector3.new(0, math.sin(ang) * rad, 0) + Vector3.new(-right.Z, 0, right.X) * math.cos(ang) * rad)
					bead.Anchored = true
					bead.CanCollide = false
					bead.CanQuery = false
					bead.CanTouch = false
					bead.Material = Enum.Material.Neon
					bead.Color = col
					bead.Transparency = 0.1
					bead.Parent = grp
				end
				local glow = Instance.new("Part")
				glow.Shape = Enum.PartType.Cylinder
				glow.Size = Vector3.new(0.3, rad * 2, rad * 2)
				glow.CFrame = CFrame.fromMatrix(center, right, Vector3.yAxis)
				glow.Anchored = true
				glow.CanCollide = false
				glow.CanQuery = false
				glow.CanTouch = false
				glow.Material = Enum.Material.Neon
				glow.Color = col
				glow.Transparency = 0.65
				glow.Name = "Glow"
				glow.Parent = grp
				grp.Parent = folder
				table.insert(ringParts, grp)
				table.insert(ringPulse, { grp = grp, glow = glow, base = glow.Size, at = r.at })
			end
		end
		-- 해류: 항로 위의 빛 띠(효과 표시). 순류는 청록, 역류는 붉은 보라.
		do
			local rs3 = 777
			for i = 1, #(info.fromName .. info.toName) do
				rs3 = (rs3 * 31 + string.byte(info.fromName .. info.toName, i)) % 2147483647
			end
			local function rng3(): number
				rs3 = (rs3 * 1103515245 + 12345) % 2147483648
				return rs3 / 2147483648
			end
			currentList = Rings.currents(rng3, info.days)
			for _, cu in currentList do
				local col = if cu.fast then Color3.fromRGB(80, 235, 220) else Color3.fromRGB(210, 80, 150)
				for k = 0, 5 do
					local f0 = cu.at + cu.len * (k + 0.5) / 6
					local p, d = positionAt(pts, cum, f0 * total)
					local c = p + Vector3.new(-d.Z, 0, d.X) * cu.lat * LATSCALE
					local strip = Instance.new("Part")
					strip.Anchored, strip.CanCollide, strip.CanQuery, strip.CanTouch = true, false, false, false
					strip.Material = Enum.Material.Neon
					strip.Color = col
					strip.Transparency = 0.8
					strip.Size = Vector3.new(cu.w * 2 * LATSCALE, 0.15, cu.len * total / 6 * 0.9)
					strip.CFrame = CFrame.lookAt(Vector3.new(c.X, 0.4, c.Z), Vector3.new(c.X, 0.4, c.Z) + Vector3.new(d.X, 0, d.Z))
					strip.Parent = folder
					table.insert(currentStrips, { part = strip, fast = cu.fast, k = k })
				end
			end
		end
		-- 줍는 물건: 코인·보석·보물상자·유리병(순풍)·부표(충격 해제). 에셋 모델만 쓴다.
		do
			local rs2 = 4242
			for i = 1, #(info.fromName .. info.toName) do
				rs2 = (rs2 * 31 + string.byte(info.fromName .. info.toName, i)) % 2147483647
			end
			local function rng2(): number
				rs2 = (rs2 * 1103515245 + 12345) % 2147483648
				return rs2 / 2147483648
			end
			itemList = Rings.items(rng2, ringList)
			local assetOf = {
				coin = { "Relics", "coin", 3 },
				gem = { "Cargo", "gem-medium", 3 },
				chest = { "Naval", "chest", 4 },
				bottle = { "Naval", "bottle-large", 4 },
				buoy = { "Naval", "buoy", 4 },
			}
			for _, it in itemList do
				local p, d = positionAt(pts, cum, it.at * total)
				local c = p + Vector3.new(-d.Z, 0, d.X) * it.lat * LATSCALE
				local a = assetOf[it.kind]
				local m = info.place and info.place(folder, a[1], a[2], ORIGIN, a[3])
				it.pos = Vector3.new(c.X, 2.2, c.Z)
				if m then
					m:PivotTo(CFrame.new(it.pos))
				end
				table.insert(itemParts, m or false)
			end
		end
		-- 효과: 통과 글자, 붉은 화면 번쩍임, 빛 알갱이 폭발, 속도선
		do
			local function mkPopup(): TextLabel
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = 1
				l.AnchorPoint = Vector2.new(0.5, 0.5)
				l.Position = UDim2.fromScale(0.5, 0.40)
				l.Size = UDim2.new(0.8, 0, 0, 40)
				l.Font = Enum.Font.GothamBlack
				l.TextSize = 26
				l.TextStrokeTransparency = 0.2
				l.TextTransparency = 1
				l.TextStrokeTransparency = 1
				l.ZIndex = 9
				l.Parent = gui
				return l
			end
			local popLabel = mkPopup()
			local popToken = 0
			ringPopup = function(text: string, color: Color3)
				popToken += 1
				local my = popToken
				popLabel.Text = text
				popLabel.TextColor3 = color
				popLabel.Position = UDim2.fromScale(0.5, 0.40)
				popLabel.TextTransparency = 0
				popLabel.TextStrokeTransparency = 0.3
				task.spawn(function()
					for i = 1, 14 do
						if my ~= popToken then
							return
						end
						popLabel.Position = UDim2.fromScale(0.5, 0.40 - i * 0.006)
						popLabel.TextTransparency = i / 14
						popLabel.TextStrokeTransparency = 0.3 + 0.7 * i / 14
						task.wait(0.03)
					end
				end)
			end
			local flashFrame = Instance.new("Frame")
			flashFrame.Size = UDim2.fromScale(1, 1)
			flashFrame.BackgroundColor3 = Color3.fromRGB(220, 40, 30)
			flashFrame.BackgroundTransparency = 1
			flashFrame.BorderSizePixel = 0
			flashFrame.ZIndex = 8
			flashFrame.Parent = gui
			redFlash = function()
				task.spawn(function()
					for i = 0, 8 do
						flashFrame.BackgroundTransparency = 0.55 + i * 0.056
						task.wait(0.03)
					end
					flashFrame.BackgroundTransparency = 1
				end)
			end
			-- 빛 알갱이: 한 번만 만들어 두고 위치를 옮겨 가며 터뜨린다
			local burstPart = Instance.new("Part")
			burstPart.Anchored = true
			burstPart.CanCollide = false
			burstPart.CanQuery = false
			burstPart.CanTouch = false
			burstPart.Transparency = 1
			burstPart.Size = Vector3.one
			burstPart.Parent = folder
			local em = Instance.new("ParticleEmitter")
			em.Rate = 0
			em.Lifetime = NumberRange.new(0.5, 0.9)
			em.Speed = NumberRange.new(14, 30)
			em.SpreadAngle = Vector2.new(180, 180)
			em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
			em.LightEmission = 1
			em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			em.Parent = burstPart
			burstAt = function(position: Vector3, color: Color3, count: number)
				burstPart.Position = position
				em.Color = ColorSequence.new(color)
				em:Emit(count)
			end
			-- 속도선: 화면 가장자리에서 중앙을 향해 흐르는 가는 선 (콤보가 쌓일수록 진해진다)
			local lines = {}
			for li = 1, 14 do
				local ln = Instance.new("Frame")
				ln.AnchorPoint = Vector2.new(0.5, 0.5)
				ln.BackgroundColor3 = Color3.new(1, 1, 1)
				ln.BorderSizePixel = 0
				ln.BackgroundTransparency = 1
				ln.ZIndex = 4
				ln.Parent = gui
				table.insert(lines, { f = ln, ang = li / 14 * math.pi * 2 + (li % 3) * 0.13, ph = li * 0.37 })
			end
			s_speedLines = lines
			-- 콤보 테두리 빛: 연속 통과할수록 화면 가장자리가 금빛으로 달아오른다
			local glow = Instance.new("Frame")
			glow.Size = UDim2.fromScale(1, 1)
			glow.BackgroundTransparency = 1
			glow.BorderSizePixel = 0
			glow.ZIndex = 3
			glow.Active = false
			local gs = Instance.new("UIStroke")
			gs.Color = Color3.fromRGB(255, 205, 90)
			gs.Thickness = 22
			gs.Transparency = 1
			gs.Parent = glow
			glow.Parent = gui
			s_comboGlow = gs
			-- 첫 항해 안내: 다음 고리 방향을 큰 화살표로 알려 주고, 눌러야 할 버튼을 빛낸다
			if info.tutorial and manual then
				local g = Instance.new("TextLabel")
				g.BackgroundTransparency = 1
				g.AnchorPoint = Vector2.new(0.5, 0.5)
				g.Position = if camera.ViewportSize.Y < 360 then UDim2.fromOffset(70, 120) else UDim2.new(0.5, 0, 0, 226)
				g.Size = if camera.ViewportSize.Y < 360 then UDim2.fromOffset(120, 32) else UDim2.new(0.7, 0, 0, 40)
				g.Font = Enum.Font.GothamBlack
				g.TextSize = 30
				g.TextColor3 = Color3.fromRGB(255, 226, 110)
				g.TextStrokeTransparency = 0.3
				g.ZIndex = 9
				g.Text = ""
				g.Parent = gui
				local guideHint = Instance.new("TextLabel")
				guideHint.BackgroundColor3 = Color3.fromRGB(12, 24, 40)
				guideHint.BackgroundTransparency = 0.25
				guideHint.AnchorPoint = Vector2.new(0.5, 0)
				guideHint.Position = if camera.ViewportSize.Y < 360 then UDim2.fromOffset(70, 136) else UDim2.new(0.5, 0, 0, 248)
				guideHint.Size = if camera.ViewportSize.Y < 360 then UDim2.fromOffset(120, 42) else UDim2.new(0.8, 0, 0, 40)
				guideHint.Font = Enum.Font.GothamMedium
				guideHint.TextSize = 12
				guideHint.TextWrapped = true
				guideHint.TextColor3 = Color3.fromRGB(255, 244, 214)
				guideHint.Text = "첫 항해! 화면을 누른 채 좌우로 밀어(또는 A·D)\n금빛 고리 한가운데로 배를 보내세요"
				guideHint.ZIndex = 9
				guideHint.Parent = gui
				local guideCorner = Instance.new("UICorner")
				guideCorner.Parent = guideHint
				s_guide = { arrow = g, hint = guideHint }
			end
		end
		-- 자동 항해 전환 (처음 가는 항구는 직접 항해만)
		local autoSw = Instance.new("TextButton")
		autoSw.AnchorPoint = Vector2.new(1, 0)
		autoSw.Name = "VoyageRingAuto"
		autoSw.Position = UDim2.new(1, -12, 0, if camera.ViewportSize.X < 520 then 104 else 80)
		autoSw.Size = UDim2.fromOffset(130, MobileUI.TouchMin)
		autoSw.TextWrapped = true
		autoSw.Font = Enum.Font.GothamBold
		autoSw.TextSize = 12
		autoSw.TextColor3 = cream
		autoSw.ZIndex = 9
		autoSw.Parent = gui
		nauticalEdge(autoSw, 6, 0.45)
		if info.firstVisit then
			autoSw.Text = "첫 방문 · 직접 항해"
			autoSw.BackgroundColor3 = seaInk
			autoSw.BackgroundTransparency = 0.4
			autoSw.Active = false
		else
			autoSw.Text = "자동 항해로 전환"
			autoSw.BackgroundColor3 = Color3.fromRGB(40, 80, 130)
			autoSw.Activated:Connect(function()
				autoRing = not autoRing
				autoSw.Text = if autoRing then "직접 항해로 전환" else "자동 항해로 전환"
				autoSw.BackgroundColor3 = if autoRing then Color3.fromRGB(60, 120, 80) else Color3.fromRGB(40, 80, 130)
			end)
		end
	end

	-- 수동 항해(helm): 스틱/WASD로 배를 직접 몰고, 바람 방향에 따라 속도가 달라진다.
	-- 항해 결과(전투·거래)는 서버가 이미 정했으므로 여기서는 연출·조종만 다룬다.
	local helm = info.helm == true and not info.intro and not manual
	-- 지금 항해 방식을 항상 알려 주는 표시 (수동 조종 / 자동 항해 / 바람 띠 직접 항해)
	local modeBadge
	if not info.intro then
		modeBadge = Instance.new("TextLabel")
		modeBadge.Name = "SailModeBadge"
		modeBadge.AnchorPoint = Vector2.new(0.5, 0)
		modeBadge.Position = UDim2.new(0.5, 0, 0, 78)
		modeBadge.Size = UDim2.fromOffset(160, 22)
		modeBadge.BackgroundColor3 = Color3.fromRGB(18, 30, 48)
		modeBadge.BackgroundTransparency = 1
		modeBadge.Font = Enum.Font.GothamBold
		modeBadge.TextSize = 12
		modeBadge.TextColor3 = Color3.fromRGB(255, 232, 170)
		modeBadge.Text = if manual then "직접 항해" elseif helm then "직접 조종" else "자동 항해"
		modeBadge.ZIndex = 9
		modeBadge.Parent = gui
		modeBadge.TextStrokeTransparency = 0.22
	end
	local stickX, stickY = 0, 0
	-- 바람 고리 항해(폰): 화면 아무 데나 누르고 좌우로 밀면 배가 그쪽으로 간다(스틱 하나로 조종)
	local floatPush = 0
	local stickRing, stickKnob = nil, nil
	if manual and UserInputService.TouchEnabled then
		stickRing = Instance.new("Frame")
		stickRing.Name = "VoyageSteerPad"
		stickRing.AnchorPoint = Vector2.new(0.5, 0.5)
		stickRing.Size = UDim2.fromOffset(140, 64)
		stickRing.BackgroundColor3 = Color3.fromRGB(16, 30, 44)
		stickRing.BackgroundTransparency = 0.55
		stickRing.Visible = false
		stickRing.ZIndex = 9
		local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(1, 0) rc.Parent = stickRing
		local arrows = Instance.new("TextLabel")
		arrows.Size = UDim2.fromScale(1, 1) arrows.BackgroundTransparency = 1 arrows.Text = "◀            ▶"
		arrows.TextColor3 = Color3.fromRGB(240, 226, 190) arrows.TextSize = 18 arrows.Font = Enum.Font.GothamBold arrows.ZIndex = 10 arrows.Parent = stickRing
		stickKnob = Instance.new("Frame")
		stickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
		stickKnob.Size = UDim2.fromOffset(48, 48)
		stickKnob.BackgroundColor3 = Color3.fromRGB(236, 200, 120)
		stickKnob.BackgroundTransparency = 0.15
		stickKnob.ZIndex = 11
		local kc = Instance.new("UICorner") kc.CornerRadius = UDim.new(1, 0) kc.Parent = stickKnob
		stickKnob.Parent = stickRing
		stickRing.Parent = gui
		local origin: InputObject? = nil
		local ox = 0
		table.insert(helmConns, UserInputService.InputBegan:Connect(function(input, processed)
			if origin or processed or input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			origin, ox = input, input.Position.X
			-- 누른 자리에 조타 패드 표시(좌우로 밀기)
			if stickRing then
				stickRing.Position = UDim2.fromOffset(input.Position.X, input.Position.Y)
				stickKnob.Position = UDim2.fromScale(0.5, 0.5)
				stickRing.Visible = true
			end
		end))
		table.insert(helmConns, UserInputService.InputChanged:Connect(function(input)
			if origin and input == origin then
				floatPush = math.clamp((input.Position.X - ox) / 45, -1, 1)
				if stickKnob then stickKnob.Position = UDim2.new(0.5, floatPush * 46, 0.5, 0) end
			end
		end))
		table.insert(helmConns, UserInputService.InputEnded:Connect(function(input)
			if origin and input == origin then
				origin, floatPush = nil, 0
				if stickRing then stickRing.Visible = false end
			end
		end))
		table.insert(helmConns, UserInputService.WindowFocusReleased:Connect(function()
			origin, floatPush = nil, 0
		end))
	end
	local autoOn = false
	local helmTrim = 0.8
	local helmSpeed = 0
	local helmYaw = 0
	local helmPos = pts[1]
	local helmDest = pts[#pts]
	local helmStartDist = math.max((helmDest - pts[1]).Magnitude, 1)
	local windFrom = 0
	local tackSide = 1
	local helmShoals, helmCurrents = {}, {}
	local d0n = Vector3.new(1, 0, 0)
	local helmMsg, windLabel, speedLabel, distLabel, trimFill, mapFrame, mapShip, mapDest, windArrow, autoBtn
	local MAP = if camera.ViewportSize.Y < MobileUI.ShortHeight then MobileUI.MapSmall else MobileUI.MapNormal
	local function wrapAngle(a)
		return (a + math.pi) % (math.pi * 2) - math.pi
	end
	-- 돛 효율: 맞바람이면 거의 못 가고, 옆바람~뒷바람에서 가장 빠르다
	local function polar(a)
		local d = math.deg(math.abs(a))
		if d < 30 then
			return 0.1
		elseif d < 60 then
			return 0.1 + (d - 30) / 30 * 0.6
		elseif d < 100 then
			return 0.7 + (d - 60) / 40 * 0.3
		elseif d < 150 then
			return 1
		end
		return 1 - (d - 150) / 30 * 0.15
	end
	if helm then
		skip.Visible = false
		do
			local d0 = helmDest - pts[1]
			d0n = d0.Unit
			helmYaw = yawOf(d0.Unit)
			-- 항로가 바람에 80~160도 비껴가게 두어 기본 코스로도 갈 수 있게 한다
			local seed = 0
			for i = 1, #(info.fromName .. info.toName) do
				seed += string.byte((info.fromName .. info.toName), i)
			end
			local sign = if seed % 2 == 0 then 1 else -1
			windFrom = helmYaw + sign * math.rad(80 + (seed % 80))
		end
		-- 대항해시대식 해상 요소: 암초 지대(속도 저하)와 해류(같은 방향이면 가속)
		do
			local dirv = d0n
			local perp = Vector3.new(-dirv.Z, 0, dirv.X)
			local span = helmDest - pts[1]
			for i, f in { 0.28, 0.5, 0.72 } do
				local side = (if i % 2 == 0 then 1 else -1) * (38 + 22 * ((i * 7) % 3))
				local c = pts[1] + span * f + perp * side
				table.insert(helmShoals, c)
				if info.place then
					for j = 1, 3 do
						local m = info.place(folder, "Town", "rock-wide", ORIGIN, 9 + j * 2)
						if m then
							m:PivotTo(CFrame.new(c.X + (j - 2) * 14, -2.5, c.Z + (j % 2) * 12) * CFrame.Angles(0, j * 1.7, 0))
						end
					end
				end
			end
			for i, f in { 0.4, 0.66 } do
				local c = pts[1] + span * f + perp * ((if i == 1 then -1 else 1) * 25)
				local ang = yawOf(dirv) + (if i == 1 then 0.4 else -0.4)
				table.insert(helmCurrents, { pos = c, dir = Vector3.new(math.cos(ang), 0, -math.sin(ang)) })
			end
		end
		hint.Text = "스틱·WASD로 조종 · 위/아래(W/S)로 돛 펴기/접기 · 금색 깃발이 목적지"
		local function mkLabel(size, pos, text, anchor)
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.AnchorPoint = anchor or Vector2.new(0, 0)
			l.Position = pos
			l.Size = size
			l.Font = Enum.Font.GothamBold
			l.TextSize = 12
			l.TextColor3 = Color3.new(1, 1, 1)
			l.TextStrokeTransparency = 0.35
			l.Text = text
			l.ZIndex = 9
			l.Parent = gui
			return l
		end
		-- 스틱 (왼쪽 아래): 좌우=키, 위아래=돛
		local base = Instance.new("Frame")
		base.Name = "HelmStick"
		base.AnchorPoint = Vector2.new(0, 1)
		base.Position = UDim2.new(0, 18, 1, -48)
		base.Size = UDim2.fromOffset(if camera.ViewportSize.Y < MobileUI.ShortHeight then MobileUI.MapSmall else MobileUI.MapNormal, if camera.ViewportSize.Y < MobileUI.ShortHeight then MobileUI.MapSmall else MobileUI.MapNormal)
		base.BackgroundColor3 = Color3.fromRGB(18, 38, 62)
		base.BackgroundTransparency = 0.4
		base.BorderSizePixel = 0
		base.Active = true
		base.ZIndex = 8
		base.Parent = gui
		do
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = base
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(224, 170, 69)
			st.Thickness = 2
			st.Parent = base
		end
		local knob = Instance.new("Frame")
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		knob.Position = UDim2.fromScale(0.5, 0.5)
		knob.Size = UDim2.fromScale(0.42, 0.42)
		knob.BackgroundColor3 = Color3.fromRGB(224, 170, 69)
		knob.BackgroundTransparency = 0.1
		knob.BorderSizePixel = 0
		knob.ZIndex = 9
		knob.Parent = base
		do
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = knob
		end
		local stickInput = nil
		local function setStick(pos2)
			local centre = base.AbsolutePosition + base.AbsoluteSize / 2
			local v = (Vector2.new(pos2.X, pos2.Y) - centre) / (base.AbsoluteSize.X / 2 - 8)
			if v.Magnitude > 1 then
				v = v.Unit
			end
			stickX, stickY = v.X, -v.Y
			knob.Position = UDim2.fromScale(0.5 + v.X * 0.28, 0.5 + v.Y * 0.28)
		end
		local homeUDim = base.Position
		local function resetStick()
			stickInput = nil
			stickX, stickY = 0, 0
			knob.Position = UDim2.fromScale(0.5, 0.5)
			base.Position = homeUDim
		end
		base.InputBegan:Connect(function(input)
			if not stickInput and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
				stickInput = input
				setStick(input.Position)
			end
		end)
		-- 화면 왼쪽 절반 아무 데나 누르면 거기가 스틱 중심이 된다(스틱 하나로 조종)
		table.insert(helmConns, UserInputService.InputBegan:Connect(function(input, processed)
			if stickInput or processed or input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local vs = workspace.CurrentCamera.ViewportSize
			if input.Position.X < vs.X * 0.55 then
				stickInput = input
				local half = base.AbsoluteSize.X / 2
				local cx = math.clamp(input.Position.X, half + 8, vs.X * 0.55)
				local cy = math.clamp(input.Position.Y, half + 8, vs.Y - half - 8)
				base.Position = UDim2.fromOffset(cx - half - gui.AbsolutePosition.X, cy + half - gui.AbsolutePosition.Y)
				setStick(input.Position)
			end
		end))
		table.insert(helmConns, UserInputService.InputChanged:Connect(function(input)
			if stickInput and (input == stickInput or (stickInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
				setStick(input.Position)
			end
		end))
		table.insert(helmConns, UserInputService.InputEnded:Connect(function(input)
			if stickInput and input == stickInput then
				resetStick()
			end
		end))
		table.insert(helmConns, UserInputService.WindowFocusReleased:Connect(resetStick))
		-- 바람·속도·거리 표시
		windLabel = mkLabel(UDim2.fromOffset(148, 16), UDim2.new(0, 10, 0, if camera.ViewportSize.X < 520 then 208 else 100), "바람", nil)
		windLabel.TextXAlignment = Enum.TextXAlignment.Left
		speedLabel = mkLabel(UDim2.fromOffset(148, 16), UDim2.new(0, 10, 0, if camera.ViewportSize.X < 520 then 224 else 116), "속도", nil)
		speedLabel.TextXAlignment = Enum.TextXAlignment.Left
		distLabel = mkLabel(UDim2.fromOffset(148, 16), UDim2.new(0, 10, 0, if camera.ViewportSize.X < 520 then 240 else 132), "거리", nil)
		distLabel.TextXAlignment = Enum.TextXAlignment.Left
		helmMsg = mkLabel(UDim2.new(0.6, 0, 0, 22), UDim2.new(0.5, 0, 0, 156), "", Vector2.new(0.5, 0))
		helmMsg.TextSize = 12
		helmMsg.TextWrapped = true
		-- 미니맵 (오른쪽 위): 출발·목적지·내 배·바람 화살표
		mapFrame = Instance.new("Frame")
		mapFrame.AnchorPoint = Vector2.new(1, 0)
		mapFrame.Name = "VoyageMiniMap"
		mapFrame.Position = UDim2.new(1, -10, 0, if camera.ViewportSize.X < 520 then 208 else 100)
		mapFrame.Size = UDim2.fromOffset(MAP, MAP)
		mapFrame.BackgroundColor3 = Color3.fromRGB(226, 208, 168)
		mapFrame.BackgroundTransparency = 0.12
		mapFrame.BorderSizePixel = 0
		mapFrame.ClipsDescendants = true
		mapFrame.ZIndex = 8
		mapFrame.Parent = gui
		do
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 10)
			c.Parent = mapFrame
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(120, 84, 40)
			st.Thickness = 2
			st.Parent = mapFrame
		end
		local function mapDot(text, size, color)
			local l = Instance.new("TextLabel")
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromOffset(size, size)
			l.Font = Enum.Font.GothamBold
			l.TextSize = size
			l.TextColor3 = color
			l.Text = text
			l.ZIndex = 10
			l.Parent = mapFrame
			return l
		end
		local startDot = mapDot("●", 12, Color3.fromRGB(70, 90, 120))
		startDot.Name = "Start"
		mapDest = mapDot("⚑", 14, Color3.fromRGB(190, 120, 20))
		mapShip = mapDot("➤", 14, Color3.fromRGB(20, 60, 140))
		windArrow = mapDot("➤", 14, Color3.fromRGB(40, 150, 90))
		windArrow.Position = UDim2.new(0, 12, 0, 12)
		-- 돛 막대 (오른쪽 가운데): 위로 올리면 돛을 펴고 아래로 내리면 접는다
		local trimBack = Instance.new("Frame")
		trimBack.AnchorPoint = Vector2.new(1, 1)
		trimBack.Position = UDim2.new(1, -12, 1, -48)
		trimBack.Size = UDim2.fromOffset(10, 44)
		trimBack.BackgroundColor3 = Color3.fromRGB(18, 38, 62)
		trimBack.BackgroundTransparency = 0.35
		trimBack.BorderSizePixel = 0
		trimBack.ZIndex = 8
		trimBack.Parent = gui
		trimFill = Instance.new("Frame")
		trimFill.AnchorPoint = Vector2.new(0, 1)
		trimFill.Position = UDim2.fromScale(0, 1)
		trimFill.Size = UDim2.fromScale(1, helmTrim)
		trimFill.BackgroundColor3 = Color3.fromRGB(240, 235, 215)
		trimFill.BorderSizePixel = 0
		trimFill.ZIndex = 9
		trimFill.Parent = trimBack
		local trimTag = mkLabel(UDim2.fromOffset(32, 16), UDim2.new(1, -6, 1, -108), "돛", Vector2.new(1, 0))
		trimTag.TextSize = 13
		-- 자동 항해 전환 버튼
		autoBtn = Instance.new("TextButton")
		autoBtn.AnchorPoint = Vector2.new(1, 1)
		autoBtn.Name = "VoyageHelmAuto"
		autoBtn.Position = UDim2.new(1, -34, 1, -48)
		autoBtn.Size = UDim2.fromOffset(100, MobileUI.TouchMin)
		autoBtn.BackgroundColor3 = Color3.fromRGB(40, 80, 130)
		autoBtn.BackgroundTransparency = 0.15
		autoBtn.Font = Enum.Font.GothamBold
		autoBtn.TextSize = 12
		autoBtn.TextColor3 = Color3.new(1, 1, 1)
		autoBtn.Text = "⚓ 자동 항해"
		autoBtn.ZIndex = 9
		autoBtn.Parent = gui
		do
			local c = Instance.new("UICorner")
			c.Parent = autoBtn
		end
		autoBtn.Activated:Connect(function()
			autoOn = not autoOn
			autoBtn.Text = if autoOn then "🎮 직접 조종" else "⚓ 자동 항해"
			if modeBadge then modeBadge.Text = if autoOn then "자동 항해" else "직접 조종" end
		end)
		-- 목적지 안내는 아래 공통 빌보드와 해도를 사용한다. 별도 네온 파츠는 만들지 않는다.
	end

	-- 조명 저장 후 바다 분위기로 바꾼다
	local saved = {
		clock = Lighting.ClockTime, fogEnd = Lighting.FogEnd, fogStart = Lighting.FogStart, fogColor = Lighting.FogColor,
		ambient = Lighting.Ambient, outdoorAmbient = Lighting.OutdoorAmbient,
		brightness = Lighting.Brightness, exposure = Lighting.ExposureCompensation, shadowSoftness = Lighting.ShadowSoftness,
		camType = camera.CameraType, camFov = camera.FieldOfView,
		portEffects = {},
	}
	-- [항해 조명 소유권] 항구의 밤 색보정·블룸·경제 분위기가 항해 위에 중첩되지 않게 한다.
	workspace:SetAttribute("VoyageActive", true)
	for _, name in {"MareGrade", "MareBloom", "MareRays", "TownMood"} do
		local effect = Lighting:FindFirstChild(name)
		if effect and effect:IsA("PostEffect") then
			saved.portEffects[effect] = effect.Enabled
			effect.Enabled = false
		end
	end
	Lighting.Ambient = Color3.fromRGB(116, 124, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 163, 180)
	Lighting.Brightness = 1.8
	Lighting.ExposureCompensation = 0
	-- [수평선 대기원근] 항구의 기존 Atmosphere가 남아 있으면 이를 재사용해 다중 대기 충돌을 막는다.
	-- 항해 후 기존 밀도·색·해무·그림자 계조를 정확히 돌려준다.
	local originalAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmosphere = originalAtmosphere or Instance.new("Atmosphere")
	local savedAtmosphere = if originalAtmosphere then {
		color = atmosphere.Color, decay = atmosphere.Decay, density = atmosphere.Density,
		offset = atmosphere.Offset, haze = atmosphere.Haze, glare = atmosphere.Glare,
	} else nil
	if not originalAtmosphere then atmosphere.Name = "VoyageAtmosphere" end
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(190, 210, 230)
	atmosphere.Decay = Color3.fromRGB(106, 148, 185)
	atmosphere.Haze = 0.65
	atmosphere.Glare = 0.12
	if not originalAtmosphere then atmosphere.Parent = Lighting end
	Lighting.ShadowSoftness = 0.30
	-- 색감·빛번짐을 살려 바다를 덜 밋밋하게
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Saturation = 0.18
	grade.Contrast = 0.08
	grade.TintColor = Color3.fromRGB(255, 248, 238)
	grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	-- [모바일 수평선] 수면 반짝임은 원본 채광만 유지하고 과한 후처리를 없앤다.
	bloom.Enabled = Pose.visualTier() >= 3
	bloom.Intensity = 0.35 * Pose.visualScale()
	bloom.Size = 28
	bloom.Threshold = 1.1
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.12
	rays.Spread = 0.6
	rays.Parent = Lighting
	Lighting.FogColor = Color3.fromRGB(176, 205, 232)
	Lighting.FogStart = 600
	Lighting.FogEnd = 2600
	Lighting.ClockTime = 8

	-- 바다: 배를 따라다니는 큰 판
	local waterline = 0
	local seaCenterY = waterline - 1
	local sea = part(folder, Vector3.new(7000, 2, 7000), CFrame.new(ORIGIN + Vector3.new(0, seaCenterY, 0)), Color3.fromRGB(28, 88, 140), Enum.Material.SmoothPlastic)
	sea.Name = "Sea"
	sea.Reflectance = 0.12

	-- 물결치는 진짜 물(지형 물)을 배 주변에만 깐다. 실패하면 위의 판이 바다를 맡는다.
	local terrain = workspace.Terrain
	-- [실제 3D 구름] 기존 엔진 Clouds를 재사용하므로 공/판 구름을 만들지 않는다.
	-- 기상 변동은 아래 기존 항해 프레임에서만 저빈도로 반영한다.
	local originalSkyClouds = terrain:FindFirstChildOfClass("Clouds")
	local skyClouds = originalSkyClouds or Instance.new("Clouds")
	local savedSkyClouds = if originalSkyClouds then {
		cover = skyClouds.Cover, density = skyClouds.Density, color = skyClouds.Color,
	} else nil
	if not originalSkyClouds then skyClouds.Name = "VoyageSkyClouds" end
	skyClouds.Cover = 0.24
	skyClouds.Density = 0.34
	skyClouds.Color = Color3.fromRGB(227, 237, 247)
	if not originalSkyClouds then skyClouds.Parent = terrain end
	local nextSkyWeatherAt = 0
	local savedWater = { c = terrain.WaterColor, t = terrain.WaterTransparency, r = terrain.WaterReflectance, ws = terrain.WaterWaveSize, wsp = terrain.WaterWaveSpeed }
	-- 지형 물은 검은 타원 얼룩이 생겨 쓰지 않는다. 판의 윗면을 수면(0)에 맞춘다.
	local waterOk = false
	pcall(function()
		terrain.WaterColor = Color3.fromRGB(22, 96, 150)
		terrain.WaterTransparency = 0.25
		terrain.WaterReflectance = 0.55
		terrain.WaterWaveSize = 0.45
		terrain.WaterWaveSpeed = 16
	end)
	local CH = 240
	local filledChunks = {}
	local function fillChunksAround(center, maxNew)
		if not waterOk then
			return
		end
		local cx0, cz0 = math.floor(center.X / CH), math.floor(center.Z / CH)
		local made = 0
		for r = 0, 2 do
			for dx = -r, r do
				for dz = -r, r do
					if math.max(math.abs(dx), math.abs(dz)) == r then
						local key = (cx0 + dx) .. "," .. (cz0 + dz)
						if not filledChunks[key] and made < maxNew then
							filledChunks[key] = CFrame.new((cx0 + dx) * CH + CH / 2, -4, (cz0 + dz) * CH + CH / 2)
							pcall(function()
								terrain:FillBlock(filledChunks[key], Vector3.new(CH, 8, CH), Enum.Material.Water)
							end)
							made += 1
						end
					end
				end
			end
		end
	end
	fillChunksAround(ORIGIN, 25)

	-- 내 배
	local ship = info.makeShip(folder, info.shipId, ORIGIN + Vector3.new(0, 1.2, 0), info.shipRefit)
	pcall(function() ship:ScaleTo(1.7) end)
	ship.Name = "VoyageShip"
	local shipBase = ship:GetPivot()
	-- 배 바닥이 수면 아래로 잠기도록 높이를 맞춘다 (떠 있는 느낌 제거)
	local function restY(model)
		local bcf, bsize = model:GetBoundingBox()
		local bottomRel = (bcf.Position.Y - bsize.Y / 2) - model:GetPivot().Position.Y
		return math.clamp(-0.9 - bottomRel, -6, 6), math.max(bsize.X, bsize.Z)
	end
	local baseY, shipLen = restY(ship)
	-- [항해 카메라] 실제 확대된 선박의 중심 오차와 전체 크기를 포함한 회전 불변 경계.
	-- 선체 안으로 들어가지 않도록 출항 때 한 번 계산하고, 매 프레임 모델을 다시 훑지 않는다.
	local cameraFit
	-- [돛줄 안 카메라 수정 · 2026-11-28] 배 모델이 늦게 도착(지연 로딩)하면 출항 순간 경계가 작게 잡혀
	-- 카메라가 돛·밧줄 안으로 들어갔다. 부품이 더 붙으면 경계를 다시 재고, 줄어들지는 않게 한다.
	local function fitCamera()
		local boundsCF, boundsSize = ship:GetBoundingBox()
		local centerOffset = boundsCF.Position - ship:GetPivot().Position
		local radius = centerOffset.Magnitude + boundsSize.Magnitude * 0.5
		-- 선박 전체가 화면에 들어오도록 경계 중심에 가까운 시점을 사용한다.
		-- 70도 세로 화각에서 선체가 작게 보이지 않도록 하되 흔들림·뱅크 여유를 유지한다.
		local nextFit = {
			back = math.max(36, radius * 2.0 + 6),
			height = math.max(13, baseY + boundsSize.Y * 0.75 + 8, baseY + radius * 0.6 + 10),
			ahead = math.max(4, radius * 0.18),
			focusY = baseY + centerOffset.Y,
		}
		if cameraFit then
			nextFit.back = math.max(nextFit.back, cameraFit.back)
			nextFit.height = math.max(nextFit.height, cameraFit.height)
			nextFit.ahead = math.max(nextFit.ahead, cameraFit.ahead)
		end
		cameraFit = nextFit
	end
	fitCamera()
	local fitDirty = false
	ship.DescendantAdded:Connect(function() fitDirty = true end)
	task.spawn(function()
		-- 처음 12초 동안 0.5초마다 늦게 붙은 부품이 있으면 다시 잰다
		for _ = 1, 24 do
			task.wait(0.5)
			if not ship.Parent then return end
			if fitDirty then fitDirty = false; pcall(fitCamera) end
		end
	end)
	local heel = 0
	local wheels = {}
	for _, name in { "PaddleWheelPort", "PaddleWheelStarboard" } do
		local w = ship:FindFirstChild(name)
		if w and w:IsA("Model") then
			table.insert(wheels, { model = w, relative = shipBase:ToObjectSpace(w:GetPivot()) })
		end
	end
	local function shipPose(pos, yaw, t)
		return CFrame.new(pos.X, baseY + math.sin(t * 1.3) * 0.45 + math.sin(t * 2.7) * 0.12, pos.Z) * CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(heel + math.sin(t * 1.1) * 0.035, 0, math.sin(t * 0.9) * 0.05 + math.sin(t * 1.9) * 0.015 + bankRoll)
	end
	local rot0 = CFrame.new(-shipBase.Position) * shipBase -- 모델의 원래 방향(회전만)
	local function applyShip(pos, yaw, t)
		local pivot = shipPose(pos, yaw, t) * rot0
		ship:PivotTo(pivot)
		for _, w in wheels do
			w.model:PivotTo(pivot * w.relative * CFrame.Angles(0, 0, t * 2.2))
		end
	end

	local rng = Random.new()
	local weatherStart = rng:NextNumber(0.16, 0.48)
	local weatherEnd = math.min(0.92, weatherStart + rng:NextNumber(0.28, 0.43))
	local sample = (weatherStart + weatherEnd) * 0.5
	local region, season, weather = weatherAt(info.path, cum, total, sample, (info.departureDay or 0) + math.floor(info.days * sample), rng)
	if ev.kind == "storm" or ev.kind == "fog" or ev.kind == "ghost" then
		weather = if ev.kind == "storm" then SEA_WEATHER.storm else SEA_WEATHER.mist
	elseif info.weatherId == "storm" then
		weather = if weather == SEA_WEATHER.hail then weather else SEA_WEATHER.storm
	elseif info.weatherId == "rain" and weather.kind == nil then
		weather = SEA_WEATHER.shower
	end
	if info.intro then weather = SEA_WEATHER.clear end

	-- 구름은 위에서 설정한 엔진 Clouds만 사용한다.
	-- 갈매기는 등록된 실제 조류 메시를 사용한다. 로드되지 않은 경우 도형으로 대체하지 않는다.
	local gulls = {}
	for i = 1, (if Pose.visualTier() >= 3 then 5 else 3) do
		local radius, height, speed = rng:NextNumber(18, 38), rng:NextNumber(14, 26), rng:NextNumber(0.5, 0.9)
		local g = info.place and info.place(folder, "Animals", "discovery_seagull", ORIGIN, 3.8)
		if g then
			local base = g:GetPivot()
			local bird = { model = g, rot = CFrame.new(-base.Position) * base, radius = radius, height = height, speed = speed, phase = i * 1.3, wings = {} }
			-- 등록 원본의 머리·꼬리·날개 스킨 관절만 사용한다.
			local bones, head, tail = {}, nil, nil
			for _, bone in g:GetDescendants() do
				if bone:IsA("Bone") then
					table.insert(bones, bone)
					local name = bone.Name:lower()
					if name == "head" then head = bone end
					if name == "tail_tip" then tail = bone end
				end
			end
			if head and tail then
				local forward = (head.WorldPosition - tail.WorldPosition) * Vector3.new(1, 0, 1)
				if forward.Magnitude > 0.01 then
					forward = forward.Unit
					bird.heading = math.atan2(forward.X, -forward.Z)
					for _, bone in bones do
						local index, side = bone.Name:lower():match("^wing_(%d+)_([lr])$")
						local segment = tonumber(index)
						if segment == 1 or segment == 2 then
							table.insert(bird.wings, {
								bone = bone, rest = bone.Transform,
								axis = bone.TransformedWorldCFrame:VectorToObjectSpace(forward),
								amplitude = (if segment == 1 then 0.42 else 0.17) * (if side == "l" then 1 else -1),
								lag = (segment - 1) * 0.28,
							})
						end
					end
				end
			end
			g:SetAttribute("VoyageGullWingJointCount", #bird.wings)
			table.insert(gulls, bird)
		end
	end

	-- 사건 연출 ------------------------------------------------------------
	local evSoundDone = false
	local nextGull = 4
	local EVENT_AT = 0.42 -- 항해의 이 지점에서 사건이 시작된다
	local EVENT_LEN = 0.26
	if ev.kind == "storm" or ev.kind == "fog" or ev.kind == "ghost" then
		weatherStart, weatherEnd = EVENT_AT, EVENT_AT + EVENT_LEN
	end
	local enemy = nil
	local enemyY = 1.2
	if ev.kind == "pirates" then
		enemy = info.makeShip(folder, "frigate", ORIGIN + Vector3.new(0, 1.2, 0))
		enemy.Name = "PirateShip"
		pcall(function() enemy:ScaleTo(1.7) end)
		-- 검은 돛 느낌: 선체 색을 어둡게
		for _, d in enemy:GetDescendants() do
			if d:IsA("MeshPart") then
				d.Color = d.Color:Lerp(Color3.new(0.05, 0.05, 0.06), 0.55)
			end
		end
		enemyY = restY(enemy)
		enemy:PivotTo(enemy:GetPivot() + Vector3.new(0, -500, 0)) -- 아직 숨김

	end
	local enemyBase = enemy and enemy:GetPivot()
	local enemyRot = enemyBase and (CFrame.new(-enemyBase.Position) * enemyBase)
	local flashes = {}
	local function cannonFlash(at)
		local f = part(folder, Vector3.new(4, 4, 4), CFrame.new(at), Color3.fromRGB(255, 200, 90), Enum.Material.Neon, Enum.PartType.Ball)
		f.Transparency = 0.1
		local pl = Instance.new("PointLight")
		pl.Brightness = 6
		pl.Range = 40
		pl.Color = Color3.fromRGB(255, 190, 90)
		pl.Parent = f
		table.insert(flashes, { part = f, born = os.clock() })
	end
	local nextShot = 0
	local lightning = 0

	-- 수면에 닿는 선수 양옆의 물방울과, 회전한 항로를 따라 남는 선미 거품
	local FOAM = "rbxasset://textures/particles/smoke_main.dds"
	local function spray(lifetime, size, transparency, acceleration)
		local anchor = part(folder, Vector3.new(0.25, 0.25, 0.25), CFrame.new(ORIGIN), Color3.new(1, 1, 1))
		anchor.Transparency = 1
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = FOAM
		emitter.Rate = 0
		emitter.Lifetime = lifetime
		emitter.Size = size
		emitter.Transparency = transparency
		emitter.Acceleration = acceleration
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.SpreadAngle = Vector2.new(23, 16)
		emitter.Color = ColorSequence.new(Color3.fromRGB(246, 252, 255), Color3.fromRGB(158, 206, 225))
		emitter.LightEmission = 0.22
		emitter.LightInfluence = 0.35
		emitter.Rotation = NumberRange.new(-180, 180)
		emitter.RotSpeed = NumberRange.new(-35, 35)
		emitter.LockedToPart = false
		emitter.Parent = anchor
		return anchor, emitter
	end

	-- Read the server-backed refit once. The existing foam budget, speed and physics stay intact.
	local coating = if info.shipRefit then info.shipRefit.plating else 0
	local bowFx = if coating == 1 then { size = .93, angle = 1.07, speed = .95 }
		elseif coating == 2 then { size = .83, angle = 1.15, speed = 1.16 }
		elseif coating == 3 then { size = 1.23, angle = .85, speed = 1.02 }
		else { size = 1, angle = 1, speed = 1 }
	local bowJets = {}
	for _, side in { -1, 1 } do
		local anchor, emitter = spray(NumberRange.new(0.38, 0.68),
			NumberSequence.new(0.55 * bowFx.size, 1.65 * bowFx.size),
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.32, 0.35), NumberSequenceKeypoint.new(1, 1) }),
			Vector3.new(0, -45, 0))
		table.insert(bowJets, { side = side, anchor = anchor, emitter = emitter })
	end
	local sternPart, sternEm = spray(NumberRange.new(0.75, 1.35), NumberSequence.new(2.2, 6.5),
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.46, 0.60), NumberSequenceKeypoint.new(1, 1) }),
		Vector3.zero)
	sternEm.SpreadAngle = Vector2.new(38, 5)
	sternEm.Speed = NumberRange.new(2, 5)

	local trailParts = {}
	for _, side in { -1, 0, 1 } do
		local anchor = part(folder, Vector3.new(0.25, 0.25, 0.25), CFrame.new(ORIGIN), Color3.new(1, 1, 1))
		anchor.Transparency = 1
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		local width = if side == 0 then 1.15 else 0.68
		a0.Position, a1.Position = Vector3.new(0, 0, -width), Vector3.new(0, 0, width)
		a0.Parent, a1.Parent = anchor, anchor
		local trail = Instance.new("Trail")
		trail.Enabled = false
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Lifetime = if side == 0 then 0.9 else 1.75
		trail.Texture = FOAM
		trail.TextureMode = Enum.TextureMode.Wrap
		trail.TextureLength = if side == 0 then 6 else 11
		trail.MinLength = 0.65
		trail.FaceCamera = false
		trail.Color = ColorSequence.new(Color3.fromRGB(239, 249, 251), Color3.fromRGB(147, 202, 222))
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.32, 0.46), NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new(1, if side == 0 then 1.45 else 2.65)
		trail.LightEmission = 0.23
		trail.Parent = anchor
		table.insert(trailParts, { side = side, anchor = anchor, trail = trail })
	end
	local nextBreak = 0

	-- 사건 소품: 지나가는 상선, 암초, 섬, 유령선 등 (승인된 모델만)
	local props = {}
	local fish = {}
	local function addProp(kind, asset, size, side, along, extraYaw, y, band)
		if not info.place then
			return nil
		end
		local m = info.place(folder, kind, asset, ORIGIN + Vector3.new(0, 0, 0), size)
		if not m then
			return nil
		end
		local bcf, bsize = m:GetBoundingBox()
		local off = (bcf.Position.Y - bsize.Y / 2) - m:GetPivot().Position.Y
		local rec = { m = m, side = side, along = along, yaw = extraYaw or 0, y = (y or 0) - off }
		-- [항해 섬 실물] 기존 CC0 지형만 원근층을 부여한다. 외관 텍스처와 실제 이벤트 판정은 유지.
		if band then
			m:SetAttribute("VoyageSceneryBand", band)
			if band == "far" then
				for _, piece in m:GetDescendants() do
					if piece:IsA("BasePart") then
						piece.CastShadow = false
						if not piece:FindFirstChildOfClass("SurfaceAppearance") and piece.MaterialVariant == ""
							and (not piece:IsA("MeshPart") or piece.TextureID == "") then
							local hasTexture = false
							for _, mesh in piece:GetChildren() do
								if mesh:IsA("SpecialMesh") and mesh.TextureId ~= "" then hasTexture = true; break end
								if (mesh:IsA("Decal") or mesh:IsA("Texture")) and mesh.Texture ~= "" then hasTexture = true; break end
							end
							if not hasTexture then piece.Color = piece.Color:Lerp(Color3.fromRGB(133, 169, 190), 0.21) end
						end
					end
				end
			end
		end
		table.insert(props, rec)
		return rec
	end
	-- 물보라·물기둥: 실제 사건 시간에만 발사하며 고래 실물의 부상에 맞춘다.
	local function addSpray(side, along, speed, rate, size)
		local part = Instance.new("Part")
		part.Name = "Spray"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.new(1, 1, 1)
		part.Parent = folder
		local e = Instance.new("ParticleEmitter")
		e.Rate = rate
		e.Enabled = false
		e.Lifetime = NumberRange.new(0.9, 1.5)
		e.Speed = NumberRange.new(speed * 0.8, speed * 1.2)
		e.SpreadAngle = Vector2.new(14, 14)
		e.EmissionDirection = Enum.NormalId.Top
		e.Acceleration = Vector3.new(0, -speed * 1.1, 0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
		e.LightEmission = 0.3
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Parent = part
		local rec = { m = part, side = side, along = along, yaw = 0, y = waterline + 0.5, spray = e }
		table.insert(props, rec)
		return rec
	end
	local eventBanner = {
		dolphins = "돌고래 떼!", whale = "고래다!",
		school = "물고기떼 발견!", merchant = "상선을 만났다", fog = "짙은 안개", reef = "암초 조심!", rescue = "표류자 발견!",
		island = "미지의 섬!", ghost = "유령선...", blockade = "해상 봉쇄!", storm = "폭풍!", pirates = "해적선 출현!", drift = "표류물 발견", fever = "열병 발생", tailwind = "순풍!", calm = "잔잔한 바다",
		current = "숨은 해류!", wreck = "침몰선 발견!", rainbow = "쌍무지개!", mermaid = "인어의 노래...", pigeon = "전서구 도착", bottle = "병 편지 발견", rats = "쥐떼 습격!", vortex = "소용돌이!", fire = "선상 화재!", mutiny = "선상 반란!", shark = "상어 떼!", cursed = "저주받은 보물", phantom = "유령선을 따라간다", kraken = "크라켄 출현!!", volcano = "바다 화산!", meteor = "별똥별!", rival = "라이벌과 경주!",
	}
	local banner = title:Clone()
	banner.Position = UDim2.new(0.5, 0, 0, 116)
	banner.Size = UDim2.new(0.8, 0, 0, 22)
	banner.TextSize = 22
	banner.TextColor3 = Color3.fromRGB(255, 220, 120)
	banner.Text = eventBanner[ev.kind] or ""
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1
	banner.Parent = gui
	-- 긴 항해의 추가 사건: 항해 진행도에 맞춰 차례로 알림이 뜬다
	local extraKinds = {}
	for i, kd in (ev.all or {}) do
		if i > 1 then
			table.insert(extraKinds, kd)
		end
	end
	local banner2 = banner:Clone()
	banner2.Position = UDim2.new(0.5, 0, 0, 140)
	banner2.Size = UDim2.new(0.8, 0, 0, 18)
	banner2.TextSize = 16
	banner2.TextColor3 = Color3.fromRGB(190, 225, 255)
	banner2.Text = ""
	banner2.Parent = gui
	-- 수동 항해: 화면 한가운데(바람 고리·안내·콤보 팝업 자리)를 비우고, 이벤트 알림은 위쪽 띠로 옮긴다.
	-- 날짜 줄 아래 가운데에 작은 알림 띠 두 줄(주 사건·추가 사건)만 쓰고, 좌우 HUD(지도·자동 전환·점수)는 피한다.
	if manual or helm then
		banner.Position = UDim2.new(0.5, 0, 0, 116)
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Size = if camera.ViewportSize.X >= 520 and (helm or camera.ViewportSize.Y < 360) then UDim2.new(1, -332, 0, 18) else UDim2.new(0.75, 0, 0, 18)
		banner.TextSize = 15
		banner2.Position = UDim2.new(0.5, 0, 0, 134)
		banner2.AnchorPoint = Vector2.new(0.5, 0)
		banner2.Size = if camera.ViewportSize.X >= 520 and (helm or camera.ViewportSize.Y < 360) then UDim2.new(1, -332, 0, 14) else UDim2.new(0.75, 0, 0, 14)
		banner2.TextSize = 12
	end
	-- [자동 배치 · 해역 배경] 목적지(없으면 출발지) 해역의 Naval/voyage_<해역>_near|mid|far 모델을 양옆에 띄운다.
	-- 항해 전용 모델이 없으면 같은 해역의 해전 배경(Naval/sea_<해역>_*)을 다시 쓴다. 둘 다 없으면 아무것도 안 놓는다.
	do
		local okSea, SeaAreas = pcall(function() return require(script.Parent:WaitForChild("SeaAreas", 3)) end)
		local okIds, Ids = pcall(function() return require(script.Parent:WaitForChild("AssetIds", 3)) end)
		local sea = okSea and (SeaAreas.seaOf(info.toId) or SeaAreas.seaOf(info.fromId)) or nil
		local placed = 0
		if sea and okIds then
			for i, band in { { "near", 10, 70, 0.30 }, { "mid", 48, -190, 0.50 }, { "far", 160, 430, 0.70 } } do
				local name = "voyage_" .. sea .. "_" .. band[1]
				if not Ids["Naval/" .. name] then name = "sea_" .. sea .. "_" .. band[1] end
				local rec = Ids["Naval/" .. name] and addProp("Naval", name, band[2], band[3], band[4], (i - 2) * 0.6, -1, band[1])
				if rec then
					rec.always, rec.loop = true, 300 + i * 520
					placed += 1
				end
			end
		end
		folder:SetAttribute("VoyageSeaArea", sea or "")
		-- [해역 이야기 자막 · 2026-11-28] 해역 이름과 한 줄 사연을 출항 직후 4초
		local seaInfo = okSea and sea and SeaAreas.INFO and SeaAreas.INFO[sea]
		if seaInfo and not info.intro then
			local cap = Instance.new("TextLabel")
			cap.Name = "VoyageSeaCaption"
			cap.AnchorPoint = Vector2.new(0.5, 0)
			cap.Position = UDim2.new(0.5, 0, 0.16, 0)
			cap.Size = UDim2.new(0.86, 0, 0, 64)
			cap.BackgroundTransparency = 1
			cap.Font = Enum.Font.GothamBlack
			cap.TextSize = 26
			cap.TextColor3 = Color3.fromRGB(255, 236, 190)
			cap.TextStrokeTransparency = 0.35
			cap.TextWrapped = true
			cap.RichText = true
			cap.Text = seaInfo[1] .. "<br/><font size=\"16\" face=\"Gotham\">" .. seaInfo[2] .. "</font>"
			cap.TextTransparency = 1
			cap.Parent = gui
			task.spawn(function()
				task.wait(1.2)
				for i = 1, 10 do if not cap.Parent then return end cap.TextTransparency = 1 - i / 10; cap.TextStrokeTransparency = 1 - i * 0.065; task.wait(0.03) end
				task.wait(3.6)
				for i = 1, 12 do if not cap.Parent then return end cap.TextTransparency = i / 12; cap.TextStrokeTransparency = 0.35 + i * 0.055; task.wait(0.04) end
				cap:Destroy()
			end)
		end
		folder:SetAttribute("VoyageAutoSlotCount", placed)
	end
	local function addVoyageWhale()
		local whale = addProp("Animals", "discovery_whale", 24, 40, 0.5, math.pi / 2, 0)
		if whale then
			local _, size = whale.m:GetBoundingBox()
			whale.y += waterline - size.Y * 0.65
			whale.swimDepth = size.Y * 1.25
			-- 등록된 고래 원본의 실제 스킨 관절을 한 번만 찾아 수영에 사용한다.
			whale.swimJoints = {}
			local bones = {}
			local headBone, tailBone
			for _, joint in whale.m:GetDescendants() do
				if joint:IsA("Bone") then
					table.insert(bones, joint)
					local name = string.lower(joint.Name)
					if name == "head" then headBone = joint end
					if name == "tail_8" then tailBone = joint end
				end
			end
			-- 수입 모델마다 축이 다르므로 실제 머리-꼬리 방향에서 상하 굽힘 축을 구한다.
			local forward = if headBone and tailBone then (headBone.WorldPosition - tailBone.WorldPosition) * Vector3.new(1, 0, 1) else Vector3.zero
			local validRig = forward.Magnitude > 0.01
			local right = if validRig then forward.Unit:Cross(Vector3.yAxis).Unit else Vector3.xAxis
			if validRig then
				whale.swimPitchAxis = whale.m:GetPivot():VectorToObjectSpace(right)
			end
			for _, joint in bones do
				if validRig then
					local name = string.lower(joint.Name)
					local tail = tonumber(string.match(name, "^tail_(%d+)$"))
					local fin, side = string.match(name, "^front_fin_(%d+)_([lr])$")
					local segment = tonumber(fin)
					local amplitude, phase, axis
					if tail and tail >= 1 and tail <= 8 then
						amplitude, phase, axis = 0.020 + tail * 0.005, tail * 0.34, right
					elseif name == "neck" then
						amplitude, phase, axis = 0.025, -0.6, right
					elseif segment and segment <= 2 then
						amplitude, phase, axis = 0.055 * (if side == "l" then 1 else -1), segment * 0.25, forward.Unit
					end
					if axis then
						table.insert(whale.swimJoints, { bone = joint, rest = joint.Transform, amplitude = amplitude, phase = phase, axis = joint.TransformedWorldCFrame:VectorToObjectSpace(axis) })
					end
				end
			end
			whale.m:SetAttribute("VoyageWhaleSwimJointCount", #whale.swimJoints)
		end
		local plume = addSpray(40, 0.5, 34, 60, 7)
		local mist = addSpray(43, 0.5, 26, 30, 5)
		plume.whaleSpray, mist.whaleSpray = true, true
		return whale, plume, mist
	end
	local school
	local pendingSchool
	local schoolWaitLabel
	if ev.kind == "drift" or ev.kind == "wreck" then
		-- 등록된 실제 통과 난파선만 수면에 부분 잠김으로 배치한다.
		local isWreck = ev.kind == "wreck"
		local rec = addProp("Naval", if isWreck then "ship-wreck" else "barrel",
			if isWreck then 18 else 3, if isWreck then 36 else 14, 0.5, math.pi / 2, 0)
		if rec then
			local _, size = rec.m:GetBoundingBox()
			rec.y -= size.Y * (if isWreck then 0.55 else 0.40)
		end
	elseif ev.kind == "dolphins" then
		addSpray(18, 0.46, 16, 40, 3)
		addSpray(-22, 0.5, 18, 40, 3)
		addSpray(30, 0.54, 15, 40, 3)
		addSpray(-34, 0.58, 17, 40, 3)
	elseif ev.kind == "whale" then
		addVoyageWhale()
	elseif ev.kind == "merchant" then
		addProp("Naval", "ship-medium", 16, -70, 0.55, math.pi)
		addProp("Naval", "boat-sail-a", 9, -110, 0.4, math.pi)
	elseif ev.kind == "reef" then
		for i = 1, 4 do
			addProp("Town", "rock-wide", 11 + i * 2, 30 + i * 9, 0.5 - i * 0.04, i, -2.5)
		end
		addProp("Naval", "buoy", 5, 22, 0.5, 0, 0)
	elseif ev.kind == "rescue" then
		local raft = addProp("Terrain", "canoe", 9, 26, 0.5, math.pi / 2, 0) or addProp("Naval", "boat-row-small", 9, 26, 0.5, math.pi / 2, 0)
		local who = addProp("People", "Worker_Male", 4, 26, 0.5, 0, 1.2)
		if raft and who then
			who.follow = raft
		end
	elseif ev.kind == "island" then
		-- [원경 절벽→중경 야자→근경 해안] 승인된 기존 8개 모델·섬 사건을 그대로 쓴다.
		-- 섬 전체가 항해 중 서로 미끄러지지 않도록 같은 along 값을 공유한다.
		addProp("Terrain", "cliff-rock", 90, 171, 0.12, 0, -3, "far")
		addProp("Terrain", "campfire-stones", 5, 128, 0.12, 0, 0.5, "near")
		addProp("Terrain", "log-stack", 6, 124, 0.12, 0.5, 0.5, "near")
		addProp("Terrain", "canoe", 9, 118, 0.12, 1.2, 0, "near")
		for i = 1, 4 do
			addProp("Naval", "palm-detailed-straight", 16, 132 + i * 8, 0.12, i, -1, "mid")
		end
	elseif ev.kind == "ghost" then
		addProp("Naval", "ship-ghost", 18, -80, 0.35, math.pi, 0)
	elseif ev.kind == "blockade" then
		addProp("Naval", "ship-large", 20, -50, 0.45, math.pi, 0)
		addProp("Naval", "ship-medium", 16, 55, 0.45, math.pi, 0)
		addProp("Naval", "flag-high", 6, -50, 0.45, 0, 4)
	end
	-- A native sea legend is a separate, proven server receipt. Never use another
	-- animal or a generic prop when this exact source/clip is unavailable.
	if ev.nativeSeaLegend == "umibozu" then
		local rule = require(script.Parent:WaitForChild("SeaLegendEncounter"))
		local ids = require(script.Parent:WaitForChild("AssetIds"))
		local animator = require(script.Parent:WaitForChild("AnimalAnimator"))
		local library = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets")
		if rule.bind(rule.source(library), ids, animator) then
			local rec = addProp("Monsters", rule.name, 54, 44, 0.42, math.pi, waterline)
			local motion = rec and rule.bind(rec.m, ids, animator)
			if motion then
				local _, size = rec.m:GetBoundingBox()
				rec.legendMotion, rec.legendDepth = motion, size.Y * 1.15
				folder:SetAttribute("VoyageNativeSeaLegend", "umibozu")
				banner.Text = "우미보즈 · 밤바다의 그림자"
			elseif rec then
				rec.m:Destroy()
				table.remove(props, #props)
			end
		end
	end
	-- An intentional safe-route shoal is independent of the original voyage event's props.
	local function mountFishModels()
		if not info.place then return false end
		for i = #fish + 1, 8 do
			local m = info.place(folder, "Cargo", "fish-large", ORIGIN, 4)
			if not m then return false end
			table.insert(fish, { m = m, side = 18 + (i % 4) * 9, phase = i * 0.8, along = (i - 4) * 14, large = i <= 5 })
		end
		return true
	end
	if ev.kind == "school" or ev.fisherySchool == true then mountFishModels() end

	if manual and (ev.kind == "school" or ev.fisherySchool == true) and info.fishSchoolAction then
		info.mountFishSchool = function(offer)
			if school or type(offer) ~= "table" or offer.stage ~= "offer" or not mountFishModels() then return false end
			local whale, plume, mist = addVoyageWhale()
			if whale then
				whale.schoolWhale, plume.schoolWhale, mist.schoolWhale = true, true, true
				school = schoolControls(gui, offer, info.fishSchoolAction)
				school.whale, school.plume, school.mist = whale, plume, mist
				if offer.manualOnly then
					table.insert(helmConns, UserInputService.WindowFocusReleased:Connect(function()
						school.steerSide = nil
					end))
					for side, button in sideBtns do
						local direction = if side == "l" then -1 else 1
						button.Activated:Connect(function()
							if not autoRing then school:selectSteerSide(direction) end
						end)
					end
				end
			else
				-- Unavailable model never produces an interactive or fake whale.
				plume.m:Destroy(); mist.m:Destroy()
				table.remove(props); table.remove(props)
			end
			return school ~= nil
		end
		if ev.school then info.mountFishSchool(ev.school) end
	end

	-- 선단: 호위함이 뒤와 양옆에서 따라온다
	local escorts = {}
	for i = 1, math.min(3, info.escorts or 0) do
		local es = info.makeShip(folder, "caravel", ORIGIN + Vector3.new(0, 1.2, 0))
		pcall(function() es:ScaleTo(1.4) end)
		local ebase = es:GetPivot()
		local ey = restY(es)
		table.insert(escorts, { m = es, rot = CFrame.new(-ebase.Position) * ebase, y = ey, back = 34 + i * 12, side = ({ 28, -28, 52 })[i], phase = i * 1.7 })
	end
	-- 바다의 다른 배들: 그 해역의 교역선과 여러 나라 함대가 항로 둘레를 오간다 (수동 항해에서 더 많이)
	local traffic = {}
	do
		local tf = info.traffic
		if tf then
			local count = if helm then 8 else 3
			local trng = Random.new((info.departureDay or 1) * 31 + #pts)
			for i = 1, count do
				local isFleet = tf.fleets and #tf.fleets > 0 and i % 3 == 0
				local def = if isFleet then tf.fleets[1 + (i // 3) % #tf.fleets] else (tf.merchants and tf.merchants[1 + (i * 7) % math.max(1, #tf.merchants)])
				if def then
					local id = if isFleet then def.id else def
					local ok, m = pcall(info.makeShip, folder, id, ORIGIN + Vector3.new(0, 1.2, 0))
					if ok and m then
						pcall(function() m:ScaleTo(if isFleet then 1.5 else 1.3) end)
						local mbase = m:GetPivot()
						local my = restY(m)
						local at = pts[math.clamp(math.floor(#pts * (0.1 + 0.8 * trng:NextNumber())) + 1, 1, #pts)]
						local ang = trng:NextNumber() * math.pi * 2
						local home = at + Vector3.new(math.cos(ang), 0, math.sin(ang)) * trng:NextNumber(90, 220)
						local yawT = trng:NextNumber() * math.pi * 2
						local tag
						pcall(function()
							local bb = Instance.new("BillboardGui")
							bb.Size = UDim2.fromOffset(180, 36)
							bb.StudsOffset = Vector3.new(0, 26, 0)
							bb.AlwaysOnTop = true
							bb.MaxDistance = 520
							local lb = Instance.new("TextLabel")
							lb.Size = UDim2.fromScale(1, 1)
							lb.BackgroundTransparency = 1
							lb.TextScaled = true
							lb.Font = Enum.Font.GothamBold
							lb.TextColor3 = if isFleet then Color3.fromRGB(255, 190, 120) else Color3.fromRGB(190, 235, 255)
							lb.TextStrokeTransparency = 0.3
							lb.Text = if isFleet then ("⚑ " .. def.name) else ("⛵ " .. (tf.names and tf.names[id] or "교역선"))
							lb.Parent = bb
							bb.Adornee = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
							bb.Parent = m
							tag = bb
						end)
						table.insert(traffic, { m = m, rot = CFrame.new(-mbase.Position) * mbase, y = my, home = home, yaw = yawT, speed = if isFleet then trng:NextNumber(9, 14) else trng:NextNumber(5, 9), phase = i * 1.3, fleet = isFleet })
					end
				end
			end
		end
	end
	-- 한 항해에 하나의 강수 장치만 유지한다.
	local precipAnchor, precip, hailAnchor, hailBurst
	if weather.kind then
		local snow, hail = weather.kind == "snow", weather.kind == "hail"
		precipAnchor = part(folder, Vector3.new(96, 0.25, 96), CFrame.new(ORIGIN), Color3.new(1, 1, 1))
		precipAnchor.Name = "VoyagePrecipitationSource"
		precipAnchor.Transparency = 1
		precip = Instance.new("ParticleEmitter")
		precip.Name = "VoyagePrecipitation"
		precip.Texture = FOAM
		precip.Rate = 0
		precip.EmissionDirection = Enum.NormalId.Bottom
		precip.Speed = if snow then NumberRange.new(9, 17) elseif hail then NumberRange.new(58, 77) else NumberRange.new(79, 108)
		precip.Lifetime = if snow then NumberRange.new(1.6, 2.2) elseif hail then NumberRange.new(0.48, 0.66) else NumberRange.new(0.4, 0.57)
		precip.Acceleration = Vector3.new(if snow then 14 else 34, if snow then -1 else -30, 12)
		precip.SpreadAngle = if snow then Vector2.new(26, 20) else Vector2.new(9, 9)
		precip.Size = if snow then NumberSequence.new(0.45, 0.28) elseif hail then NumberSequence.new(0.64, 0.43) else NumberSequence.new(1.35, 0.7)
		precip.Color = ColorSequence.new(if hail or snow then Color3.fromRGB(235, 246, 255) else Color3.fromRGB(181, 215, 234))
		precip.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(0.76, 0.32), NumberSequenceKeypoint.new(1, 1) })
		if weather.kind == "rain" then
			precip.Orientation = Enum.ParticleOrientation.VelocityParallel
			precip.Squash = NumberSequence.new(-0.72)
		end
		precip.Parent = precipAnchor
		if hail then
			hailAnchor, hailBurst = spray(NumberRange.new(0.16, 0.3), NumberSequence.new(0.45, 0.75), NumberSequence.new(0.25, 1), Vector3.new(0, -42, 0))
			hailAnchor.Size = Vector3.new(31, 0.25, 18)
			hailBurst.EmissionDirection = Enum.NormalId.Top
			hailBurst.Speed = NumberRange.new(3, 9)
		end
	end
	local mobile = UserInputService.TouchEnabled
	local lastWeatherText, flashUntil = "", 0

	-- 게임 시작 연출(intro): 제목·자막과 주인공 초상을 얹고, 해 질 녘 빛으로 항해한다
	local subLabel, introIdx, introLines = nil, 0, nil
	if info.intro then
		introLines = info.intro.lines
		title.Text = info.intro.title or ""
		dayLabel.Visible = false
		barBack.Visible = false
		subLabel = title:Clone()
		subLabel.AnchorPoint = Vector2.new(0.5, 0)
		subLabel.Position = UDim2.new(0.5, 0, 1, -150)
		subLabel.Size = UDim2.new(0.74, 0, 0, 90)
		subLabel.TextSize = 24
		subLabel.TextWrapped = true
		subLabel.Text = ""
		subLabel.TextTransparency = 1
		subLabel.ZIndex = 6
		subLabel.Parent = gui
		if info.intro.portrait then
			pcall(info.intro.portrait, gui)
		end
	end

	-- 카메라 (항해 조명 소유권은 장면 구성 시작 때 확보)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 66

	local function ui(k, t)
		bar.Size = UDim2.fromScale(k, 1)
		local day = math.clamp(math.ceil(k * info.days), 1, math.max(info.days, 1))
		dayLabel.Text = string.format("항해 %d일째 / %d일%s", day, info.days, lastWeatherText)
		Lighting.ClockTime = if folder:GetAttribute("VoyageNativeSeaLegend") == "umibozu" then 21.5 + k * 1.6 elseif info.intro then 16.2 + k * 2 else 8 + k * math.clamp(info.days * 1.6, 3, 11)
		if subLabel and #introLines > 0 then
			local per = (duration - 2) / #introLines
			local idx = math.clamp(math.floor((t - 1) / per) + 1, 1, #introLines)
			if idx ~= introIdx then
				introIdx = idx
				subLabel.Text = introLines[idx]
			end
			local ph = math.clamp(((t - 1) % per) / per, 0, 1)
			subLabel.TextTransparency = 1 - math.clamp(math.min(ph / 0.15, (1 - ph) / 0.15, 1), 0, 1)
			subLabel.TextStrokeTransparency = 0.4 + 0.6 * subLabel.TextTransparency
		end
	end

	-- 페이드 인
	task.spawn(function()
		for i = 1, 12 do
			fade.BackgroundTransparency = i / 12
			task.wait(0.03)
		end
		fade.Visible = false
	end)

	-- [목적지 표시 · 2026-11-28] 도착 지점에 금빛 빛기둥 + 이름·남은 거리, 화면 밖이면 가장자리 화살표.
	-- 의뢰 목적지면 📜. 항해 경로·속도·판정은 그대로.
	local beacon, edgeArrow, beaconLabel = nil, nil, nil
	if not info.intro then
		local endPos = positionAt(pts, cum, total)
		-- 기본 도형 없이 지형 Attachment 에 빌보드만 단다(AGENTS.md 도형 금지)
		beacon = Instance.new("Attachment")
		beacon.Name = "VoyageDestinationBeacon"
		beacon.Parent = workspace.Terrain
		beacon.WorldPosition = (if helm then helmDest else endPos) + Vector3.new(0, 4, 0)
		folder.Destroying:Connect(function() if beacon then beacon:Destroy() end end)
		local bb = Instance.new("BillboardGui")
		bb.Name = "BeaconBillboard"
		bb.Size = if manual or helm then UDim2.fromOffset(132, 108) else UDim2.fromOffset(132, 68)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 60, 0)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.MaxDistance = 100000
		bb.Adornee = beacon
		bb.Parent = folder
		local pillar = Instance.new("ImageLabel")
		pillar.AnchorPoint = Vector2.new(0.5, 0)
		pillar.Position = UDim2.new(0.5, 0, 0, 40)
		pillar.Size = UDim2.new(0, if manual or helm then 10 else 6, 1, -40)
		pillar.ImageTransparency = if manual or helm then 0.35 else 0.72
		pillar.BackgroundColor3 = Color3.fromRGB(255, 214, 110)
		pillar.BackgroundTransparency = 1
		pillar.BorderSizePixel = 0
		local okIdsB, IdsB = pcall(function() return require(script.Parent:WaitForChild("AssetIds", 3)) end)
		local beam = okIdsB and IdsB["CardArt/ui_quest_beacon"]
		-- 승인 원화가 없으면 불투명 사각형 대신 목적지 이름과 가장자리 안내만 남긴다.
		pillar.Visible = beam ~= nil
		if beam then pillar.Image = "rbxassetid://" .. tostring(beam) end
		pillar.Parent = bb
		local pg = Instance.new("UIGradient")
		pg.Rotation = 90
		pg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(0.6, 0.62), NumberSequenceKeypoint.new(1, 0.28) })
		pg.Parent = pillar
		beaconLabel = Instance.new("TextLabel")
		beaconLabel.Size = UDim2.new(1, 0, 0, 40)
		beaconLabel.BackgroundTransparency = 1
		beaconLabel.Font = Enum.Font.GothamBlack
		beaconLabel.TextSize = 14
		beaconLabel.TextColor3 = Color3.fromRGB(255, 236, 190)
		beaconLabel.TextStrokeTransparency = 0.3
		beaconLabel.TextWrapped = true
		beaconLabel.Parent = bb
		edgeArrow = Instance.new("TextLabel")
		edgeArrow.Name = "VoyageDestinationArrow"
		edgeArrow.AnchorPoint = Vector2.new(0.5, 0.5)
		edgeArrow.Size = UDim2.fromOffset(150, 46)
		edgeArrow.BackgroundColor3 = Color3.fromRGB(46, 34, 24)
		edgeArrow.BackgroundTransparency = 0.15
		edgeArrow.Font = Enum.Font.GothamBold
		edgeArrow.TextSize = 14
		edgeArrow.TextColor3 = Color3.fromRGB(255, 220, 130)
		edgeArrow.Visible = false
		edgeArrow.Parent = gui
		local ac = Instance.new("UICorner")
		ac.CornerRadius = UDim.new(0, 10)
		ac.Parent = edgeArrow
	end
	-- 항해 중에도 '다음 할 일' 한 줄(도착하면 할 일)
	if info.nextStep and not info.intro then
		local ns = Instance.new("TextLabel")
		ns.Name = "VoyageNextStep"
		ns.AnchorPoint = Vector2.new(0.5, 0)
		ns.Position = UDim2.new(0.5, 0, 0, 98)
		ns.Size = if helm and camera.ViewportSize.X >= 520 then UDim2.new(1, -332, 0, 18) else UDim2.new(0.75, 0, 0, 18)
		ns.BackgroundColor3 = Color3.fromRGB(46, 34, 24)
		ns.BackgroundTransparency = 0.2
		ns.Font = Enum.Font.GothamBold
		ns.TextSize = 12
		ns.TextColor3 = Color3.fromRGB(255, 244, 222)
		ns.TextTruncate = Enum.TextTruncate.AtEnd
		ns.Text = "▶ 도착하면: " .. tostring(info.nextStep)
		ns.Parent = gui
		local nc = Instance.new("UICorner")
		nc.CornerRadius = UDim.new(0, 10)
		nc.Parent = ns
	end
	local beaconTick = 0

	local t = 0
	local yaw = yawOf(select(2, positionAt(pts, cum, 0)))
	local dist = 0
	local fading = false
	-- Frame temporaries must not consume the scene setup's local-register
	-- budget. The same calling thread still waits on Heartbeat before each step.
	local function applyVoyageFrame(dt, trackHold, trackTarget)
		local quality, visualScale = Pose.visualTier(), Pose.visualScale()
		t += dt
		beaconTick += dt
		if beacon and beaconTick > 0.2 then
			beaconTick = 0
			local leftDays = math.max(0, math.ceil((1 - dist / math.max(1, total)) * math.max(info.days or 1, 1)))
			beaconLabel.Text = (if info.questTarget then "📜 " else "⚓ ") .. tostring(info.toName or "목적지") .. string.format("\n남은 %d일", leftDays)
			local cam = workspace.CurrentCamera
			if cam then
				local sp, onScreen = cam:WorldToViewportPoint(beacon.WorldPosition + Vector3.new(0, 60, 0))
				local vp = cam.ViewportSize
				local inside = onScreen and sp.Z > 0 and sp.X > 0 and sp.X < vp.X and sp.Y > 0 and sp.Y < vp.Y
				edgeArrow.Visible = not inside
				if not inside then
					local cx, cy = vp.X / 2, vp.Y / 2
					local dx, dy = sp.X - cx, sp.Y - cy
					if sp.Z < 0 then dx, dy = -dx, -dy end
					local k = math.min(math.max(0, cx - 90) / math.max(1, math.abs(dx)), math.max(0, cy - 40) / math.max(1, math.abs(dy)))
					edgeArrow.Position = UDim2.fromOffset(cx + dx * k, cy + dy * k)
					local arrow = if math.abs(dx) > math.abs(dy) then (if dx > 0 then "▶" else "◀") else (if dy > 0 then "▼" else "▲")
					edgeArrow.Text = arrow .. " " .. tostring(info.toName or "목적지") .. string.format(" · %d일", leftDays)
				end
			end
		end
		local pos, dir
		local schoolHold = school and school:step(dist / total >= EVENT_AT, autoRing, lat)
		if helm then
			-- 수동 항해: 키·스틱으로 방향과 돛을 정하고, 바람에 따라 속도가 정해진다
			-- 스틱은 끝까지 안 밀어도 크게 돈다(곡선), 폰은 돛을 자동으로 맞춰 준다(스틱 아래로 당기면 감속)
			local steer = math.sign(stickX) * math.min(1, math.abs(stickX) * 1.5)
			local trimIn = stickY
			if mobile and trimIn >= -0.2 then
				trimIn = (1 - helmTrim) * 2
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
				steer -= 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
				steer += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
				trimIn += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
				trimIn -= 1
			end
			local toDest = helmDest - helmPos
			local remaining = Vector3.new(toDest.X, 0, toDest.Z).Magnitude
			if t > duration * 3.5 then
				autoOn = true -- 너무 오래 걸리면 자동 항해로 마무리한다
			end
			local hs = { x = helmPos.X, z = helmPos.Z, yaw = helmYaw, trim = helmTrim, speed = helmSpeed }
			if autoOn then
				steer, trimIn, tackSide = HelmPhys.autopilot(hs, helmDest.X, helmDest.Z, windFrom, tackSide)
			end
			local shoalList, currentList = {}, {}
			for _, c in helmShoals do
				table.insert(shoalList, { x = c.X, z = c.Z })
			end
			for _, cu in helmCurrents do
				table.insert(currentList, { x = cu.pos.X, z = cu.pos.Z, dx = cu.dir.X, dz = cu.dir.Z })
			end
			local seaNote = HelmPhys.step(hs, steer, trimIn, dt, {
				windFrom = windFrom, baseSpeed = speedNow * 1.2, steam = info.steam, t = t,
				shoals = shoalList, currents = currentList, turnGain = if mobile then 1.5 else 1,
			})
			helmYaw, helmTrim, helmSpeed = hs.yaw, hs.trim, hs.speed
			helmPos = Vector3.new(hs.x, helmPos.Y, hs.z)
			local fwd0 = Vector3.new(math.cos(helmYaw), 0, -math.sin(helmYaw))
			pos, dir = helmPos, fwd0
			toDest = helmDest - helmPos
			remaining = Vector3.new(toDest.X, 0, toDest.Z).Magnitude
			dist = if remaining < 55 then total else math.clamp(total * (1 - remaining / helmStartDist), 0, total * 0.995)
			-- HUD
			local relWind = math.abs(wrapAngle(helmYaw - windFrom))
			local wtxt = if info.steam then "증기 기관(바람 무관)" elseif relWind < math.rad(40) then "맞바람! 돛이 처져요" elseif relWind < math.rad(100) then "옆바람 · 빠름" else "뒷바람 · 순항"
			windLabel.Text = "바람: " .. wtxt
			speedLabel.Text = string.format("속도 %.0f노트 · 돛 %d%%", helmSpeed / 2, math.floor(helmTrim * 100))
			distLabel.Text = string.format("목적지까지 %d", math.floor(remaining))
			trimFill.Size = UDim2.fromScale(1, helmTrim)
			if modeBadge then modeBadge.Text = if autoOn then "자동 항해" else "직접 조종" end
			autoBtn.Text = if autoOn then "🎮 직접 조종" else "⚓ 자동 항해"
			helmMsg.Text = if seaNote ~= "" then seaNote elseif autoOn then "자동 항해 중" elseif relWind < math.rad(40) and not info.steam then "맞바람 — 방향을 옆으로 틀어요" else ""
			-- 미니맵: 동쪽=오른쪽, 북쪽(-Z)=위
			local mid = (pts[1] + helmDest) / 2
			local half = math.max(helmStartDist * 0.75, 260)
			local function toMap(w)
				local mx = math.clamp(0.5 + (w.X - mid.X) / (2 * half), 0.10, 0.90)
				local my = math.clamp(0.5 + (w.Z - mid.Z) / (2 * half), 0.10, 0.90)
				return UDim2.fromScale(mx, my)
			end
			mapFrame:FindFirstChild("Start").Position = toMap(pts[1])
			mapDest.Position = toMap(helmDest)
			mapShip.Position = toMap(helmPos)
			mapShip.Rotation = -math.deg(helmYaw)
			windArrow.Rotation = -math.deg(windFrom + math.pi)
		else
			dist = math.min(total, dist + (if schoolHold or trackHold then 0 else speedNow) * dt * (0.25 + 0.75 * math.min(t / 2, 1)) * (if manual and not autoRing then Rings.speedMult(tally.combo) * (if tally.stun > 0 then 0.6 else 1) * (if tally.boost > 0 then 1.35 else 1) * (Rings.currentAt(currentList, dist / total, lat)) else 1))
			pos, dir = positionAt(pts, cum, dist)
		end
		if manual then
			local push = 0
			if held.l or UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
				push -= 1
			end
			if held.r or UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
				push += 1
			end
			if workspace:GetAttribute("DevAutoPlay") and not autoRing then
				-- 개발용: 다음 고리 쪽으로 스스로 조종(캡처 검증 전용)
				for ni = nextRing, #ringList do
					if not ringList[ni].hazard then
						dragTarget = ringList[ni].lat
						break
					end
				end
			end
			if school and school.steerSide and (autoRing or not schoolHold or school.finishUntil or school.timedOut
				or dragTarget or push * school.steerSide < 0 or floatPush ~= 0) then
				school.steerSide = nil
			end
			if dragTarget then
				push = math.clamp((dragTarget - lat) * 3, -1, 1)
			elseif push == 0 and school and school.steerSide then
				-- Keep the same ship physics and lane threshold; the player still leads, casts and recalls.
				push = math.clamp((school.steerSide * 0.82 - lat) * 3, -1, 1)
			elseif push == 0 and trackTarget ~= nil then
				-- A deliberate approach tap moves the same ship/lateral helm as the existing controls.
				push = math.clamp((trackTarget - lat) * 3, -1, 1)
			end
			if floatPush ~= 0 then
				push = math.clamp(push + floatPush, -1, 1)
			end
			-- 조향: 목표 속도로 빠르게 따라붙고(반응 빠름) 손을 떼면 거의 바로 선다(관성 작음)
			latV += (push * 2.4 - latV) * math.min(1, dt * 11)
			-- 배가 조향 방향으로 기운다(배 몸통과 카메라가 같이 기울어 속도감이 난다)
			bankRoll += (-latV / 2.4 * 0.32 - bankRoll) * math.min(1, dt * 6)
			local steerDir = if push > 0 then 1 elseif push < 0 then -1 else 0
			if steerDir ~= 0 and steerDir ~= lastSteerDir and t - lastWhoosh > 0.45 then
				lastWhoosh = t
				Sfx.play("sfx_sail_fabric", 0.3, 0.95 + math.random() * 0.15, "sfx_sail")
			end
			lastSteerDir = steerDir
			lat = math.clamp(lat + latV * dt, -1, 1)
			if math.abs(lat) >= 1 then
				latV = 0
			end
			if autoRing then
				-- 자동 항해: 고리는 판정하지 않고 배는 항로 한가운데로 돌아온다
				dragTarget = nil
				lat += (0 - lat) * math.min(1, dt * 2)
				bandFrame.Visible = false
				scoreLabel.Text = "자동 항해 중"
				if modeBadge then modeBadge.Text = "자동 항해" end
				for _, ip in itemParts do
					if typeof(ip) == "Instance" then
						ip:Destroy()
					end
				end
				itemParts = {}
				nextItem = #itemList + 1
				for _, dpart in ringParts do
					if typeof(dpart) == "Instance" then
						for _, bp in dpart:GetDescendants() do
							if bp:IsA("BasePart") then
								bp.Transparency = 1
							end
						end
						if dpart:IsA("BasePart") then
							dpart.Transparency = 1
						end
					end
				end
				nextRing = #ringList + 1
			else
				if modeBadge then modeBadge.Text = "직접 항해" end
				tally.stun = math.max(0, tally.stun - dt)
				tally.boost = math.max(0, tally.boost - dt)
				do
					local _, cur = Rings.currentAt(currentList, dist / total, lat)
					if cur ~= curState then
						curState = cur
						if cur then
							ringPopup(if cur.fast then "순류! 가속 ×1.5" else "역류... 감속", if cur.fast then Color3.fromRGB(110, 245, 230) else Color3.fromRGB(235, 110, 170))
							Sfx.play(if cur.fast then "sfx_horn" else "sfx_creak", 0.4, if cur.fast then 1.4 else 0.8)
							fovBoost += if cur.fast then 6 else -3
						end
					end
				end
				while itemList[nextItem] and dist / total >= itemList[nextItem].at do
					local it = itemList[nextItem]
					local m = itemParts[nextItem]
					if Rings.hitItem(it, lat) then
						local chained = Rings.pickup(tally, it)
						if chained then
							task.delay(0.35, function()
								ringPopup(string.format("수집 연쇄 ×%d! 순풍", tally.chain), Color3.fromRGB(255, 240, 150))
								Sfx.play("sfx_horn", 0.5, 1.4)
							end)
						end
						local label, col = "코인!", Color3.fromRGB(255, 215, 90)
						if it.kind == "gem" then
							label, col = "보석 획득!", Color3.fromRGB(150, 230, 255)
						elseif it.kind == "chest" then
							label, col = "보물상자! 행운!", Color3.fromRGB(255, 226, 110)
						elseif it.kind == "bottle" then
							label, col = "행운의 순풍! 속도 UP", Color3.fromRGB(140, 255, 200)
						elseif it.kind == "buoy" then
							label, col = "부표 수리! 충격 해제", Color3.fromRGB(255, 170, 120)
						end
						burstAt(it.pos + Vector3.new(0, 2, 0), col, 28)
						ringPopup(label, col)
						Sfx.play(if it.kind == "chest" then "sfx_treasure_chest" elseif it.kind == "gem" then "sfx_card_ring" else "sfx_coin", 0.5, if it.kind == "coin" then 1.2 else 1)
						if m and m:IsA("Model") then
							m:Destroy()
							itemParts[nextItem] = false
						end
					else
						Rings.missItem(tally)
					end
					nextItem += 1
				end
				while ringList[nextRing] and dist / total >= ringList[nextRing].at do
					local r = ringList[nextRing]
					local ok = Rings.hit(r, lat)
					if r.hazard then
						ok = not ok -- 암초는 피해야 성공
					end
					local prevCombo = tally.combo
					Rings.record(tally, r, ok)
					if r.hazard and not ok then
						tally.stun *= (1 - crewHeal)
					end
					local part = ringParts[nextRing]
					local p3, d3 = positionAt(pts, cum, r.at * total)
					local hitPos = p3 + Vector3.new(-d3.Z, 0, d3.X) * r.lat * LATSCALE + Vector3.new(0, 8, 0)
					if r.hazard then
						if ok and Rings.nearMiss(r, lat) then
							Rings.recordNearMiss(tally)
							ringPopup("아슬아슬! 순풍", Color3.fromRGB(255, 235, 140))
							Sfx.play("sfx_skill_evade", 0.5, 1.2)
							fovBoost += 4
						end
						if not ok then
							redFlash()
							shakeAmp = 2.2
							burstAt(pos + Vector3.new(0, 4, 0), Color3.fromRGB(235, 245, 255), 40)
							ringPopup("암초 충돌!", Color3.fromRGB(255, 110, 90))
							Sfx.play("sfx_naval_hull_hit", 0.8, 1, "sfx_creak")
							Sfx.play("sfx_naval_splash", 0.8, 1, "sfx_splash")
						end
					elseif ok then
						local perfect = math.abs(lat - r.lat) <= Rings.radius(r) * 0.4
						burstAt(hitPos, if r.bonus then Color3.fromRGB(120, 230, 255) else Color3.fromRGB(255, 215, 90), if perfect then 36 else 18)
						local label = if perfect then "PERFECT!" else "GOOD"
						if tally.combo >= 3 then
							label = label .. string.format("  ×%d", tally.combo)
						end
						ringPopup(label, if perfect then Color3.fromRGB(255, 226, 110) else Color3.fromRGB(190, 240, 255))
						Sfx.play("sfx_coin", 0.45, math.min(1.5, 0.9 + tally.combo * 0.06))
						Sfx.play("sfx_sail_fabric", 0.35, 1.1 + math.min(tally.combo, 10) * 0.03, "sfx_sail")
						if perfect then
							Sfx.play("sfx_event_discovery", 0.3, 1.2 + math.min(tally.combo, 10) * 0.02, "sfx_bell")
						end
						if tally.combo == 5 then
							Sfx.play("sfx_horn", 0.5, 1.2)
						elseif tally.combo == 10 then
							Sfx.play("sfx_fanfare", 0.55, 1.1)
						end
					else
						shakeAmp = math.max(shakeAmp, 0.6)
						ringPopup(if prevCombo >= 3 then "콤보 끊김..." else "MISS", Color3.fromRGB(255, 150, 120))
						Sfx.play("sfx_rope_release", 0.45, 0.9, "sfx_creak")
					end
					if part and part:IsA("Model") then
						for _, bp in part:GetDescendants() do
							if bp:IsA("BasePart") then
								bp.Color = if ok then Color3.fromRGB(110, 240, 140) else Color3.fromRGB(240, 90, 80)
								bp.Transparency = 0.15
							end
						end
						task.delay(0.55, function()
							for _, bp in part:GetDescendants() do
								if bp:IsA("BasePart") then
									bp.Transparency = 1
								end
							end
						end)
					end
					nextRing += 1
				end
				local nr = nil
				for ni = nextRing, #ringList do
					if not ringList[ni].hazard then
						nr = ringList[ni]
						break
					end
				end
				bandFrame.Visible = nr ~= nil
				if nr then
					bandFrame.Size = UDim2.new(Rings.radius(nr) * 0.9, 0, 1, 0)
					bandFrame.Position = UDim2.fromScale(0.5 + nr.lat * 0.45, 0.5)
					bandFrame.BackgroundColor3 = if Rings.hit(nr, lat) then Color3.fromRGB(90, 220, 130) else Color3.fromRGB(230, 190, 80)
				end
				scoreLabel.Text = string.format("콤보 %d · 통과 %d/%d · 속도 ×%.2f%s", tally.combo, tally.hits, tally.total, Rings.speedMult(tally.combo), if tally.stun > 0 then " · 충돌!" elseif tally.boost > 0 then " · 순풍!" elseif curState then (if curState.fast then " · 순류!" else " · 역류") else "")
			end
			shipMark.Position = UDim2.fromScale(0.5 + lat * 0.45, 0.5)
			-- 해류 띠는 흐르듯 깜빡인다(순류는 앞으로, 역류는 뒤로 밝기가 흐른다)
			for _, cs in currentStrips do
				local ph = (if cs.fast then -1 else 1) * t * 4 + cs.k * 1.1
				cs.part.Transparency = 0.78 + 0.14 * math.sin(ph)
			end
			-- 물건은 둥실 떠서 돈다
			for ii = nextItem, math.min(#itemList, nextItem + 8) do
				local m, it = itemParts[ii], itemList[ii]
				if m and m:IsA("Model") and it then
					m:PivotTo(CFrame.new(it.pos + Vector3.new(0, math.sin(t * 2.4 + ii) * 0.6, 0)) * CFrame.Angles(0, t * 1.8 + ii, 0))
				end
			end
			-- 다가오는 고리는 맥동하며 빛난다
			for _, rp in ringPulse do
				local ahead = rp.at - dist / total
				if ahead > -0.02 and ahead < 0.2 and rp.glow.Transparency < 0.99 then
					local pulse = 0.5 + 0.5 * math.sin(t * 8 + rp.at * 30)
					rp.glow.Transparency = 0.7 + 0.2 * pulse
				end
			end
			-- 속도선과 시야각: 콤보가 쌓일수록 빨라 보인다
			do
				local want = if autoRing then 0 else math.min(tally.combo, 10) * 1.5
				fovBoost += (want - fovBoost) * math.min(1, dt * 3)
				if s_guide then
					if autoRing or tally.hits >= 4 then
						s_guide.arrow:Destroy()
						s_guide.hint:Destroy()
						s_guide = nil
						for _, sb in sideBtns do
							sb.BackgroundColor3 = Color3.fromRGB(40, 80, 130)
						end
					else
						local target = nil
						for ni = nextRing, #ringList do
							if not ringList[ni].hazard then
								target = ringList[ni]
								break
							end
						end
						local pulse = 0.5 + 0.5 * math.sin(t * 7)
						if target then
							local diff = target.lat - lat
							local inside = math.abs(diff) <= Rings.radius(target) * 0.7
							s_guide.arrow.Text = if inside then "✔ 좋아요!" elseif diff > 0 then "▶▶▶" else "◀◀◀"
							s_guide.arrow.TextTransparency = 0.1 + 0.3 * pulse
							for side, sb in sideBtns do
								local need = (side == "r" and diff > 0 or side == "l" and diff < 0) and not inside
								sb.BackgroundColor3 = if need then Color3.fromRGB(230, 180, 60):Lerp(Color3.fromRGB(255, 240, 150), pulse) else Color3.fromRGB(40, 80, 130)
							end
						end
					end
				end
				if s_comboGlow then
					local gl = if autoRing then 0 else math.clamp((tally.combo - 2) / 8, 0, 1)
					s_comboGlow.Transparency = 1 - 0.55 * gl * (0.75 + 0.25 * math.sin(t * 6))
				end
				if s_speedLines then
					local strength = if autoRing then 0 else math.clamp((tally.combo - 1) / 8, 0, 1)
					for _, ln in s_speedLines do
						if strength <= 0.02 then
							ln.f.BackgroundTransparency = 1
						else
							local u = (t * (1.4 + strength) + ln.ph) % 1
							local r0 = 0.28 + u * 0.7
							ln.f.Position = UDim2.fromScale(0.5 + math.cos(ln.ang) * r0 * 0.75, 0.5 + math.sin(ln.ang) * r0 * 0.5)
							ln.f.Size = UDim2.fromOffset(2, 26 + 90 * u * strength)
							ln.f.Rotation = math.deg(ln.ang) + 90
							ln.f.BackgroundTransparency = 1 - 0.45 * strength * (1 - math.abs(u - 0.5) * 2)
						end
					end
				end
			end
			pos = pos + Vector3.new(-dir.Z, 0, dir.X) * lat * LATSCALE
		end
		-- 뱃머리는 부드럽게 항로 방향으로 돈다
		do
			local targetYaw = yawOf(dir)
			local diff = (targetYaw - yaw + math.pi) % (math.pi * 2) - math.pi
			yaw += diff * math.min(1, dt * 2.2)
			heel += (math.clamp(diff, -0.6, 0.6) * 0.22 - heel) * math.min(1, dt * 2)
		end
		applyShip(pos, yaw, t)
		local phase = math.clamp((dist / total - weatherStart) / (weatherEnd - weatherStart), 0, 1)
		local weatherLevel = if weather == SEA_WEATHER.clear then 0 else math.sin(phase * math.pi) ^ 2
		-- 수동·자동 항해 모두 같은 환경음 루프를 사용한다. 강도는 10% 단위로만 갱신해 반복 트윈을 제한한다.
		if not info.intro then
			local comboGain = if manual and not autoRing then math.min(tally.combo, 10) * 0.045 else 0
			local weatherGain = weatherLevel * (0.09 + weather.rock * 0.24)
			local ambLevel = math.floor(math.clamp(0.55 + comboGain + weatherGain, 0, 1) * 10 + 0.5)
			if ambLevel ~= lastAmbLevel then
				lastAmbLevel = ambLevel
				Sfx.ambient({ "sfx_waves", "sfx_wind" }, ambLevel / 10)
			end
		end
		do
			local fwd = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
			local rgt = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
			local surface = Vector3.new(pos.X, waterline + 0.08, pos.Z)
			local cruise = if helm then helmSpeed else speedNow * (0.25 + 0.75 * math.min(t / 2, 1))
			local flow = math.clamp(cruise / SPEED, 0, 1.35)
			local roughness = weather.rock * weatherLevel
			local breakWave = flow > 0.18 and t >= nextBreak
			if breakWave then
				nextBreak = t + rng:NextNumber(0.48, 0.82) / math.max(0.45, flow + roughness * 0.35)
			end
			for _, jet in bowJets do
				local point = surface + fwd * shipLen * 0.40 + rgt * jet.side * shipLen * 0.115
				local sprayDirection = fwd * 0.26 + rgt * jet.side * (0.78 * bowFx.angle) + Vector3.new(0, 0.58, 0)
				jet.anchor.CFrame = CFrame.lookAt(point, point + sprayDirection)
				local jetRate = math.floor(flow * (15 + 10 * roughness) * visualScale)
				if jet.emitter.Rate ~= jetRate then jet.emitter.Rate = jetRate end
				local force = (8 + 11 * flow + 7 * roughness) * bowFx.speed
				jet.emitter.Speed = NumberRange.new(force * 0.57, force)
				if breakWave then
					jet.emitter:Emit(math.ceil((3 + 5 * flow + 4 * roughness) * visualScale))
				end
			end
			local stern = surface - fwd * shipLen * 0.41
			sternPart.CFrame = CFrame.lookAt(stern, stern - fwd + Vector3.new(0, 0.14, 0))
			local sternRate = math.floor(flow * 16 * visualScale)
			if sternEm.Rate ~= sternRate then sternEm.Rate = sternRate end
			for _, wake in trailParts do
				local point = stern + rgt * wake.side * shipLen * 0.14
				wake.anchor.CFrame = CFrame.new(point) * CFrame.Angles(0, yaw, 0)
				local trailEnabled = flow > 0.12
				if wake.trail.Enabled ~= trailEnabled then wake.trail.Enabled = trailEnabled end
			end
			fillChunksAround(pos, 1)
		end
		sea.CFrame = CFrame.new(pos.X, seaCenterY, pos.Z)

		local k = dist / total
		if info.seaLifeCapture ~= nil and k >= EVENT_AT then
			takeSeaLifeOffer(info, gui, folder, pos, dir, waterline, manual, function()
				return not skipped and not autoRing and not school and gui.Parent ~= nil and folder.Parent ~= nil
			end)
		end
		if t > nextGull and k < 0.4 then
			nextGull = t + rng:NextNumber(6, 12)
			Sfx.play("sfx_gull", 0.35)
		end
		for _, g in gulls do
			local visible = k < 0.3
			local gullParent = if visible then folder else nil
			if g.model.Parent ~= gullParent then g.model.Parent = gullParent end
			if visible then
				local a = t * g.speed + g.phase
				local gp = pos + Vector3.new(math.cos(a) * g.radius, g.height + math.sin(t + g.phase) * 2, math.sin(a) * g.radius)
				local cf = CFrame.lookAt(gp, gp + Vector3.new(-math.sin(a), 0, math.cos(a)))
				local bank = -0.16 + math.sin(t * 1.4 + g.phase) * 0.09
				if g.heading then
					-- 실제 진행 방향에 몸을 맞추고 날갯짓과 활공을 부드럽게 이어준다.
					g.model:PivotTo(cf * CFrame.Angles(0, 0, bank) * CFrame.Angles(0, g.heading, 0) * g.rot)
					local cycle = (t + g.phase) % 5.4
					local flap = if cycle < 2.1 then math.sin(cycle / 2.1 * math.pi) ^ 2 else 0
					for _, wing in g.wings do
						local angle = math.sin(cycle * 9.0 - wing.lag) * wing.amplitude * flap
						wing.bone.Transform = wing.rest * CFrame.fromAxisAngle(wing.axis, angle)
					end
				else
					g.model:PivotTo(cf * CFrame.Angles(0, math.pi / 2, bank) * g.rot)
				end
			end
		end

		-- 사건
		local ek = (k - EVENT_AT) / EVENT_LEN
		local active = ek > 0 and ek < 1
		if active and not evSoundDone then
			evSoundDone = true
			local k2 = ev.kind
			if k2 == "pirates" then
				Sfx.play("sfx_horn")
			elseif k2 == "storm" then
				Sfx.play("sfx_naval_wood", 0.38, 0.83, "sfx_creak")
			elseif k2 == "ghost" then
				Sfx.play("sfx_bell", 0.5, 0.7)
			elseif k2 == "merchant" or k2 == "blockade" then
				Sfx.play("sfx_horn", 0.6, 1.1)
			elseif k2 == "island" or k2 == "school" then
				Sfx.play("sfx_gull")
			elseif k2 == "reef" then
				Sfx.play("sfx_naval_ram", 0.52, 0.92, "sfx_creak")
				Sfx.play("sfx_naval_splash", 0.45, 1, "sfx_splash")
			elseif k2 == "rescue" then
				Sfx.play("sfx_bell", 0.5)
			end
		end
		local intensity = if active then math.sin(ek * math.pi) else 0
		local right = Vector3.new(math.sin(yaw), 0, math.cos(yaw)) -- 뱃머리 기준 오른쪽(+Z 쪽)
		lastWeatherText = string.format(" · %s · %s %s", region, season.name,
			if weatherLevel > 0.16 then weather.name else SEA_WEATHER.clear.name)
		local mist = weather.visibility < 350
		Lighting.FogStart = 600 * (1 - weatherLevel)
		Lighting.FogEnd = 2600 + (weather.visibility - 2600) * weatherLevel
		Lighting.FogColor = SEA_WEATHER.clear.fog:Lerp(weather.fog, weatherLevel)
		atmosphere.Color = SEA_WEATHER.clear.fog:Lerp(weather.fog, weatherLevel)
		atmosphere.Density = 0.25 + weatherLevel * (if mist then 0.34 else 0.16)
		atmosphere.Haze = (if weather == SEA_WEATHER.haze then 3.6 else 1.4) * weatherLevel
		-- [깊이별 색감/움직이는 구름] 실물 하늘과 먼 해무를 맞추되 0.2~0.35초마다만 갱신한다.
		if t >= nextSkyWeatherAt then
			nextSkyWeatherAt = t + (if quality <= 2 then 0.35 else 0.20)
			atmosphere.Decay = Color3.fromRGB(106, 148, 185):Lerp(weather.fog, weatherLevel * 0.52)
			skyClouds.Cover = math.clamp(0.24 + weatherLevel * (if weather.thunder then 0.53 else 0.35), 0.15, 0.79)
			skyClouds.Density = 0.34 + weatherLevel * 0.34
			skyClouds.Color = Color3.fromRGB(227, 237, 247):Lerp(weather.fog, weatherLevel * 0.78)
			-- 실제 항해 시각을 유지하면서 황혼에도 선체·돛·목재 재질을 구분할 수 있게 한다.
			local sun = math.clamp(math.sin((Lighting.ClockTime - 6) * math.pi / 12), 0, 1)
			Lighting.Ambient = Color3.fromRGB(109, 119, 143):Lerp(Color3.fromRGB(126, 132, 143), sun)
			Lighting.OutdoorAmbient = Color3.fromRGB(132, 147, 174):Lerp(Color3.fromRGB(165, 173, 183), sun)
			Lighting.Brightness = 1.05 + 0.95 * sun - 0.30 * weatherLevel
			Lighting.ExposureCompensation = 0.38 * (1 - sun) + 0.12 * weatherLevel
		end
		sea.Color = season.sea:Lerp(weather.sea, weatherLevel)
		rays.Intensity = season.rays * (1 - weatherLevel * 0.82)
		bloom.Enabled = quality >= 3
		bloom.Intensity = (0.24 + season.rays * 0.9) * (1 - weatherLevel * 0.55) * visualScale
		grade.TintColor = season.tint:Lerp(weather.fog:Lerp(Color3.new(1, 1, 1), 0.72), weatherLevel)
		grade.Saturation = 0.16 - weatherLevel * 0.32
		if precip then
			local high = if weather.kind == "snow" then 24 else 45
			local cloud = Vector3.new(pos.X, high, pos.Z)
			precipAnchor.CFrame = CFrame.new(cloud - right * 17)
			local precipRate = math.floor(weather.rate * weatherLevel * visualScale)
			if precip.Rate ~= precipRate then precip.Rate = precipRate end
		end
		if hailBurst then
			hailAnchor.CFrame = CFrame.new(pos.X, waterline + 0.16, pos.Z) * CFrame.Angles(0, yaw, 0)
			local hailRate = math.floor(weatherLevel * 22 * visualScale)
			if hailBurst.Rate ~= hailRate then hailBurst.Rate = hailRate end
		end
		if weather.thunder and weatherLevel > 0.42 and t > lightning then
			lightning = t + rng:NextNumber(2.0, 4.2)
			flashUntil = t + 0.11
			Sfx.play("sfx_ambience_storm", 0.36, rng:NextNumber(0.85, 1.08))
		end
		grade.Brightness = season.brightness - weatherLevel * (if weather == SEA_WEATHER.shower then 0.035 else 0.15)
			+ (if t < flashUntil then 0.29 else 0)
		do
			local rock = weather.rock * weatherLevel
			if rock > 0.02 then
				ship:PivotTo(ship:GetPivot() * CFrame.Angles(math.sin(t * 2.1) * 0.09 * rock, 0, math.sin(t * 1.7) * 0.12 * rock))
			end
		end
		if enemy then
			if active then
				-- 적선이 오른쪽 뒤에서 접근해 나란히 달린다
				local gap = 120 - 85 * math.min(1, ek * 2.2)
				local epos = pos + right * gap - Vector3.new(math.cos(yaw), 0, -math.sin(yaw)) * (40 * (1 - math.min(1, ek * 2)))
				local epose = CFrame.new(epos.X, enemyY + math.sin(t * 1.2) * 0.4, epos.Z) * CFrame.Angles(0, yaw + math.rad(8) * (1 - intensity), 0) * enemyRot
				enemy:PivotTo(epose)
				if ek > 0.35 and t > nextShot then
					nextShot = t + rng:NextNumber(0.25, 0.6)
					local fromEnemy = rng:NextNumber() < 0.5
					local at = if fromEnemy then epos - right * 6 + Vector3.new(0, 4, rng:NextNumber(-8, 8)) else pos + right * 6 + Vector3.new(0, 4, rng:NextNumber(-8, 8))
					cannonFlash(at)
					Sfx.play("sfx_naval_cannon", 0.5 + rng:NextNumber() * 0.3, 1, "sfx_cannon")
				end
				if ev.won == false and ek > 0.8 then
					-- 패배: 적이 가까이에 남는다
				end
			else
				-- 사건이 끝나면 승리는 적선이 가라앉고, 패배는 곁을 지나쳐 멀어진다
				if k >= EVENT_AT + EVENT_LEN then
					local sink = math.clamp((k - EVENT_AT - EVENT_LEN) / 0.12, 0, 1)
					local epos = pos + right * 35 - Vector3.new(math.cos(yaw), 0, -math.sin(yaw)) * (if ev.won then 20 else 20 + sink * 300)
					local drop = if ev.won then sink * 18 else 0
					enemy:PivotTo(CFrame.new(epos.X, enemyY - drop, epos.Z) * CFrame.Angles(if ev.won then sink * 0.6 else 0, yaw, 0) * enemyRot)
				else
					enemy:PivotTo(CFrame.new(pos.X, -500, pos.Z) * enemyRot)
				end
			end
		end
		for _, tr in traffic do
			-- 제 갈 길로 천천히 항해한다. 멀어지면 방향을 틀어 항로 근처로 돌아온다.
			tr.home += Vector3.new(math.cos(tr.yaw), 0, -math.sin(tr.yaw)) * tr.speed * dt
			if (tr.home - pos).Magnitude > 420 then
				local back = pos - tr.home
				tr.yaw = math.atan2(-back.Z, back.X) + math.sin(tr.phase) * 0.6
			end
			if (tr.home - pos).Magnitude < 520 then
				tr.m:PivotTo(CFrame.new(tr.home.X, tr.y + math.sin(t * 1.1 + tr.phase) * 0.45, tr.home.Z) * CFrame.Angles(0, tr.yaw, 0) * CFrame.Angles(math.sin(t * 0.9 + tr.phase) * 0.03, 0, math.sin(t * 0.7 + tr.phase) * 0.05) * tr.rot)
			else
				tr.m:PivotTo(CFrame.new(tr.home.X, -500, tr.home.Z))
			end
		end
		for _, e in escorts do
			local fwd = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
			local rgt = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
			local ep = pos - fwd * e.back + rgt * e.side
			e.m:PivotTo(CFrame.new(ep.X, e.y + math.sin(t * 1.2 + e.phase) * 0.4, ep.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.sin(t + e.phase) * 0.03, 0, math.sin(t * 0.8 + e.phase) * 0.05) * e.rot)
		end
		-- 사건 소품: 사건 구간에 가까워질 때만 보인다
		do
			local fwd = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
			local near = ek > -0.25 and ek < 1.25
			updateEventProps(props, pos, fwd, right, yaw, k, total, t, ek, active, near, EVENT_AT + EVENT_LEN / 2)
			if school then
				local r = school.status
				local now = workspace:GetServerTimeNow()
				local shown = schoolHold and r.stage == "active" and now >= r.spout and now < r.recover
				local diving = shown and now >= r.dive
				local target = pos + fwd * (if diving then 51 else 91) + right * (r.largeSide * LATSCALE - lat * LATSCALE)
				local depth = if diving then school.whale.swimDepth * math.clamp((now - r.dive) / 0.55, 0, 1) else 0
				local h = if shown then school.whale.y - depth else -500
				school.whale.m:PivotTo(CFrame.new(target.X, h, target.Z) * CFrame.Angles(0, yaw + school.whale.yaw, 0))
				for _, joint in school.whale.swimJoints do
					joint.bone.Transform = joint.rest * CFrame.fromAxisAngle(joint.axis, math.sin(t * 2.6 - joint.phase) * joint.amplitude)
				end
				for _, spray in { school.plume, school.mist } do
					spray.m:PivotTo(CFrame.new(target.X, waterline + 1, target.Z))
					spray.spray.Enabled = shown and (now - r.spout < 1.2 or diving and now - r.dive < 0.6)
				end
			end
			for _, f in fish do
				local u = (t * 0.9 + f.phase) % 3 -- 3초 주기로 한 번 뛴다
				local jump = if u < 1 and active and (not info.fisheryTracks or school ~= nil) then math.sin(u * math.pi) else -1
				local p = pos + fwd * (f.along + (EVENT_AT + EVENT_LEN / 2 - k) * total * 0.3) + right * f.side
				if school and schoolHold then
					local r = school.status
					local now = workspace:GetServerTimeNow()
					local lane = if f.large then r.largeSide else -r.largeSide
					local pastDive = r.dive ~= nil and now >= r.dive
					local netReady = r.readyAt and math.clamp(1 - (r.readyAt - now) / 1.35, 0, 1) or 0
					local front = 98 - (if r.target == lane then 51 * netReady else 0)
					-- Anchor the split pockets to the route, not to the player's lateral steering.
					p = pos + fwd * (front + f.along * 0.34) + right * (lane * LATSCALE + (f.phase - 3) * 1.3 - lat * LATSCALE)
					local hidden = f.large and (pastDive or r.tookLarge) or not f.large and r.survivorUsed and r.net == nil and pastDive
					jump = if hidden then -1 else math.max(0.1, math.sin(u * math.pi)) * 0.35
				end
				f.m:PivotTo(CFrame.new(p.X, if jump >= 0 then jump * 7 + 0.5 else -500, p.Z) * CFrame.Angles(0, yaw + math.pi / 2, -(1 - jump) * 0.8))
			end

			if #extraKinds > 0 then
				local slot = math.floor(k * (#extraKinds + 1) * 1.0)
				local within = (k * (#extraKinds + 1)) % 1
				local kd = extraKinds[slot]
				if kd and within > 0.15 and within < 0.55 then
					banner2.Text = eventBanner[kd] or ""
					banner2.TextTransparency = 0.1
					banner2.TextStrokeTransparency = 0.4
				else
					banner2.TextTransparency = 1
					banner2.TextStrokeTransparency = 1
				end
			end
			banner.TextTransparency = 1 - math.clamp(intensity * 2.2, 0, 1)
			banner.TextStrokeTransparency = 1 - math.clamp(intensity * 1.6, 0, 0.6)
		end
		for i = #flashes, 1, -1 do
			local f = flashes[i]
			local age = os.clock() - f.born
			if age > 0.18 then
				f.part:Destroy()
				table.remove(flashes, i)
			else
				f.part.Transparency = 0.1 + age * 5
			end
		end

		-- [항해 카메라] 실제 선박 경계 밖에서 진행 방향을 바라본다.
		camera = workspace.CurrentCamera or camera
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		camera.FieldOfView = 70 + fovBoost
		-- 수동 항해의 좌우 중심축·고리 판정·기존 흔들림을 유지한다.
		do
			local heading = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
			-- 세로 화면은 좁은 가로 화각을 보상한다. 화면 회전에도 별도 경계 재계산 없이 대응.
			local aspect = math.max(0.25, camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y))
			local distance = cameraFit.back / math.min(1, aspect)
			-- 직접 조타와 고리 미션은 기존 정후방 시점을 유지한다.
			-- 자동 항해는 선측과 돛의 실루엣이 함께 보이는 선미 사선 구도.
			local cinematic = not manual and not helm
			local back = heading * CFrame.new(
				-distance * (if cinematic then 0.86 else 1),
				cameraFit.height,
				if cinematic then distance * 0.51 else 0
			)
			shakeAmp *= math.max(0, 1 - dt * 4)
			local shakeOff = Vector3.new(math.sin(t * 53) * shakeAmp, math.sin(t * 67) * shakeAmp, 0)
			-- 자동 항해에서는 선체 쪽으로 시선을 당겨 돛대만 남는 구도를 피한다.
			local target = heading * CFrame.new(
				cameraFit.ahead * (if cinematic then 0.20 else 1),
				cameraFit.focusY + math.sin(t * 1.3 + 0.6) * 0.3,
				0
			)
			camera.CFrame = CFrame.lookAt(back.Position + shakeOff + Vector3.new(0, math.sin(t * 1.3) * 0.5, 0), target.Position)
			camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, bankRoll * 0.55)
		end
		ui(k, t)

		if manual and not goShown and t > 0.3 then
			goShown = true
			ringPopup(if firstVisitFlag then "첫 항구! 직접 항해!" else "GO!", Color3.fromRGB(255, 240, 160))
			Sfx.play("sfx_horn", 0.5)
		end
		if k > 0.94 and manual and not resultShown and tally.total > 0 and not skipped then
			resultShown = true
			local sc = Rings.score(tally)
			local st = Rings.stars(sc)
			local panel = Instance.new("Frame")
			panel.AnchorPoint = Vector2.new(0.5, 0.5)
			panel.Position = UDim2.fromScale(0.5, 0.45)
			panel.Size = UDim2.new(0.75, 0, 0, 108)
			panel.BackgroundColor3 = Color3.fromRGB(12, 24, 40)
			panel.BackgroundTransparency = 0.2
			panel.ZIndex = 12
			panel.Parent = gui
			local pc = Instance.new("UICorner")
			pc.CornerRadius = UDim.new(0, 14)
			pc.Parent = panel
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 16
			lbl.TextColor3 = Color3.fromRGB(255, 232, 140)
			lbl.ZIndex = 13
			lbl.Text = string.format("%s\n통과 %d/%d  (%d%%)\n최고 콤보 %d · 충돌 %d", string.rep("★", st) .. string.rep("☆", 3 - st), tally.hits, tally.total, math.floor(sc * 100 + 0.5), tally.best, tally.crashes)
			lbl.Parent = panel
			Sfx.play(if st >= 2 then "sfx_fanfare" else "sfx_bell", 0.6)
		end
		if k > 0.93 and not fading then
			fading = true
			fade.Visible = true
			task.spawn(function()
				for i = 1, 10 do
					fade.BackgroundTransparency = 1 - i / 10
					task.wait(0.03)
				end
			end)
		end
	end

	-- Keep this in the frame's small outer block, away from setup's local-register budget.
	-- The old scene can play normally, or an explicit server-confirmed track choice mounts one native mode.
	do
		local rare, tracks
		local function mountRare(offer)
			if not info.rareSeaSubmit then return nil end
			local guiService = game:GetService("GuiService")
			return require(script.Parent:WaitForChild("RareSeaObservationScene")).new(folder, hint, offer, info.rareSeaSubmit, {
				library = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets"),
				assetIds = require(script.Parent:WaitForChild("AssetIds")),
				spawn = task.spawn, now = function() return workspace:GetServerTimeNow() end,
				reduced = function() return guiService.ReducedMotionEnabled end,
				instance = Instance.new, v3 = Vector3.new, v2 = Vector2.new,
				cframe = CFrame.new, angles = CFrame.Angles,
				sequence = NumberSequence.new, range = NumberRange.new, emissionTop = Enum.NormalId.Top,
			})
		end
		if manual and info.fisheryTracks and info.fisheryTrackSubmit and not (ev.school or ev.rareObservation or info.seaLifeCapture) then
			local function sampleTrackAhead(ahead)
				return positionAt(pts, cum, math.min(total, dist + ahead))
			end
			local guiService = game:GetService("GuiService")
			local ok, controller = pcall(function()
				local module = script.Parent:FindFirstChild("VoyageFisheryTrackScene")
				return module and require(module).new(gui, folder, terrain, info.fisheryTracks, info.fisheryTrackSubmit, {
					instance=Instance.new, color=Color3.fromRGB, ud2=UDim2.new, ud=UDim.new, v2=Vector2.new, v3=Vector3.new,
					colors=ColorSequence.new, numbers=NumberSequence.new, bold=Enum.Font.GothamBold,
					spawn=task.spawn, delay=task.delay, serverTime=function() return workspace:GetServerTimeNow() end,
					reduced=function() return guiService.ReducedMotionEnabled end, pathAhead=sampleTrackAhead,
				})
			end)
			if ok then tracks = controller end
		elseif manual and ev.rareObservation and not (ev.school or info.seaLifeCapture) then
			rare = mountRare(ev.rareObservation)
		end
		while not skipped and dist < total and gui.Parent do
			local dt = RunService.Heartbeat:Wait()
			if skipped or not gui.Parent then break end
			-- Hold route progression during the visible voluntary track; steering and water still update.
			applyVoyageFrame(dt, not autoRing and ((tracks and tracks.active and not tracks.done) or pendingSchool ~= nil),
				tracks and not tracks.done and tracks.approachTarget or nil)
			if tracks then
				if not tracks.done then
					tracks:step(dist / total >= EVENT_AT, autoRing or workspace:GetAttribute("DevAutoPlay") == true,
						ship:GetPivot().Position, dist, waterline)
				elseif tracks.entry then
					local entry = tracks.entry
					tracks.entry = nil
					if not (skipped or autoRing or workspace:GetAttribute("DevAutoPlay") == true) then
						-- The original mode, its actual models and transaction are not created by the wake.
						if entry.kind == "shoal" and info.mountFishSchool then
							local ok, mounted = pcall(info.mountFishSchool, entry.data)
							if not (ok and mounted) and entry.data.manualOnly then
								local now = os.clock()
								pendingSchool = { offer = entry.data, retryAt = now + 0.4, untilTime = now + 5 }
								schoolWaitLabel = title:Clone()
								schoolWaitLabel.Position, schoolWaitLabel.Size = banner.Position, banner.Size
								schoolWaitLabel.Text, schoolWaitLabel.TextSize = "조업 모형 불러오는 중", 16
								schoolWaitLabel.TextTransparency, schoolWaitLabel.TextStrokeTransparency = 0, 0.5
								schoolWaitLabel.Parent = gui
							end
						elseif entry.kind == "ordinary" then info.seaLifeCapture = entry.data
						elseif entry.kind == "rare" then
							local ok, mounted = pcall(mountRare, entry.data)
							if ok then rare = mounted end
						end
					end
				end
			end
			if pendingSchool then
				local now = os.clock()
				if autoRing or workspace:GetAttribute("DevAutoPlay") == true or now >= pendingSchool.untilTime then
					local id = pendingSchool.offer.id
					pendingSchool = nil
					schoolWaitLabel.Text = "조업 모형을 불러오지 못해 항해를 계속해요"
					task.delay(3, function() if schoolWaitLabel.Parent then schoolWaitLabel:Destroy() end end)
					task.spawn(function() pcall(info.fishSchoolAction, id, "leave") end)
				elseif now >= pendingSchool.retryAt then
					pendingSchool.retryAt = now + 0.4
					local ok, mounted = pcall(info.mountFishSchool, pendingSchool.offer)
					if ok and mounted then
						pendingSchool = nil
						schoolWaitLabel:Destroy()
					end
				end
			end
			if rare and not rare.done then
				rare:step(dist / total >= EVENT_AT, autoRing or workspace:GetAttribute("DevAutoPlay") == true, ship:GetPivot(), yaw, waterline, lat, latV, dt, speedNow)
			end
		end
		if tracks then tracks.close(true) end
		if rare then rare.close(true) end
		info.mountFishSchool = nil
	end

	-- 결과 패널을 잠깐 읽게 둔다
	if resultShown and not skipped and gui.Parent then
		local waited = 0
		while waited < 2.4 and not skipped and gui.Parent do
			waited += RunService.Heartbeat:Wait()
		end
	end
	-- 정리
	camera.CameraType = saved.camType
	camera.FieldOfView = saved.camFov
	Lighting.ClockTime = saved.clock
	Lighting.FogEnd = saved.fogEnd
	Lighting.FogStart = saved.fogStart
	Lighting.FogColor = saved.fogColor
	Lighting.Ambient, Lighting.OutdoorAmbient = saved.ambient, saved.outdoorAmbient
	Lighting.Brightness, Lighting.ExposureCompensation = saved.brightness, saved.exposure
	Lighting.ShadowSoftness = saved.shadowSoftness
	for effect, enabled in saved.portEffects do
		if effect.Parent == Lighting then effect.Enabled = enabled end
	end
	if savedAtmosphere and atmosphere.Parent then
		atmosphere.Color, atmosphere.Decay = savedAtmosphere.color, savedAtmosphere.decay
		atmosphere.Density, atmosphere.Offset = savedAtmosphere.density, savedAtmosphere.offset
		atmosphere.Haze, atmosphere.Glare = savedAtmosphere.haze, savedAtmosphere.glare
	elseif not originalAtmosphere then atmosphere:Destroy() end
	if savedSkyClouds and skyClouds.Parent then
		skyClouds.Cover, skyClouds.Density, skyClouds.Color = savedSkyClouds.cover, savedSkyClouds.density, savedSkyClouds.color
	elseif not originalSkyClouds then skyClouds:Destroy() end
	grade:Destroy()
	bloom:Destroy()
	rays:Destroy()
	workspace:SetAttribute("VoyageActive", nil)
	-- 깔았던 물을 걷어 낸다
	for _, cf in filledChunks do
		pcall(function()
			terrain:FillBlock(cf, Vector3.new(CH, 8, CH), Enum.Material.Air)
		end)
	end
	pcall(function()
		terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = savedWater.c, savedWater.t, savedWater.r
		terrain.WaterWaveSize, terrain.WaterWaveSpeed = savedWater.ws, savedWater.wsp
	end)
	for _, cn in helmConns do
		cn:Disconnect()
	end
	table.clear(helmConns)
	-- [항해 정리] 숨겨진 갈매기는 폴더 밖에 있으므로 명시적으로 제거한다.
	for _, g in gulls do
		if not g.model.Parent then g.model:Destroy() end
	end
	folder:Destroy()
	gui:Destroy()
	if manual and not skipped and tally.total > 0 then
		return Rings.score(tally), tally.hits, tally.total
	end
	return nil
end

return VoyageScene
