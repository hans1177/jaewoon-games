const fs = require('node:fs');
const path = require('node:path');
const [root, out, rawBatch, ...options] = process.argv.slice(2);
const batch = Number(rawBatch);
const errorOnly = options.includes('--errors-only');
const picks = options.filter(arg => arg.startsWith('--fixture='));
const fixturePick = picks[0]?.slice('--fixture='.length) || '';
if (options.some(arg => arg !== '--errors-only' && !arg.startsWith('--fixture=')) ||
    options.length !== Number(errorOnly) + picks.length || picks.length > 1 ||
    (picks.length && (!errorOnly || !/^[a-z0-9_]{1,70}$/.test(fixturePick))))
  throw Error('STUDIO_PORT_DIAGNOSTIC_OPTION_INVALID');
const scenarios = ["mare-town","mare-regions","mare-field","mare-fieldcombat","mare-discovery-forms","mare-voyage-manual","mare-voyage-manual-helm","mare-voyage","mare-helm","mare-depart","mare-events","mare-navalrt","mare-navalfleet","mare-naval2","mare-navalcards","mare-questscene-live","mare-questscene-tradefun","mare-questscene-probe","mare-cardbattle","mare-cardgallery","mare-cardflow","mare-cardgain","mare-facilities","mare-tradehall","mare-menus","mare-ships","mare-villagers","mare-zoo","mare-knowledge","mare-title","mare-ui","mare-ui2","mare-palaces","mare-tavern","mare-recruit","mare-trade","mare-wallet","mare-weapons","mare-repair","mare-cards"];
const variantStart = 107 + scenarios.length;
const climateStart = variantStart + 181;
const voyageStart = climateStart + Math.ceil(592 / 4);
const storyStart = voyageStart + 27;
const maxBatch = storyStart + Math.ceil(228 / 10) - 1;
if (!Number.isInteger(batch) || batch < 1 || batch > maxBatch) throw Error('STUDIO_SURVEY_BATCH_INVALID');
if (errorOnly && !(batch <= 19 || (batch >= variantStart && batch < climateStart)))
  throw Error('STUDIO_PORT_DIAGNOSTIC_SCOPE_INVALID');
