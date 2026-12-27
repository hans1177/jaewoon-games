--!nonstrict
-- Non-rewarding overlay for already approved and replicated exact animals.
-- Roblox dependencies come only from the existing voyage renderer. This
-- keeps the motion, timing and scene state analyzable in the plain Luau CLI.
local Scene = {}
local slots = { zoo_squid_giant = 1, zoo_sperm_whale = 1, zoo_orca = 3 }
-- Distances are in the existing voyage's units. Animals cross the fixed
-- encounter on independent paths, not welded to a turning or drifting ship.
local motion = {
	zoo_squid_giant = { ahead = 112, side = -26, along = 0.54, cross = -2.0, gap = 0 },
	zoo_sperm_whale = { ahead = 137, side = 34, along = 0.69, cross = 1.9, gap = 0 },
	zoo_orca = { ahead = 114, side = 30, along = 0.59, cross = -8.0, gap = 13 },
}

local function encounterPosition(frame, pattern, index, elapsed)
	local stagger = index - 1
	local along = pattern.ahead + stagger * pattern.gap + elapsed * frame.nominal * pattern.along
	local across = pattern.side + stagger * pattern.gap * 0.55 + elapsed * pattern.cross
	return frame.origin + frame.forward * along + frame.right * across
end

-- Roblox built-in sea-foam texture already used by VoyageScene; no uploaded or paid texture.
-- Each observation emits one small burst only, so touch devices use the same bounded budget.
local surfaceBursts = {
	zoo_squid_giant = { count = 10, reduced = 4, speed = { 3, 6 }, lifetime = { 0.55, 0.85 },
		spread = { 72, 72 }, size = { 0.65, 2.15 }, transparency = { 0.35, 1 }, gravity = -2 },
	zoo_orca = { count = 4, reduced = 1, speed = { 7, 12 }, lifetime = { 0.32, 0.60 },
		spread = { 35, 48 }, size = { 0.32, 1.15 }, transparency = { 0.20, 1 }, gravity = -18 },
}

local function emitSurfaceBurst(scene, folder, native, frame, pattern, duration, reduced, cardId)
	local style = surfaceBursts[cardId]
	if not style then return end
	-- Use the existing actor trajectory at the actual waterline, not an arbitrary mesh origin.
	for index in scene.model do
		local position = encounterPosition(frame, pattern, index, duration)
		local anchor = native.instance("Part")
		-- Record before setting any properties so even a partial visual setup is cleaned up.
		table.insert(scene.surfaceFx, anchor)
		anchor.Name = "RareSeaSurface_" .. cardId
		anchor.Size = native.v3(0.12, 0.12, 0.12)
		anchor.CFrame = native.cframe(native.v3(position.X, frame.waterline + 0.15, position.Z))
		anchor.Anchored, anchor.Transparency, anchor.CastShadow = true, 1, false
		anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
		anchor.Parent = folder
		local emitter = native.instance("ParticleEmitter")
		emitter.Name = "SurfaceFoam"
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Enabled, emitter.Rate = false, 0
		emitter.Speed = native.range(style.speed[1], style.speed[2])
		emitter.Lifetime = native.range(style.lifetime[1], style.lifetime[2])
		emitter.SpreadAngle = native.v2(style.spread[1], style.spread[2])
		emitter.EmissionDirection = native.emissionTop
		emitter.Acceleration = native.v3(0, style.gravity, 0)
		emitter.Size = native.sequence(style.size[1], style.size[2])
		emitter.Transparency = native.sequence(style.transparency[1], style.transparency[2])
		emitter.LightEmission, emitter.LightInfluence = 0.10, 0.55
		emitter.LockedToPart = false
		emitter.Parent = anchor
		emitter:Emit(if reduced then style.reduced else style.count)
	end
end

