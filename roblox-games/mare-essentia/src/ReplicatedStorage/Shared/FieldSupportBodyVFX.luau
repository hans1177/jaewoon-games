--!nonstrict
-- Client-only, short companion support signatures attached visually to the captain.
-- This module never spends a resource, opens a UI, applies a buff, or deals damage.
local F = {}

-- The field client supplies its Roblox APIs, keeping this renderer independent of implicit globals.
function F.new(RunService, Vector3, CFrame, Color3, Enum, Instance)
	local live = setmetatable({}, { __mode = "k" })
	local function V(x, y, z) return Vector3.new(x, y, z) end
	local function line(x1, y1, z1, x2, y2, z2, width, accent, delay)
		local a, b = V(x1, y1, z1), V(x2, y2, z2)
		local direction = b - a
		local up = if math.abs(direction.Unit.Y) > 0.92 then Vector3.zAxis else Vector3.yAxis
		local cf = CFrame.lookAt((a + b) * 0.5, b, up) * CFrame.Angles(math.pi * 0.5, 0, 0)
		return { pose = cf, size = V(width, direction.Magnitude, width), accent = accent, delay = delay or 0 }
	end
	local function spark(x, y, z, width, coin, delay)
		return { pose = CFrame.new(x, y, z), size = if coin then V(0.075, width, width) else V(width, width, width),
			shape = if coin then Enum.PartType.Cylinder else Enum.PartType.Ball, accent = true, delay = delay or 0, coin = coin }
	end

	local heals = {
		line(-2.08, 0.82, -0.72, -1.48, 0.82, -0.72, 0.11, true), line(-1.78, 0.54, -0.72, -1.78, 1.10, -0.72, 0.11, true),
		line(1.49, 0.30, -0.67, 2.02, 0.30, -0.67, 0.09, false, 0.13), line(1.76, 0.04, -0.67, 1.76, 0.56, -0.67, 0.09, false, 0.13),
		spark(-1.70, -1.04, -0.60, 0.19, false, 0.20), spark(1.58, -0.54, -0.84, 0.16, false, 0.28),
	}
	local shield = {
		line(-1.29, 1.42, -1.36, -1.29, 0.18, -1.36, 0.105, true),
		line(1.29, 1.42, -1.36, 1.29, 0.18, -1.36, 0.105, true),
		line(-1.29, 0.18, -1.36, 0, -0.72, -1.36, 0.105),
		line(1.29, 0.18, -1.36, 0, -0.72, -1.36, 0.105),
		line(-1.29, 1.42, -1.36, 0, 1.71, -1.36, 0.075, true, 0.12),
		line(1.29, 1.42, -1.36, 0, 1.71, -1.36, 0.075, true, 0.12),
	}
	local compass = {
		line(-2.23, -0.63, -0.52, -1.46, -0.24, -0.52, 0.14),
		line(-1.46, -0.24, -0.52, -2.17, 0.09, -0.52, 0.14, true),
		line(2.23, -0.63, -0.52, 1.46, -0.24, -0.52, 0.14),
		line(1.46, -0.24, -0.52, 2.17, 0.09, -0.52, 0.14, true),
		line(-0.50, -1.53, -1.84, 0, -1.53, -2.52, 0.11, true, 0.08),
		line(0.50, -1.53, -1.84, 0, -1.53, -2.52, 0.11, true, 0.08),
	}
	local marks = {
		line(-2.15, 1.28, -0.62, -1.55, 1.28, -0.62, 0.105, true),
		line(-2.15, 1.28, -0.62, -2.15, 0.70, -0.62, 0.105),
		line(2.15, 1.28, -0.62, 1.55, 1.28, -0.62, 0.105, true),
		line(2.15, 1.28, -0.62, 2.15, 0.70, -0.62, 0.105),
		spark(-1.68, 0.17, -0.8, 0.17, false, 0.22), spark(1.68, 0.17, -0.8, 0.17, false, 0.22),
	}
	local coins = {
		spark(-1.76, -0.39, -0.42, 0.32, true), spark(1.76, -0.49, -0.13, 0.30, true, 0.10),
		spark(-0.75, -0.71, -1.33, 0.22, true, 0.13), spark(0.68, -0.26, 1.36, 0.24, true, 0.17),
		spark(-1.08, -0.90, 1.12, 0.17, true, 0.21), spark(1.22, -0.77, -1.20, 0.17, true, 0.22),
	}
	local slash = {
		line(-2.00, -0.49, -0.99, -0.97, 0.70, -1.36, 0.16, true),
		line(-1.72, -0.67, -1.02, -0.75, 0.47, -1.29, 0.085),
		line(1.29, -0.35, -1.13, 2.02, 0.54, -0.73, 0.13, false, 0.12),
		line(1.50, -0.53, -1.21, 2.16, 0.30, -0.67, 0.075, true, 0.12),
	}
	local volley = {
		line(1.13, 0.80, -0.60, 2.10, 1.04, -0.86, 0.132, true),
		line(1.32, 0.53, -0.60, 2.34, 0.60, -0.86, 0.10, false, 0.12),
		line(1.28, 0.25, -0.60, 2.16, 0.21, -0.86, 0.092, false, 0.24),
		spark(1.74, 0.81, -0.94, 0.21, false, 0.10),
	}
	local snipe = {
		line(1.24, 0.75, -0.66, 1.96, 0.75, -0.66, 0.11, true),
		line(1.60, 0.40, -0.66, 1.60, 1.10, -0.66, 0.11, true),
		line(1.18, 0.62, -1.38, 2.00, 0.83, -1.38, 0.09, false, 0.13),
		spark(1.66, 0.72, -1.43, 0.15, false, 0.15),
	}
	local function profile(name, glyphs, primary, accent, duration, drift, yaw)
		return { name = name, glyphs = glyphs, primary = Color3.fromRGB(table.unpack(primary)), accent = Color3.fromRGB(table.unpack(accent)),
			duration = duration, drift = drift, yaw = yaw }
	end
	-- Distinct silhouettes: rising crosses, shield, angles, survey brackets, coins, slashes, short trails.
	local profiles = {
		heal = profile("Heal", heals, {96, 234, 155}, {215, 255, 227}, 0.80, V(0, 1.18, 0), 0.22),
		armor = profile("Ward", shield, {76, 163, 251}, {186, 234, 255}, 0.72, V(0, 0.16, -0.34), 0.22),
		rally = profile("Bearing", compass, {255, 164, 63}, {255, 236, 170}, 0.62, V(0, 0.16, -0.40), 0.75),
		read = profile("Survey", marks, {159, 118, 246}, {229, 201, 255}, 0.70, V(0, -0.46, 0), -0.23),
		luck = profile("Fortune", coins, {230, 166, 73}, {255, 217, 115}, 0.75, V(0, 0.62, 0), 3.5),
		bash = profile("GuardBreak", slash, {242, 83, 63}, {255, 179, 140}, 0.54, V(0, 0.16, -0.47), -0.66),
		volley = profile("Volley", volley, {255, 159, 93}, {255, 234, 182}, 0.49, V(0.20, 0.24, -0.40), 0.11),
		snipe = profile("Aim", snipe, {241, 166, 105}, {255, 244, 210}, 0.49, V(0.10, 0.10, -0.46), 0.07),
	}
	local roles = { doctor = "heal", clergy = "armor", navigator = "rally", scholar = "read",
		merchant = "luck", warrior = "bash", gunner = "volley" }

	local function play(arena, root, role, skill, compact)
		if not arena or not arena.Parent or not root or not root:IsA("BasePart") or not root.Parent then return end
		local p, signature = profiles[skill], profiles[roles[role]]
		if not p or not signature then return end
		-- The silhouette reports what really fired; secondary skills keep a little of that job's signature color.
		local primary = p.primary:Lerp(signature.primary, 0.22)
		local accent = p.accent:Lerp(signature.accent, 0.15)
		local list = live[root]
		if not list then list = {}; live[root] = list end
		while #list >= 2 do table.remove(list, 1):Destroy() end
		local fx = Instance.new("Folder")
		fx.Name = "FieldSupportBody" .. p.name
		fx.Parent = arena
		table.insert(list, fx)
		local scale = math.clamp(root.Size.Y / 2, 0.72, 1.38)
		local parts = {}
		local count = math.min(#p.glyphs, if compact then 4 else 6)
		for i = 1, count do
			local d = p.glyphs[i]
			local part = Instance.new("Part")
			part.Name, part.Shape = "SupportGlyph", d.shape or Enum.PartType.Block
			part.Material = if d.coin then Enum.Material.Metal else Enum.Material.Neon
			part.Color = if d.accent then accent else primary
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
			part.Transparency, part.Size = 1, d.size * scale
			part.Parent = fx
			parts[i] = part
		end
		local age = 0
		local connection
		fx.Destroying:Connect(function()
			if connection then connection:Disconnect() end
			local i = table.find(list, fx)
			if i then table.remove(list, i) end
			if #list == 0 and live[root] == list then live[root] = nil end
		end)
		connection = RunService.RenderStepped:Connect(function(dt)
			age += dt
			if age >= p.duration or not root.Parent or not arena.Parent then fx:Destroy(); return end
			local progress = age / p.duration
			local eased = 1 - (1 - progress) ^ 2
			local frame = root.CFrame * CFrame.Angles(0, p.yaw * eased, 0) * CFrame.new(p.drift * (eased * scale))
			for i, part in ipairs(parts) do
				local d = p.glyphs[i]
				local phase = math.clamp((progress - d.delay) / (1 - d.delay), 0, 1)
				local fade = math.sin(math.pi * phase) ^ 0.65
				part.Transparency = 1 - fade * (if compact then 0.76 else 0.83)
				local offset = CFrame.new(d.pose.Position * scale) * d.pose.Rotation
				if d.coin then offset *= CFrame.Angles(0, age * 8 + i * 0.34, 0) end
				part.CFrame = frame * offset
			end
		end)
	end

	return play
end

return F
