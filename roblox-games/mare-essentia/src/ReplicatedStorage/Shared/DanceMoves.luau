--!strict
-- 파일명: DanceMoves.luau
-- [모션 제작기] 2026-12-22 오너 "모션 액션 춤출 수 있을 정도, 다양한 모션 액션 제작기, 파티클 효과 포함".
-- 순수 데이터·수식 모듈(Roblox 전역 없음): 동작 원소(move) 함수 + 지역 춤/감정표현 안무표 → R15 관절 각도(도)와 골반 이동.
-- 새 춤 = 안무표 한 줄(원소 이름·박자 수·박자 빠르기·효과)만 추가하면 된다. 재생·파티클은 DanceEmote.client.luau.
-- 관절 이름은 R15 부위 이름(LowerTorso·UpperTorso·Head·Left/RightUpperArm·LowerArm·Hand·UpperLeg·LowerLeg·Foot).
-- 게임 규칙·저장·이동 속도·피해와 무관한 표시 전용.

export type Pose = { [string]: { number } } -- joint -> {rx, ry, rz, px, py, pz} (도, 스터드)
export type Step = { move: string, beats: number }
export type Dance = {
	id: string, name: string, kind: "dance" | "emote", region: string?, bpm: number, loop: boolean,
	effect: string?, steps: { Step },
}

local M = {}

local sin, cos, pi = math.sin, math.cos, math.pi
local function s(u: number): number return sin(u * 2 * pi) end
local function c(u: number): number return cos(u * 2 * pi) end
local function ease(u: number): number return u * u * (3 - 2 * u) end

local function legs(pose: Pose, bendL: number, bendR: number, liftL: number?, liftR: number?)
	-- 무릎 굽힘(도)으로 엉덩이·무릎·발목을 함께 맞춘다(발바닥이 땅에 평행).
	local lL, lR = liftL or 0, liftR or 0
	pose.LeftUpperLeg = { bendL * 0.5 + lL, 0, 0 }
	pose.LeftLowerLeg = { -bendL - lL * 0.8, 0, 0 }
	pose.LeftFoot = { bendL * 0.5 - lL * 0.2, 0, 0 }
	pose.RightUpperLeg = { bendR * 0.5 + lR, 0, 0 }
	pose.RightLowerLeg = { -bendR - lR * 0.8, 0, 0 }
	pose.RightFoot = { bendR * 0.5 - lR * 0.2, 0, 0 }
end

-- 동작 원소: (u = 박자 안 위치 0..1, beat = 몇 번째 박자) -> 자세
local MOVES: { [string]: (number, number) -> Pose } = {}

MOVES.bounce = function(u: number, beat: number): Pose
	local p: Pose = {}
	local dip = (1 - c(u)) * 0.5
	legs(p, 18 * dip, 18 * dip)
	p.LowerTorso = { 0, 0, 0, 0, -0.18 * dip, 0 }
	p.UpperTorso = { 4 * dip, 0, 0 }
	p.Head = { 6 * dip, 0, 0 }
	local side = if beat % 2 == 0 then 1 else -1
	p.LeftUpperArm = { 20 * side * dip, 0, -12 }
	p.RightUpperArm = { -20 * side * dip, 0, 12 }
	p.LeftLowerArm = { 35, 0, 0 }
	p.RightLowerArm = { 35, 0, 0 }
	return p
end

MOVES.sway = function(u: number, beat: number): Pose
	local p: Pose = {}
	local side = s((beat + u) / 2)
	legs(p, 8 + 6 * math.max(0, side), 8 + 6 * math.max(0, -side))
	p.LowerTorso = { 0, 8 * side, 6 * side, 0.15 * side, -0.06, 0 }
	p.UpperTorso = { 0, -6 * side, -8 * side }
	p.Head = { 0, 4 * side, 4 * side }
	p.LeftUpperArm = { -10, 0, -25 - 15 * side }
	p.RightUpperArm = { -10, 0, 25 - 15 * side }
	p.LeftLowerArm = { 25, 0, 0 }
	p.RightLowerArm = { 25, 0, 0 }
	return p
