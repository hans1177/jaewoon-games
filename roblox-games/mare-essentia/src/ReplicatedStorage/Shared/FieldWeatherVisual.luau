--!nonstrict
-- Local presentation only: existing weather state, one emitter and an optional distant soft beam.
local Visual = {}

function Visual.mode(weather, initialForecastStorm, sheltered)
	if sheltered then return "shelter" end
	if weather == "눈" then return "snow" end
	if weather == "옅은 안개" then return "fog" end
	if weather == "소나기" or (weather == "비" and initialForecastStorm) then return "storm" end
	if weather == "비" then return "rain" end
	return "clear"
end

local rates = {
	snow = { 17, 29, 8, 14 },
	rain = { 33, 62, 16, 30 },
	storm = { 46, 82, 22, 40 },
}
function Visual.rate(mode, mobile, reduced)
	local limits = rates[mode]
	if not limits then return 0 end
	local i = if mobile then 1 else 2
	return limits[i + (if reduced then 2 else 0)]
end

function Visual.configurePrecip(emitter, mode, e)
	local snowy, storm = mode == "snow", mode == "storm"
	emitter.Orientation = if snowy then e.Enum.ParticleOrientation.FacingCamera else e.Enum.ParticleOrientation.VelocityParallel
	emitter.Texture = if snowy then "rbxasset://textures/particles/smoke_main.dds" else "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Speed = if snowy then e.NumberRange.new(5, 8) else e.NumberRange.new(if storm then 63 else 47, if storm then 76 else 62)
	emitter.Lifetime = if snowy then e.NumberRange.new(2.1, 3.0) else e.NumberRange.new(0.45, 0.62)
	emitter.Acceleration = if snowy then e.Vector3.new(3.8, -1.6, 1.4) else e.Vector3.new(if storm then 15 else 4, -12, if storm then 5 else 1.4)
	emitter.SpreadAngle = if snowy then e.Vector2.new(22, 27) else e.Vector2.new(if storm then 10 else 5, if storm then 10 else 5)
	emitter.Size = e.NumberSequence.new(if snowy then 0.30 elseif storm then 0.18 else 0.13)
	emitter.Squash = e.NumberSequence.new(if snowy then 0 else -0.72)
	emitter.Transparency = if snowy then e.NumberSequence.new(0.31, 0.94) else e.NumberSequence.new(if storm then 0.38 else 0.51, 0.94)
	emitter.Color = e.ColorSequence.new(if snowy then e.Color3.fromRGB(231, 242, 252) else e.Color3.fromRGB(175, 213, 241))
	emitter.LightEmission = if snowy then 0.10 else 0.06
	emitter.LockedToPart = false
end

-- The anchor is captured at pulse start and remains fixed in world space.
-- It is parented to the same disposable field folder; no light, audio, or collision.
function Visual.mountLightning(scene, mobile, e)
	local anchor = e.Instance.new("Part")
	anchor.Name = "FieldDistantLightning"
	anchor.Size = e.Vector3.new(0.15, 0.15, 0.15)
	anchor.Anchored, anchor.Transparency, anchor.CastShadow = true, 1, false
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
	anchor.Parent = scene
	local points, beams = {}, {}
	for i, p in {{-9, 103}, {12, 83}, {-6, 67}, {13, 44}, {23, 59}} do
		if i == 5 and mobile then break end
		local point = e.Instance.new("Attachment")
		point.Position = e.Vector3.new(p[1], p[2], 0)
		point.Parent = anchor
		points[i] = point
	end
	for i, ends in {{1, 2}, {2, 3}, {3, 4}, {3, 5}} do
		if not points[ends[2]] then break end
		local beam = e.Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = points[ends[1]], points[ends[2]]
		beam.Name, beam.Enabled, beam.FaceCamera = "FieldLightningBranch", false, true
		beam.Width0, beam.Width1 = if i == 4 then 0.44 else 0.75, if i == 4 then 0.25 else 0.52
		beam.LightEmission = 0.16
		beam.Color = e.ColorSequence.new(e.Color3.fromRGB(138, 165, 205), e.Color3.fromRGB(186, 202, 232))
		beam.Parent = anchor
		beams[i] = beam
	end
	local currentSerial, visible = nil, false
	return function(pulse, serial, camera, root, fogEnd)
		if not (anchor.Parent and camera and root and pulse > 0) then
			if visible then for _, beam in beams do beam.Enabled = false end end
			visible = false
			return
		end
		if serial ~= currentSerial then
			currentSerial = serial
			local heading = camera.CFrame.LookVector
			local forward = e.Vector3.new(heading.X, 0, heading.Z)
			forward = if forward.Magnitude > 0.01 then forward.Unit else e.Vector3.new(0, 0, -1)
			local side = e.Vector3.new(-forward.Z, 0, forward.X)
			local distance = math.clamp(fogEnd * 0.39, 92, 155)
			local centre = root.Position + forward * distance + side * (if serial % 2 == 0 then -27 else 27)
			anchor.CFrame = e.CFrame.lookAt(centre, centre + forward)
		end
		visible = true
		for _, beam in beams do
			beam.Transparency = e.NumberSequence.new(1 - 0.49 * math.clamp(pulse, 0, 1))
			beam.Enabled = true
		end
	end
end

return Visual
