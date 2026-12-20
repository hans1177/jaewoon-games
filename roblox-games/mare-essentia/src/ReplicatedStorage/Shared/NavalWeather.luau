--!nonstrict
-- Battle presentation only. Forecast and authored routes are inputs; no rolls, action timers, damage or sound.
local Weather = {}
local profiles = {
	clear = {mode="clear", fogStart=760, fogEnd=1900, density=0.18, haze=0.65, offset=0.22, waveSize=0.28, waveSpeed=8},
	fog = {mode="fog", fogStart=640, fogEnd=1080, density=0.28, haze=1.45, offset=0.12, waveSize=0.25, waveSpeed=7,
		notice="해무 · 가까운 표식은 그대로 보이지만 먼 해안은 흐려요."},
	rain = {mode="rain", fogStart=700, fogEnd=1540, density=0.22, haze=0.92, offset=0.17, waveSize=0.48, waveSpeed=12, precip="rain",
		notice="비 · 빗줄기와 잔물결이 일고 있어요."},
	storm = {mode="storm", fogStart=650, fogEnd=1390, density=0.26, haze=1.20, offset=0.16, waveSize=0.85, waveSpeed=17, precip="heavy_rain",
		notice="폭풍우 · 먼 수평선에 번개가 치고 파도가 높아요."},
	snow = {mode="snow", fogStart=640, fogEnd=1210, density=0.26, haze=1.25, offset=0.13, waveSize=0.55, waveSpeed=12, precip="snow",
		notice="눈보라 · 눈발이 옆으로 몰리고 먼 바다가 흐려요."},
}
for _, p in profiles do table.freeze(p) end
local byId = {clear="clear", tail="clear", head="clear", calm="clear", rain="rain", storm="storm", fog="fog", mist="fog", snow="snow"}
local byName = {
	["맑음"]="clear", ["순풍"]="clear", ["역풍"]="clear", ["무풍"]="clear", clear="clear",
	["비"]="rain", ["소나기"]="rain", rain="rain",
	["짙은 해무"]="fog", ["해무"]="fog", ["안개"]="fog", fog="fog", mist="fog",
	["폭풍 접근"]="storm", ["폭풍"]="storm", ["폭풍우"]="storm", ["태풍"]="storm", ["거친 폭풍우"]="storm", ["폭우"]="storm",
	storm="storm", squall="storm", ["뇌우"]="storm", ["눈보라"]="snow", snow="snow",
}
local function coldWinter(opts, seasonOf)
	local lat, day = opts.portLat, opts.weatherDay
	if type(lat)~="number" or type(day)~="number" or not (math.abs(lat)<=90) or not (day>=0 and day<1e9) then return false end
	-- Same cold/strong southern belt already used by voyage scenes; wet forecast, not a new simulation.
	return (math.abs(lat)>=48 or lat< -37) and seasonOf(day,lat)==1
end
function Weather.select(opts, seasonOf, coastId)
	if opts.bossId=="ghost_ship" or (opts.navalOperationId=="war_ch6" and opts.portId=="cape_town") then
		return profiles.fog,"story"
	end
	local forecast = if type(opts.weatherId)=="string" then byId[opts.weatherId] else nil
	local textOnly = if type(opts.weatherName)=="string" then byName[string.lower(opts.weatherName)] else nil
	local mode = forecast or textOnly
	if mode=="rain" or mode=="storm" or mode=="snow" then
		if coldWinter(opts,seasonOf) then return profiles.snow, (if forecast then "forecast" else "label") end
		if mode=="snow" then mode=nil end -- No snow inferencing from an unverified latitude, season or climate.
	end
	if mode then return profiles[mode], (if forecast then "forecast" else "label") end
	if coastId=="ghost" then return profiles.fog,"scenery" end
	if coastId=="atlantic_storm" or coastId=="cape" then return profiles.storm,"scenery" end
	return profiles.clear,"scenery"
end

-- One soft pulse at a time. A stalled frame skips the backlog instead of replaying flashes.
local PULSE_LENGTH=0.92
function Weather.newLightning(seed)
	local s=math.floor(math.abs(seed or 0)) % 2147483647
	return { seed=s, pulse=0, nextAt=7.5 + (s % 5), begun=nil }
end
function Weather.stepLightning(state, elapsed, allowed)
	if elapsed>=state.nextAt then
		state.pulse+=1
		state.nextAt=elapsed+18+((state.seed + state.pulse*11)%10)
		state.begun=if allowed then elapsed else nil
	end
	local dt=state.begun and elapsed-state.begun
	if not allowed then state.begun=nil; return 0, state.pulse end
	if not dt or dt>=PULSE_LENGTH then return 0, state.pulse end
	-- No abrupt white frame: one rounded, localized peak over
	-- several visual ticks, without camera shake or post-process flashes.
	local envelope=math.sin(math.pi*math.clamp(dt/PULSE_LENGTH,0,1))^2
	return envelope,state.pulse
