--!strict
-- Existing local Mare arcade battle state only. Never written to settlement or a save.
local F = {}
export type Rig = { sailUntil: number, sailPendingUntil: number, helmUntil: number }
export type Feel = {
	warningToken: number, warningUntil: number, counterUntil: number, counterShot: number,
	player: Rig, opponent: Rig,
}
local WINDUP = 0.9
local COUNTER_WINDOW = 1.85
local WARNING = "적 포격 예고 · 붉은 원 밖으로"
local COUNTER = "회피 성공 · 선측을 돌려 반격"
local SAIL = "돛 손상 · 잠시 감속"
local HELM = "선체 충격 · 조타 회복 중"

function F.new(): Feel
	return { warningToken = 0, warningUntil = 0, counterUntil = 0, counterShot = 0,
		player = { sailUntil = 0, sailPendingUntil = 0, helmUntil = 0 },
		opponent = { sailUntil = 0, sailPendingUntil = 0, helmUntil = 0 } }
end

-- Same pre-existing impact rule, used by both the active tell and impact.
function F.radius(baseRadius: number?, evading: boolean): number
	local original = if evading then 11 else 20
	return if baseRadius then original * (baseRadius / 20) else original
end

function F.beginWarning(state: Feel, now: number): number
	state.warningToken += 1
	state.warningUntil = now + WINDUP
	return state.warningToken
end

-- A warning that wasn't owned by the current duel cannot create a cue.
-- A stationary miss or insufficient displacement does not take the counter route.
function F.resolveWarning(state: Feel, token: number, now: number, hit: boolean, moved: number): boolean
	if token ~= state.warningToken or state.warningUntil == 0 or now < state.warningUntil then return false end
	state.warningUntil = 0
	if hit or moved < 4 then return false end
	state.counterUntil = now + COUNTER_WINDOW
	return true
end

-- Consumed at one real flagship volley, not when the player merely taps the button.
function F.armCounterShot(state: Feel, now: number): number?
	if state.counterUntil == 0 or now >= state.counterUntil then return nil end
	state.counterUntil = 0
	state.counterShot += 1
	return state.counterShot
end

function F.confirmCounterHit(state: Feel, shot: number?): boolean
	if not shot or shot <= 0 or shot ~= state.counterShot then return false end
	-- A separate monotonic number prevents an old impact acknowledging a future round.
	state.counterShot += 1
	return true
end

function F.cancelCounter(state: Feel)
	state.counterUntil = 0
	state.counterShot += 1
end

-- No part hit-box is attested. A sufficiently heavy accepted hull impact
-- briefly makes steering sluggish; the sail slowdown needs the existing
-- visible mast-loss presentation as a second condition.
function F.hullHit(rig: Rig, now: number, before: number, after: number, sailDriven: boolean)
	if after <= 0 or before <= after then return end
	if before - after >= 0.14 then
		rig.helmUntil = now + 0.95
	end
	if sailDriven and before >= 0.50 and after < 0.50 then
		rig.sailPendingUntil = now + 1.0
	end
end

function F.confirmDismast(rig: Rig, now: number): boolean
	if rig.sailPendingUntil == 0 or now >= rig.sailPendingUntil then return false end
	rig.sailPendingUntil = 0
	rig.sailUntil = now + 4.5
	return true
end

function F.mobility(rig: Rig?, now: number): (number, number)
	if not rig then return 1, 1 end
	local sail = 1 - math.clamp((rig.sailUntil - now) / 1.25, 0, 1) * 0.22
	local helm = 1 - math.clamp((rig.helmUntil - now) / 0.45, 0, 1) * 0.18
	return sail, helm
end

function F.cue(state: Feel, now: number): string?
	if now < state.warningUntil then return WARNING end
	if now < state.counterUntil then return COUNTER end
	if now < state.player.sailUntil then return SAIL end
	if now < state.player.helmUntil then return HELM end
	return nil
end

function F.isCue(text: string): boolean
	return text == WARNING or text == COUNTER or text == SAIL or text == HELM
end

-- Presentation only: regular motion keeps a restrained smooth response;
-- Reduced Motion keeps hull/text/audio but removes reaction from this camera.
function F.camera(now: number, shake: number, kick: number, reduced: boolean): (number, number, number)
	if reduced then return 0, 0, 0 end
	local x = math.sin(now * 13) * math.min(0.33, shake * 0.14)
	local y = math.sin(now * 9 + 0.8) * math.min(0.16, shake * 0.065)
	local fov = math.min(shake, 2.5) * 0.22 - math.min(kick, 8) * 0.12
	return x, y, fov
end

-- Increase the footprint of existing world-space particles, not the number of
-- emitters, duration, damage zone, or attack geometry. No extra kinetic boost
-- for Reduced Motion (the cue still exists at the same place).
function F.effectScale(mobile: boolean, reduced: boolean): (number, number)
	if reduced then return 1.22, 1.0 end
	return if mobile then 1.34 else 1.55, if mobile then 1.12 else 1.22
end

return F
