--!nonstrict
-- [동물 뼈대 애니 2026-12-24 오너 "동물 스케이트 탄다 · 뼈대 넣어"]
-- 리그(Bone) 있는 등록 동물 모델에 원본 glb 애니메이션(AnimalClips, 뼈 회전)을 Bone.Transform 으로 재생한다.
-- 연출 전용: 위치·판정·보상은 호출하는 장면이 그대로 가진다. 리그/데이터가 없으면 nil 을 돌려 기존 연출 유지.
local ClipFolder = script.Parent:WaitForChild("AnimalClips")
local cache = {}
-- 종마다 별도 모듈(필요할 때만 불러 메모리 절약). 이름의 '-'는 '_'로 저장됨.
local function clipsFor(species)
	if type(species) ~= "string" then return nil end
	local key = string.gsub(species, "-", "_")
	if cache[key] ~= nil then return cache[key] or nil end
	local mod = ClipFolder:FindFirstChild(key)
	local ok, data = false, nil
	if mod and mod:IsA("ModuleScript") then ok, data = pcall(require, mod) end
	cache[key] = if ok and type(data) == "table" then data else false
	return cache[key] or nil
end

local M = {}

local FALLBACK = {
	run = { "run", "trot", "walk" },
	trot = { "trot", "walk", "run" },
	walk = { "walk", "trot" },
	eat = { "eat", "idle" },
	alert = { "alert", "idle" },
	flee = { "flee", "run" },
	attack = { "attack", "alert" },
	hit = { "hit", "alert" },
	death = { "death" },
	idle = { "idle" },
}

local function frameCF(frame, k)
	local b = (k - 1) * 4
	return CFrame.new(0, 0, 0, frame[b + 1], frame[b + 2], frame[b + 3], frame[b + 4])
end

-- species: 등록 이름(예: "deer"). 모델 안 Bone 이름이 데이터와 맞아야 동작한다.
function M.attach(model, species)
	local data = clipsFor(species)
	if not (model and data) then return nil end
	local bones = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") then bones[d.Name] = d end
	end
	if next(bones) == nil then return nil end
	local self = { data = data, bones = bones, key = nil, clip = nil, t = 0, speed = 1, once = false, done = false }

	function self.play(key, speed, once)
		local list = FALLBACK[key] or { key }
		local pick, picked = nil, nil
		for _, k in list do
			if data[k] then pick, picked = data[k], k break end
		end
		if not pick then return false end
		self.speed = speed or 1
		if picked == self.key then return true end
		self.key, self.clip, self.t, self.once, self.done = picked, pick, 0, once == true, false
		return true
	end

	function self.step(dt)
		local clip = self.clip
		if not clip or self.done then return end
		self.t += dt * self.speed
		local dur = math.max(clip.dur, 1 / clip.fps)
		if self.t >= dur then
			if self.once then self.t = dur; self.done = true else self.t %= dur end
		end
		local n = #clip.frames
		local f = self.t * clip.fps
		local i0 = math.clamp(math.floor(f) + 1, 1, n)
		local i1 = if i0 >= n then (if self.once then n else 1) else i0 + 1
		local u = f - math.floor(f)
		local a, b = clip.frames[i0], clip.frames[i1]
		for k, name in clip.bones do
			local bone = bones[name]
			if bone then bone.Transform = frameCF(a, k):Lerp(frameCF(b, k), u) end
		end
	end

	function self.stop()
		for _, bone in bones do bone.Transform = CFrame.identity end
		self.clip, self.key = nil, nil
	end
	return self
end

function M.has(species)
	return clipsFor(species) ~= nil
end

return M
