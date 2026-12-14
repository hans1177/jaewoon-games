--!nonstrict
-- 등록된 동료 원화를 읽기 전용 상세 카드로 보여 준다. 여는 동작은 영입이나 편성을 바꾸지 않는다.
local Detail = {}
local PERKS = {
	{ key="speedMult", section="sea", name="항해 속도", when="항해 중 적용" },
	{ key="cannonMult", section="sea", name="포격 위력", when="해상 포격에 적용" },
	{ key="healMult", section="sea", name="질병·사기 하락 감소", when="항해 중 해당 손실 발생 시" },
	{ key="sellBonus", section="trade", name="판매 비율", when="교역품을 판매할 때 적용" },
	{ key="discoverBonus", section="explore", name="발견 확률", fields="discoverFields", when="해당 분야 조사에 적용" },
	{ key="coinMult", section="explore", name="도감 등록 코인", fields="coinFields", when="해당 분야 지식을 새로 등록할 때 적용" },
}
local JOB_CONDITIONS = {
	bash = "가까운 적을 상대할 때",
	rally = "강화가 꺼져 있고, 연타가 이어지거나 약해진 적이 있을 때",
	volley = "사거리 안에 적이 셋 이상일 때 자동으로 선택",
	snipe = "사거리 안에 적이 있을 때 · 약해진 적이나 공격 예고 우선",
	heal = "선장 체력이 75% 이하일 때",
	armor = "보호막이 없고 적의 공격 예고 또는 가까운 적이 둘 이상일 때",
	read = "주변에 일반 적이 있을 때",
	luck = "기력이 40% 미만이거나 체력이 65% 미만일 때",
}
local ORDER = {{id="sea",title="해상·항해"},{id="trade",title="교역"},{id="land",title="지상전"},{id="explore",title="탐험·연구"}}

local function present(s)
	return type(s)=="string" and #s>0
end

local function percent(n)
	return string.format("+%.1f%%",n*100):gsub("%.0%%","%%")
end

local function row(out, title, value, condition)
	if present(title) then table.insert(out,{title=title,value=value,condition=condition}) end
end