end

local rainOffsets = { {-58, -18}, {57, 90}, {-38, 142}, {42, -65} }
function Weather.followPrecip(anchors, focus, camera, engine)
	if #anchors==0 or not camera then return focus end
	local eye, look=camera.CFrame.Position,camera.CFrame.LookVector
	local axis=engine.Vector3.new(look.X,0,look.Z)
	local forward=if axis.Magnitude>0.01 then axis.Unit else engine.Vector3.new(0,0,-1)
	local side=engine.Vector3.new(-forward.Z,0,forward.X)
	local centre=eye+forward*85+engine.Vector3.new(0,54,0)
	if focus and (centre-focus).Magnitude<20 then return focus end
	for i, attachment in anchors do
		local offsets=rainOffsets[i]
		attachment.WorldCFrame=engine.CFrame.new(centre+side*offsets[1]+forward*offsets[2])
	end
	return centre
end

-- Bare engine geometry for a distant atmospheric effect. A single collisionless
-- anchor, six or eight strike points, one dim reflection, reused throughout the scene.
function Weather.makeLightning(scene, style, mobile)
	local e=style
	local anchor=e.Instance.new("Part")
	anchor.Name="NavalDistantLightning"
	anchor.Size=e.Vector3.new(0.25,0.25,0.25)
	anchor.Anchored,anchor.CanCollide,anchor.CanQuery,anchor.CanTouch=true,false,false,false
	anchor.Transparency,anchor.CastShadow=1,false
	anchor.Parent=scene
	local nodes={}
	local coordinates={
		{-7, 254, 0}, {24, 190, 0}, {-9, 136, 0}, {30, 23, 0},
		{-61, 150, 0}, {-89, 98, 0},
		{48, 109, 0}, {69, 70, 0},
		{-40, 3, 8}, {65, 3, 8},
	}
	-- Last two points are reserved for the reflection; mobile omits the second fork.
	for i, p in coordinates do
		if mobile and (i==7 or i==8) then continue end
		local a=e.Instance.new("Attachment")
		a.Name="WeatherLightPoint"
		a.Position=e.Vector3.new(p[1],p[2],p[3])
		a.Parent=anchor
		nodes[i]=a
	end
	local segments={}
	for i, pair in {{1,2},{2,3},{3,4},{3,5},{5,6},{3,7},{7,8},{9,10}} do
		if not nodes[pair[1]] or not nodes[pair[2]] then continue end
		local b=e.Instance.new("Beam")
		local reflection=i==8
		b.Name=if reflection then "WeatherLightOnSea" else "WeatherLightningBranch"
		b.Enabled=false
		b.Attachment0,b.Attachment1=nodes[pair[1]],nodes[pair[2]]
		b.FaceCamera=true
		b.LightEmission=0.50
		b.Width0=if reflection then 3.0 elseif i<=3 then 2.55 else 1.15
		b.Width1=if reflection then 5.0 elseif i<=3 then 1.40 else 0.62
		b.Color=e.ColorSequence.new(e.Color3.fromRGB(165,193,237),e.Color3.fromRGB(225,223,241))
		b.Parent=anchor
		table.insert(segments,{beam=b,reflect=reflection})
	end
	local visual={serial=0, visible=false}
	function visual:show(pulse, serial, camera)
		if not (pulse>0 and camera) then
			if self.visible then
				for _, piece in segments do piece.beam.Enabled=false end
				self.visible=false
			end
			return
		end
		if serial~=self.serial then
			self.serial=serial
			local eye, look=camera.CFrame.Position,camera.CFrame.LookVector
			local axis=e.Vector3.new(look.X,0,look.Z)
			local forward=if axis.Magnitude>0.01 then axis.Unit else e.Vector3.new(0,0,-1)
			local side=e.Vector3.new(-forward.Z,0,forward.X)
			local centre=e.Vector3.new(eye.X,0,eye.Z)+forward*875+side*(if serial%2==0 then -155 else 155)
			-- Beyond the actual playable range and never attached to a ship, cannon, camera, or enemy.
			anchor.CFrame=e.CFrame.lookAt(centre,centre+forward)
		end
		self.visible=true
		for _, piece in segments do
			local alpha=if piece.reflect then 1-0.15*pulse else 1-0.62*pulse
			piece.beam.Transparency=e.NumberSequence.new({
				e.NumberSequenceKeypoint.new(0, if piece.reflect then 1 else math.min(1,alpha+0.12)),
				e.NumberSequenceKeypoint.new(0.5,alpha),
				e.NumberSequenceKeypoint.new(1, if piece.reflect then 1 else math.min(1,alpha+0.20)),
			})
			piece.beam.Enabled=true
		end
	end
	return visual
end
return Weather
