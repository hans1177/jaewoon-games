-- Studio capture instructions only. Not loaded by the Roblox game.
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local H = game:GetService("HttpService")
local player = Players.LocalPlayer
local Ports = require(RS.Shared.Ports).Ports
local Regions = require(RS.Shared.Regions)
local F = require(RS.Shared.Facilities)
local D = require(RS.Shared.DevChecks)
local PS = require(RS.Shared.PortScene)
local IDs = require(RS.Shared.AssetIds)
-- [원본 증거] 기존 촬영 생성기가 확인한 등록 원본. 시각 판정 자체는 아님.
local registeredOrigins = {} -- MARE_REGISTERED_ORIGINS
assert(Run:IsStudio() and player and not _G.MareEuropeVideo, "EUROPE_VIDEO_CLIENT_SCOPE")
local cam = assert(workspace.CurrentCamera)
local at = Vector3.new(0, 2500, 0)
local stage = Instance.new("Folder")
stage.Name, stage.Parent = "MareEuropeVideoStage", workspace
local floor = Instance.new("Part")
floor.Name, floor.Size, floor.CFrame = "ReviewFloor", Vector3.new(205, 1, 140), CFrame.new(at - Vector3.new(0, .5, 0))
floor.Anchored, floor.Material, floor.Color, floor.Parent = true, Enum.Material.Concrete, Color3.fromRGB(111, 116, 121), stage
local pg = player:WaitForChild("PlayerGui")
local saved, stageGui = {}, Instance.new("ScreenGui")
local cameraOld = {cam.CameraType, cam.CFrame, cam.FieldOfView, workspace:GetAttribute("ShotCF"), workspace:GetAttribute("ShotFov")}
local previousClock = workspace:GetAttribute("PortClockHour")
for _, g in pg:GetChildren() do
	if g:IsA("ScreenGui") then saved[g] = g.Enabled; g.Enabled = false end
end
workspace:SetAttribute("PortClockHour", 12)
stageGui.Name, stageGui.DisplayOrder, stageGui.ResetOnSpawn = "MareEuropeVideoCaption", 1000, false
stageGui.Parent = pg
local title = Instance.new("TextLabel")
title.Position, title.Size = UDim2.fromOffset(18, 16), UDim2.new(1, -36, 0, 73)
title.BackgroundColor3, title.TextColor3 = Color3.fromRGB(27, 34, 40), Color3.fromRGB(249, 237, 214)
title.BackgroundTransparency, title.TextXAlignment = .15, Enum.TextXAlignment.Left
title.TextSize, title.TextWrapped, title.Font, title.Parent = 19, true, Enum.Font.GothamMedium, stageGui
local view, lens, rowAt, shelf, mirror, active = nil, 55, 1, nil, nil, nil
local issues = {}
local gallery = {}
local portSeen = {}
local function issue(code)
	table.insert(issues, code)
	warn("EUROPE_VIDEO_NEEDS_REVIEW " .. code)
end
local function label(head, detail)
	title.Text = "  " .. head .. "\n  " .. detail
end
local function look(from, target, fov)
	view, lens = CFrame.lookAt(from, target), fov
	workspace:SetAttribute("ShotCF", view)
	workspace:SetAttribute("ShotFov", lens)
	cam.CameraType, cam.CFrame, cam.FieldOfView = Enum.CameraType.Scriptable, view, lens
end
Run:BindToRenderStep("MareEuropeVideo", Enum.RenderPriority.Last.Value + 2, function()
	if view then
		local c = workspace.CurrentCamera
		if c then c.CameraType, c.CFrame, c.FieldOfView = Enum.CameraType.Scriptable, view, lens end
	end
end)
local function clear()
	if mirror then mirror:Disconnect(); mirror = nil end
	if shelf then shelf:Destroy(); shelf = nil end
end
local function visible(x)
	return x:IsA("BasePart") and x.Transparency < .95 and x.LocalTransparencyModifier < .95
		and (not x:IsA("MeshPart") or x.MeshId ~= "")
end
local function body(x)
	if visible(x) then return x end
	for _, p in x:GetDescendants() do if visible(p) then return p end end
	return nil
