--!nonstrict
-- Non-rewarding overlay for already approved and replicated exact animals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
local Scene = {}
local slots = { zoo_squid_giant = 1, zoo_sperm_whale = 1, zoo_orca = 3 }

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

function Scene.new(folder, hint, offer, submit)
	if type(offer) ~= "table" or type(submit) ~= "function" then return nil end
	local count = slots[offer.cardId]
	if not count or offer.assetKey ~= "Animals/" .. offer.cardId or not AssetIds[offer.assetKey] or offer.stage ~= 0 then return nil end
	local library = ReplicatedStorage:FindFirstChild("MareAssets")
	local animals = library and library:FindFirstChild("Animals")
	local src = animals and animals:FindFirstChild(offer.cardId)
	if not (src and src:IsA("Model") and src:FindFirstChildWhichIsA("MeshPart", true)
		and src:FindFirstChildWhichIsA("Bone", true)) then return nil end
	local scene = { status = offer, model = {}, done = false, pending = false, serial = 0, originalHint = hint.Text, stable = 0 }
	local function close(leave)
		if scene.done then return end
		scene.done = true
		scene.serial += 1
		if scene.began and hint.Parent then hint.Text = scene.originalHint end
		for _, actor in scene.model do actor.model:Destroy() end
		table.clear(scene.model)
		if leave and not scene.status.result then
			local row = scene.status
			task.spawn(function() pcall(submit, row.id, "leave", row.stage) end)
		end
	end
	scene.close = close

	local function request(action)
		if scene.done or scene.pending then return end
		scene.pending, scene.sentAt = true, os.clock()
		scene.serial += 1
		local serial, row = scene.serial, scene.status
		task.spawn(function()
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
			model:PivotTo(CFrame.new(ship.Position - Vector3.new(0, 300, 0)))
			model.Parent = folder
			scene.model[i] = { model = model, center = offset, height = measured.Y, forwardX = measured.X > measured.Z }
			if i == 1 and offer.cardId == "zoo_sperm_whale" then
				local attachment = Instance.new("Attachment")
				attachment.Position = Vector3.new(0, math.min(4, mesh.Size.Y * 0.38), 0)
				attachment.Orientation = Vector3.new(0, 0, 24)
				attachment.Parent = mesh
				local spray = Instance.new("ParticleEmitter")
				spray.Texture = "rbxasset://textures/particles/smoke_main.dds"
				spray.Rate, spray.Speed, spray.Lifetime = 0, NumberRange.new(7, 13), NumberRange.new(0.45, 0.78)
				spray.SpreadAngle = Vector2.new(19, 14)
				spray.EmissionDirection = Enum.NormalId.Top
				spray.Size = NumberSequence.new(0.65, 2.2)
				spray.Transparency = NumberSequence.new(0.18, 1)
				spray.Parent = attachment
				scene.spray = spray
			end
		end
		scene.began = os.clock()
		request("start")
	end

	function scene:step(deploy, automatic, ship, yaw, waterline, lane, steer, dt)
		if self.done then return end
		if automatic or not (folder.Parent and hint.Parent) then close(automatic == true); return end
		if not deploy then return end
		if not self.began then
			local ok = pcall(create, ship)
			if not ok then close(false); return end
			if self.done then return end
		end
		local time = os.clock()
		if (self.pending and time - self.sentAt > 4) or (self.endAt and time >= self.endAt)
			or (self.began and time - self.began > 24) then close(not self.endAt); return end
		local row = self.status
		local now = workspace:GetServerTimeNow()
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
		local reduced = GuiService.ReducedMotionEnabled
		local fwd, right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw)), Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		for i, actor in self.model do
			local turn = if row.cardId == "zoo_orca" then 0.65 else 0.2
			local horizontal = ship.Position + fwd * (58 + (i - 1) * 15) + right * (row.side * (21 + 7 * (i - 1)) + math.min(duration, 17) * turn * row.side)
			local dive = if self.endAt then math.clamp((2 - (self.endAt - time)) * 0.8, 0, 1) else 0
			local bob = if reduced then 0 else math.sin(duration * 2.2 - i * 0.65) * 0.45
			local center = Vector3.new(horizontal.X, waterline - 0.06 * actor.height + bob - dive * (2 + actor.height), horizontal.Z)
			local angle = yaw + (if actor.forwardX then 0 else math.pi / 2) + (if row.cardId == "zoo_orca" then 0.44 else 0.12)
			actor.model:PivotTo(CFrame.new(center) * CFrame.Angles(0, angle, 0) * CFrame.new(-actor.center))
		end
		if self.spray and not self.spouted and row.stage == 1 then
			self.spouted = true
			self.spray:Emit(if reduced then 5 else 13)
		end
	end

	return scene
end

return Scene