end

MOVES.jig = function(u: number, beat: number): Pose   -- 뱃사람 혼파이프: 팔짱 끼고 한 발씩 앞으로 차기 + 깡충
	local p: Pose = {}
	local hop = math.max(0, s(u * 0.5)) -- 박자 앞부분에 뜀
	local left = beat % 2 == 0
	local kick = sin(u * pi) * 55
	legs(p, if left then 10 else 22 * (1 - hop), if left then 22 * (1 - hop) else 10, if left then kick else 0, if left then 0 else kick)
	p.LowerTorso = { 0, if left then 6 else -6, 0, 0, 0.25 * hop - 0.05, 0 }
	p.UpperTorso = { -4, 0, 0 }
	p.Head = { -4, if left then -6 else 6, 0 }
	p.LeftUpperArm = { -55, 0, 20 }   -- 팔짱
	p.LeftLowerArm = { 95, 0, 0 }
	p.RightUpperArm = { -60, 0, -20 }
	p.RightLowerArm = { 100, 0, 0 }
	return p
end

MOVES.heel = function(u: number, beat: number): Pose  -- 플라멩코: 곡선으로 올린 팔, 손목 돌림, 뒤꿈치 구르기, 꼿꼿한 상체
	local p: Pose = {}
	local stamp = math.max(0, 1 - u * 4)
	local left = beat % 2 == 0
	legs(p, if left then 14 * stamp else 6, if left then 6 else 14 * stamp, if left then 12 * (1 - stamp) else 0, if left then 0 else 12 * (1 - stamp))
	p.LowerTorso = { 0, 10 * s(beat / 4 + u / 4), 0 }
	p.UpperTorso = { -8, -12 * s(beat / 4 + u / 4), 0 }
	p.Head = { -6, 16 * s(beat / 4 + u / 4), 0 }
	p.LeftUpperArm = { -150, 0, -30 }
	p.LeftLowerArm = { 40, 0, -10 }
	p.LeftHand = { 0, 0, 60 * s(u) }
	p.RightUpperArm = { -40, 0, 70 }
	p.RightLowerArm = { 60, 0, 20 }
	p.RightHand = { 0, 0, -60 * s(u + 0.5) }
	return p
end

MOVES.spin = function(u: number, beat: number): Pose  -- 수피 회전: 오른손 위(하늘), 왼손 아래(땅), 몸 전체 회전
	local p: Pose = {}
	legs(p, 6, 6)
	p.LowerTorso = { 0, -((beat % 2) + u) * 180, 0 }
	p.UpperTorso = { 0, 0, 0 }
	p.Head = { 0, 0, 14 }
	p.RightUpperArm = { -150, 0, 30 }
	p.RightLowerArm = { 15, 0, 0 }
	p.LeftUpperArm = { -60, 0, -50 }
	p.LeftLowerArm = { 10, 0, 0 }
	p.LeftHand = { 0, 0, -30 }
	return p
end

MOVES.bon = function(u: number, beat: number): Pose   -- 본오도리: 앞으로 걸으며 두 손을 번갈아 밀고 위로, 박수
	local p: Pose = {}
	local phase = beat % 4
	local dip = (1 - c(u)) * 0.5
	legs(p, 14 * dip, 14 * dip, if phase == 1 then 20 * sin(u * pi) else 0, if phase == 3 then 20 * sin(u * pi) else 0)
	p.LowerTorso = { 0, if phase < 2 then 12 else -12, 0, 0, -0.1 * dip, 0 }
	if phase == 0 or phase == 2 then
		p.LeftUpperArm = { -100 + 30 * dip, 0, -10 }
		p.RightUpperArm = { -40, 0, 10 }
		p.LeftLowerArm = { 30, 0, 0 }
		p.RightLowerArm = { 80, 0, 0 }
	else  -- 박수
		local clap = math.abs(s(u * 2))
		p.LeftUpperArm = { -70, -10, 18 * clap }
		p.RightUpperArm = { -70, 10, -18 * clap }
		p.LeftLowerArm = { 40, 0, 0 }
		p.RightLowerArm = { 40, 0, 0 }
	end
	p.Head = { 6 * dip, 0, 0 }
	return p
