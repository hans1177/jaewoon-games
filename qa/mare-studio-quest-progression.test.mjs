import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {spawnSync} from 'node:child_process';

const script = new URL('../roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-quest-progression.json', import.meta.url);
const rows = JSON.parse(fs.readFileSync(script,'utf8'));
const code = (label) => {
  const row = rows.find(r => r.label === label);
  assert(row?.type === 'luau');
  return row.code;
};

test('quest survey runs on the real isolated title/Journal entry and schedules no normal frames', () => {
  assert.equal(rows[0].label, 'quest-isolated-fresh');
  assert.equal(rows.at(-1).label, 'quest-progression-seal');
  assert.equal(rows.filter(r => r.type === 'capture').length, 0);
  assert.equal(rows.filter(r => r.type === 'click_from_luau' && !r.optional).length, 4);
  assert.equal(rows.filter(r => r.type === 'click_from_luau' && r.optional).length, 2);
  const whole=rows.map(r=>r.code || '').join('\n');
  const forbidden = whole.match(/StudioQAInvoke|QAGrant|SetAttribute\(['"](?:DevCall|DevStory)|:InvokeServer\(['"]NewGame/);
  assert.equal(forbidden?.[0],undefined);
});

const luau=process.env.LUAU_DIR ? path.join(process.env.LUAU_DIR,'luau') : 'luau';
const hasLuau=spawnSync(luau,['--help'],{encoding:'utf8'}).status===0;

test('exact Studio checkpoint code isolates UI failure, rejects unproved and repeated rewards, and fails closed on a live place', {skip: !hasLuau}, () => {
  const source=`
local runtime = assert(loadstring(${JSON.stringify(code('quest-run-checkpoints'))}))
local seal = assert(loadstring(${JSON.stringify(code('quest-progression-seal'))}))
local setup = assert(loadstring(${JSON.stringify(code('quest-isolated-fresh'))}))
local function example(mode)
 local done=false
 local coins,fame=100,7
 local calls={}
 local out=nil
 local view
 local q={cases={start={status="PASS"},journal={status="PASS"},journal_link={status="PASS"}},baseline={coins=coins,fame=fame,doneCount=1}}
 local function snap(receipt)
  local completed={{id="intro_tavern_1"}}
  if done then table.insert(completed,{id="intro_tavern_2",receipt=receipt}) end
  return {
   player={coins=coins,fame=fame,portId="rouen"},
   quests={doneCount=#completed,done=completed,active={},available=if done then {} else {{id="intro_tavern_2",progress=0,amount=1}},localOpen={{id="q_coal_run"}}},
   companions={stations={{id="mate",seatId="local_starter"}}}
  }
 end
 local function invoke(_,op,payload)
  table.insert(calls,op)
  if op=="State" then return {ok=true,view=snap()} end
  if op=="Claim" then
   assert(payload.questId=="intro_tavern_2")
   if not done and mode=="early" then coins+=60;return {ok=true,view=snap()} end
   return {ok=false,message=if done then "이미 끝났어요" else "아직 실제 조건을 채우지 못했어요",view=snap()}
  end
  assert(op=="ConfirmFirstStation" and payload.station=="mate" and payload.companionId=="local_starter")
  if done then
   if mode=="duplicate" then coins+=60 end
   return {ok=false,message="이미 끝났어요",view=snap()}
  end
  done=true
  coins+=60;fame+=2
  return {ok=true,message="checked",view=snap(if mode=="receipt_missing" then nil else {coins=60,fame=2,career="adventure",xp=10})}
 end
 local rs={Shared={Quests="defs",Specialties="specialties"},FindFirstChild=function(_,k) assert(k=="GameAction");return {InvokeServer=invoke} end}
 local visible={IsA=function(_,kind) return kind=="GuiButton" end,Visible=true,AbsoluteSize={X=90,Y=40}}
 local layer=if mode=="ui_missing" then nil else {
  Enabled=true,FindFirstChild=function(_,k) assert(k=="StoryRows");return {
   FindFirstChild=function(_,id) assert(id=="StoryRow_local:q_coal_run");return visible end
  } end
 }
 local services={
  RunService={IsStudio=function() return true end,IsClient=function() return true end},
  ReplicatedStorage=rs,
  Players={LocalPlayer={PlayerGui={FindFirstChild=function(_,id) assert(id=="CardAcquisitionWindow");return layer end}}},
  HttpService={JSONEncode=function(_,value) out=value;return "mock-observed-summary" end},
 }
 local game={GameId=if mode=="live_place" then 100 else 0,PlaceId=0,GetService=function(_,id) return assert(services[id],id) end}
 local env=setmetatable({_G={MareQuestQa=q},game=game,task={wait=function() end},require=function(k)
  if k=="specialties" then return {OriginCompanionByNation={france={id="local_starter"}}} end
  assert(k=="defs")
  return {ById={intro_tavern_2={id="intro_tavern_2",rewardCoins=60,rewardFame=2,rewardCareer="adventure",rewardXp=10},q_coal_run={id="q_coal_run",portId="rouen"}}}
 end},{__index=getfenv()})
 if mode=="live_place" then
  setfenv(setup,env)
  local ok,e=pcall(setup)
  assert(not ok and tostring(e):find("QUEST_QA_NEEDS_UNPUBLISHED_LOCAL_PLACE",1,true) and #calls==0)
  return
 end
 setfenv(runtime,env)
 assert(runtime()=="QUEST_QA_RESULT mock-observed-summary" and #out==11)
 local by={}
 for _,row in out do by[row.id]=row.status end
 setfenv(seal,env)
 local ok,e=pcall(seal)
 if mode=="ok" then
  assert(ok and e=="QUEST_QA_CHECKPOINT_PASS:11" and by.single_reward=="PASS")
  local before=#calls
  runtime()
  assert(#calls==before,"reconnect replay must not invoke another server action")
 elseif mode=="ui_missing" then
  assert(not ok and by.local_visible=="FAIL" and by.progression=="PASS" and by.retry_no_reward=="PASS")
 elseif mode=="early" then
  assert(not ok and by.premature_rejected=="FAIL" and by.progression=="NOT_RUN" and by.retry_no_reward=="NOT_RUN")
 elseif mode=="receipt_missing" then
  assert(not ok and by.progression=="PASS" and by.single_reward=="FAIL")
 elseif mode=="duplicate" then
  assert(not ok and by.single_reward=="PASS" and by.retry_no_reward=="FAIL")
 end
 if not ok then assert(tostring(e):find("QUEST_QA_CHECKPOINT_FAILED:",1,true)) end
end
for _,mode in {"ok","ui_missing","early","receipt_missing","duplicate","live_place"} do example(mode) end
print("quest exact checkpoint fixture: six cases")
`;
  const folder=fs.mkdtempSync(path.join(os.tmpdir(),'mare-quest-studio-'));
  try {
    const file=path.join(folder,'fixture.luau');
    fs.writeFileSync(file,source);
    const result=spawnSync(luau,[file],{cwd:folder,encoding:'utf8',timeout:12000});
    assert.equal(result.status,0,result.error?.message || result.stderr || result.stdout);
    assert.match(result.stdout,/six cases/);
  } finally {
    fs.rmSync(folder,{recursive:true,force:true});
  }
});
