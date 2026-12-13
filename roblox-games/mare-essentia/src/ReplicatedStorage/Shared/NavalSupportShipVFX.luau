--!nonstrict
-- 파일명: NavalSupportShipVFX.luau
-- 실제 동료 지원에 연결되는 선체 추적 시각 효과.
-- The caller supplies confirmed combat/settlement or pickup events; no simulation state is written here.
local F = {}

function F.new(RunService, Vector3, CFrame, Color3, Enum, Instance)
	local active = setmetatable({}, { __mode = "k" })
	-- Deck-local strokes: lateral and fore-aft coordinates are fractions of the actual ship.
	local function rail(x, y, z, x2, y2, z2, width, accent, delay)
		return { a = Vector3.new(x, y, z), b = Vector3.new(x2, y2, z2), width = width, accent = accent, delay = delay or 0 }
	end
	local function dot(x, y, z, width, delay)
		return { a = Vector3.new(x, y, z), width = width, accent = true, delay = delay or 0 }
	end
	local function style(rgb, bright, length, interval, drift, draws)
		return { fill = Color3.fromRGB(table.unpack(rgb)), accent = Color3.fromRGB(table.unpack(bright)),
			length = length * 1.8, interval = interval, drift = drift, draws = draws }
	end
	local designs = {
		energy = style({83, 230, 221}, {219, 255, 255}, 0.78, 0, Vector3.new(0, 0.45, -0.18), {
			rail(-0.98, 0.2, 0.38, -0.75, 0.8, -0.38, 0.38), rail(0.98, 0.2, 0.38, 0.75, 0.8, -0.38, 0.38),
			dot(-0.59, 0.72, 0.28, 0.68, 0.10), dot(0.59, 0.72, -0.28, 0.68, 0.15), dot(0, 1.0, -0.50, 0.46, 0.20),
		}),
		speed = style({104, 213, 249}, {197, 255, 253}, 0.69, 11, Vector3.new(0, 0.10, 0.45), {
			rail(-0.83, 0.35, -0.45, -1.01, 0.35, 0.31, 0.24), rail(0.83, 0.35, -0.45, 1.01, 0.35, 0.31, 0.24),
			rail(-0.65, 0.62, -0.63, -0.88, 0.62, 0.05, 0.17, true, 0.10), rail(0.65, 0.62, -0.63, 0.88, 0.62, 0.05, 0.17, true, 0.10),
		}),
		pump = style({85, 153, 243}, {185, 224, 255}, 0.66, 3.2, Vector3.new(0, 0.18, 0), {
			rail(-1.0, 0.12, -0.50, -1.08, 0.72, -0.08, 0.28, true), rail(-1.08, 0.72, -0.08, -1.0, 0.12, 0.43, 0.29),
			rail(1.0, 0.12, -0.50, 1.08, 0.72, -0.08, 0.28, true), rail(1.08, 0.72, -0.08, 1.0, 0.12, 0.43, 0.29),
		}),
		cannon = style({252, 147, 77}, {255, 235, 180}, 0.58, 3.0, Vector3.new(0, 0.19, 0), {
			rail(-0.55, 0.28, -0.28, -1.13, 0.40, -0.28, 0.30, true), rail(0.55, 0.28, -0.28, 1.13, 0.40, -0.28, 0.30, true),
			rail(-0.57, 0.27, 0.17, -1.16, 0.39, 0.17, 0.24, false, 0.14), rail(0.57, 0.27, 0.17, 1.16, 0.39, 0.17, 0.24, false, 0.14),
		}),
		melee = style({244, 93, 70}, {255, 194, 153}, 0.67, 2, Vector3.new(0, 0.08, -0.20), {
			rail(-0.64, 0.33, -0.17, -0.10, 0.90, -0.58, 0.32, true), rail(-0.31, 0.32, -0.15, 0.15, 0.93, -0.55, 0.26),
			rail(0.08, 0.33, -0.11, 0.63, 0.88, -0.53, 0.29, false, 0.15), dot(0.36, 0.42, -0.20, 0.55, 0.16),
		}),
		repair = style({241, 157, 82}, {255, 226, 165}, 0.86, 1.1, Vector3.new(0, -0.05, 0.15), {
			rail(-0.92, 0.06, -0.55, -0.90, 0.06, 0.45, 0.27), rail(0.92, 0.06, -0.55, 0.90, 0.06, 0.45, 0.27),
			dot(-0.94, 0.18, 0.31, 0.70, 0.15), dot(0.94, 0.18, 0.32, 0.70, 0.21), dot(0.90, 0.25, -0.45, 0.40, 0.20),
		}),
		medic = style({98, 235, 151}, {216, 255, 221}, 0.89, 1.1, Vector3.new(0, 0.45, 0), {
			rail(-0.85, 0.53, -0.20, -0.48, 0.53, -0.20, 0.27, true), rail(-0.66, 0.13, -0.20, -0.66, 0.93, -0.20, 0.27, true),
			rail(0.49, 0.52, 0.24, 0.84, 0.52, 0.24, 0.24, false, 0.10), rail(0.66, 0.14, 0.24, 0.66, 0.89, 0.24, 0.24, false, 0.10),
		}),
		morale = style({229, 178, 77}, {255, 238, 177}, 0.87, 1.1, Vector3.new(0, 0.64, -0.06), {
			rail(-0.70, 0.35, 0.30, -0.42, 0.85, 0.09, 0.27, true), rail(-0.42, 0.85, 0.09, -0.22, 0.33, 0.29, 0.24),
			rail(0.22, 0.33, -0.15, 0.44, 0.81, -0.36, 0.24), rail(0.44, 0.81, -0.36, 0.70, 0.35, -0.19, 0.27, true),
		}),
		supplies = style({224, 180, 99}, {255, 233, 184}, 0.86, 1.1, Vector3.new(0, 0.20, 0.20), {
			rail(-0.69, 0.16, 0.01, -0.69, 0.48, 0.34, 0.24, true), rail(0.69, 0.16, 0.01, 0.69, 0.48, 0.34, 0.24, true),
			rail(-0.68, 0.49, 0.34, -0.28, 0.49, 0.54, 0.25), rail(0.68, 0.49, 0.34, 0.28, 0.49, 0.54, 0.25),
			dot(0, 0.46, 0.47, 0.54, 0.20),
		}),
	}
	local function play(arena, ship, field, mobile)
		local p, model = designs[field], ship and ship.model
		if not p or not arena or not arena.Parent or not model or not model.Parent then return end
		local state = active[model]
		if not state then state = { effects = {}, next = {} }; active[model] = state end
		local now = os.clock()
		if now < (state.next[field] or 0) then return end
		local bounds, size = model:GetBoundingBox()
		if size.Magnitude <= 1 then return end
		state.next[field] = now + p.interval
		-- Orient this deck with the real ship's longest hull axis. The local anchor moves and rolls with the model.
		local along = size.X >= size.Z
		local bow = if along then bounds.RightVector else bounds.LookVector
		if bow:Dot(Vector3.new(math.cos(ship.theta), 0, math.sin(ship.theta))) < 0 then bow = -bow end
		local deckPoint = (bounds * CFrame.new(0, -size.Y * 0.08 + 1.5, 0)).Position
		local localDeck = model:GetPivot():ToObjectSpace(CFrame.lookAt(deckPoint, deckPoint + bow, bounds.UpVector))
		local axes = Vector3.new(math.clamp((if along then size.Z else size.X) * 0.48, 3, 15),
			math.clamp(size.Y * 0.25, 4, 9), math.clamp(ship.length * 0.44, 9, 24))
		while #state.effects >= 2 do table.remove(state.effects, 1):Destroy() end
		local fx = Instance.new("Folder")
		fx.Name, fx.Parent = "NavalSupportShip_" .. field, arena
		table.insert(state.effects, fx)
		local shapes = {}
		for i = 1, math.min(#p.draws, if mobile then 4 else 5) do
			local def = p.draws[i]
			local a = def.a * axes
			local width = def.width * (if mobile then 2.7 else 3.2)
			local form, shape, size0 = CFrame.new(a), Enum.PartType.Ball, Vector3.new(width, width, width)
			if def.b then
				local b = def.b * axes
				local dir = b - a
				local up = if math.abs(dir.Unit.Y) > 0.92 then Vector3.zAxis else Vector3.yAxis
				form = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(math.pi / 2, 0, 0)
				shape, size0 = Enum.PartType.Block, Vector3.new(width, dir.Magnitude, width)
			end
			local prop = Instance.new("Part")
			prop.Name, prop.Shape, prop.Material = "DeckCue", shape, Enum.Material.Neon
			prop.Color, prop.Size, prop.Transparency = if def.accent then p.accent else p.fill, size0, 1
			prop.Anchored, prop.CanCollide, prop.CanQuery, prop.CanTouch, prop.CastShadow = true, false, false, false, false
			prop.Parent = fx
			shapes[i] = { part = prop, form = form, delay = def.delay }
		end
		-- 동일한 지원 이벤트에서만 갑판 위로 직책별 색상의 광휘를 한 번 방출한다.
		local anchor = Instance.new("Part")
		anchor.Name = "SupportBurstAnchor"
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.Transparency = 1
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
		anchor.CFrame = model:GetPivot() * localDeck * CFrame.new(0, axes.Y, 0)
		anchor.Parent = fx
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "DutySupportSparks"
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(p.accent, p.fill)
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(0.35, 1.15), NumberSequenceKeypoint.new(1, 0) })
		sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.65, 0.15), NumberSequenceKeypoint.new(1, 1) })
		sparks.LightEmission = 1
		sparks.Lifetime = NumberRange.new(0.65, 1.1)
		sparks.Speed = NumberRange.new(12, 25)
		sparks.SpreadAngle = Vector2.new(85, 85)
		sparks.Acceleration = Vector3.new(0, -7, 0)
		sparks.Rate = 0
		sparks.Parent = anchor
		sparks:Emit(if mobile then 16 else 30)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = p.fill, if mobile then 18 else 28, 2.5
		light.Shadows = false
		light.Parent = anchor
		local connection
		fx.Destroying:Connect(function()
			if connection then connection:Disconnect() end
			local i = table.find(state.effects, fx)
			if i then table.remove(state.effects, i) end
		end)
		local elapsed = 0
		connection = RunService.RenderStepped:Connect(function(dt)
			elapsed += dt
			if elapsed >= p.length or not model.Parent or not arena.Parent then fx:Destroy(); return end
			local t = elapsed / p.length
			local deck = model:GetPivot() * localDeck * CFrame.new((p.drift * axes) * (1 - (1 - t) ^ 2))
			anchor.CFrame = deck * CFrame.new(0, axes.Y, 0)
			light.Brightness = 2.5 * (1 - t)
			for _, item in ipairs(shapes) do
				local progress = math.clamp((t - item.delay) / (1 - item.delay), 0, 1)
				item.part.Transparency = 1 - math.sin(math.pi * progress) ^ 0.55 * (if mobile then 0.92 else 0.98)
				item.part.CFrame = deck * item.form
			end
		end)
	end
	return play
end

return F
