--!nonstrict
-- Condition-driven world news. Definitions read the canonical simulation; this module changes no
-- prices, politics, personal progress, rewards, or factual-history records.
local H = {}

-- At this boundary the data is checked against the authorized world and catalog.
-- Keep private case tables/optional services out of the large Economy public type.
export type Sources = {
	worldExpoView: ((any, string) -> any)?,
	infrastructureBottlenecks: ((any) -> any)?,
}
export type Definition = {
	id: string, title: string, origin: string?, route: string?, summary: string, reason: string,
	minDays: number?, durationDays: number, cooldownDays: number?, choices: {any}?,
	supplyGoods: {[string]: boolean}?,
	detect: (any, string, any, any) -> (any, any?),
	resolve: (any, string, any, any, any) -> any,
}
export type NewsRow = {
	id: string, portId: string, here: boolean, active: boolean?, day: number, left: number?,
	title: string, subject: string?, reason: string, summary: string, hint: string?, route: string?,
	expired: boolean?,
}

local SCAN_DAYS = 3
local MAX_CASES_PER_EVENT = 8
local MAX_ACTIVE_PER_EVENT = 3
local MAX_ACTIVE_PER_REGION = 5
local MAX_RECENT = 40
local MAX_DISPLAY = 8

local function finite(value, fallback)
	if type(value) == "number" and value == value and value > -1e12 and value < 1e12 then return value end
	return fallback
end

local function ratio(numerator, denominator, fallback)
	local n, d = finite(numerator), finite(denominator)
	if n and d and d > 0 then return finite(n / d, fallback) end
	return fallback
end

local function dayIn(value, last)
	return finite(value, -1) >= 0 and value <= last and value % 1 == 0
end

local function safeText(value: unknown, limit: number): boolean
	if type(value) ~= "string" then return false end
	local str: string = value
	return #str > 0 and #str <= limit and utf8.len(str) ~= nil and string.match(str, "[%z%c]") == nil
end

local function key(value: unknown): boolean
	if type(value) ~= "string" then return false end
	return safeText(value, 96) and string.match(value, "^[%w_./:+%-]+$") ~= nil
end

local function baseline(value)
	if finite(value) ~= nil or key(value) then return value end
	return nil
end

local function empty()
	return { cases = {}, recent = {}, lastDay = 0 }
end

local function arcFor(eventId, portId, record)
	return {
		eventId = eventId, portId = portId, fingerprint = record.fingerprint,
		started = record.started, expires = record.expires, baseline = record.baseline,
	}
end

local function context(w: any, source: Sources?)
	return {
		finite = finite, ratio = ratio, day = w.day,
		-- Optional backed helpers; missing domains never receive synthetic signals.
		worldExpoView = source and source.worldExpoView,
		infrastructureBottlenecks = source and source.infrastructureBottlenecks,
	}
end

local function caseId(eventId, portId, started)
	return eventId .. ":" .. portId .. ":" .. started
end

local function close(state, def, portId, record, day, outcome)
	record.closed = day
	table.insert(state.recent, { eventId = def.id, portId = portId, started = record.started,
		day = day, code = outcome.code, headline = outcome.headline, summary = outcome.summary })
	if #state.recent > MAX_RECENT then table.remove(state.recent, 1) end
end

local function validOutcome(outcome)
	return type(outcome) == "table" and key(outcome.code) and outcome.code ~= "expired"
		and safeText(outcome.headline, 180) and safeText(outcome.summary, 600)
end

