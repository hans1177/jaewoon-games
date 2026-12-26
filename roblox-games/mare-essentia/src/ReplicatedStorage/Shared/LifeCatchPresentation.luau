--!nonstrict
-- L4 stage 1: registered visual assets and presentation only. No discoveries or rewards.
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local AssetIds=require(script.Parent.AssetIds)
local okAi,AiModels=pcall(require,script.Parent.RobloxAiModels)
if not okAi or type(AiModels)~="table" then AiModels={} end
local M={}
local function round(v)
 local c=Instance.new("UICorner");c.CornerRadius=UDim.new(0,10);c.Parent=v
end
local function text(parent,value,pos,size,fontsize,color)
 local l=Instance.new("TextLabel")
 l.BackgroundTransparency=1;l.Position=pos;l.Size=size;l.Text=value
 l.Font=Enum.Font.GothamBold;l.TextSize=fontsize;l.TextWrapped=true
 l.TextColor3=color or Color3.fromRGB(255,240,215);l.ZIndex=4;l.Parent=parent
 return l
end
-- Return a clone and its bounding-box-centre offset from its normalized pivot.
-- Only exact registered asset keys are eligible. Never change the source shelf.
function M.clone(key,parent,targetSize,axis)
 -- 등록 자산 또는 자동 승인된 로블록스 AI 교체본(AssetLoader가 MareAssets에 조립)만 사용
 if type(key)~="string" or not (AssetIds[key] or AiModels[key]) then return nil end
 local name=key:match("^Animals/(.+)$")
 local lib=RS:FindFirstChild("MareAssets")
 local group=lib and lib:FindFirstChild("Animals")
 local src=group and name and group:FindFirstChild(name)
 if not (src and src:IsA("Model") and (src:FindFirstChildWhichIsA("MeshPart",true) or src:FindFirstChildWhichIsA("SpecialMesh",true))) then return nil end
 local m
 local ok,offset,size=pcall(function()
  m=src:Clone()
  assert(m)
  for _,d in m:GetDescendants() do
   if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then d:Destroy()
   elseif d:IsA("BasePart") then
    d.Anchored=true;d.CanCollide=false;d.CanQuery=false;d.CanTouch=false
   end
  end
  m:PivotTo(CFrame.new())
  local _,initial=m:GetBoundingBox()
  local measure=if axis=="height" then initial.Y else math.max(initial.X,initial.Y,initial.Z)
  assert(measure>0.05 and measure<10000)
  m:ScaleTo(m:GetScale()*targetSize/measure)
  local cf,sz=m:GetBoundingBox()
  assert(sz.Magnitude>0.05 and sz.Magnitude<10000)
  local centre=m:GetPivot():PointToObjectSpace(cf.Position)
  m.Parent=parent
  return centre,sz
 end)
 if not ok then if m then m:Destroy() end;return nil end
 return m,offset,size
end
function M.place(model,offset,cf)
 if model and model.Parent then pcall(function() model:PivotTo(cf*CFrame.new(-offset)) end) end
end
-- [생활 연계 2026-12-23 오너 "조업·사냥 → 요리·지식 연구 연계"] 읽기 전용 안내 한 줄.
-- 같은 키의 백과 카드 이름(관찰 대상)과, 그 재료(good)를 쓰는 주점 조리법 하나를 보여 준다.
-- 카드 지급·도감 등록·보상은 하지 않는다(기존 Discovery/Tavern 규칙 그대로).
local cardsCache
local function portName(id)
 local ok,P=pcall(require,script.Parent.Ports)
 local port=ok and type(P)=="table" and P.Ports and P.Ports[id]
 return if port and port.name then tostring(port.name) else tostring(id)
end
function M.links(key,good,cardIds)
 local parts={}
 if cardsCache==nil then local ok,K=pcall(require,script.Parent.KnowledgeCards);cardsCache=ok and type(K)=="table" and K or false end
 local id=type(key)=="string" and key:match("^Animals/(.+)$")
 local card=cardsCache and id and cardsCache.ById and cardsCache.ById[id]
 -- 농사·과수원·목장·공방: 키가 없으면 후보 카드 id(예: bot_rice, good_rice) 중 처음 있는 카드
 if not card and cardsCache and cardsCache.ById and type(cardIds)=="table" then
  for _,cid in cardIds do local c=cardsCache.ById[cid]; if c then card,id=c,cid; break end end
 end
 if card and card.name then table.insert(parts,"백과: "..tostring(card.name)) end
 -- 학문: 카드 분야(field)와 같은 연구 트리 학문 이름(예: 동물학). 트리 노드면 "학자 보고"로 연구가 이어짐을 알린다.
 if card and card.field then
  local okT,T=pcall(require,script.Parent.KnowledgeTree)
  if okT and type(T)=="table" and T.Disciplines then
   for _,d in T.Disciplines do
    if d.field==card.field then
     table.insert(parts,"학문: "..tostring(d.name)..(if T.ById and T.ById[id] then "(학자 보고 가능)" else ""))
     break
    end
   end
  end
 end
 if type(good)=="string" and cardsCache and cardsCache.TavernRecipeLessons then
  local okR,R=pcall(require,script.Parent.TavernRecipeCards)
  if okR and R and R.Rows then
   for _,row in R.Rows do
    local meta=row[12];local rel=meta and meta.relations
    if rel then for _,r in rel do if r.target=="good:"..good then table.insert(parts,"요리: "..tostring(row[2]):gsub(" 조리법$","").."("..portName(meta.region)..")");break end end end
    if #parts>=3 then break end
   end
  end
 end
 return table.concat(parts," · ")