end

MOVES.fan = function(u: number, beat: number): Pose   -- 부채춤 느낌: 천천히 팔을 가로로 쓸고 무릎 낮추기
	local p: Pose = {}
	local w = s((beat + u) / 4)
	local dip = (1 - c((beat + u) / 2)) * 0.5
	legs(p, 20 * dip, 20 * dip)
	p.LowerTorso = { 0, 15 * w, 0, 0, -0.2 * dip, 0 }
	p.UpperTorso = { 4, 10 * w, 0 }
	p.Head = { 4, 12 * w, 0 }
	p.LeftUpperArm = { -80 - 30 * w, -40 * w, -50 }
	p.RightUpperArm = { -80 + 30 * w, -40 * w, 50 }
	p.LeftLowerArm = { 15, 0, 0 }
	p.RightLowerArm = { 15, 0, 0 }
	p.LeftHand = { 0, 0, 30 * w }
	p.RightHand = { 0, 0, 30 * w }
	return p
end

MOVES.samba = function(u: number, beat: number): Pose -- 빠른 엉덩이 흔들기 + 스텝 터치 + 팔 펌프
	local p: Pose = {}
	local side = if beat % 2 == 0 then 1 else -1
	local hip = s(u * 2)
	legs(p, 12 + 8 * math.max(0, hip), 12 + 8 * math.max(0, -hip), if side > 0 then 10 * sin(u * pi) else 0, if side < 0 then 10 * sin(u * pi) else 0)
	p.LowerTorso = { 0, 6 * side, 12 * hip, 0.12 * hip, -0.08, 0 }
	p.UpperTorso = { 0, -4 * side, -10 * hip }
	p.Head = { 0, 0, 5 * hip }
	p.LeftUpperArm = { -40 - 30 * math.max(0, hip), 0, -20 }
	p.RightUpperArm = { -40 - 30 * math.max(0, -hip), 0, 20 }
	p.LeftLowerArm = { 80, 0, 0 }
	p.RightLowerArm = { 80, 0, 0 }
	return p
end

MOVES.waltz = function(u: number, beat: number): Pose -- 왈츠 박스 스텝(홀로): 1박 깊게, 2·3박 올라섬, 팔은 상대를 안은 틀
	local p: Pose = {}
	local b = beat % 3
	local down = if b == 0 then (1 - c(u)) * 0.5 else 0
	local rise = if b ~= 0 then sin(u * pi) else 0
	legs(p, 18 * down, 18 * down)
	p.LowerTorso = { 0, -((beat % 12) + u) * 30, 0, 0, -0.15 * down + 0.08 * rise, 0 }
	p.UpperTorso = { -4, 0, 4 }
	p.Head = { -4, -20, 0 }
	p.LeftUpperArm = { -85, 0, -40 }
	p.LeftLowerArm = { 70, 0, 0 }
	p.RightUpperArm = { -60, 20, 60 }
	p.RightLowerArm = { 50, 0, 0 }
	return p
end

MOVES.clap = function(u: number, beat: number): Pose
	local p: Pose = {}
	local clap = math.abs(s(u))
	legs(p, 6, 6)
	p.LeftUpperArm = { -65, -15, 25 * clap }
	p.RightUpperArm = { -65, 15, -25 * clap }
	p.LeftLowerArm = { 50, 0, 0 }
	p.RightLowerArm = { 50, 0, 0 }
	p.Head = { 4 * (1 - clap), 0, 0 }
	return p
end

MOVES.cheer = function(u: number, beat: number): Pose
	local p: Pose = {}
	local pump = (1 - c(u)) * 0.5
	legs(p, 12 * pump, 12 * pump)
	p.LowerTorso = { 0, 0, 0, 0, 0.15 * (1 - pump), 0 }
	p.UpperTorso = { -10, 0, 0 }
	p.Head = { -15, 0, 0 }
	p.LeftUpperArm = { -165 + 25 * pump, 0, -20 }
	p.RightUpperArm = { -165 + 25 * pump, 0, 20 }
	p.LeftLowerArm = { 10 + 40 * pump, 0, 0 }
	p.RightLowerArm = { 10 + 40 * pump, 0, 0 }
	return p
