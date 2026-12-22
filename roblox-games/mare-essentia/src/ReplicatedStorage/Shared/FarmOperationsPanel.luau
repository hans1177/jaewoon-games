--!nonstrict
-- The existing harbor/guide view supplies only authenticated FarmOperations data.
-- Opening this panel or its guide does not invoke an operation.
local Panel = {}
local AssetIds=require(script.Parent.AssetIds)
local steps = {
	assigned = "농장지기: 이름부터 올리진 않아요. 실습을 시작하고 밭이나 가축을 직접 돌본 기록을 남겨 주세요.",
	growing = "다음 게임 날에 다시 와서 한 번 돌보세요. 조급해도 생물이 자라는 시간을 건너뛸 수는 없어요.",
	tended = "돌봄을 끝냈어요. 수확 가능일에 돌아오면 실습 몫 1개가 농장 장부에 남아요.",
	in_escrow = "농장지기: 장부에 실습 몫이 들었네요. 여기에 반납하면 네 이름으로 농장을 열 수 있어요.",
}
local function phaseNote(data)
	local phase = data.quest.phase
	if data.orchard and phase == "growing" then
		return "관리 시작 후 게임 날 이틀이 지나면 보급품 1개로 한 번 돌볼 수 있어요."
	end
	return steps[phase]
end
local function label(data)
	if data.specialty == "livestock" then return "먹이 주기 (보급품 1개)" end
	return if data.orchard then "과수원 돌보기 (보급품 1개)" else "작물 돌보기 (보급품 1개)"
end

local function workNote(data)
	local work = data.farmWork or data.orchardWork
	if type(work) ~= "table" or type(work.daysLeft) ~= "number" then return nil end
	local livestock = data.specialty == "livestock"
	if work.blocked == "supplies" then
		return if livestock then "먹이를 줄 수 있는 날이에요. 보급품 1개를 준비하세요."
			else "오늘 돌볼 수 있어요. 보급품 1개를 준비하세요."
	end
	if work.blocked == "cargo" then
		return string.format("%s %s개를 거두려면 화물칸을 %s칸 더 비우세요.", tostring(data.productName),
			tostring(work.cargoSpaceNeeded), tostring(work.missingCargo or work.cargoSpaceNeeded))
	end
	if work.daysLeft == 0 then
		if data.canGather and work.supervised then return "실습 수확물은 운영권 제출용 장부에 보관돼요." end
		return nil
	end
	if work.phase == "care" then
		return string.format("%s까지 게임 %d일 · %d일째 보급품 1개가 필요해요.",
			if livestock then "먹이 주기" else "돌봄", work.daysLeft, work.targetDay)
	end
	if work.phase == "ripening" then
		return string.format("%s까지 게임 %d일 · %d일째 거둘 수 있어요.",
			if livestock then "생산물 거두기" else "수확", work.daysLeft, work.targetDay)
	end
	return nil
end

function Panel.guide(data)
	if type(data) ~= "table" or not data.siteId then return nil end
	if data.research and data.research ~= "ready" then
		-- Expose the real prerequisite as info only; this has no ownership or claim CTA.
		return if data.observationCard and data.studyCard and data.notice
			then { title = "농장 지식을 얻는 법", detail = data.notice, readOnly = true } else nil
	end
	if data.actionReady ~= true then return nil end
	local workTiming = workNote(data)
	if workTiming then return { title = "농장 작업 일정", detail = workTiming, readOnly = true } end
	if data.canPermit then return { title = "농장 운영권 의뢰", detail = "현지 농장지기의 실습을 끝내 첫 운영권을 받으세요." } end
	if data.quest and data.quest.siteId == data.siteId then
		return { title = "농장 운영권 의뢰", detail = phaseNote(data) or "현재 농장 장부를 확인하세요." }
	end
	if data.canOpen then return { title = "농장 운영", detail = "운영권을 사용해 현재 농장에 자리를 열 수 있어요." } end
	if data.owned and data.canGather then return { title = "농장 운영", detail = "수확할 때가 됐어요. 실제 화물칸을 확인하세요." } end
	return nil
end