end
-- Non-blocking local preview; never claims actual inventory or encyclopedia registration.
function M.preview(host,key,name,location,description)
 if not host or not host.Parent then return end
 local old=host:FindFirstChild("LifeCatchPreview");if old then old:Destroy() end
 local frame=Instance.new("Frame")
 frame.Name="LifeCatchPreview";frame.AnchorPoint=Vector2.new(.5,.5);frame.Position=UDim2.fromScale(.5,.48)
 frame.Size=UDim2.new(.78,0,0,176);frame.BackgroundColor3=Color3.fromRGB(48,38,29)
 frame.BackgroundTransparency=.05;frame.Active=false;frame.ZIndex=2;frame.Parent=host
 local c
 frame.Destroying:Connect(function() if c then c:Disconnect() end end)
 task.delay(2.6,function() if frame.Parent then frame:Destroy() end end) -- 연계 안내를 읽을 시간
 round(frame)
 local constraint=Instance.new("UISizeConstraint");constraint.MaxSize=Vector2.new(460,176);constraint.Parent=frame
 local vp=Instance.new("ViewportFrame")
 vp.Position=UDim2.fromScale(.02,.08);vp.Size=UDim2.fromScale(.38,.84);vp.BackgroundColor3=Color3.fromRGB(54,54,58)
 vp.Ambient=Color3.fromRGB(172,172,172);vp.LightColor=Color3.fromRGB(255,239,215);vp.LightDirection=Vector3.new(-.4,-1,-.5)
 vp.ZIndex=3;vp.Parent=frame;round(vp)
 local world=Instance.new("WorldModel");world.Parent=vp
 local cam=Instance.new("Camera");cam.FieldOfView=42;cam.Parent=vp;vp.CurrentCamera=cam
 local m,offset,size=M.clone(key,world,2,"max")
 if m then
  M.place(m,offset,CFrame.new())
  local dist=math.max(4,size.Magnitude*1.8)
  cam.CFrame=CFrame.lookAt(Vector3.new(dist*.7,dist*.25,-dist),Vector3.zero)
 else
  text(vp,"등록 모델 미표시",UDim2.fromScale(.04,.04),UDim2.fromScale(.92,.92),14)
 end
 text(frame,"포획 기록 · 정산 전",UDim2.fromScale(.42,.04),UDim2.fromScale(.56,.18),13)
 text(frame,tostring(name),UDim2.fromScale(.42,.24),UDim2.fromScale(.56,.25),18)
 text(frame,tostring(location).."\n"..tostring(description),UDim2.fromScale(.42,.46),UDim2.fromScale(.56,.52),13)
 local okMotion,reduced=pcall(function() return game:GetService("GuiService").ReducedMotionEnabled end)
 if m and okMotion and not reduced then
  local t=0;c=RunService.RenderStepped:Connect(function(dt)
   if not frame.Parent or not m.Parent then return end
   t+=math.min(dt,.05);M.place(m,offset,CFrame.Angles(0,t*.65,0))
  end)
 end
end
-- Existing finish payload only: no species / discovery / extra reward claims.
function M.settlement(playerGui,kind,response)
 if not response or response.ok~=true then return end
 local result=if kind=="fish" then response.fishResult else response.huntResult
 if type(result)~="table" then return end
 local old=playerGui:FindFirstChild("LifeCatchSettlement");if old then old:Destroy() end
 local gui=Instance.new("ScreenGui");gui.Name="LifeCatchSettlement";gui.ResetOnSpawn=false;gui.DisplayOrder=72;gui.Parent=playerGui
 local frame=Instance.new("Frame");frame.AnchorPoint=Vector2.new(.5,0);frame.Position=UDim2.fromScale(.5,.12)
 frame.Size=UDim2.new(.84,0,0,145);frame.BackgroundColor3=Color3.fromRGB(45,35,25);frame.Active=false;frame.Parent=gui;round(frame)
 local cap=Instance.new("UISizeConstraint");cap.MaxSize=Vector2.new(480,145);cap.Parent=frame
 text(frame,if kind=="fish" then "조업 일지 · 서버 정산" else "사냥 일지 · 서버 정산",UDim2.fromScale(.03,.04),UDim2.fromScale(.94,.25),19)
 -- Server message already represents the authoritative validated summary. Do not recompute goods.
 text(frame,tostring(response.message or ""),UDim2.fromScale(.04,.32),UDim2.fromScale(.92,.62),15)
 task.delay(4,function() if gui.Parent then gui:Destroy() end end)
end
return M

