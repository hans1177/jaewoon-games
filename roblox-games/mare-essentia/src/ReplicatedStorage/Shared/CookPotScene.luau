--!nonstrict
-- UI only: TavernCook retains all ingredient, XP and receipt rules.
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("ReplicatedStorage")
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))
local SuccessFx = require(script.Parent:WaitForChild("LifeSuccessFx"))
local M = {}
local COLORS = {
	bg=Color3.fromRGB(34,26,20), panel=Color3.fromRGB(51,40,29),
	gold=Color3.fromRGB(205,159,79), pale=Color3.fromRGB(255,242,218),
	green=Color3.fromRGB(80,160,90), red=Color3.fromRGB(180,75,45),
}
local function create(class, parent, props)
	local x=Instance.new(class)
	for k,v in pairs(props) do x[k]=v end
	x.Parent=parent
	return x
end
local function corner(x,n)
	create("UICorner",x,{CornerRadius=UDim.new(0,n or 8)})
end
function M.run(opts)
	assert(opts.playerGui and type(opts.onFinish)=="function","CookPotScene: invalid options")
	local items=opts.ingredients
	assert(type(items)=="table" and #items>0,"CookPotScene: missing recipe ingredients")
	assert(not opts.playerGui:FindFirstChild("CookPotScene"),"CookPotScene: already open")
	for _,it in ipairs(items) do assert(type(it.id)=="string" and type(it.name)=="string","CookPotScene: invalid ingredient") end
	local gui=create("ScreenGui",opts.playerGui,{
		Name="CookPotScene",ResetOnSpawn=false,DisplayOrder=70,IgnoreGuiInset=false,
	})
	local root=create("Frame",gui,{Size=UDim2.fromScale(1,1),BackgroundColor3=COLORS.bg,BorderSizePixel=0})
	local imageId=AssetIds["CardArt/event_cook_voyage"]
	if imageId then
		create("ImageLabel",root,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Image="rbxassetid://"..tostring(imageId),
			ScaleType=Enum.ScaleType.Crop,ImageTransparency=0.38})
	end
	local function label(parent,txt,pos,size,fs)
		return create("TextLabel",parent,{Text=txt,Position=pos,Size=size,BackgroundTransparency=1,
			TextColor3=COLORS.pale,TextWrapped=true,Font=Enum.Font.GothamBold,TextSize=fs or 17,TextStrokeTransparency=0.65})
	end
	local function button(parent,txt,pos,size,col)
		local b=create("TextButton",parent,{Text=txt,Position=pos,Size=size,BackgroundColor3=col or COLORS.panel,
			TextColor3=COLORS.pale,TextWrapped=true,Font=Enum.Font.GothamBold,TextSize=16,AutoButtonColor=true,BorderSizePixel=0})
		corner(b)
		return b
	end
	local title=label(root,tostring(opts.dishName or "한 그릇"),UDim2.new(0,8,0,5),UDim2.new(1,-118,0,34),20)
	title.TextXAlignment=Enum.TextXAlignment.Left
	local quit=button(root,"그만두기",UDim2.new(1,-102,0,5),UDim2.fromOffset(94,38),COLORS.panel)
	local guide=label(root,"",UDim2.new(0,10,0,49),UDim2.new(1,-20,0,52),16)
	local stage=create("Frame",root,{Position=UDim2.new(0,10,0,103),Size=UDim2.new(1,-20,1,-113),BackgroundTransparency=1})
	local status=label(stage,"",UDim2.new(0,0,1,-36),UDim2.new(1,0,0,36),15)
	local panel=create("Frame",stage,{Size=UDim2.new(1,0,1,-42),BackgroundTransparency=0.18,BackgroundColor3=COLORS.panel,BorderSizePixel=0})
	corner(panel,10)
	local view=create("ViewportFrame",panel,{Position=UDim2.new(0.25,0,0.06,0),Size=UDim2.new(0.5,0,0.43,0),BackgroundTransparency=1,
		Ambient=Color3.fromRGB(145,123,107),LightColor=Color3.fromRGB(255,219,172),LightDirection=Vector3.new(-0.3,-1,-0.4)})
	-- Never substitute primitive pots/food. Only use the existing approved model registry shelf.
	local assets=RS:FindFirstChild("MareAssets")
	local life=assets and assets:FindFirstChild("Life")
	local source=life and (life:FindFirstChild("cooking_pot_hearth") or life:FindFirstChild("iron_cauldron"))
	if not (source and source:IsA("Model") and source:FindFirstChildWhichIsA("MeshPart",true)) then
		view.Visible=false
		-- Existing approved cooking scene art remains visible behind the controls.
		panel.BackgroundTransparency=0.38
	else
		local loaded=pcall(function()
		local world=create("WorldModel",view,{})
		local model=source:Clone()
		for _,d in model:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false
			elseif d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		model.Parent=world
		local cf,size=model:GetBoundingBox()
		local distance=math.max(size.X,size.Y,size.Z,0.5)*1.9
		local camera=create("Camera",view,{FieldOfView=48,CFrame=CFrame.lookAt(cf.Position+Vector3.new(distance*0.65,distance*0.65,distance),cf.Position)})
		view.CurrentCamera=camera
		end)
		if not loaded then
			view:ClearAllChildren()
			view.Visible=false
			panel.BackgroundTransparency=0.38
		end
	end
	local controls=create("Frame",panel,{Position=UDim2.fromScale(0,0.51),Size=UDim2.fromScale(1,0.49),BackgroundTransparency=1})
	local finished=false
	local connections, stageConnections={},{}
	local function connect(signal,fn,localStage)
		local c=signal:Connect(fn)
		table.insert(if localStage then stageConnections else connections,c)
		return c
	end
	local function disconnectAll(list)
		for _,c in ipairs(list) do c:Disconnect() end
		table.clear(list)
	end
	local function resetStage()
		disconnectAll(stageConnections)
		for _,d in controls:GetChildren() do d:Destroy() end
		status.Text=""
	end
	local function sfx(name,volume)
		if opts.Sfx then pcall(opts.Sfx.play,name,volume) end
	end
	local function finish(success,stars,external)
		if finished then return end
		finished=true
		disconnectAll(stageConnections)
		disconnectAll(connections)
		if not external then gui:Destroy() end
		-- Callback exactly once, including an external UI destruction.
		task.defer(opts.onFinish,success,stars)
	end
	connect(gui.Destroying,function() finish(false,0,true) end)
	connect(gui.AncestryChanged,function(_,parent) if not parent then finish(false,0,true) end end)
	connect(quit.Activated,function() finish(false,0,false) end)
	local player=game:GetService("Players").LocalPlayer
	if player then connect(player.CharacterAdded,function() finish(false,0,false) end) end
	local mistakes,burnPeak=0,0
	local function plate()
		if finished then return end
		resetStage()
		guide.Text="3/3 · 불을 끄고 그릇에 담으세요."
		local b=button(controls,"그릇에 담기",UDim2.new(0.15,0,0.2,0),UDim2.new(0.7,0,0.6,0),COLORS.green)
		connect(b.Activated,function()
			if finished then return end
			local stars=math.clamp(3-mistakes-(if burnPeak>1 then 1 else 0),1,3)
			sfx("sfx_card_place",0.5)
			-- [성공 연출 2026-12-24 오너 "생활 미니겜 시각 재미·중독성"] 별점 카드(표시만)
			pcall(SuccessFx.summary, gui.Parent, "요리 완성! " .. string.rep("★", stars) .. string.rep("☆", 3 - stars),
				{ if stars == 3 then "완벽한 불 조절!" elseif stars == 2 then "조금 아쉬운 맛" else "탄 냄새가 난다…", "실수 " .. mistakes .. "번" }, 3)
			finish(true,stars,false)
		end,true)
	end
	local function heatStage()
		if finished then return end
		resetStage()
		guide.Text="2/3 · 불을 초록 구간에 유지하고 솥 위를 저으세요."
		local heatBar=create("Frame",panel,{Position=UDim2.new(0.10,0,0.05,0),Size=UDim2.new(0.8,0,0,22),BackgroundColor3=COLORS.bg,BorderSizePixel=0})
		create("Frame",heatBar,{Position=UDim2.fromScale(0.42,0),Size=UDim2.fromScale(0.28,1),BackgroundColor3=COLORS.green,BorderSizePixel=0})
		local mark=create("Frame",heatBar,{Size=UDim2.new(0,5,1,0),BackgroundColor3=COLORS.pale,BorderSizePixel=0})
		local progBg=create("Frame",controls,{Position=UDim2.new(0.1,0,0,4),Size=UDim2.new(0.8,0,0,12),BackgroundColor3=COLORS.bg,BorderSizePixel=0})
		local prog=create("Frame",progBg,{Size=UDim2.fromScale(0,1),BackgroundColor3=COLORS.gold,BorderSizePixel=0})
		local heatB=button(controls,"불 키우기",UDim2.new(0.03,0,0.33,0),UDim2.new(0.45,0,0.57,0),COLORS.red)
		local stirB=button(controls,"저어 주기",UDim2.new(0.52,0,0.33,0),UDim2.new(0.45,0,0.57,0),COLORS.panel)
		local pad=create("TextButton",panel,{Text="",Position=UDim2.new(0.25,0,0.10,0),Size=UDim2.new(0.5,0,0.39,0),BackgroundTransparency=1,ZIndex=3})
		local heat,stir,cooked,burn,elapsed=0.35,0,0,0,0
		local heatInput,dragInput,lastAngle=nil,nil,nil
		local function isPointer(io)
			return io.UserInputType==Enum.UserInputType.Touch or io.UserInputType==Enum.UserInputType.MouseButton1
		end
		connect(heatB.InputBegan,function(io)
			if isPointer(io) and not heatInput then
				heatInput=io
				heat=math.min(1,heat+0.09) -- single-finger tap works as well as hold
			end
		end,true)
		connect(pad.InputBegan,function(io)
			if isPointer(io) and not dragInput then dragInput=io; lastAngle=nil end
		end,true)
		connect(UIS.InputChanged,function(io)
			if not dragInput then return end
			if dragInput.UserInputType==Enum.UserInputType.Touch then
				if io~=dragInput then return end
			elseif io.UserInputType~=Enum.UserInputType.MouseMovement then return end
			local p=Vector2.new(io.Position.X,io.Position.Y)
			local upper, size = pad.AbsolutePosition, pad.AbsoluteSize
			if p.X < upper.X or p.Y < upper.Y or p.X > upper.X+size.X or p.Y > upper.Y+size.Y then
				dragInput=nil; lastAngle=nil; return
			end
			local center=upper+size/2
			local v=p-center
			if v.Magnitude<10 then lastAngle=nil; return end
			local a=math.atan2(v.Y,v.X)
			if lastAngle then
				local d=(a-lastAngle+math.pi)%(2*math.pi)-math.pi
				stir=math.min(1,stir+math.abs(d)*0.15)
			end
			lastAngle=a
		end,true)
		connect(UIS.InputEnded,function(io)
			local function ended(started)
				return started and (io==started or (started.UserInputType==Enum.UserInputType.MouseButton1 and io.UserInputType==Enum.UserInputType.MouseButton1))
			end
			if ended(heatInput) then heatInput=nil end
			if ended(dragInput) then dragInput=nil; lastAngle=nil end
		end,true)
		connect(UIS.WindowFocusReleased,function() heatInput=nil; dragInput=nil; lastAngle=nil end,true)
		connect(stirB.Activated,function() stir=math.min(1,stir+0.45) end,true)
		connect(RunService.RenderStepped,function(dt)
			if finished then return end
			dt=math.min(dt,0.1)
			elapsed+=dt
			heat=math.clamp(heat+(if heatInput then 0.32 else -0.13)*dt,0,1)
			stir=math.max(0,stir-0.14*dt)
			local good=heat>=0.42 and heat<=0.70
			if good and stir>0.15 then cooked=math.min(1,cooked+dt/14) end
			if heat>0.85 or (heat>0.42 and stir<=0) then burn+=dt else burn=math.max(0,burn-dt*0.5) end
			burnPeak=math.max(burnPeak,burn)
			mark.Position=UDim2.new(heat,-2,0,0)
			prog.Size=UDim2.fromScale(cooked,1)
			status.Text=if heat>0.85 then "너무 뜨거워요. 불을 줄여 주세요." elseif heat<0.42 then "불 키우기" elseif stir<0.15 then "저어 주기" else string.format("조리 %d%%",math.floor(cooked*100))
			if burn>=4 or elapsed>=90 then finish(false,0,false)
			elseif cooked>=1 then heatBar:Destroy(); pad:Destroy(); plate() end
		end,true)
	end
	guide.Text="1/3 · 레시피 순서대로 재료를 넣으세요."
	local n=1
	local shuffled=table.clone(items)
	for i=#shuffled,2,-1 do local j=math.random(i); shuffled[i],shuffled[j]=shuffled[j],shuffled[i] end
	local function updateRecipe()
		local names={}
		for i,it in ipairs(items) do names[i]=(if i<n then "[완료] " elseif i==n then "[다음] " else "")..it.name end
		status.Text=table.concat(names," / ")
	end
	for i,it in ipairs(shuffled) do
		local col=(i-1)%3
		local row=math.floor((i-1)/3)
		local columns=math.min(#shuffled,3)
		local rows=math.ceil(#shuffled/3)
		local b=button(controls,it.name,UDim2.new(col/columns,4,row/rows,3),UDim2.new(1/columns,-8,1/rows,-6),COLORS.panel)
		connect(b.Activated,function()
			if finished or not b.Visible then return end
			if items[n] and items[n].id==it.id then
				b.Visible=false
				n+=1
				sfx("sfx_cargo_drop",0.5)
				updateRecipe()
				if n>#items then heatStage() end
			else
				mistakes+=1
				sfx("sfx_error",0.4)
				if items[n] then status.Text=items[n].name.." 먼저 넣으세요." end
			end
		end,true)
	end
	updateRecipe()
	return gui
end
return M
