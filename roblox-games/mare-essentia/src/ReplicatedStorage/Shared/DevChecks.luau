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
			-- (v6 판정 기준 다듬기) 앉기·무릎 꿇기·기대기·말 탄 사람은 발이 뜨는 게 정상이라 세지 않는다
			local act = m:GetAttribute("Activity")
			local seated = act == "sit" or act == "kneel" or act == "lean" or m:GetAttribute("Mount") ~= nil or m:FindFirstAncestor("RoyalGuard") ~= nil
			if foot and foot:IsA("BasePart") and foot.Transparency < 0.99 and not seated then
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
	params.FilterType = Enum.RaycastFilterType.Exclude -- (v6) Enum.FilterType 은 없는 이름이라 오류였음(촬영 46233555572)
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
	-- (v6 판정 기준 다듬기) Studio 촬영 실행기는 화면 속도가 5~25, 메모리 3.7GB(편집기 포함)라
	-- 화면 속도·메모리는 Studio 에서는 기록만 하고 판정하지 않는다(물체 수·주민 수만 판정). 실제 기기에서만 판정.
	local studio = game:GetService("RunService"):IsStudio()
	if not studio and fps < b.fps * (if phone then 0.75 else 1) then table.insert(bad, "fps") end
	if parts > b.parts * k then table.insert(bad, "parts") end
	if not studio and mem > b.memoryMb * (if phone then 0.6 else 1) then table.insert(bad, "memory") end
	if residents > b.residents * k then table.insert(bad, "residents") end
	return line("perf", #bad == 0, string.format("fps=%.0f parts=%d memMb=%.0f residents=%d phone=%s over=[%s]",
		fps, parts, mem, residents, tostring(phone), table.concat(bad, ",")))
end


-- 7) 읽기 쉬움(v6 UI): 너무 작은 글자(11 미만)와 배경과 색이 비슷한 글자(대비 3:1 미만)
local function lum(c: Color3)
	local function ch(v)
		return if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * ch(c.R) + 0.7152 * ch(c.G) + 0.0722 * ch(c.B)
end
local function backOf(g)
	local x = g
	while x and x:IsA("GuiObject") do
		if x ~= g and x.BackgroundTransparency < 0.4 then return x.BackgroundColor3 end
		if x == g and g.BackgroundTransparency < 0.4 then return g.BackgroundColor3 end
		x = x.Parent
	end
	return nil
end
function C.readable()
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then return line("readable", true, "no-gui") end
	local small, low, names = 0, 0, {}
	for _, d in pg:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and shown(d) then
			if not d.TextScaled and d.TextSize < 11 then
				small += 1
				if #names < 6 then table.insert(names, "작음:" .. d.Name) end
			end
			local bg = backOf(d)
			if bg and d.TextStrokeTransparency > 0.6 then
				local a, b = lum(d.TextColor3), lum(bg)
				local ratio = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
				if ratio < 3 then
					low += 1
					if #names < 6 then table.insert(names, string.format("대비%.1f:%s", ratio, d.Name)) end
				end
			end
		end
	end
	return line("readable", small + low <= 3, string.format("small=%d lowContrast=%d [%s]", small, low, table.concat(names, ",")))
end

-- 8) 연출 흐름(v6 기획): 지금 보이는 화면층 이름들(자동 플레이 로봇이 단계마다 기록 → 기준과 비교)
function C.screens()
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local out = {}
	for _, g in (pg and pg:GetChildren() or {}) do
		if g:IsA("ScreenGui") and g.Enabled and g:GetAttribute("MareOverlay") and not g:GetAttribute("MarePersistent") then table.insert(out, g.Name) end
	end
	table.sort(out)
	return "FLOW " .. (if #out > 0 then table.concat(out, ",") else "-")
end

-- 9) 모델 점검표(v6 아트): 등록 모델 그룹마다 크기·부품 수·긴 축·원점 치우침
function C.models(groups: { string }?, limit: number?)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets")
	if not assets then return "MODELS none" end
	local out = {}
	-- 기본 묶음(에셋 검사가 에셋 이름으로 오해하지 않게 따로 둔다)
	local defaultGroups = string.split("Relics,Cargo", ",")
	for _, gname in groups or defaultGroups do
		local g = assets:FindFirstChild(gname)
		for _, m in (g and g:GetChildren() or {}) do
			if m:IsA("Model") and #out < (limit or 400) then
				local ok, cf, size = pcall(function() return m:GetBoundingBox() end)
				if ok then
					local parts = 0
					for _, d in m:GetDescendants() do if d:IsA("BasePart") then parts += 1 end end
					local long = if size.X >= size.Y and size.X >= size.Z then "X" elseif size.Y >= size.Z then "Y" else "Z"
					local off = (m:GetPivot().Position - cf.Position).Magnitude / math.max(0.01, size.Magnitude)
					table.insert(out, string.format("%s/%s %.2fx%.2fx%.2f p=%d long=%s pivot=%.2f", gname, m.Name, size.X, size.Y, size.Z, parts, long, off))
				end
			end
		end
	end
	return "MODELS " .. #out .. " || " .. table.concat(out, " || ")
end

-- ───── 선박·몹 (바이브 엔진 v7 · 2026-11-29 오너: "선박 몹 제작 중 … 바이브 도움되는 기능") ─────
-- 게임 코드(NavalBattle·FieldScene)는 건드리지 않고, 만들어진 모델만 숫자로 본다.

-- 10) 배 한 척 조립 검사: 떨어진 조각·고정 안 된 조각·앞 방향·물에 잠기는 정도·돛/대포 수
-- 원점(피벗)이 물높이라고 보고 잠김 비율을 잰다.
-- (v9 고침) 긴 축은 문제로 보지 않는다: NavalBattle 이 놓을 때 긴 쪽을 X축으로 돌린다(실측 36척 모두 X → 헛경보였음).
--   대신 ships() 에서 다른 배들과 긴 축이 다른 배만 '방향다름'으로 알린다. 안붙은조각은 놓인 모델(workspace)만 센다(보관 원본은 원래 안 고정).
function C.ship(m: Model, tag: string?)
	local ok, cf, size = pcall(function() return m:GetBoundingBox() end)
	if not ok then return line("ship", false, tostring(tag or m.Name) .. " no-bbox") end
	local parts, loose, far, sails, guns = 0, 0, 0, 0, 0
	local reach = size.Magnitude * 0.6
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			local n = string.lower(d.Name)
			-- v5 배 메시는 이름 끝이 원본 재질명이다(sail·iron·black·bronze …)
			if string.find(n, "sail", 1, true) then sails += 1 end
			if string.find(n, "cannon", 1, true) or string.find(n, "iron", 1, true) or string.find(n, "bronze", 1, true) then guns += 1 end
			if m:IsDescendantOf(workspace) and not d.Anchored and #d:GetJoints() == 0 and d ~= m.PrimaryPart then loose += 1 end
			if (d.Position - cf.Position).Magnitude > reach then far += 1 end
		end
	end
	local pivot = m:GetPivot()
	local axis = if size.X >= size.Z then "X" else "Z"
	local bottom = cf.Position.Y - size.Y * 0.5
	local sink = (pivot.Position.Y - bottom) / math.max(0.01, size.Y) -- 피벗 아래로 잠긴 높이 비율
	local bad = {}
	if far > 0 then table.insert(bad, "떨어진조각") end
	if loose > 0 then table.insert(bad, "안붙은조각") end
	if sink < -0.05 then table.insert(bad, "공중에뜸") elseif sink > 0.6 then table.insert(bad, "너무잠김") end
	if sails == 0 then table.insert(bad, "돛없음?") end
	-- 돛 없음은 노 젓는 배일 수 있어 경고만(실패로 세지 않음)
	local fail = #bad - (if sails == 0 then 1 else 0)
	return line("ship", fail == 0, string.format("%s len=%.1f w=%.1f h=%.1f parts=%d sails=%d guns=%d sink=%.2f loose=%d far=%d axis=%s [%s]",
		tostring(tag or m.Name), math.max(size.X, size.Z), math.min(size.X, size.Z), size.Y, parts, sails, guns, sink, loose, far, axis, table.concat(bad, ",")))
end

