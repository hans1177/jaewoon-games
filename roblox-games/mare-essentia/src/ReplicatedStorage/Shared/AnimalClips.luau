--!strict
-- 파일명: AnimalClips.luau
-- [바이브 동물 클립 재생] 2026-12-22 오너 "제작기 고도화 아이디어 모두 적용"(#7).
-- Roblox는 업로드 때 glTF 애니메이션을 버린다. tools/vibe_animal_clips.py 가 등록 GLB의 클립을 뼈 회전(AnimalClipData)으로
-- 옮겨 두고, 여기서 수입된 모델의 같은 이름 Bone.Transform 에 재생한다. 생김새·크기·배치·충돌·게임 규칙은 건드리지 않는다.
-- 개체마다 시작 위상·속도를 흩뜨리고, 가끔 두리번/풀뜯기를 한 번 한 뒤 대기로 돌아간다. 멀면(카메라 160스터드) 쉰다.
local RunService = game:GetService("RunService")

local okData, Data = pcall(require, script.Parent:WaitForChild("AnimalClipData", 10))
local CLIPS: { [string]: any } = if okData and type(Data) == "table" then Data else {}

local AnimalClips = {}

type Track = {
	model: Model,
	bones: { [string]: Bone },
	set: { [string]: any },
	base: string,
	name: string,
	t: number,
	speed: number,
	nextExtra: number,
	rng: Random,
}

local tracks: { Track } = {}
local conn: RBXScriptConnection? = nil
local accum = 0
local FAR = 160
local STEP = 1 / 20

local function pose(clip: any, t: number): { [string]: CFrame }
	local times: { number } = clip.t
	local n = #times
	local len = times[n]
	if clip.loop and len > 0 then t = t % len else t = math.clamp(t, 0, len) end
	local k = 1
	while k < n and times[k + 1] <= t do k += 1 end
	local k2 = math.min(k + 1, n)
	local span = times[k2] - times[k]
	local a = if span > 0 then (t - times[k]) / span else 0
	local out: { [string]: CFrame } = {}
	for bone, q in clip.b do
		local i, j = (k - 1) * 4 + 1, (k2 - 1) * 4 + 1
		local c1 = CFrame.new(0, 0, 0, q[i], q[i + 1], q[i + 2], q[i + 3])
		local c2 = CFrame.new(0, 0, 0, q[j], q[j + 1], q[j + 2], q[j + 3])
		out[bone] = c1:Lerp(c2, a)
	end
	return out
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position
	for idx = #tracks, 1, -1 do
		local tr = tracks[idx]
		if not tr.model.Parent then
			table.remove(tracks, idx)
			continue
		end
		local pivot = tr.model:GetPivot().Position
		if eye and (pivot - eye).Magnitude > FAR then continue end
		tr.t += dt * tr.speed
		local clip = tr.set[tr.name]
		local len = clip.t[#clip.t]
		if tr.name ~= tr.base and tr.t >= len then
			tr.name, tr.t = tr.base, 0
			clip = tr.set[tr.base]
		elseif tr.name == tr.base and tr.t >= tr.nextExtra then
			local extras: { string } = {}
			for _, e in { "Idle_Look", "Graze" } do
				if tr.set[e] and e ~= tr.base then table.insert(extras, e) end
			end
			if #extras > 0 then
				tr.name, tr.t = extras[tr.rng:NextInteger(1, #extras)], 0
				clip = tr.set[tr.name]
			end
			tr.nextExtra = tr.rng:NextNumber(7, 14)
		end
		for bone, cf in pose(clip, tr.t) do
			local b = tr.bones[bone]
			if b and b.Parent then b.Transform = cf end
		end
	end
	if #tracks == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

function AnimalClips.has(species: string): boolean
	return CLIPS[species] ~= nil
end

-- 수입된 동물 모델에 생성기 클립을 건다. 반환: 재생 시작 여부. prefer: "Swim_Slow"·"Fly_Glide" 등(없으면 Idle).
function AnimalClips.attach(model: Model, species: string, prefer: string?): boolean
	local set = CLIPS[species]
	if not set or not model then return false end
	local base = if prefer and set[prefer] then prefer
		elseif set.Idle then "Idle" elseif set.Swim_Slow then "Swim_Slow" elseif set.Fly_Glide then "Fly_Glide" else nil
	if not base then return false end
	local bones: { [string]: Bone } = {}
	local found = 0
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name] = d
			found += 1
		end
	end
	if found == 0 then
		model:SetAttribute("VibeClip", "NO_BONES")
		return false
	end
	local rng = Random.new((#model.Name * 131 + math.floor(model:GetPivot().Position.X * 7)) % 2147483647)
	local len = set[base].t[#set[base].t]
	table.insert(tracks, { model = model, bones = bones, set = set, base = base, name = base,
		t = rng:NextNumber(0, math.max(len, 0.01)), speed = rng:NextNumber(0.9, 1.1), nextExtra = rng:NextNumber(4, 12), rng = rng })
	model:SetAttribute("VibeClip", base)
	if not conn then
		conn = RunService.Heartbeat:Connect(function(dt)
			accum += dt
			if accum < STEP then return end
			local d = accum
			accum = 0
			step(d)
		end)
	end
	return true
end

function AnimalClips.count(): number
	return #tracks
end

return AnimalClips