end
local function measure(x)
	if x:IsA("BasePart") then return x.Position, x.Size end
	if x:IsA("Model") then local cf, size = x:GetBoundingBox(); return cf.Position, size end
	local p = body(x)
	return p.Position, p.Size
end
local function printRow(kind, row)
	print("EUROPE_VIDEO_" .. kind .. " " .. H:JSONEncode(row))
end
local function jobs(m)
	return tostring(m:GetAttribute("Job") or m:GetAttribute("AppearanceProfession") or "unspecified"),
		tostring(m:GetAttribute("ResidentJob") or ""), tostring(m:GetAttribute("AppearanceGender") or "unknown"),
		tostring(m:GetAttribute("NpcAssetProfile") or "none")
end
local function appearance(m, job, secondary, gender, fit)
	local items, origins, signature = {}, {}, {job,secondary,gender,fit,tostring(m:GetAttribute("AppearanceCulture") or ""),
		tostring(m:GetAttribute("OutfitMissing") or "")}
	for _, child in m:GetChildren() do
		local worn = child.Name:match("^R15Asset_(.+)$")
		local fallback = child.Name=="Hat" or child.Name=="Hair" or child.Name=="HairScalp" or child.Name=="HairScalpSide"
		if worn or fallback or child:IsA("Accessory") or child:IsA("Shirt") or child:IsA("Pants") then
			local key = tostring(worn or child.Name)
			local identity = key
			local assetName = worn and worn:match("^(.*)_[^_]+$")
			local assetKey = assetName and ("People/" .. assetName)
			local mapped = assetKey and IDs[assetKey] or ""
			if child:IsA("Shirt") then identity ..= "|shirt:" .. child.ShirtTemplate end
			if child:IsA("Pants") then identity ..= "|pants:" .. child.PantsTemplate end
			if mapped ~= "" then key ..= "#" .. tostring(mapped) end
			local materials={}
			local function collect(x)
				if not x:IsA("BasePart") then return end
				local mesh = if x:IsA("MeshPart") then x.MeshId .. "/" .. x.TextureID else ""
				local attached = x:FindFirstChildOfClass("SpecialMesh")
				if attached then mesh ..= attached.MeshId .. "/" .. attached.TextureId end
				local c=x.Color
				table.insert(materials,string.format("%s|%s|%s|%d/%d/%d|%s|%s",x.Name,mesh,tostring(x.Material),
					math.round(c.R*255),math.round(c.G*255),math.round(c.B*255),x.MaterialVariant,tostring(visible(x))))
			end
			collect(child); for _, d in child:GetDescendants() do collect(d) end
			table.sort(materials)
			table.insert(items,key)
			local registered = assetKey and registeredOrigins[assetKey]
			if mapped ~= "" and body(child) then
				local row = {slot=child.Name, assetKey=assetKey, assetId=tostring(mapped),
					wearMode=tostring(child:GetAttribute("NpcNativeWearMode") or "MODEL"),
					visualReview="PENDING_VISUAL_REVIEW"}
				if registered and registered.assetId == tostring(mapped) then
					row.registeredSourceSha256=registered.sha256
				end
				table.insert(origins,row)
			end
			table.insert(signature,identity .. "@" .. table.concat(materials,";"))
		else
			-- Outfits baked into the R15 torso/limbs can differ even with the same accessory list.
			local n=child.Name
			if child:IsA("BasePart") and (n=="UpperTorso" or n=="LowerTorso" or n:find("Arm",1,true) or n:find("Leg",1,true) or n:find("Foot",1,true)) then
				local c=child.Color
				table.insert(signature,string.format("%s=%d/%d/%d/%s/%s",n,math.round(c.R*255),math.round(c.G*255),
					math.round(c.B*255),tostring(child.Material),if child:IsA("MeshPart") then child.MeshId .. "/" .. child.TextureID else ""))
			end
		end
	end
	table.sort(signature); table.sort(items)
	table.sort(origins,function(a,b) return a.slot < b.slot end)
	return table.concat(signature,"\n"), items, origins