function Detail.describe(c, ctx)
	local def=ctx.Specialties.CompanionById[c.id]
	if not def then return nil end
	local standing=c.standingPassive
	local scale=if c.joined and standing and type(standing.fit)=="number" and type(standing.affinity)=="number"
		then standing.fit*standing.affinity else 1
	local sections={ sea={}, trade={}, land={}, explore={} }
	local function fieldNames(ids)
		local names={}
		for _, id in ids or {} do
			local f=ctx.Fields.ById[id]
			if f and present(f.name) then table.insert(names,f.name) end
		end
		return table.concat(names,"·")
	end
	for _, s in PERKS do
		local n=def.perk[s.key]
		if type(n)=="number" and n>0 then
			local fields=s.fields and fieldNames(def.perk[s.fields]) or ""
			local condition=if fields~="" then fields .. " · " .. s.when else s.when
			row(sections[s.section],s.name,percent(n*scale),condition)
		end
	end
	local d=c.navalDuty
	if d and present(d.name) and present(d.effect) and type(d.rate)=="number" and d.rate>0 then
		local station=ctx.Specialties.StationById[d.station]
		local assigned=if d.active then "추천 직책 배치 중" elseif station then station.name.." 배치 시" else nil
		local cond=if present(d.condition) and assigned then d.condition.." · "..assigned else (d.condition or assigned)
		row(sections.sea,d.name,percent(d.rate),d.effect..(if cond then " · "..cond else ""))
	end
	local role=if present(c.role) then c.role else "동료" -- FieldScene과 같은 분류 입력, 화면의 실제 직함과 별도.
	local jobs=ctx.JobSkills
	local category=if jobs.Categories[role] then role else jobs.categoryOf(role)
	local cat=jobs.Categories[category]
	for _, id in (cat and cat.skills) or {} do
		local sk=jobs.Skills[id]
		if sk then row(sections.land,sk.name,nil,sk.summary .. (if JOB_CONDITIONS[id] then " · "..JOB_CONDITIONS[id] else "")) end
	end
	local disciplines={}
	for _, id in c.disciplines or {} do
		local discipline=ctx.KnowledgeTree.DisciplineById[id]
		if discipline then table.insert(disciplines,discipline.name) end
	end
	if #disciplines>0 then
		row(sections.explore,"연구 보조",nil,table.concat(disciplines,"·") .. " 분야 연구와 공동 발표에서 승선 동료가 지원")
	end
	local current=ctx.fieldOrder
	local landState=if not c.joined then "영입 후 탐험 편성에 들면 사용" elseif current and current<=2 then "현재 탐험 지원 편성" else "현재 탐험 편성 밖"
	local landHint=landState.." · 앞선 승선 동료 2명 · 적중·방어로 지원 게이지 35 이상일 때 자동 판단"
	local out={
		name=c.name, role=if present(c.occupation) then c.occupation elseif present(c.role) then c.role elseif present(def.scholarId) then (if disciplines[1] then disciplines[1].." 연구자" else "학자") else nil,
		joined=c.joined==true, locked=not c.joined and present(c.blocked),
		blocked=if not c.joined then c.blocked else nil, fee=if not c.joined then c.fee else nil,
		seat=c.bestSeat, rankName=c.rankName, meetingRegionName=c.meetingRegionName, meetingPort=c.meetingPort, sections={},
	}
	for _, spec in ORDER do
		local items=sections[spec.id]
		if #items>0 then
			table.insert(out.sections,{ id=spec.id,title=spec.title,rows=items,note=if spec.id=="land" then landHint else nil })
		end
	end
	return out
end