local routes = {
	zoo_squid_giant = {
		{ lo = -0.68, hi = -0.28, action = "idle" }, { lo = -0.68, hi = -0.28, action = "observe", steady = true },
	},
	zoo_sperm_whale = {
		{ lo = -1.00, hi = -0.58, action = "parallel" }, { lo = -1.00, hi = -0.52, action = "observe", steady = true },
	},
	zoo_orca = {
		{ lo = -0.22, hi = 0.22, action = "yield", steady = true }, { lo = 0.34, hi = 1.00, action = "outside" },
	},
}

function Scene.new(folder, hint, offer, submit, native)
	if type(offer) ~= "table" or type(submit) ~= "function" or type(native) ~= "table" then return nil end
	local count = slots[offer.cardId]
	if not count or offer.assetKey ~= "Animals/" .. offer.cardId or not native.assetIds[offer.assetKey] or offer.stage ~= 0 then return nil end
	local library = native.library
	local animals = library and library:FindFirstChild("Animals")
	local src = animals and animals:FindFirstChild(offer.cardId)
	if not (src and src:IsA("Model") and src:FindFirstChildWhichIsA("MeshPart", true)
		and src:FindFirstChildWhichIsA("Bone", true)) then return nil end
	local scene = { status = offer, model = {}, surfaceFx = {}, done = false, pending = false, serial = 0, originalHint = hint.Text, stable = 0 }
	local function close(leave)
		if scene.done then return end
		scene.done = true
		scene.serial += 1
		if scene.began and hint.Parent then hint.Text = scene.originalHint end
		for _, actor in scene.model do actor.model:Destroy() end
		table.clear(scene.model)
		for _, anchor in scene.surfaceFx do anchor:Destroy() end
		table.clear(scene.surfaceFx)
		if leave and not scene.status.result then
			local row = scene.status
			native.spawn(function() pcall(submit, row.id, "leave", row.stage) end)
		end
	end
	scene.close = close

	local function request(action)
		if scene.done or scene.pending then return end
		scene.pending, scene.sentAt = true, os.clock()
		scene.serial += 1
		local serial, row = scene.serial, scene.status
		native.spawn(function()
			local ok, response = pcall(submit, row.id, action, row.stage)
			if scene.done or scene.serial ~= serial then return end
			scene.pending = false
			local nextRow = ok and type(response) == "table" and response.observation
			if type(nextRow) ~= "table" or nextRow.id ~= row.id or nextRow.cardId ~= row.cardId
				or nextRow.assetKey ~= row.assetKey then close(false); return end
			if action == "start" and response.ok ~= true then close(false); return end
			if nextRow.stage ~= row.stage then scene.stable = 0 end
			scene.status = nextRow
			if nextRow.result then scene.endAt = os.clock() + 2 end
		end)
	end

	local function create(ship)
		for i = 1, count do
			local model = src:Clone()
			local _, size = model:GetBoundingBox()
			local width = math.max(size.X, size.Y, size.Z)
			if width <= 0.01 or width ~= width or width == math.huge then model:Destroy(); close(false); return end
			model:ScaleTo(model:GetScale() * math.clamp(offer.size / width, 0.05, 30))
			local boundsFrame, measured = model:GetBoundingBox()
			local offset = model:GetPivot():PointToObjectSpace(boundsFrame.Position)
			local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false end
				if p:IsA("BaseScript") then p:Destroy() end
			end
			model.Name = "RareSea_" .. offer.cardId
			model:PivotTo(native.cframe(ship.Position - native.v3(0, 300, 0)))
			model.Parent = folder
			scene.model[i] = { model = model, center = offset, height = measured.Y, forwardX = measured.X > measured.Z }
			if i == 1 and offer.cardId == "zoo_sperm_whale" then
				local attachment = native.instance("Attachment")
				attachment.Position = native.v3(0, math.min(4, mesh.Size.Y * 0.38), 0)
				attachment.Orientation = native.v3(0, 0, 24)
				attachment.Parent = mesh
				local spray = native.instance("ParticleEmitter")
				spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
				spray.Rate, spray.Speed, spray.Lifetime = 0, native.range(7, 13), native.range(0.45, 0.78)
				spray.SpreadAngle = native.v2(19, 14)
				spray.EmissionDirection = native.emissionTop
				spray.Size = native.sequence(0.65, 2.2)
				spray.Transparency = native.sequence(0.18, 1)
				spray.Parent = attachment
				scene.spray = spray
			end
		end
		scene.began = os.clock()
		request("start")
	end

	function scene:step(deploy, automatic, ship, yaw, waterline, lane, steer, dt, travelRate)
		if self.done then return end
		if automatic or not (folder.Parent and hint.Parent) then close(automatic == true); return end
		if not deploy then return end
		if not self.began then
			self.encounter = {
				origin = ship.Position,
				forward = native.v3(math.cos(yaw), 0, -math.sin(yaw)),
				right = native.v3(math.sin(yaw), 0, math.cos(yaw)),
				yaw = yaw, waterline = waterline, nominal = math.clamp(travelRate, 24, 128),
			}
			local ok = pcall(create, ship)
			if not ok then close(false); return end
			if self.done then return end
		end
		local time = os.clock()
		if (self.pending and time - self.sentAt > 4) or (self.endAt and time >= self.endAt)
			or (self.began and time - self.began > 24) then close(not self.endAt); return end
		local row = self.status
		local now = native.now()
		local laneRule = routes[row.cardId] and routes[row.cardId][row.stage]
		if not row.result and not self.pending then
			if row.untilAt and now >= row.untilAt then
				request("poll")
			elseif row.readyAt and now >= row.readyAt and laneRule then
				if lane >= laneRule.lo and lane <= laneRule.hi and (not laneRule.steady or math.abs(steer) < 0.26) then
					self.stable += math.min(dt, 0.075)
					if self.stable >= (if laneRule.steady then 0.72 else 0.38) then request(laneRule.action) end
				else
					self.stable = 0
				end
			end
		end
		-- Reuse the voyage's exact existing instruction text; never cover or replace
		-- its steering, drag track, automatic mode, result or skip controls.
		local cue = row.cue or "물결에서 움직임이 보여요."
		if not row.result and row.untilAt and row.stage > 0 then
			cue = cue .. string.format(" · %d초", math.max(0, math.ceil(row.untilAt - now)))
		end
		if hint.Text ~= cue then hint.Text = cue end
		local duration = time - self.began
		local reduced = native.reduced()
		local frame, pattern = self.encounter, motion[row.cardId]
		local course = frame.yaw - math.atan2(pattern.cross, frame.nominal * pattern.along)
		for i, actor in self.model do
			local horizontal = encounterPosition(frame, pattern, i, duration)
			local dive = if self.endAt then math.clamp((2 - (self.endAt - time)) * 0.8, 0, 1) else 0
			local bob = if reduced then 0 else math.sin(duration * 2.2 - i * 0.65) * 0.45
			local center = native.v3(horizontal.X, frame.waterline - 0.06 * actor.height + bob - dive * (2 + actor.height), horizontal.Z)
			local angle = course + (if actor.forwardX then 0 else math.pi / 2)
			actor.model:PivotTo(native.cframe(center) * native.angles(0, angle, 0) * native.cframe(-actor.center))
		end
		if not self.surfaceShown and row.stage == 1 and surfaceBursts[row.cardId] then
			self.surfaceShown = true
			-- The cosmetic burst cannot interrupt server-confirmed observation or its instructions.
			pcall(emitSurfaceBurst, self, folder, native, frame, pattern, duration, reduced, row.cardId)
		end
		if self.spray and not self.spouted and row.stage == 1 then
			self.spouted = true
			self.spray:Emit(if reduced then 5 else 13)
		end
	end

	return scene
end

return Scene