-- The timeline is a read-only projection of the actual server work ledger.
-- The viewport is a static reference of the registered species/plant, not a
-- claim that the plant has visually grown or is ready for harvest.
local function statusPanel(data,visual)
	local Instance,UDim2,UDim,Color3,Enum,CFrame,Vector3=visual.Instance,visual.UDim2,visual.UDim,visual.Color3,visual.Enum,visual.CFrame,visual.Vector3
	local ReplicatedStorage=visual.ReplicatedStorage
	local frame=Instance.new("Frame")
	frame.Name="FarmLiveWorkStatus"
	frame.Size=UDim2.new(1,-6,0,116)
	frame.BackgroundColor3=Color3.fromRGB(47,43,33)
	frame.BorderSizePixel=0
	local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(0,8);corner.Parent=frame
	local stage=math.clamp(math.floor(tonumber(data.visualStage) or 0),0,4)
	local species=if data.specialty=="livestock" then "가축" elseif data.orchard then "과수" else "작물"
	local names=if data.specialty=="livestock" then {"돌봄 시작","먹이 주기","생산 대기","거두기"}
		elseif data.orchard then {"관리 시작","돌봄","열매 숙성","수확"}
		else {"재배 시작","돌봄","성장 대기","수확"}
	local preview
	local key=data.previewAsset
	local kind,asset
	if type(key)=="string" then kind,asset=key:match("^(%a+)/([%w_%-]+)$") end
	if (kind=="Animals" or kind=="Terrain") and asset and AssetIds[key] then
		local root=ReplicatedStorage:FindFirstChild("MareAssets")
		local group=root and root:FindFirstChild(kind)
		local model=group and group:FindFirstChild(asset)
		if model and model:IsA("Model") then
			local copy=model:Clone()
			local box,size=copy:GetBoundingBox()
			local extent=math.max(size.X,size.Y,size.Z)
			if extent>0.01 then
				preview=Instance.new("ViewportFrame")
				preview.Name="FarmRegisteredModelReference"
				preview.BackgroundColor3=Color3.fromRGB(68,62,46)
				preview.BorderSizePixel=0
				preview.Position=UDim2.fromOffset(7,7);preview.Size=UDim2.fromOffset(84,84)
				preview.Ambient=Color3.fromRGB(165,165,160)
				preview.LightColor=Color3.fromRGB(255,243,218)
				preview.Parent=frame
				local world=Instance.new("WorldModel");world.Parent=preview
				for _,piece in copy:GetDescendants() do
					if piece:IsA("BaseScript") or piece:IsA("ProximityPrompt") or piece:IsA("Sound") then piece:Destroy()
					elseif piece:IsA("BasePart") then piece.Anchored=true;piece.CanCollide=false;piece.CanTouch=false;piece.CanQuery=false end
				end
				copy.Parent=world
				local camera=Instance.new("Camera")
				camera.FieldOfView=35
				camera.CFrame=CFrame.lookAt(box.Position+Vector3.new(1.6,1.0,2.1)*extent,box.Position)
				camera.Parent=preview;preview.CurrentCamera=camera
			else copy:Destroy() end
		end
	end
	local left=if preview then 100 else 9
	local function label(name,text,x,y,width,height,color,fontSize)
		local ui=Instance.new("TextLabel")
		ui.Name=name;ui.BackgroundTransparency=1
		ui.Position=UDim2.new(x[1],x[2],0,y);ui.Size=UDim2.new(width[1],width[2],0,height)
		ui.Text=text;ui.TextColor3=color;ui.Font=Enum.Font.GothamMedium;ui.TextSize=fontSize
		ui.TextXAlignment=Enum.TextXAlignment.Left;ui.TextYAlignment=Enum.TextYAlignment.Center
		ui.TextTruncate=Enum.TextTruncate.AtEnd;ui.Parent=frame
		return ui
	end
	local head=if data.canReport then "실습 수확물 제출 대기" elseif stage==0 then "새 작업 시작 전" elseif stage==4 then names[4].." 대기" else names[stage]
	label("CurrentFarmStatus",head,{0,left},5,{1,-left-8},22,Color3.fromRGB(246,223,157),16)
	local day=tonumber(data.farmDay)
	local quantity=tonumber(data.expectedYield)
	label("FarmDayAndYield",(if day then "게임 "..day.."일째" else "")..(if quantity then " · 예정 "..quantity.."개" else ""),{0,left},27,{1,-left-8},21,Color3.fromRGB(207,201,182),13)
	local rail=Instance.new("Frame")
	rail.Name="FarmWorkTimeline";rail.BackgroundTransparency=1
	rail.Position=UDim2.fromOffset(left,55);rail.Size=UDim2.new(1,-left-8,0,42);rail.Parent=frame
	for i,name in ipairs(names) do
		local cell=Instance.new("Frame")
		cell.Name="FarmStep"..i;cell.BackgroundTransparency=1;cell.Position=UDim2.new((i-1)/4,2,0,0);cell.Size=UDim2.new(1/4,-4,1,0)
		cell.Parent=rail
		local progress=Instance.new("Frame");progress.Name="StepState"
		progress.BackgroundColor3=if i<stage then Color3.fromRGB(88,146,99) elseif i==stage then Color3.fromRGB(216,170,72) else Color3.fromRGB(95,90,73)
		progress.BorderSizePixel=0;progress.Size=UDim2.new(1,0,0,6);progress.Parent=cell
		local cap=Instance.new("TextLabel");cap.BackgroundTransparency=1;cap.Position=UDim2.fromOffset(0,8);cap.Size=UDim2.new(1,0,0,36)
		cap.Text=name;cap.TextWrapped=true;cap.Font=Enum.Font.GothamMedium;cap.TextSize=11
		cap.TextColor3=Color3.fromRGB(218,212,192);cap.Parent=cell
	end
	label("FarmVisualNote",if preview then "등록 원본 · 정적 외형 참고" else species.." 외형 미표시 · 장부 기준",{0,9},96,{1,-18},16,Color3.fromRGB(182,176,155),11)
	return frame