local function playerHint(def)
	if def.route ~= "trade" and def.route ~= "scholar" then return nil end
	for _, choice in ipairs(def.choices or {}) do
		if choice.mode == "existing" and (choice.target == def.route
			or (type(choice.target) == "string" and choice.target:sub(1, #def.route + 1) == def.route .. ":")) then
			return choice.detail
		end
	end
	return nil
end

local function tryResolve(w: any, state: any, def: Definition, portId: string, record: any, ctx: any): string?
	if w.day > record.expires then return nil end
	local town = w.towns[portId]
	if not town then return nil end
	local outcome = def.resolve(w, portId, town, ctx, arcFor(def.id, portId, record))
	if not validOutcome(outcome) then return nil end
	close(state, def, portId, record, w.day, outcome)
	return outcome.headline
end

function H.step(w: any, defs: {Definition}, source: Sources?)
	local state = w.alternateHistory or empty()
	w.alternateHistory = state
	-- A retry on the same authoritative day may not create a separate case.
	if state.lastDay >= w.day then return end
	state.lastDay = w.day
	local ctx = context(w, source)
	local activeRegion = {}
	local checked = w.day % SCAN_DAYS == 0
	for _, def in ipairs(defs) do
		local bucket = state.cases[def.id]
		if bucket then
			local ports = {}
			for portId, record in pairs(bucket) do
				if record.started and not record.closed then table.insert(ports, portId) end
			end
			table.sort(ports)
			for _, portId in ipairs(ports) do
				local record = bucket[portId]
				if record and record.started and not record.closed then
					if not tryResolve(w, state, def, portId, record, ctx) then
						if w.day > record.expires then
							close(state, def, portId, record, w.day, {
								code = "expired", headline = "기한이 지났어요",
								summary = "기한 안에 상황이 바뀌었다는 기록이 없어요.",
							})
						else
							local region = w.towns[portId].region or ""
							activeRegion[region] = (activeRegion[region] or 0) + 1
						end
					end
				end
			end
		end
	end
	if not checked then return end
	for _, def in ipairs(defs) do
		local bucket = state.cases[def.id]
		if not bucket then bucket = {}; state.cases[def.id] = bucket end
		local count, active = 0, 0
		for _, record in pairs(bucket) do
			count += 1
			if record.started and not record.closed then active += 1 end
		end
		if active < MAX_ACTIVE_PER_EVENT or count > active then
			for _, portId in ipairs(w.order) do
				local record = bucket[portId]
				if (not record and count < MAX_CASES_PER_EVENT and active < MAX_ACTIVE_PER_EVENT)
					or (record and (not record.started or record.closed)) then
					local town = w.towns[portId]
					local fingerprint, sample = def.detect(w, portId, town, ctx)
					if not key(fingerprint) then fingerprint = nil end
					if record and record.closed then
						-- A continuous condition cannot re-open after it expires. A changed
						-- cause or one observed interruption must precede the next case.
						if not fingerprint then record.cleared = true end
						if w.day - record.closed >= (def.cooldownDays or 21)
							and (record.cleared or fingerprint ~= record.fingerprint) then
							bucket[portId], record = nil, nil
							count -= 1
						end
					elseif record and not fingerprint then
						bucket[portId], record = nil, nil
						count -= 1
					end
					if fingerprint and not (record and record.closed) then
						if not record or fingerprint ~= record.fingerprint then
							if not record then count += 1 end
							record = { first = w.day, fingerprint = fingerprint }
							bucket[portId] = record
						end
						local region = town.region or ""
						if w.day - record.first >= (def.minDays or SCAN_DAYS)
							and active < MAX_ACTIVE_PER_EVENT and (activeRegion[region] or 0) < MAX_ACTIVE_PER_REGION then
							record.started, record.expires = w.day, w.day + def.durationDays
							record.baseline = baseline(sample)
							active += 1
							activeRegion[region] = (activeRegion[region] or 0) + 1
						end
					end
				end
			end
		end
	end
end

-- Called only after the existing trade service actually adds stock. The same path runs
-- for journal replay after a save conflict. The result closes an open case at most once.
function H.afterSupply(w: any, defs: {Definition}, portId: string, goodId: string, source: Sources?): {string}?
	local state = w.alternateHistory
	if not state or not w.towns[portId] then return end
	local ctx = context(w, source)
	local changes: {string}? = nil
	for _, def in ipairs(defs) do
		local bucket = state.cases[def.id]
		local record = bucket and bucket[portId]
		if record and record.started and not record.closed and def.supplyGoods and def.supplyGoods[goodId]
			and (not def.supplyGoods[record.fingerprint] or record.fingerprint == goodId) then
			local headline = tryResolve(w, state, def, portId, record, ctx)
			if headline then
				changes = changes or {}
				table.insert(changes, headline)
			end
		end
	end
	return changes
end

function H.restore(w: any, raw: any, defs: {Definition}): any
	local clean = empty()
	if type(raw) ~= "table" then return clean end
	if dayIn(raw.lastDay, w.day) then clean.lastDay = raw.lastDay end
	local known = {}
	for _, def in ipairs(defs) do
		known[def.id] = def
		local bucket = type(raw.cases) == "table" and raw.cases[def.id]
		if type(bucket) == "table" then
			local out, count, active = {}, 0, 0
			for _, portId in ipairs(w.order) do
				local record = bucket[portId]
				if type(record) == "table" and key(record.fingerprint) and dayIn(record.first, clean.lastDay)
					and count < MAX_CASES_PER_EVENT then
					local copy = { fingerprint = record.fingerprint, first = record.first }
					if dayIn(record.started, clean.lastDay) and record.started >= record.first
						and dayIn(record.expires, w.day + math.max(0, def.durationDays))
						and record.expires >= record.started then
						copy.started, copy.expires, copy.baseline = record.started, record.expires, baseline(record.baseline)
						if dayIn(record.closed, w.day) and record.closed >= record.started then
							copy.closed, copy.cleared = record.closed, record.cleared == true
						end
					end
					if not copy.started or copy.closed or active < MAX_ACTIVE_PER_EVENT then
						out[portId] = copy
						count += 1
						if copy.started and not copy.closed then active += 1 end
					end
				end
			end
			if count > 0 then clean.cases[def.id] = out end
		end
	end
	if type(raw.recent) == "table" then
		local seen = {}
		for i, row in ipairs(raw.recent) do
			if i > MAX_RECENT then break end
			if type(row) == "table" and known[row.eventId] and w.towns[row.portId]
				and dayIn(row.started, clean.lastDay) and dayIn(row.day, w.day) and row.day >= row.started
				and key(row.code) and safeText(row.headline, 180) and safeText(row.summary, 600) then
				local id = caseId(row.eventId, row.portId, row.started)
				if not seen[id] then
					seen[id] = true
					table.insert(clean.recent, { eventId = row.eventId, portId = row.portId,
						started = row.started, day = row.day, code = row.code,
						headline = row.headline, summary = row.summary })
				end
			end
		end
	end
	return clean
end

function H.snapshot(w: any, defs: {Definition}): any
	-- Copy validated values: a pending save cannot acquire later edits to the live case table.
	if not w.alternateHistory then return nil end
	return H.restore(w, w.alternateHistory, defs)
end

function H.view(w: any, defs: {Definition}, currentPort: string): {NewsRow}
	local rows: {NewsRow} = {}
	local state = w.alternateHistory
	if not state then return rows end
	local titles = {}
	for _, def in ipairs(defs) do
		titles[def.id] = def.title
		local bucket = state.cases[def.id]
		for portId, record in pairs(bucket or {}) do
			if record.started and not record.closed then
				table.insert(rows, { id = caseId(def.id, portId, record.started), portId = portId,
					here = portId == currentPort, active = true, day = record.started,
					left = math.max(0, record.expires - w.day), title = def.title, subject = def.origin,
					reason = def.reason, summary = def.summary, hint = playerHint(def), route = def.route })
			end
		end
	end
	for _, rec in ipairs(state.recent) do
		table.insert(rows, { id = caseId(rec.eventId, rec.portId, rec.started), portId = rec.portId,
			here = rec.portId == currentPort, day = rec.day, title = titles[rec.eventId],
			summary = rec.summary, reason = rec.headline, expired = rec.code == "expired" })
	end
	table.sort(rows, function(a, b)
		if a.here ~= b.here then return a.here end
		if a.active ~= b.active then return a.active == true end
		if a.day ~= b.day then return a.day > b.day end
		return a.id < b.id
	end)
	for i = #rows, MAX_DISPLAY + 1, -1 do rows[i] = nil end
	return rows
end

return H
