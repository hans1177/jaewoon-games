--!nonstrict
-- Presentation only. Kitchen inventory, XP and quest rewards remain server-owned.
local S = {}
local lines = {
	amsterdam = "치즈가 먼저 느껴지는데, 우유 덕에 끝맛이 부드럽네.",
	busan = "새벽부터 짐만 날랐는데, 이 죽 한 술에 속이 좀 풀리네.",
	nagasaki = "짭짤한 생선이 밥하고 딱 맞네. 배에서도 먹기 좋겠어.",
	london = "생선 국물이 따뜻해서 좋네. 빵 끝까지 찍어 먹어야겠어.",
	lisbon = "첫입은 짭짤한데 씹으니 올리브 향이 올라오네.",
	venice = "맑아 보여도 생선 맛이 진하군. 국물부터 한 술 더 주겠어?",
	istanbul = "뚜껑을 여니 향이 먼저 오네. 사프란 향이 밥알에 배었어.",
	rouen = "사과 향이 나네. 밭에서 돌아온 저녁에 딱이야.",
	copenhagen = "따뜻하네. 바닷바람 맞은 속이 좀 풀렸어.",
	gothenburg = "생선 맛이 살아 있네. 치즈도 과하지 않아.",
	stockholm = "섬에서 돌아온 날 먹기 좋은 따뜻한 그릇이군.",
	zanzibar = "정향 향이 금세 느껴져. 생선도 잘 어울리네.",
	calicut = "후추 향이 살아 있네. 따뜻한 밥과 먹으니 좋군.",
	veracruz = "쓴맛과 단맛이 함께 남네. 작은 잔이면 충분하겠어.",
	havana = "소금 간이 딱이야. 오늘 잡은 생선 맛이군.",
	canton = "차 향이 은은해. 따뜻한 한 그릇이 잘 넘어가는군.",
	seville = "후추가 향긋하네. 기름과 생선 맛도 살아 있어.",
	osaka = "쌀과 생선이 따뜻해. 시장 일 끝에 먹기 좋겠군.",
	cadiz="향이 진하네. 달기만 하지 않고 열매 맛이 나.",
	marseille="기름맛 뒤로 오렌지 향이 남는군.",
	genoa="산뜻하군. 정원에 다녀온 기분이야.",
	mombasa="코코넛의 부드러운 맛이 생선과 잘 어울리네.",
	edo="밥알 사이로 생선 맛이 스며 있군.",
	incheon="바람 맞은 속이 다 풀리는구나.",
	cochin="후추 향 뒤로 코코넛 맛이 부드럽게 남네.",
	charleston="따뜻한 쌀과 생선 덕분에 힘이 나겠어.",
}

function S.receipt(before, after, action, expectedRevision)
	if type(before) ~= "table" or type(after) ~= "table" or not lines[before.portId]
		or before.portId ~= after.portId or type(before.revision) ~= "number"
		or before.revision ~= expectedRevision or after.revision ~= before.revision + 1 then return nil end
	if action == "TavernCook" and (before.phase == "guest_cook" or before.phase == "running")
		and (after.phase == "guest_serve" or (before.phase == "running" and after.phase == "running"
			and type(before.prepared) == "number" and after.prepared == before.prepared + 1)) then
		return if before.phase == "guest_cook" then "new" else "prepared"
	end
	if action == "TavernServeGuest" and before.phase == "guest_serve"
		and (after.phase == "regional_done" or after.phase == "permit_claim") then return "taste" end
	return nil
end

local function food(state)
	local p, phase = state.portId, state.phase
	if not lines[p] then return false end
	return phase == "guest_serve" or phase == "regional_done" or phase == "permit_claim"
		or (p == "amsterdam" and phase == "open") or (phase == "running" and (state.prepared or 0)>0)
end

