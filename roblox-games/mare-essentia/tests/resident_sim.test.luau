-- [주민 하루 미리 돌리기 · 바이브 엔진 v3] 스튜디오 없이 주민 수백 명의 2주를 돌려 통계로 거른다.
-- 빈 시간·같은 일 연속 반복·하루 활동 가짓수·쉬는 비율을 숫자로 본다.
local L = require("./Shared/ResidentLife")
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else failed += 1; print("FAIL: " .. name .. (detail and (" -> " .. tostring(detail)) or "")) end
end
local JOBS = { "merchant", "craftsman", "farmer", "fisher", "sailor", "laborer", "guard", "official", "clergy" }
local CULTURES = { "north", "britain", "france", "iberia", "italy", "hanse", "nordic", "ottoman", "desert", "swahili", "malabar", "china", "japan", "korea", "colonial", "tropic" }
local TIMES = {
	merchant = { wake = 6.6, market = 9.4, leave = 17.2, home = 21.8 }, sailor = { wake = 5.2, market = 9.8, leave = 16.8, home = 21.0 },
	guard = { wake = 5.8, market = 10.6, leave = 16.4, home = 22.1 }, craftsman = { wake = 6.2, market = 10.7, leave = 16.7, home = 21.0 },
	farmer = { wake = 5.0, market = 10.4, leave = 15.7, home = 20.7 }, fisher = { wake = 4.8, market = 10.0, leave = 16.2, home = 20.5 },
	official = { wake = 7.0, market = 11.0, leave = 16.3, home = 21.1 }, laborer = { wake = 5.6, market = 10.2, leave = 16.0, home = 20.9 },
	clergy = { wake = 6.8, market = 11.2, leave = 16.0, home = 20.6 },
}
local people, days = 0, 0
local gapDays, repeatMax, sumDistinct, minDistinct, idleShare, idleN = 0, 0, 0, 999, 0, 0
local IDLE = { ["기대어 쉬기"] = true, ["잠자리 준비"] = true, ["창밖 보기"] = true, ["앓아누움"] = true }
for s = 1, 270 do
	local job = JOBS[s % #JOBS + 1]
	local culture = CULTURES[(s // 9) % #CULTURES + 1]
	local p = L.profile(s * 37 + 11, job, culture, s % 2 == 0)
	people += 1
	for day = 0, 13 do
		days += 1
		local rows, ev = L.agenda(p, TIMES[job], day % 7, day)
		-- 빈 시간
		local covered = 0
		for _, r in rows do covered += r.t1 - r.t0 end
		if math.abs(covered - 24) > 0.05 then gapDays += 1 end
		-- 같은 일 연속(이동·잠 제외)
		local run, last, distinct, awake, idle = 0, nil, {}, 0, 0
		for _, r in rows do
			if not r.from and r.routine ~= "sleep" and r.label then
				distinct[r.label] = true
				awake += r.t1 - r.t0
				if IDLE[r.label] then idle += r.t1 - r.t0 end
				if r.label == last then run += 1 else run = 1 end
				last = r.label
				if run > repeatMax then repeatMax = run end
			end
		end
		local n = 0
		for _ in distinct do n += 1 end
		if ev ~= "sick" then
			sumDistinct += n
			minDistinct = math.min(minDistinct, n)
			idleShare += idle / math.max(1, awake)
			idleN += 1
		end
	end
end
local avgDistinct = sumDistinct / math.max(1, idleN)
local avgIdle = idleShare / math.max(1, idleN)
print(string.format("주민 시뮬레이션: %d명 × 14일 = %d일 · 하루 활동 평균 %.1f가지(최소 %d) · 같은 일 최대 연속 %d칸 · 멍하니 비율 %.0f%% · 빈 시간 있는 날 %d",
	people, days, avgDistinct, minDistinct, repeatMax, avgIdle * 100, gapDays))
check("빈 시간 없는 하루", gapDays == 0, gapDays)
check("하루 활동 평균 12가지 이상", avgDistinct >= 12, avgDistinct)
check("가장 단조로운 날도 8가지 이상", minDistinct >= 8, minDistinct)
check("같은 일 연속 3칸 이하", repeatMax <= 3, repeatMax)
check("멍하니 있는 시간 15% 이하", avgIdle <= 0.15, avgIdle)
print(string.format("주민 시뮬레이션 테스트: 통과 %d, 실패 %d", passed, failed))
if failed > 0 then error("주민 시뮬레이션 테스트 실패") end
