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
	local x,y,z,w = frame[b + 1], frame[b + 2], frame[b + 3], frame[b + 4]
	local n = math.sqrt(x*x+y*y+z*z+w*w)
	if n < 1e-6 then return CFrame.identity end
	return CFrame.new(0, 0, 0, x/n,y/n,z/n,w/n)
end

-- species: 등록 이름(예: "deer"). 모델 안 Bone 이름이 데이터와 맞아야 동작한다.
function M.attach(model, species)
	local data = clipsFor(species)
	if not (model and data) then return nil end
	local bones, duplicates, initial = {}, {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") then
			if bones[d.Name] then duplicates[d.Name] = true end
			bones[d.Name] = d
		end
	end
	local usable = {}
	for key, clip in data do
		if type(clip.bones) ~= "table" or #clip.bones == 0 or type(clip.frames) ~= "table" or #clip.frames < 2 then continue end
		local ok = true
		for _, name in clip.bones do
			if not bones[name] or duplicates[name] then ok = false; break end
		end
		if ok then
			usable[key] = clip
			for _, name in clip.bones do initial[name] = bones[name].Transform end
		end
	end
	if next(usable) == nil then return nil end
	local self = { data = usable, bones = bones, key = nil, clip = nil, t = 0, speed = 1, once = false, done = false }
	local function resetClip()
		if not self.clip then return end
		for _, name in self.clip.bones do
			local bone = bones[name]
			if bone and bone.Parent then bone.Transform = initial[name] end
		end
	end

	function self.play(key, speed, once)
		local list = FALLBACK[key] or { key }
		local pick, picked = nil, nil
		for _, k in list do
			if usable[k] then pick, picked = usable[k], k break end
		end
		if not pick then self.stop(); return false end
		self.speed = speed or 1
		if picked == self.key and self.once == (once == true) then return true end
		resetClip()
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
		local f = math.min(self.t * clip.fps, n-1)
		if self.once and self.done then f = n-1 end
		local i0 = math.clamp(math.floor(f) + 1, 1, n)
		local i1 = math.min(i0 + 1, n)
		-- Last stored sample may be closer than 1/fps to the previous sample.
		local u = f - math.floor(f)
		if i0 == n-1 and clip.dur < (n-1)/clip.fps then
			local span = clip.dur-(n-2)/clip.fps
			if span>0 then u=math.clamp((self.t-(n-2)/clip.fps)/span,0,1) end
		end
		local a, b = clip.frames[i0], clip.frames[i1]
		for k, name in clip.bones do
			local bone = bones[name]
			if bone and bone.Parent then bone.Transform = frameCF(a, k):Lerp(frameCF(b, k), u) end
		end
	end

	function self.stop()
		resetClip()
		self.clip, self.key, self.done = nil, nil, false
	end
	return self
end

function M.has(species)
	return clipsFor(species) ~= nil
end

return M