end

MOVES.wave = function(u: number, beat: number): Pose
	local p: Pose = {}
	legs(p, 4, 4)
	p.RightUpperArm = { -150, 0, 25 }
	p.RightLowerArm = { 20, 0, 25 * s(u) }
	p.RightHand = { 0, 0, 20 * s(u) }
	p.Head = { 0, -8, 4 }
	return p
end

MOVES.bow = function(u: number, beat: number): Pose   -- 정중한 인사: 오른손 가슴, 왼팔 옆으로, 허리 숙임
	local p: Pose = {}
	local d = sin(math.min(1, (beat + u) / 2) * pi)
	legs(p, 6 * d, 6 * d)
	p.LeftUpperLeg = { 4 * d, 0, 0 }
	p.LowerTorso = { 22 * d, 0, 0 }
	p.UpperTorso = { 18 * d, 0, 0 }
	p.Head = { 12 * d, 0, 0 }
	p.RightUpperArm = { -50 * d, 30 * d, -10 }
	p.RightLowerArm = { 100 * d, 0, 0 }
	p.LeftUpperArm = { 20 * d, 0, -40 * d }
	return p
end

MOVES.salute = function(u: number, beat: number): Pose
	local p: Pose = {}
	local a = ease(math.min(1, (beat + u) / 1))
	legs(p, 0, 0)
	p.UpperTorso = { -4 * a, 0, 0 }
	p.Head = { -4 * a, 0, 0 }
	p.RightUpperArm = { -110 * a, -40 * a, 50 * a }
	p.RightLowerArm = { 120 * a, 0, 0 }
	p.RightHand = { 0, 0, 20 * a }
	return p
end

MOVES.toast = function(u: number, beat: number): Pose -- 건배: 오른팔을 들어 올렸다 마시는 동작
	local p: Pose = {}
	local t = (beat + u) / 4
	local raise = if t < 0.4 then ease(t / 0.4) else if t < 0.6 then 1 else 1 - ease((t - 0.6) / 0.4)
	legs(p, 6, 6)
	p.RightUpperArm = { -150 * raise - 40 * (1 - raise), 0, 15 }
	p.RightLowerArm = { 30 + 60 * (1 - raise), 0, 0 }
	p.LeftUpperArm = { -10, 0, -10 }
	p.Head = { -12 * raise, 0, 0 }
	p.UpperTorso = { -6 * raise, 0, 0 }
	return p
end

MOVES.stomp = function(u: number, beat: number): Pose -- 바닥 구르기(하카·전사 춤 느낌의 힘 있는 발 구르기, 무릎 넓게)
	local p: Pose = {}
	local left = beat % 2 == 0
	local hit = math.max(0, 1 - u * 3)
	legs(p, 35, 35, if left then 25 * (1 - hit) else 0, if left then 0 else 25 * (1 - hit))
	p.LeftUpperLeg[3] = -18
	p.RightUpperLeg[3] = 18
	p.LowerTorso = { 8, 0, 0, 0, -0.35, 0 }
	p.UpperTorso = { 10, 0, 0 }
	p.LeftUpperArm = { -70, -30, -30 }
	p.RightUpperArm = { -70, 30, 30 }
	p.LeftLowerArm = { 90, 0, 0 }
	p.RightLowerArm = { 90, 0, 0 }
	p.LeftHand = { 0, 0, 25 * s(u * 3) }
	p.RightHand = { 0, 0, -25 * s(u * 3) }
	return p
end

M.Moves = MOVES