end
local function joints(m)
	local map = {}
	for _, j in m:GetDescendants() do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 then
			local key = j.Part0.Name .. "/" .. j.Name .. "/" .. j.Part1.Name
			if not map[key] then map[key] = j else map[key] = false end
		end
	end
	return map
end
local function residentRows(scene)
	local roster, seen = {}, {}
	for _, m in Tags:GetTagged("MareResident") do if m:IsDescendantOf(scene) then seen[m] = true end end
	for _, m in scene:GetDescendants() do
		if m:IsA("Model") and not m:GetAttribute("AnimalSpecies")
			and (seen[m] or (m:GetAttribute("AppearanceProfession") and m:FindFirstChildOfClass("Humanoid"))) then
			local root = m:FindFirstChild("HumanoidRootPart")
			local job, sub, gender, fit = jobs(m)
			local variant, assets, origins = appearance(m,job,sub,gender,fit)
			table.insert(roster, {model=m, job=job, secondary=sub, gender=gender, fit=fit, variant=variant, assets=assets, origins=origins,
				key=string.format("%s/%s/%s/%s/%s/%+.3f/%+.3f",job,sub,gender,fit,m.Name,
					root and root.Position.X or 0,root and root.Position.Z or 0)})
		end
	end
	table.sort(roster,function(a,b) return a.key < b.key end)
	return roster
end
local function mount(r, slot, cols, total, space)
	local m = r.model
	local ok, clone = pcall(function() return m:Clone() end) -- Never remake or reapply clothing.
	if not ok or not clone then issue(active.port .. ":CLONE_UNAVAILABLE:" .. r.job); return nil end
	local root = clone:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not body(clone) then
		clone:Destroy(); issue(active.port .. ":RESIDENT_BODY_MISSING:" .. r.job); return nil
	end
	for _, x in clone:GetDescendants() do
		if x:IsA("BaseScript") or x:IsA("ProximityPrompt") or x:IsA("BillboardGui") then x:Destroy()
		elseif x:IsA("BasePart") then x.CanCollide = false; x.CanTouch = false; x.CanQuery = false
		elseif x:IsA("JointInstance") or x:IsA("WeldConstraint") then
			-- A clone does not get to drive a joint connected to an instance outside the stand.
			if (x.Part0 and not x.Part0:IsDescendantOf(clone)) or (x.Part1 and not x.Part1:IsDescendantOf(clone)) then x:Destroy() end
		end
	end
	root.Anchored = true
	local row = math.floor((slot - 1) / cols)
	local width = math.min(cols, total - row * cols)
	local x = (((slot - 1) % cols) - (width - 1) / 2) * space
	local point = at + Vector3.new(x, 0, row * space)
	local cf, ext = clone:GetBoundingBox()
	local foot = cf.Position.Y - ext.Y * .5
	clone:PivotTo(CFrame.new(point + Vector3.new(0, root.Position.Y-foot, 0)))
	clone.Parent = shelf
	local markers = {}
	local target = joints(clone)
	for k, source in joints(m) do
		if source and target[k] then
			target[k].Transform = source.Transform
			table.insert(markers, {source, target[k]})
		end
	end
	return {motors=markers, model=clone}
end
local function mirrorRows(cast)
	mirror = Run.PreSimulation:Connect(function()
		for _, entry in cast do
			for _, pair in entry.motors do
				if pair[1].Parent and pair[2].Parent then pair[2].Transform = pair[1].Transform end
			end
		end
	end)