end

function Panel.render(parent, data, ui)
	if type(data) ~= "table" then return end
	if not data.name then
		if data.notice and data.quest then
			ui.add(function() return ui.row(parent, data.quest.title, data.notice .. " 지정 농장: " .. data.quest.siteName, {}, 78) end)
		end
		return
	end
	local title = if data.quest and data.quest.siteId == data.siteId then data.quest.title else data.name
	if data.visualStage~=nil and ui.visual then ui.add(function() return statusPanel(data,ui.visual) end) end
	local text = {}
	-- The current real task comes first; storage and progression counts remain secondary.
	local actionText
	if data.actionReady then
		if data.canReport then actionText="실습 몫 제출"
		elseif data.canGather then actionText=if data.specialty=="livestock" then "생산물 거두기" else "수확"
		elseif data.canTend then actionText=label(data)
		elseif data.canPlant then actionText=if data.specialty=="livestock" then "돌봄 시작" elseif data.orchard then "과수원 관리 시작" else "재배 시작"
		elseif data.canOpen then actionText="농장 열기"
		elseif data.canPermit then actionText="운영권 실습" end
	end
	if actionText then table.insert(text,"지금 할 일 · "..actionText) end
	local workTiming = workNote(data)
	if workTiming then table.insert(text, workTiming) end
	table.insert(text,data.name .. " · " .. tostring(data.specialtyName) .. " · " .. tostring(data.productName))
	table.insert(text,string.format("운영 자리 %d/%d · 농장 경험 %d", data.count, data.unlocked, data.xp))
	if data.nextXp then table.insert(text, "다음 자리 필요 경험 " .. tostring(data.nextXp)) end
	if data.quest then
		if data.quest.siteId == data.siteId and not workTiming and phaseNote(data) then table.insert(text, phaseNote(data))
		elseif data.quest.siteId ~= data.siteId then table.insert(text, "실습 농장: " .. data.quest.siteName) end
	end
	if data.notice then table.insert(text, data.notice) end
	if data.readyDay and not data.canGather and not workTiming then table.insert(text, "수확 가능 게임 날: " .. tostring(data.readyDay)) end
	local options = {}
	local function add(enabled, action, word)
		if enabled ~= true then return end
		table.insert(options, { text = word, color = ui.gold, onClick = function()
			-- Renderer never supplies yield, inventory balance, world date or crop identity.
			ui.submit(action, data.revision, data.siteId)
		end })
	end
	if data.actionReady == true then
		add(data.canPermit, "FarmPermitStart", "운영권 실습 맡기")
		add(data.canOpen, "FarmOpen", "이 농장 열기")
		add(data.canPlant, "FarmStartBatch", if data.specialty == "livestock" then "돌봄 시작" elseif data.orchard then "기존 과수원 관리 시작" else "재배 시작")
		add(data.canTend, "FarmTend", label(data))
		add(data.canGather, "FarmHarvest", if data.specialty == "livestock" then "생산물 거두기" else "수확")
		add(data.canReport, "FarmPermitReport", "실습 몫 제출")
	end
	ui.add(function() return ui.row(parent, title, table.concat(text, "\n"), options, 56 + #text * 21) end)
end

return Panel
