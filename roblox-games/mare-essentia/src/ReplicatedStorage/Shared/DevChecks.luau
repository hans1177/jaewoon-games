--!nonstrict
-- DevChecks.luau · Studio 촬영 중 자동 판정 (바이브 엔진 v3 · 2026-11-29 오너: "바이브 엔진 고도화 … 모두 적용")
-- 사람 눈 대신 숫자로 판정한다. 게임 규칙·저장과 무관하고, 촬영 스크립트가 부를 때만 돈다.
-- 각 검사는 "CHECK <이름>=PASS|FAIL <내용>" 한 줄을 돌려준다 → studio_report.py 가 표로 모아 합격/불합격을 낸다.
-- 사용(스크립트 단계): return require(game.ReplicatedStorage.Shared.DevChecks).all()
--                     return require(game.ReplicatedStorage.Shared.DevChecks).ui()  (하나만)

local Players = game:GetService("Players")
local C = {}

local function line(name, ok, detail)
	return string.format("CHECK %s=%s %s", name, if ok then "PASS" else "FAIL", detail or "")
end

local function rectOf(g)
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return p.X, p.Y, p.X + s.X, p.Y + s.Y, s.X * s.Y
end
local function shown(g)
	local x = g
	while x and x:IsA("GuiObject") do
		if not x.Visible then return false end
		x = x.Parent
	end
	if x and x:IsA("LayerCollector") and not x.Enabled then return false end
	return true
end

-- 1) 화면 겹침·화면 밖·글자 넘침
-- 화면 직속 '창' 단위(ScreenGui 의 바로 아래 자식)만 비교한다. 전체 화면 덮개(90%↑)·배경은 제외.
function C.ui(ignore: { string }?)
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return line("ui", true, "no-gui") end
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local skip = {}
	for _, n in ignore or {} do skip[n] = true end
	local panels = {}
	for _, sg in pg:GetChildren() do
		if sg:IsA("ScreenGui") and sg.Enabled then
			for _, g in sg:GetChildren() do
				if g:IsA("GuiObject") and shown(g) and not skip[g.Name] then
					local _, _, _, _, area = rectOf(g)
					local full = area >= vp.X * vp.Y * 0.9
					local tiny = area < 400
					local seeThrough = g.BackgroundTransparency >= 0.99 and not g:IsA("ImageLabel") and not g:IsA("ImageButton") and #g:GetChildren() == 0
					if not full and not tiny and not seeThrough then table.insert(panels, { g = g, layer = sg.DisplayOrder, z = g.ZIndex }) end
				end
			end
		end
	end
	local overlaps, off, overflow = {}, {}, {}
	for i = 1, #panels do
		local a = panels[i]
		local ax0, ay0, ax1, ay1, aa = rectOf(a.g)
		-- 화면 밖: 25% 넘게 나가면
		local vx = math.max(0, math.min(ax1, vp.X) - math.max(ax0, 0))
		local vy = math.max(0, math.min(ay1, vp.Y) - math.max(ay0, 0))
		if aa > 0 and (vx * vy) / aa < 0.75 then table.insert(off, a.g.Name) end
		for j = i + 1, #panels do
			local b = panels[j]
			local bx0, by0, bx1, by1, ba = rectOf(b.g)
			local ix = math.max(0, math.min(ax1, bx1) - math.max(ax0, bx0))
			local iy = math.max(0, math.min(ay1, by1) - math.max(ay0, by0))
			local share = (ix * iy) / math.max(1, math.min(aa, ba))
			if share > 0.2 then table.insert(overlaps, string.format("%s×%s(%d%%)", a.g.Name, b.g.Name, math.floor(share * 100))) end
		end
	end
	-- 글자 넘침: 보이는 글자칸 중 TextFits=false (자동 크기·줄바꿈 칸 제외)
	for _, d in pg:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and #overflow < 12 and d.Text ~= "" and not d.TextScaled and not d.TextWrapped
			and d.AutomaticSize == Enum.AutomaticSize.None and d.TextTruncate == Enum.TextTruncate.None and shown(d) then
			local ok, fits = pcall(function() return d.TextFits end)
			if ok and fits == false then table.insert(overflow, d.Name) end
		end
	end
	local ok = #overlaps == 0 and #off == 0
	return line("ui", ok, string.format("panels=%d overlap=%d[%s] offscreen=%d[%s] textOverflow=%d[%s]",
		#panels, #overlaps, table.concat(overlaps, ",", 1, math.min(#overlaps, 6)), #off, table.concat(off, ",", 1, math.min(#off, 6)),
		#overflow, table.concat(overflow, ",", 1, math.min(#overflow, 6))))
end

local function scene()
	return workspace:FindFirstChild("PortScene")
end

-- 2) 손에 든 물건: 손(붙인 관절)에서 2.5스터드 안에 있어야 한다
function C.props()
	local f = scene()
	if not f then return line("props", true, "no-scene") end
	local n, bad, names = 0, 0, {}
	for _, m in f:GetDescendants() do
		if m:IsA("Model") and (m.Name == "NpcActivityProp" or m.Name == "NpcWorkProp") then
			local part = m:FindFirstChildWhichIsA("BasePart", true)
			if part and part.Transparency < 0.99 then
				n += 1
				local weld = part:FindFirstChildOfClass("WeldConstraint")
				local mount = weld and weld.Part0
				local cf, size = m:GetBoundingBox()
				local reach = math.max(2.5, math.max(size.X, size.Y, size.Z) * 0.75)
				if not mount or (cf.Position - mount.Position).Magnitude > reach then
					bad += 1
					if #names < 6 then table.insert(names, (m.Parent and m.Parent:GetAttribute("HeldProp") or m.Name) .. string.format("@%.1f", if mount then (cf.Position - mount.Position).Magnitude else -1)) end
				end
			end
		end
	end
	return line("props", bad == 0, string.format("held=%d far=%d [%s]", n, bad, table.concat(names, ",")))
end

-- 3) 관절: 팔꿈치가 반대로 크게 꺾였는지(0.6rad 넘게 뒤로). Pose 는 팔꿈치를 음(-)의 각으로 굽힌다.
-- 무릎은 리그마다 축 부호가 달라 오판이 많아 세지 않는다.
function C.joints()
	local f = scene()
	if not f then return line("joints", true, "no-scene") end
	local rigs, bad, names = 0, 0, {}
	for _, h in f:GetDescendants() do
		if h:IsA("Humanoid") then
			local m = h.Parent
			rigs += 1
			for _, j in m:GetDescendants() do
				if j:IsA("Motor6D") and string.find(j.Name, "Elbow", 1, true) then
					local x = j.Transform:ToEulerAnglesXYZ()
					local sign = j:GetAttribute("NpcPitchSign") or 1
					local back = x * sign > 0.6
					if back then
						bad += 1
						if #names < 6 then table.insert(names, m.Name .. "." .. j.Name) end
					end
				end
			end
		end
	end
	return line("joints", bad == 0, string.format("rigs=%d reversed=%d [%s]", rigs, bad, table.concat(names, ",")))