function S.build(state, event, options)
	local I,V,C,F = options.Instance,options.Vector3,options.Color3,options.CFrame
	local UDim2,UDim,Enum,TweenInfo = options.UDim2,options.UDim,options.Enum,options.TweenInfo
	local frame = I.new("Frame")
	frame.Name = "TavernKitchenScene"
	frame.Size = UDim2.new(1,-6,0,206)
	frame.BackgroundColor3 = C.fromRGB(40,30,24)
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	local viewport = I.new("ViewportFrame")
	viewport.Name = "TavernKitchenTable"
	viewport.Size = UDim2.fromScale(1,1)
	viewport.BackgroundColor3 = C.fromRGB(47,34,28)
	viewport.Ambient = C.fromRGB(154,142,134)
	viewport.LightColor = C.fromRGB(255,235,204)
	viewport.LightDirection = V.new(-1,-1,-0.5)
	viewport.Parent = frame
	local world = I.new("WorldModel")
	world.Parent = viewport
	local camera = I.new("Camera")
	camera.FieldOfView = 34
	camera.CFrame = F.lookAt(V.new(4.8,4.6,11.5), V.new(0,2.9,0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local function part(name, size, at, color, shape)
		local p = I.new("Part")
		p.Name,p.Size,p.Color,p.Anchored = name,size,color,true
		p.CanCollide,p.CanTouch,p.CanQuery = false,false,false
		if shape then
			p.Shape = shape
		end
		p.CFrame = F.new(at)
		if shape == Enum.PartType.Cylinder then p.CFrame *= F.Angles(0,0,math.pi/2) end
		p.Parent = world
		return p
	end
	local wood, clay = C.fromRGB(103,62,41),C.fromRGB(167,122,77)
	part("Table",V.new(5.8,.24,2.4),V.new(0,2.12,0),wood)
	part("Apron",V.new(5.55,.36,2.16),V.new(0,1.87,0),wood:Lerp(clay,.13))
	for _,x in {-2.44,2.44} do
		for _,z in {-.89,.89} do part("Leg",V.new(.23,1.8,.23),V.new(x,.95,z),wood) end
	end

	local guest, guestName
	if options.resident then
		local ok, copy = pcall(function() return options.resident:Clone() end)
		if ok and copy then
			local bits = copy:GetDescendants()
			if #bits > 220 then copy:Destroy() else
				for _,v in bits do
					if v:IsA("BaseScript") or v:IsA("ClickDetector") or v:IsA("ProximityPrompt")
						or v:IsA("BillboardGui") or v:IsA("SurfaceGui") or v:IsA("Sound")
						or v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then v:Destroy()
					elseif v:IsA("Humanoid") then v.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					elseif v:IsA("BasePart") then
						v.Anchored,v.CanCollide,v.CanTouch,v.CanQuery = true,false,false,false
					end
				end
				local box,size = copy:GetBoundingBox()
				if size.Y > 1.2 and size.Y < 12 then
					copy:ScaleTo(copy:GetScale() * 3.5/size.Y)
					box,size = copy:GetBoundingBox()
					local pivot = copy:GetPivot()
					copy:PivotTo(F.new(-1.15,size.Y*.5,-1.95) * F.Angles(0,math.rad(13),0) * box:ToObjectSpace(pivot))
					copy.Name = "ExistingResidentGuest"
					copy.Parent = world
					guest = copy
					guestName = options.resident:GetAttribute("ResidentName")
				else copy:Destroy() end
			end
		end
	end
	if food(state) then
		local disk = Enum.PartType.Cylinder
		local ball = Enum.PartType.Ball
		local x,z = .69,.29
		local isRice = state.portId == "nagasaki" or state.portId == "istanbul" or state.portId=="zanzibar" or state.portId=="calicut"
			or table.find({"edo","incheon","cochin","charleston","mombasa"},state.portId)~=nil
		local fruitDish=table.find({"cadiz","marseille","genoa"},state.portId)~=nil
		local shallow = fruitDish or isRice or state.portId == "lisbon" or state.portId=="havana" or state.portId=="seville"
		local col = if fruitDish then C.fromRGB(230,141,46)
			elseif state.portId=="mombasa" or state.portId=="cochin" then C.fromRGB(228,216,185)
			elseif state.portId == "istanbul" then C.fromRGB(231,176,74)
			elseif state.portId == "veracruz" then C.fromRGB(115,69,43)
			elseif state.portId == "amsterdam" or state.portId=="rouen" then C.fromRGB(236,200,119)
			elseif state.portId == "busan" or state.portId == "nagasaki" then C.fromRGB(232,216,172)
			else C.fromRGB(209,162,105)
		part("Ceramic",V.new(.17,1.90,1.90),V.new(x,2.34,z),clay,disk)
		part("Glaze",V.new(.08,1.70,1.70),V.new(x,2.45,z),C.fromRGB(239,216,167),disk)
		part("PreparedDish",if shallow then V.new(1.52,.29,1.43) else V.new(.06,1.45,1.45),
			V.new(x,if shallow then 2.58 else 2.52,z),col,if shallow then ball else disk)
		-- Keep the plated dish illustration separate from the actual ingredient model.
		if fruitDish or state.portId=="mombasa" or state.portId=="cochin" then
			local cargo=options.ReplicatedStorage and options.ReplicatedStorage:FindFirstChild("MareAssets")
			cargo=cargo and cargo:FindFirstChild("Cargo")
			local modelName=if fruitDish then "orange" else "coconut-half"
			local source=cargo and cargo:FindFirstChild(modelName)
			if source and source:IsA("Model") then
				local item=source:Clone()
				for _,piece in item:GetDescendants() do
					if piece:IsA("BaseScript") or piece:IsA("ProximityPrompt") or piece:IsA("Sound") then piece:Destroy()
					elseif piece:IsA("BasePart") then piece.Anchored=true;piece.CanCollide=false;piece.CanTouch=false;piece.CanQuery=false end
				end
				local box,size=item:GetBoundingBox()
				local width=math.max(size.X,size.Y,size.Z)
				if width>0.001 then
					item:ScaleTo(item:GetScale()*.72/width)
					box,size=item:GetBoundingBox()
					item:PivotTo(F.new(1.86,2.24+size.Y*.5,.15)*box:ToObjectSpace(item:GetPivot()))
					item.Name="LocalHarvestIngredient";item.Parent=world
				else item:Destroy() end
			end
		end
		for i=1,6 do
			local rad = math.pi*i/3
			local foodColor = if fruitDish then C.fromRGB(246,181,66)
				elseif state.portId == "amsterdam" then C.fromRGB(255,227,146)
				elseif state.portId == "istanbul" or state.portId == "busan" then C.fromRGB(103,123,71)
				else C.fromRGB(147,100,68)
			part("Ingredient",V.new(.18,.06,.12),V.new(x+math.cos(rad)*.47,if shallow then 2.69 else 2.58,z+math.sin(rad)*.47),foodColor,ball)
		end
	end

	local function caption(text,y,h,colour)
		local label = I.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position=UDim2.new(0,12,y,if y==1 then -h-8 else 8)
		label.Size=UDim2.new(1,-24,0,h)
		label.Font, label.TextSize = Enum.Font.GothamMedium, 16
		label.TextColor3, label.TextStrokeTransparency = colour,.7
		label.TextWrapped, label.TextXAlignment = true, Enum.TextXAlignment.Left
		label.Text = text
		label.Parent = frame
	end
	if event == "new" then caption("새 메뉴 완성 · "..state.dishName,0,24,C.fromRGB(255,219,150)) end
	if event == "taste" and lines[state.portId] then
		local name = if type(guestName)=="string" and #guestName>0 then guestName else "첫 손님"
		caption(name.."  “"..lines[state.portId].."”",1,43,C.fromRGB(255,238,211))
	end
	if (event == "new" or event == "prepared") and food(state) and state.portId~="genoa" and not options.reduced then
		for i=1,3 do
			local p = I.new("Frame")
			p.Name = "DishSteam"
			p.Size = UDim2.fromOffset(6+2*i,16)
			p.Position = UDim2.fromScale(.51+.027*i,.54-i*.026)
			p.BackgroundColor3 = C.fromRGB(255,236,218)
			p.BackgroundTransparency = .38
			p.BorderSizePixel = 0
			local rounded=I.new("UICorner")
			rounded.CornerRadius=UDim.new(1,0)
			rounded.Parent=p
			p.Parent=frame
			options.tweens:Create(p,TweenInfo.new(.66+i*.14,Enum.EasingStyle.Sine,Enum.EasingDirection.Out),
				{Position=UDim2.fromScale(.50+.030*i,.33-i*.033), BackgroundTransparency=1, Size=UDim2.fromOffset(13+3*i,23)}):Play()
		end
	end
	if guest and event == "taste" and not options.reduced then
		local start = guest:GetPivot()
		guest:PivotTo(start * F.Angles(math.rad(7),0,0))
		options.delay(.32,function()
			if guest.Parent and frame:IsDescendantOf(options.workspaceOwner) then guest:PivotTo(start) end
		end)
	end
	return frame
end
return table.freeze(S)