const gameRoot = path.resolve(root, '../../..');
const shared = path.join(gameRoot, 'src/ReplicatedStorage/Shared');
// [해상 기상] 기존 해역 지시서와 항로 정본에서 대표 항로를 선택한다. 실제 폭풍·해무 사건만 재생한다.
if (batch >= voyageStart && batch < storyStart) {
  const navalSource=fs.readFileSync(path.join(shared,'SeaAreas.luau'),'utf8');
  const block=navalSource.match(/SeaAreas\.PORTS = \{([\s\S]*?)\n\s*\}/)?.[1] || '';
  const seas=[...block.matchAll(/^\s*([a-z_]+) = "([a-z0-9_]+(?: [a-z0-9_]+)*)",/gm)].map(m=>({id:m[1],ports:m[2].split(' ')})).sort((a,b)=>a.id.localeCompare(b.id));
  const docs=fs.readdirSync(path.join(gameRoot,'docs/battle_backdrops/naval')).filter(n=>n.endsWith('.md') && n!=='WORK_MID_FAR_BRIEF.md').map(n=>n.slice(0,-3)).sort();
  if (seas.length!==27 || JSON.stringify(seas.map(row=>row.id))!==JSON.stringify(docs)) throw Error('STUDIO_VOYAGE_CATALOG_MISMATCH');
  const sea=seas[batch-voyageStart], from=sea.ports[0], to=sea.ports[1]||'mozambique';
  const voyage=JSON.parse(fs.readFileSync(path.join(root,'mare-voyage.json'),'utf8'));
  const steps=[voyage[0]];
  for (const [event,weather] of [['storm','뇌우'],['fog','해무']]) {
    const tag='voyage_'+sea.id+'_'+event;
    steps.push({type:'luau',ctx:'Client',code:
      'assert(not workspace:FindFirstChild("VoyageScene"),"VOYAGE_SURVEY_PREVIOUS_SCENE") local RS=game:GetService("ReplicatedStorage") local P=require(RS.Shared.Ports).Ports local from=assert(P["'+from+'"]) local dest=assert(P["'+to+'"]) local route=require(RS.Shared.SeaRoutes).path(from.id,dest.id,P) assert(#route>=2,"VOYAGE_SURVEY_ROUTE") local PS=require(RS.Shared.PortScene) for _,g in game.Players.LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled=false end end workspace:SetAttribute("VoyageDone","RUNNING") task.spawn(function() local ok,err=pcall(require(RS.Shared.VoyageScene).play,{shipId="galleon",steam=false,days=30,path=route,fromName=from.name,toName=dest.name,makeShip=PS.makeShip,place=PS.placeModel,escorts=2,weatherId="clear",event={kind="'+event+'"}}) workspace:SetAttribute("VoyageDone",if ok then "PASS" else "FAIL:"..tostring(err)) end) return "VOYAGE_SURVEY_LAUNCHED:'+from+':'+to+':'+event+'"'},
      {type:'luau',ctx:'Client',timeoutMs:90000,code:
        'local f,hud for i=1,160 do f=workspace:FindFirstChild("VoyageScene") hud=game.Players.LocalPlayer.PlayerGui:FindFirstChild("VoyageHud") if f and hud and f:FindFirstChild("VoyageShip") then break end task.wait(0.25) end assert(f and hud and f:FindFirstChild("VoyageShip"),"VOYAGE_SURVEY_SCENE_MISSING") return "VOYAGE_SURVEY_STARTED"'},
      {type:'capture',name:tag+'_start'},
      {type:'luau',ctx:'Client',timeoutMs:60000,code:
        'local f=assert(workspace:FindFirstChild("VoyageScene")) local hud=assert(game.Players.LocalPlayer.PlayerGui:FindFirstChild("VoyageHud")) local L=game:GetService("Lighting") local actual=false for i=1,160 do if not f.Parent then break end local text=false for _,n in hud:GetDescendants() do if n:IsA("TextLabel") and string.find(n.Text,"'+weather+'",1,true) then text=true break end end local e=f:FindFirstChild("VoyagePrecipitation",true) if text and L.FogEnd<1000 and '+(event==='storm'?'e and e.Rate>0':'not e')+' then actual=true break end task.wait(0.25) end assert(actual,"VOYAGE_SURVEY_WEATHER_NOT_RENDERED:'+event+'") return "VOYAGE_SURVEY_WEATHER:'+weather+':"..tostring(L.FogEnd)'},
      {type:'capture',name:tag+'_weather'},
      {type:'luau',ctx:'Client',timeoutMs:90000,code:'for i=1,240 do if workspace:GetAttribute("VoyageDone")~="RUNNING" then break end task.wait(0.25) end assert(workspace:GetAttribute("VoyageDone")=="PASS","VOYAGE_SURVEY_FAILED:"..tostring(workspace:GetAttribute("VoyageDone"))) assert(not workspace:FindFirstChild("VoyageScene") and not game.Players.LocalPlayer.PlayerGui:FindFirstChild("VoyageHud") and not workspace:GetAttribute("VoyageActive"),"VOYAGE_SURVEY_CLEANUP") return "VOYAGE_SURVEY_EXIT"'});
  }
  if (steps.filter(row=>row.type==='capture').length!==4) throw Error('STUDIO_VOYAGE_CAPTURE_COUNT');
  fs.writeFileSync(out,JSON.stringify(steps));
  console.log('STUDIO_VOYAGE_BATCH='+batch+' SEA='+sea.id+' FRAMES=4');
  process.exit(0);
}
// [이야기 분기] 기존 Story.Events 정본에서 시작 화면과 실제 선택지를 촬영한다. 선택 버튼은 누르지 않는다.
if (batch >= storyStart) {
  const source=fs.readFileSync(path.join(shared,'Story.luau'),'utf8');
  const ids=[...source.matchAll(/^\s*id = "([a-z0-9_]+)", (?:chapter|title) = /gm)].map(m=>m[1]).concat([...source.matchAll(/^\s*\{ "([a-z0-9_]+)", "[a-z0-9_]+", "[a-z0-9_]+", "[^"]+", "[^"]+", \d+, \{/gm)].map(m=>m[1]));
  if(ids.length!==228||new Set(ids).size!==228) throw Error('STUDIO_STORY_CATALOG_MISMATCH');
  const selected=ids.slice((batch-storyStart)*10,(batch-storyStart+1)*10);
  const init=JSON.parse(fs.readFileSync(path.join(root,'mare-questscene-live.json'),'utf8'));
  const steps=init.slice(0,10);
  steps.push({type:'luau',ctx:'Client',code:'local S=require(game:GetService("ReplicatedStorage").Shared.Story) local ids={'+ids.map(id=>JSON.stringify(id)).join(',')+'} assert(#S.Events==#ids,"STORY_SURVEY_RUNTIME_COUNT") for _,id in ids do assert(S.ById[id] and S.ById[id].id==id,"STORY_SURVEY_RUNTIME_ID:"..id) end return "STORY_SURVEY_CATALOG=228"'});
  for(const id of selected) {
    const find='local pg=game.Players.LocalPlayer.PlayerGui local scene=assert(pg:FindFirstChild("StoryScene",true),"STORY_SURVEY_SCENE_MISSING") assert(scene:GetAttribute("StudioStoryId")=="'+id+'","STORY_SURVEY_WRONG_ID") ';
    steps.push({type:'luau',ctx:'Client',code:'assert(not game.Players.LocalPlayer.PlayerGui:FindFirstChild("StoryScene",true),"STORY_SURVEY_PREVIOUS_SCENE") workspace:SetAttribute("DevStory",nil) workspace:SetAttribute("DevStory","'+id+'") return "STORY_SURVEY_LAUNCHED:'+id+'"'},
      {type:'luau',ctx:'Client',timeoutMs:60000,code:'local pg=game.Players.LocalPlayer.PlayerGui for i=1,120 do local s=pg:FindFirstChild("StoryScene",true) if s and s:GetAttribute("StudioStoryId")=="'+id+'" then return "STORY_SURVEY_READY" end task.wait(0.25) end error("STORY_SURVEY_TIMEOUT:'+id+'")'},
      {type:'wait',ms:2500},{type:'capture',name:'story_'+id+'_opening'},
      {type:'click_from_luau',ctx:'Client',label:'story_'+id+'_choices',code:find+'local btn=assert(scene:FindFirstChild("StorySkip",true),"STORY_SURVEY_SKIP_MISSING") assert(btn.Visible and btn.Active,"STORY_SURVEY_SKIP_DISABLED") return string.format("%d,%d CLICK=STORY_SURVEY_SKIP",math.floor(btn.AbsolutePosition.X+btn.AbsoluteSize.X/2),math.floor(btn.AbsolutePosition.Y+btn.AbsoluteSize.Y/2))'},
      {type:'wait',ms:1000},{type:'luau',ctx:'Client',code:find+'local ev=assert(require(game:GetService("ReplicatedStorage").Shared.Story).ById["'+id+'"]) assert(scene:GetAttribute("StudioStoryChoices")==#ev.choices,"STORY_SURVEY_CHOICE_COUNT") for _,c in ev.choices do local found=false for _,b in scene:GetDescendants() do if b:IsA("TextButton") and b.Visible and b.Text==c.text then found=true break end end assert(found,"STORY_SURVEY_CHOICE_MISSING:"..c.text) end return "STORY_SURVEY_CHOICES="..#ev.choices'},
      {type:'capture',name:'story_'+id+'_choices'},
      {type:'luau',ctx:'Client',code:find+'scene:Destroy() workspace:SetAttribute("DevStory",nil) task.wait(0.8) assert(not pg:FindFirstChild("StoryScene",true),"STORY_SURVEY_EXIT") return "STORY_SURVEY_CLOSED_NO_CHOICE"'} );
  }
  if(steps.filter(row=>row.type==='capture').length!==selected.length*2) throw Error('STUDIO_STORY_CAPTURE_COUNT');
  fs.writeFileSync(out,JSON.stringify(steps));
  console.log('STUDIO_STORY_BATCH='+batch+' EVENTS='+selected.length+' FRAMES='+selected.length*2);
  process.exit(0);
}
// [지상 전수] 기존 지역 탐험의 정상 철수·카메라 구도를 그대로 사용한다. 지점 이름과 카드 풀은 런타임 정본에서 읽는다.
if ((batch >= 20 && batch <= 79) || (batch >= climateStart && batch < voyageStart)) {
  const climate = batch >= climateStart;
  const siteSource = fs.readFileSync(path.join(shared, 'Sites.luau'), 'utf8');
  const sites = [...siteSource.matchAll(/^\s*\{\s*id\s*=\s*"([a-z0-9_]+)",\s*name\s*=\s*"[^"]+",\s*portId\s*=\s*"([a-z0-9_]+)"/gm)].map(m => ({id:m[1],port:m[2]}));
  if (sites.length <= 590 || new Set(sites.map(row => row.id)).size !== sites.length) throw Error('STUDIO_FIELD_CATALOG_MISMATCH');
  // 기존 148개 기후 회차 유지: 마지막 회차에 정본 추가 지점까지 포함한다.
  const selected = climate ? sites.slice((batch - climateStart) * 4, batch === voyageStart - 1 ? sites.length : (batch - climateStart + 1) * 4) : sites.slice((batch - 20) * 10, batch === 79 ? sites.length : (batch - 19) * 10);
  // [기후 전수] 계절·시간·허용 기상을 조합한 독립 대표 조건. 모든 교차 조합은 아니다.
  const conditions = climate ? [
    {key:'month01_dawn',month:1,hour:6,phase:'새벽',weather:['눈','옅은 안개','흐림']},
    {key:'month04_day',month:4,hour:12,phase:'낮',weather:['비','흐림','맑음']},
    {key:'month07_dusk',month:7,hour:18,phase:'황혼',weather:['맑음','소나기','흐림']},
    {key:'month10_night',month:10,hour:22,phase:'밤',weather:['소나기','옅은 안개','흐림']}
  ] : [{key:''}];
  const regions = JSON.parse(fs.readFileSync(path.join(root, 'mare-regions.json'), 'utf8'));
  const steps = [regions[0],regions[1],{type:'luau',ctx:'Client',code:
    'local S=require(game:GetService("ReplicatedStorage").Shared.Sites).Sites assert(#S=='+sites.length+',"FIELD_SURVEY_CATALOG_COUNT") return "FIELD_SURVEY_CATALOG='+sites.length+'"'}];
  const cameraAngles = [['north','0,0.2,0.65','0,0,-0.18'],['east','0.65,0.2,0','-0.18,0,0'],['south','0,0.2,-0.65','0,0,0.18'],['west','-0.65,0.2,0','0.18,0,0'],['overhead','0,1.1,0','0,0,0']];
  for (const [i, row] of selected.entries()) for (const condition of conditions) {
    const id = row.id, port = row.port, tag = id + (climate ? '_'+condition.key : '');
    const seed = climate ? (batch-climateStart)*4+i+1 : (batch-20)*10+i+1;
    const captureOpts = climate ? ',studioCaptureMonth='+condition.month+',studioCaptureHour='+condition.hour+',studioCaptureWeather={'+condition.weather.map(s=>JSON.stringify(s)).join(',')+'}' : '';
    const climateCheck = climate ? 'local port=assert(require(game:GetService("ReplicatedStorage").Shared.Ports).Ports["'+port+'"]) local month='+condition.month+' if port.lat < -10 then month=(month+5)%12+1 end assert(f:GetAttribute("FieldSeasonMonth")==month,"FIELD_SURVEY_WRONG_MONTH") local phase="'+condition.phase+'" for j=1,20 do if f:GetAttribute("FieldTimePhase")==phase then break end task.wait(0.25) end assert(f:GetAttribute("FieldTimePhase")==phase,"FIELD_SURVEY_WRONG_PHASE") local weather=f:GetAttribute("FieldWeather") local expected={'+condition.weather.map(s=>JSON.stringify(s)).join(',')+'} assert(table.find(expected,weather),"FIELD_SURVEY_WEATHER_UNEXPECTED:"..tostring(weather)) local emitter=assert(f:FindFirstChild("FieldPrecipitation",true),"FIELD_SURVEY_PRECIPITATION_MISSING") local wet=weather=="비" or weather=="소나기" or weather=="눈" assert((emitter.Rate>0)==wet,"FIELD_SURVEY_PRECIPITATION_WRONG") assert(math.abs(game:GetService("Lighting").ClockTime-f:GetAttribute("FieldClockTime"))<0.2,"FIELD_SURVEY_CLOCK_MISMATCH") print("FIELD_SURVEY_CLIMATE",month,phase,weather,emitter.Rate) ' : '';
    steps.push({type:'luau',ctx:'Client',timeoutMs:90000,code:
      'local old=workspace:FindFirstChild("MareRegionQAExit") if old then old:Invoke() old:Destroy() end assert(not workspace:FindFirstChild("FieldScene"),"FIELD_SURVEY_SCENE_LEAK") '+
      'local RS=game:GetService("ReplicatedStorage") local site for _,s in require(RS.Shared.Sites).Sites do if s.id=="'+id+'" then site=s break end end assert(site and site.portId=="'+port+'","FIELD_SURVEY_SITE_MISMATCH") '+
      'workspace:SetAttribute("FieldErr","RUNNING:'+id+'") workspace:SetAttribute("VoyageActive",true) '+
      'task.spawn(function() local ok,result=xpcall(function() return require(RS.Shared.FieldScene).start({name=site.name,portId=site.portId,siteId=site.id,nodes=math.clamp(#site.pool,1,3),danger=math.clamp(site.minLevel,1,5),year=math.max(1700,site.fromYear or 1700),seed='+seed+',observableCards=site.pool,weapon="sword",onFinish=function()end'+captureOpts+'}) end,function(e) return debug.traceback(tostring(e)) end) '+
      'if not ok or type(result)~="table" or type(result.finish)~="function" then workspace:SetAttribute("FieldErr","FAIL:'+id+':"..tostring(result):sub(1,350)) return end local gate=Instance.new("BindableFunction") gate.Name="MareRegionQAExit" gate.OnInvoke=function() result.finish("retreat") end gate.Parent=workspace workspace:SetAttribute("FieldErr","PASS:'+id+'") end return "FIELD_SURVEY_LAUNCHED:'+id+'"'});
    steps.push({type:'wait',ms:3500},{type:'luau',ctx:'Client',timeoutMs:90000,code:
      'local state for i=1,200 do state=workspace:GetAttribute("FieldErr") if state=="PASS:'+id+'" or (type(state)=="string" and state:sub(1,5)=="FAIL:") then break end task.wait(0.3) end assert(state=="PASS:'+id+'","FIELD_SURVEY_BUILD:"..tostring(state)) local f=assert(workspace:FindFirstChild("FieldScene")) assert(f:GetAttribute("FieldSiteId")=="'+id+'" and f:GetAttribute("FieldPortId")=="'+port+'","FIELD_SURVEY_WRONG_SCENE") assert(workspace:GetAttribute("FieldCombatReady")==true,"FIELD_SURVEY_NOT_READY") local ground=assert(f:FindFirstChild("FieldGround")) assert(ground.Size.X>=180 and f:FindFirstChild("FieldSafetyFloor"),"FIELD_SURVEY_GROUND") '+climateCheck+'return "FIELD_SURVEY_ID:'+id+'"'});
    for (const [name,from,to] of (climate ? [cameraAngles[0]] : cameraAngles)) {
      steps.push({type:'luau',ctx:'Client',code:
        'local f=assert(workspace:FindFirstChild("FieldScene")) assert(f:GetAttribute("FieldSiteId")=="'+id+'","FIELD_SURVEY_CAMERA_ID") local g=assert(f:FindFirstChild("FieldGround")) local p=g.Position local s=math.max(g.Size.X,g.Size.Z) workspace:SetAttribute("ShotFov",70) workspace:SetAttribute("ShotCF",CFrame.lookAt(p+Vector3.new('+from+')*s,p+Vector3.new('+to+')*s,'+(name==='overhead'?'Vector3.new(0,0,-1)':'Vector3.yAxis')+')) return "FIELD_SURVEY_CAMERA:'+name+'"'},{type:'wait',ms:1500},{type:'capture',name:'field_'+tag+'_'+name});
    }
    if (climate) {
      steps.push({type:'luau',ctx:'Client',code:'local f=assert(workspace:FindFirstChild("FieldScene")) assert(f:GetAttribute("FieldSiteId")=="'+id+'","FIELD_SURVEY_CLIMATE_SCENE") '+climateCheck+'local root=assert(game.Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")) local p=root.Position workspace:SetAttribute("ShotFov",65) workspace:SetAttribute("ShotCF",CFrame.lookAt(p+Vector3.new(10,8,18),p+Vector3.new(0,3,-15))) return "FIELD_SURVEY_CLIMATE_DETAIL"'},{type:'wait',ms:1500},{type:'capture',name:'field_'+tag+'_detail'});
    }
  }
  steps.push(regions.at(-1));
  const planned=selected.length*conditions.length*(climate?2:5);
  if (steps.filter(row=>row.type==='capture').length !== planned) throw Error('STUDIO_FIELD_CAPTURE_COUNT');
  fs.writeFileSync(out,JSON.stringify(steps));
  console.log('STUDIO_FIELD_BATCH='+batch+' SITES='+selected.length+' FRAMES='+planned);
  process.exit(0);
}
// [해역 전수] 원본 지시서 파일과 해전 코드의 해역 매핑을 대조하고 실제 해전 배경 ID를 검사한다.
if (batch >= 80 && batch <= 106) {
  const navalSource=fs.readFileSync(path.join(shared,'SeaAreas.luau'),'utf8');
  const block=navalSource.match(/SeaAreas\.PORTS = \{([\s\S]*?)\n\s*\}/)?.[1] || '';
  const seas=[...block.matchAll(/^\s*([a-z_]+) = "([a-z0-9_]+)(?: [a-z0-9_]+)*",/gm)].map(m=>({id:m[1],port:m[2]})).sort((a,b)=>a.id.localeCompare(b.id));
  const docs=fs.readdirSync(path.join(gameRoot,'docs/battle_backdrops/naval')).filter(n=>n.endsWith('.md') && n!=='WORK_MID_FAR_BRIEF.md').map(n=>n.slice(0,-3)).sort();
  if (seas.length!==27 || JSON.stringify(seas.map(row=>row.id))!==JSON.stringify(docs)) throw Error('STUDIO_NAVAL_CATALOG_MISMATCH');
  const sea=seas[batch-80];
  const naval=JSON.parse(fs.readFileSync(path.join(root,'mare-navalrt.json'),'utf8'));
  const start=naval[1].code.replace('function() NB.play({','function() return NB.play({portId="'+sea.port+'",portLat=assert(require(RS.Shared.Ports).Ports["'+sea.port+'"]).lat,portLon=require(RS.Shared.Ports).Ports["'+sea.port+'"].lon,');
  if (start===naval[1].code) throw Error('STUDIO_NAVAL_START_ANCHOR');
  const verifiedStart=start.replace("return 'play ok='..tostring(ok)..' '..tostring(err)",'assert(ok and type(err)=="table" and type(err.finish)=="function","NAVAL_SURVEY_START:"..tostring(err)) local gate=Instance.new("BindableFunction") gate.Name="MareNavalSurveyExit" gate.OnInvoke=function() err.finish(false) end gate.Parent=workspace return "NAVAL_SURVEY_STARTED"');
  if (verifiedStart===start) throw Error('STUDIO_NAVAL_RESULT_ANCHOR');
  const steps=[naval[0],{...naval[1],code:verifiedStart,timeoutMs:90000},{type:'wait',ms:4500},
    {type:'luau',ctx:'Client',code:'local f=assert(workspace:FindFirstChild("BattleScene")) assert(f:GetAttribute("NavalBriefSea")=="'+sea.id+'","NAVAL_SURVEY_WRONG_SEA") assert(game.Players.LocalPlayer.PlayerGui:FindFirstChild("BattleGui"),"NAVAL_SURVEY_GUI") return "NAVAL_SURVEY_SEA:'+sea.id+'"'},{type:'capture',name:'sea_'+sea.id+'_battle'}];
  const bind=JSON.parse(fs.readFileSync(path.join(root,'mare-town.json'),'utf8')).find(row=>row.type==='luau'&&row.code.includes('BindToRenderStep("MareShot"'));
  if (!bind) throw Error('STUDIO_NAVAL_CAMERA_BIND');
  steps.push(bind);
  for (const [name,from,to] of [['north','0,100,550','0,10,-350'],['east','550,100,0','-350,10,0'],['south','0,100,-550','0,10,350'],['west','-550,100,0','350,10,0'],['overhead','0,1100,0','0,0,0']]) {
    steps.push({type:'luau',ctx:'Client',code:'local f=assert(workspace:FindFirstChild("BattleScene")) assert(f:GetAttribute("NavalBriefSea")=="'+sea.id+'","NAVAL_SURVEY_CAMERA_ID") local p=assert(f:FindFirstChild("NavalSeaSurface")).Position workspace:SetAttribute("ShotFov",70) workspace:SetAttribute("ShotCF",CFrame.lookAt(p+Vector3.new('+from+'),p+Vector3.new('+to+'),'+(name==='overhead'?'Vector3.new(0,0,-1)':'Vector3.yAxis')+')) return "NAVAL_SURVEY_CAMERA:'+name+'"'},{type:'wait',ms:1500},{type:'capture',name:'sea_'+sea.id+'_'+name});
  }
  steps.push({type:'luau',ctx:'Client',code:'game:GetService("RunService"):UnbindFromRenderStep("MareShot") local gate=assert(workspace:FindFirstChild("MareNavalSurveyExit")) gate:Invoke() gate:Destroy() assert(not workspace:FindFirstChild("BattleScene"),"NAVAL_SURVEY_SCENE_LEAK") return "NAVAL_SURVEY_EXIT"'});
  fs.writeFileSync(out,JSON.stringify(steps));
  console.log('STUDIO_NAVAL_BATCH='+batch+' SEA='+sea.id+' FRAMES=6');
  process.exit(0);
}
// [기능 전수] 기존 검증 스크립트를 독립 Studio 실행으로 재사용한다. 동일한 이름의 사진은 기능명으로 구별한다.
if (batch >= 107 && batch < variantStart) {
  const scenario=scenarios[batch-107];
  const helm=scenario==='mare-voyage-manual-helm';
  const file=helm?'mare-voyage-manual':scenario;
  const steps=JSON.parse(fs.readFileSync(path.join(root,file+'.json'),'utf8')).map(row=>{
    if (helm && row.type==='luau') return {...row,code:row.code.replace('rings=true,firstVisit=true','helm=true').replace('직접 항해','직접 조종').replaceAll('WindRing','HelmStick')};
    return row;
  }).map(row=>row.type==='capture'?{...row,name:scenario.replace(/^mare-/,'').replace(/-/g,'_')+'_'+row.name}:row);
  if (!steps.some(row=>row.type==='capture')) throw Error('STUDIO_FEATURE_CAPTURE_MISSING:'+scenario);
  fs.writeFileSync(out,JSON.stringify(steps));
  console.log('STUDIO_FEATURE_BATCH='+batch+' SCENARIO='+scenario+' FRAMES='+steps.filter(row=>row.type==='capture').length);
  process.exit(0);
}
const town = JSON.parse(fs.readFileSync(path.join(root, 'mare-town.json'), 'utf8'));
const qa = JSON.parse(fs.readFileSync(path.join(root, 'mare-qa-click.json'), 'utf8'));
const ports = qa.map(row => row.code?.match(/^-- \[항구 위치\] ([a-z0-9_]+)/)?.[1]).filter(Boolean);
// Keep canonical batch/port identity. Count only cameras applicable to the real fixture tier.
if (ports.length !== 181 || new Set(ports).size !== 181 || (batch > 19 && batch < variantStart))
  throw Error('STUDIO_PORT_SURVEY_CATALOG_MISMATCH');
const variant = batch >= variantStart;
const selected = variant ? [ports[batch - variantStart]] : ports.slice((batch - 1) * 10, batch * 10);
// [도시 발전/계절/복식] 독립 축을 검증한다. 실제 저장 상태가 아닌 Studio 장면 입력이며 전 조합을 뜻하지 않는다.
const conditions = variant ? [
  ...Array.from({length:6},(_,i)=>({key:'tier_'+(i+1),level:i+1,season:3,year:1700,weather:'clear'})),
  ...[1,2,3,4].map(season=>({key:'season_'+season,level:3,season,year:1700,weather:'clear'})),
  ...['rain','storm'].map(weather=>({key:'weather_'+weather,level:3,season:3,year:1700,weather})),
  ...[1517,1800].map(year=>({key:'era_'+year,level:3,season:3,year,weather:'clear'}))
] : [{key:'',level:1,season:0,year:1700,weather:'clear'}];
const allFixtures = selected.flatMap(id => conditions.map(c => id + (c.key ? '_'+c.key : '')));
if (fixturePick && !allFixtures.includes(fixturePick)) throw Error('STUDIO_PORT_DIAGNOSTIC_FIXTURE_INVALID');
// The ordinary Tier 1 survey checks actual outfits first; the source plans for
// the dedicated variant and general feature batches remain unchanged.
const names = variant ? ['01_top','03_street','11_npc_front','12_npc_hair'] : ['11_npc_front','12_npc_hair','01_top','02_plaza','03_street','04_dock','05_aerial','06_backstreet','07_wall','09_rural'];
function townCamera(name) {
  const i = town.findIndex(row => row.type === 'capture' && row.name === name);
  if (i < 2 || town[i-2].type !== 'luau' || town[i-1].type !== 'wait') throw Error('STUDIO_PORT_CAMERA_MISSING:' + name);
  return [town[i-2], town[i-1], town[i]];
}
const cameras = names.map(townCamera);
// PortScene's economic building specs (including specialty facilities) all
// start at level 2. A generated Tier 1 fixture has no sim override.
const minimumEconomyTier = 2;
const expectsEconomyCamera = condition => !variant && condition.level >= minimumEconomyTier;
const economyCamera = conditions.some(expectsEconomyCamera) ? townCamera('10_economy') : null;
const bind = town.find(row => row.type === 'luau' && row.code.includes('BindToRenderStep("MareShot"'));
if (!bind) throw Error('STUDIO_PORT_CAMERA_BIND_MISSING');
// [항구 실측] 기본 19회에 기존 마을 상세 검증을 그대로 재사용한다.
const townAudit = town.find(row => row.type === 'luau' && row.code.includes('TOWN_LIVE_SPACING_PASS') && row.code.includes('GRAPHIC_AUDIT') && row.code.includes('OUTFIT_AUDIT'));
if (!variant && !townAudit) throw Error('STUDIO_PORT_TOWN_AUDIT_MISSING');
const diagnosticBoot = {type:'luau',ctx:'Client',timeoutMs:50000,code:
  'local r=game:GetService("RunService") assert(r:IsStudio() and r:IsClient(),"PORT_DIAG_START_CONTEXT") '+ 
  'local rs=game:GetService("ReplicatedStorage") local p=game:GetService("Players").LocalPlayer '+
  'for i=1,100 do local stage=rs:GetAttribute("MareCoreStartStage") local remote=rs:FindFirstChild("GameAction") '+
  'if p and p:FindFirstChild("PlayerGui") and remote and remote:IsA("RemoteFunction") and (stage=="remote-ready" or stage=="session-ready") and rs:GetAttribute("MareAssetsReady")==true then return "PORT_DIAG_APP_READY" end task.wait(0.25) end '+
  'error("PORT_DIAG_APP_STARTUP_INCOMPLETE:"..tostring(rs:GetAttribute("MareCoreStartStage"))) '};
const steps = [errorOnly ? {...town[0], portDiagnostic:{version:1,batch,fixture:fixturePick,allFixtures}} : town[0],
  errorOnly ? diagnosticBoot : town[1], {type:'luau',ctx:'Client',code:
  'local P=require(game:GetService("ReplicatedStorage").Shared.Ports).Ports local expected=' +
  '{' + ports.map(id => '"' + id + '"').join(',') + '}' +
  ' local n=0 for id,p in P do n+=1 end assert(n==#expected,"PORT_SURVEY_RUNTIME_COUNT") for _,id in expected do assert(P[id] and P[id].id==id,"PORT_SURVEY_RUNTIME_ID:"..id) end return "PORT_SURVEY_RUNTIME_CATALOG=181"'}];
// Rojo mounts the server sources inside Server. Resolve exactly the Core that
// its sibling AssetLoader observes, never an unrelated top-level Core.
const portPriority = 'local R=game:GetService("RunService") assert(R:IsStudio() and R:IsServer(),"PORT_SURVEY_SERVER_ONLY") '+
  'local server=assert(game:GetService("ServerScriptService"):FindFirstChild("Server"),"PORT_SURVEY_PRIORITY_SERVER_ROOT") '+
  'local core=server:FindFirstChild("Core") assert(core and core:IsA("Script"),"PORT_SURVEY_PRIORITY_CORE") '+
  'local loader=server:FindFirstChild("AssetLoader") assert(loader and loader:IsA("Script") and not loader.Disabled,"PORT_SURVEY_PRIORITY_LOADER") '+
  'local key="MareAssetPort_StudioSurvey" ';
steps.push({type:'luau',ctx:'Server',code:portPriority+'assert(core:GetAttribute(key)==nil,"PORT_SURVEY_PRIORITY_IN_USE") return "PORT_SURVEY_PRIORITY_FREE"'});
for (const id of selected) for (const condition of conditions) {
  const tag = id + (condition.key ? '_'+condition.key : '');
  if (fixturePick && tag !== fixturePick) continue;
  const mark = (kind, page) => errorOnly ? {portProbe:{fixture:tag,port:id,kind,...(page ? {page} : {})}} : {};
  if (condition === conditions[0] || (errorOnly && fixturePick)) steps.push({type:'luau',ctx:'Server',code:portPriority+
    'local id="'+id+'" assert(require(game:GetService("ReplicatedStorage").Shared.Ports).Ports[id],"PORT_SURVEY_PRIORITY_PORT") core:SetAttribute(key,id) assert(core:GetAttribute(key)==id,"PORT_SURVEY_PRIORITY_NOT_SET") return "PORT_SURVEY_PRIORITY="..id'});
  const level = condition.level, season = condition.season, year = condition.year, weather = condition.weather;
  const verify = 'assert(scene:GetAttribute("CityPortVisualIdentity")==id,"PORT_SURVEY_WRONG_SCENE:"..id) ' +
    'assert(scene:GetAttribute("CityDisplayTier")=='+level+',"PORT_SURVEY_WRONG_TIER:"..id) ' +
    (variant ? 'assert(scene:GetAttribute("CitySourceLevel")=='+level+',"PORT_SURVEY_SOURCE_TIER:"..id) assert(scene:GetAttribute("CitySeasonIndex")=='+season+',"PORT_SURVEY_WRONG_SEASON:"..id) assert(scene:GetAttribute("PortVisualWeather")=="'+weather+'","PORT_SURVEY_WRONG_WEATHER:"..id) ' : '');
  steps.push({type:'luau',ctx:'Client',timeoutMs:90000,...mark('launch'),code:
    'local RS=game:GetService("ReplicatedStorage") local P=require(RS.Shared.Ports).Ports local id="' + id + '" local p=assert(P[id],"PORT_SURVEY_ID") ' +
    'for _,g in game.Players.LocalPlayer.PlayerGui:GetChildren() do if g:IsA("ScreenGui") then g.Enabled=false end end ' +
    'workspace:SetAttribute("ShotCF",nil) local day=0 local V=require(RS.Shared.Voyage) ' +
    (variant ? 'for _,d in {0,91,182,273} do if V.season(d,p.lat)=='+season+' then day=d break end end assert(V.season(day,p.lat)=='+season+',"PORT_SURVEY_SEASON_DAY") ' : '') +
    'local F=require(RS.Shared.Facilities) local facilities={} for _,kind in {"bank","guild","palace","harbormaster","scholar","battle","diplomacy"} do if F.has(kind,id,'+level+','+level+') then table.insert(facilities,kind) end end ' +
    'local result=require(RS.Shared.PortScene).build({portId=id,portName=p.name,shipId="galleon",hasShipyard=p.shipyard,facilities=facilities,palaceName=F.palaceName(id),storyCount=0,level='+level+',development={level='+level+'},year='+year+',day=day,weather="'+weather+'"},function() end) ' +
    'local scene=assert(result.folder,"PORT_SURVEY_SCENE_MISSING") assert(scene.Parent==workspace,"PORT_SURVEY_PARENT") '+verify +
    'local c=game.Players.LocalPlayer.Character if c and c:FindFirstChild("HumanoidRootPart") then c.HumanoidRootPart.Anchored=true c:PivotTo(result.spawn) end ' +
    'return "PORT_SURVEY_SCENE="..id.." "..require(RS.Shared.DevChecks).portReadiness(id,result)'});
  steps.push({type:'wait',ms:8000}, bind);
  if (errorOnly) {
    const [street, settle] = cameras[names.indexOf('03_street')];
    steps.push(street,settle); // exact existing inspection viewpoint for actionable screenshots
  }
  const auditPrefix = 'local id="'+id+'" local scene=assert(workspace:FindFirstChild("PortScene"),"PORT_SURVEY_AUDIT_SCENE") '+verify+
    'local D=require(game:GetService("ReplicatedStorage").Shared.DevChecks) ';
  if (!variant || condition.key.startsWith('tier_')) steps.push({
    type:'luau',ctx:'Client',timeoutMs:45000,label:'port_'+tag+'_inventory',...mark('inventory'),
    code:auditPrefix+'return D.portInventory(id,'+level+',"'+tag+'")'});
  if (!variant || condition.key === 'tier_5') steps.push({
    type:'luau',ctx:'Client',timeoutMs:45000,label:'port_'+tag+'_motion',...mark('motion'),
    code:auditPrefix+'return D.portMotion(id)'});
  if (!variant || condition.key.startsWith('tier_')) {
    const outfitPages = 10; // Same frozen roster, bounded output per step; remaining pages return END.
    for (let page=1;page<=outfitPages;page++) steps.push({
      type:'luau',ctx:'Client',timeoutMs:30000,label:'port_'+tag+'_job_outfits_'+page,...mark('outfit',page),
      code:auditPrefix+'return D.portOutfits(id,"'+tag+'",'+page+','+outfitPages+')'});
  }
  for (const [camera, wait, capture] of cameras) {
    const cameraStep = {...camera,code:'local id="'+id+'" local scene=assert(workspace:FindFirstChild("PortScene"),"PORT_SURVEY_CAMERA_SCENE") '+verify+camera.code};
    if (!errorOnly) steps.push(cameraStep,wait,{...capture,name:'port_'+tag+'_'+capture.name});
    if (!variant && capture.name === '07_wall') {
      if (errorOnly) steps.push(cameraStep,wait);
      steps.push({...townAudit,label:'port_'+tag+'_audit',...mark('town'),code:'local id="'+id+'" local scene=assert(workspace:FindFirstChild("PortScene"),"PORT_SURVEY_AUDIT_SCENE") '+verify+townAudit.code});
    }
  }
  if (!variant && !errorOnly) {
    if (expectsEconomyCamera(condition)) {
      const [camera, wait, capture] = economyCamera;
      // Preserve failure on a genuinely eligible empty or unbuilt site. The
      // stock lens consumes the same filtered local 'sites' array used to aim it.
      const predicate = 'local sites={} for _,m in scene:GetChildren() do if m:IsA("Model") and m.Name:sub(1,12)=="EconomySite_" '+
        'and m:GetAttribute("PortId")==id and m:GetAttribute("DevelopmentTier")=='+level+' and m:GetAttribute("BuildState")=="complete" then '+
        'for _,p in m:GetDescendants() do if p:IsA("BasePart") and p.Transparency<0.95 and p.LocalTransparencyModifier<0.95 '+
        'and (not p:IsA("MeshPart") or p.MeshId~="") then table.insert(sites,m) break end end end end ';
      const lensStart = camera.code.indexOf('assert(#sites>0,"TOWN_ECONOMY_CAPTURE_MISSING")');
      if (lensStart < 0) throw Error('STUDIO_PORT_ECONOMY_CAMERA_ANCHOR');
      steps.push({...camera,label:'port_'+tag+'_economy',code:auditPrefix+predicate+camera.code.slice(lensStart)},wait,{...capture,name:'port_'+tag+'_'+capture.name});
    } else {
      // This is applicability, not a passing image. Also fail on an
      // unexpectedly present/malformed economy fixture rather than hiding it.
      steps.push({type:'luau',ctx:'Client',label:'port_'+tag+'_economy',code:auditPrefix+
        'assert(scene:GetAttribute("CityEconomicSiteCount")==0,"PORT_SURVEY_ECONOMY_LOCK_STATE:"..id) '+
        'for _,m in scene:GetChildren() do assert(not (m:IsA("Model") and m.Name:sub(1,12)=="EconomySite_"),"PORT_SURVEY_ECONOMY_LOCK_MODEL:"..id) end '+
        'return "PORT_SURVEY_ECONOMY "..id.." NOT_RUN locked_at_tier_'+level+'"'});
    }
  }
}
steps.push({type:'luau',ctx:'Server',code:portPriority+'core:SetAttribute(key,nil) assert(core:GetAttribute(key)==nil,"PORT_SURVEY_PRIORITY_NOT_RESTORED") return "PORT_SURVEY_PRIORITY_RESTORED"'});
const planned = errorOnly ? 0 : selected.length * conditions.reduce((n, condition) => n + names.length + Number(expectsEconomyCamera(condition)), 0);
if (steps.filter(row => row.type === 'capture').length !== planned) throw Error('STUDIO_PORT_CAPTURE_COUNT_MISMATCH');
fs.writeFileSync(out, JSON.stringify(steps));
console.log('STUDIO_PORT_BATCH=' + batch + ' PORTS=' + selected.join(',') + ' CONDITIONS='+conditions.length+' PLANNED_FRAMES=' + planned + (errorOnly ? ' MODE=ERROR_ONLY FIXTURE='+(fixturePick||'ALL') : ''));