end
function gallery.lineup()
	assert(active and active.level == 1, "EUROPE_VIDEO_ROSTER_STAGE")
	clear()
	shelf = Instance.new("Folder"); shelf.Name = "ActualOutfits"; shelf.Parent = stage
	local cast, count = {}, #active.residents
	if count == 0 then issue(active.port .. ":EMPTY_RESIDENT_ROSTER"); return "EUROPE_VIDEO_ROSTER_EMPTY" end
	local columns, stride = math.min(12,count), 6.5
	for n, r in active.residents do local c=mount(r,n,columns,count,stride); if c then table.insert(cast,c) end end
	mirrorRows(cast)
	local depth = math.floor((count - 1)/columns) * stride
	local span = columns * stride
	local center = at + Vector3.new(0, 2.5, depth * .44)
	label(active.name .. " · 주민 전체", "실제 항구 모델 복제 " .. #cast .. "/" .. count .. "명 · 한 공터 · 원본 외형 그대로")
	look(center + Vector3.new(span*.08, math.max(22,depth*.8+14), -math.max(21,span*.76)), center, 55)
	return "EUROPE_VIDEO_LINEUP:" .. active.port .. ":" .. #cast .. "/" .. count
end
function gallery.clothes(first, last)
	assert(active, "EUROPE_VIDEO_CLOTHING_STAGE")
	local n, evidence = #active.residents, {}
	if first > n then return "EUROPE_VIDEO_CLOTHES_END:" .. active.port .. ":" .. n end
	for i = first, math.min(n,last), 3 do
		clear()
		shelf = Instance.new("Folder"); shelf.Name = "ActualOutfits"; shelf.Parent = stage
		local cast, labels, group, shown = {}, {}, {}, math.min(n-i+1,last-i+1,3)
		for j=i,i+shown-1 do
			local r=active.residents[j]
			local c=mount(r,j-i+1,shown,shown,5.3)
			local m=r.model
			local status=tostring(m:GetAttribute("OutfitMissing") or "")
			local detail = r.job .. (r.secondary ~= "" and "/" .. r.secondary or "") .. " " .. r.gender
			if status ~= "" then detail ..= " (복장 누락)" end
			table.insert(labels,detail)
			local entry={j,r.job,r.secondary,r.gender,r.fit,tostring(m:GetAttribute("AppearanceCulture") or ""),
				m:GetAttribute("OutfitVisibleCount") or 0,m:GetAttribute("OutfitRequiredCount") or 0,status,c~=nil,c and #c.motors or 0,r.assets,r.observed}
			table.insert(group,entry)
			table.insert(evidence,entry)
			if c and #r.origins > 0 then
				-- 촬영 대상과 실제 복장 슬롯을 연결한다. 관통 판정이나 경험치 적립은 하지 않는다.
				printRow("CLOTHING_ORIGINS",{port=active.port,tier=active.level,residentIndex=j,
					role=r.job,secondary=r.secondary,profile=r.fit,assets=r.origins})
			end
			if c then portSeen[active.port][r.variant]=true end
			if c then table.insert(cast,c) end
		end
		mirrorRows(cast)
		printRow("CLOTHES",{port=active.port,tier=active.level,residents=group})
		label(active.name .. " · 복장 " .. active.level .. "단계 · 정면 / 전신 " .. i .. "–" .. (i+shown-1) .. "/" .. n, table.concat(labels," · "))
		local center = at + Vector3.new(0,3.1,0)
		look(at + Vector3.new(0,3.6,-(if shown>1 then 14.5 else 9)),center,50)
		task.wait(1.55)
		label(active.name .. " · 복장 측면 / 원본 자세 추적",table.concat(labels," · "))
		look(at + Vector3.new(5.6,3.45,-(if shown>1 then 13 else 8)),center,52)
		task.wait(1.35)
	end
	rowAt = math.max(rowAt,math.min(n,last)+1)
	local marker = "EUROPE_VIDEO_CLOTHES:" .. active.port .. ":L" .. active.level .. ":" .. (rowAt-1) .. "/" .. n
	local payload=H:JSONEncode(evidence)
	return marker .. (if #payload<5600 then "\n"..payload else "\nFULL_ROWS_IN_STUDIO_LOG")
end
local slots = {"trade","board","codex","route","harbor","market","tech","battle","diplomacy","yard","palace"}
local function houseIdentity(x)
	local model=tostring(x:GetAttribute("PortOriginalHouse") or x:GetAttribute("PortPlacedAssetKey")
		or x:GetAttribute("ImportedAsset") or x.ClassName)
	local form=tostring(x:GetAttribute("Architecture") or x:GetAttribute("HouseForm") or x:GetAttribute("PortHouseForm") or "")
	local structures, seen={}, {}
	local function part(p)
		if not visible(p) then return end
		local name=(p.Name .. " " .. tostring(p:GetAttribute("ImportedAsset") or "")):lower()
		local kind=if name:find("roof",1,true) then "roof" elseif name:find("window",1,true) then "window"
			elseif name:find("door",1,true) or name:find("arch",1,true) or name:find("entry",1,true) then "entry"
			elseif name:find("wall",1,true) then "wall" else nil
		if kind then
			local k=kind .. ":" .. name .. ":" .. tostring(p.Material) .. ":" .. p.MaterialVariant
			if not seen[k] then seen[k]=true; table.insert(structures,k) end
		end
	end
	part(x); for _, p in x:GetDescendants() do part(p) end
	table.sort(structures)
	return model .. "/" .. form .. "/" .. table.concat(structures,";"), model, form, structures
end
local function exteriorRows(scene, id, port, level)
	local rows, candidates, observations = {}, {}, {}
	local enabled = {
		trade=true, board=true, codex=true, route=F.has("harbormaster",id,level,level), harbor=F.has("bank",id,level,level),
		market=F.has("guild",id,level,level), tech=F.has("scholar",id,level,level), battle=F.has("battle",id,level,level),
		diplomacy=F.has("diplomacy",id,level,level), yard=port.shipyard==true, palace=F.has("palace",id,level,level),
	}
	for _, x in scene:GetDescendants() do
		if x:GetAttribute("FacilityIdentity") or x:GetAttribute("FacilityVisualTier") then table.insert(candidates,x) end
	end
	for _, slot in slots do
		local expected=scene:GetAttribute("CityPortExpectedFacility_" .. slot)
		local applied=scene:GetAttribute("CityPortAppliedFacility_" .. slot)
		local eraHold=scene:GetAttribute("CityPortFacilityEraMismatch_" .. slot)
		local atSite=scene:GetAttribute("CityFacilityPosition_" .. slot)
		local found,closest=nil,math.huge
		if enabled[slot] then
			if slot=="palace" then
				for _, key in {"RoyalPalace","LondonTudorPalace","PortGovernorCourt","BusanMagistrateCourt"} do
					local x=scene:FindFirstChild(key); if x and body(x) then found=x; break end
				end
			elseif slot=="yard" then
				for _, key in {"PortShipyard","LondonShipyard"} do local x=scene:FindFirstChild(key); if x and body(x) then found=x; break end end
			elseif typeof(atSite)=="Vector3" then
				for _, x in candidates do
					if x:GetAttribute("FacilityIdentity")==slot and body(x) then found=x; closest=-1; break end
					if visible(x) and x:GetAttribute("FacilityVisualTier") then
						local off=x.Position-atSite
						local d=Vector3.new(off.X,0,off.Z).Magnitude
						if d<closest and d<=22 then found=x; closest=d end
					end
				end
			end
		end
		local status = if not enabled[slot] then "LOCKED" elseif not found then "NO_VISIBLE_EXTERIOR"
			elseif applied and applied==expected then "EXACT_PORT_ORIGINAL" elseif applied then "OLDER_ORIGINAL"
			elseif eraHold then "ERA_EXCLUDED_USING_CURRENT_STYLE"
			elseif expected and IDs["Town/"..expected] then "REGISTERED_BUT_NOT_PLACED"
			elseif expected then "DEDICATED_ORIGINAL_UNREGISTERED" else "EXISTING_FACADE" end
		local observation={port=id,tier=level,slot=slot,status=status,expected=expected,applied=applied}
		table.insert(observations,observation)
		printRow("FACILITY",observation)
		if found then table.insert(rows,{name=slot,obj=found,status=status,at=atSite})
		elseif enabled[slot] then issue(id .. ":L" .. level .. ":" .. slot .. ":" .. status) end
	end
	-- Every named economic/build slot; repeated identical housing sources are represented with counts.
	local housing = {}
	for _, x in scene:GetChildren() do
		if x.Name=="HarborHouse" then
			local key,model,form,structures=houseIdentity(x)
			local h=housing[key] or {count=0,object=nil,model=model,form=form,structures=structures}; h.count+=1
			if not h.object and body(x) then h.object=x end
			housing[key]=h
		else
			local buildType=x:GetAttribute("BuildType")
			local kind=if x.Name:sub(1,12)=="EconomySite_" then "production" elseif x.Name:find("Landmark",1,true) then "landmark"
				elseif buildType and x:GetAttribute("BuildState")=="complete" and buildType~="decoration" then tostring(buildType) else nil
			if kind and (x:IsA("Model") or x:IsA("Folder")) then
				local status=if body(x) then "ACTUAL_PLOT" else "NO_VISIBLE_EXTERIOR"
				printRow("BUILDING",{port=id,tier=level,kind=kind,name=x.Name,status=status})
				if status=="ACTUAL_PLOT" then table.insert(rows,{name=kind .. "/" .. x.Name,obj=x,status=status})
				else issue(id .. ":L" .. level .. ":" .. x.Name .. ":" .. status) end
			end
		end
	end
	local houseKeys={}
	for k in housing do table.insert(houseKeys,k) end
	table.sort(houseKeys)
	for _, k in houseKeys do
		local h=housing[k]
		printRow("HOUSING",{port=id,tier=level,source=h.model,form=h.form,structures=h.structures,count=h.count,shown=h.object~=nil and 1 or 0})
		if h.object then table.insert(rows,{name="house/"..h.model.."/"..h.form,obj=h.object,status="REPRESENTATIVE_OF_"..h.count}) end
	end
	return rows, observations
end
function gallery.build(id,level)
	clear()
	assert(not active or rowAt > #active.residents, "EUROPE_VIDEO_WARDROBE_UNFINISHED")
	local p=assert(Ports[id],"EUROPE_VIDEO_PORT_MISSING")
	assert(Regions.of(p).id=="europe","EUROPE_VIDEO_PORT_NOT_IN_SCOPE:"..id)
	local flags={}
	for _, f in {"bank","guild","palace","harbormaster","scholar","battle","diplomacy"} do
		if F.has(f,id,level,level) then table.insert(flags,f) end
	end
	local result=PS.build({portId=id,portName=p.name,shipId="galleon",hasShipyard=p.shipyard,facilities=flags,
		palaceName=F.palaceName(id),storyCount=0,level=level,development={level=level},year=1700,day=0,weather="clear"},function() end)
	local scene=assert(result.folder,"EUROPE_VIDEO_PORT_SCENE")
	assert(scene.Parent==workspace and scene:GetAttribute("CityPortVisualIdentity")==id
		and scene:GetAttribute("CityDisplayTier")==level,"EUROPE_VIDEO_WRONG_SCENE:"..id)
	if player.Character then
		local root=player.Character:FindFirstChild("HumanoidRootPart")
		gallery.character=gallery.character or (root and {player.Character,player.Character:GetPivot(),root,root.Anchored})
		if root then root.Anchored=true; player.Character:PivotTo(result.spawn) end
	end
	local readiness=D.portReadiness(id,result)
	portSeen[id]=portSeen[id] or {}
	active={port=id,name=p.name,level=level,scene=scene,residents={},buildings={},exteriorsAt=1}
	rowAt=1
	local center=scene:GetAttribute("CityFacilityPosition_trade")
	if typeof(center)~="Vector3" then center=Vector3.new(-80,0,0) end
	label(p.name .. " · 항구 외관 / 발전 단계 " .. level, "실제 Studio 환경 · 도시 전경 · 내부 미포함")
	look(center+Vector3.new(-20,95,86),center,57)
	return "EUROPE_VIDEO_OPEN:" .. id .. ":L" .. level .. " " .. readiness
end
function gallery.census()
	assert(active and active.scene.Parent==workspace,"EUROPE_VIDEO_CENSUS_SCOPE")
	local exteriors,observations=exteriorRows(active.scene,active.port,Ports[active.port],active.level)
	active.buildings=exteriors
	local observed, counts, included = residentRows(active.scene), {}, {}
	for _, r in observed do counts[r.variant]=(counts[r.variant] or 0)+1 end
	for _, r in observed do
		r.observed=counts[r.variant]
		if active.level==1 or (not portSeen[active.port][r.variant] and not included[r.variant]) then
			included[r.variant]=true; table.insert(active.residents,r)
		elseif active.level~=1 then
			printRow("RECURRENT_OUTFIT",{port=active.port,tier=active.level,role=r.job,secondary=r.secondary,gender=r.gender,
				profile=r.fit,assets=r.assets,observed=r.observed,recordedPreviously=portSeen[active.port][r.variant]==true})
		end
	end
	printRow("WARDROBE_SCOPE",{port=active.port,tier=active.level,actualResidents=#observed,toShow=#active.residents})
	local status=D.portInventory(active.port,active.level,"europe_video")
	local firstLine=status:match("^[^\n]+") or status
	print(firstLine)
	return "EUROPE_VIDEO_CENSUS:"..#active.residents..":"..#active.buildings.." "..firstLine.."\n"..H:JSONEncode(observations)
end
function gallery.exteriors(first,last)
	clear()
	local total=#active.buildings
	if first>total then return "EUROPE_VIDEO_EXTERIORS_END:"..total end
	for i=first,math.min(last,total) do
		local b=active.buildings[i]
		if b.obj:IsDescendantOf(active.scene) and body(b.obj) then
			local center,size=measure(b.obj)
			local anchor=if typeof(b.at)=="Vector3" then Vector3.new(b.at.X,center.Y,b.at.Z) else center
			local depth=math.clamp(math.max(size.X,size.Y,size.Z)*1.1,17,75)
			local bearing=if anchor.Z>0 then -1 else 1
			label(active.name .. " · 건축 외관 " .. active.level .. "단계 · " .. b.name,b.status .. " · 정면 / 출입구")
			look(anchor+Vector3.new(0,math.max(3,size.Y*.16),bearing*depth),anchor,56)
			task.wait(1.25)
			label(active.name .. " · 건축 외관 " .. active.level .. "단계 · " .. b.name,b.status .. " · 측면 / 지붕 / 창호")
			look(anchor+Vector3.new(depth*.68,math.max(6,size.Y*.44),bearing*depth*.80),anchor,56)
			task.wait(1.25)
		else
			issue(active.port .. ":L"..active.level..":DISAPPEARED_EXTERIOR:"..b.name)
		end
	end
	active.exteriorsAt=math.max(active.exteriorsAt,math.min(last,total)+1)
	return "EUROPE_VIDEO_EXTERIORS:"..active.port..":L"..active.level..":"..(active.exteriorsAt-1).."/"..total
end
function gallery.finishPort()
	if rowAt<=#active.residents then issue(active.port..":L"..active.level..":CLOTHES_NOT_RECORDED:"..(#active.residents-rowAt+1));rowAt=#active.residents+1 end
	if active.exteriorsAt<=#active.buildings then issue(active.port..":L"..active.level..":EXTERIORS_NOT_RECORDED:"..(#active.buildings-active.exteriorsAt+1)) end
	return "EUROPE_VIDEO_PORT_STAGE_ATTEMPTED:" .. active.port .. ":L" .. active.level
end
function gallery.finish()
	clear()
	Run:UnbindFromRenderStep("MareEuropeVideo")
	workspace:SetAttribute("ShotCF",cameraOld[4]); workspace:SetAttribute("ShotFov",cameraOld[5])
	workspace:SetAttribute("PortClockHour",previousClock)
	cam.CameraType,cam.CFrame,cam.FieldOfView=cameraOld[1],cameraOld[2],cameraOld[3]
	if gallery.character then
		local m, cf, root, anchored=table.unpack(gallery.character)
		if m.Parent and root.Parent then m:PivotTo(cf); root.Anchored=anchored end
	end
	for g,v in saved do if g.Parent then g.Enabled=v end end
	stageGui:Destroy(); stage:Destroy(); _G.MareEuropeVideo=nil
	printRow("OUTCOME",{review=#issues, issues=issues})
	-- Local failures were recorded after their own subjects; later subjects were not stopped.
	if #issues>0 then error("EUROPE_VIDEO_REVIEW_REQUIRED:"..#issues,0) end
	return "EUROPE_VIDEO_RECORDED_NOT_VISUALLY_REVIEWED"
end
_G.MareEuropeVideo=gallery
return "EUROPE_VIDEO_STAGE_READY"
