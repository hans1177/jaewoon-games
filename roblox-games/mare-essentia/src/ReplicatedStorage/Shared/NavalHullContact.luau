--!strict
-- Contact proxy for the two visible game ships. No Roblox physics, damage, or rewards.
local H = {}

export type Sample = {gap: number, nx: number, nz: number, x: number, z: number, alongside: boolean}
export type State = {held: number, latched: boolean, lastBeat: number}
local TOUCH = 0.16
local HOLD = 1.2
local function finite(n: number): boolean
	return n == n and math.abs(n) < math.huge
end

-- The original model is centred and scaled horizontally by the renderer. Cull rigging
-- and overhanging sails from its full extent before making a narrow waterline proxy.
function H.beam(length: number, modelWidth: number): number
	local w = if finite(modelWidth) and modelWidth > 0 then modelWidth * 0.80 else length * 0.23
	return math.clamp(w, length * 0.17, length * 0.30)
end

function H.sample(ax: number, az: number, ah: number, al: number, aw: number,
	bx: number, bz: number, bh: number, bl: number, bw: number): Sample?
	local dx, dz = bx - ax, bz - az
	local centreSq = dx * dx + dz * dz
	if not finite(centreSq) or not finite(ah) or not finite(bh)
		or not finite(al) or not finite(aw) or not finite(bl) or not finite(bw)
		or al <= 0 or aw <= 0 or bl <= 0 or bw <= 0
		or centreSq > ((al + bl) * 0.5 + 3) ^ 2 then return nil end
	local afx, afz, bfx, bfz = math.cos(ah), math.sin(ah), math.cos(bh), math.sin(bh)
	local ar, br = aw * 0.5, bw * 0.5
	local a, b = math.max(0, al * 0.44 - ar), math.max(0, bl * 0.44 - br)
	local ta, tb, dot = afx * dx + afz * dz, bfx * dx + bfz * dz, afx * bfx + afz * bfz
	local sBest, tBest, bestSq = 0, 0, math.huge
	local function candidate(s: number, t: number)
		local xx, zz = dx + bfx * t - afx * s, dz + bfz * t - afz * s
		local cost = xx * xx + zz * zz
		if cost < bestSq - 1e-6 or (math.abs(cost - bestSq) <= 1e-6 and math.abs(s) + math.abs(t) < math.abs(sBest) + math.abs(tBest)) then
			sBest, tBest, bestSq = s, t, cost
		end
	end
	-- Mid-overlap along a parallel hull, then the exact endpoints and interior solution.
	local mid = math.clamp(ta * 0.5, -a, a)
	candidate(mid, math.clamp(mid * dot - tb, -b, b))
	candidate(-a, math.clamp(-a * dot - tb, -b, b))
	candidate(a, math.clamp(a * dot - tb, -b, b))
	candidate(math.clamp(ta - b * dot, -a, a), -b)
	candidate(math.clamp(ta + b * dot, -a, a), b)
	local denom = 1 - dot * dot
	if denom > 1e-5 then
		local s, t = (ta - dot * tb) / denom, (dot * ta - tb) / denom
		if math.abs(s) <= a and math.abs(t) <= b then candidate(s, t) end
	end
	local x1, z1, x2, z2 = ax + afx * sBest, az + afz * sBest, bx + bfx * tBest, bz + bfz * tBest
	local distance = math.sqrt(bestSq)
	local nx, nz = -afz, afx
	if distance > 1e-4 then
		nx, nz = (x2 - x1) / distance, (z2 - z1) / distance
	elseif dx * nx + dz * nz < 0 then
		nx, nz = -nx, -nz
	end
	local alongside = math.abs(dot) >= 0.866
		and math.abs(afx * nx + afz * nz) <= 0.46 and math.abs(bfx * nx + bfz * nz) <= 0.46
		and math.max(math.abs(ta), math.abs(tb)) <= (al + bl) * 0.32
	return {gap=distance - ar - br, nx=nx, nz=nz,
		x=(x1 + nx * ar + x2 - nx * br) * 0.5, z=(z1 + nz * ar + z2 - nz * br) * 0.5,
		alongside=alongside}
end

function H.step(state: State, sample: Sample?, centreDistance: number, dt: number, now: number): (boolean, boolean)
	if not sample or sample.gap > TOUCH then
		state.held = 0
		if not sample or sample.gap > 1.8 then state.latched = false end
		return false, false
	end
	local beat = not state.latched and now - state.lastBeat >= 0.75
	state.latched = true
	if beat then state.lastBeat = now end
	-- Same 30-stud/1.2s admission limit, now only on sustained, credible side contact.
	if sample.alongside and centreDistance < 30 then state.held += math.clamp(dt, 0, 0.10)
	else state.held = 0 end
	return beat, state.held >= HOLD - 1e-6
end

function H.separation(sample: Sample, dt: number): number
	-- Release pre-existing overlap gradually. Never cross water or attract ships.
	return math.max(0, math.min(-sample.gap - 0.24, 12 * math.clamp(dt, 0, 0.10)))
end

return H
