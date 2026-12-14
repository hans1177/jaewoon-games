--!nonstrict
-- 팔룬 한 지점의 게임 수위 지수. 실측 강수·지하수·증기기관 데이터가 아니다.
-- 기존 서버 항해 예보의 스톡홀름 지역 분류를 넓은 유역의 대리 입력으로만 사용한다.
local Voyage = require(script.Parent.Voyage)

local H = {}
H.SITE = "falun_mine"
H.ANCHOR = "stockholm"
H.HORIZON = "Terrain/field_falun_mine"

local VERSION, BASELINE, COOLDOWN, MAX_CLOSURE = 1, 30, 120, 4
local HIGH, LOW, CAPACITY = 5, 1, 8
local STEP = { rain = 2, storm = 3, clear = -2, tail = -2, head = -1, calm = -1 }
local STATE = { open = true, closed = true, reopened = true, unconfirmed = true }

local function integer(n, lo, hi)
	return type(n) == "number" and n >= lo and n <= hi and n == math.floor(n)
end

function H.fresh(day)
	return { version = VERSION, day = day, baseline = day, index = 0, dry = 0, status = "open" }
end

function H.restore(value, day)
	if not integer(day, 0, 365000) or type(value) ~= "table" or value.version ~= VERSION
		or value.day ~= day or not integer(value.baseline, 0, day) or not integer(value.index, 0, CAPACITY)
		or not integer(value.dry, 0, 1) or not STATE[value.status] then return nil end
	if value.started ~= nil and not integer(value.started, value.baseline + BASELINE + 1, day) then return nil end
	if value.ended ~= nil and (not value.started or not integer(value.ended, value.started + 1, day)) then return nil end
	if value.status == "closed" then
		if not value.started or value.ended or day - value.started >= MAX_CLOSURE then return nil end
	elseif value.status == "reopened" or value.status == "unconfirmed" then
		if not value.ended or value.dry ~= 0 then return nil end
	else
		if value.started or value.ended or value.dry ~= 0 then return nil end
	end
	return { version = VERSION, day = day, baseline = value.baseline, index = value.index, dry = value.dry,
		status = value.status, started = value.started, ended = value.ended }
end

function H.advance(record, day)
	if not integer(day, 1, 365000) then return nil end
	local same = H.restore(record, day)
	if same then return same end -- existing world day/retry never credits a second wet day
	local nextRecord = H.restore(record, day - 1) or H.fresh(day - 1)
	nextRecord.day = day
	if day <= nextRecord.baseline + BASELINE then return nextRecord end
	local forecast = Voyage.weather(day, H.ANCHOR)
	local change = STEP[forecast.id]
	-- Unknown forecasts provide neither wet evidence nor verified clearance.
	if not change then return H.fresh(day) end
	nextRecord.index = math.clamp(nextRecord.index + change, 0, CAPACITY)
	if nextRecord.status == "closed" then
		nextRecord.dry = if change < 0 and nextRecord.index <= LOW then nextRecord.dry + 1 else 0
		if nextRecord.dry >= 2 then
			nextRecord.status, nextRecord.ended, nextRecord.dry = "reopened", day, 0
		elseif day - nextRecord.started >= MAX_CLOSURE then
			-- Restore ordinary exploration rather than indefinitely lock an entry
			-- on an inconclusive forecast proxy. This is not a recovered mine report.
			nextRecord.status, nextRecord.ended, nextRecord.dry = "unconfirmed", day, 0
		end
	elseif change > 0 and nextRecord.index >= HIGH and (not nextRecord.ended or day - nextRecord.ended >= COOLDOWN) then
		nextRecord.status, nextRecord.started, nextRecord.ended, nextRecord.dry = "closed", day, nil, 0
	end
	return nextRecord
end

function H.view(record, day, siteId)
	if siteId ~= H.SITE then return nil end
	local valid = H.restore(record, day)
	if not valid or day <= valid.baseline + BASELINE then return nil end
	return { siteId = H.SITE, day = valid.day, status = valid.status, started = valid.started, ended = valid.ended }
end

return H