-- 안무표: 지역 춤 8 + 감정표현 7. 새 춤은 여기 한 줄.
local DANCES: { Dance } = {
	{ id = "hornpipe", name = "뱃사람 혼파이프", kind = "dance", region = "west", bpm = 132, loop = true, effect = "notes",
		steps = { { move = "jig", beats = 8 }, { move = "bounce", beats = 4 }, { move = "clap", beats = 4 } } },
	{ id = "flamenco", name = "플라멩코", kind = "dance", region = "south", bpm = 112, loop = true, effect = "petals_red",
		steps = { { move = "heel", beats = 8 }, { move = "clap", beats = 2 }, { move = "heel", beats = 6 } } },
	{ id = "sema", name = "수피 회전", kind = "dance", region = "levant", bpm = 60, loop = true, effect = "whirl",
		steps = { { move = "spin", beats = 8 } } },
	{ id = "samba", name = "삼바", kind = "dance", region = "tropical", bpm = 104, loop = true, effect = "confetti",
		steps = { { move = "samba", beats = 8 }, { move = "cheer", beats = 2 }, { move = "samba", beats = 6 } } },
	{ id = "fan", name = "부채춤", kind = "dance", region = "eastasia", bpm = 72, loop = true, effect = "petals_pink",
		steps = { { move = "fan", beats = 8 } } },
	{ id = "bon", name = "본오도리", kind = "dance", region = "japan", bpm = 96, loop = true, effect = "lanterns",
		steps = { { move = "bon", beats = 8 } } },
	{ id = "waltz", name = "왈츠", kind = "dance", region = "west", bpm = 90, loop = true, effect = "sparkle",
		steps = { { move = "waltz", beats = 12 } } },
	{ id = "haka", name = "전사의 발 구르기", kind = "dance", region = "tropical", bpm = 100, loop = true, effect = "dust",
		steps = { { move = "stomp", beats = 8 } } },
	{ id = "party", name = "축제 춤", kind = "dance", region = nil, bpm = 120, loop = true, effect = "confetti",
		steps = { { move = "bounce", beats = 4 }, { move = "sway", beats = 4 }, { move = "cheer", beats = 2 }, { move = "clap", beats = 2 } } },
	{ id = "wave", name = "손 흔들기", kind = "emote", bpm = 100, loop = false, steps = { { move = "wave", beats = 4 } } },
	{ id = "bow", name = "인사", kind = "emote", bpm = 60, loop = false, steps = { { move = "bow", beats = 3 } } },
	{ id = "salute", name = "경례", kind = "emote", bpm = 60, loop = false, effect = "sparkle", steps = { { move = "salute", beats = 3 } } },
	{ id = "cheer", name = "환호", kind = "emote", bpm = 120, loop = false, effect = "confetti", steps = { { move = "cheer", beats = 6 } } },
	{ id = "clap", name = "박수", kind = "emote", bpm = 140, loop = false, steps = { { move = "clap", beats = 8 } } },
	{ id = "toast", name = "건배", kind = "emote", bpm = 80, loop = false, effect = "sparkle", steps = { { move = "toast", beats = 4 } } },
}
local BY_ID: { [string]: Dance } = {}
for _, d in DANCES do
	BY_ID[d.id] = d
end
M.Dances = DANCES
M.byId = BY_ID

function M.length(d: Dance): number
	local beats = 0
	for _, st in d.steps do
		beats += st.beats
	end
	return beats * 60 / d.bpm
end

-- t초 시점 자세. loop=false 동작은 끝나면 nil(호출자가 정지).
function M.sample(d: Dance, t: number): Pose?
	local beatLen = 60 / d.bpm
	local total = M.length(d)
	if not d.loop and t >= total then return nil end
	local tt = t % total
	local beatPos = tt / beatLen
	local acc = 0
	for _, st in d.steps do
		if beatPos < acc + st.beats then
			local local_ = beatPos - acc
			local beat = math.floor(local_)
			local move = MOVES[st.move]
			return if move then move(local_ - beat, beat) else {}
		end
		acc += st.beats
	end
	return {}
end

-- 박자 시작 여부(효과·발 구르기 먼지 등 박자 맞춤용)
function M.beatIndex(d: Dance, t: number): number
	return math.floor(t * d.bpm / 60)
end

table.freeze(M)
return M