end

-- 4) 발: 사람 발바닥이 땅에서 0.8스터드 넘게 떠 있으면
function C.feet()
	local f = scene()
	if not f then return line("feet", true, "no-scene") end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local n, floating, names = 0, 0, {}
	for _, h in f:GetDescendants() do
		if h:IsA("Humanoid") then
			local m = h.Parent
			local foot = m:FindFirstChild("LeftFoot", true) or m:FindFirstChild("RightFoot", true)
			if foot and foot:IsA("BasePart") and foot.Transparency < 0.99 then
				n += 1
				params.FilterDescendantsInstances = { m }
				local hit = workspace:Raycast(foot.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -6, 0), params)
				local gap = if hit then (foot.Position.Y - foot.Size.Y * 0.5) - hit.Position.Y else 6
				if gap > 0.8 then
					floating += 1
					if #names < 6 then table.insert(names, string.format("%s@%.1f", m.Name, gap)) end
				end
			end
		end
	end
	-- 앉은 사람·기수 등 일부는 뜰 수 있어 10% 까지는 통과
	return line("feet", floating <= math.max(1, n * 0.1), string.format("people=%d floating=%d [%s]", n, floating, table.concat(names, ",")))
end

-- 5) 주민이 건물 속: 허리 높이에서 사방 1.2스터드 안에 다른 큰 물체(건물)가 있으면
function C.inside()
	local f = scene()
	if not f then return line("inside", true, "no-scene") end
	local params = OverlapParams.new()
	params.FilterType = Enum.FilterType.Exclude
	local n, inside, names = 0, 0, {}
	for _, m in f:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("ResidentName") then
			local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			if root then
				n += 1
				params.FilterDescendantsInstances = { m }
				local hits = workspace:GetPartBoundsInRadius(root.Position + Vector3.new(0, 1, 0), 0.6, params)
				for _, p in hits do
					local big = p.Size.Magnitude > 8 and p.CanCollide ~= false and p.Transparency < 0.5
					local floorish = p.Size.Y < 1.2
					local other = p:FindFirstAncestorWhichIsA("Model")
					if big and not floorish and not (other and other:FindFirstChildOfClass("Humanoid")) then
						inside += 1
						if #names < 6 then table.insert(names, tostring(m:GetAttribute("ResidentName")) .. ">" .. tostring(other and other.Name or p.Name)) end
						break
					end
				end
			end
		end
	end
	return line("inside", inside <= math.max(1, n * 0.05), string.format("residents=%d inside=%d [%s]", n, inside, table.concat(names, ",")))
end

-- 6) 성능 예산(바이브 엔진 v4): 화면 속도·물체 수·메모리. 휴대폰은 예산 절반.
C.BUDGET = { fps = 40, parts = 30000, memoryMb = 2600, residents = 80 }
function C.perf()
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local phone = UserInputService.TouchEnabled
	local frames, t0 = 0, os.clock()
	local conn = RunService.Heartbeat:Connect(function() frames += 1 end)
	task.wait(2)
	conn:Disconnect()
	local fps = frames / math.max(0.01, os.clock() - t0)
	local f = scene()
	local parts, residents = 0, 0
	if f then
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then parts += 1 end
			if d:IsA("Model") and d:GetAttribute("ResidentName") then residents += 1 end
		end
	end
	local okMem, mem = pcall(function() return game:GetService("Stats"):GetTotalMemoryUsageMb() end)
	mem = if okMem then mem else 0
	local b = C.BUDGET
	local k = if phone then 0.5 else 1
	local bad = {}
	if fps < b.fps * (if phone then 0.75 else 1) then table.insert(bad, "fps") end
	if parts > b.parts * k then table.insert(bad, "parts") end
	if mem > b.memoryMb * (if phone then 0.6 else 1) then table.insert(bad, "memory") end
	if residents > b.residents * k then table.insert(bad, "residents") end
	return line("perf", #bad == 0, string.format("fps=%.0f parts=%d memMb=%.0f residents=%d phone=%s over=[%s]",
		fps, parts, mem, residents, tostring(phone), table.concat(bad, ",")))
end

-- 모두
function C.all(ignore)
	local out = {}
	for _, fn in { C.ui, C.props, C.joints, C.feet, C.inside, C.perf } do
		local ok, res = pcall(fn, ignore)
		table.insert(out, if ok then res else "CHECK error=FAIL " .. tostring(res))
	end
	return table.concat(out, " || ")
end

return C
