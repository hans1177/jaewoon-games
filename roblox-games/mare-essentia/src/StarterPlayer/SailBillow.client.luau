--!nonstrict
-- [돛 바람 2026-12-24 오너 "선박도 돛 움직임 없어"] 배의 돛 메시(<배>_sails_<재질>)가 바람에 부풀었다 줄었다 한다.
-- 연출 전용(클라이언트): 돛 메시의 얇은 축(배 깊이)만 천천히 키웠다 줄여 '숨쉬는' 돛. 위치·충돌·항해 판정 무관.
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local tracked = {} -- [MeshPart] = { base = Vector3, axis = "X"|"Z", phase = number }

local function isSail(p)
	if not p:IsA("MeshPart") then return false end
	local n = string.lower(p.Name)
	local parentName = p.Parent and string.lower(p.Parent.Name) or ""
	return string.find(n, "_sails_", 1, true) ~= nil or string.find(parentName, "_sails_", 1, true) ~= nil
end

local function track(p)
	if tracked[p] or not isSail(p) then return end
	local s = p.Size
	if s.Magnitude < 0.5 then return end
	tracked[p] = { base = s, axis = if s.X <= s.Z then "X" else "Z", phase = math.random() * 6.28 }
	p.AncestryChanged:Connect(function(_, parent)
		if not parent then tracked[p] = nil end
	end)
end

for _, d in workspace:GetDescendants() do track(d) end
workspace.DescendantAdded:Connect(function(d) task.defer(track, d) end)

local function reduced()
	local ok, v = pcall(function() return GuiService.ReducedMotionEnabled end)
	return ok and v == true
end

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < 1 / 30 then return end -- 30fps 로 충분
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	local t = os.clock()
	local amp = if reduced() then 0.08 else 0.28
	for p, info in tracked do
		if p.Parent and (p.Position - eye).Magnitude < 320 then
			-- 큰 숨(바람 세기) + 잔떨림(펄럭)
			local k = 1 + amp * math.sin(t * 1.3 + info.phase) + amp * 0.25 * math.sin(t * 7.1 + info.phase * 2)
			-- 배 크기를 다른 코드가 바꿨으면(ScaleTo 등) 그 크기를 새 기준으로 삼는다.
			if info.last and (p.Size - info.last).Magnitude > 0.01 then
				local cur = p.Size
				local kk = info.lastK or 1
				info.base = if info.axis == "X" then Vector3.new(cur.X / kk, cur.Y, cur.Z) else Vector3.new(cur.X, cur.Y, cur.Z / kk)
			end
			local b = info.base
			local size = if info.axis == "X" then Vector3.new(b.X * k, b.Y, b.Z) else Vector3.new(b.X, b.Y, b.Z * k)
			if (p.Size - size).Magnitude > 0.002 then p.Size = size end
			info.last, info.lastK = p.Size, k
		end
	end
end)
