--!nonstrict
-- #2 capture simulation, shared by a controller and server replay. No rewards or instances here.
-- The caller must resolve the exact roster entry and assets on the server before starting.
local Rules = {}
Rules.TickSeconds = 0.60
Rules.MaxTurns = 30
Rules.HaulDistance = 17

local Role = {
	runner = { "burst", "steady", "burst", "tired", "steady", "tired" },
	diver = { "dive", "steady", "surface", "tired", "dive", "surface" },
	lateral = { "port", "starboard", "steady", "port", "tired", "surface" },
	bottom = { "anchor", "anchor", "move", "steady", "anchor", "tired" },
}
local effort = { burst = 7, dive = 8, anchor = 6, port = 5, starboard = 5, steady = 3, surface = 1, tired = 1, move = 1 }
local vulnerable = { steady = true, surface = true, tired = true, move = true }
local helmFor = { port = -1, starboard = 1 }
local birdModes = { off = true, bait = true, switch = true }

local function bound(n, lo, hi)
	return math.max(lo, math.min(n, hi))
end

local function whole(n, low, high)
	return type(n) == "number" and n == math.floor(n) and n >= low and n <= high
end

function Rules.new(role, seed, legendary, birdMode)
	if type(role) ~= "string" or not Role[role] or not whole(seed, 0, 2147483647)
		or type(legendary) ~= "boolean" or not birdModes[birdMode] then
		return nil, "invalid_encounter"
	end
	return {
		role = role, seed = seed, legendary = legendary, birdMode = birdMode,
		turn = 0, maxTurns = legendary and 25 or Rules.MaxTurns,
		distance = legendary and 84 or 68, tension = legendary and 31 or 26,
		bird = birdMode == "off" and "off" or "idle",
		birdSide = seed % 2 == 0 and -1 or 1, birdUntil = 0, target = "fish",
		status = "active", caught = nil,
	}
end

function Rules.cue(state)
	local pattern = Role[state.role]
	if state.target == "bird" then return "bird_window" end
	local base = pattern[(state.turn + state.seed % #pattern) % #pattern + 1]
	if math.floor(state.seed / 7) % 2 == 1 then
		if base == "port" then return "starboard" end
		if base == "starboard" then return "port" end
	end
	return base
end

-- A command is deliberately fixed-width, enumerated and does not contain progress, time or reward data.
local function validCommand(command)
	if type(command) ~= "table" or not whole(command.helm, -1, 1) or not whole(command.line, -1, 1)
		or type(command.haul) ~= "boolean" or type(command.switch) ~= "boolean"
		or (command.switch and command.haul) then return false end
	for field in pairs(command) do
		if field ~= "helm" and field ~= "line" and field ~= "haul" and field ~= "switch" then return false end
	end
	return true
end

-- Caller keeps the state authoritative, and clock-bounds accepted commands during replay.
-- line: -1 let line out, 0 hold, 1 reel in. helm: -1 port, 0 straight, 1 starboard.
function Rules.step(state, command)
	if type(state) ~= "table" or state.status ~= "active" then return false, "not_active" end
	if not validCommand(command) then return false, "invalid_command" end
	local cue = Rules.cue(state)
	if command.switch then
		if state.target ~= "fish" or state.birdMode ~= "switch" or state.bird ~= "warning" then
			return false, "cannot_switch"
		end
		-- The fish is forfeited immediately; there is no path back to fish or two captures.
		state.target = "bird"
		state.bird = "targeted"
		state.birdUntil = state.turn + 3
	elseif state.target == "bird" then
		if command.haul and command.helm == state.birdSide and state.turn <= state.birdUntil then
			state.status, state.caught = "caught", "bird"
		elseif state.turn >= state.birdUntil then
			state.status, state.bird = "escaped", "bird_away"
		end
	else
		local toward = helmFor[cue]
		local aligned = toward == nil or command.helm == toward
		local canHaul = command.haul and state.distance <= Rules.HaulDistance and state.tension <= 74 and vulnerable[cue] and aligned
		if canHaul then
			state.status, state.caught = "caught", "fish"
		else
			local drag = effort[cue] + (state.legendary and 2 or 0)
			if command.line == -1 then
				state.tension = state.tension - 16 + math.floor(drag / 2)
				state.distance = state.distance + (vulnerable[cue] and 5 or 2)
			elseif command.line == 0 then
				state.tension = state.tension - (vulnerable[cue] and 8 or 1) + (aligned and 0 or 7)
				state.distance = state.distance + (aligned and 0 or 4)
			elseif aligned and vulnerable[cue] then
				state.distance = state.distance - (cue == "tired" and 15 or 12)
				state.tension = state.tension + 4 + drag
			elseif aligned and toward then
				state.distance = state.distance - 7
				state.tension = state.tension + 9 + drag
			else
				state.distance = state.distance + (aligned and 4 or 8)
				state.tension = state.tension + 12 + 2 * drag
			end
			if command.haul then
				state.distance = state.distance + 5
				state.tension = state.tension + 6
			end
			if state.bird == "warning" then
				if command.helm == -state.birdSide then state.bird = "avoided"
				elseif state.turn >= state.birdUntil then
					state.bird = "bait_taken"
					state.distance = state.distance + 12
				end
			elseif state.bird == "idle" and state.distance <= 45 and state.turn >= 2 then
				state.bird, state.birdUntil = "warning", state.turn + 2
			end
			if state.tension >= 100 then state.status = "line_broke"
			elseif state.distance >= 100 then state.status = "escaped" end
		end
	end
	state.turn = state.turn + 1
	state.distance = bound(state.distance, 0, 100)
	state.tension = bound(state.tension, 0, 100)
	if state.turn == state.maxTurns and state.status == "active" then state.status = "escaped" end
	return true
end

function Rules.replay(role, seed, legendary, birdMode, commands)
	local state, problem = Rules.new(role, seed, legendary, birdMode)
	if not state then return nil, problem end
	if type(commands) ~= "table" or #commands > state.maxTurns then return nil, "invalid_log" end
	for key in pairs(commands) do
		if not whole(key, 1, #commands) then return nil, "invalid_log" end
	end
	for i = 1, #commands do
		local ok, reason = Rules.step(state, commands[i])
		if not ok then return nil, reason end
	end
	return state
end

return Rules