-- 11) 등록된 배 모델 전부(MareAssets.Naval 의 *-v5) 조립 검사 → 한 줄씩
function C.ships(limit: number?)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets")
	local g = assets and assets:FindFirstChild("Naval")
	if not g then return "SHIPS none" end
	local out, fails = {}, 0
	for _, m in g:GetChildren() do
		if m:IsA("Model") and string.sub(m.Name, -3) == "-v5" and #out < (limit or 60) then
			local r = C.ship(m)
			if string.find(r, "=FAIL", 1, true) then fails += 1 end
			table.insert(out, (string.gsub(r, "^CHECK ship=", "")))
		end
	end
	-- 긴 축이 다른 배들과 다른 배(대부분 X 인데 혼자 Z 등) → 원본이 돌아가 있을 수 있음(게임은 자동으로 돌리지만 확인용)
	local cnt = { X = 0, Z = 0 }
	for _, r in out do
		local a = string.match(r, "axis=(%a)")
		if a then cnt[a] += 1 end
	end
	local major = if cnt.X >= cnt.Z then "X" else "Z"
	local odd = {}
	for _, r in out do
		if string.match(r, "axis=(%a)") ~= major then table.insert(odd, (string.match(r, "(%S+%-v5)") or "?")) end
	end
	return string.format("SHIPS %d fail=%d axis=%s(%d) odd=[%s] || %s", #out, fails, major, cnt[major], table.concat(odd, ","), table.concat(out, " || "))
end

-- 촬영 무대: 배 하나를 하늘 위 빈 곳에 세 방향(앞·옆·뒤)으로 세우고 카메라를 맞춘다
function C.stageShip(name: string, groupName: string?, view: string?)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets")
	local g = assets and assets:FindFirstChild(groupName or "Naval")
	local src = g and g:FindFirstChild(name)
	local old = workspace:FindFirstChild("MareShipStage")
	-- 중앙 검수: 기존 선박 무대에서 등록된 실물 하나만 격리한다. 기존 3면 선박 촬영 호출은 그대로 유지.
	if groupName then
		assert(game:GetService("RunService"):IsStudio(), "REVIEW_STUDIO_ONLY")
		assert(src and src:IsA("Model"), "REVIEW_REGISTERED_MODEL_MISSING:" .. groupName .. "/" .. name)
		local key = groupName .. "/" .. name
		local m = old and old:GetAttribute("ReviewKey") == key and old:FindFirstChild("ReviewModel")
		if not m then
			if old then old:Destroy() end
			old = Instance.new("Folder")
			old.Name = "MareShipStage"
			old:SetAttribute("ReviewKey", key)
			old.Parent = workspace
			m = src:Clone()
			m.Name = "ReviewModel"
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanTouch = false end
			end
			-- 실촬영 47072340177: horse 높이 923, chicken 폭 226스터드로 수입 원본 촬영 거리가 과대했다.
			-- 기존 등록 원본과 실제 게임 배치는 유지하고 검수 무대의 복제본만 균일 축소한다.
			local _, originalSize = m:GetBoundingBox()
			local originalMax = math.max(originalSize.X, originalSize.Y, originalSize.Z)
			if groupName == "Animals" and originalMax > 64 then
				local originalScale = m:GetScale()
				m:ScaleTo(originalScale * 16 / originalMax)
				local _, reviewSize = m:GetBoundingBox()
				local reviewMax = math.max(reviewSize.X, reviewSize.Y, reviewSize.Z)
				if not (reviewMax > 0 and reviewMax <= 16.1) then
					m:Destroy()
					old:Destroy()
					error("REVIEW_ANIMAL_SCALE_FAILED:" .. key)
				end
				old:SetAttribute("ReviewOriginalSize", originalSize)
			end
			-- 동물 원본의 수입 회전축을 제거하지 않는다. 검수 복제본만 월드 위치 이동.
			if groupName == "Animals" then
				local importedPivot = m:GetPivot()
				local center = m:GetBoundingBox().Position
				m:PivotTo(CFrame.new(Vector3.new(0, 600, 4000) - center) * importedPivot)
			else
				m:PivotTo(CFrame.new(0, 600, 4000))
			end
			m.Parent = old
			-- 실촬영 47062908906: 첫 방향은 모델 대신 하늘만 찍혔다.
			-- 복제 직후 실제 메시를 먼저 로드하고, 로딩 실패를 빈 사진 합격으로 처리하지 않는다.
			local meshes = {}
			for _, d in m:GetDescendants() do
				if d:IsA("MeshPart") or d:IsA("SpecialMesh") then
					table.insert(meshes, d)
				end
			end
			if #meshes > 0 then
				local failures = {}
				local ready, loaded = false, false
				task.spawn(function()
					loaded = pcall(function()
						game:GetService("ContentProvider"):PreloadAsync(meshes, function(id, status)
							if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
								if #failures < 4 then table.insert(failures, tostring(id)) end
							end
						end)
					end)
					ready = true
				end)
				local deadline = os.clock() + 8
				while not ready and os.clock() < deadline do task.wait(0.10) end
				if not (ready and loaded and #failures == 0) then
					old:Destroy()
					error("REVIEW_MESH_LOAD_FAILED:" .. key .. ":" .. table.concat(failures, ","))
				end
			end
		end
		local cf, size = m:GetBoundingBox()
		assert(size.Magnitude > 0.01, "REVIEW_EMPTY_MODEL:" .. key)
		local camera = assert(workspace.CurrentCamera, "REVIEW_CAMERA_MISSING")
		local pivot = m:GetPivot()
		-- 동물의 수입 Pivot은 수직축이 다를 수 있어 월드 수평·수직 기준으로 촬영한다.
		local front = if groupName == "Animals" then Vector3.new(0, 0, -1) else pivot.LookVector
		local side = if groupName == "Animals" then Vector3.xAxis else pivot.RightVector
		local directions = {front = front, side = side, back = -front, top = Vector3.new(0.15, 1, 0.15)}
		local direction = assert(directions[view or "front"], "REVIEW_VIEW_INVALID").Unit
		-- 각 방향에서 실제 경계 상자의 8개 꼭짓점을 투영해 검수 사진을 채운다.
		-- 종전 구형 반경은 길고 얇은 모델과 작은 동물의 재질 판독 면적을 지나치게 줄였다.
		local aspect = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
		assert(aspect > 0, "REVIEW_VIEWPORT_INVALID:" .. key)
		local fov, fill = 50, 0.78
		local tanY = math.tan(math.rad(fov * 0.5))
		local tanX = tanY * aspect
		local basis = CFrame.lookAt(cf.Position + direction, cf.Position)
		local corners, localCorners = {}, {}
		local distance, nearDistance = 0.15, 0.15
		for _, x in {-1, 1} do
			for _, y in {-1, 1} do
				for _, z in {-1, 1} do
					local corner = cf:PointToWorldSpace(Vector3.new(size.X * x, size.Y * y, size.Z * z) * 0.5)
					table.insert(corners, corner)
					local v = basis:VectorToObjectSpace(corner - cf.Position)
					table.insert(localCorners, v)
					nearDistance = math.max(nearDistance, v.Z + 0.15)
					distance = math.max(distance, v.Z + 0.15,
						v.Z + math.abs(v.X) / (tanX * fill),
						v.Z + math.abs(v.Y) / (tanY * fill))
				end
			end
		end
		-- 비스듬하거나 길쭉한 물체는 가까운 모서리만 화면을 차지할 수 있다.
		-- 시점 방향은 유지하고 프러스텀 교집합으로 수평·수직 중심 및 최소 안전 거리를 찾는다.
		local function frameBounds(d)
			local left, right, bottom, top = -math.huge, math.huge, -math.huge, math.huge
			for _, v in localCorners do
				local halfX, halfY = (d - v.Z) * tanX * fill, (d - v.Z) * tanY * fill
				left, right = math.max(left, v.X - halfX), math.min(right, v.X + halfX)
				bottom, top = math.max(bottom, v.Y - halfY), math.min(top, v.Y + halfY)
			end
			return left, right, bottom, top
		end
		-- [수치 안정성] 최대 모서리가 정확히 경계에 걸릴 때 나눗셈/곱셈 반올림으로 교집합이 사라질 수 있다.
		-- 이분 탐색의 상한은 실제 가능한 거리로 먼저 확인하고, 최종 거리도 작은 여유를 둔다.
		local fitMargin = math.max(0.0001, size.Magnitude * 0.000001, distance * 0.000001)
		distance += fitMargin
		local boundLeft, boundRight, boundBottom, boundTop = frameBounds(distance)
		assert(boundLeft <= boundRight and boundBottom <= boundTop, "REVIEW_FRAME_FIT_FAILED:" .. key .. ":upper")
		for _ = 1, 24 do
			local mid = (nearDistance + distance) * 0.5
			local left, right, bottom, top = frameBounds(mid)
			if left <= right and bottom <= top then distance = mid else nearDistance = mid end
		end
		distance += fitMargin
		local left, right, bottom, top = frameBounds(distance)
		assert(left <= right and bottom <= top, "REVIEW_FRAME_FIT_FAILED:" .. key)
		local center = cf.Position + basis:VectorToWorldSpace(Vector3.new((left + right) * 0.5, (bottom + top) * 0.5, 0))
		workspace:SetAttribute("ShotFov", fov)
		local shot = CFrame.lookAt(center + direction * distance, center)
		workspace:SetAttribute("ShotCF", shot)
		-- 같은 대상의 모든 방향에서 카메라 적용 및 렌더 정착을 확인한 뒤 캡처한다.
		local run = game:GetService("RunService")
		task.wait(0.45)
		for _ = 1, 3 do run.RenderStepped:Wait() end
		local actual = assert(workspace.CurrentCamera, "REVIEW_CAMERA_MISSING")
		local projected, onScreen = actual:WorldToViewportPoint(cf.Position)
		assert(onScreen and projected.Z > 0 and (actual.CFrame.Position - shot.Position).Magnitude < 0.2
			and actual.CFrame.LookVector:Dot(shot.LookVector) > 0.999, "REVIEW_CAMERA_NOT_SETTLED:" .. key)
		-- 실제 렌더 카메라에서 잘림뿐 아니라 과도하게 작게 촬영되는 경우도 실패 처리한다.
		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		for _, corner in corners do
			local v, on = actual:WorldToViewportPoint(corner)
			assert(on and v.Z > 0, "REVIEW_OBJECT_CLIPPED:" .. key)
			minX, minY = math.min(minX, v.X), math.min(minY, v.Y)
			maxX, maxY = math.max(maxX, v.X), math.max(maxY, v.Y)
		end
		local coverage = math.max((maxX - minX) / math.max(1, actual.ViewportSize.X),
			(maxY - minY) / math.max(1, actual.ViewportSize.Y))
		assert(coverage >= 0.55 and coverage <= 0.85,
			"REVIEW_FRAME_COVERAGE_INVALID:" .. key .. ":" .. tostring(coverage))
		local originalSize = old:GetAttribute("ReviewOriginalSize")
		return "REVIEW_REGISTERED_ONLY " .. key .. " " .. tostring(view) .. " size=" .. tostring(size)
			.. string.format(" coverage=%.3f", coverage)
			.. (if originalSize then " originalSize=" .. tostring(originalSize) else "")
	end
	if old then old:Destroy() end
	if not (src and src:IsA("Model")) then return "STAGE missing " .. name end
	local stage = Instance.new("Folder")
	stage.Name = "MareShipStage"
	stage.Parent = workspace
	local base = Vector3.new(0, 600, 4000)
	local _, size = src:GetBoundingBox()
	local gap = math.max(size.X, size.Z) * 1.15
	local res = ""
	for i, yaw in { 0, 90, 180 } do
		local m = src:Clone()
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
		m:PivotTo(CFrame.new(base + Vector3.new((i - 2) * gap, 0, 0)) * CFrame.Angles(0, math.rad(yaw), 0))
		m.Parent = stage
		if i == 1 then res = C.ship(m, name) end
	end
	-- (물높이 판은 만들지 않는다: 기본 도형 시각물 금지 규칙. 잠김 정도는 sink 숫자로 본다)
	local dist = gap * 2.6
	workspace:SetAttribute("ShotFov", 50)
	workspace:SetAttribute("ShotCF", CFrame.lookAt(base + Vector3.new(0, dist * 0.45, dist), base + Vector3.new(0, size.Y * 0.25, 0)))
	return "STAGE " .. res
end

-- 12) 몹 관절·발·맞는 범위 검사 (FieldScene 의 FieldEnemy / 해전 괴물 모델)
local R15 = { "Neck", "Waist", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftHip", "RightHip", "LeftKnee", "RightKnee" }
local function mobModels()
	local out = {}
	for _, root in { workspace:FindFirstChild("FieldScene"), workspace:FindFirstChild("NavalBattle") } do
		for _, m in (root and root:GetDescendants() or {}) do
			if m:IsA("Model") and (m.Name == "FieldEnemy" or m:GetAttribute("FieldEnemyId") ~= nil) and m:FindFirstChildOfClass("Humanoid") then
				table.insert(out, m)
			end
		end
	end
	return out
end
function C.mobs()
	local list = mobModels()
	if #list == 0 then return line("mobs", true, "no-mobs") end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local bad, names, info = 0, {}, {}
	for _, m in list do
		local h = m:FindFirstChildOfClass("Humanoid")
		local probs = {}
		-- 관절: 사람형(R15)만 필수 관절을 센다. 네발·괴물형은 뼈(Bone) 수만 기록
		local motors = {}
		local bones = 0
		for _, d in m:GetDescendants() do
			if d:IsA("Motor6D") then motors[d.Name] = true end
			if d:IsA("Bone") then bones += 1 end
		end
		if h and h.RigType == Enum.HumanoidRigType.R15 and bones == 0 then
			local miss = 0
			for _, j in R15 do if not motors[j] then miss += 1 end end
			if miss > 0 then table.insert(probs, "관절빠짐" .. miss) end
		end
		-- 발: 땅에 박힘(-0.6↓) / 뜸(1.2↑)
		local root = m:FindFirstChild("HumanoidRootPart")
		local cf, size = m:GetBoundingBox()
		params.FilterDescendantsInstances = { m }
		-- (v9 고침) 발 부품마다 바로 아래 땅을 잰다. 몸 가운데에서 재면 모래 언덕 비탈에서 헛'박힘'이 난다(기사·해적 -0.7~-1.8 헛경보)
		local feet = {}
		for _, fname in { "LeftFoot", "RightFoot", "Left Leg", "Right Leg" } do
			local f = m:FindFirstChild(fname, true)
			if f and f:IsA("BasePart") then table.insert(feet, f) end
		end
		local gaps = {}
		if #feet > 0 then
			for _, f in feet do
				local fb = f.Position.Y - f.Size.Y * 0.5
				local hit = workspace:Raycast(f.Position + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
				if hit then table.insert(gaps, fb - hit.Position.Y) end
			end
		else
			local hit = workspace:Raycast(cf.Position, Vector3.new(0, -size.Y - 8, 0), params)
			if hit then table.insert(gaps, (cf.Position.Y - size.Y * 0.5) - hit.Position.Y) end
		end
		if #gaps > 0 and (h == nil or h.Health > 0) then
			-- 한 발이라도 땅에 닿아 있으면(걷는 중) 뜸이 아니다 → 가장 낮은 발 기준
			local gap = math.huge
			for _, g in gaps do gap = math.min(gap, g) end
			if gap < -0.6 then table.insert(probs, string.format("박힘%.1f", gap)) elseif gap > 1.2 then table.insert(probs, string.format("뜸%.1f", gap)) end
		end
		-- 맞는 범위: 몸통 상자(HumanoidRootPart) 높이와 모델 높이 비교. 너무 작으면 맞추기 어렵고, 너무 크면 허공을 때려도 맞는다
		if root then
			local ratio = size.Y / math.max(0.1, root.Size.Y)
			if ratio > 6 then table.insert(probs, string.format("판정작음x%.1f", ratio)) elseif ratio < 0.8 then table.insert(probs, string.format("판정큼x%.1f", ratio)) end
		else
			table.insert(probs, "몸통없음")
		end
		-- 무기: EnemyWeaponId 가 있으면 손 근처(모델 크기의 0.6배 안)에 무기 부품이 있어야
		local wid = m:GetAttribute("EnemyWeaponId")
		if wid and wid ~= "" then
			local hand = m:FindFirstChild("RightHand", true) or m:FindFirstChild("Right Arm", true)
			local w = m:FindFirstChild("EnemyWeapon", true) or m:FindFirstChild(tostring(wid), true)
			local wp = w and (if w:IsA("BasePart") then w elseif w:IsA("Model") then w:FindFirstChildWhichIsA("BasePart", true) else nil)
			if hand and wp and (wp.Position - hand.Position).Magnitude > math.max(3, size.Y * 0.6) then table.insert(probs, "무기떨어짐") end
		end
		local kind = tostring(m:GetAttribute("MobAssetProfile") or m:GetAttribute("MotionRole") or m.Name)
		if #info < 8 then table.insert(info, string.format("%s(h%.1f,뼈%d)", kind, size.Y, bones)) end
		if #probs > 0 then
			bad += 1
			if #names < 6 then table.insert(names, kind .. ":" .. table.concat(probs, "/")) end
		end
	end
	return line("mobs", bad == 0, string.format("mobs=%d bad=%d [%s] kinds=[%s]", #list, bad, table.concat(names, ","), table.concat(info, ",")))
end

-- 13) 몹 행동 기록: 일정 시간 동안 위치·체력·플레이어와 거리로 상태를 추정해 바뀐 순서를 남긴다
-- 상태: 대기(안 움직임·멀리) 추적(가까워짐) 공격(가까이·멈춤) 도망(멀어짐) 쓰러짐(체력 0)
-- 경고: 멈춤(추적 중인데 3초 넘게 제자리) · 왔다갔다(5초에 6번 넘게 바뀜)
function C.mobTrace(seconds: number?)
	local list = mobModels()
	if #list == 0 then return "MOBTRACE none" end
	local player = Players.LocalPlayer
	local char = player and player.Character
	local me = char and char:FindFirstChild("HumanoidRootPart")
	local track = {}
	for i, m in list do
		if i <= 8 then track[m] = { last = nil, pos = m:GetPivot().Position, dist = nil, seq = {}, flips = {}, stillSince = nil, warn = {} } end
	end
	local t0 = os.clock()
	local dur = seconds or 8
	while os.clock() - t0 < dur do
		task.wait(0.25)
		local now = os.clock() - t0
		for m, t in track do
			local h = m:FindFirstChildOfClass("Humanoid")
			local p = if m.Parent then m:GetPivot().Position else t.pos
			local d = if me then (p - me.Position).Magnitude else 0
			local moved = (p - t.pos).Magnitude
			local state
			if not m.Parent or (h and h.Health <= 0) then
				state = "쓰러짐"
			elseif d < 7 and moved < 0.3 then
				state = "공격"
			elseif t.dist and moved >= 0.3 and d < t.dist - 0.1 then
				state = "추적"
			elseif t.dist and moved >= 0.3 and d > t.dist + 0.1 then
				state = "도망"
			elseif moved < 0.3 then
				state = "대기"
			else
				state = "순찰"
			end
			if state ~= t.last then
				table.insert(t.seq, string.format("%.1fs:%s", now, state))
				table.insert(t.flips, now)
				t.last = state
			end
			-- 추적 중 멈춤: 멀리 있는데(7↑) 3초 넘게 안 움직임 + 직전 상태가 추적
			if moved < 0.05 and d >= 7 and state ~= "쓰러짐" then
				t.stillSince = t.stillSince or now
				if now - t.stillSince > 3 and #t.seq >= 2 and string.find(t.seq[#t.seq - 1] or "", "추적", 1, true) and not t.warn.stuck then
					t.warn.stuck = true
				end
			else
				t.stillSince = nil
			end
			local recent = 0
			for _, f in t.flips do if now - f <= 5 then recent += 1 end end
			if recent > 6 then t.warn.loop = true end
			t.pos, t.dist = p, d
		end
	end
	local out, warns = {}, 0
	for m, t in track do
		local w = {}
		if t.warn.stuck then table.insert(w, "멈춤") end
		if t.warn.loop then table.insert(w, "왔다갔다") end
		warns += #w
		table.insert(out, string.format("%s %s%s", tostring(m:GetAttribute("MotionRole") or m.Name),
			table.concat(t.seq, ">", 1, math.min(#t.seq, 12)), if #w > 0 then " ⚠" .. table.concat(w, ",") else ""))
	end
	return string.format("MOBTRACE mobs=%d warn=%d || %s", #out, warns, table.concat(out, " || "))
end

-- 13-1) 몹·동물 뼈대 표준 검사 (docs/discoveries/ANIMAL_RIG_MOTION.md 1·2절 · BOSS_BRIEF.md 4절)
-- 뼈 이름으로 몸 구조를 알아내고 필수 뼈·뼈 수(50 이하)·Root 가 발밑인지·정면(-Z) 길이 축·움직임 구조(AnimationController/Animator)·
-- 들어 있는 애니메이션 이름(Idle·Walk·Attack·Hit·Death 필수)을 본다.
local RIG_NEED = {
	QUAD = { "Root", "Hips", "Spine1", "Neck1", "Head", "FrontLeg_L", "FrontLeg_R", "BackLeg_L", "BackLeg_R" },
	BIRD = { "Root", "Hips", "Spine1", "Neck1", "Head", "Beak", "Wing_L", "Wing_R", "Leg_L", "Leg_R" },
	SWIM = { "Root", "Body1", "Head", "Tail1", "TailFin" },
	SERPENT = { "Root", "Body1", "Body6", "Body12", "Neck", "Head", "Jaw" },
	ARTHRO = { "Root", "Thorax", "Head", "Abdomen1", "Leg1_L", "Leg1_R" },
	PRIMATE = { "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" },
}
local ANIM_NEED = { "Idle", "Walk", "Attack", "Hit", "Death" }
local function rigKind(has)
	if has.LowerTorso or has.UpperTorso then return "PRIMATE" end
	if has.Body12 or has.Body8 then return "SERPENT" end
	if has.TailFin or has.Fin_Dorsal then return "SWIM" end
	if has.Thorax then return "ARTHRO" end
	if has.Beak or has.Wing_L then return "BIRD" end
	if has.FrontLeg_L or has.BackLeg_L then return "QUAD" end
	return "?"
end
function C.rig(m: Model, tag: string?)
	local has, bones, anims = {}, 0, {}
	local root
	for _, d in m:GetDescendants() do
		if d:IsA("Bone") then
			bones += 1
			-- 'FrontLeg_L_Upper' 같은 이름도 앞부분으로 인정
			has[d.Name] = true
			local head = string.match(d.Name, "^([%a]+%d*_[LR])") or string.match(d.Name, "^([%a]+%d*)")
			if head then has[head] = true end
			if d.Name == "Root" then root = d end
		elseif d:IsA("Motor6D") then
			has[(string.gsub(d.Name, "Joint$", ""))] = true
			if d.Part1 then has[d.Part1.Name] = true end
		elseif d:IsA("KeyframeSequence") or d:IsA("Animation") or d:IsA("CurveAnimation") then
			anims[string.lower(d.Name)] = true
		end
	end
	local kind = rigKind(has)
	local probs = {}
	local need = RIG_NEED[kind]
	if need then
		local miss = {}
		for _, b in need do if not has[b] then table.insert(miss, b) end end
		if #miss > 0 then table.insert(probs, "뼈없음:" .. table.concat(miss, "/", 1, math.min(#miss, 4))) end
	elseif bones > 0 then
		table.insert(probs, "몸구조모름(뼈이름비표준)")
	end
	if bones > 50 then table.insert(probs, "뼈많음" .. bones) end
	local cf, size = m:GetBoundingBox()
	if root then
		local floor = cf.Position.Y - size.Y * 0.5
		if math.abs(root.WorldPosition.Y - floor) > math.max(0.5, size.Y * 0.12) then table.insert(probs, "Root발밑아님") end
	end
	if (kind == "QUAD" or kind == "SWIM" or kind == "SERPENT") and size.X > size.Z * 1.2 then table.insert(probs, "정면-Z아님") end
	local moves = m:FindFirstChildOfClass("AnimationController") or m:FindFirstChildOfClass("Humanoid")
	if bones > 0 and not moves then table.insert(probs, "움직임구조없음") end
	local missA = {}
	for _, a in ANIM_NEED do
		local found = false
		for name in anims do if string.find(name, string.lower(a), 1, true) then found = true break end end
		if not found then table.insert(missA, a) end
	end
	local animNote = if next(anims) == nil then "애니없음" elseif #missA > 0 then "애니빠짐:" .. table.concat(missA, "/") else "애니OK"
	-- 애니메이션은 GLB 에 함께 넣는 규칙이지만 아직 자동 인입이 없어 경고만(실패로 세지 않음)
	return line("rig", #probs == 0, string.format("%s kind=%s bones=%d h=%.1f len=%.1f %s [%s]",
		tostring(tag or m.Name), kind, bones, size.Y, size.Z, animNote, table.concat(probs, ",")))
end
function C.rigs(groups: { string }?, limit: number?)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("MareAssets")
	if not assets then return "RIGS none" end
	local out, fails = {}, 0
	for _, gname in groups or string.split("Monsters,Animals", ",") do
		local g = assets:FindFirstChild(gname)
		for _, m in (g and g:GetChildren() or {}) do
			if m:IsA("Model") and #out < (limit or 80) and m:FindFirstChildWhichIsA("Bone", true) then
				local r = C.rig(m, gname .. "/" .. m.Name)
				if string.find(r, "=FAIL", 1, true) then fails += 1 end
				table.insert(out, (string.gsub(r, "^CHECK rig=", "")))
			end
		end
	end
	return string.format("RIGS %d fail=%d || %s", #out, fails, table.concat(out, " || "))
end

-- 14) 많이 나왔을 때 렉: 배·몹 수와 부품 수, 화면 속도(Studio 는 기록만)
C.CROWD_BUDGET = { parts = 25000, mobs = 40, ships = 16 }
function C.crowd()
	local RunService = game:GetService("RunService")
	local frames, t0 = 0, os.clock()
	local conn = RunService.Heartbeat:Connect(function() frames += 1 end)
	task.wait(2)
	conn:Disconnect()
	local fps = frames / math.max(0.01, os.clock() - t0)
	local mobs = mobModels()
	local mobParts = 0
	for _, m in mobs do for _, d in m:GetDescendants() do if d:IsA("BasePart") then mobParts += 1 end end end
	local ships, shipParts = 0, 0
	for _, root in { workspace:FindFirstChild("NavalBattle"), workspace:FindFirstChild("MareShipStage") } do
		for _, m in (root and root:GetChildren() or {}) do
			if m:IsA("Model") then
				ships += 1
				for _, d in m:GetDescendants() do if d:IsA("BasePart") then shipParts += 1 end end
			end
		end
	end
	local b = C.CROWD_BUDGET
	local phone = game:GetService("UserInputService").TouchEnabled
	local k = if phone then 0.5 else 1
	local bad = {}
	if mobParts + shipParts > b.parts * k then table.insert(bad, "parts") end
	if #mobs > b.mobs * k then table.insert(bad, "mobs") end
	if ships > b.ships * k then table.insert(bad, "ships") end
	if not RunService:IsStudio() and fps < 40 * (if phone then 0.75 else 1) then table.insert(bad, "fps") end
	return line("crowd", #bad == 0, string.format("fps=%.0f mobs=%d mobParts=%d ships=%d shipParts=%d over=[%s]",
		fps, #mobs, mobParts, ships, shipParts, table.concat(bad, ",")))
end

-- 15) 긴 결과 나눠 보내기 (v9): Studio 실행기는 단계 출력을 약 400자에서 자른다(MODELS 196개 중 25개만 남은 일).
-- 첫 장에서 결과를 만들어 두고 장마다 360바이트씩 «…» 로 감싸 돌려준다. 한글이 깨지지 않게 글자 경계에서 자른다.
-- 쓰기: C.page("ships", 1, "ships", 60) → "PAGE ships 1/13 «…»", C.page("ships", 2) … 끝나면 "PAGE ships end"
C.PAGE = 360
local pageCache = {}
function C.page(key: string, page: number, fnName: string?, ...)
	if page == 1 or pageCache[key] == nil then
		local f = (C :: any)[fnName or key]
		local ok, r = pcall(f, ...)
		pageCache[key] = if ok then tostring(r) else "error " .. tostring(r)
	end
	local text = pageCache[key]
	local n = math.max(1, math.ceil(#text / C.PAGE))
	if page > n then return string.format("PAGE %s end", key) end
	local function at(i)
		if i > #text then return #text + 1 end
		return utf8.offset(text, 0, i) or i
	end
	local a = at((page - 1) * C.PAGE + 1)
	local b = at(page * C.PAGE + 1) - 1
	return string.format("PAGE %s %d/%d «%s»", key, page, n, string.sub(text, a, b))
end

-- 모두
function C.all(ignore)
	local out = {}
	for _, fn in { C.ui, C.readable, C.props, C.joints, C.feet, C.inside, C.perf } do
		local ok, res = pcall(fn, ignore)
		table.insert(out, if ok then res else "CHECK error=FAIL " .. tostring(res))
	end
	return table.concat(out, " || ")
end


-- 기존 Studio 전수 회차만 쓰는 실물 관측. 저장/상호작용/출시 검사에는 관여하지 않는다.
local function portScope(id)
	assert(game:GetService("RunService"):IsStudio(), "PORT_CENSUS_STUDIO_ONLY")
	local f = assert(scene(), "PORT_CENSUS_SCENE_MISSING")
	assert(f:GetAttribute("CityPortVisualIdentity") == id and f:GetAttribute("PortSceneActive") == true,
		"PORT_CENSUS_SCENE_MISMATCH:" .. id)
	return f
end

local function renderablePart(part)
	return part:IsA("BasePart") and part.Transparency < 0.95 and part.LocalTransparencyModifier < 0.95
		and (not part:IsA("MeshPart") or part.MeshId ~= "")
end

local function hasExterior(obj)
	if renderablePart(obj) then return true end
	if obj:IsA("Model") or obj:IsA("Folder") then
		for _, part in obj:GetDescendants() do if renderablePart(part) then return true end end
	end
	return false
end

local function portResidents(f)
	local tagged, roster = {}, {}
	for _, m in game:GetService("CollectionService"):GetTagged("MareResident") do
		if m:IsDescendantOf(f) then tagged[m] = true end
	end
	for _, m in f:GetDescendants() do
		-- Only real town figures. Do not turn combat, cruise passengers, livestock or mannequins into residents.
		if m:IsA("Model") and not m:GetAttribute("AnimalSpecies") and (tagged[m]
			or (m:GetAttribute("AppearanceProfession") and m:FindFirstChildOfClass("Humanoid"))) then
			table.insert(roster, m)
		end
	end
	return roster
end


local function portTownSource(rs, key)
	local town = rs:FindFirstChild("MareAssets")
	town = town and town:FindFirstChild("Town")
	local name = key and (key:match("^Town/(.+)$") or key)
	local model = name and town and town:FindFirstChild(name)
	return model and model:FindFirstChildWhichIsA("BasePart",true) ~= nil or false
end

-- Poll the exact open-port registered targets, never all game assets. Still report "pending" honestly on a slow runner.
function C.portReadiness(id, result)
	local f = portScope(id)
	assert(result.folder == f, "PORT_READINESS_SCENE_MISMATCH")
	local rs = game:GetService("ReplicatedStorage")
	local ids = require(rs.Shared.AssetIds)
	local expected = {}
	for attr, key in f:GetAttributes() do
		if attr:sub(1,25) == "CityPortExpectedFacility_" and type(key) == "string" and ids["Town/"..key]
			and f:GetAttribute("CityPortFacilityEraMismatch_"..(attr:sub(26))) == nil then expected[key]=true end
	end
	local landmark = f:GetAttribute("CityPortMissingLandmark")
	if type(landmark) == "string" and ids["Town/"..landmark] then expected[landmark]=true end
	local count, loaded = 0, 0
	for _ in expected do count += 1 end
	local deadline = os.clock()+6
	repeat
		loaded = 0
		for key in expected do if portTownSource(rs,key) then loaded += 1 end end
		if loaded == count or rs:GetAttribute("MareAssetsSettled") == true or os.clock() >= deadline then break end
		task.wait(0.28)
		assert(portScope(id)==f,"PORT_READINESS_SCENE_CHANGED")
	until false
	-- Use the same active-scene refresh as Game.client; re-apply only genuinely loaded templates once.
	if loaded > 0 and result.controls and result.controls.refreshFacilities then result.controls.refreshFacilities(nil) end
	return ("PORT_TEMPLATES port=%s registeredTargets=%d replicatedWithGeometry=%d"):format(id,count,loaded)
end

local outfitSlots -- shared with the existing paged census below
function C.portInventory(id, level, scenario, inspectMounted)
	local f = portScope(id)
	local rs = game:GetService("ReplicatedStorage")
	local F = require(rs.Shared.Facilities)
	local p = assert(require(rs.Shared.Ports).Ports[id], "PORT_CENSUS_UNKNOWN_PORT")
	local ids = require(rs.Shared.AssetIds)
	local towns, prompts, nearBodies, residentStatus, placedKeys = {}, {}, {}, {}, {}
	local settled = rs:GetAttribute("MareAssetsSettled") == true
	local features = {roof=0, window=0, door=0, surface=0, colorMap=0, colorMapRestricted=0, materialVariant=0}
	local function feature(n, key)
		return n:find(key, 1, true) ~= nil
	end
	local expected = {
		{ "trade", "교역소", true }, { "board", "주점", true }, { "codex", "도서관 (도감)", true },
		{ "route", F.NAMES.harbormaster, F.has("harbormaster", id, level, level) },
		{ "harbor", F.NAMES.bank, F.has("bank", id, level, level) },
		{ "market", F.NAMES.guild, F.has("guild", id, level, level) },
		{ "tech", "학자의 서재", F.has("scholar", id, level, level) },
		{ "battle", "전투 본부", F.has("battle", id, level, level) },
		{ "diplomacy", "외교관 거처", F.has("diplomacy", id, level, level) },
		{ "yard", "조선소", p.shipyard }, { "palace", F.palaceName(id), F.has("palace", id, level, level) },
	}
	local townTotal, emptyTown = 0, 0
	for _, obj in f:GetChildren() do
		local n = obj.Name
		local asset = obj:GetAttribute("ImportedAsset")
		local kind = if n == "HarborHouse" then "housing"
			elseif n == "RoyalPalace" then "palace"
			elseif n:sub(1,12) == "EconomySite_" then "production"
			elseif obj:GetAttribute("BuildType") then tostring(obj:GetAttribute("BuildType"))
			elseif type(asset) == "string" and asset:sub(1,5) == "Town/" then "town_original" else nil
		if kind then
			townTotal += 1
			emptyTown += if hasExterior(obj) then 0 else 1
			towns[kind] = (towns[kind] or 0) + 1
		end
	end
	for _, obj in f:GetDescendants() do
		if obj:IsA("Model") then
			local placedKey = obj:GetAttribute("PortPlacedAssetKey")
			if type(placedKey) == "string" and ids[placedKey] and hasExterior(obj) then placedKeys[placedKey] = true end
		end
		if obj:IsA("ProximityPrompt") and obj.Enabled then
			prompts[obj.ObjectText] = true
		elseif renderablePart(obj) then
			if obj:GetAttribute("FacilityVisualTier") then table.insert(nearBodies, obj) end
			-- Only identify named visible structural parts; an inseparable GLB exterior stays visual-review-only.
			if not obj:FindFirstAncestorWhichIsA("Accessory") and not obj:FindFirstAncestor("Villager") then
				local name = (obj.Name .. " " .. tostring(obj:GetAttribute("ImportedAsset") or "")):lower()
				local parent = obj.Parent
				if parent and parent:IsA("Model") then name ..= " " .. tostring(parent:GetAttribute("ImportedAsset") or ""):lower() end
				local structure = feature(name,"roof") or feature(name,"window") or feature(name,"door")
				if feature(name,"roof") then features.roof += 1 end
				if feature(name,"window") then features.window += 1 end
				if feature(name,"door") then features.door += 1 end
				if structure then
					local surface = obj:FindFirstChildOfClass("SurfaceAppearance")
					if surface then
						features.surface += 1
						local ok, color = pcall(function() return surface.ColorMap end)
						if not ok then features.colorMapRestricted += 1
						elseif color ~= "" then features.colorMap += 1 end
					end
					if obj.MaterialVariant ~= "" then features.materialVariant += 1 end
				end
			end
		end
	end
	local exteriorRows = {}
	local open, seen, originalSeen, review, pending = 0, 0, 0, 0, 0
	for _, slot in expected do
		local key, title, enabled = table.unpack(slot)
		local prefix = "CityPort"
		local want = f:GetAttribute(prefix .. "ExpectedFacility_" .. key)
		local applied = f:GetAttribute(prefix .. "AppliedFacility_" .. key)
		local eraHold = f:GetAttribute(prefix .. "FacilityEraMismatch_" .. key)
		local registered = type(want) == "string" and ids["Town/"..want] ~= nil
		local template = registered and portTownSource(rs,want)
		local body = false
		if enabled then
			open += 1
			if key == "palace" then
				local obj = f:FindFirstChild("RoyalPalace")
				local originalCourt = f:FindFirstChild("BusanMagistrateCourt") or f:FindFirstChild("LondonTudorPalace") or f:FindFirstChild("PortGovernorCourt")
				body = (obj ~= nil and hasExterior(obj)) or (originalCourt ~= nil and hasExterior(originalCourt))
					or (obj ~= nil and (obj:GetAttribute("ModularHallPieces") or 0) > 0)
			elseif key == "yard" then
				local obj = f:FindFirstChild("PortShipyard") or f:FindFirstChild("LondonShipyard")
				body = obj ~= nil and hasExterior(obj)
				-- The existing fallback shed has no formal name. Its frame/ramp is separate evidence, not a proven shed.
			else
				local at = f:GetAttribute("CityFacilityPosition_" .. key)
				if typeof(at) == "Vector3" then
					for _, part in nearBodies do
						local off = part.Position - at
						if Vector3.new(off.X, 0, off.Z).Magnitude <= 24 then body = true break end
					end
				end
			end
		end
		local entry = prompts[title] == true
		local status
		if not enabled then
			status = if entry then "unexpected_open_entry" else "locked"
		elseif not entry then status = "missing_entry"
		elseif not body then
			status = if key == "yard" and (f:GetAttribute("ShipyardFrameCount") or 0) > 0 then "yard_frame_only" else "missing_exterior"
		elseif key == "palace" then
			local palace = f:FindFirstChild("RoyalPalace")
			applied = palace and palace:GetAttribute("RoyalOriginalAsset")
			status = if applied and placedKeys[applied] then "original" elseif applied then "template_loaded_not_placed" else "existing_fallback"
		elseif eraHold then status = "era_excluded"
		elseif want and applied == want and placedKeys["Town/"..want] then status = "original"
		elseif applied and placedKeys["Town/"..applied] then status = "older_original"
		elseif template then status = "template_loaded_not_placed"
		elseif registered then status = if settled then "registered_not_replicated" else "registered_pending"
		elseif want then status = "unregistered_original"
		else status = "existing_fallback" end
		if enabled and entry and body then seen += 1 end
		if status == "original" then originalSeen += 1 end
		if enabled and not eraHold and registered and not template and not settled then pending += 1 end
		if status ~= "original" and status ~= "locked" and status ~= "existing_fallback" and status ~= "era_excluded" then
			review += 1
		end
		table.insert(exteriorRows, {key, status, want or "", applied or "", registered, template==true,
			applied and placedKeys[if applied:sub(1,5)=="Town/" then applied else "Town/"..applied] == true or false})
	end
	local residents = portResidents(f)
	local required, visible, lod, bootPairs, hair, withoutSlots, missingSlots = 0, 0, 0, 0, 0, 0, 0
	local visibleMounts, villagersWithMounts, countedVisible, actualGarments, actualHair, actualBoots = 0, 0, 0, 0, 0, 0
	for _, m in residents do
		local need = m:GetAttribute("OutfitRequiredCount")
		if type(need) == "number" then
			required += need
			visible += m:GetAttribute("OutfitVisibleCount") or 0
			lod += m:GetAttribute("OutfitLodHiddenCount") or 0
			for failure in tostring(m:GetAttribute("OutfitMissing") or ""):gmatch("[^,]+") do
				local reason = failure:match("^[^:]+:(.+)$") or "unknown"
				residentStatus[reason] = (residentStatus[reason] or 0) + 1
				missingSlots += 1
			end
		else withoutSlots += 1 end
		if m:GetAttribute("NpcVisibleBootPair") then bootPairs += 1 end
		if m:GetAttribute("NpcVisibleHairMesh") then hair += 1 end
		if inspectMounted == true and type(need) == "number" and need > 0 and (m:GetAttribute("OutfitVisibleCount") or 0) > 0 then
			countedVisible += 1
			local pieces = 0
			local slots = outfitSlots(m)
			for _, state in slots do if state == "registered" then pieces += 1 end end
			if pieces > 0 then villagersWithMounts += 1 end
			if slots.garment == "registered" then actualGarments += 1 end
			if slots.hair == "registered" then actualHair += 1 end
			if slots.leftShoe == "registered" and slots.rightShoe == "registered" then actualBoots += 1 end
			visibleMounts += pieces
		end
	end
	local status = if pending > 0 then "PORT_TEMPLATES_PENDING"
		elseif #residents == 0 or townTotal == 0 or emptyTown > 0 or review > 0 or missingSlots > 0 then "NEEDS_REVIEW"
		else "OBSERVED"
	return ("PORT_INVENTORY %s %s residents=%d outfit=%d/%d lodHidden=%d missing=%d unlisted=%d hair=%d boots=%d exterior=%d/%d originals=%d review=%d buildings=%d empty=%d\n"):format(
		scenario, status, #residents, visible, required, lod, missingSlots, withoutSlots, hair, bootPairs,
		seen, open, originalSeen, review, townTotal, emptyTown)
		.. game:GetService("HttpService"):JSONEncode({facilities=exteriorRows, buildings=towns, outfitMissing=residentStatus,
			landmark=f:GetAttribute("CityPortAppliedLandmarkStage") or "", missingLandmark=f:GetAttribute("CityPortMissingLandmark") or "",
			facilityColumns={"slot","result","expectedKey","appliedKey","registered","replicatedTemplate","actuallyPlaced"},
			loaderSettled=settled, culturalHardwareNeedsVisualReview=true, culture=f:GetAttribute("CityPortVisualCulture"), wallRGB=tostring(f:GetAttribute("CityPortWallRGB")),
			roofRGB=tostring(f:GetAttribute("CityPortRoofRGB")), namedFeatures=features, fusedMeshFeatures="VISUAL_REVIEW_ONLY",
			mountedObservation=if inspectMounted == true then {visible=visibleMounts, residents=villagersWithMounts,
				expectedVisibleResidents=countedVisible, garmentResidents=actualGarments, hairResidents=actualHair, shoePairs=actualBoots} else nil})
end


-- Distinct observed occupation x culture x gender x profile entries. No duplicate actor screenshots.
function outfitSlots(m)
	local slots, missing = {}, {}
	local function group(key, mount)
		local asset = key:lower()
		if asset:find("boot", 1, true) or asset:find("shoe", 1, true) then
			return if (mount or ""):sub(1,4) == "Left" then "leftShoe" elseif (mount or ""):sub(1,5) == "Right" then "rightShoe" else "shoe"
		end
		if asset:sub(1,5) == "hair_" then
			if asset:find("beard", 1, true) or asset == "hair_mustache" or asset == "hair_goatee" then return "beard" end
			return "hair"
		end
		if asset:sub(1,13) == "regional_hair" then return "hair" end
		if asset:find("hat", 1, true) or asset:find("bonnet", 1, true) or asset:find("headwear", 1, true)
			or asset:find("turban", 1, true) or asset:find("hood", 1, true) or asset:find("helmet", 1, true)
			or asset:find("cap_", 1, true) or asset:find("crown", 1, true)
			or asset:find("sailor_headband", 1, true) then return "headwear" end
		if asset:sub(1,4) == "acc_" or asset:sub(1,4) == "cc0_" then return "accessory" end
		if asset:sub(1,7) == "outfit_" or asset:sub(1,14) == "regional_upper" or asset:find("peasant_",1,true)
			or asset:find("ranger_",1,true) then return "garment" end
		return nil
	end
	for _, child in m:GetChildren() do
		local asset, mount = child.Name:match("^R15Asset_(.+)_([^_]+)$")
		local class = asset and group(asset,mount)
		if child:GetAttribute("ResidentRegionalHeadwear") == true then class = "headwear" end
		if class and hasExterior(child) then slots[class] = "registered" end
		if renderablePart(child) then
			if child.Name == "Hat" and not slots.headwear then slots.headwear = "fallback" end
			if child.Name == "Hair" or child.Name == "HairScalp" or child.Name == "HairScalpSide" then
				if not slots.hair then slots.hair = "fallback" end
			end
		end
	end
	-- Actual native/staged accessory selection may not include an English literal in its asset key.
	local function visibleNamed(key, mount)
		local name = m:GetAttribute(key)
		if type(name) ~= "string" then return false end
		local worn = m:FindFirstChild("R15Asset_"..name.."_"..mount)
		return worn and hasExterior(worn)
	end
	if visibleNamed("NpcVisibleHairMesh","Head") then slots.hair = "registered" end
	if visibleNamed("NpcVisibleBeardMesh","Head") then slots.beard = "registered" end
	for failure in tostring(m:GetAttribute("OutfitMissing") or ""):gmatch("[^,]+") do
		local asset = failure:match("^([^:]+):") or ""
		local class = group(asset)
		if class == "shoe" then missing.leftShoe, missing.rightShoe = true, true
		elseif class then missing[class] = true end
	end
	return slots,missing
end


-- Freeze one roster for all pages. Stable sorted keys and byte limits are shared with the same-round motion results.
local portOutfitCache = setmetatable({}, {__mode="k"})
local portJobMotion = setmetatable({}, {__mode="k"})
local outfitColumns = {"garment","hair","headwear","accessory","leftShoe","rightShoe","beard"}
local function outfitKey(m, f)
	return table.concat({
		tostring(m:GetAttribute("Job") or m:GetAttribute("AppearanceProfession") or "unspecified"),
		tostring(m:GetAttribute("AppearanceCulture") or f:GetAttribute("CityPortVisualCulture") or "unknown"),
		tostring(m:GetAttribute("AppearanceGender") or "unknown"), tostring(m:GetAttribute("NpcAssetProfile") or "unknown"),
		tostring(m:GetAttribute("ResidentJob") or ""),
	},"/")
end

local function outfitPages(rows, encode, limit)
	local pages, body, used = {}, {}, 0
	for _, row in rows do
		local item = encode(row)
		assert(#item < limit, "PORT_OUTFIT_ROW_OVER_BUDGET")
		if #body > 0 and used + #item + 1 > limit then
			table.insert(pages,body)
			body, used = {}, 0
		end
		table.insert(body,item)
		used += #item + 1
	end
	if #body > 0 then table.insert(pages,body) end
	return pages
end

function C.portOutfits(id, scenario, page, roundPages)
	local f = portScope(id)
	local http = game:GetService("HttpService")
	local snapshot = portOutfitCache[f]
	if page == 1 or not snapshot then
		local cells, keys = {}, {}
		for _, m in portResidents(f) do
			local key = outfitKey(m,f)
			local cell = cells[key]
			if not cell then cell={n=0, slots={}}; cells[key]=cell; table.insert(keys,key) end
			cell.n += 1
			local slots, missing = outfitSlots(m)
			for _, col in outfitColumns do
				local counts = cell.slots[col] or {0,0,0,0,0}
				local status = slots[col]
				counts[1] += if status == "registered" then 1 else 0
				counts[2] += if status == "fallback" then 1 else 0
				counts[3] += if missing[col] then 1 else 0
				local suppressed = col == "headwear" and m:GetAttribute("NpcSuppressHeadwear") == true
				counts[4] += if suppressed then 1 else 0
				counts[5] += if not status and not suppressed and not missing[col] then 1 else 0
				cell.slots[col] = counts
			end
		end
		table.sort(keys)
		local rows = {}
		local motions = portJobMotion[f]
		for _, key in keys do
			local row, counters = cells[key], {}
			for _, col in outfitColumns do table.insert(counters,table.concat(row.slots[col],"/")) end
			local motion = motions and motions[key]
			local observed = {}
			for action in motion or {} do table.insert(observed,action) end
			table.sort(observed)
			table.insert(rows,{key,row.n,table.concat(counters," "),if motion then table.concat(observed,",") else false})
		end
		snapshot = {scenario=scenario, count=#keys, pages=outfitPages(rows,function(v) return http:JSONEncode(v) end,4700)}
		portOutfitCache[f] = snapshot
	end
	assert(snapshot.scenario == scenario, "PORT_OUTFIT_SCOPE_CHANGED")
	local body = snapshot.pages[page]
	local sent = 0
	for i = 1, math.min(roundPages,#snapshot.pages) do sent += #snapshot.pages[i] end
	local status = if snapshot.count == 0 then "EMPTY" elseif sent == snapshot.count then "COMPLETE" else "INCOMPLETE"
	local header = ("PORT_OUTFITS %s %s page=%d/%d groups=%d scheduledRows=%d rows=%d"):format(
		scenario,status,page,#snapshot.pages,snapshot.count,sent,if body then #body else 0)
	if not body then return header .. " END" end
	local meta = http:JSONEncode({slots=outfitColumns,
		slotColumns="registered/fallback/expectedMissing/suppressed/notObservedOrUnspecified",
		keyColumns="job/culture/gender/profile/in-world-job-name", work="observed actions; empty means not seen, false means not sampled"})
	-- Exact byte budget, not an average row size; the report runner preserves 6,000 characters per step.
	return header .. "\n" .. meta .. "\n[" .. table.concat(body,",") .. "]"
end

local function animateNative(animator)
	if not animator then return false end
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.IsPlaying and track.WeightCurrent > 0.01 and track.Animation and track.Animation.AnimationId ~= "" then return true end
	end
	return false
end

local function change(a, b)
	if not a or not b then return false end
	return (a.Position - b.Position).Magnitude > 0.035 or a.LookVector:Dot(b.LookVector) < 0.997 or a.UpVector:Dot(b.UpVector) < 0.997
end

-- Movement requires measured world displacement and root-relative feet (attribute strings alone are not evidence).
local function portMotionDelta(now, before, dt)
	if dt <= 0 or dt > 0.45 then return false, false, false, false, false end
	local v = now.root.Position - before.root.Position
	local distance = Vector3.new(v.X, 0, v.Z).Magnitude
	local moving = distance > 0.07 and distance < math.max(1.5, dt * 12)
	local stayed = distance <= 0.07
	local turn = (moving or stayed) and now.root.LookVector:Dot(before.root.LookVector) < 0.997
	local legs = change(now.leftFoot, before.leftFoot) or change(now.rightFoot, before.rightFoot)
	local arms = change(now.leftArm, before.leftArm) or change(now.rightArm, before.rightArm)
	local spine = change(now.torso, before.torso)
	local sameActivity = now.activity == before.activity and now.activity ~= nil
	local routine = now.routine
	local profession = stayed and sameActivity and (routine == "work" or routine == "trade" or routine == "market_day")
		and not (now.activity == "walk" or now.activity == "idle" or now.activity == "look")
	local idle = stayed and sameActivity and not profession and (now.activity == "idle" or now.activity == "look"
		or routine == "rest" or routine == "leisure")
	return moving, moving and legs, turn, profession and arms, idle and (arms or spine)
end

function C.portMotion(id, passive)
	local f = portScope(id)
	local rows, roles = {}, {}
	local wearEvidence = {}
	local noRig, detached, wardrobeRigid, wardrobeLayered, changedRoster = 0, 0, 0, 0, 0
	local function part(m, name)
		local p = m:FindFirstChild(name)
		return p and p:IsA("BasePart") and p or nil
	end
	local roster = portResidents(f)
	for _, m in roster do
		local root, lf, rf = part(m, "HumanoidRootPart"), part(m, "LeftFoot"), part(m, "RightFoot")
		if not root or not lf or not rf then noRig += 1 continue end
		local role = tostring(m:GetAttribute("Job") or m:GetAttribute("AppearanceProfession") or "unspecified")
		local row = {m=m, root=root, lf=lf, rf=rf, la=part(m,"LeftLowerArm"), ra=part(m,"RightLowerArm"),
			torso=part(m,"UpperTorso"), role=role, outfit=outfitKey(m,f), wear={}, walk=0, leg=0, turn=0, work=0, idle=0, detach=0,
			animator=m:FindFirstChildWhichIsA("Animator",true)}
		for _, slot in m:GetChildren() do
			if not (slot.Name:sub(1,9) == "R15Asset_" or slot:IsA("Accessory")) then continue end
			local layered = slot:FindFirstChildWhichIsA("WrapLayer", true) ~= nil
			if layered then wardrobeLayered += 1 continue end
			local assetKey = slot.Name:match("^R15Asset_(.+)_[^_]+$")
			-- Use the real attachment and follow its relative transform; do not equate a visible MeshPart with fit.
			for _, joint in slot:GetDescendants() do
				local a, b
				if joint:IsA("WeldConstraint") and joint.Enabled then a,b=joint.Part0,joint.Part1
				elseif joint:IsA("Weld") and joint.Enabled then a,b=joint.Part0,joint.Part1 end
				if a and b and b:IsDescendantOf(slot) and a.Parent == m and renderablePart(b) then
					table.insert(row.wear,{a=a,b=b,offset=a.CFrame:ToObjectSpace(b.CFrame),asset=assetKey})
				elseif a and b and a:IsDescendantOf(slot) and b.Parent == m and renderablePart(a) then
					table.insert(row.wear,{a=b,b=a,offset=b.CFrame:ToObjectSpace(a.CFrame),asset=assetKey})
				end
			end
		end
		table.insert(rows,row)
	end
	local function observe(r)
		local cf = r.root.CFrame
		local function rel(p) return p and cf:ToObjectSpace(p.CFrame) or nil end
		return {root=cf, leftFoot=rel(r.lf), rightFoot=rel(r.rf), leftArm=rel(r.la),
			rightArm=rel(r.ra), torso=rel(r.torso), activity=r.m:GetAttribute("Activity"), routine=r.m:GetAttribute("DailyRoutine")}
	end
	local samplePairs = 0
	local readOnly = passive == true
	local priorClock = if readOnly then nil else workspace:GetAttribute("PortClockHour")
	local ok, err = pcall(function()
		for _, hour in (if readOnly then {false} else {8.6, 13.4, 19.2}) do
			if not readOnly then
				workspace:SetAttribute("PortClockHour", hour) -- existing controlled Studio fixture only
				task.wait(0.32)
				assert(math.abs(game:GetService("Lighting").ClockTime - hour) < 0.05, "PORT_MOTION_CLOCK_NOT_APPLIED")
			end
			local previous = {}
			for _, r in rows do if r.m:IsDescendantOf(f) then previous[r] = observe(r) end end
			local beforeTime = os.clock()
			for _ = 1, (if readOnly then 14 else 5) do
				task.wait(0.17)
				assert(portScope(id) == f, "PORT_MOTION_SCENE_REPLACED")
				local nowTime = os.clock()
				local dt = nowTime - beforeTime
				beforeTime = nowTime
				for _, r in rows do
					if not (r.m:IsDescendantOf(f) and r.root.Parent and r.lf.Parent and r.rf.Parent) then
						r.changed = true
						continue
					end
					local before, current = previous[r], observe(r)
					previous[r] = current
					if not before or dt > 0.45 then continue end
					samplePairs += 1
					local walk, step, turn, work, idle = portMotionDelta(current,before,dt)
					r.walk += if walk then 1 else 0
					r.leg += if step then 1 else 0
					r.turn += if turn then 1 else 0
					r.work += if work then 1 else 0
					if work then
						r.actions = r.actions or {}
						r.actions[current.activity] = (r.actions[current.activity] or 0) + 1
					end
					r.idle += if idle then 1 else 0
					r.native = r.native or animateNative(r.animator)
					if step or turn or work or idle then
						for _, w in r.wear do
							if not (w.a.Parent and w.b.Parent and w.a:IsDescendantOf(r.m) and w.b:IsDescendantOf(r.m)) then continue end
							r.wearSampled = true
							local now = w.a.CFrame:ToObjectSpace(w.b.CFrame)
							local distance = (w.offset.Position-now.Position).Magnitude
							local facing = w.offset.LookVector:Dot(now.LookVector)
							local drift = distance > 0.30 or facing < 0.96
							if drift then r.detach += 1 end
							-- [가공 피드백] Actual mounted asset and body joint only.
							-- This is diagnostic motion evidence, not a native clothing/visual PASS.
							if w.asset then
								local key = w.asset .. "/" .. w.a.Name
								local e = wearEvidence[key] or {asset=w.asset,bodyPart=w.a.Name,samples=0,drift=0,maxOffset=0,minFacing=1}
								e.samples += 1
								if drift then e.drift += 1 end
								e.maxOffset = math.max(e.maxOffset,distance)
								e.minFacing = math.min(e.minFacing,facing)
								wearEvidence[key] = e
							end
						end
					end
				end
			end
		end
	end)
	if not readOnly then workspace:SetAttribute("PortClockHour", priorClock) end
	if not ok then
		if tostring(err):find("PORT_MOTION_CLOCK_NOT_APPLIED", 1, true) then
			return "PORT_MOTION " .. id .. " NOT_EXERCISED CLOCK_NOT_APPLIED"
		end
		error(err)
	end
	local moved, walked, turn, work, idle, native, notExercised, stalled = 0, 0, 0, 0, 0, 0, 0, 0
	local workActions, jobEvidence = {}, {}
	for _, r in rows do
		local observedActions = jobEvidence[r.outfit] or {}
		jobEvidence[r.outfit] = observedActions
		local w, t, j, i = r.leg >= 2, r.turn >= 2, r.work >= 2, r.idle >= 2
		local ran = w or t or j or i
		if r.walk >= 3 then moved += 1; if not w then stalled += 1 end end
		if w then walked += 1 end
		if t then turn += 1 end
		if j then
			work += 1
			for action, count in r.actions or {} do
				if count >= 2 then
					workActions[action] = (workActions[action] or 0) + 1
					observedActions[action] = true
				end
			end
		end
		if i then idle += 1 end
		if r.native then native += 1 end
		if not ran then notExercised += 1 end
		if r.changed then changedRoster += 1 end
		if r.wearSampled then wardrobeRigid += 1 end
		if r.detach >= 2 then detached += 1 end
		local s = roles[r.role] or {0,0,0,0,0}
		s[1] += 1; s[2] += if w then 1 else 0; s[3] += if t then 1 else 0; s[4] += if j then 1 else 0; s[5] += if i then 1 else 0
		roles[r.role] = s
	end
	portJobMotion[f] = jobEvidence
	local wearRows = {}
	for _, e in wearEvidence do table.insert(wearRows,e) end
	table.sort(wearRows,function(a,b)
		if a.drift ~= b.drift then return a.drift > b.drift end
		return a.asset.."/"..a.bodyPart < b.asset.."/"..b.bodyPart
	end)
	local wearCount = #wearRows
	while #wearRows > 8 do table.remove(wearRows) end
	local status = if samplePairs == 0 or walked + turn + work + idle == 0 then "NOT_EXERCISED"
		elseif stalled > 0 or detached > 0 or changedRoster > 0 or notExercised > 0 or noRig > 0 then "NEEDS_REVIEW" else "OBSERVED"
	return ("PORT_MOTION %s %s rigs=%d/%d sampledPairs=%d moved=%d gait=%d turn=%d job=%d idle=%d noRig=%d stalled=%d notExercised=%d replaced=%d nativeTrack=%d rigidFollow=%d drift=%d wrapLayerSlots=%d\n"):format(
		id,status,#rows,#roster,samplePairs,moved,walked,turn,work,idle,noRig,stalled,notExercised,changedRoster,native,wardrobeRigid,detached,wardrobeLayered)
		.. game:GetService("HttpService"):JSONEncode({roleColumns={"rigs","gait","turn","job","idle"},roles=roles, actions=workActions,
			rigidAssetObservations=wearRows, rigidAssetObservationCount=wearCount,
			wearEvidenceScope="RIGID_ATTACHMENT_MOTION_ONLY", layeredFit="VISUAL_REVIEW_ONLY", scope=if readOnly then "Studio passive observations; clock unchanged" else "Studio port fixtures, observed motion only; absent native track can be scripted motion"})
end

return C