function Detail.mount(layer, opts, runtime)
	-- The shared module also loads in standalone Luau. Use the host's Roblox constructors.
	local Instance, Color3, Enum = runtime.Instance, runtime.Color3, runtime.Enum
	local UDim, UDim2, Vector2, task = runtime.UDim, runtime.UDim2, runtime.Vector2, runtime.task
	local data=opts.data
	local ink=Color3.fromRGB(25,29,33)
	local brass=Color3.fromRGB(181,142,79)
	local cream=Color3.fromRGB(240,227,198)
	local pale=Color3.fromRGB(193,181,160)
	local faded=Color3.fromRGB(170,175,178)
	local function frame(parent,name,color)
		local a=Instance.new("Frame")
		a.Name,a.BackgroundColor3,a.BorderSizePixel,a.Parent=name,color,0,parent
		return a
	end
	local function round(obj,radius)
		local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,radius); c.Parent=obj
	end
	local function line(obj,color,thickness)
		local s=Instance.new("UIStroke");s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
		s.Color,s.Thickness,s.Parent=color,thickness,obj
	end
	local function txt(parent,name,value,size,font,color)
		local t=Instance.new("TextLabel")
		t.Name,t.BackgroundTransparency,t.Text,t.TextSize,t.Font,t.TextColor3=name,1,value,size,font,color
		t.TextXAlignment,t.TextYAlignment=Enum.TextXAlignment.Left,Enum.TextYAlignment.Top
		t.TextWrapped,t.Parent=true,parent
		return t
	end
	local function btn(parent,name,caption,onClick)
		local b=Instance.new("TextButton")
		b.Name,b.Text,b.TextColor3,b.TextSize,b.Font=name,caption,cream,16,Enum.Font.GothamBold
		b.BackgroundColor3,b.BorderSizePixel,b.Parent=Color3.fromRGB(53,47,39),0,parent
		b.Activated:Connect(onClick)
		round(b,5)
		return b
	end
	local function close()
		if layer.Parent then layer:Destroy() end
	end
	local dim=Instance.new("TextButton")
	dim.Name,dim.Text,dim.BackgroundColor3,dim.BackgroundTransparency="ModalInput", "", Color3.fromRGB(8,13,19),0.28
	dim.Size,dim.AutoButtonColor,dim.Selectable,dim.Parent=UDim2.fromScale(1,1),false,false,layer
	local panel=frame(dim,"CompanionDetailCard",ink)
	panel.AnchorPoint,panel.Position,panel.Size=Vector2.new(.5,.5),UDim2.fromScale(.5,.5),UDim2.fromScale(.94,.91)
	round(panel,11);line(panel,brass,1.5)
	local limit=Instance.new("UISizeConstraint")
	limit.MaxSize,limit.Parent=Vector2.new(930,600),panel
	local top=frame(panel,"CompanionDetailHeader",Color3.fromRGB(35,38,41))
	top.Position,top.Size=UDim2.fromOffset(1,1),UDim2.new(1,-2,0,48)
	round(top,10)
	local header=txt(top,"Eyebrow","동료 기록",16,Enum.Font.GothamMedium,pale)
	header.Position,header.Size=UDim2.fromOffset(17,11),UDim2.new(1,-76,0,28)
	local cross=btn(top,"CloseCompanionDetail","닫기",close)
	cross.AnchorPoint,cross.Position,cross.Size=Vector2.new(1,0),UDim2.new(1,-4,0,2),UDim2.fromOffset(64,44)
	local scroll=Instance.new("ScrollingFrame")
	scroll.Name,scroll.BackgroundTransparency,scroll.BorderSizePixel="CompanionDetailContent",1,0
	scroll.Position,scroll.Size=UDim2.fromOffset(13,56),UDim2.new(1,-26,1,-68)
	scroll.ScrollBarThickness,scroll.ScrollBarImageColor3=4,brass
	scroll.ScrollingDirection,scroll.Parent=Enum.ScrollingDirection.Y,panel
	local portrait=frame(scroll,"CompanionIdentity",Color3.fromRGB(33,37,42))
	round(portrait,8);line(portrait,if data.locked then Color3.fromRGB(126,133,141) else brass,1)
	local photo=frame(portrait,"CompanionOriginalPortrait",Color3.fromRGB(42,49,56))
	photo.Position,photo.Size,photo.ClipsDescendants=UDim2.fromOffset(5,5),UDim2.new(1,-10,1,-103),true
	round(photo,5)
	local art=opts.art
	if art and type(art.id)=="number" and art.id>0 then
		local img=Instance.new("ImageLabel")
		img.Name=if data.locked then "CompanionRegisteredGrayscale" else "CompanionRegisteredOriginal"
		img.Size,img.BackgroundTransparency,img.ScaleType=UDim2.fromScale(1,1),1,Enum.ScaleType.Crop
		img.Image="rbxassetid://"..tostring(art.id)
		if art.size and art.offset then img.ImageRectOffset,img.ImageRectSize=art.offset,art.size end
		img.Parent=photo
	else
		local l=txt(photo,"CompanionPortraitUnavailable",if data.locked then "잠긴 초상" else "초상 준비 중",14,Enum.Font.GothamMedium,faded)
		l.Size,l.TextXAlignment,l.TextYAlignment=UDim2.fromScale(1,1),Enum.TextXAlignment.Center,Enum.TextYAlignment.Center
	end
	local nm=txt(portrait,"CompanionName",data.name,24,Enum.Font.Garamond,cream)
	nm.Position,nm.Size=UDim2.new(0,13,1,-90),UDim2.new(1,-26,0,52)
	local roleText=if data.rankName and data.role then data.rankName.." · "..data.role else data.rankName or data.role
	local job=txt(portrait,"CompanionJob",roleText or "",15,Enum.Font.GothamMedium,pale)
	job.Position,job.Size,job.Visible=UDim2.new(0,13,1,-38),UDim2.new(1,-26,0,32),roleText~=nil
	local right=frame(scroll,"CompanionAbilityColumn",ink)
	right.BackgroundTransparency=1
	local list=Instance.new("UIListLayout")
	list.Padding,list.SortOrder,list.Parent=UDim.new(0,7),Enum.SortOrder.LayoutOrder,right
	local order=0
	local function addText(name,value,size,font,color,minH)
		order+=1
		local t=txt(right,name,value,size,font,color)
		t.LayoutOrder,t.Size,t.AutomaticSize=order,UDim2.new(1,-8,0,minH),Enum.AutomaticSize.Y
		return t
	end
	local stateLabel=if data.joined then "승선 중" elseif data.locked then "영입 조건 미달" else "영입 가능"
	addText("CompanionAvailability",stateLabel,17,Enum.Font.GothamBold,if data.locked then Color3.fromRGB(234,177,145) else Color3.fromRGB(173,214,173),20)
	if present(data.meetingRegionName) and present(data.meetingPort) then
		addText("CompanionEncounterRegion",data.meetingRegionName.." · "..data.meetingPort,15,Enum.Font.GothamMedium,pale,18)
	end
	if present(data.blocked) then addText("CompanionRealRecruitRequirement",data.blocked,15,Enum.Font.Gotham,pale,18) end
	if data.fee and data.fee>0 then addText("CompanionRecruitCost",string.format("영입 비용 %d코인",data.fee),15,Enum.Font.GothamMedium,pale,18) end
	if present(data.seat) then addText("CompanionRecommendedDuty","추천 직책 · "..data.seat,15,Enum.Font.GothamMedium,cream,18) end
	addText("CompanionValuesContext",if data.joined then "현재 패시브 수치 · 직책과 호감도 반영" else "기본 능력 · 합류 후 직책·호감도에 따라 달라짐",13,Enum.Font.Gotham,pale,16)
	if opts.onStory then
		order+=1
		local story=btn(right,"CompanionSourceStory","연결된 이야기 보기",function()
			close()
			opts.onStory()
		end)
		story.LayoutOrder,story.Size=order,UDim2.new(1,-8,0,44)
	end
	for _, section in data.sections do
		order+=1
		local rule=frame(right,"CompanionRule_"..section.id,Color3.fromRGB(111,90,63))
		rule.LayoutOrder,rule.Size=order,UDim2.new(1,-8,0,1)
		addText("CompanionGroup_"..section.id,section.title,19,Enum.Font.GothamBold,cream,22)
		if section.note then addText("CompanionCondition_"..section.id,section.note,13,Enum.Font.Gotham,pale,17) end
		for _, r in section.rows do
			addText("CompanionActualEffect",r.title..(if r.value then "  "..r.value else ""),17,Enum.Font.GothamMedium,cream,20)
			if present(r.condition) then addText("CompanionEffectCondition",r.condition,14,Enum.Font.Gotham,pale,17) end
		end
	end
	local function fit()
		if not panel.Parent then return end
		local w=scroll.AbsoluteSize.X
		if w<=0 then return end
		local stack=w<445
		local left=if stack then math.max(150,math.min(245,w-18)) else math.min(265,math.max(145,math.floor(w*.32)))
		local h=math.floor(left*1.31+93)
		portrait.Position,portrait.Size=if stack then UDim2.fromOffset(math.floor((w-left)/2),2) else UDim2.fromOffset(3,2),UDim2.fromOffset(left,h)
		local x,y=if stack then 4 else left+16,if stack then h+16 else 3
		local contentH=math.max(40,list.AbsoluteContentSize.Y)
		right.Position,right.Size=UDim2.fromOffset(x,y),UDim2.new(1,-x-4,0,contentH)
		scroll.CanvasSize=UDim2.fromOffset(0,math.max(h+8,y+contentH+10))
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	task.defer(fit)
	return panel
end

return Detail
