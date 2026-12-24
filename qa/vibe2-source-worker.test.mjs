// 파일명: qa/vibe2-source-worker.test.mjs
// 역할: Vibe2 텍스트 source worker의 격리, 책임 파일 경계, 웹 유지보수, 바이너리 차단과 안전 편집 일치를 검증한다.

import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import http from 'node:http';
import {buildInternalAssetSourceUsageContract,selectWeb3dEngine,deterministicRobloxNativeRepairCandidate,prioritizeVerifiedStudioNativeRepair,focusedSymbolContext,requestLocalModel,normalizeResponsibleFiles} from '../tools/vibe2-source-worker.mjs';
import {buildAllGameDynamicLibraryBindingPlan} from '../tools/vibe2-asset-production-plan.mjs';
import {playerFacingInspectionPromptLines} from '../tools/company-build-up-directive.mjs';
import {PLAYABLE_IMPROVEMENT_IDS,evaluatePlayableImprovementSourceProof} from '../tools/company-playable-improvement-source-proof.mjs';
import {compileVibeCentralWorkContract,loadCentralPolicySnapshot} from '../tools/vibe2-central-work-contract.mjs';

test('Roblox coding source reader prioritizes only current approved quality owner without changing file permission',()=>{
 const root='roblox-games/magic-forest';
 const originals=[root+'/shared/GameConfig.luau',root+'/server/Game.server.luau',root+'/client/Game.client.luau'];
 const directive={version:1,directiveId:'forest-verified-work',gameId:'magic-forest',sourceRoot:root,
  robloxHolisticQualityPlan:{gameId:'magic-forest',sourceRoot:root,autonomousWorkUnit:{
   id:'CURRENT_CAUSAL_FAILURE',priority:'P0',mode:'REPAIR_CURRENT_CAUSAL_FAILURE_FIRST',
   sourceFiles:[root+'/client/Game.client.luau',root+'/server/Game.server.luau',
    'roblox-games/other/client/Game.client.luau',root+'/../other/server/Game.server.luau']
  }}};
 const order={target:'roblox',gameId:'magic-forest',source:{root,responsibleFiles:originals},
  selectedTask:{gameId:'magic-forest',sourceRoot:root,buildUpDirectiveId:'forest-verified-work',buildUpDirective:directive}};
 const originalRelative=['shared/GameConfig.luau','server/Game.server.luau','client/Game.client.luau'];
 const ranked=normalizeResponsibleFiles(order,root,'roblox');
 assert.deepEqual(ranked,['client/Game.client.luau','server/Game.server.luau','shared/GameConfig.luau']);
 assert.deepEqual([...ranked].sort(),[...originalRelative].sort(),'priority may not add or drop allowed files');
 assert.deepEqual(normalizeResponsibleFiles({...order,gameId:'other'},root,'roblox'),originalRelative);
 assert.deepEqual(normalizeResponsibleFiles({...order,selectedTask:{...order.selectedTask,
  buildUpDirective:{...directive,version:undefined}}},root,'roblox'),originalRelative,
  'missing directive version cannot force owner prioritization');
 assert.deepEqual(normalizeResponsibleFiles({...order,selectedTask:{...order.selectedTask,buildUpDirectiveId:'not-current'}},root,'roblox'),originalRelative);
 assert.deepEqual(normalizeResponsibleFiles({...order,selectedTask:{...order.selectedTask,sourceRoot:'roblox-games/other'}},root,'roblox'),originalRelative);
 assert.deepEqual(normalizeResponsibleFiles({...order,selectedTask:{...order.selectedTask,buildUpDirective:{
  ...directive,robloxHolisticQualityPlan:{...directive.robloxHolisticQualityPlan,
   autonomousWorkUnit:{id:'OTHER_GAME',sourceFiles:['roblox-games/other/client/Game.client.luau']}}
 }}},root,'roblox'),originalRelative);
});

test('Roblox source priority ignores advisory owner not in current work order and internal asset work',()=>{
 const root='roblox-games/forest-scope';
 const files=[root+'/server/Game.server.luau',root+'/client/Game.client.luau'];
 const quality={gameId:'forest-scope',sourceRoot:root,autonomousWorkUnit:{
  id:'UI_HUD_MENUS',mode:'REVIEW_DESIGN_SOURCE_GAP_THEN_REPAIR',sourceFiles:[root+'/server/NotAllowed.server.luau']}};
 const order={target:'roblox',gameId:'forest-scope',source:{root,responsibleFiles:files},
  selectedTask:{gameId:'forest-scope',sourceRoot:root,buildUpDirectiveId:'quality-1',
   buildUpDirective:{version:1,directiveId:'quality-1',sourceRoot:root,robloxHolisticQualityPlan:quality}}};
 assert.deepEqual(normalizeResponsibleFiles(order,root,'roblox'),['server/Game.server.luau','client/Game.client.luau']);
 const asset={...order,source:{...order.source,internalAssetMotion:true}};
 assert.deepEqual(normalizeResponsibleFiles(asset,root,'roblox'),['server/Game.server.luau','client/Game.client.luau']);
});

test('source coder keeps reserved helper functions ahead of noisy graph evidence without widening file writes',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-helper-focus-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const file=path.join(root,'core.js');
 const source=[
  'function primary(){return targetHelper();}',
  ...Array.from({length:30},(_,i)=>'function noise'+i+'(){return '+i+';}'),
  'function targetHelper(){return 42;}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const graphNodes=Array.from({length:22},(_,i)=>({name:'noise'+i}));
 const contract={
  responsibilityConfidence:'HIGH',
  primaryTargets:['primary'],
  responsibilityGraph:{relevantNodes:graphNodes},
  reservedHelperEditPlan:{reservedHelperEdits:[
   {file:'core.js',symbol:'targetHelper',writableWithinExistingReservation:true},
   {file:'outside.js',symbol:'unreservedHelper',writableWithinExistingReservation:true}
  ]},
  allowedDependentSymbolsOrSystems:['targetHelper','unreservedHelper']
 };
 const focused=focusedSymbolContext(root,'web',['core.js'],{editContract:contract});
 assert.ok(focused&&focused.files.length>0);
 assert.ok(focused.files.some(x=>x.content.includes('function targetHelper()')));
 assert.ok(focused.files.every(x=>x.path==='core.js'&&x.editable===true));
 assert.equal(focused.exactSourceWindows,true);
 assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('large multi-file change keeps first source tail and next owner in a 48KB context',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-big-context-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const original='function primary(){\n'+('  const decoration = 1;\n'.repeat(4500))+'  return 42;\n}\n';
 const second='function secondary(){return 9;}\n';
 fs.writeFileSync(path.join(root,'a.js'),original);
 fs.writeFileSync(path.join(root,'b.js'),second);
 const context=focusedSymbolContext(root,'web',['a.js','b.js'],{editContract:{
   responsibilityConfidence:'HIGH',primaryTargets:['primary','secondary']
 }});
 assert.ok(context);assert.ok(context.bytes<=48000);
 assert.ok(context.files.some(x=>x.path==='a.js'&&x.content.includes('function primary()')));
 assert.ok(context.files.some(x=>x.path==='a.js'&&x.content.includes('return 42;')));
 assert.ok(context.files.some(x=>x.path==='b.js'&&x.content.includes('function secondary()')));
 assert.ok(context.files.every(x=>fs.readFileSync(path.join(root,x.path),'utf8').includes(x.content)));
 assert.equal(fs.readFileSync(path.join(root,'a.js'),'utf8'),original);
});

test('focused context reserves space for two distant core functions in one large file',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-owner-focus-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const source='function alpha(){\n'+('  const spam = 1;\n'.repeat(4800))+'  return 1;\n}\n'+
   'function omega(){return 2;}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const ctx=focusedSymbolContext(root,'web',['game.js'],{
   editContract:{responsibilityConfidence:'HIGH',primaryTargets:['alpha','omega']}
 });
 assert.ok(ctx);
 assert.ok(ctx.bytes<=48000);
 assert.ok(ctx.files.some(x=>x.content.includes('function alpha()')));
 assert.ok(ctx.files.some(x=>x.content.includes('function omega()')));
 assert.ok(ctx.files.some(x=>x.content.includes('return 1;')));
 assert.ok(ctx.files.every(x=>source.includes(x.content)));
});

test('focused context prefers a late real target over eight irrelevant earlier state anchors',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-responsible-priority-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const chunks=['const saving = 1;'];
 for(let i=0;i<14;i++)chunks.push('const memory'+i+'=1;\n'+('x'.repeat(500))+'\n');
 chunks.push('function actualOwner(){return 42;}');
 const code=chunks.join('\n');
 fs.writeFileSync(path.join(root,'state.js'),code);
 const ctx=focusedSymbolContext(root,'web',['state.js'],{
  editContract:{responsibilityConfidence:'HIGH',primaryTargets:['actualOwner'],
   semanticDiffBudget:{saveKeysMustRemainCompatible:Array.from({length:8},(_,i)=>'memory'+i)}}
 });
 assert.ok(ctx&&ctx.files.some(x=>x.content.includes('function actualOwner()')));
 assert.ok(ctx.files.every(x=>code.includes(x.content)));
});

test('Vibe primary source coverage rejects ungrounded symbols in comments or strings',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-grounded-owner-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const file=path.join(root,'game.js');
 fs.writeFileSync(file,'// fakeOwner\nconst story="fakeOwner();";\nfunction realOwner(){return 1;}\n');
 const get=primaryTargets=>focusedSymbolContext(root,'web',['game.js'],{
  editContract:{responsibilityConfidence:'HIGH',primaryTargets}
 });
 assert.equal(get(['fakeOwner']),null,'comments and strings cannot authorize a primary source owner');
 assert.equal(get(['realOwner','fakeOwner']),null,'missing required owner cannot silently disappear');
 const real=get(['realOwner']);
 assert.ok(real?.ownerCoverageVerified);
 assert.equal(real.requiredOwnerCount,1);
 assert.equal(real.verifiedOwnerCount,1);
 assert.ok(real.files.some(row=>row.content.includes('function realOwner()')));
});

test('Vibe context cannot silently omit the seventeenth required owner under symbol budget',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-coverage-budget-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const names=Array.from({length:17},(_,i)=>'owned'+i);
 fs.writeFileSync(path.join(root,'game.js'),names.map(name=>
   'function '+name+'(){return 1;}').join('\n'));
 assert.equal(focusedSymbolContext(root,'web',['game.js'],{
  editContract:{responsibilityConfidence:'HIGH',primaryTargets:names}
 }),null);
});

test('Vibe source context rejects two editable owners with the same function name',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-duplicate-primary-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 fs.writeFileSync(path.join(root,'first.js'),'function perform(){return "first";}\n');
 fs.writeFileSync(path.join(root,'second.js'),'function perform(){return "second";}\n');
 const editContract={responsibilityConfidence:'HIGH',primaryTargets:['perform']};
 assert.equal(focusedSymbolContext(root,'web',['first.js','second.js'],{editContract}),null,
   'two editable owners must never be selected by filename order');
 const safe=focusedSymbolContext(root,'web',['first.js'],{
   contextFiles:['second.js'],editContract
 });
 assert.ok(safe?.ownerCoverageVerified,'read-only dependency must not create a second writer');
 assert.equal(safe.requiredOwnerCount,1);
 assert.equal(safe.verifiedOwnerCount,1);
 assert.ok(safe.files.some(row=>row.path==='second.js'&&row.editable===false));
});

// [무모델] 기존 액션을 직접 재사용하는 모바일 조작 생성과 거부 경계.
test('no-model Roblox generates touch controls from exact existing native action callbacks',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-touch-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'));
  const file=path.join(root,'client/Main.client.luau');
  const source=[
    'local CAS = game:GetService("ContextActionService")',
    'local function attack(_, state)',
    '  if state == Enum.UserInputState.Begin then remote:FireServer("attack") end',
    '  return Enum.ContextActionResult.Sink',
    'end',
    'CAS:BindAction("Attack", attack, false, Enum.KeyCode.F, Enum.KeyCode.ButtonX)',
    'CAS:BindAction("Interact", attack, false, Enum.KeyCode.E)',
    ''
  ].join('\n');
  const generate=(text,order={target:'roblox',goal:'모바일 터치 조작 생성'},files=['client/Main.client.luau'])=>{
    fs.writeFileSync(file,text);
    return deterministicRobloxNativeRepairCandidate({order,sourceRoot:root,responsibleFiles:files});
  };
  const candidate=generate(source);
  assert.equal(candidate.deterministicRobloxNativeRepair,'EXISTING_ACTION_NATIVE_TOUCH_BUTTONS');
  assert.equal(candidate.edits.length,2);
  let result=source;
  for(const edit of candidate.edits){
    assert.equal(result.split(edit.find).length,2);
    result=result.replace(edit.find,edit.replace);
  }
  assert.equal(result,source.replaceAll(', false,',', true,'));
  assert.equal(generate(result),null,'a second generation must not invent another action');
  assert.deepEqual(candidate.newFiles,[]);
  assert.equal(fs.readFileSync(file,'utf8'),result,'candidate generation itself never writes gameplay');
  assert.equal(generate(source,{target:'web',goal:'mobile touch'}),null);
  assert.equal(generate(source,{target:'roblox',goal:'save stability'}),null);
  assert.equal(generate(source,undefined,['../client/Main.client.luau']),null);
  for(const text of [
    '--[=[\n'+source+'\n]=]',
    'local example = [==[\n'+source+'\n]==]',
    source.replace('local function attack','local function other'),
    source.replace('ContextActionService','UserInputService'),
    source+'\nCAS = otherService',
    source+'\nattack = otherCallback',
    source+'\nCAS:UnbindAction("Attack")\nCAS:UnbindAction("Interact")',
    source.replaceAll('CAS:BindAction','-- CAS:BindAction')
  ])assert.equal(generate(text),null,'unproven or ambiguous action must remain unavailable');
});

test('no-model Roblox engine rejects one candidate then validates a different existing function without writing sources',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-native-engine-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'));
  const make=(name)=>[
    'local score = 0',
    'local function '+name+'()',
    '  score += 2',
    'end',
    'local '+name+'Button = Instance.new("TextButton")',
    name+'Button.Parent = hud',''
  ].join('\n');
  const first=make('attack'),second=make('interact');
  fs.writeFileSync(path.join(root,'client/First.client.luau'),first);
  fs.writeFileSync(path.join(root,'client/Second.client.luau'),second);
  const files=['client/First.client.luau','client/Second.client.luau'];
  const seen=[];
  const selected=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'모바일 버튼 연결'},sourceRoot:root,
    responsibleFiles:[...files,files[0]],sourceRootRelative:'roblox-games/demo',candidateValidator:candidate=>{
      const file=candidate.edits[0].path;seen.push(file);
      if(file===files[0])throw new Error('ROBLOX_TEST_REPRODUCED_FAILURE');
      return {pass:true,runtimeVerified:false};
    }});
  assert.deepEqual(seen,files);
  assert.equal(selected.deterministicRobloxNativeRepair,'EXISTING_FUNCTION_GUI_BINDING');
  assert.equal(selected.deterministicSelection.candidateCount,2);
  assert.deepEqual(selected.deterministicSelection.attempts.map(row=>row.status),['REJECTED','VALIDATED']);
  assert.equal(selected.deterministicSelection.attempts[0].reasonCode,'ROBLOX_TEST_REPRODUCED_FAILURE');
  assert.match(selected.deterministicSelection.attempts[1].sources[0].sha256,/^[a-f0-9]{64}$/);
  assert.equal(selected.deterministicSelection.runtimeVerified,false);
  assert.equal(fs.readFileSync(path.join(root,files[0]),'utf8'),first);
  assert.equal(fs.readFileSync(path.join(root,files[1]),'utf8'),second);
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'mobile button'},sourceRoot:root,
    responsibleFiles:files,candidateValidator:()=>({pass:false})}),error=>{
      assert.equal(error.vibe2DeterministicSelection.status,'ALL_CANDIDATES_REJECTED');
      assert.equal(error.vibe2DeterministicSelection.selectedFingerprint,null);
      assert.equal(error.vibe2DeterministicSelection.attempts.length,2);
      return true;
    });
  let clock=0;t.mock.method(Date,'now',()=>clock);
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'mobile button'},sourceRoot:root,
    responsibleFiles:files,candidateValidator:()=>{
      clock+=1000000;throw new Error('REJECT_WITHIN_EXISTING_TIME_BUDGET');
    }}),error=>{
      assert.equal(error.vibe2DeterministicSelection.status,'VALIDATION_BUDGET_EXHAUSTED');
      assert.equal(error.vibe2DeterministicSelection.attempts.length,1);
      assert.equal(error.vibe2DeterministicSelection.selectedFingerprint,null);
      return true;
    });
});

test('no-model Roblox engine refuses ambiguous function bindings and duplicate handler generation',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-native-binding-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));fs.mkdirSync(path.join(root,'client'));
  const file='client/Main.client.luau';
  const source='local function attack()\n  remote:FireServer("attack")\nend\nlocal attackButton = Instance.new("ImageButton")\nattackButton.Parent = hud\n';
  const generate=text=>{
    fs.writeFileSync(path.join(root,file),text);
    return deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'mobile button'},sourceRoot:root,responsibleFiles:[file]});
  };
  const raw=generate(source);
  assert.equal(raw.deterministicSelection.status,'SOURCE_GROUNDED_UNVALIDATED');
  const patched=source.replace(raw.edits[0].find,raw.edits[0].replace);
  assert.equal(patched,source.replace('attackButton.Parent = hud','attackButton.Parent = hud\nattackButton.Activated:Connect(attack)'));
  assert.equal(generate(patched),null);
  for(const text of [
    source.replace('attack()','attack(target)'),
    source.replace('attack()','different()'),
    'if allowed then\n'+source+'end',
    '--[=[\n'+source+'\n]=]',
    'local example = `\n'+source+'\n`',
    '--[[\n'+source,
    'local function outer()\n'+source+'end\n',
    source+'attack = other\n',
    source+'local alias = attackButton\n',
    source+'CommonUI.Bind(attackButton)\n',
    source+'attackButton.Activated:Connect(other)\n',
    source+'local function attack() end\n',
    source.replace('local function attack()\n  remote:FireServer("attack")\nend\n','')+'local function attack() end\n'
  ])assert.equal(generate(text),null,'the engine must not guess a callback or duplicate existing binding');
  assert.equal(generate('local button = Instance.new("TextButton")\n--[[\nbutton.MouseButton1Click:Connect(function() end)\n]]'),null);
});

test('no-model Roblox engine detects source drift and continues only on untouched responsible files',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-native-drift-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));fs.mkdirSync(path.join(root,'client'));
  const files=['client/A.client.luau','client/B.client.luau','client/C.client.luau'];
  const source='local button = Instance.new("TextButton")\nbutton.MouseButton1Click:Connect(function() end)\n';
  for(const file of files)fs.writeFileSync(path.join(root,file),source);
  let calls=0;
  const result=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'mobile button'},sourceRoot:root,
    responsibleFiles:files,candidateValidator:()=>{
      calls++;
      if(calls===1){fs.appendFileSync(path.join(root,files[1]),'-- another worker changed this file\n');throw new Error('FIRST_REJECTED');}
      return {pass:true};
    }});
  assert.equal(calls,2,'a stale candidate must never reach the validator');
  assert.deepEqual(result.deterministicSelection.attempts.map(row=>row.status),['REJECTED','REJECTED','VALIDATED']);
  assert.equal(result.deterministicSelection.attempts[1].reasonCode,'DETERMINISTIC_SOURCE_REVISION_CHANGED');
  assert.equal(result.normalizedCandidate.edits[0].path,files[2]);
  fs.writeFileSync(path.join(root,files[0]),source);
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'mobile button'},sourceRoot:root,
    responsibleFiles:[files[0]],candidateValidator:()=>{
      fs.appendFileSync(path.join(root,files[0]),'-- concurrent write during validation\n');
      return {pass:true};
    }}),error=>{
      assert.equal(error.vibe2DeterministicSelection.attempts[0].reasonCode,'DETERMINISTIC_SOURCE_REVISION_CHANGED');
      assert.equal(error.vibe2DeterministicSelection.selectedFingerprint,null);
      return true;
    });
});

test('no-model Roblox generated button executes its original callback in isolated Luau',t=>{
  const compiler=process.env.VIBE2_TEST_LUAU_COMPILER;
  if(!compiler){t.skip('isolated Luau executor is provided by the existing practice CI job');return;}
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-native-luau-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));fs.mkdirSync(path.join(root,'client'));
  const file='client/Main.client.luau';
  const source='local score = 0\nlocal function attack()\n  score += 2\nend\nlocal attackButton = Instance.new("TextButton")\nattackButton.Parent = hud\n';
  fs.writeFileSync(path.join(root,file),source);
  const broken='client/Broken.client.luau';
  fs.writeFileSync(path.join(root,broken),'local button = Instance.new("TextButton")\nbutton.MouseButton1Click:Connect(function() end))\n');
  const raw=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'mobile button'},sourceRoot:root,
    responsibleFiles:[broken,file],candidateValidator:candidate=>validateCandidateSyntax({candidate,sourceRoot:root,target:'roblox',luauCompiler:compiler})});
  assert.equal(raw.deterministicSelection.attempts[0].status,'REJECTED','the real Luau compiler must reject the broken first source');
  assert.equal(raw.deterministicSelection.attempts[1].status,'VALIDATED');
  assert.equal(raw.normalizedCandidate.edits[0].path,file);
  const patched=source.replace(raw.edits[0].find,raw.edits[0].replace);
  const harness=[
    'local callback = nil',
    'local hud = {}',
    'local Instance = {new = function(className)',
    '  assert(className == "TextButton")',
    '  return {Activated = {Connect = function(_, fn) assert(callback == nil); callback = fn end}}',
    'end}',
    patched,
    'assert(score == 0)',
    'assert(type(callback) == "function")',
    'callback(); assert(score == 2)',
    'callback(); assert(score == 4)',
    'print("SOURCE_CALLBACK_CAUSAL_REPLAY=PASS")'
  ].join('\n');
  const script=path.join(root,'causal.luau');fs.writeFileSync(script,harness);
  execFileSync(compiler,['--null',script],{encoding:'utf8',timeout:15000});
  const runtime=path.join(path.dirname(compiler),process.platform==='win32'?'luau.exe':'luau');
  assert.match(execFileSync(runtime,[script],{encoding:'utf8',timeout:15000}),/SOURCE_CALLBACK_CAUSAL_REPLAY=PASS/);
});

// [게임 로직 합성] 설정의 행동 계약과 기존 서버 함수의 교차 증거.
const NATIVE_ACTION_CONFIG=[
  'local Config = {',
  '  Actions = {',
  '    SCOUT = "SCOUT",',
  '    ATTACK = "ATTACK",',
  '  },',
  '  RemoteName = "GameAction",',
  '  RateLimitSeconds = 0.18,',
  '}',
  'return table.freeze(Config)',''
].join('\n');
const NATIVE_ACTION_SOURCE=[
  'local ReplicatedStorage = game:GetService("ReplicatedStorage")',
  'local Shared = ReplicatedStorage:WaitForChild("Shared")',
  'local Config = require(Shared:WaitForChild("GameConfig"))',
  'local remote = ReplicatedStorage:WaitForChild(Config.RemoteName)',
  'local lastAction = {}',
  'local function scout(player)',
  '  player.scouts += 1',
  'end',
  'local function attack(player)',
  '  if player.gold < 3 then return end',
  '  player.gold -= 3',
  '  player.damage += 7',
  'end',
  'local handlers = {',
  '  [Config.Actions.SCOUT] = scout,',
  '}',
  'remote.OnServerEvent:Connect(function(player, action)',
  '  if typeof(action) ~= "string" then return end',
  '  local handler = handlers[action]',
  '  if typeof(handler) ~= "function" then return end',
  '  local now = os.clock()',
  '  local previous = lastAction[player] or 0',
  '  if now - previous < Config.RateLimitSeconds then return end',
  '  lastAction[player] = now',
  '  handler(player)',
  'end)',''
].join('\n');

test('no-model Roblox gameplay engine completes approved server action contracts without changing game rules',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-gameplay-contract-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau',config='shared/GameConfig.luau';
  fs.writeFileSync(path.join(root,file),NATIVE_ACTION_SOURCE);fs.writeFileSync(path.join(root,config),NATIVE_ACTION_CONFIG);
  const order={target:'roblox',goal:'기존 전투 행동 누락 복구'};
  const candidate=deterministicRobloxNativeRepairCandidate({order,sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>({pass:true})});
  assert.equal(candidate.deterministicRobloxNativeRepair,'APPROVED_SERVER_ACTION_COMPLETION');
  assert.deepEqual(candidate.semanticGrounding.bindings,[{actionKey:'ATTACK',actionId:'ATTACK',function:'attack'}]);
  assert.deepEqual(candidate.readDependencies,[config]);
  assert.deepEqual(candidate.deterministicSelection.attempts[0].sources.map(row=>row.path),[file,config]);
  const edit=candidate.edits[0],patched=NATIVE_ACTION_SOURCE.replace(edit.find,edit.replace);
  assert.equal(patched,NATIVE_ACTION_SOURCE.replace('  [Config.Actions.SCOUT] = scout,','  [Config.Actions.SCOUT] = scout,\n  [Config.Actions.ATTACK] = attack,'));
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),NATIVE_ACTION_SOURCE);
  assert.equal(fs.readFileSync(path.join(root,config),'utf8'),NATIVE_ACTION_CONFIG);
  fs.writeFileSync(path.join(root,file),patched);
  assert.equal(deterministicRobloxNativeRepairCandidate({order,sourceRoot:root,responsibleFiles:[file]}),null,'replay must not duplicate actions');
  fs.writeFileSync(path.join(root,file),NATIVE_ACTION_SOURCE);
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({order,sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>{
    fs.appendFileSync(path.join(root,config),'-- changed by another worker\n');return {pass:true};
  }}),error=>{
    assert.equal(error.vibe2DeterministicSelection.attempts[0].reasonCode,'DETERMINISTIC_SOURCE_REVISION_CHANGED');
    return true;
  });
});

test('no-model Roblox gameplay engine binds each candidate to the configuration version it actually analyzed',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-gameplay-snapshot-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const files=['server/A.server.luau','server/B.server.luau'];
  const configFile=path.join(root,'shared/GameConfig.luau');
  for(const file of files)fs.writeFileSync(path.join(root,file),NATIVE_ACTION_SOURCE);
  fs.writeFileSync(configFile,NATIVE_ACTION_CONFIG);
  const read=fs.readFileSync;let reads=0;
  t.mock.method(fs,'readFileSync',function(file,...options){
    if(String(file)===configFile&&options[0]==='utf8'&&++reads===2){
      fs.writeFileSync(configFile,NATIVE_ACTION_CONFIG.replace('ATTACK = "ATTACK"','ATTACK = "ATTACK_CHANGED"'));
    }
    return read.call(this,file,...options);
  });
  const result=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,
    responsibleFiles:files,candidateValidator:()=>({pass:true})});
  assert.deepEqual(result.deterministicSelection.attempts.map(row=>row.status),['REJECTED','VALIDATED']);
  assert.equal(result.deterministicSelection.attempts[0].reasonCode,'DETERMINISTIC_SOURCE_REVISION_CHANGED');
  assert.equal(result.semanticGrounding.bindings[0].actionId,'ATTACK_CHANGED');
  assert.notEqual(result.deterministicSelection.attempts[0].sources[1].sha256,result.deterministicSelection.attempts[1].sources[1].sha256);
});

test('no-model Roblox gameplay engine refuses guessed actions unsafe dispatchers and ambiguous server scope',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-gameplay-refuse-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau',config='shared/GameConfig.luau';
  const generate=(source,cfg=NATIVE_ACTION_CONFIG,target='roblox')=>{
    fs.writeFileSync(path.join(root,file),source);fs.writeFileSync(path.join(root,config),cfg);
    return deterministicRobloxNativeRepairCandidate({order:{target,goal:'전투 행동 연결 구현'},sourceRoot:root,responsibleFiles:[file]});
  };
  assert.ok(generate(NATIVE_ACTION_SOURCE));
  assert.ok(generate(NATIVE_ACTION_SOURCE.replace('local lastAction = {}','local lastAction = {}\nif not remote then remote = {} end')),'closed native initialization blocks remain usable');
  for(const source of [
    NATIVE_ACTION_SOURCE.replace('local function attack(player)','local function attack(player, target)'),
    NATIVE_ACTION_SOURCE.replace('local function attack(player)','local function different(player)'),
    NATIVE_ACTION_SOURCE.replace('  handler(player)','  handler(player, payload)'),
    NATIVE_ACTION_SOURCE.replace('  if typeof(action) ~= "string" then return end\n',''),
    NATIVE_ACTION_SOURCE.replace('  if now - previous < Config.RateLimitSeconds then return end\n',''),
    NATIVE_ACTION_SOURCE+'\nlocal alias = handlers',
    NATIVE_ACTION_SOURCE+'\nattack = other',
    NATIVE_ACTION_SOURCE+'\nShared = other',
    NATIVE_ACTION_SOURCE.replace('local function attack(player)','if allowed then\nlocal function attack(player)').replace('local handlers = {','end\nlocal handlers = {'),
    '--[[\n'+NATIVE_ACTION_SOURCE+'\n]]',
    NATIVE_ACTION_SOURCE.replace('local handlers = {','if allowed then\nlocal handlers = {').replace('remote.OnServerEvent','end\nremote.OnServerEvent'),
    NATIVE_ACTION_SOURCE.replace('[Config.Actions.SCOUT] = scout,','[Config.Actions.UNKNOWN] = scout,'),
    NATIVE_ACTION_SOURCE.replace('[Config.Actions.SCOUT] = scout,','[Config.Actions.SCOUT] = scout,\n  [Config.Actions.SCOUT] = scout,')
  ])assert.equal(generate(source),null,'only the known existing authority path may be completed');
  for(const cfg of [
    NATIVE_ACTION_CONFIG.replace('    ATTACK = "ATTACK",\n',''),
    NATIVE_ACTION_CONFIG.replace('ATTACK = "ATTACK"','ATTACK = "SCOUT"'),
    NATIVE_ACTION_CONFIG.replace('ATTACK = "ATTACK",','ATTACK = "ATTACK",\n    ATTACK = "SECOND",'),
    NATIVE_ACTION_CONFIG.replace('ATTACK = "ATTACK"','ATTACK = computed()'),
    NATIVE_ACTION_CONFIG.replace('return table.freeze(Config)','Config.Actions.ATTACK = "CHANGED"\nreturn table.freeze(Config)'),
    NATIVE_ACTION_CONFIG.replace('return table.freeze(Config)','return anotherConfig'),
    NATIVE_ACTION_CONFIG.replace('local Config = {','local Config = {\n Nested = {').replace('return table.freeze(Config)','}\nreturn table.freeze(Config)'),
    NATIVE_ACTION_CONFIG.replace('local Config = {','local Config = other\nlocal ActionsHolder = {'),
    NATIVE_ACTION_CONFIG.replace('local Config = {','local Config = {}\nlocal Other = {'),
    NATIVE_ACTION_CONFIG.replace('return table.freeze(Config)','local alias = Config\nreturn table.freeze(Config)')
  ])assert.equal(generate(NATIVE_ACTION_SOURCE,cfg),null,'unverified configuration cannot authorize a gameplay action');
  assert.equal(generate(NATIVE_ACTION_SOURCE,NATIVE_ACTION_CONFIG,'web'),null);
});

test('no-model Roblox gameplay generated server action preserves costs cooldown unknown-action rejection in isolated Luau',t=>{
  const compiler=process.env.VIBE2_TEST_LUAU_COMPILER;
  if(!compiler){t.skip('isolated Luau executor is provided by existing practice CI');return;}
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-gameplay-luau-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau';
  fs.writeFileSync(path.join(root,file),NATIVE_ACTION_SOURCE);fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),NATIVE_ACTION_CONFIG);
  const raw=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,responsibleFiles:[file],
    candidateValidator:candidate=>validateCandidateSyntax({candidate,sourceRoot:root,target:'roblox',luauCompiler:compiler})});
  const patched=NATIVE_ACTION_SOURCE.replace(raw.edits[0].find,raw.edits[0].replace);
  const harness=[
    'local now = 1',
    'local os = {clock = function() return now end}',
    'local callback = nil',
    'local channel = {OnServerEvent = {Connect = function(_, fn) callback = fn end}}',
    'local module = {}',
    'local shared = {WaitForChild = function(_, name) assert(name == "GameConfig"); return module end}',
    'local storage = {WaitForChild = function(_, name) if name == "Shared" then return shared end; assert(name == "GameAction"); return channel end}',
    'local game = {GetService = function(_, name) assert(name == "ReplicatedStorage"); return storage end}',
    'local require = function(value) assert(value == module); return (function()',
    NATIVE_ACTION_CONFIG,
    'end)() end',
    patched,
    'local player = {gold = 10, damage = 0, scouts = 0}',
    'callback(player, "ATTACK"); assert(player.gold == 7 and player.damage == 7)',
    'callback(player, "ATTACK"); assert(player.gold == 7 and player.damage == 7)',
    'now += 1; callback(player, "UNKNOWN"); assert(player.gold == 7 and player.damage == 7)',
    'callback(player, {}); assert(player.gold == 7 and player.damage == 7)',
    'callback(player, "SCOUT"); assert(player.scouts == 1)',
    'now += 1; player.gold = 2; callback(player, "ATTACK"); assert(player.gold == 2 and player.damage == 7)',
    'now += 1; player.gold = 8; callback(player, "ATTACK"); assert(player.gold == 5 and player.damage == 14)',
    'print("GAMEPLAY_CONTRACT_CAUSAL_REPLAY=PASS")'
  ].join('\n');
  const script=path.join(root,'gameplay.luau');fs.writeFileSync(script,harness);
  execFileSync(compiler,['--null',script],{encoding:'utf8',timeout:15000});
  const runtime=path.join(path.dirname(compiler),process.platform==='win32'?'luau.exe':'luau');
  assert.match(execFileSync(runtime,[script],{encoding:'utf8',timeout:15000}),/GAMEPLAY_CONTRACT_CAUSAL_REPLAY=PASS/);
});

// [의미 추적] 함수 이름 대신 실제 승인 행동 ID와 상태 쓰기 경로를 사용한다.
const OPAQUE_ACTION_CONFIG=[
  'local Config = {',
  '  Actions = {',
  '    { Id = "opaque-scout-3", Label = "정찰, 현재 상태 확인", Kind = "OBJECTIVE", Order = 1 },',
  '    { Id = "opaque-attack-7", Label = "공격, 비용을 보존", Kind = "COMBAT", Order = 2 },',
  '  },',
  '  RemoteName = "GameAction",',
  '  RateLimitSeconds = 0.18,',
  '}',
  'return table.freeze(Config)',''
].join('\n');
const OPAQUE_ACTION_SOURCE=[
  NATIVE_ACTION_SOURCE.slice(0,NATIVE_ACTION_SOURCE.indexOf('local function scout')),
  'local function writeValue(player, key, value)',
  '  player:SetAttribute(key, math.floor(value))',
  'end',
  'local function scopeHandler3(player)',
  '  player:SetAttribute("Scouts", player:GetAttribute("Scouts") + 1)',
  '  player:SetAttribute("LastApprovedScope", "opaque-scout-3")',
  'end',
  'local function scopeHandler7(player)',
  '  if player:GetAttribute("Gold") < 3 then return end',
  '  writeValue(player, "Gold", player:GetAttribute("Gold") - 3)',
  '  player:SetAttribute("Damage", player:GetAttribute("Damage") + 7)',
  '  player:SetAttribute("LastApprovedScope", "opaque-attack-7")',
  'end',
  'local handlers = {',
  '  ["opaque-scout-3"] = scopeHandler3,',
  '}',
  NATIVE_ACTION_SOURCE.slice(NATIVE_ACTION_SOURCE.indexOf('remote.OnServerEvent'))
].join('\n');

test('no-model Roblox gameplay engine traces opaque action identity and direct and helper state writes',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-opaque-actions-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau';
  fs.writeFileSync(path.join(root,file),OPAQUE_ACTION_SOURCE);fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),OPAQUE_ACTION_CONFIG);
  const order={target:'roblox',goal:'전투 행동 누락 복구'};
  const raw=deterministicRobloxNativeRepairCandidate({order,sourceRoot:root,responsibleFiles:[file]});
  assert.equal(raw.semanticGrounding.bindings.length,1);
  const binding=raw.semanticGrounding.bindings[0];
  assert.equal(binding.function,'scopeHandler7');
  assert.equal(binding.actionId,'opaque-attack-7');
  assert.equal(binding.identityEvidence,'EXISTING_LAST_APPROVED_SCOPE');
  assert.ok(binding.stateWrites.some(row=>row.attribute==='Gold'&&row.via==='writeValue'));
  assert.ok(binding.stateWrites.some(row=>row.attribute==='Damage'&&row.via==='DIRECT_PLAYER_ATTRIBUTE'));
  assert.ok(binding.stateWrites.every(row=>row.attribute!=='LastApprovedScope'));
  const patched=OPAQUE_ACTION_SOURCE.replace(raw.edits[0].find,raw.edits[0].replace);
  assert.equal(patched,OPAQUE_ACTION_SOURCE.replace('  ["opaque-scout-3"] = scopeHandler3,','  ["opaque-scout-3"] = scopeHandler3,\n  ["opaque-attack-7"] = scopeHandler7,'));
  fs.writeFileSync(path.join(root,file),patched);
  assert.equal(deterministicRobloxNativeRepairCandidate({order,sourceRoot:root,responsibleFiles:[file]}),null);
});

test('no-model Roblox gameplay engine refuses opaque marker-only functions and ambiguous or executable action data',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-opaque-refuse-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau';
  const generate=(source,config=OPAQUE_ACTION_CONFIG)=>{
    fs.writeFileSync(path.join(root,file),source);fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),config);
    return deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,responsibleFiles:[file]});
  };
  const markerOnly=OPAQUE_ACTION_SOURCE
    .replace('  writeValue(player, "Gold", player:GetAttribute("Gold") - 3)\n','')
    .replace('  player:SetAttribute("Damage", player:GetAttribute("Damage") + 7)\n','');
  for(const source of [
    markerOnly,
    markerOnly.replace('  player:SetAttribute("LastApprovedScope", "opaque-attack-7")','  player:SetAttribute("ActionSequence", 1)\n  player:SetAttribute("LastApprovedScope", "opaque-attack-7")'),
    OPAQUE_ACTION_SOURCE.replace('  player:SetAttribute("LastApprovedScope", "opaque-attack-7")','  -- player:SetAttribute("LastApprovedScope", "opaque-attack-7")'),
    OPAQUE_ACTION_SOURCE.replace('"LastApprovedScope", "opaque-attack-7"','"LastApprovedScope", "not-approved"'),
    OPAQUE_ACTION_SOURCE.replace('local handlers = {','local function anotherHandler(player)\n  player:SetAttribute("Gold", 10)\n  player:SetAttribute("LastApprovedScope", "opaque-attack-7")\nend\nlocal handlers = {'),
    OPAQUE_ACTION_SOURCE.replace('local function scopeHandler7(player)','local function scopeHandler7(player, target)')
  ])assert.equal(generate(source),null,'a marker, comment, duplicate identity or guessed parameter cannot prove gameplay');
  for(const config of [
    OPAQUE_ACTION_CONFIG.replace('Id = "opaque-attack-7"','Id = "opaque-scout-3"'),
    OPAQUE_ACTION_CONFIG.replace('Id = "opaque-attack-7"','Id = "opaque-attack-7", Id = "another-id"'),
    OPAQUE_ACTION_CONFIG.replace('Label = "공격, 비용을 보존"','Label = makeLabel()'),
    OPAQUE_ACTION_CONFIG.replace('Order = 2','Order = { count = 2 }'),
    OPAQUE_ACTION_CONFIG.replace('Id = "opaque-attack-7"','Id = approvedId')
  ])assert.equal(generate(OPAQUE_ACTION_SOURCE,config),null,'the configuration must remain literal data, never executable authority');
});

test('no-model Roblox gameplay generated server action follows opaque IDs and original state writes in isolated Luau',t=>{
  const compiler=process.env.VIBE2_TEST_LUAU_COMPILER;
  if(!compiler){t.skip('isolated Luau executor is provided by existing practice CI');return;}
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-opaque-luau-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau';
  fs.writeFileSync(path.join(root,file),OPAQUE_ACTION_SOURCE);fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),OPAQUE_ACTION_CONFIG);
  const raw=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,responsibleFiles:[file],
    candidateValidator:candidate=>validateCandidateSyntax({candidate,sourceRoot:root,target:'roblox',luauCompiler:compiler})});
  const patched=OPAQUE_ACTION_SOURCE.replace(raw.edits[0].find,raw.edits[0].replace);
  const harness=[
    'local now = 1; local os = {clock = function() return now end}',
    'local callback = nil',
    'local channel = {OnServerEvent = {Connect = function(_, fn) callback = fn end}}',
    'local module = {}',
    'local shared = {WaitForChild = function(_, name) assert(name == "GameConfig"); return module end}',
    'local storage = {WaitForChild = function(_, name) if name == "Shared" then return shared end; assert(name == "GameAction"); return channel end}',
    'local game = {GetService = function(_, name) assert(name == "ReplicatedStorage"); return storage end}',
    'local require = function(value) assert(value == module); return (function()',OPAQUE_ACTION_CONFIG,'end)() end',
    patched,
    'local data = {Gold = 10, Damage = 0, Scouts = 0}',
    'local player = {GetAttribute = function(_, key) return data[key] end, SetAttribute = function(_, key, value) data[key] = value end}',
    'callback(player, "opaque-attack-7"); assert(data.Gold == 7 and data.Damage == 7 and data.LastApprovedScope == "opaque-attack-7")',
    'callback(player, "opaque-attack-7"); assert(data.Gold == 7 and data.Damage == 7)',
    'now += 1; callback(player, "scopeHandler7"); assert(data.Gold == 7 and data.Damage == 7)',
    'callback(player, "opaque-scout-3"); assert(data.Scouts == 1)',
    'now += 1; data.Gold = 2; callback(player, "opaque-attack-7"); assert(data.Gold == 2 and data.Damage == 7)',
    'now += 1; data.Gold = 8; callback(player, "opaque-attack-7"); assert(data.Gold == 5 and data.Damage == 14)',
    'print("OPAQUE_ACTION_CAUSAL_REPLAY=PASS")'
  ].join('\n');
  const script=path.join(root,'opaque.luau');fs.writeFileSync(script,harness);
  execFileSync(compiler,['--null',script],{encoding:'utf8',timeout:15000});
  const runtime=path.join(path.dirname(compiler),process.platform==='win32'?'luau.exe':'luau');
  assert.match(execFileSync(runtime,[script],{encoding:'utf8',timeout:15000}),/OPAQUE_ACTION_CAUSAL_REPLAY=PASS/);
});

// [게임 코딩 엔진 10종] 각 형태는 독립 생성·거부 경계·Luau 인과 실행으로 확인한다.
const TEN_ENGINE_CASES=[
  {id:'typed-functions',source:OPAQUE_ACTION_SOURCE.replace('scopeHandler7(player)','scopeHandler7(player: Player): ()')
    .replace('writeValue(player, key, value)','writeValue(player: Player, key: string, value: number): ()'),config:OPAQUE_ACTION_CONFIG},
  {id:'actor-parameter',source:OPAQUE_ACTION_SOURCE.replace(/local function scopeHandler7\(player\)[\s\S]*?\nend/,
    block=>block.replace(/\bplayer\b/g,'actor')),config:OPAQUE_ACTION_CONFIG},
  {id:'action-constants',source:OPAQUE_ACTION_SOURCE.replace('local lastAction = {}','local lastAction = {}\nlocal SCOUT_ID = "opaque-scout-3"\nlocal ATTACK_ID: string = "opaque-attack-7"')
    .replace('"LastApprovedScope", "opaque-attack-7"','"LastApprovedScope", ATTACK_ID').replace('["opaque-scout-3"]','[SCOUT_ID]'),config:OPAQUE_ACTION_CONFIG},
  {id:'multiline-records',source:OPAQUE_ACTION_SOURCE,config:OPAQUE_ACTION_CONFIG.replace(
    '    { Id = "opaque-attack-7", Label = "공격, 비용을 보존", Kind = "COMBAT", Order = 2 },',
    '    {\n      Id = "opaque-attack-7",\n      Label = "공격, {상태}와 비용을 보존",\n      Kind = "COMBAT",\n      Order = 2\n    },')},
  {id:'frozen-actions',source:OPAQUE_ACTION_SOURCE,config:OPAQUE_ACTION_CONFIG.replace('Actions = {','Actions = table.freeze({').replace('  },','  }),')},
  {id:'dispatch-table-name',source:OPAQUE_ACTION_SOURCE.replace(/\bhandlers\b/g,'actionHandlers'),config:OPAQUE_ACTION_CONFIG},
  {id:'remote-event-name',source:OPAQUE_ACTION_SOURCE.replace(/\bremote\b/g,'actionRemote'),config:OPAQUE_ACTION_CONFIG},
  {id:'transitive-writer',source:OPAQUE_ACTION_SOURCE.replace('local function writeValue(player, key, value)\n  player:SetAttribute(key, math.floor(value))\nend',
    'local function commitValue(actor, attribute, amount)\n  actor:SetAttribute(attribute, math.floor(amount))\nend\nlocal function writeValue(player, key, value)\n  commitValue(player, key, value)\nend'),config:OPAQUE_ACTION_CONFIG},
  {id:'partial-recovery',source:OPAQUE_ACTION_SOURCE.replace('  ["opaque-scout-3"] = scopeHandler3,\n',''),config:OPAQUE_ACTION_CONFIG,partial:true},
  {id:'empty-dispatch',source:OPAQUE_ACTION_SOURCE.replace('  ["opaque-scout-3"] = scopeHandler3,\n',''),config:OPAQUE_ACTION_CONFIG}
];
for(const entry of TEN_ENGINE_CASES)test('no-model Roblox gameplay engine capability '+entry.id,t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-ten-'+entry.id+'-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau';
  fs.writeFileSync(path.join(root,file),entry.source);fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),entry.config);
  const result=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,responsibleFiles:[file],
    candidateValidator:candidate=>{
      if(entry.partial&&candidate.edits[0].replace.includes('scopeHandler3')&&candidate.edits[0].replace.includes('scopeHandler7'))throw new Error('INDEPENDENT_FULL_PATCH_REJECTED');
      return {pass:true,runtimeVerified:false};
    }});
  assert.ok(result,entry.id+' must generate an independently checked candidate');
  assert.equal(result.deterministicSelection.runtimeVerified,false);
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),entry.source);
  assert.equal(fs.readFileSync(path.join(root,'shared/GameConfig.luau'),'utf8'),entry.config);
  if(entry.id==='action-constants')assert.equal(result.semanticGrounding.bindings.find(row=>row.function==='scopeHandler7').identitySymbol,'ATTACK_ID');
  if(entry.id==='transitive-writer')assert.deepEqual(result.semanticGrounding.bindings[0].stateWrites.find(row=>row.attribute==='Gold').writerPath,['writeValue','commitValue']);
  if(entry.partial){
    assert.equal(result.deterministicSelection.attempts[0].status,'REJECTED');
    assert.equal(result.semanticGrounding.bindingCoverage.selected,1);assert.equal(result.semanticGrounding.bindingCoverage.total,2);
  }
  if(entry.id==='empty-dispatch')assert.equal(result.semanticGrounding.bindings.length,2);
});

test('no-model Roblox gameplay engine refuses reassigned constants and proofless writer cycles after ten upgrades',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-ten-negative-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),OPAQUE_ACTION_CONFIG);
  const constant=TEN_ENGINE_CASES.find(row=>row.id==='action-constants').source;
  const cycle=OPAQUE_ACTION_SOURCE.replace('  player:SetAttribute("Damage", player:GetAttribute("Damage") + 7)\n','')
    .replace('  player:SetAttribute(key, math.floor(value))','  writeValue(player, key, value)');
  const changedKey=OPAQUE_ACTION_SOURCE.replace('  player:SetAttribute("Damage", player:GetAttribute("Damage") + 7)\n','')
    .replace('  player:SetAttribute(key, math.floor(value))','  key = "LastApprovedScope"\n  player:SetAttribute(key, math.floor(value))');
  for(const source of [constant+'\nATTACK_ID = "other"',cycle,changedKey,
    OPAQUE_ACTION_SOURCE.replace('local function scopeHandler7(player)','local function scopeHandler7(player)\n  player = otherPlayer'),
    OPAQUE_ACTION_SOURCE.replace('local function scopeHandler7(player)','local function scopeHandler7(actor, extra)')]){
    fs.writeFileSync(path.join(root,'server/Game.server.luau'),source);
    assert.equal(deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,responsibleFiles:['server/Game.server.luau']}),null);
  }
});

test('no-model Roblox gameplay generated server action executes all ten engine capabilities in isolated Luau',t=>{
  const compiler=process.env.VIBE2_TEST_LUAU_COMPILER;
  if(!compiler){t.skip('isolated Luau executor is provided by existing practice CI');return;}
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-ten-luau-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'shared'));
  const file='server/Game.server.luau',runtime=path.join(path.dirname(compiler),process.platform==='win32'?'luau.exe':'luau');
  for(const entry of TEN_ENGINE_CASES){
    fs.writeFileSync(path.join(root,file),entry.source);fs.writeFileSync(path.join(root,'shared/GameConfig.luau'),entry.config);
    const raw=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'전투 행동 누락 복구'},sourceRoot:root,responsibleFiles:[file],
      candidateValidator:candidate=>{
        const syntax=validateCandidateSyntax({candidate,sourceRoot:root,target:'roblox',luauCompiler:compiler});
        if(entry.partial&&candidate.edits[0].replace.includes('scopeHandler3')&&candidate.edits[0].replace.includes('scopeHandler7'))throw new Error('INDEPENDENT_FULL_PATCH_REJECTED');
        return syntax;
      }});
    const patched=entry.source.replace(raw.edits[0].find,raw.edits[0].replace);
    const hasAttack=raw.semanticGrounding.bindings.some(row=>row.actionId==='opaque-attack-7');
    const hasScout=raw.semanticGrounding.bindings.some(row=>row.actionId==='opaque-scout-3')||entry.source.includes(' = scopeHandler3,');
    const harness=[
      'local now = 1; local os = {clock = function() return now end}',
      'local callback = nil',
      'local channel = {OnServerEvent = {Connect = function(_, fn) callback = fn end}}',
      'local module = {}',
      'local shared = {WaitForChild = function(_, name) assert(name == "GameConfig"); return module end}',
      'local storage = {WaitForChild = function(_, name) if name == "Shared" then return shared end; assert(name == "GameAction"); return channel end}',
      'local game = {GetService = function(_, name) assert(name == "ReplicatedStorage"); return storage end}',
      'local require = function(value) assert(value == module); return (function()',entry.config,'end)() end',
      patched,
      'local data = {Gold = 10, Damage = 0, Scouts = 0}',
      'local player = {GetAttribute = function(_, key) return data[key] end, SetAttribute = function(_, key, value) data[key] = value end}',
      hasAttack
        ?'callback(player, "opaque-attack-7"); assert(data.Gold == 7 and data.Damage == 7); callback(player, "opaque-attack-7"); assert(data.Gold == 7 and data.Damage == 7)'
        :'callback(player, "opaque-attack-7"); assert(data.Gold == 10 and data.Damage == 0)',
      'now += 1; callback(player, "unknown"); assert(data.Scouts == 0)',
      'callback(player, "opaque-scout-3"); assert(data.Scouts == '+(hasScout?1:0)+')',
      hasAttack?'now += 1; data.Gold = 2; callback(player, "opaque-attack-7"); assert(data.Gold == 2 and data.Damage == 7)':'',
      'print("TEN_ENGINE_CAUSAL_REPLAY=PASS")'
    ].join('\n');
    const script=path.join(root,entry.id+'.luau');fs.writeFileSync(script,harness);
    execFileSync(compiler,['--null',script],{encoding:'utf8',timeout:15000});
    assert.match(execFileSync(runtime,[script],{encoding:'utf8',timeout:15000}),/TEN_ENGINE_CAUSAL_REPLAY=PASS/,entry.id);
  }
});

// [실행 연결 10종] 기존 멱등 바인더와 표시 함수를 그대로 재사용한다.
const NATIVE_BINDER=['local bound = {}','local visits = 0','local function bindExisting(item)',
  '  if bound[item] then return end','  bound[item] = true','  visits += 1','end'].join('\n');
const NATIVE_RUNTIME_CASES=[
  {id:'character',kind:'INITIAL_CHARACTER_BINDING',source:'local Players = game:GetService("Players")\nlocal player = Players.LocalPlayer\n'+NATIVE_BINDER+'\nplayer.CharacterAdded:Connect(bindExisting)',
    checks:'assert(visits == 1); characterSignal:Fire(first); assert(visits == 1); characterSignal:Fire(second); assert(visits == 2)'},
  {id:'players',kind:'INITIAL_PLAYER_BINDING',source:'local Players = game:GetService("Players")\n'+NATIVE_BINDER+'\nPlayers.PlayerAdded:Connect(bindExisting)',
    checks:'assert(visits == 2); playerSignal:Fire(first); assert(visits == 2); playerSignal:Fire(third); assert(visits == 3)'},
  {id:'tags',kind:'INITIAL_TAGGED_BINDING',source:'local tags = game:GetService("CollectionService")\n'+NATIVE_BINDER+'\ntags:GetInstanceAddedSignal("Harvestable"):Connect(bindExisting)',
    checks:'assert(visits == 2); tagSignal:Fire(first); assert(visits == 2); tagSignal:Fire(third); assert(visits == 3)'},
  {id:'children',kind:'INITIAL_CHILD_BINDING',source:'local folder = workspace:WaitForChild("Objects")\n'+NATIVE_BINDER+'\nfolder.ChildAdded:Connect(bindExisting)',
    checks:'assert(visits == 2); childSignal:Fire(first); assert(visits == 2); childSignal:Fire(third); assert(visits == 3)'},
  {id:'descendants',kind:'INITIAL_DESCENDANT_BINDING',source:'local folder = workspace:WaitForChild("Objects")\n'+NATIVE_BINDER+'\nfolder.DescendantAdded:Connect(bindExisting)',
    checks:'assert(visits == 3); descendantSignal:Fire(first); assert(visits == 3); descendantSignal:Fire({}); assert(visits == 4)'},
  {id:'camera',kind:'CAMERA_REFERENCE_REFRESH',source:'local camera = workspace.CurrentCamera',
    checks:'assert(camera == cameraFirst); workspace.CurrentCamera = cameraSecond; cameraSignal:Fire(); assert(camera == cameraSecond); workspace.CurrentCamera = nil; cameraSignal:Fire(); assert(camera == cameraSecond); script.Destroying:Fire(); workspace.CurrentCamera = cameraThird; cameraSignal:Fire(); assert(camera == cameraSecond)'},
  {id:'viewport',kind:'INITIAL_VIEWPORT_RENDER',source:'local camera = workspace.CurrentCamera\nlocal panel = Instance.new("Frame")\nlocal function resize()\n  panel.Size = UDim2.fromOffset(320, 200)\nend\ncamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)',
    checks:'assert(uiWrites == 1); viewportSignal:Fire(); assert(uiWrites == 2)'},
  {id:'hud',kind:'INITIAL_ATTRIBUTE_HUD_RENDER',source:'local Players = game:GetService("Players")\nlocal player = Players.LocalPlayer\nlocal status = Instance.new("TextLabel")\nlocal function renderHealth()\n  status.Text = tostring(player:GetAttribute("Health"))\nend\nplayer:GetAttributeChangedSignal("Health"):Connect(renderHealth)',
    checks:'assert(status.Text == "33" and uiWrites == 1); attributeSignal:Fire(); assert(uiWrites == 2)'},
  {id:'scroll',kind:'VERTICAL_SCROLL_CANVAS',source:'local menu = Instance.new("ScrollingFrame")\nmenu.CanvasSize = UDim2.new()\nlocal layout = Instance.new("UIListLayout")\nlayout.FillDirection = Enum.FillDirection.Vertical\nlayout.Parent = menu',
    checks:'assert(menu.AutomaticCanvasSize == Enum.AutomaticSize.Y)'},
  {id:'teardown',kind:'SCRIPT_CONNECTION_TEARDOWN',source:'local RunService = game:GetService("RunService")\nlocal ticks = 0\nlocal function update()\n  ticks += 1\nend\nlocal tickConnection = RunService.Heartbeat:Connect(update)\nscript.Destroying:Connect(function() end)',
    checks:'tickSignal:Fire(); assert(ticks == 1); script.Destroying:Fire(); tickSignal:Fire(); assert(ticks == 1)'}
];
for(const entry of NATIVE_RUNTIME_CASES)test('no-model Roblox native runtime capability '+entry.id,t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-runtime-'+entry.id+'-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'));const file='client/Game.client.luau';fs.writeFileSync(path.join(root,file),entry.source);
  const args={order:{target:'roblox',goal:'native runtime lifecycle camera hud scroll cleanup repair'},sourceRoot:root,responsibleFiles:[file]};
  const raw=deterministicRobloxNativeRepairCandidate(args);
  assert.equal(raw?.deterministicRobloxNativeRepair,entry.kind);
  assert.deepEqual(raw.newFiles,[]);assert.equal(fs.readFileSync(path.join(root,file),'utf8'),entry.source);
  let patched=entry.source;for(const edit of raw.edits){assert.equal(patched.split(edit.find).length,2);patched=patched.replace(edit.find,edit.replace);}
  fs.writeFileSync(path.join(root,file),patched);
  assert.notEqual(deterministicRobloxNativeRepairCandidate(args)?.deterministicRobloxNativeRepair,entry.kind,'replay must not add the same connection twice');
});

test('no-model Roblox native runtime refuses non-idempotent startup and gameplay-mutating render functions',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-runtime-negative-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'));const file='client/Game.client.luau';
  const sources=[
    NATIVE_RUNTIME_CASES[0].source.replace('  if bound[item] then return end\n',''),
    NATIVE_RUNTIME_CASES[0].source.replace('  bound[item] = true\n',''),
    NATIVE_RUNTIME_CASES[0].source+'\nplayer = anotherPlayer',
    NATIVE_RUNTIME_CASES[0].source.replace('  visits += 1','  visits += 1\n  bound[item] = nil'),
    '--[[\n'+NATIVE_RUNTIME_CASES[0].source+'\n]]',
    NATIVE_RUNTIME_CASES[7].source.replace('  status.Text =','  remote:FireServer("attack")\n  status.Text ='),
    NATIVE_RUNTIME_CASES[7].source.replace('  status.Text =','  coins = 999\n  status.Text ='),
    NATIVE_RUNTIME_CASES[8].source.replace('FillDirection.Vertical','FillDirection.Horizontal'),
    NATIVE_RUNTIME_CASES[8].source.replace('UDim2.new()','UDim2.new(0, 0, 0, 300)'),
    NATIVE_RUNTIME_CASES[9].source.replace('function() end','function() customCleanup() end')
  ];
  for(const source of sources){fs.writeFileSync(path.join(root,file),source);
    assert.equal(deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'native runtime lifecycle camera hud scroll cleanup repair'},sourceRoot:root,responsibleFiles:[file]}),null);
  }
});

test('no-model Roblox native runtime generated code executes ten lifecycle and UI repairs in isolated Luau',t=>{
  const compiler=process.env.VIBE2_TEST_LUAU_COMPILER;if(!compiler){t.skip('existing practice CI provides the Luau executor');return;}
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-runtime-luau-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'));const file='client/Game.client.luau';
  const prelude=[
    'local task = {defer = function(fn, ...) fn(...) end}',
    'local function signal()',
    '  local slots = {}; local result = {}',
    '  function result:Connect(fn) local c = {Connected = true, callback = fn}; function c:Disconnect() self.Connected = false end; table.insert(slots, c); return c end',
    '  function result:Fire(...) for _, c in ipairs(slots) do if c.Connected then c.callback(...) end end end',
    '  return result',
    'end',
    'local first, second, third = {}, {}, {}',
    'local characterSignal, playerSignal, tagSignal, childSignal, descendantSignal = signal(), signal(), signal(), signal(), signal()',
    'local cameraSignal, viewportSignal, attributeSignal, tickSignal = signal(), signal(), signal(), signal()',
    'local script = {Destroying = signal()}',
    'local cameraFirst = {GetPropertyChangedSignal = function(_, key) assert(key == "ViewportSize"); return viewportSignal end}',
    'local cameraSecond, cameraThird = {}, {}',
    'local localPlayer = {Character = first, CharacterAdded = characterSignal, GetAttribute = function(_, key) assert(key == "Health"); return 33 end, GetAttributeChangedSignal = function(_, key) assert(key == "Health"); return attributeSignal end}',
    'local playersService = {LocalPlayer = localPlayer, PlayerAdded = playerSignal, GetPlayers = function() return {first, second} end}',
    'local tagsService = {GetTagged = function(_, key) assert(key == "Harvestable"); return {first, second} end, GetInstanceAddedSignal = function(_, key) assert(key == "Harvestable"); return tagSignal end}',
    'local folderObject = {ChildAdded = childSignal, DescendantAdded = descendantSignal, GetChildren = function() return {first, second} end, GetDescendants = function() return {first, second, third} end}',
    'local workspace = {CurrentCamera = cameraFirst, WaitForChild = function(_, key) assert(key == "Objects"); return folderObject end, GetPropertyChangedSignal = function(_, key) assert(key == "CurrentCamera"); return cameraSignal end}',
    'local game = {GetService = function(_, key) if key == "Players" then return playersService elseif key == "CollectionService" then return tagsService elseif key == "RunService" then return {Heartbeat = tickSignal} end; error("unknown service") end}',
    'local uiWrites = 0',
    'local Instance = {new = function(_) local values = {}; return setmetatable({}, {__index = values, __newindex = function(_, key, value) values[key] = value; uiWrites += 1 end}) end}',
    'local UDim2 = {new = function(...) return {...} end, fromOffset = function(...) return {...} end}',
    'local Enum = {AutomaticSize = {Y = "Y"}, FillDirection = {Vertical = "Vertical", Horizontal = "Horizontal"}}'
  ].join('\n');
  const runtime=path.join(path.dirname(compiler),process.platform==='win32'?'luau.exe':'luau');
  for(const entry of NATIVE_RUNTIME_CASES){
    fs.writeFileSync(path.join(root,file),entry.source);
    const raw=deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'native runtime lifecycle camera hud scroll cleanup repair'},sourceRoot:root,responsibleFiles:[file],
      candidateValidator:candidate=>validateCandidateSyntax({candidate,sourceRoot:root,target:'roblox',luauCompiler:compiler})});
    assert.equal(raw?.deterministicRobloxNativeRepair,entry.kind);
    let patched=entry.source;for(const edit of raw.edits)patched=patched.replace(edit.find,edit.replace);
    const scriptFile=path.join(root,entry.id+'.luau');fs.writeFileSync(scriptFile,[prelude,patched,entry.checks,'print("NATIVE_RUNTIME_CAUSAL_REPLAY=PASS")'].join('\n'));
    execFileSync(compiler,['--null',scriptFile],{encoding:'utf8',timeout:15000});
    assert.match(execFileSync(runtime,[scriptFile],{encoding:'utf8',timeout:15000}),/NATIVE_RUNTIME_CAUSAL_REPLAY=PASS/,entry.id);
  }
});

test('Web true 3D engine selection keeps existing renderer and uses mobile-first PlayCanvas for new games',()=>{
  const select=(source,task={})=>selectWeb3dEngine({
    order:{target:'web',selectedTask:task},files:[{path:'index.html',content:source}]
  });
  assert.deepEqual(select('<main>new game</main>').existingEvidence,[]);
  assert.equal(select('<main>new game</main>').engine,'PLAYCANVAS');
  assert.equal(select('',{complexNativePhysics:true}).engine,'BABYLON_JS');
  assert.equal(select('',{preferredWeb3dEngine:'THREE_JS'}).engine,'THREE_JS');
  assert.equal(select('import { Scene } from "three";\nconst s=new THREE.Scene();',{complexNativePhysics:true}).engine,'THREE_JS','existing real renderer overrides default and hints');
  assert.equal(select('const app=new pc.Application(canvas);').engine,'PLAYCANVAS');
  assert.equal(select('const scene=new BABYLON.Scene(engine);').engine,'BABYLON_JS');
  assert.equal(select("const gl=canvas.getContext('webgl2'); gl.drawElements(4,3,2,0);").engine,'EXISTING_WEBGL');
  assert.equal(select('const a=new THREE.Scene(); const b=new BABYLON.Scene(e);').engine,'EXISTING_ENGINE_REVIEW_REQUIRED');
  assert.equal(select('').runtimeVerificationRequired,true);
  assert.equal(select('').engineChoiceVerifiedByRuntime,false);
});

test('ordinary Web source prompt wires true 3D PlayCanvas Babylon and Three.js guidance only to Web',()=>{
  const context={files:[{path:'index.html',editable:true,content:'<main>empty entrypoint</main>'}]};
  const order={gameId:'3d-test',target:'web',goal:'build playable mobile 3D game',selectedTask:{type:'implementation'}};
  const prompt=buildPrompt(order,context,['index.html']);
  assert.match(prompt,/GENERAL WEB REAL 3D ENGINE IMPLEMENTATION BEGIN/);
  assert.match(prompt,/engine=PLAYCANVAS; reason=MOBILE_FIRST_NEW_WEB3D/);
  assert.match(prompt,/Babylon\.js/);
  assert.match(prompt,/Three\.js/);
  assert.match(prompt,/WebGL2/);
  assert.match(prompt,/Static code evidence is not a 3D PASS/);
  const reused=buildPrompt(order,{files:[{...context.files[0],content:'const scene=new THREE.Scene();'}]},['index.html']);
  assert.match(reused,/engine=THREE_JS; reason=KEEP_ORIGINAL_ENGINE_SOURCE/);
  const heldUnity=buildPrompt({...order,target:'unity'},context,['index.html']);
  assert.doesNotMatch(heldUnity,/GENERAL WEB REAL 3D ENGINE IMPLEMENTATION BEGIN/);
});

test('asset synchronization detects same-size byte changes even when file metadata is unchanged',()=>{
  const cwd=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-sync-metadata-'));
  fs.mkdirSync(path.join(cwd,'assets/shared'),{recursive:true});
  const file=path.join(cwd,'assets/shared/model.glb');fs.writeFileSync(file,Buffer.from([1,2,3,4]));
  const asset={id:'model',family:'CREATURE',platform:'SHARED_NATIVE_SOURCE',license:'CC0-1.0',nativeArtifacts:['assets/shared/model.glb'],fileRoles:{models:['assets/shared/model.glb']}};
  const dynamic=buildAllGameDynamicLibraryBindingPlan({companyRegistry:{version:7,assets:[asset]},target:'web',gameId:'demo'});
  const order={target:'web',gameId:'demo',assetProduction:{allGameDynamicLibraryBinding:dynamic}};
  const originalStat=fs.statSync,oldStat=originalStat(file,{bigint:true});
  try{
    fs.statSync=function(p,options){return path.resolve(String(p))===file?oldStat:originalStat.call(fs,p,options);};
    const first=buildInternalAssetSourceUsageContract(order,{cwd});
    fs.writeFileSync(file,Buffer.from([1,2,3,5]));
    const second=buildInternalAssetSourceUsageContract(order,{cwd});
    assert.notEqual(first.fingerprint,second.fingerprint);
    assert.equal(first.libraryVersion,second.libraryVersion);
  }finally{fs.statSync=originalStat;fs.rmSync(cwd,{recursive:true,force:true});}
});

test('experience scenario source paths use the same owned-file normalization as interface controls',()=>{
  const base={edits:[{path:'roblox-games/demo/client/Menu.client.luau',find:'local state = 0',replace:'local state = 1'}],
    interfaceBlueprint:{experienceScenarios:[{id:'first',binding:{path:'roblox-games/demo/client/Menu.client.luau',symbol:'openMenu'}}]}};
  const scope={target:'roblox',responsibleFiles:['client/Menu.client.luau'],sourceRootRelative:'roblox-games/demo'};
  const candidate=normalizeCandidate(base,scope);
  assert.equal(candidate.interfaceBlueprint.experienceScenarios[0].binding.path,'client/Menu.client.luau');
  const outside=structuredClone(base);outside.interfaceBlueprint.experienceScenarios[0].binding.path='roblox-games/other/client/Menu.client.luau';
  assert.throws(()=>normalizeCandidate(outside,scope));
});
import { runInNewContext } from 'node:vm';
import { robloxProductionPromptLines } from '../tools/company-roblox-production-plan.mjs';
import crypto from 'node:crypto';
import { deflateSync } from 'node:zlib';
import { compareVibeAssetPreviewPng } from '../tools/vibe2-source-worker.mjs';
import { execFileSync } from 'node:child_process';
import { learningGuidance } from '../tools/vibe2-learning-motor.mjs';
import { buildInternalMotionCoaching, singleMotionResponseSchema } from '../tools/vibe2-motion-coaching.mjs';
import { validateCandidateSyntax } from '../tools/vibe2-source-worker.mjs';
import { requiredBlueprintFieldsFromPrompt } from '../tools/vibe2-source-worker.mjs';
import { evaluateSingleMotionWorkUnit, SINGLE_MOTION_DEPTH_AXES, generateCandidateWithRecovery, runVibe2SourceWorker, systemAtomicPairCompletionSpec, buildSpecializedVerificationRequest, buildGenerationRetryPrompt, shouldRetryGenerationError, generationFailureClass, modelResponseComplete, evaluateSemanticDiffBudget, recoverPartialJsonEdit, recoverFocusedReplaceOnly, generationAttemptBudget, rejectedSourcePatchFingerprint, exactRetryAnchorSuggestions, focusedReplaceOnlySpec, buildFocusedReplaceOnlyPrompt, normalizeFocusedReplaceOnly, fullWebProgressCreditEligible, diagnosticFocusedReplaceOnlySpec, buildDiagnosticFocusedReplaceOnlyPrompt, evaluateDiagnosticPostcondition, deterministicDiagnosticCandidate, deterministicRobloxBuildUpCandidate, evaluatePresentationCandidateDelta, evaluateStudioQualityCandidateDelta, evaluateRobloxDesignAnchorGrounding, evaluateGraphicsReplacementReport, buildRobloxNativeSourceInspection, inspectRobloxNativeCandidateQuality, buildVerifiedExternalLearningPromptContract, assertVerifiedExternalLearningPromptCoverage, verifiedExternalLearningBlockFromPrompt, compactVerifiedExternalLearningBlockFromPrompt, buildPrompt, buildFullWebExpansionPrompt, localModelContextLimit, sourcePromptContextWindow, normalizeCandidate, buildGameContextCapsule, evaluateCandidateSelfReview, resolveAssetSourceModel, evaluateNativeAssetAuthoringCandidate, collectNativeAssetRuntimePromotionCandidates, executeDeclaredNativeDccAuthoringVerification, persistedGeneratedAssetBindings, attachSelectedInternalAssetApiContext, evaluateRobloxInternalAssetFamilyBindingCandidate, evaluateAllGameDynamicAssetBindingCandidate, assertAllGameDynamicAssetBindingContract, ROBLOX_INTERNAL_ASSET_FAMILIES } from '../tools/vibe2-source-worker.mjs';
import { applyExactEdits } from '../tools/autonomous-safe-edit.mjs';
import { diagnoseGame } from '../tools/autonomous-diagnostics.mjs';
import { buildVibeAssetProductionPlan, assetProductionGuidance, inspectVibeSourceGlb } from '../tools/vibe2-asset-production-plan.mjs';
import { createVibeContinuousQueue } from '../assets/vibe-continuous-queue.js';
import { robloxDeterministicPresentationEligible } from '../tools/vibe2-source-worker.mjs';
import { focusedDevelopmentGenerationBudget } from '../tools/vibe2-source-worker.mjs';

test('owner focused Roblox completion game receives longer source budgets without extending held platforms or unrelated work',()=>{
  const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const focus=policy.developmentLifecycleMachine.focusedDevelopmentCaretakers;
  assert.equal(focus.targetFocusedGames,1);
  assert.equal(focus.maxFocusedGames,1);
  assert.deepEqual(focus.ownerFocusedGameIds,['mare-essentia']);
  for(const gameId of focus.ownerFocusedGameIds){
    const development=focusedDevelopmentGenerationBudget({policy,order:{gameId,target:'roblox',department:'development'}});
    const graphics=focusedDevelopmentGenerationBudget({policy,order:{gameId,target:'roblox',department:'graphics'}});
    assert.equal(development.timeoutMs,360000);
    assert.equal(graphics.timeoutMs,600000);
    assert.equal(graphics.maxPredict,4096);
    assert.equal(focusedDevelopmentGenerationBudget({policy,order:{gameId,target:'unity',department:'graphics'}}),null);
  }
  assert.equal(focusedDevelopmentGenerationBudget({policy,order:{gameId:'unrelated',target:'roblox'}}),null);
  assert.equal(focusedDevelopmentGenerationBudget({policy:{},order:{gameId:focus.ownerFocusedGameIds[0],target:'roblox'}}),null);
  assert.equal(focus.completionPursuit.timeSpentNeverProvesCompletion,true);
  assert.equal(focus.completionPursuit.sourceOnlyCannotCloseRuntimeGap,true);
});

import { expandPresentationResponsibleFiles } from '../tools/vibe2-continuous-runner.mjs';
import { classifyVibePatchSaturation } from '../assets/vibe-quality-intelligence.js';

// 메인: 기존 설계→플랫폼 코딩 추적 결과를 한 번만 받아 로블록스 Luau 소스 워커에 전달한다.
test('Roblox native coding consumes the existing same-game Unity Web trace without a shadow source scanner',()=>{
  const gameId='sync-native-fixture',sourceFile='unity-games/'+gameId+'/Assets/Scripts/GameCore.cs';
  const sync={
    version:1,kind:'UNITY_WEB_TO_ROBLOX_NATIVE_SOURCE_SYNC',canonicalGameId:gameId,
    canonicalDesignFingerprint:'same-verified-design-fingerprint',unityWebProjectRoot:'unity-games/'+gameId,
    unityWebSourceAvailable:true,unityWebScriptsFingerprint:'0123456789abcdef',
    sourceFiles:[sourceFile],sourceMethods:[{
      file:sourceFile,line:14,symbol:'ApplyDamage',
      signature:'public void ApplyDamage()',stateChangeSource:'public void ApplyDamage() { Health--; }'
    }],referenceStatus:'SOURCE_READ_ONLY_UNVERIFIED',
    verificationTransferred:false,sourceImplementationPassed:false,robloxRuntimeVerified:false
  };
  const directive={directiveId:'sync-current-design',gameId,
    designToPlatformCodingTrace:{designFingerprint:sync.canonicalDesignFingerprint,unityWebSourceSync:sync}};
  const context={files:[{path:'server/Game.server.luau',editable:true,content:'local health=100'}]};
  const order={target:'roblox',gameId,goal:'Keep the same authorized state behavior with native optimization.',
    source:{root:'roblox-games/'+gameId},selectedTask:{buildUpDirective:directive}};
  const prompt=work=>buildPrompt(work,context,['server/Game.server.luau'],{
    verifiedExternalLearningContract:{block:''}
  });
  const initial=prompt(order);
  assert.match(initial,/unityWebSyncRule=READ_ONLY_SAME_GAME_UNITY_CSHARP_SOURCE_REFERENCE/);
  assert.match(initial,/Roblox Luau is the original source language/);
  assert.match(initial,/C# is optional compatibility evidence only/);
  assert.ok(initial.includes(sourceFile));
  assert.ok(initial.includes('0123456789abcdef'));
  assert.ok(initial.includes('ApplyDamage'));
  assert.ok(initial.includes('Health--'));
  assert.ok(initial.includes('"verified":false'));
  assert.ok(initial.includes('"robloxRuntimeVerified":false'));
  assert.match(initial,/Allowed edit paths: server\/Game\.server\.luau/);
  assert.doesNotMatch(initial,/Allowed edit paths:.*GameCore\.cs/);
  const changed={...sync,unityWebScriptsFingerprint:'different-current-unity-source'};
  const revised=prompt({...order,selectedTask:{buildUpDirective:{...directive,
    designToPlatformCodingTrace:{...directive.designToPlatformCodingTrace,unityWebSourceSync:changed}}}});
  assert.ok(revised.includes('different-current-unity-source'));
  assert.ok(!revised.includes('0123456789abcdef'));
  assert.doesNotMatch(prompt({...order,source:{root:'roblox-games/someone-else'}}),/unityWebSourceReference=/);
  assert.doesNotMatch(prompt({...order,target:'unity',source:{root:'unity-games/'+gameId}}),/unityWebSourceReference=/);
  assert.doesNotMatch(prompt({...order,selectedTask:{buildUpDirective:{...directive,gameId:'other-game'}}}),/unityWebSourceReference=/);
  assert.doesNotMatch(prompt({...order,selectedTask:{buildUpDirective:{...directive,
    designToPlatformCodingTrace:{designFingerprint:'stale-design',unityWebSourceSync:sync}}}}),/unityWebSourceReference=/);
});

test('Roblox native code remains independent when Unity Web is missing or only has unverified source',()=>{
  const gameId='native-independent-game',context={files:[{path:'server/Game.server.luau',editable:true,content:'local state={}' }]};
  const base={target:'roblox',gameId,source:{root:'roblox-games/'+gameId},goal:'repair existing native game source'};
  const designFingerprint='approved-game-design';
  const sync={kind:'UNITY_WEB_TO_ROBLOX_NATIVE_SOURCE_SYNC',version:1,canonicalGameId:gameId,
    canonicalDesignFingerprint:designFingerprint,unityWebSourceAvailable:false,unityWebScriptsFingerprint:null,
    unityWebProjectRoot:'unity-games/'+gameId,sourceFiles:[],sourceMethods:[],
    referenceStatus:'SOURCE_NOT_AVAILABLE'};
  const directive={directiveId:'same-game',gameId,
    designToPlatformCodingTrace:{designFingerprint,unityWebSourceSync:sync}};
  const call=order=>buildPrompt(order,context,['server/Game.server.luau'],{
    verifiedExternalLearningContract:{block:''}
  });
  const missing=call({...base,selectedTask:{buildUpDirective:directive}});
  assert.match(missing,/sourceAvailable\":false/);
  assert.match(missing,/Missing\/unverified Unity Web does not block independent Roblox coding/);
  assert.match(missing,/Allowed edit paths: server\/Game\.server\.luau/);
  assert.doesNotMatch(missing,/Unity Web.*runtime PASS\s*=\s*YES/);
  const noDirective=call({...base,selectedTask:{}});
  assert.doesNotMatch(noDirective,/unityWebSourceReference=/);
});

test('compact Roblox coding preserves same-game Unity Web source fingerprint and state operation',()=>{
  const worker=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  const first=worker.indexOf('function buildUpDirectiveBlockFromPrompt(');
  const last=worker.indexOf('\nexport function buildRobloxNativeSourceInspection',first);
  assert.ok(first>=0&&last>first);
  const compact=runInNewContext(worker.slice(first,last)+'\nbuildUpDirectiveBlockFromPrompt',{
    Buffer,
    clean:value=>String(value??'').replace(/\s+/g,' ').trim(),
    posix:value=>String(value??'').replaceAll('\\','/').replace(/\/+$/,''),
    boundedPromptText:(value,length)=>String(value).slice(0,length),
    SOURCE_REPAIR_DIRECTIVE_PREFIXES:[],
    COMPACT_DIRECTIVE_LINE_BYTES:900,console:{log(){}}
  });
  const reference=index=>'unityWebSourceReference='+JSON.stringify({
    path:'unity-games/roblox-sync/Assets/Scripts/Game'+index+'.cs',
    sha256:String(index).repeat(64),runtimeVerified:false,
    sourceStatus:'NATIVE_CSHARP_SOURCE_OBSERVATION_ONLY',
    methods:[{method:'ApplyDamage',source:'public void ApplyDamage(int value) { Health -= value; }'}]
  });
  const lines=[
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=roblox-sync',
    'unityWebSyncRule=READ_ONLY_SAME_GAME_UNITY_CSHARP_SOURCE_REFERENCE',
    reference(1),reference(2),reference(3),
    ...['MAIN','A','B','DELVE'].map(role=>'designCodeRole='+role),
    ...Array.from({length:25},(_,i)=>'gameplay=expand-'+i+' '+('x'.repeat(350))),
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]'
  ].join('\n');
  const out=compact(lines,{compact:true,responsiblePaths:['server/Game.server.luau']});
  assert.match(out,/unityWebSyncRule=READ_ONLY_SAME_GAME_UNITY_CSHARP_SOURCE_REFERENCE/);
  assert.equal((out.match(/unityWebSourceReference=/g)||[]).length,2);
  assert.match(out,/ApplyDamage/);
  assert.match(out,/Health -= value/);
  assert.ok(out.includes('1'.repeat(64)));
  assert.ok(out.includes('2'.repeat(64)));
  assert.ok(!out.includes('3'.repeat(64)));
  for(const role of ['MAIN','A','B','DELVE'])assert.ok(out.includes('designCodeRole='+role));
  const escaped=lines.replace(reference(1),reference(1).replace('unity-games/roblox-sync/Assets/Scripts/', 'unity-games/other-game/../../'));
  const safe=compact(escaped,{compact:true,responsiblePaths:['server/Game.server.luau']});
  assert.ok(!safe.includes('unity-games/other-game/../../'));
  // 같은 게임의 네이티브 소스만 사용한다. ../ 경로로 다른 게임 소스를 참조할 수 없다.
  const bound=lines.replace('directiveId=roblox-sync',
    'directiveId=roblox-sync\ndesignCodePlatform=ROBLOX;source=roblox-games/roblox-sync;mode=COOP');
  const wrongGame=reference(1).replace('unity-games/roblox-sync/', 'unity-games/other-game/');
  const traversed=reference(2).replace('Assets/Scripts/Game2.cs', 'Assets/Scripts/../../other-game/Bad.cs');
  const wrong=compact(bound.replace(reference(1),wrongGame).replace(reference(2),traversed),
    {compact:true,responsiblePaths:['server/Game.server.luau']});
  assert.ok(!wrong.includes('unity-games/other-game/Assets/Scripts/'));
  assert.ok(!wrong.includes('Assets/Scripts/../../'));
  assert.equal((wrong.match(/unityWebSourceReference=/g)||[]).length,1,
    'correct same-game reference survives while foreign/traversal sources are rejected');
});

test('Vibe coding method requires native 3D for Unity Web but does not change unrelated platform prompts',()=>{
  const context={files:[{path:'RuntimeBootstrap.cs',content:'using UnityEngine; public class RuntimeBootstrap {}',editable:true}]};
  const options={verifiedExternalLearningContract:{block:''}};
  const order={target:'unity',goal:'기존 2D 게임을 3D로 재개발',selectedTask:{firstStageUnityWeb:true},
    evidence:['unity-web-first-stage','upper-platform-readiness:READINESS_NATIVE_3D_MESH_EVIDENCE_REQUIRED']};
  const webPrompt=buildPrompt(order,context,['RuntimeBootstrap.cs'],options);
  assert.match(webPrompt,/UNITY WEB NATIVE 3D CODING METHOD BEGIN/);
  assert.match(webPrompt,/readiness|failure fingerprint/i);
  assert.match(webPrompt,/inspected>0, validMeshes=inspected, triangles>0/);
  assert.match(webPrompt,/Do not create wrapper overrides/);
  assert.match(webPrompt,/save keys\/schema unchanged/);
  assert.match(webPrompt,/Source changes and model claims alone are UNVERIFIED/);
  const unityApp=buildPrompt({...order,selectedTask:{firstStageUnityWeb:false},evidence:[],goal:'상점 버튼 수정'},context,['RuntimeBootstrap.cs'],options);
  assert.doesNotMatch(unityApp,/UNITY WEB NATIVE 3D CODING METHOD BEGIN/);
  const roblox=buildPrompt({...order,target:'roblox',selectedTask:{},evidence:[]},context,['RuntimeBootstrap.cs'],options);
  assert.doesNotMatch(roblox,/UNITY WEB NATIVE 3D CODING METHOD BEGIN/);
});

test('Vibe source performance tasks retain distinct Unity Web, Unity Android and Roblox source/runtime contracts',()=>{
  const context={files:[{path:'GameCore.cs',content:'public void Update() {}',editable:true}]};
  const options={verifiedExternalLearningContract:{block:''}};
  const unityWeb=buildPrompt({target:'unity',goal:'GPU 렌더링 병목 최적화',selectedTask:{firstStageUnityWeb:true}},context,['GameCore.cs'],options);
  assert.match(unityWeb,/PLATFORM PERFORMANCE SOURCE IMPLEMENTATION BEGIN/);
  assert.match(unityWeb,/Surface=UNITY_WEB/);
  assert.match(unityWeb,/web-games is build output only/);
  assert.match(unityWeb,/Do NOT assume ComputeShader, indirect drawing, native threads/);
  assert.match(unityWeb,/Render interpolation is visual-only/);
  assert.match(unityWeb,/performance UNVERIFIED/);
  assert.doesNotMatch(unityWeb,/Surface=UNITY_APP/);

  const unityApp=buildPrompt({target:'unity',goal:'프레임 성능 최적화',selectedTask:{firstStageUnityWeb:false}},context,['GameCore.cs'],options);
  assert.match(unityApp,/Surface=UNITY_APP/);
  assert.match(unityApp,/Jobs\/Burst\/ECS require existing compatible packages/);
  assert.match(unityApp,/UnityEngine Transform\/scene APIs stay on the main thread/);
  assert.doesNotMatch(unityApp,/Surface=UNITY_WEB/);

  const roblox=buildPrompt({target:'roblox',goal:'몬스터 AI 병목 최적화',selectedTask:{}},{files:[{path:'server/Game.server.luau',content:'local enemies={}',editable:true}]},['server/Game.server.luau'],options);
  assert.match(roblox,/Surface=ROBLOX/);
  assert.match(roblox,/keep combat, movement validation, rewards and persistence server-authoritative/);
  assert.match(roblox,/Do not generate Unity C#, DOTS\/ECS, DX12\/Vulkan/);
  assert.doesNotMatch(roblox,/Surface=UNITY_APP/);

  const normal=buildPrompt({target:'unity',goal:'기존 상점 버튼 수정',selectedTask:{}},context,['GameCore.cs'],options);
  assert.doesNotMatch(normal,/PLATFORM PERFORMANCE SOURCE IMPLEMENTATION BEGIN/);
  const legacyWeb=buildPrompt({target:'web',goal:'렌더링 최적화'},{files:[]},[],options);
  assert.doesNotMatch(legacyWeb,/Surface=UNITY_WEB/);
});


test('required blueprint metadata survives normal JSON, fixed-anchor recovery and full-file envelope',()=>{
  const prompt='gameProductionINTERFACE='+JSON.stringify({required:true})+'\ngameProductionSPATIAL='+JSON.stringify({required:false});
  assert.deepEqual(requiredBlueprintFieldsFromPrompt(prompt),['interfaceBlueprint']);
  const report={version:1,designFingerprint:'fixture'};
  const options={target:'web',responsibleFiles:['ui.js'],sourceRootRelative:'web-games/demo'};
  const normal=normalizeCandidate({edits:[{path:'ui.js',find:'const x=1;',replace:'const x=2;'}],interfaceBlueprint:report},options);
  assert.deepEqual(normal.interfaceBlueprint,report);
  const rooted={...report,screens:[{id:'menu',controls:[{id:'back',binding:{path:'web-games/demo/ui.js',symbol:'returnToGame',evidence:'returnToGame()'}}]}]};
  const normalized=normalizeCandidate({edits:[{path:'ui.js',find:'const x=1;',replace:'const x=2;'}],interfaceBlueprint:rooted},options);
  assert.equal(normalized.interfaceBlueprint.screens[0].controls[0].binding.path,'ui.js');
  assert.equal(rooted.screens[0].controls[0].binding.path,'web-games/demo/ui.js');
  assert.throws(()=>normalizeCandidate({edits:[{path:'ui.js',find:'const x=1;',replace:'const x=2;'}],interfaceBlueprint:{...report,screens:[{controls:[{binding:{path:'../outside.js'}}]}]}},options),/경로|책임 파일/);
  const focused=normalizeFocusedReplaceOnly({replace:'const x=2;',interfaceBlueprint:report},{path:'ui.js',find:'const x=1;',blueprintFields:['interfaceBlueprint']});
  assert.deepEqual(normalizeCandidate(focused,options).interfaceBlueprint,report);
  const html='<!doctype html><html><body>'+('content '.repeat(260))+'</body></html>';
  const envelope='VIBE2_FULL_FILE\nPATH:index.html\nINTERFACE_BLUEPRINT:'+JSON.stringify(report)+'\n---VIBE2_FILE_CONTENT---\n'+html+'\n---VIBE2_FILE_END---';
  assert.deepEqual(normalizeCandidate(envelope,{...options,responsibleFiles:['index.html'],allowFullRewrite:true}).interfaceBlueprint,report);
  assert.equal(shouldRetryGenerationError(new Error('INTERFACE_BLUEPRINT_INVALID:MODAL_EXIT_MISSING')),true);
  assert.equal(generationFailureClass(new Error('SPATIAL_BLUEPRINT_INVALID:GROUND_SUPPORT_MISSING')),'SPATIAL_BLUEPRINT');
});

test('native dependency context retains complete distant function bodies and read-only callees within the same token budget',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'native-code-context-'));
  try{
    const filler='// irrelevant decoration\n'.repeat(1800);
    const method='private void PlaceAt(Vector3 next) {\n'+('  // preserve body boundary\n'.repeat(230))+'  position = next; ResolveCost();\n}';
    fs.writeFileSync(path.join(root,'Game.cs'),'using UnityEngine;\npublic class Game {\n'+filler+'private Vector3 position;\n'+method+'\n'+filler+'}\n');
    fs.writeFileSync(path.join(root,'Economy.cs'),'public class Economy { private int gold = 10; public void ResolveCost() { gold -= 1; } }');
    const context=focusedSymbolContext(root,'unity',['Game.cs'],{contextFiles:['Game.cs','Economy.cs'],sourceDependencies:[{path:'Economy.cs',symbol:'ResolveCost',direction:'CALLEE'}],editContract:{responsibilityConfidence:'HIGH',primaryTargets:['PlaceAt'],ownedState:['position']}});
    assert.ok(context.files.some(row=>row.path==='Game.cs'&&row.content.includes(method)),'retain the entire function, including its final state mutation');
    assert.ok(context.files.some(row=>row.path==='Economy.cs'&&row.editable===false&&row.content.includes('gold -= 1')));
    assert.ok(context.files.every(row=>row.path!=='Economy.cs'||row.editable===false));
    assert.ok(context.bytes<=48000);
    assert.equal(context.codingAnalysisVersion,2);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('blueprint rejection uses the existing generation retry and retains the repaired report',async t=>{
  const root=tempRoot();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.writeFileSync(path.join(root,'ui.js'),'const x=1;');
  const first=path.join(root,'first.json'),second=path.join(root,'second.json');
  const edits=[{path:'ui.js',find:'const x=1;',replace:'const x=2;'}];
  fs.writeFileSync(first,JSON.stringify({edits}));fs.writeFileSync(second,JSON.stringify({edits,interfaceBlueprint:{version:1,designFingerprint:'checked'}}));
  const result=await generateCandidateWithRecovery({prompt:'Engine: web\nAllowed edit paths: ui.js\ngameProductionINTERFACE={"required":true}\n=== FILE ui.js [EDITABLE]\nconst x=1;',target:'web',sourceRoot:root,sourceRootRelative:'web-games/demo',responsibleFiles:['ui.js'],allowFullRewrite:false,responseFiles:[first,second],candidateValidator:candidate=>{if(!candidate.interfaceBlueprint)throw new Error('INTERFACE_BLUEPRINT_INVALID:INTERFACE_BLUEPRINT_MISSING');return{pass:true};}});
  assert.equal(result.generation.attempts,2);assert.equal(result.candidate.interfaceBlueprint.designFingerprint,'checked');
});
test('asset source references group shared paths without dropping any selected asset',()=>{
  const candidates=Array.from({length:500},(_,i)=>({
    assetId:'selected-asset-'+i,sourceFiles:['assets/shared/factory.js','assets/shared/actor.glb'],path:'assets/shared/actor.glb'
  }));
  candidates.push({assetId:'different-source',sourceFiles:['assets/other/factory.js'],path:''});
  const prompt=buildPrompt({
    target:'web',goal:'Apply the selected library',
    internalAssetSourceUsage:{
      exactFamilies:{CREATURE:['CREATURE_A']},flowSelections:[],sourceCandidates:candidates,
      fingerprint:'fixture-selection',libraryVersion:1,synchronization:{mode:'DELTA'},
      sourceConsumptionSequence:['READ','APPLY'],usageMatrix:[]
    }
  },{files:[]},[]);
  const row=prompt.split('\n').find(line=>line.startsWith('Selected source/API references'));
  assert.ok(Buffer.byteLength(row)<12000);
  assert.equal(row.split('assets/shared/factory.js').length-1,1);
  assert.equal(row.split('assets/shared/actor.glb').length-1,1);
  for(const candidate of candidates)assert.ok(row.includes(candidate.assetId));
  assert.match(row,/different-source@assets\/other\/factory\.js/);
});

test('asset Web first request bounds planner history while preserving binding and visual repair contracts',async(t)=>{
  process.env.VIBE2_EXECUTION_LANE='asset-development';
  const source='function render(){ return "current visual"; }';
  const work={
    target:'web',goal:'Repair the current Web presentation.\n'+'Historical library planning. '.repeat(240000),
    assetProductionLane:true,
    assetProduction:{
      decisions:[],flowAssetRequirements:[{family:'CREATURE',role:'HERO'}],
      flowAssetLoadout:{selections:[{assetId:'actual-hero',sourceFiles:['assets/hero.glb']}]},
      styleBible:{styleFamily:'COZY'},qualityDNA:{minimumFloors:{SILHOUETTE:'HERO_GRADE'}},
      nativeAuthoringExecution:{target:'web',generatedFiles:['assets/hero.glb']},
      generatedAssetOutputContract:{fakeBinaryForbidden:true},
      runtimeVisualRepair:{defects:[{id:'clipped-hand',sourceHash:'current-source-hash',lockedParameters:['hitTiming']}]}
    },
    internalAssetSourceUsage:{
      exactFamilies:{CREATURE:['ACTUAL_HERO']},flowSelections:[],
      sourceCandidates:[{assetId:'actual-hero',sourceFiles:['assets/hero.glb'],path:''}],
      fingerprint:'fixture-current-library',libraryVersion:1,synchronization:{mode:'DELTA'},
      sourceConsumptionSequence:['READ','APPLY'],usageMatrix:[]
    }
  };
  const context={files:[{path:'game.js',editable:true,content:source}],internalAssetApiIndex:'assets/factory.js: createHero(options)'};
  const prompt=buildPrompt(work,context,['game.js']);
  assert.ok(Buffer.byteLength(prompt)>6600000);
  const requests=[];
  const keys=['GEMINI_API_KEY','VIBE2_GAME_SOURCE_PROVIDER','VIBE2_GEMINI_MODEL','VIBE2_GEMINI_BACKUP_MODEL','GROQ_API_KEY','OPENROUTER_API_KEY','VIBE2_EXTERNAL_FREE_ROTATION','VIBE2_GROQ_FREE_PLAN_VERIFIED','VIBE2_V4_OFFLINE_ONLY','VIBE2_ROBLOX_NO_MODEL_ONLY','VIBE2_V4_NO_EXTERNAL_API'];
  const previous=Object.fromEntries(keys.map(key=>[key,process.env[key]]));
  t.after(()=>{for(const [key,value] of Object.entries(previous)){if(value===undefined)delete process.env[key];else process.env[key]=value;}});
  for(const key of keys)delete process.env[key];
  process.env.GEMINI_API_KEY='test-key-not-real';
  process.env.VIBE2_GAME_SOURCE_PROVIDER='GEMINI_API';
  t.mock.method(globalThis,'fetch',async(url,options)=>{
    assert.match(String(url),/^https:\/\/generativelanguage\.googleapis\.com\//);
    requests.push(JSON.parse(options.body));
    // 인증·결제 차단은 다른 무료 모델이나 유료 호출로 우회하지 않아야 한다.
    return {ok:false,status:403};
  });
  await assert.rejects(generateCandidateWithRecovery({
    prompt,model:'qwen3:4b-instruct',target:'web',allowFullRewrite:false,responsibleFiles:['game.js'],sourceRootRelative:'web-games/demo'
  }),/GEMINI_AUTH_OR_BILLING_BLOCKED_NO_LOCAL_FALLBACK:403/);
  assert.equal(requests.length,1);
  const sent=requests[0];
  const sentPrompt=sent.contents[0].parts[0].text;
  assert.ok(Buffer.byteLength(sentPrompt)<64000);
  assert.ok(Number.isFinite(sent.generationConfig.maxOutputTokens));
  assert.ok(sent.generationConfig.maxOutputTokens>0&&sent.generationConfig.maxOutputTokens<=16384);
  for(const expected of [source,'ACTUAL_HERO','actual-hero@assets/hero.glb','createHero(options)','HERO_GRADE','fakeBinaryForbidden','clipped-hand','current-source-hash','hitTiming']){
    assert.ok(sentPrompt.includes(expected),'missing implementation input: '+expected);
  }
  assert.match(sentPrompt,/Return JSON only/i);
  assert.equal(work.assetProduction.flowAssetLoadout.selections.length,1);
});

// 테스트 실행 환경: 호출한 작업 흐름의 작업군이 개별 검증 조건을 바꾸지 않게 격리한다.
const inheritedExecutionLane = process.env.VIBE2_EXECUTION_LANE;
test.beforeEach(() => {
  process.env.VIBE2_EXECUTION_LANE = 'game-primary';
});
test.afterEach(() => {
  if (inheritedExecutionLane === undefined) delete process.env.VIBE2_EXECUTION_LANE;
  else process.env.VIBE2_EXECUTION_LANE = inheritedExecutionLane;
});

function tempRoot({preserveOwnerFocus=false}={}) {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-source-worker-'));
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  fs.mkdirSync(path.dirname(policyPath),{recursive:true});
  const canonical=fs.readFileSync(new URL('../company-learning/platform-release-roadmap.json',import.meta.url),'utf8');
  // 가상 게임의 소스·저장·권한 검사는 현재 게임 선택과 분리한다. 실제 운영 정책과 나머지 제한은 보존한다.
  if(preserveOwnerFocus)fs.writeFileSync(policyPath,canonical);
  else {
    const policy=JSON.parse(canonical);
    policy.developmentLifecycleMachine.focusedDevelopmentCaretakers.enabled=false;
    fs.writeFileSync(policyPath,JSON.stringify(policy));
  }
  return root;
}
test('photo teacher reaches actual image-byte observation and keeps inferred geometry unverified',async t=>{
  const {observeAssetReferenceImages}=await import('../tools/vibe2-source-worker.mjs');
  const {createVibeReferenceImageStudyRequest}=await import('../assets/vibe-environment-director.js');
  const root=tempRoot();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const bytes=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l1EAAAAASUVORK5CYII=','base64');
  fs.writeFileSync(path.join(root,'reference.png'),bytes);
  const hash=crypto.createHash('sha256').update(bytes).digest('hex');
  const request=createVibeReferenceImageStudyRequest({sourceId:'fixture',sourceType:'USER_PROVIDED_OR_OWNED_IMAGE',imageRef:'reference.png',sourceHash:hash,purpose:'ASSET_CREATION'});
  const order={target:'roblox',assetProductionLane:true,assetProduction:{decisions:[{type:'creature'}],imageAssetCreation:{enabled:true,studies:[{request}]}}};
  let sent;
  const observation=await observeAssetReferenceImages({order,cwd:root,model:'test-vision-model',requestModel:async(prompt,options)=>{sent={prompt,options};return JSON.stringify(Object.fromEntries(request.requestedFields.map(key=>[key,'Test fixture proposal; not an observed real subject.'])));}});
  assert.equal(sent.options.images[0],bytes.toString('base64'));
  assert.match(sent.prompt,/ordinary photographs/);
  assert.match(sent.prompt,/not a measured top-down map/);
  assert.equal(observation.observations[0].sourceHash,hash);
  assert.equal(observation.observations[0].pixelInputDelivered,true);
  assert.equal(observation.observations[0].verifiedAgainstSource,false);
  assert.equal(observation.observations[0].creativeCompletion.observedGeometry,false);
  const prompt=buildPrompt({...order,imageAssetObservation:observation},{files:[]},[]);
  const recipe=JSON.parse(prompt.split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  assert.equal(recipe.photoReferenceLessons.length,7);
  assert.equal(recipe.surfaceCraft.lessons.length,12);
  assert.equal(recipe.creatureCraft.lessons.length,9);
  assert.equal(recipe.actorAI,null);
  assert.ok(prompt.includes(hash));
  assert.equal(recipe.productionVerified,false);
  await assert.rejects(observeAssetReferenceImages({order,cwd:root,model:''}),/IMAGE_ASSET_VISION_MODEL_REQUIRED/);
});

test('asset teacher consumes canonical production decisions and styles in the real source prompt',()=>{
  const plan=buildVibeAssetProductionPlan({target:'roblox',task:{gameId:'demo',goal:'character enemy boss background item prop effect ui animation',styleFamily:'COZY'},manifest:{assets:[]},presetCatalog:{presets:[]}});
  const order={target:'roblox',goal:'asset production',selectedTask:{assetProductionLane:true},assetProduction:plan};
  const context={files:[]},marker='[INTERNAL ASSET TEACHER PRACTICE BEGIN]';
  const prompt=buildPrompt(order,context,[]);
  assert.equal(prompt.split(marker).length-1,1);
  const recipe=JSON.parse(prompt.split(marker+'\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  assert.deepEqual(recipe.unmappedFamilies,[]);
  for(const family of ['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','SKILL','MATERIAL','AUDIO','PROP','VFX','UI','MOTION'])assert.ok(recipe.familyLessons.some(row=>row.family===family),family);
  for(const id of ['MODERN_BUILDINGS','MEDIEVAL_BUILDINGS','SETTLEMENT_LAYOUT','BACKGROUND_LAYERS','WEATHER_PRESENTATION','SET_DRESSING','ITEM_REPRESENTATIONS','INVENTORY_VARIANTS','MENU_NAVIGATION','SYSTEM_SCREENS'])assert.ok(recipe.domainModules.some(row=>row.id===id),id);
  assert.equal(recipe.style.profileKey,'COZY');
  assert.equal(recipe.style.expression.axes.MOTION_ENERGY,'SUBTLE');
  assert.equal(recipe.status,'PRACTICE_ONLY');
  assert.equal(recipe.runtimeVerified,false);
  assert.ok(!buildPrompt({...order,selectedTask:{}},context,[]).includes(marker));
  assert.ok(!prompt.includes('[MOTION TEACHER PRACTICE BEGIN]'));
});

test('craft teacher selects explicit production requests and excludes unrelated families and engines',()=>{
  const extract=order=>JSON.parse(buildPrompt(order,{files:[]},[]).split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  for(const goal of ['동물 몬스터 털 비늘 재질 제작','animal creature surface texture creation']){
    const recipe=extract({target:'roblox',assetProductionLane:true,goal,assetProduction:{decisions:[{type:'creature'}]}});
    assert.equal(recipe.surfaceCraft.lessons.length,12);assert.equal(recipe.creatureCraft.lessons.length,9);
  }
  const base={target:'roblox',assetProductionLane:true,goal:'monster material',assetProduction:{decisions:[{type:'ui'}]}};
  assert.equal(extract(base).surfaceCraft,null);assert.equal(extract(base).creatureCraft,null);
  for(const target of ['web','unity',undefined]){
    const recipe=extract({...base,target,assetProduction:{decisions:[{type:'creature'}]}});
    assert.equal(recipe.surfaceCraft,null);assert.equal(recipe.creatureCraft,null);
  }
});

test('material family enables native surface craft and motion receives actual form and clip',()=>{
  const extract=(work,options={})=>JSON.parse(buildPrompt(work,{files:[]},[],options).split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  const material=extract({target:'roblox',assetProductionLane:true,goal:'refine existing object',assetProduction:{decisions:[{type:'MATERIAL'}]}});
  assert.ok(material.surfaceCraft);assert.equal(material.surfaceStudy.nativePlatform,'ROBLOX');
  const motion=extract({target:'roblox',assetProductionLane:true,goal:'refine assigned attack',selectedTask:{clipId:'attack'},assetProduction:{decisions:[{type:'MOTION'}]}},{motionCoaching:{evidence:{form:'ARACHNID',targetId:'spider'}}});
  assert.equal(motion.studioMotion.performanceStudy.bodyPlan,'ARACHNID');
  assert.equal(motion.studioMotion.performanceStudy.archetype,'SPIDER');
  assert.deepEqual(motion.studioMotion.lessons.map(row=>row.role),['LIGHT_COMBO']);
  assert.equal(motion.surfaceStudy,null);
});

test('actor AI teacher reaches monster companion and NPC source prompts only for an assigned AI task',()=>{
  const extract=order=>JSON.parse(buildPrompt(order,{files:[]},[]).split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  for(const type of ['monster','companion','npc']){
    const order={target:'roblox',assetProductionLane:true,goal:'몬스터 동료 NPC AI 관련 코드',assetProduction:{decisions:[{type}]}};
    const recipe=extract(order);
    assert.equal(recipe.actorAI.lessons.length,8);assert.equal(recipe.applicationExamples.filter(row=>row.actorAIOnly).length,4);
    assert.equal(extract({...order,goal:'appearance only'}).actorAI,null);
    assert.equal(extract({...order,target:'web'}).actorAI,null);
  }
});

test('asset teacher survives initial compaction and retries at the model request boundary',async(t)=>{
  const root=tempRoot();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const source='local sway = 0.025\nreturn sway';
  write(path.join(root,'init.luau'),source);
  const work={target:'roblox',assetProductionLane:true,goal:'refine existing visual sway '+('detail '.repeat(20000)),selectedTask:{goal:'기존 머리의 지연 동작을 다듬어라.\n눈과 몸의 색은 바꾸지 마라.\n고개가 멈춘 뒤 작은 잔동작을 유지하라.',focus:'목표는 기존 개체의 동작이다. 다른 개체를 추가하지 마라.'},assetProduction:{decisions:[{type:'creature'}],styleBible:{styleFamily:'COZY'}}};
  const prompt=buildPrompt(work,{files:[{path:'init.luau',editable:true,content:source}]},['init.luau']);
  const requests=[];
  const keys=['GEMINI_API_KEY','VIBE2_GAME_SOURCE_PROVIDER','VIBE2_GEMINI_MODEL','VIBE2_GEMINI_BACKUP_MODEL','GROQ_API_KEY','OPENROUTER_API_KEY','VIBE2_EXTERNAL_FREE_ROTATION','VIBE2_GROQ_FREE_PLAN_VERIFIED','VIBE2_V4_OFFLINE_ONLY','VIBE2_ROBLOX_NO_MODEL_ONLY','VIBE2_V4_NO_EXTERNAL_API'];
  const previous=Object.fromEntries(keys.map(key=>[key,process.env[key]]));
  t.after(()=>{for(const [key,value] of Object.entries(previous)){if(value===undefined)delete process.env[key];else process.env[key]=value;}});
  for(const key of keys)delete process.env[key];
  process.env.GEMINI_API_KEY='test-key-not-real';
  process.env.VIBE2_GAME_SOURCE_PROVIDER='GEMINI_API';
  t.mock.method(globalThis,'fetch',async(url,options)=>{
    assert.match(String(url),/^https:\/\/generativelanguage\.googleapis\.com\//);
    const prompt=JSON.parse(options.body).contents[0].parts[0].text;
    requests.push({prompt});
    const response=requests.length===1
      ?{edits:[{path:'outside.luau',find:'local sway = 0.025',replace:'local sway = 0.035'}]}
      :prompt.includes('Return exactly one JSON object with exactly one key named "replace".')
        ?{replace:'local sway = 0.035'}
        :{edits:[{path:'init.luau',find:'local sway = 0.025',replace:'local sway = 0.035'}]};
    return {ok:true,json:async()=>({candidates:[{content:{parts:[{text:JSON.stringify(response)}]}}]})};
  });
  await generateCandidateWithRecovery({prompt,target:'roblox',responsibleFiles:['init.luau'],sourceRoot:root,sourceRootRelative:'roblox-games/demo',allowFullRewrite:false});
  assert.equal(requests.length,2);
  for(const request of requests){
    const requestMarker='[PRODUCTION REQUEST CONTRACT BEGIN]';
    assert.equal(request.prompt.split(requestMarker).length-1,1);
    const contract=JSON.parse(request.prompt.split(requestMarker+'\n')[1].split('\n')[0]);
    assert.deepEqual(contract.requests,[work.selectedTask.goal,work.selectedTask.focus]);
    assert.deepEqual(contract.allowedPaths,['init.luau']);
    const marker='[INTERNAL ASSET TEACHER PRACTICE BEGIN]';
    assert.equal(request.prompt.split(marker).length-1,1);
    const recipe=JSON.parse(request.prompt.split(marker+'\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
    assert.equal(recipe.style.profileKey,'COZY');assert.equal(recipe.runtimeVerified,false);
    assert.deepEqual(recipe.familyLessons.map(row=>row.family),['CREATURE']);
    assert.ok(recipe.applicationExamples.some(row=>row.id==='FRAME_RATE_INDEPENDENT_FOLLOW'&&row.code.includes('math.exp')));
    assert.ok(recipe.applicationExamples.some(row=>row.id==='TWO_BONE_REACH_GEOMETRY'&&row.code.includes('math.sqrt')));
    assert.ok(recipe.advancedTechniques.some(row=>row.id==='CONTACT_IK_AND_REACH'));
    assert.ok(!recipe.applicationExamples.some(row=>row.id==='STABLE_INVENTORY_FILTER'));
    assert.ok(request.prompt.includes('init.luau'));
    assert.ok(Buffer.byteLength(request.prompt)<20000);
  }
  requests.length=0;
  const cinemaWork={...work,goal:'cinematic cutscene UI '+('detail '.repeat(20000)),assetProduction:{decisions:[{type:'ui'}],styleBible:{styleFamily:'COZY'}}};
  const sourceCoaching='[ROBLOX SOURCE COACHING BEGIN]\nexisting source-bound lifecycle evidence\n[ROBLOX SOURCE COACHING END]';
  const cinemaPrompt=buildPrompt(cinemaWork,{files:[{path:'init.luau',editable:true,content:source}]},['init.luau'],{robloxSourceCoaching:{block:sourceCoaching}});
  await generateCandidateWithRecovery({prompt:cinemaPrompt,target:'roblox',responsibleFiles:['init.luau'],sourceRoot:root,sourceRootRelative:'roblox-games/demo',allowFullRewrite:false});
  assert.equal(requests.length,2);
  for(const request of requests){
    const marker='[INTERNAL ASSET TEACHER PRACTICE BEGIN]';
    assert.equal(request.prompt.split(marker).length-1,1);
    const recipe=JSON.parse(request.prompt.split(marker+'\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
    assert.equal(recipe.cinematicDirection.ideas.length,6);
    assert.equal(request.prompt.split(sourceCoaching).length-1,1);
    assert.equal(recipe.cinematicDirection.productionVerified,false);
    assert.ok(recipe.applicationExamples.some(row=>row.id==='RELEASE_CINEMATIC_OWNERSHIP'&&row.code.includes('pcall')));
    assert.ok(!recipe.applicationExamples.some(row=>row.id==='CUBIC_BEZIER_CAMERA_COMPONENT'));
    assert.ok(Buffer.byteLength(request.prompt)<30000);
  }
  requests.length=0;
  const craftWork={...work,goal:'동물 몬스터 털 비늘 재질 제작 '+('detail '.repeat(20000))};
  const craftPrompt=buildPrompt(craftWork,{files:[{path:'init.luau',editable:true,content:source}]},['init.luau']);
  await generateCandidateWithRecovery({prompt:craftPrompt,target:'roblox',responsibleFiles:['init.luau'],sourceRoot:root,sourceRootRelative:'roblox-games/demo',allowFullRewrite:false});
  assert.equal(requests.length,2);
  for(const request of requests){
    const marker='[INTERNAL ASSET TEACHER PRACTICE BEGIN]';
    assert.equal(request.prompt.split(marker).length-1,1);
    const recipe=JSON.parse(request.prompt.split(marker+'\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
    assert.equal(recipe.surfaceCraft.lessons.length,12);assert.equal(recipe.creatureCraft.lessons.length,9);
    assert.equal(recipe.style.profileKey,'COZY');assert.equal(recipe.productionVerified,false);
    assert.ok(recipe.applicationExamples.some(row=>row.id==='TAPERED_APPENDAGE_WAVE'&&row.code.includes('math.sin')));
    assert.ok(recipe.applicationExamples.some(row=>row.id==='DIRECTIONAL_SURFACE_MASK'));
    assert.ok(Buffer.byteLength(request.prompt)<35000);
  }
  requests.length=0;
  const aiWork={...work,goal:'몬스터 동료 NPC AI 관련 코드 '+('detail '.repeat(20000))};
  const aiPrompt=buildPrompt(aiWork,{files:[{path:'init.luau',editable:true,content:source}]},['init.luau']);
  await generateCandidateWithRecovery({prompt:aiPrompt,target:'roblox',responsibleFiles:['init.luau'],sourceRoot:root,sourceRootRelative:'roblox-games/demo',allowFullRewrite:false});
  assert.equal(requests.length,2);
  for(const request of requests){
    const marker='[INTERNAL ASSET TEACHER PRACTICE BEGIN]';
    assert.equal(request.prompt.split(marker).length-1,1);
    const recipe=JSON.parse(request.prompt.split(marker+'\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
    assert.equal(recipe.actorAI.lessons.length,8);assert.equal(recipe.applicationExamples.filter(row=>row.actorAIOnly).length,4);
    assert.equal(recipe.productionVerified,false);assert.equal(recipe.gameplayAuthority,false);
    assert.ok(Buffer.byteLength(request.prompt)<40000);
  }
});

test('walk teacher reaches the existing source prompt once without promoting learning or changing task scope',()=>{
  const unit={scope:'INTERNAL_ASSET_LIBRARY',objectId:'roblox-world-ghost-bai-wuchang',clipId:'walk',sourcePath:'init.luau',sourceWindow:'function Motion.walk(form, bones, time) return {} end',sourceHash:'a'.repeat(64)};
  const order={target:'roblox',assetProductionLane:true,goal:'Improve the existing walk',assetProduction:{motionRepairWorkUnit:unit}};
  const before=JSON.stringify(order);
  const context={files:[{path:'init.luau',editable:true,content:unit.sourceWindow}]};
  const prompt=buildPrompt(order,context,['init.luau']);
  const marker='[MOTION TEACHER PRACTICE BEGIN]';
  assert.equal(prompt.split(marker).length-1,1);
  const recipe=JSON.parse(prompt.split(marker+'\n')[1].split('\n[MOTION TEACHER PRACTICE END]')[0]);
  assert.equal(recipe.id,'ROBLOX_WALK_TEACHER_V1');
  assert.deepEqual(recipe.lessons.map(row=>row.axis),SINGLE_MOTION_DEPTH_AXES);
  assert.equal(recipe.runtimeVerified,false);
  assert.equal(recipe.status,'PRACTICE_ONLY');
  assert.match(recipe.example.source,/leftSwing \* leftSwing/);
  const assetRecipe=JSON.parse(prompt.split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  assert.deepEqual(assetRecipe.familyLessons.map(row=>row.family),['MOTION']);
  assert.deepEqual(assetRecipe.domainModules,[]);
  assert.deepEqual(assetRecipe.applicationExamples.map(row=>row.id),['HERMITE_POSE_SEGMENT','TWO_BONE_REACH_GEOMETRY','SHORTEST_QUATERNION_BLEND']);
  assert.deepEqual(assetRecipe.studioMotion.lessons.map(row=>row.role),['COMBAT_LOCOMOTION']);
  assert.equal(assetRecipe.studioMotion.productionVerified,false);
  const noCinema=buildPrompt({...order,goal:'cinematic cutscene 동물 몬스터 털 재질 NPC AI',selectedTask:{surfaceCraft:true,creatureCraft:true,actorAI:true}},context,['init.luau']);
  const noCinemaRecipe=JSON.parse(noCinema.split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  assert.equal(noCinemaRecipe.cinematicDirection,null);
  assert.equal(noCinemaRecipe.surfaceCraft,null);assert.equal(noCinemaRecipe.creatureCraft,null);
  assert.equal(noCinemaRecipe.actorAI,null);assert.ok(!noCinemaRecipe.applicationExamples.some(row=>row.actorAIOnly));
  assert.ok(!noCinemaRecipe.applicationExamples.some(row=>row.cinematicOnly));
  assert.match(prompt,/motionRepairReport/);
  assert.equal(JSON.stringify(order),before);
  const internalPrompt=buildPrompt({...order,source:{internalAssetMotion:true}},context,['init.luau'],{motionCoaching:{block:'[INTERNAL MOTION COACHING BEGIN]\nexisting source-bound example\n[INTERNAL MOTION COACHING END]'}});
  assert.equal(internalPrompt.split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]').length-1,1);
  assert.ok(internalPrompt.includes('TWO_BONE_REACH_GEOMETRY'));
  assert.ok(internalPrompt.includes('existing source-bound example'));
  assert.ok(Buffer.byteLength(internalPrompt)<20000);
  const attackPrompt=buildPrompt({...order,source:{internalAssetMotion:true},assetProduction:{...order.assetProduction,motionRepairWorkUnit:{...unit,clipId:'attack'}}},context,['init.luau']);
  const attackRecipe=JSON.parse(attackPrompt.split('[INTERNAL ASSET TEACHER PRACTICE BEGIN]\n')[1].split('\n[INTERNAL ASSET TEACHER PRACTICE END]')[0]);
  assert.deepEqual(attackRecipe.studioMotion.lessons.map(row=>row.role),['LIGHT_COMBO']);
  assert.ok(attackRecipe.applicationExamples.some(row=>row.id==='HERMITE_POSE_SEGMENT'));
  assert.ok(!attackPrompt.includes('[MOTION TEACHER PRACTICE BEGIN]'));
  for(const other of [{...order,target:'web'},{...order,assetProductionLane:false},{...order,assetProduction:{}},{...order,assetProduction:{motionRepairWorkUnit:{...unit,clipId:'attack'}}}])assert.ok(!buildPrompt(other,context,['init.luau']).includes(marker));
});

function singleMotionFixture(t){
  const root=tempRoot();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const before=['pose = t','weight = t','arc = t','contact = t','overlap = t','settle = t'];
  const after=['pose = smoothstep(t) + walkLean(t)','weight = supportWeight(t)','arc = jointArc(t)','contact = footContact(t)','overlap = delayedRotation(t)','settle = dampedRecovery(t)'];
  const window='function brideWalk(t) {\n'+before.map(line=>'  '+line+';').join('\n')+'\n}';
  const source='const objectId = "bride";\nconst duration = 1.05;\n'+window+'\nfunction brideIdle(t) { return t; }\n';
  write(path.join(root,'motion.js'),source);
  const unit={required:true,objectCount:1,motionCount:1,estimatedModificationMinutes:60,objectId:'bride',clipId:'walk',sourcePath:'motion.js',sourceHash:crypto.createHash('sha256').update(source).digest('hex'),sourceWindow:window,objectBindingEvidence:'const objectId = "bride";',clipBindingEvidence:'function brideWalk(t)',lockedSource:['const duration = 1.05;']};
  const order={assetProductionLane:true,assetProduction:{motionRepairWorkUnit:unit}};
  const replacement='function brideWalk(t) {\n'+after.map(line=>'  '+line+';').join('\n')+'\n}';
  const candidate={edits:[{path:'motion.js',find:window,replace:replacement}],newFiles:[],replaceFiles:[],motionRepairReport:{objectId:'bride',clipId:'walk',depthEvidence:SINGLE_MOTION_DEPTH_AXES.map((axis,i)=>({axis,before:before[i],after:after[i]}))}};
  return{order,candidate,sourceRoot:root,responsibleFiles:['motion.js'],unit};
}

test('single motion work unit accepts one complete function and keeps native quality unverified',t=>{
  const f=singleMotionFixture(t),result=evaluateSingleMotionWorkUnit(f);
  assert.equal(result.pass,true);assert.equal(result.runtimeVerified,false);
  assert.equal(result.qualityStatus,'NATIVE_BEFORE_AFTER_QA_REQUIRED');
  assert.equal(result.objectId,'bride');assert.equal(result.clipId,'walk');
  assert.equal(result.estimatedModificationMinutes,60);
  assert.notEqual(result.changedSourceHash,result.sourceHash);
  assert.equal(f.candidate.edits.length,1);
  const contract={phase:'BUILD_UP',focusPillar:'PRESENTATION',requiredConnectedImprovements:{min:3}};
  assert.equal(evaluateStudioQualityCandidateDelta({...f,contract,singleMotionCheck:result}).pass,true);
  assert.equal(evaluateStudioQualityCandidateDelta({...f,contract}).pass,false);
});
test('design-grounded Roblox gameplay BUILD_UP rejects presentation-only delta and accepts gameplay code delta',()=>{
  const contract={phase:'BUILD_UP',focusPillar:'CORE_FUN',requiredConnectedImprovements:{min:1},realSourceDeltaRequired:true,gameplaySourceDeltaRequired:true};
  const visualOnly={edits:[{path:'client/Game.client.luau',find:'root.BackgroundColor3 = Color3.fromRGB(18, 28, 48)',replace:'root.BackgroundColor3 = Color3.fromRGB(28, 38, 58)'}],newFiles:[],replaceFiles:[]};
  const blocked=evaluateStudioQualityCandidateDelta({candidate:visualOnly,contract});
  assert.equal(blocked.pass,false);
  assert.equal(blocked.reason,'GAMEPLAY_SOURCE_DELTA_REQUIRED');
  assert.equal(blocked.gameplayUnits,0);
  const gameplay={edits:[{path:'server/Game.server.luau',find:'player:SetAttribute("Progress", 0)',replace:'player:SetAttribute("Progress", 1)'}],newFiles:[],replaceFiles:[]};
  const accepted=evaluateStudioQualityCandidateDelta({candidate:gameplay,contract});
  assert.equal(accepted.pass,true);
  assert.equal(accepted.gameplayUnits,1);
  assert.deepEqual(accepted.gameplayFiles,['server/Game.server.luau']);
});

test('Roblox gameplay BUILD_UP must apply the gameplay delta on the exact design source anchor',()=>{
  const directive={responsibleSystemsAndFiles:{sourceAnchors:[
    {file:'roblox-games/demo/server/Game.server.luau',symbol:'attack'},
    {file:'roblox-games/demo/shared/GameConfig.luau',symbol:'Damage'}
  ]}};
  const unrelated={
    edits:[
      {path:'server/Game.server.luau',find:'local label = "ready"',replace:'local label = "armed"'},
      {path:'client/Game.client.luau',find:'remote:FireServer("attack")',replace:'remote:FireServer("attack", true)'}
    ],
    newFiles:[],replaceFiles:[]
  };
  const blocked=evaluateRobloxDesignAnchorGrounding({
    candidate:unrelated,directive,sourceRootRelative:'roblox-games/demo',required:true,
    gameplayFiles:['client/Game.client.luau']
  });
  assert.equal(blocked.pass,false);
  assert.equal(blocked.reason,'ROBLOX_DESIGN_GAMEPLAY_ANCHOR_NOT_TOUCHED');
  const grounded={edits:[{path:'server/Game.server.luau',find:'local function attack(player)',replace:'local function attack(player, target)'}],newFiles:[],replaceFiles:[]};
  const accepted=evaluateRobloxDesignAnchorGrounding({
    candidate:grounded,directive,sourceRootRelative:'roblox-games/demo',required:true,
    gameplayFiles:['server/Game.server.luau']
  });
  assert.equal(accepted.pass,true);
  assert.deepEqual(accepted.matchedPaths,['server/Game.server.luau']);
});

test('single motion work unit planner carries the exact binding without silently shrinking an invalid batch',t=>{
  const f=singleMotionFixture(t);
  const plan=buildVibeAssetProductionPlan({repoRoot:f.sourceRoot,target:'web',task:{motionRepairWorkUnit:f.unit},manifest:{assets:[]},presetCatalog:{presets:[]}});
  assert.equal(plan.motionRepairWorkUnit.sourceWindow,f.unit.sourceWindow);
  assert.equal(plan.motionRepairWorkUnit.sourceHash,f.unit.sourceHash);
  assert.equal(plan.motionRepairWorkUnit.objectCount,1);
  assert.equal(plan.motionRepairWorkUnit.motionCount,1);
  assert.equal(plan.motionRepairWorkUnit.runtimeVerified,false);
  const batch=buildVibeAssetProductionPlan({repoRoot:f.sourceRoot,target:'web',task:{motionRepairWorkUnit:{...f.unit,objectCount:2}},manifest:{assets:[]},presetCatalog:{presets:[]}});
  assert.equal(batch.motionRepairWorkUnit.objectCount,2);
  assert.equal(evaluateSingleMotionWorkUnit({...f,order:{...f.order,assetProduction:batch}}).pass,false);
});
test('single motion work unit survives canonical queue persistence and enters the existing asset lane',t=>{
  const f=singleMotionFixture(t);
  const queue=createVibeContinuousQueue({tasks:[{id:'one-motion',target:'web',gameId:'demo',sourceRoot:'web-games/demo',responsibleFiles:['motion.js'],motionRepairWorkUnit:f.unit}]});
  const persisted=createVibeContinuousQueue(JSON.parse(JSON.stringify(queue))).tasks[0];
  assert.deepEqual(persisted.motionRepairWorkUnit,f.unit);
  assert.equal(persisted.assetProductionLane,true);
  assert.ok(persisted.evidence.includes('single-object-motion-repair:v1'));
  const plan=buildVibeAssetProductionPlan({repoRoot:f.sourceRoot,target:'web',task:persisted,manifest:{assets:[]},presetCatalog:{presets:[]}});
  assert.equal(plan.motionRepairWorkUnit.sourceHash,f.unit.sourceHash);
});
test('single motion work unit central budget means sixty minutes of modification excluding preparation and QA',()=>{
  const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const unit=policy.assetProductionParallelContract.companyGraphicsLibrary24h.studioMotionProgram.baseQualityWorkSession;
  assert.equal(unit.objectCount,1);assert.equal(unit.motionCount,1);
  assert.equal(Object.values(unit.stageMinutes).reduce((a,b)=>a+b,0),60);
  assert.equal(unit.preparationAndQaIncludedInModificationBudget,false);
  assert.equal(unit.noIdlePaddingToFillBudget,true);
  assert.equal(unit.separateWorkerRequired,false);
  const guide=assetProductionGuidance({kind:'vibe2-asset-production-plan',companyGraphicsLibrary:{baseMotionQualityWorkSession:unit}});
  assert.match(guide,/오브젝트 1개와 기존 동작 1개/);
  assert.match(guide,/실제 수정 작업량의 추정치/);
  assert.doesNotMatch(guide,/실제 관절 곡선 수정 30분/);
});
test('single motion work unit rejects another clip even in the same responsible file',t=>{
  const f=singleMotionFixture(t);
  f.candidate.edits.push({path:'motion.js',find:'return t;',replace:'return t * 2;'});
  assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_EDIT_OUTSIDE_WINDOW');
});
test('single motion work unit cannot silently replace a whole-game graphics assignment',t=>{
  const f=singleMotionFixture(t);f.order.presentationQuality={required:true,pass:'ASSET_ADAPTATION'};
  assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_PRESENTATION_SCOPE_CONFLICT');
});
test('single motion work unit rejects stale source, multiple objects and unbound requests',t=>{
  const f=singleMotionFixture(t);f.unit.sourceHash='old';
  assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_STALE_SOURCE');
  f.unit.objectCount=2;assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_UNIT_SCOPE_INVALID');
  assert.equal(evaluateSingleMotionWorkUnit({order:{selectedTask:{evidence:['single-object-motion-repair:v1']}}}).pass,false);
  assert.equal(evaluateSingleMotionWorkUnit({order:{}}).required,false);
});
test('single motion work unit rejects fake detail reports and unchanged evidence',t=>{
  const f=singleMotionFixture(t),row=f.candidate.motionRepairReport.depthEvidence[0];
  row.after='polished to Disney quality';
  assert.match(evaluateSingleMotionWorkUnit(f).reason,/UNGROUNDED_DEPTH/);
  row.after=row.before;assert.match(evaluateSingleMotionWorkUnit(f).reason,/UNGROUNDED_DEPTH/);
  f.candidate.motionRepairReport.depthEvidence=[];
  assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_DEPTH_EVIDENCE_REQUIRED');
});
test('single motion work unit keeps predeclared sound axes unchanged without awarding fake change credit',t=>{
  const f=singleMotionFixture(t),row=f.candidate.motionRepairReport.depthEvidence[0];
  f.candidate.edits[0].replace=f.candidate.edits[0].replace.replace(row.after,row.before);
  row.after=row.before;row.status='PRESERVED';
  assert.match(evaluateSingleMotionWorkUnit(f).reason,/PRESERVATION_NOT_BOUND/);
  f.unit.preservedAxes={[row.axis]:row.before};
  const result=evaluateSingleMotionWorkUnit(f);
  assert.equal(result.pass,true);assert.equal(result.changedAxes.includes(row.axis),false);
  assert.equal(result.runtimeVerified,false);
});
test('single motion work unit preserves binding, timing and existing source authority',t=>{
  const f=singleMotionFixture(t);
  f.candidate.edits[0].replace=f.candidate.edits[0].replace.replace('brideWalk','otherWalk');
  assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_LOCK_CHANGED');
  f.unit.sourcePath='../motion.js';assert.equal(evaluateSingleMotionWorkUnit(f).reason,'SINGLE_MOTION_RESPONSIBLE_PATH_REQUIRED');
});
test('single motion work unit prompt asks for active modification depth and full evidence',t=>{
  const f=singleMotionFixture(t);
  const prompt=buildPrompt({...f.order,target:'web',goal:'one motion'},{files:[{path:'motion.js',content:f.unit.sourceWindow,editable:true}]},f.responsibleFiles,{focusedWebRepair:true});
  assert.match(prompt,/sixty minutes of active modification depth/);
  assert.match(prompt,/SINGLE MOTION WORK UNIT BEGIN/);
  assert.match(prompt,/motionRepairReport/);
  assert.doesNotMatch(prompt,/FOCUSED WEB REPAIR STREAM CONTRACT/);
});
test('single motion work unit retry keeps full JSON and rejects partial depth before accepting the same target',async t=>{
  const f=singleMotionFixture(t);
  const shallow=structuredClone(f.candidate);shallow.motionRepairReport.depthEvidence=[];
  const first=path.join(f.sourceRoot,'first.json'),second=path.join(f.sourceRoot,'second.json');
  write(first,JSON.stringify(shallow));write(second,JSON.stringify(f.candidate));
  const prompt=buildPrompt({...f.order,target:'web',goal:'one motion'},{files:[{path:'motion.js',content:f.unit.sourceWindow,editable:true}]},f.responsibleFiles,{focusedWebRepair:true});
  const result=await generateCandidateWithRecovery({prompt,target:'web',sourceRoot:f.sourceRoot,sourceRootRelative:'web-games/demo',responsibleFiles:f.responsibleFiles,allowFullRewrite:false,focusedWebRepair:true,singleMotionWorkUnit:true,responseFiles:[first,second],candidateValidator(candidate){const r=evaluateSingleMotionWorkUnit({...f,candidate});if(!r.pass)throw new Error(r.reason);return r;}});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.completionMode,'JSON_SINGLE_MOTION');
  assert.equal(result.candidate.motionRepairReport.clipId,'walk');
  assert.equal(result.candidateValidation.runtimeVerified,false);
});
function write(file, content) { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, content, 'utf8'); }
test('single motion generation sends the required patch schema through the approved free provider request',async t=>{
  const f=singleMotionFixture(t),requests=[];
  // 실제 인증·유료 호출 없이 기존 무료 공급자 요청 함수와 후보 검증을 함께 실행한다.
  const keys=['GEMINI_API_KEY','VIBE2_GAME_SOURCE_PROVIDER','VIBE2_GEMINI_MODEL','VIBE2_GEMINI_BACKUP_MODEL','GROQ_API_KEY','OPENROUTER_API_KEY','VIBE2_EXTERNAL_FREE_ROTATION','VIBE2_GROQ_FREE_PLAN_VERIFIED','VIBE2_V4_OFFLINE_ONLY','VIBE2_ROBLOX_NO_MODEL_ONLY','VIBE2_V4_NO_EXTERNAL_API'];
  const previous=Object.fromEntries(keys.map(key=>[key,process.env[key]]));
  t.after(()=>{for(const [key,value] of Object.entries(previous)){if(value===undefined)delete process.env[key];else process.env[key]=value;}});
  for(const key of keys)delete process.env[key];
  process.env.GEMINI_API_KEY='test-key-not-real';
  process.env.VIBE2_GAME_SOURCE_PROVIDER='GEMINI_API';
  t.mock.method(globalThis,'fetch',async(url,options)=>{
    requests.push({url:String(url),body:JSON.parse(options.body)});
    return {ok:true,json:async()=>({candidates:[{content:{parts:[{text:JSON.stringify(f.candidate)}]}}]})};
  });
  const prompt=buildPrompt({...f.order,target:'web'},{files:[{path:'motion.js',content:f.unit.sourceWindow}]},f.responsibleFiles);
  const result=await generateCandidateWithRecovery({prompt,model:'test-local-model',target:'web',sourceRoot:f.sourceRoot,sourceRootRelative:'web-games/demo',responsibleFiles:f.responsibleFiles,allowFullRewrite:false,singleMotionWorkUnit:true,candidateValidator(candidate){const check=evaluateSingleMotionWorkUnit({...f,candidate});if(!check.pass)throw new Error(check.reason);return check;}});
  assert.equal(requests.length,1);
  assert.match(requests[0].url,/^https:\/\/generativelanguage\.googleapis\.com\//);
  const sentPrompt=requests[0].body.contents[0].parts[0].text;
  assert.ok(sentPrompt.includes('Required response schema: '+JSON.stringify(singleMotionResponseSchema())));
  assert.equal(requests[0].body.generationConfig.responseMimeType,'application/json');
  assert.equal(result.generation.completionMode,'JSON_SINGLE_MOTION');
  assert.equal(result.candidateValidation.runtimeVerified,false);
});
test('large non-full source request is compacted before local model generation without widening scope',async t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const sourceRoot=path.join(cwd,'unity-games/demo');
  const relative='Assets/Scripts/GameCore.cs';
  const source='public sealed class GameCore { public int State = 1; }\n';
  write(path.join(sourceRoot,relative),source);
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: improve the existing responsible game source without changing save or gameplay authority',
    'OVERSIZED_PLANNING_CONTEXT='+('duplicate planning detail '.repeat(3200)),
    'Allowed edit paths: '+relative,
    '=== FILE '+relative+' [EDITABLE] ===',
    source
  ].join('\n');
  assert.ok(Buffer.byteLength(prompt,'utf8')>64000);
  const response=path.join(cwd,'answer.json');
  write(response,JSON.stringify({edits:[{path:relative,find:'public int State = 1;',replace:'public int State = 2;'}]}));
  const result=await generateCandidateWithRecovery({
    prompt,target:'unity',sourceRoot,sourceRootRelative:'unity-games/demo',
    responsibleFiles:[relative],allowFullRewrite:false,responseFiles:[response]
  });
  assert.equal(result.generation.attempts,1);
  assert.ok(result.generation.requestPromptBytes<64000);
  assert.ok(result.generation.requestPromptBytes<result.generation.initialPromptBytes);
  assert.equal(result.generation.contextWindow,32768);
  assert.equal(result.candidate.edits.length,1);
  assert.equal(result.candidate.edits[0].path,relative);
});

test('oversized atomic Roblox source and causal-test pair gets bounded initial request without losing either owner',async t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const sourceRoot=path.join(cwd,'roblox-games/demo');
  const gamePath='server/Game.server.luau',testPath='qa/game-causal.test.mjs';
  const gameSource='local combatState = 1\n',testSource='assert.equal(combatState, 1);\n';
  write(path.join(sourceRoot,gamePath),gameSource);
  write(path.join(sourceRoot,testPath),testSource);
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: roblox',
    'Goal: change combat state only with a regression test, preserving existing saves and authority.',
    'UNRELATED_CONTEXT='+('duplicate planning detail '.repeat(52000)),
    'Allowed edit paths: '+gamePath+', '+testPath,
    '=== FILE '+gamePath+' [EDITABLE] ===',
    gameSource.repeat(60),
    '=== FILE '+testPath+' [EDITABLE] ===',
    testSource.repeat(60)
  ].join('\n');
  assert.ok(Buffer.byteLength(prompt,'utf8')>500000);
  const response=path.join(cwd,'answer.json');
  write(response,JSON.stringify({edits:[
    {path:gamePath,find:'local combatState = 1',replace:'local combatState = 2'},
    {path:testPath,find:'assert.equal(combatState, 1);',replace:'assert.equal(combatState, 2);'}
  ]}));
  const result=await generateCandidateWithRecovery({
    prompt,target:'roblox',sourceRoot,sourceRootRelative:'roblox-games/demo',
    responsibleFiles:[gamePath,testPath],allowFullRewrite:false,
    systemAtomicPairRequired:true,responseFiles:[response]
  });
  assert.ok(result.generation.requestPromptBytes<36000);
  assert.ok(result.generation.requestPromptBytes<result.generation.initialPromptBytes);
  assert.equal(result.candidate.edits.length,2);
  assert.deepEqual(new Set(result.candidate.edits.map(edit=>edit.path)),new Set([gamePath,testPath]));
  const compact=buildGenerationRetryPrompt(prompt,{
    responsibleFiles:[gamePath,testPath],attempt:1,oversizedInitial:true,
    systemAtomicPairRequired:true,sourceRoot
  });
  assert.match(compact,/INITIAL BOUNDED SOURCE REQUEST/);
  assert.ok(compact.includes('=== FILE server/Game.server.luau [EDITABLE]'))
  assert.ok(compact.includes('=== FILE qa/game-causal.test.mjs [EDITABLE]'))
});

test('source candidate prompt compaction never applies to asset-development lane',async t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const sourceRoot=path.join(cwd,'unity-games/demo');
  const relative='Assets/Scripts/GameCore.cs';
  const source='public sealed class GameCore { public int State = 1; }\n';
  write(path.join(sourceRoot,relative),source);
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: preserve full asset-development context while editing the exact responsible source',
    'OVERSIZED_ASSET_CONTEXT='+('asset quality context '.repeat(1800)),
    'Allowed edit paths: '+relative,
    '=== FILE '+relative+' [EDITABLE] ===',
    source
  ].join('\n');
  assert.ok(Buffer.byteLength(prompt,'utf8')>16000);
  const response=path.join(cwd,'answer.json');
  write(response,JSON.stringify({edits:[{path:relative,find:'public int State = 1;',replace:'public int State = 2;'}]}));
  const previousLane=process.env.VIBE2_EXECUTION_LANE;
  process.env.VIBE2_EXECUTION_LANE='asset-development';
  try{
    const result=await generateCandidateWithRecovery({
      prompt,target:'unity',sourceRoot,sourceRootRelative:'unity-games/demo',
      responsibleFiles:[relative],allowFullRewrite:false,responseFiles:[response]
    });
    assert.equal(result.generation.requestPromptBytes,Buffer.byteLength(prompt,'utf8'));
    assert.ok(result.generation.contextWindow>=24576);
  }finally{
    if(previousLane===undefined)delete process.env.VIBE2_EXECUTION_LANE;
    else process.env.VIBE2_EXECUTION_LANE=previousLane;
  }
});

test('internal motion coaching selects source-hash-bound matching anatomy and never claims learned weights or runtime quality',()=>{
  const make=(id,clipId='walk')=>buildInternalMotionCoaching({order:{source:{internalAssetMotion:true},assetProduction:{motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:'roblox-world-ghost-'+id,clipId}}}});
  const beast=make('bulgasari'),shroud=make('gwisin-bride'),serpent=make('gangcheori');
  assert.equal(beast.evidence.reference.objectId,'kelpie');
  assert.equal(shroud.evidence.reference.objectId,'banshee');
  assert.equal(serpent.evidence.reference.objectId,'boitata');
  for(const result of [beast,shroud,serpent]){
    assert.equal(result.evidence.advisoryOnly,true);
    assert.equal(result.evidence.applicationVerified,false);
    assert.equal(result.evidence.nativeQualityVerified,false);
    assert.equal(result.evidence.weightTraining,false);
    assert.match(result.block,/DISTILLED DESIGN PRINCIPLES/);
    assert.match(result.block,/VARIATION TASK/);
    assert.match(result.block,/FAILURE CHECKS/);
    assert.equal(crypto.createHash('sha256').update(fs.readFileSync(result.evidence.reference.path)).digest('hex'),result.evidence.reference.sha256);
  }
  assert.match(serpent.block,/siblings under Tail/);
  assert.match(make('jorogumo').block,/SpiderLeft\/Right1\.\.4/);
  assert.equal(make('jorogumo').evidence.reference,null);
  const attack=make('aswang','attack');
  assert.equal(attack.evidence.reference.clipId,'attack');
  assert.match(attack.block,/existing hit timing/);
  assert.equal(make('kelpie').evidence.reference,null,'never use the same module as its own transfer example');
});
test('internal motion coaching drops a stale reference and fails closed on changed rig facts',t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const root='assets/roblox/world-ghosts';
  for(const relative of ['GhostSkinCatalog.luau','GhostSkinFactory.luau','native/build-evidence.json','motions/kelpie/init.luau'])write(path.join(cwd,root,relative),fs.readFileSync(path.join(root,relative),'utf8'));
  const order={source:{internalAssetMotion:true},assetProduction:{motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:'bulgasari',clipId:'walk'}}};
  assert.equal(buildInternalMotionCoaching({cwd,order}).evidence.reference.objectId,'kelpie');
  fs.appendFileSync(path.join(cwd,root,'motions/kelpie/init.luau'),'\n-- uncompiled change');
  assert.equal(buildInternalMotionCoaching({cwd,order}).evidence.reference,null);
  fs.appendFileSync(path.join(cwd,root,'GhostSkinFactory.luau'),'\n-- changed rig');
  assert.equal(buildInternalMotionCoaching({cwd,order}).evidence.retrieved,false);
});
test('internal motion prompt uses one compatible compiled example while retaining all quality axes',()=>{
  const source=fs.readFileSync('assets/roblox/world-ghosts/motions/aswang/init.luau','utf8');
  const unit={scope:'INTERNAL_ASSET_LIBRARY',objectId:'roblox-world-ghost-aswang',clipId:'walk',sourcePath:'init.luau',sourceWindow:source.slice(source.indexOf('function Motion.walk'),source.lastIndexOf('return Motion')).trim(),sourceHash:crypto.createHash('sha256').update(source).digest('hex')};
  const order={target:'roblox',assetProductionLane:true,source:{internalAssetMotion:true},assetProduction:{motionRepairWorkUnit:unit}};
  const context={files:[{path:'init.luau',editable:true,content:source}]};
  const motionCoaching=buildInternalMotionCoaching({order});
  assert.ok(motionCoaching.evidence.reference);
  const prompt=buildPrompt(order,context,['init.luau'],{motionCoaching});
  const duplicated=buildPrompt(order,context,['init.luau'],{motionCoaching:{block:motionCoaching.block}});
  const recipe=JSON.parse(prompt.split('[MOTION TEACHER PRACTICE BEGIN]\n')[1].split('\n[MOTION TEACHER PRACTICE END]')[0]);
  assert.deepEqual(recipe.lessons.map(row=>row.axis),SINGLE_MOTION_DEPTH_AXES);
  assert.equal(recipe.example.reference.sha256,motionCoaching.evidence.reference.sha256);
  assert.equal(recipe.example.source,undefined);
  assert.ok(prompt.includes(motionCoaching.block));
  assert.ok(prompt.includes(unit.sourceWindow));
  assert.ok(Buffer.byteLength(prompt)<Buffer.byteLength(duplicated)-2000);
  assert.match(prompt,/quarter speed/);assert.match(prompt,/worst frame/);
  assert.match(prompt,/motionRepairReport/);assert.match(prompt,/SOURCE SAMPLING/);
  assert.equal(recipe.runtimeVerified,false);
});

test('internal motion sampler rejects invisible-only changes, frozen output, stateful sampling and rig mutation',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const root=path.join(cwd,'assets/roblox/world-ghosts');
  for(const file of ['GhostSkinCatalog.luau','GhostSkinFactory.luau'])write(path.join(root,file),fs.readFileSync(path.join('assets/roblox/world-ghosts',file),'utf8'));
  const sourceRoot=path.join(root,'motions/gwisin-bride');
  const source=fs.readFileSync('assets/roblox/world-ghosts/motions/gwisin-bride/init.luau','utf8');
  write(path.join(sourceRoot,'init.luau'),source);
  const check=insert=>validateCandidateSyntax({sourceRoot,target:'roblox',luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER,internalMotionUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:'roblox-world-ghost-gwisin-bride'},candidate:{edits:[{path:'init.luau',find:' return result',replace:insert+'\n return result'}],newFiles:[],replaceFiles:[]}});
  assert.throws(()=>check(' result.LeftLeg.rx = result.LeftLeg.rx + .1'),/MOTION_VISIBLE_OUTPUT_UNCHANGED/);
  assert.throws(()=>check(' for _,p in pairs(result)do for axis in pairs(p)do p[axis]=0 end end'),/MOTION_VISIBLE_OUTPUT_FROZEN/);
  assert.throws(()=>check(' Motion.calls=(Motion.calls or 0)+1\n result.Head.rx=Motion.calls*.0001'),/MOTION_SAMPLE_ORDER_DEPENDENT/);
  assert.throws(()=>check(' bones.Head.position[1]=.2'),/readonly/);
  assert.throws(()=>check(' result.Root.rx=.1'),/GAMEPLAY_ROOT_CHANGED/);
  const result=check(' result.Head.rx=result.Head.rx+.01*math.sin(time*2)');
  assert.equal(result.pass,true);
  assert.equal(result.scope,'SYNTAX_AND_MOTION_SAMPLES');
  assert.equal(result.motionSamples.count,133);
  assert.equal(result.motionSamples.visibleOutputChanged,true);
  assert.equal(result.motionSamples.reverseOrderDeterministic,true);
  assert.equal(result.runtimeVerified,false);
  assert.equal(result.motionSamples.nativeQualityVerified,false);
  const responseFiles=['result.LeftLeg.rx=result.LeftLeg.rx+.1','result.Head.rx=result.Head.rx+.01*math.sin(time*2)'].map((code,i)=>{
    const file=path.join(cwd,'answer-'+i+'.json');
    write(file,JSON.stringify({edits:[{path:'init.luau',find:' return result',replace:' '+code+'\n return result'}]}));
    return file;
  });
  const recovered=await generateCandidateWithRecovery({prompt:'Engine: roblox\n[SINGLE MOTION WORK UNIT BEGIN]\none source-bound walk\n[SINGLE MOTION WORK UNIT END]',target:'roblox',responsibleFiles:['init.luau'],sourceRootRelative:'assets/roblox/world-ghosts/motions/gwisin-bride',sourceRoot,allowFullRewrite:false,singleMotionWorkUnit:true,responseFiles,candidateValidator:candidate=>validateCandidateSyntax({candidate,sourceRoot,target:'roblox',luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER,internalMotionUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:'roblox-world-ghost-gwisin-bride'}})});
  assert.equal(recovered.generation.attempts,2);
  assert.equal(recovered.generation.completionMode,'JSON_SINGLE_MOTION');
  assert.equal(fs.readFileSync(path.join(sourceRoot,'init.luau'),'utf8'),source);
});

test('internal motion prompt keeps exact scope, short source anchors and complete response contract without the oversized game goal',t=>{
  const f=singleMotionFixture(t);
  f.unit.scope='INTERNAL_ASSET_LIBRARY';
  f.order.source={internalAssetMotion:true};
  f.order.goal='UNRELATED_WHOLE_GAME_REBUILD '.repeat(15000);
  const coaching={block:'[INTERNAL MOTION COACHING BEGIN]\nsource-bound-example\n[INTERNAL MOTION COACHING END]'};
  const prompt=buildPrompt(f.order,{files:[{path:'motion.js',content:'const duration = 1.05;\n'+f.unit.sourceWindow}]},f.responsibleFiles,{motionCoaching:coaching});
  assert.ok(Buffer.byteLength(prompt)<12000);
  assert.ok(prompt.includes(f.unit.sourceWindow));
  assert.ok(prompt.includes(coaching.block));
  assert.match(prompt,/const duration = 1\.05/);
  assert.match(prompt,/sixty minutes of active modification depth/);
  assert.doesNotMatch(prompt,/UNRELATED_WHOLE_GAME_REBUILD/);
  const schema=singleMotionResponseSchema();
  assert.ok(schema.required.includes('edits'));
  assert.equal(schema.properties.edits.minItems,1);
  assert.equal(schema.properties.motionRepairReport.properties.depthEvidence.minItems,6);
  assert.equal(schema.properties.motionRepairReport.properties.depthEvidence.maxItems,6);
  assert.equal(schema.additionalProperties,false);
});
function order({ target = 'unity', root = 'unity-games/demo', responsibleFiles = [], taskId = 'task-1' } = {}) {
  // 실제 중앙 로드/컴파일러가 만든 계약을 테스트 work order에 포함한다.
  // 계약이 누락된 운영 작업의 차단은 source worker에서 계속 강제한다.
  const snapshot=loadCentralPolicySnapshot({repoRoot:process.cwd(),required:true});
  assert.equal(snapshot.valid,true,snapshot.errors.join('|'));
  const compiledWorkContract=compileVibeCentralWorkContract({
    snapshot,task:{id:taskId,gameId:'demo',target},
    plan:{target},responsibleFiles
  });
  return {
    run: true,
    workMode: 'source-change-candidate',
    taskId,
    gameId: 'demo',
    target,
    goal: '기존 책임 파일을 직접 수정해 동작을 보강',
    department: 'development',
    source: { root, responsibleFiles },
    qa: ['syntax', 'regression'],
    workerPolicy: { directMainWrite: false },
    compiledWorkContract
  };
}

function robloxFullGraphicsMotionPatch(accent='70,95,130') {
  return [
    'local RunService = game:GetService("RunService")',
    'local character = Instance.new("Model")',
    'character.Name = "PlayerCharacterVisual"',
    'local enemyBody = Instance.new("MeshPart")',
    'enemyBody.Name = "EnemyBody"',
    'enemyBody.Material = Enum.Material.SmoothPlastic',
    'enemyBody.Color = Color3.fromRGB(' + accent + ')',
    'enemyBody.Parent = character',
    'local weapon = Instance.new("MeshPart")',
    'weapon.Name = "SwordEquipment"',
    'weapon.Material = Enum.Material.Metal',
    'weapon.Parent = character',
    'local terrainRock = Instance.new("MeshPart")',
    'terrainRock.Name = "TerrainRockEnvironment"',
    'terrainRock.Material = Enum.Material.Slate',
    'terrainRock.Color = Color3.fromRGB(58,70,82)',
    'terrainRock.Parent = workspace',
    'local hud = Instance.new("ScreenGui")',
    'hud.Name = "PresentationHud"',
    'local impactVfx = Instance.new("ParticleEmitter")',
    'impactVfx.Name = "ImpactVfx"',
    'impactVfx.Parent = terrainRock',
    'RunService.RenderStepped:Connect(function(dt)',
    '  enemyBody.CFrame = enemyBody.CFrame * CFrame.Angles(0, dt * 0.4, 0)',
    '  weapon.Orientation = weapon.Orientation + Vector3.new(0, dt * 8, 0)',
    'end)',
    'panel.BackgroundColor3 = Color3.fromRGB(' + accent + ')'
  ].join('\n');
}

test('hero asset routing selects stronger local model without changing generation budget',()=>{
  const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/client/Game.client.luau'],taskId:'hero-model'});
  workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
  workOrder.assetProduction={modelRouting:{heroRequested:true,selectedModel:'qwen3:4b-instruct',baselineModel:'qwen3:1.7b',heroModel:'qwen3:4b-instruct',fallbackToBaseline:true,generationBudgetUnchanged:true}};
  const route=resolveAssetSourceModel(workOrder,'qwen3:1.7b');
  assert.equal(route.heroRequested,true);
  assert.equal(route.selectedModel,'qwen3:4b-instruct');
  assert.equal(route.cacheFamily,'vibe2-ollama-v6');
  assert.equal(route.cacheKey,'qwen3-4b-instruct');
  assert.equal(route.generationBudgetUnchanged,true);
  assert.equal(generationAttemptBudget({allowFullRewrite:false,variant:'primary'}),4);
});

test('canonical game source work requires a full dynamic internal library contract',()=>{
  const families=Object.fromEntries(ROBLOX_INTERNAL_ASSET_FAMILIES.map(family=>[family,[family+'_ATOM']]));
  const plan={
    required:true,libraryVersion:109,registryAssetCount:717,evaluatedAssetCount:717,
    compatibleCandidateCount:701,baseMaterialAtomCount:360,fingerprint:'a'.repeat(64),
    allRegistryAssetsScanned:true,allTwelveFamiliesEvaluated:true,
    noArtificialAssetCountCap:true,noArtificialFamilyCountCap:true,
    auditScoreIsUsageGate:false,lowScoreCompatibleAssetUseAllowed:true,
    baseMaterialAllCompatibleAtomsSelected:true
  };
  const usage={
    fingerprint:'b'.repeat(64),registryAssetCount:717,evaluatedAssetCount:717,
    compatibleCandidateCount:701,allRegistryAssetsScanned:true,
    applicationCoverage:{currentBuildUpAllCompatibleCandidatesEligible:true}
  };
  const order={
    target:'unity',
    compiledWorkContract:{version:1},
    assetProduction:{
      allGameDynamicLibraryBinding:plan,
      baseMaterialLoadout:{families,universalAssetFirst:{allFamiliesEvaluated:true,missingFamilies:[]}}
    }
  };
  const pass=assertAllGameDynamicAssetBindingContract({order,target:'unity',usageContract:usage});
  assert.equal(pass.required,true);
  assert.equal(pass.pass,true);
  assert.equal(pass.registryAssetCount,717);
  assert.equal(pass.compatibleCandidateCount,701);
  assert.deepEqual(pass.platformOrder,['ROBLOX','UNITY','WEB']);

  assert.throws(()=>assertAllGameDynamicAssetBindingContract({
    order:{...order,assetProduction:{...order.assetProduction,allGameDynamicLibraryBinding:{...plan,evaluatedAssetCount:716}}},
    target:'unity',usageContract:usage
  }),/ALL_GAME_INTERNAL_LIBRARY_SCAN_INCOMPLETE/);
});

test('Unity dynamic asset binding requires actual native family consumption instead of registry-only markers',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'unity-games/demo');
  write(path.join(root,'Assets/Game.cs'),'public class Game {}\n');
  const bindingPlan={
    required:true,libraryVersion:109,fingerprint:'c'.repeat(64),registryAssetCount:717,compatibleCandidateCount:701,
    candidateCountsByFamily:{UI:20},baseMaterialFamilies:{UI:['FRAME_PANEL','BUTTON_PRIMARY']}
  };
  const applied=[
    'using UnityEngine;',
    'using UnityEngine.UI;',
    'public class Game : MonoBehaviour {',
    '  static readonly string[] UiAtoms = {"FRAME_PANEL","BUTTON_PRIMARY"};',
    '  string[] InternalAssetFamily(string family) => family == "UI" ? UiAtoms : System.Array.Empty<string>();',
    '  void RenderMenu(){',
    '    var atoms = InternalAssetFamily("UI");',
    '    var menuCanvas = GetComponent<Canvas>();',
    '    if (menuCanvas != null) menuCanvas.GetComponent<Image>().sprite = Resources.Load<Sprite>(atoms[0]);',
    '  }',
    '}'
  ].join('\n');
  const pass=evaluateAllGameDynamicAssetBindingCandidate({
    sourceRoot:root,target:'unity',bindingPlan,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'Assets/Game.cs',content:applied}]}
  });
  assert.equal(pass.pass,true,pass.blockers.join(','));
  assert.equal(pass.appliedCount,1);
  assert.equal(pass.changedAppliedFamilyCount,1);
  assert.equal(pass.familyResults.find(row=>row.family==='UI').actualBinding,true);

  for(const unused of [
    applied.replace('menuCanvas.GetComponent<Image>().sprite = Resources.Load<Sprite>(atoms[0])','System.Console.WriteLine(atoms[0])'),
    applied.replace('menuCanvas.GetComponent<Image>().sprite = Resources.Load<Sprite>(atoms[0])','menuCanvas.enabled = atoms.Length > 0'),
    applied.replace('menuCanvas.GetComponent<Image>().sprite = Resources.Load<Sprite>(atoms[0])','/* menuCanvas.GetComponent<Image>().sprite = Resources.Load<Sprite>(atoms[0]); */ System.Console.WriteLine(atoms.Length)')
  ]){
    const unusedResult=evaluateAllGameDynamicAssetBindingCandidate({sourceRoot:root,target:'unity',bindingPlan,
      candidate:{replaceFiles:[{path:'Assets/Game.cs',content:unused}]}});
    assert.equal(unusedResult.pass,false,'UI API near unused registry references cannot prove binding');
  }

  const markerOnly=applied.replace('var menuCanvas = GetComponent<Canvas>();','var menuCanvas = (object)null;')
    .replace('menuCanvas.GetComponent<Image>().sprite = Resources.Load<Sprite>(atoms[0])','System.Console.WriteLine(atoms.Length)');
  const rejected=evaluateAllGameDynamicAssetBindingCandidate({
    sourceRoot:root,target:'unity',bindingPlan,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'Assets/Game.cs',content:markerOnly}]}
  });
  assert.equal(rejected.pass,false);
  assert.ok(rejected.blockers.includes('ALL_GAME_APPLICABLE_ASSET_FAMILY_NOT_BOUND:UI'));
});

test('Unity binding follows registered Resources values and the existing native visual loader',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'unity-games/demo');
  write(path.join(root,'Assets/Resources/CompanyAssets/Menu.png'),'source fixture');
  write(path.join(root,'Assets/Resources/CompanyAssets/Crate.obj'),'source fixture');
  const bindingPlan={required:true,familyCandidates:{
    UI:[{path:'unity-games/demo/Assets/Resources/CompanyAssets/Menu.png'}],
    PROP:[{nativeArtifacts:['unity-games/demo/Assets/Resources/CompanyAssets/Crate.obj']}]
  }};
  const evaluate=(source,plan=bindingPlan,file='Assets/Game.cs')=>evaluateAllGameDynamicAssetBindingCandidate({
    sourceRoot:root,target:'unity',bindingPlan:plan,candidate:{newFiles:[{path:file,content:source}]}
  });
  const ui='Image menu; void Draw(){ var selected = Resources.Load<Sprite>("CompanyAssets/Menu"); menu.sprite = selected; }';
  assert.equal(evaluate(ui).familyResults.find(row=>row.family==='UI').actualBinding,true);
  for(const source of [
    ui.replace('menu.sprite = selected','Debug.Log(selected)'),
    ui.replace('CompanyAssets/Menu','CompanyAssets/Unknown'),
    'Image menu; // menu.sprite = Resources.Load<Sprite>("CompanyAssets/Menu");'
  ])assert.equal(evaluate(source).familyResults.find(row=>row.family==='UI').actualBinding,false);
  assert.equal(evaluate(ui,{required:true,familyCandidates:{UI:[{path:'unity-games/other/Assets/Resources/CompanyAssets/Menu.png'}]}}).familyResults.find(row=>row.family==='UI').actualBinding,false);
  assert.equal(evaluate(ui,bindingPlan,'Assets/Editor/Preview.cs').appliedCount,0);
  const loader=[
    'GameObject BindCompanyVisual(string assetId, Transform parent){',
    '  var source = Resources.Load<GameObject>("CompanyAssets/" + assetId);',
    '  return Instantiate(source,parent);',
    '}',
    'void Draw(){ GameObject prop = BindCompanyVisual("Crate",transform); }'
  ].join('\n');
  assert.equal(evaluate(loader).familyResults.find(row=>row.family==='PROP').actualBinding,true);
  for(const source of [loader.replace('return Instantiate(source,parent)','return null'),loader.replace('"Crate"','"Unknown"'),loader.replace('GameObject prop = BindCompanyVisual("Crate",transform);','')]){
    assert.equal(evaluate(source).familyResults.find(row=>row.family==='PROP').actualBinding,false);
  }
});

test('Web dynamic asset binding requires actual DOM Canvas or WebAudio family consumption',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'web-games/demo');
  write(path.join(root,'index.html'),'<main></main>\n');
  const bindingPlan={
    required:true,libraryVersion:109,fingerprint:'d'.repeat(64),registryAssetCount:717,compatibleCandidateCount:701,
    candidateCountsByFamily:{UI:20},baseMaterialFamilies:{UI:['FRAME_PANEL','BUTTON_PRIMARY']}
  };
  const applied=[
    '<!doctype html><html><body><button id="menu">Open</button><canvas id="game"></canvas><script>',
    'const internalAssetFamilies={UI:["FRAME_PANEL","BUTTON_PRIMARY"]};',
    'const internalAssetFamily=family=>internalAssetFamilies[family]||[];',
    'const menu=document.querySelector("#menu");',
    'const atoms=internalAssetFamily("UI");',
    'menu.classList.add(atoms[0]);',
    '</script></body></html>'
  ].join('\n');
  const pass=evaluateAllGameDynamicAssetBindingCandidate({
    sourceRoot:root,target:'web',bindingPlan,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'index.html',content:applied}]}
  });
  assert.equal(pass.pass,true,pass.blockers.join(','));
  assert.equal(pass.appliedCount,1);

  for(const unused of [
    applied.replace('menu.classList.add(atoms[0]);','console.log(atoms[0]);'),
    applied.replace('menu.classList.add(atoms[0]);','if(atoms.length) menu.classList.add("marker-only");'),
    applied.replace('menu.classList.add(atoms[0]);','// menu.classList.add(atoms[0]);\nconsole.log(atoms[0]);'),
    applied.replace('menu.classList.add(atoms[0]);','/* menu.classList.add(atoms[0]); */')
  ]){
    const unusedResult=evaluateAllGameDynamicAssetBindingCandidate({sourceRoot:root,target:'web',bindingPlan,
      candidate:{replaceFiles:[{path:'index.html',content:unused}]}});
    assert.equal(unusedResult.pass,false,'DOM near unused registry references cannot prove binding');
  }

  const markerOnly=[
    '<!doctype html><html><body><script>',
    'const internalAssetFamilies={UI:["FRAME_PANEL","BUTTON_PRIMARY"]};',
    'const internalAssetFamily=family=>internalAssetFamilies[family]||[];',
    'const menuState=true;',
    'const atoms=internalAssetFamily("UI");',
    'console.log(menuState,atoms.length);',
    '</script></body></html>'
  ].join('\n');
  const rejected=evaluateAllGameDynamicAssetBindingCandidate({
    sourceRoot:root,target:'web',bindingPlan,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'index.html',content:markerOnly}]}
  });
  assert.equal(rejected.pass,false);
  assert.ok(rejected.blockers.includes('ALL_GAME_APPLICABLE_ASSET_FAMILY_NOT_BOUND:UI'));
});

test('Roblox internal asset family binding requires actual family use and rejects false NOT_APPLICABLE',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'roblox-games/demo');
  const expectedFamilies=Object.fromEntries(ROBLOX_INTERNAL_ASSET_FAMILIES.map(family=>[family,[family+'_ATOM']]));
  const configFamilies=ROBLOX_INTERNAL_ASSET_FAMILIES.map(family=>family+' = { "'+family+'_ATOM" }').join(', ');
  write(path.join(root,'shared/GameConfig.luau'),'return { StudioAssets = { Families = { '+configFamilies+' } } }\n');
  write(path.join(root,'client/Game.client.luau'),'local placeholder = true\n');
  const statusRows=ROBLOX_INTERNAL_ASSET_FAMILIES
    .map(family=>`  ${family} = "${family==='UI'?'APPLIED':'NOT_APPLICABLE'}",`)
    .join('\n');
  const appliedUi=[
    'local studioAssetFamilies = {}',
    'local function studioAssetFamily(family) return studioAssetFamilies[family] or {} end',
    'local STUDIO_ASSET_SELECTION = { UI = studioAssetFamily("UI") }',
    'local STUDIO_ASSET_FAMILY_STATUS = {',
    statusRows,
    '}',
    'local root = Instance.new("Frame")',
    'local stroke = Instance.new("UIStroke")',
    'root:SetAttribute("StudioAssetAtoms", table.concat(STUDIO_ASSET_SELECTION.UI, ","))',
    'stroke.Thickness = studioAssetFamily("UI")[1] == "FRAME_PANEL" and 2 or 1'
  ].join('\n');
  const pass=evaluateRobloxInternalAssetFamilyBindingCandidate({
    sourceRoot:root,expectedFamilies,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'client/Game.client.luau',content:appliedUi}]}
  });
  assert.equal(pass.pass,true);
  assert.equal(pass.appliedCount,1);
  assert.equal(pass.notApplicableCount,11);
  assert.equal(pass.changedAppliedFamilyCount,1);

  const genericScaffold=evaluateRobloxInternalAssetFamilyBindingCandidate({
    sourceRoot:root,expectedFamilies,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'client/Game.client.luau',content:appliedUi+'\nlocal camera = workspace.CurrentCamera\nlocal itemCount = 3\nlocal function run() return itemCount end'}]}
  });
  assert.equal(genericScaffold.pass,true,genericScaffold.blockers.join(','));
  assert.equal(genericScaffold.familyResults.find(row=>row.family==='ENVIRONMENT').systemPresent,false);
  assert.equal(genericScaffold.familyResults.find(row=>row.family==='MOTION').systemPresent,false);
  assert.equal(genericScaffold.familyResults.find(row=>row.family==='PROP').systemPresent,false);

  const falseNotApplicable=evaluateRobloxInternalAssetFamilyBindingCandidate({
    sourceRoot:root,expectedFamilies,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'client/Game.client.luau',content:appliedUi+'\nlocal enemy = Instance.new("Model")\nenemy.Name = "EnemyBoss"'}]}
  });
  assert.equal(falseNotApplicable.pass,false);
  assert.ok(falseNotApplicable.blockers.includes('ROBLOX_INTERNAL_ASSET_NOT_APPLICABLE_EXISTING_SYSTEM:CREATURE'));

  const markerOnly=appliedUi
    .replace('local STUDIO_ASSET_SELECTION = { UI = studioAssetFamily("UI") }','local STUDIO_ASSET_SELECTION = { UI = {"UI_ATOM"} }')
    .replace('stroke.Thickness = studioAssetFamily("UI")[1] == "FRAME_PANEL" and 2 or 1','stroke.Thickness = 2');
  const rejected=evaluateRobloxInternalAssetFamilyBindingCandidate({
    sourceRoot:root,expectedFamilies,
    candidate:{edits:[],newFiles:[],replaceFiles:[{path:'client/Game.client.luau',content:markerOnly}]}
  });
  assert.equal(rejected.pass,false);
  assert.ok(rejected.blockers.includes('ROBLOX_INTERNAL_ASSET_FAMILY_NOT_ACTUALLY_BOUND:UI'));

  write(path.join(root,'client/Game.client.luau'),appliedUi);
  const retained=evaluateRobloxInternalAssetFamilyBindingCandidate({sourceRoot:root,expectedFamilies,requireChangedBinding:false});
  assert.equal(retained.pass,true,'an exact existing native binding may be reused without fake source churn');
  assert.equal(retained.changedAppliedFamilyCount,0);
  write(path.join(root,'client/Game.client.luau'),markerOnly);
  const missing=evaluateRobloxInternalAssetFamilyBindingCandidate({sourceRoot:root,expectedFamilies,requireChangedBinding:false});
  assert.equal(missing.pass,false,'reuse still requires actual native consumption');
  const error=new Error('ROBLOX_INTERNAL_ASSET_FAMILY_BINDING_REQUIRED:'+missing.blockers.join(','));
  assert.equal(generationFailureClass(error),'ROBLOX_INTERNAL_ASSET_APPLICATION');
  assert.equal(shouldRetryGenerationError(error),true,'binding failures must enter the existing corrective generation loop');
  write(path.join(root,'client/Game.client.luau'),'local STUDIO_ASSET_FAMILY_STATUS = { '+ROBLOX_INTERNAL_ASSET_FAMILIES.map(family=>family+' = "NOT_APPLICABLE"').join(', ')+' }');
  const empty=evaluateRobloxInternalAssetFamilyBindingCandidate({sourceRoot:root,expectedFamilies,requireChangedBinding:false});
  assert.equal(empty.pass,false,'an empty game cannot bypass required library consumption by marking all families inapplicable');
  assert.ok(empty.blockers.includes('ROBLOX_INTERNAL_ASSET_NO_APPLICABLE_FAMILY_BOUND_IN_CANDIDATE'));
});

// [자동 자산 연결] 기존 바이브 코딩 프롬프트가 제작 플래너의 누락 작업을 직접 소비한다.
test('every Vibe native BUILD_UP receives automatic asset binding recovery without expanding writable source',()=>{
  const order={
    target:'roblox',gameId:'auto-asset-fixture',goal:'Improve current native 3D presentation',
    source:{root:'roblox-games/auto-asset-fixture'},
    assetProduction:{
      baseMaterialLoadout:{
        families:{UI:['FRAME_PANEL'],ENVIRONMENT:['TREE_TRUNK_THICK']},
        universalAssetFirst:{required:true}
      },
      automaticAssetBindingWork:{
        enabled:true,trigger:'EVERY_EXISTING_BUILD_UP',gameId:'auto-asset-fixture',target:'roblox',
        targets:[{assetId:'internal-tree',family:'ENVIRONMENT',status:'NATIVE_SOURCE_BINDING_REQUIRED',
          sourceFiles:['assets/roblox/survival-core-world-v1/tree_trunk_thick.obj'],
          nativeRuntimeVerified:false}],
        verifiedRuntimeEvidenceRequiredBeforePositiveLearning:true,
        preserveGameRulesSaveAndNetwork:true,
        noNewQueue:true
      }
    }
  };
  const prompt=buildPrompt(order,{
    files:[{path:'client/Game.client.luau',editable:true,content:'local Lighting=game:GetService("Lighting")\\n'}]
  },['client/Game.client.luau'],{verifiedExternalLearningContract:{block:''}});
  assert.match(prompt,/AUTOMATIC ASSET BINDING \/ CANONICAL VIBE/);
  assert.match(prompt,/NATIVE_SOURCE_BINDING_REQUIRED/);
  assert.match(prompt,/internal-tree/);
  assert.match(prompt,/exact artifact and independent engine evidence/);
  assert.match(prompt,/Allowed edit paths: client\/Game\.client\.luau/);
  assert.doesNotMatch(prompt,/Allowed edit paths:.*company-asset-library\.json/);
});

test('Vibe libraries and development tools rematch updated APIs for existing save and combat source without changing rules or design',()=>{
  const cwd=tempRoot();
  const gameSource='function SaveGame(state) { return state; }\nfunction ApplyDamage(target, damage) { return target.hp - damage; }\n';
  write(path.join(cwd,'assets/vibe-save-kit.js'),'export function saveSnapshot(data) { return data; }\n');
  write(path.join(cwd,'tools/vibe-combat-quality.mjs'),'export function inspectCombatRules(source) { return source; }\n');
  write(path.join(cwd,'tools/vibe-unity-combat.mjs'),'export function inspectCombatRules(source) { return source; }\n');
  write(path.join(cwd,'tools/company-design-combat.mjs'),'export function inspectCombatRules(source) { return source; }\n');
  const input={files:[{path:'server/Game.server.luau',editable:true,content:gameSource}],bytes:Buffer.byteLength(gameSource)};
  const contract={target:'roblox',selectedSourcePaths:[],synchronization:{}};
  const args={cwd,contract,order:{target:'roblox',goal:'Preserve existing save and combat rules',gameId:'old-game'}};
  const first=attachSelectedInternalAssetApiContext(input,args);
  const initial=first.vibeDynamicToolMatch;
  assert.equal(initial.target,'roblox');
  assert.ok(initial.sourceSignals.includes('SAVE'));
  assert.ok(initial.sourceSignals.includes('COMBAT'));
  assert.ok(initial.matches.some(row=>row.path==='assets/vibe-save-kit.js'&&row.kind==='LIBRARY_REFERENCE_READ_ONLY'));
  assert.ok(initial.matches.some(row=>row.path==='tools/vibe-combat-quality.mjs'&&row.kind==='DEVELOPMENT_TOOL_READ_ONLY'));
  assert.ok(!initial.matches.some(row=>row.path==='tools/vibe-unity-combat.mjs'));
  assert.ok(!initial.matches.some(row=>row.path==='tools/company-design-combat.mjs'));
  assert.equal(input.files[0].content,gameSource);
  assert.equal(initial.runtimeVerified,false);
  assert.equal(initial.sourceMutationPerformed,false);
  assert.ok(initial.matches.every(row=>/^[a-f0-9]{64}$/.test(row.sha256)));
  write(path.join(cwd,'tools/vibe-combat-quality.mjs'),'export function inspectCombatRules(source) { return source; }\nexport function inspectAttackEvents(source) { return source; }\n');
  const second=attachSelectedInternalAssetApiContext(input,args);
  assert.notEqual(second.vibeDynamicToolMatch.fingerprint,initial.fingerprint);
  assert.ok(second.vibeDynamicToolMatch.matches.find(row=>row.path==='tools/vibe-combat-quality.mjs').exports.includes('inspectAttackEvents'));
  assert.equal(input.files[0].content,gameSource);
  const unrelated=attachSelectedInternalAssetApiContext(
    {files:[{path:'client/Game.client.luau',editable:true,content:'local tickCount = 1'}],bytes:20},
    {cwd,contract,order:{target:'roblox',goal:'Keep current timer'}}
  );
  assert.ok(!unrelated.vibeDynamicToolMatch||!unrelated.vibeDynamicToolMatch.matches.some(row=>row.path==='tools/vibe-combat-quality.mjs'));
});

// 내부 개발도구: 이름 목록과 실제 제작 구현 문맥을 구분한다.
// 메인 · F0 모든 게임의 기존 제작 도구를 설계·장르 제한 없이 현재 실제 소스에서 재탐색한다.
test('Vibe libraries and development tools rematch F0 existing customization housing action modules without generating new subsystem',()=>{
  const cwd=tempRoot();
  write(path.join(cwd,'assets/vibe-character-identity-director.js'),
    'export function createVibeCharacterCustomization(model) { return model; }\n');
  write(path.join(cwd,'assets/vibe-housing-library.js'),
    'export function inspectHousingPlacement(world) { return world; }\n');
  write(path.join(cwd,'tools/vibe-action-graph.mjs'),
    'export function inspectHarvestAction(owner) { return owner; }\n');
  const source=[
    'const avatar = customizeAppearance(player);',
    'const housing = placeStructure(buildMode);',
    'const action = gather(resource);'
  ].join('\n');
  const input={files:[{path:'client/Game.client.luau',editable:true,content:source}],bytes:Buffer.byteLength(source)};
  const args={cwd,contract:{target:'roblox',selectedSourcePaths:[]},
    order:{target:'roblox',gameId:'older-game',goal:'기존 게임 외형, 하우징, 채집 행동 연결'}};
  const result=attachSelectedInternalAssetApiContext(input,args);
  for(const signal of ['CUSTOMIZATION','HOUSING','ACTION'])
    assert.ok(result.vibeDynamicToolMatch.sourceSignals.includes(signal),signal);
  for(const path of [
    'assets/vibe-character-identity-director.js',
    'assets/vibe-housing-library.js',
    'tools/vibe-action-graph.mjs'
  ]){
    const found=result.vibeDynamicToolMatch.matches.find(row=>row.path===path);
    assert.ok(found,path);
    assert.equal(found.kind,path.startsWith('tools/')?'DEVELOPMENT_TOOL_READ_ONLY':'LIBRARY_REFERENCE_READ_ONLY');
  }
  assert.ok(result.files.filter(row=>row.developmentToolContext).every(row=>row.editable===false));
  assert.equal(result.vibeDynamicToolMatch.runtimeVerified,false);
  assert.equal(result.vibeDynamicToolMatch.sourceMutationPerformed,false);
  assert.equal(input.files[0].content,source);
});

// 메인 · 공통 게임 시스템 수 증가에 대응하여 실제 소스 근거에 맞는 API만 작업 문맥에 선정한다.
test('Vibe libraries and development tools rematch F0 NPC quest crafting economy weather physics progression APIs by source',()=>{
  const cwd=tempRoot();
  const modules={
    'assets/common-ai.js':'export class JaewoonCommonAI {}',
    'assets/quest-dialogue.js':'export class JaewoonQuestDialogue {}',
    'assets/crafting-recipes.js':'export class JaewoonCraftingRecipes {}',
    'assets/economy-loot-shop.js':'export class JaewoonEconomyLootShop {}',
    'assets/character-progression.js':'export class JaewoonCharacterProgression {}',
    'assets/vibe-studio-world.js':'export function makeFrameBudget() {}',
    'assets/vibe-environment-director.js':'export function createVibeProceduralWorldLayout() {}',
    'assets/vibe-game-input-physics.mjs':'export function createVibeWorldPhysics() {}'
  };
  for(const [file,source] of Object.entries(modules))
    write(path.join(cwd,file),source+'\n');
  const currentSource=[
    'const npc = decideCompanion(behaviorTree);',
    'const quest = dialogue(questLog);',
    'const item = crafting(recipeBook);',
    'const shop = economy(currency);',
    'const experience = progression(levelUp);',
    'const weatherState = weather(season);',
    'const worldRegion = world.currentRegion;',
    'const hit = physics(collisionShape);'
  ].join('\n');
  const input={files:[{path:'client/ExistingGame.js',editable:true,content:currentSource}],
    bytes:Buffer.byteLength(currentSource)};
  const result=attachSelectedInternalAssetApiContext(input,{
    cwd,contract:{target:'web',selectedSourcePaths:[]},
    order:{target:'web',gameId:'old-world',goal:'기존 게임의 NPC 퀘스트 제작 경제 물리 날씨 성장 확인'}
  });
  const matched=result.vibeDynamicToolMatch;
  for(const name of ['NPC_AI','QUEST_DIALOGUE','CRAFTING','ECONOMY','PROGRESSION','WEATHER','PHYSICS'])
    assert.ok(matched.sourceSignals.includes(name),name);
  for(const file of Object.keys(modules)){
    const row=matched.matches.find(x=>x.path===file);
    assert.ok(row,file);
    assert.match(row.sha256,/^[a-f0-9]{64}$/);
    assert.equal(row.kind,'LIBRARY_REFERENCE_READ_ONLY');
  }
  assert.equal(matched.newGameplaySystemsAuthorized,false);
  assert.equal(matched.runtimeVerified,false);
  assert.equal(input.files[0].content,currentSource);
});

// 메인 · 전체 게임 코드에서 찾은 깊은 위치 모듈을 워커의 짧은 파일 창에도 반영한다.
test('Vibe libraries and development tools rematch F0 game-source-backed modules without foreign or design-only hints',()=>{
  const cwd=tempRoot();
  write(path.join(cwd,'assets/crafting-recipes.js'),
    'export class JaewoonCraftingRecipes {}\n');
  write(path.join(cwd,'assets/vibe-housing-library.js'),
    'export function inspectHousingPlacement() {}\n');
  write(path.join(cwd,'assets/vibe-save-kit.js'),
    'export function inspectSaveSource() {}\n');
  write(path.join(cwd,'assets/combat-actions.js'),
    'export function inspectCombatTiming() {}\n');
  write(path.join(cwd,'assets/economy-loot-shop.js'),
    'export function inspectShopOwnership() {}\n');
  const source='const tickCount = 1;';
  const input={files:[{path:'web-games/a/current.js',editable:true,content:source}],bytes:source.length};
  const composition={
    sourceOnlyEvidence:true,gameId:'a',platform:'WEB',
    sourceTreeFingerprint:'sha256-grounded-game-source',
    components:[
      {id:'CRAFTING',state:'EXISTING_SOURCE_CONNECTION_CANDIDATE',
        responsibleFiles:['web-games/a/deep/crafting.js']},
      {id:'HOUSING',state:'EXISTING_SOURCE_CONNECTION_CANDIDATE',
        responsibleFiles:['web-games/a/deep/housing.js']},
      {id:'SAVE',state:'EXISTING_SOURCE_CONNECTION_CANDIDATE',
        responsibleFiles:['web-games/a/deep/save.js']},
      {id:'COMBAT',state:'EXISTING_SOURCE_CONNECTION_CANDIDATE',
        responsibleFiles:['web-games/a/deep/combat.js']},
      {id:'SHOP',state:'EXISTING_SOURCE_CONNECTION_CANDIDATE',
        responsibleFiles:['web-games/a/deep/shop.js']},
      {id:'QUEST_DIALOGUE',state:'REVIEW_REQUIRED_NO_SOURCE',responsibleFiles:[]}
    ]
  };
  const run=(gameId,plan)=>attachSelectedInternalAssetApiContext(input,{
    cwd,contract:{target:'web',selectedSourcePaths:[]},order:{
      target:'web',gameId,goal:'keep existing tick',buildUpDirective:{gameInternalAutoComposition:plan}
    }
  });
  const matching=run('a',composition).vibeDynamicToolMatch;
  assert.ok(matching.sourceSignals.includes('CRAFTING'));
  assert.ok(matching.sourceSignals.includes('HOUSING'));
  assert.ok(matching.sourceSignals.includes('SAVE'));
  assert.ok(matching.sourceSignals.includes('COMBAT'));
  assert.ok(matching.sourceSignals.includes('ECONOMY'));
  assert.ok(!matching.sourceSignals.includes('QUEST_DIALOGUE'));
  assert.ok(matching.matches.some(row=>row.path==='assets/crafting-recipes.js'));
  assert.ok(matching.matches.some(row=>row.path==='assets/vibe-housing-library.js'));
  assert.ok(matching.matches.some(row=>row.path==='assets/vibe-save-kit.js'));
  assert.ok(matching.matches.some(row=>row.path==='assets/combat-actions.js'));
  assert.ok(matching.matches.some(row=>row.path==='assets/economy-loot-shop.js'));
  assert.equal(matching.sourceMutationPerformed,false);
  assert.equal(matching.runtimeVerified,false);
  const foreign=run('b',composition);
  assert.ok(!foreign.vibeDynamicToolMatch||
    !foreign.vibeDynamicToolMatch.matches.some(row=>row.path==='assets/crafting-recipes.js'));
  const wrongPlatform=run('a',{...composition,platform:'UNITY'});
  assert.ok(!wrongPlatform.vibeDynamicToolMatch||
    !wrongPlatform.vibeDynamicToolMatch.matches.some(row=>row.path==='assets/vibe-housing-library.js'));
});

test('native game BUILD_UP receives bounded current Vibe tool implementations as read-only source',()=>{
  const cwd=tempRoot();
  const paths=['assets/vibe-art-pipeline.js','assets/vibe-environment-director.js',
    'tools/vibe2-asset-production-plan.mjs','tools/vibe2-auto-planner.mjs','tools/vibe2-incremental-qa.mjs'];
  for(const [i,file] of paths.entries())write(path.join(cwd,file),
    `export function inspectMesh${i}(source) { return source.normals.length > ${i}; }\n`);
  write(path.join(cwd,'assets/native-authoring/build-game-visual.py'),
    '# internal author\ndef material(name):\n    return name\n# Export only authored asset objects.\nexport_materials = "EXPORT"\n');
  const input={files:[{path:'Assets/Scripts/Game.cs',editable:true,content:'public void Attack() {}'}],bytes:23};
  const args={cwd,contract:{target:'unity',selectedSourcePaths:[]},order:{target:'unity',goal:'Preserve combat'}};
  const first=attachSelectedInternalAssetApiContext(input,args);
  assert.equal(first.vibeDynamicToolMatch.coreDevelopmentToolMatchedCount,5);
  assert.ok(first.vibeDevelopmentToolContextBytes>0&&first.vibeDevelopmentToolContextBytes<=12000);
  assert.ok(first.files.filter(row=>row.developmentToolContext).every(row=>row.editable===false));
  assert.ok(first.vibeDevelopmentToolContextFiles.includes('assets/native-authoring/build-game-visual.py'));
  const prompt=buildPrompt(args.order,first,['Assets/Scripts/Game.cs'],{verifiedExternalLearningContract:{block:''}});
  assert.match(prompt,/return source.normals.length/);
  assert.match(prompt,/Allowed edit paths: Assets\/Scripts\/Game.cs/);
  assert.doesNotMatch(prompt,/Allowed edit paths:.*build-game-visual/);
  const second=attachSelectedInternalAssetApiContext(input,{...args,order:{...args.order,buildUpGeneration:2}});
  assert.notDeepEqual(first.vibeDevelopmentToolContextFiles,second.vibeDevelopmentToolContextFiles);
  assert.equal(second.vibeDynamicToolMatch.coreDevelopmentToolMatchedCount,5);
  assert.equal(first.vibeDynamicToolMatch.runtimeVerified,false);
  assert.equal(input.files.length,1);
  write(path.join(cwd,paths[0]),'export function inspectMesh0(source) { return source.verifiedMaterial; }\n');
  const updated=attachSelectedInternalAssetApiContext(input,args);
  assert.notEqual(first.vibeDynamicToolMatch.fingerprint,updated.vibeDynamicToolMatch.fingerprint);
  assert.ok(updated.files.some(row=>row.developmentToolContext&&row.content.includes('source.verifiedMaterial')));
});

test('internal asset detail rotation stays enabled while every selected API remains indexed in the same BUILD_UP',()=>{
  const cwd=tempRoot();
  const sourcePaths=[];
  for(let i=0;i<6;i++){
    const relative=`assets/internal-api-${i}/Common${i}.luau`;
    sourcePaths.push(relative);
    write(path.join(cwd,relative),[
      `local Common${i} = {}`,
      `function Common${i}.Create${i}(options)`,
      '  return options',
      'end',
      `return Common${i}`
    ].join('\n')+'\n');
  }
  const contract={
    target:'roblox',
    exactFamilies:{},
    flowSelections:[],
    sourceCandidates:sourcePaths.map((relative,index)=>({
      assetId:`asset-${index}`,
      family:'CUSTOM',
      sourceFiles:[relative],
      path:null
    })),
    synchronization:{
      apiContextBatchSize:4,
      apiContextMaxBytes:18000,
      apiContextPerFileMaxBytes:4500,
      apiContextRotationByBuildUpGeneration:true
    }
  };
  const first=attachSelectedInternalAssetApiContext(
    {files:[],bytes:0},
    {cwd,contract,order:{selectedTask:{buildUpGeneration:1}}}
  );
  const second=attachSelectedInternalAssetApiContext(
    {files:[],bytes:0},
    {cwd,contract,order:{selectedTask:{buildUpGeneration:2}}}
  );
  assert.equal(first.internalAssetApiContextFiles.length,4);
  assert.equal(second.internalAssetApiContextFiles.length,4);
  assert.equal(first.internalAssetApiContextRotationStart,0);
  assert.equal(second.internalAssetApiContextRotationStart,4);
  assert.notDeepEqual(first.internalAssetApiContextFiles,second.internalAssetApiContextFiles);
  assert.equal(first.internalAssetApiContextEligibleSourceCount,6);
  assert.equal(first.internalAssetApiIndexRepresentedSourceCount,6);
  assert.equal(first.internalAssetApiIndexAvailableSourceCount,6);
  assert.equal(first.internalAssetApiIndexUnavailableSourceCount,0);
  assert.equal(first.internalAssetApiIndexSignatureCount,6);
  assert.equal(first.internalAssetApiIndexAllSelectedSourcesEveryBuildUp,true);
  assert.equal(second.internalAssetApiIndex,first.internalAssetApiIndex);
  for(let i=0;i<6;i++)assert.match(first.internalAssetApiIndex,new RegExp(`Common${i}\\.Create${i}\\(options\\)`));
});

test('native asset authoring evidence requires real engine-native source delta and never claims runtime promotion',()=>{
  const workOrder=order({target:'roblox'});
  workOrder.assetProduction={nativeAuthoringExecution:{
    enabled:true,
    dcc:{requiredTypes:['character']},
    nativeText:{requiredTypes:['character']}
  }};
  const weak=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:'-- authoring planned'}]}});
  assert.equal(weak.runtimeVerified,false);
  assert.equal(weak.companyPromotionEligible,false);
  assert.notEqual(weak.status,'NATIVE_SOURCE_AUTHORED_RUNTIME_REQUIRED');
  const strong=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:[
    'local model = Instance.new("Model")',
    'local body = Instance.new("MeshPart")',
    'body.Parent = model',
    'model:PivotTo(CFrame.new(0,4,0))'
  ].join('\n')}]}});
  assert.equal(strong.nativeTextAuthored,true);
  assert.equal(strong.dccRequired,true);
  assert.equal(strong.dccAuthored,false);
  assert.equal(strong.dccStatus,'DCC_AUTHORING_EXECUTOR_REQUIRED');
  assert.equal(strong.status,'NATIVE_SOURCE_AUTHORED_DCC_EXECUTOR_REQUIRED');
  assert.equal(strong.runtimeVerified,false);
});

test('native DCC authoring stays incomplete until every required DCC type has execution evidence',()=>{
  const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/client/Game.client.luau'],taskId:'dcc-type-coverage'});
  workOrder.assetProduction={nativeAuthoringExecution:{
    enabled:true,target:'roblox',
    dcc:{
      requiredTypes:['background','prop'],
      executionEvidence:{
        executed:true,allRecipesPassed:true,candidateUsable:true,persistedForCandidate:true,
        editableSource:'assets/native-authoring/build-game-visual.py',
        nativeArtifact:'assets/generated/roblox/demo/background/asset.glb',
        artifactHash:'bg123',preview:'assets/generated/roblox/demo/background/preview.png',
        recipes:[{id:'background',types:['background'],nativeArtifact:'assets/generated/roblox/demo/background/asset.glb',artifactHash:'bg123',sourceHash:'src123',persistedForCandidate:true}]
      }
    },
    nativeText:{requiredTypes:['background','prop']}
  }};
  const source=[
    'local model = Instance.new("Model")',
    'local part = Instance.new("Part")',
    'part.Parent = model',
    'local background = "assets/generated/roblox/demo/background/asset.glb"',
    'local backgroundSha = "bg123"'
  ].join('\n');
  const partial=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:source}]}});
  assert.equal(partial.dccTypeCoveragePass,false);
  assert.deepEqual([...partial.dccCoveredTypes],['background']);
  assert.equal(partial.dccAuthored,false);
  assert.equal(partial.status,'NATIVE_SOURCE_AUTHORED_DCC_EXECUTOR_REQUIRED');

  workOrder.assetProduction.nativeAuthoringExecution.dcc.executionEvidence={
    ...workOrder.assetProduction.nativeAuthoringExecution.dcc.executionEvidence,
    recipes:[
      ...workOrder.assetProduction.nativeAuthoringExecution.dcc.executionEvidence.recipes,
      {id:'prop',types:['prop'],nativeArtifact:'assets/generated/roblox/demo/prop/asset.glb',artifactHash:'prop456',sourceHash:'src456',persistedForCandidate:true}
    ]
  };
  const completeSource=source+'\nlocal prop = "assets/generated/roblox/demo/prop/asset.glb"\nlocal propSha = "prop456"';
  const complete=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:completeSource}]}});
  assert.equal(complete.dccTypeCoveragePass,true);
  assert.deepEqual([...complete.dccCoveredTypes].sort(),['background','prop']);
  assert.equal(complete.dccAuthored,true);
  assert.equal(complete.generatedAssetBindingApplied,false);
  assert.equal(complete.status,'GENERATED_ASSET_BINDING_REQUIRED');
});

test('generated native asset binding requires exact artifact path hash and engine-native source',()=>{
  const workOrder=order({target:'unity',root:'unity-games/demo',responsibleFiles:['unity-games/demo/Assets/Scripts/GameCore.cs'],taskId:'generated-binding'});
  workOrder.assetProduction={nativeAuthoringExecution:{
    enabled:true,target:'unity',platformReauthoringRequired:true,webAssetDirectReuseIntoRobloxOrUnityForbidden:true,
    dcc:{
      requiredTypes:['boss'],
      executionEvidence:{
        executed:true,allRecipesPassed:true,candidateUsable:true,persistedForCandidate:true,
        editableSource:'assets/unity/demo/build-boss.py',
        nativeArtifact:'assets/unity/demo/native/boss/boss.glb',
        artifactHash:'abc123',
        preview:'assets/unity/demo/native/boss/preview.png',
        recipes:[{
          id:'boss-v1',nativeArtifact:'assets/unity/demo/native/boss/boss.glb',artifactHash:'abc123',
          sourceHash:'source123',persistedForCandidate:true
        }]
      }
    },
    nativeText:{requiredTypes:['boss']}
  }};
  const missingHash=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:[
    'var boss = new GameObject("Boss");',
    'boss.AddComponent<MeshRenderer>();',
    'boss.transform.position = Vector3.zero;',
    'const string source = "assets/unity/demo/native/boss/boss.glb";'
  ].join('\n')}]}});  
  assert.equal(missingHash.dccAuthored,true);
  assert.equal(missingHash.generatedAssetBindingRequired,true);
  assert.equal(missingHash.generatedAssetBindingApplied,false);
  assert.equal(missingHash.status,'GENERATED_ASSET_BINDING_REQUIRED');

  const exact=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:[
    'var boss = new GameObject("Boss");',
    'boss.AddComponent<MeshRenderer>();',
    'boss.transform.position = Vector3.zero;',
    'const string source = "assets/unity/demo/native/boss/boss.glb";',
    'const string sourceSha256 = "abc123";'
  ].join('\n')}]}});  
  assert.equal(exact.generatedAssetBindingApplied,false);
  assert.deepEqual([...exact.boundGeneratedArtifacts],[]);
  assert.equal(exact.status,'GENERATED_ASSET_BINDING_REQUIRED');
  assert.equal(exact.runtimeVerified,false);
});


test('persisted Roblox DCC assets cannot bypass native conversion with HUD metadata',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'roblox-games/demo');
  const relative='client/Game.client.luau';
  const source=[
    'local gui = Instance.new("ScreenGui")',
    'local root = Instance.new("Frame")',
    'root.Name = "Root"',
    'root.AnchorPoint = Vector2.new(0.5, 1)',
    'root.Position = UDim2.fromScale(0.5, 0.98)',
    'root.Size = UDim2.new(1, -24, 0, 360)',
    'root.BackgroundTransparency = 0.15',
    'root.BackgroundColor3 = Color3.fromRGB(18, 28, 48)',
    'root.Parent = gui',
    'local title = Instance.new("TextLabel")',
    'title.BackgroundTransparency = 1',
    'title.TextColor3 = Color3.fromRGB(245, 248, 255)',
    'title.TextScaled = true',
    'title.Text = string.format("%s · %s · %s", Config.GameName, Config.Genre, Config.PlayMode)',
    'title.Parent = root',
    'local status = Instance.new("TextLabel")',
    'status.BackgroundColor3 = Color3.fromRGB(10, 17, 30)',
    'status.TextColor3 = Color3.fromRGB(220, 232, 250)',
    'status.TextScaled = true',
    'status.Parent = root',
    ''
  ].join('\n');
  write(path.join(sourceRoot,relative),source);
  const workOrder=order({
    target:'roblox',
    root:'roblox-games/demo',
    responsibleFiles:['roblox-games/demo/'+relative],
    taskId:'persisted-dcc-binding'
  });
  workOrder.selectedTask={
    id:workOrder.taskId,gameId:'demo',target:'roblox',
    assetProductionLane:true,evidence:['asset-production-parallel:v1']
  };
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  const recipes=[
    {
      id:'demo-background',assetId:'demo-background',family:'BACKGROUND',types:['background'],license:'project-original',
      nativeArtifact:'assets/generated/roblox/demo/background/asset.glb',artifactHash:'bg123',
      sourceHash:'bg-source',preview:'assets/generated/roblox/demo/background/preview.png',persistedForCandidate:true
    },
    {
      id:'demo-item',assetId:'demo-item',family:'ITEM',types:['item'],license:'project-original',
      nativeArtifact:'assets/generated/roblox/demo/item/asset.glb',artifactHash:'item456',
      sourceHash:'item-source',preview:'assets/generated/roblox/demo/item/preview.png',persistedForCandidate:true
    },
    {
      id:'demo-prop',assetId:'demo-prop',family:'PROP',types:['prop'],license:'project-original',
      nativeArtifact:'assets/generated/roblox/demo/prop/asset.glb',artifactHash:'prop789',
      sourceHash:'prop-source',preview:'assets/generated/roblox/demo/prop/preview.png',persistedForCandidate:true
    }
  ];
  workOrder.assetProduction={nativeAuthoringExecution:{
    enabled:true,target:'roblox',
    dcc:{
      requiredTypes:['background','item','prop'],
      executionEvidence:{
        executed:true,allRecipesPassed:true,candidateUsable:true,persistedForCandidate:true,
        editableSource:'assets/native-authoring/build-game-visual.py',
        nativeArtifact:recipes[0].nativeArtifact,
        artifactHash:recipes[0].artifactHash,
        preview:recipes[0].preview,
        recipes
      }
    },
    nativeText:{requiredTypes:['background','item','prop']}
  }};

  assert.equal(robloxDeterministicPresentationEligible(workOrder),false);
  const bindings=persistedGeneratedAssetBindings(workOrder);
  assert.equal(bindings.length,3);
  const generated=deterministicRobloxBuildUpCandidate({
    order:workOrder,
    sourceRoot,
    sourceRootRelative:'roblox-games/demo',
    responsibleFiles:[relative],
    generatedAssetBindings:bindings,
    allowAssetDevelopment:true
  });
  assert.equal(generated,null,'asset source generation must use the existing model recovery path');
  const fake={edits:[{replace:[
    'local part = Instance.new("Part")', 'part.Parent = workspace',
    ...bindings.flatMap(row=>[`part:SetAttribute("Path", "${row.path}")`,`part:SetAttribute("Hash", "${row.artifactHash}")`])
  ].join('\n')}]};
  const authored=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:fake});
  assert.equal(authored.dccAuthored,true);
  assert.equal(authored.generatedAssetBindingApplied,false);
  assert.deepEqual([...authored.boundGeneratedArtifacts],[]);
  assert.equal(collectNativeAssetRuntimePromotionCandidates({order:workOrder,candidate:fake}).length,0);

});

function dccFixtureGlb({grounded=false}={}){
  const bin=Buffer.alloc(104);
  [0,0,0,2,0,0,0,1,0].forEach((v,i)=>bin.writeFloatLE(v,i*4));
  [0,0,1,0,0,1,0,0,1].forEach((v,i)=>bin.writeFloatLE(v,36+i*4));
  [0,0,1,0,0,1].forEach((v,i)=>bin.writeFloatLE(v,72+i*4));
  [0,1,2].forEach((v,i)=>bin.writeUInt16LE(v,96+i*2));
  const doc={asset:{version:'2.0'},buffers:[{byteLength:104}],bufferViews:[{buffer:0,byteOffset:0,byteLength:36},{buffer:0,byteOffset:36,byteLength:36},{buffer:0,byteOffset:72,byteLength:24},{buffer:0,byteOffset:96,byteLength:6}],accessors:[{bufferView:0,componentType:5126,type:'VEC3',count:3,min:[0,0,0],max:[2,1,0]},{bufferView:1,componentType:5126,type:'VEC3',count:3},{bufferView:2,componentType:5126,type:'VEC2',count:3},{bufferView:3,componentType:5123,type:'SCALAR',count:3}],materials:[{pbrMetallicRoughness:{metallicFactor:0,roughnessFactor:.8}}],meshes:[{primitives:[{attributes:{POSITION:0,NORMAL:1,TEXCOORD_0:2},indices:3,material:0}]}],nodes:[{translation:[10,3,-2],children:[1]},{mesh:0,scale:[2,2,2]}],scenes:[{nodes:[0]}],scene:0};
  if(grounded)doc.nodes[0].translation=[-2,0,0];
  const text=JSON.stringify(doc),json=Buffer.from(text+' '.repeat((4-Buffer.byteLength(text)%4)%4));
  const header=Buffer.alloc(20);header.writeUInt32LE(0x46546c67);header.writeUInt32LE(2,4);header.writeUInt32LE(28+json.length+bin.length,8);header.writeUInt32LE(json.length,12);header.writeUInt32LE(0x4e4f534a,16);
  const binaryHeader=Buffer.alloc(8);binaryHeader.writeUInt32LE(bin.length);binaryHeader.writeUInt32LE(0x004e4942,4);
  return Buffer.concat([header,json,binaryHeader,bin]);
}

test('declared Blender verification executes only declared recipe and restores the repository',()=>{
  // [DCC 회귀] 공식 Blender 실행 검증과 실제 EEVEE 미리보기 렌더 준비를 동시에 요구한다.
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const preparation=workflow.split('      - name: Prepare declared native DCC authoring runtime\n')[1]?.split('      - name: Save pinned Blender cache for native DCC authoring\n')[0]||'';
  assert.match(preparation,/sudo apt-get install -y --no-install-recommends libegl1 libgl1-mesa-dri/);
  assert.match(preparation,/VIBE2_NATIVE_DCC_EGL_LIBRARY_MISSING/);
  assert.match(preparation,/bpy\.ops\.render\.render\(write_still=False\)/);
  assert.match(preparation,/VIBE2_NATIVE_DCC_EGL_PREVIEW=PASS/);
  const root=tempRoot();
  try{
    fs.mkdirSync(path.join(root,'assets/test/native/model'),{recursive:true});
    fs.writeFileSync(path.join(root,'assets/test/build.py'),'# fixture recipe\n');
    fs.writeFileSync(path.join(root,'assets/test/native/model/model.glb'),dccFixtureGlb());
    fs.writeFileSync(path.join(root,'assets/test/native/model/preview.png'),'fixture-preview');
    fs.writeFileSync(path.join(root,'assets/test/native/model/evidence.json'),JSON.stringify({runtimeVerificationState:'STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING',productionVerified:false}));
    const blender=path.join(root,'fake-blender');
    fs.writeFileSync(blender,[
      '#!/usr/bin/env node',
      'const fs=require("fs"),path=require("path");',
      'if(process.argv.includes("--version")){console.log("Blender 4.0 fixture");process.exit(0)}',
      'const at=process.argv.indexOf("--");const args=at>=0?process.argv.slice(at+1):[];',
      'const oi=args.indexOf("--output");const out=oi>=0?args[oi+1]:"assets/test/native/model";',
      'fs.mkdirSync(out,{recursive:true});',
      'fs.writeFileSync(path.join(out,"model.glb"),Buffer.from('+JSON.stringify(dccFixtureGlb().toString('base64'))+',"base64"));',
      'fs.writeFileSync(path.join(out,"preview.png"),"fixture-preview");',
      'fs.writeFileSync(path.join(out,"evidence.json"),JSON.stringify({runtimeVerificationState:"STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING",productionVerified:false}));'
    ].join('\n')+'\n');
    fs.chmodSync(blender,0o755);
    execFileSync('git',['init'],{cwd:root});
    execFileSync('git',['config','user.email','test@example.invalid'],{cwd:root});
    execFileSync('git',['config','user.name','test'],{cwd:root});
    execFileSync('git',['add','.'],{cwd:root});
    execFileSync('git',['commit','-m','fixture'],{cwd:root});
    const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/client/Game.client.luau'],taskId:'dcc-verify'});
    workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
    workOrder.assetProduction={nativeAuthoringExecution:{dcc:{executionRecipes:[{
      id:'fixture-blender',executor:'BLENDER_PYTHON',script:'assets/test/build.py',runMode:'VERIFY_ONLY',
      args:['--output','assets/test/native/model'],outputs:['assets/test/native/model/model.glb','assets/test/native/model/preview.png','assets/test/native/model/evidence.json'],
      evidenceJson:'assets/test/native/model/evidence.json',preview:'assets/test/native/model/preview.png',editableSource:'assets/test/build.py'
    }]}}};
    const result=executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender});
    assert.equal(result.executed,true);
    assert.equal(result.candidateUsable,true);
    assert.equal(result.status,'DCC_RECIPE_REPRODUCED_EXISTING_ARTIFACT');
    assert.equal(result.recipes[0].runtimeVerified,false);
    assert.equal(result.recipes[0].glbDataQaPass,true);
    assert.equal(execFileSync('git',['status','--porcelain'],{cwd:root,encoding:'utf8'}),'');
    // [DCC 오류 근거] 사전 변경된 회사 자산 원장은 신규 출력 누락의 원인으로 표시하지 않는다.
    fs.writeFileSync(path.join(root,'company-asset-library.json'),'{"version":1}\n');
    fs.appendFileSync(blender,'fs.writeFileSync("assets/test/undeclared.png","unexpected-output");\n');
    assert.throws(
      ()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender}),
      error=>{
        assert.match(error.message,/NATIVE_DCC_VERIFY_MUTATED_REPOSITORY:added=assets\/test\/undeclared\.png;removed=/);
        assert.doesNotMatch(error.message,/company-asset-library\.json/);
        return true;
      }
    );
    assert.ok(fs.existsSync(path.join(root,'assets/test/undeclared.png')),'unowned file must remain untouched');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});
test('declared Blender authoring persists exact generated outputs only inside the candidate Work Lock',()=>{
  const root=tempRoot();
  try{
    fs.mkdirSync(path.join(root,'assets/test'),{recursive:true});
    fs.writeFileSync(path.join(root,'assets/test/build.py'),'# fixture recipe\n');
    const blender=path.join(root,'fake-blender');
    fs.writeFileSync(blender,[
      '#!/usr/bin/env node',
      'const fs=require("fs"),path=require("path");',
      'if(process.argv.includes("--version")){console.log("Blender 4.0 fixture");process.exit(0)}',
      'const at=process.argv.indexOf("--");const args=at>=0?process.argv.slice(at+1):[];',
      'const oi=args.indexOf("--output");const out=oi>=0?args[oi+1]:"assets/test/native/model";',
      'fs.mkdirSync(out,{recursive:true});',
      'fs.writeFileSync(path.join(out,"model.glb"),Buffer.from('+JSON.stringify(dccFixtureGlb().toString('base64'))+',"base64"));',
      'fs.writeFileSync(path.join(out,"preview.png"),"candidate-preview");',
      'fs.writeFileSync(path.join(out,"evidence.json"),JSON.stringify({runtimeVerificationState:"STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING",productionVerified:false}));'
    ].join('\n')+'\n');
    fs.chmodSync(blender,0o755);
    execFileSync('git',['init'],{cwd:root});
    execFileSync('git',['config','user.email','test@example.invalid'],{cwd:root});
    execFileSync('git',['config','user.name','test'],{cwd:root});
    execFileSync('git',['add','.'],{cwd:root});
    execFileSync('git',['commit','-m','fixture'],{cwd:root});
    execFileSync('git',['checkout','-b','vibe2/candidate/dcc-persist'],{cwd:root});
    const outputs=['assets/test/native/model/model.glb','assets/test/native/model/preview.png','assets/test/native/model/evidence.json'];
    const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/client/Game.client.luau'],taskId:'dcc-persist'});
    workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
    workOrder.compiledWorkContract={workLock:{files:['roblox-games/demo/client/Game.client.luau',...outputs]}};
    workOrder.assetProduction={nativeAuthoringExecution:{dcc:{executionRecipes:[{
      id:'fixture-blender',executor:'BLENDER_PYTHON',script:'assets/test/build.py',runMode:'VERIFY_ONLY',
      args:['--output','assets/test/native/model'],outputs,
      evidenceJson:'assets/test/native/model/evidence.json',preview:'assets/test/native/model/preview.png',editableSource:'assets/test/build.py'
    }]}}};
    const result=executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true});
    assert.equal(result.executed,true);
    assert.equal(result.persistedForCandidate,true);
    assert.equal(result.candidateUsable,true);
    assert.equal(result.status,'DCC_RECIPE_EXECUTED_CANDIDATE_PERSISTED');
    assert.deepEqual([...result.generatedFiles],outputs);
    for(const relative of outputs)assert.ok(fs.existsSync(path.join(root,relative)),relative);
    // 두 번째 제작 실패는 먼저 성공한 제작까지 같은 묶음으로 되돌린다.
    fs.writeFileSync(path.join(root,outputs[1]),'preserved-before-batch');
    const beforeBatch=outputs.map(relative=>fs.readFileSync(path.join(root,relative)));
    const firstRecipe=workOrder.assetProduction.nativeAuthoringExecution.dcc.executionRecipes[0];
    workOrder.assetProduction.nativeAuthoringExecution.dcc.executionRecipes=[firstRecipe,{...firstRecipe,id:'invalid-second',executor:'INVALID'}];
    assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),/NATIVE_DCC_EXECUTOR_FORBIDDEN/);
    for(const [index,relative] of outputs.entries())assert.deepEqual(fs.readFileSync(path.join(root,relative)),beforeBatch[index]);
    workOrder.assetProduction.nativeAuthoringExecution.dcc.executionRecipes=[firstRecipe];
    const status=execFileSync('git',['status','--porcelain','--untracked-files=all'],{cwd:root,encoding:'utf8'});
    assert.match(status,/assets\/test\/native\/model\/model\.glb/);
    workOrder.compiledWorkContract.workLock.files=['roblox-games/demo/client/Game.client.luau'];
    assert.throws(
      ()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),
      /NATIVE_DCC_WORK_LOCK_SCOPE_MISSING/
    );
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('declared Blender application rejects desynchronized size axes and pivot and restores outputs',()=>{
  const root=tempRoot();
  try{
    const directory='assets/test/native/model',outputs=[directory+'/model.glb',directory+'/application.json'];
    const glb=dccFixtureGlb({grounded:true});
    const material={sourceMaterialIndex:0,name:'material-0',baseColorFactor:[1,1,1,1],metallicFactor:0,roughnessFactor:.8,web:{metalness:0,roughness:.8},roblox:{metalness:0,roughness:.8},unity:{metallic:0,smoothness:.2}};
    const geometrySurface={areaSquareMeters:4,centroidMeters:[-2+4/3,2/3,0],nonAuthoritative:true};
    const application={version:1,masterSha256:crypto.createHash('sha256').update(glb).digest('hex'),sourceUnits:'METERS',sourceUp:'Y',pivot:'GROUND_CENTER',boundsSizeMeters:[4,2,0],materials:[material],geometrySurface,nativeRuntimeVerified:false,automaticPromotionAllowed:false};
    write(path.join(root,'assets/test/build.py'),'# fixture only\n');
    write(path.join(root,outputs[0]),'original-model');
    write(path.join(root,outputs[1]),'original-application');
    const blender=path.join(root,'fake-blender');
    const setApplication=(value,binary=glb)=>{
      fs.writeFileSync(blender,'#!/usr/bin/env node\n'+[
        'const fs=require("fs");',
        'if(process.argv.includes("--version")){console.log("Blender fixture");process.exit(0)}',
        'fs.writeFileSync('+JSON.stringify(outputs[0])+',Buffer.from('+JSON.stringify(binary.toString('base64'))+',"base64"));',
        'fs.writeFileSync('+JSON.stringify(outputs[1])+','+JSON.stringify(JSON.stringify(value))+');'
      ].join('\n'));
      fs.chmodSync(blender,0o755);
    };
    setApplication(application);
    write(path.join(root,'measure.glb'),glb);
    const distribution=inspectVibeSourceGlb({repoRoot:root,source:{path:'measure.glb'}}).inventory.surfaceDistribution;
    fs.rmSync(path.join(root,'measure.glb'));
    execFileSync('git',['init'],{cwd:root});
    execFileSync('git',['config','user.email','test@example.invalid'],{cwd:root});
    execFileSync('git',['config','user.name','test'],{cwd:root});
    execFileSync('git',['add','.'],{cwd:root});
    execFileSync('git',['commit','-m','fixture'],{cwd:root});
    execFileSync('git',['checkout','-b','vibe2/candidate/application'],{cwd:root});
    const workOrder=order({target:'roblox',taskId:'dcc-application'});
    workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
    workOrder.compiledWorkContract={workLock:{files:outputs}};
    workOrder.assetProduction={nativeAuthoringExecution:{dcc:{executionRecipes:[{id:'application',executor:'BLENDER_PYTHON',script:'assets/test/build.py',runMode:'VERIFY_ONLY',outputs}]}}};
    for(const patch of [{boundsSizeMeters:[4,20,0]},{boundsSizeMeters:[4,2]},{boundsSizeMeters:['4',2,0]},{sourceUp:'Z'},{sourceUnits:'CENTIMETERS'},{pivot:'CENTER'}]){
      setApplication({...application,...patch});
      assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),/NATIVE_GLB_APPLICATION_SPATIAL_MISMATCH/);
      assert.equal(fs.readFileSync(path.join(root,outputs[0]),'utf8'),'original-model');
      assert.equal(fs.readFileSync(path.join(root,outputs[1]),'utf8'),'original-application');
    }
    for(const materials of [null,[],[material,material],[{...material,sourceMaterialIndex:1}],[{...material,name:'wrong'}],[{...material,baseColorFactor:[.4,.4,.4,1]}],[{...material,roughnessFactor:'0.8'}],[{...material,metallicFactor:1}],[{...material,unity:{metallic:0,smoothness:.8}}],[{...material,roblox:{metalness:0,roughness:.2}}]]){
      setApplication({...application,materials});
      assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),/NATIVE_GLB_APPLICATION_MATERIAL_MISMATCH/);
      assert.equal(fs.readFileSync(path.join(root,outputs[0]),'utf8'),'original-model');
      assert.equal(fs.readFileSync(path.join(root,outputs[1]),'utf8'),'original-application');
    }
    for(const invalidSurface of [
      {...geometrySurface,areaSquareMeters:5},
      {...geometrySurface,centroidMeters:[0,0,0]},
      {...geometrySurface,nonAuthoritative:false},
      {...geometrySurface,areaSquareMeters:Infinity}
    ]){
      setApplication({...application,geometrySurface:invalidSurface});
      assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),/NATIVE_GLB_APPLICATION_SURFACE_MISMATCH/);
      assert.equal(fs.readFileSync(path.join(root,outputs[0]),'utf8'),'original-model');
      assert.equal(fs.readFileSync(path.join(root,outputs[1]),'utf8'),'original-application');
    }
    const floating=dccFixtureGlb();
    for(const change of [{surfaceAreaM2:999},{centroidMeters:[999,0,0]},{physicalDensityKgM3:1000},{dynamicStabilityVerified:true}]){
      setApplication({...application,surfaceDistribution:{...distribution,...change}});
      assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),/NATIVE_GLB_SURFACE_DISTRIBUTION_MISMATCH/);
      assert.equal(fs.readFileSync(path.join(root,outputs[0]),'utf8'),'original-model');
    }
    setApplication({...application,masterSha256:crypto.createHash('sha256').update(floating).digest('hex')},floating);
    assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),/NATIVE_GLB_APPLICATION_SPATIAL_MISMATCH/);
    setApplication(application);
    const result=executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true});
    assert.equal(result.candidateUsable,true);
    assert.equal(result.recipes[0].runtimeVerified,false);
    assert.deepEqual(result.recipes[0].platformApplication.boundsSizeMeters,[4,2,0]);
    assert.equal(result.recipes[0].glbSpatial.geometrySurface.areaSquareMeters,4);
    assert.equal(result.recipes[0].glbSpatial.geometrySurface.collisionAuthority,false);
    // 기존 sidecar 형식은 새 선택 필드가 없어도 계속 유효하다.
    setApplication({...application,geometrySurface:undefined});
    const legacy=executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true});
    assert.equal(legacy.candidateUsable,true);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('Web asset authoring recognizes native SVG Canvas CSS JS and WebAudio source without DCC reuse',()=>{
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'web-native-authoring'});
  workOrder.assetProduction={nativeAuthoringExecution:{
    enabled:true,target:'web',platformReauthoringRequired:true,webAssetDirectReuseIntoRobloxOrUnityForbidden:true,
    dcc:{requiredTypes:[]},
    nativeText:{requiredTypes:['ui','effect'],authoringMode:'SVG_CSS_CANVAS_JS_WEBAUDIO_NATIVE'}
  }};
  const result=evaluateNativeAssetAuthoringCandidate({order:workOrder,candidate:{edits:[{replace:[
    '<svg viewBox="0 0 32 32"><path d="M0 0L32 32"/></svg>',
    'const ctx = canvas.getContext("2d"); ctx.fillRect(0,0,10,10);',
    'requestAnimationFrame(render);',
    'const audio = new AudioContext(); const osc = audio.createOscillator();',
    '<style>@keyframes pulse{to{transform:scale(1.05)}} .fx{animation:pulse .2s}</style>'
  ].join('\n')}]}});  
  assert.equal(result.required,true);
  assert.equal(result.target,'web');
  assert.equal(result.dccRequired,false);
  assert.equal(result.nativeTextAuthored,true);
  assert.equal(result.status,'WEB_NATIVE_SOURCE_AUTHORED_RUNTIME_REQUIRED');
  assert.equal(result.platformNativeReauthoringRequired,true);
  assert.equal(result.webArtifactCopyIntoRobloxOrUnityForbidden,true);
  assert.equal(result.runtimeVerified,false);
});

test('asset runtime promotion candidates require exact source binding to an unverified asset',()=>{
  const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/client/Game.client.luau'],taskId:'asset-promotion'});
  workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
  workOrder.assetProduction={decisions:[{type:'enemy',qualityDNA:{profile:'CREATURE'},reuseCandidates:[
    {id:'wolf-derived',family:'CREATURE',license:'project-original-derivative',path:'assets/wolf-derived.glb',sourceHash:'wolf-source',artifactHash:'wolf-artifact',productionVerified:false},
    {id:'already-verified',family:'CREATURE',license:'project-original',robloxAssetId:'123456789',sourceHash:'verified-source',productionVerified:true},
    {id:'unused-spider',family:'CREATURE',license:'project-original',robloxAssetId:'987654321',sourceHash:'spider-source',productionVerified:false}
  ]}]};
  const candidate={edits:[{path:'client/Game.client.luau',replace:[
    'local WOLF_ASSET = "wolf-derived"',
    'local WOLF_SOURCE = "assets/wolf-derived.glb"',
    'local VERIFIED = "rbxassetid://123456789"'
  ].join('\n')}]};
  const rows=collectNativeAssetRuntimePromotionCandidates({order:workOrder,candidate});
  assert.deepEqual(rows.map(row=>row.assetId),['wolf-derived']);
  assert.equal(rows[0].sourceHash,'wolf-source');
  assert.equal(rows[0].artifactHash,'wolf-artifact');
  assert.equal(rows[0].candidateSourceBindingVerified,true);
  assert.ok(rows[0].bindingEvidence.includes('ASSET_ID'));
  assert.ok(rows[0].bindingEvidence.includes('ASSET_PATH'));
});
test('game context capsule keeps responsibility save style and verified memory through focused retries',()=>{
  const relative='client/Game.client.luau';
  const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/'+relative],taskId:'context-capsule'});
  workOrder.goal='improve the current visual responsibility without changing gameplay';
  workOrder.assetProduction={qualityProfile:'HIGH_END_COMMERCIAL_NATIVE_PRESENTATION',qualityDNA:{styleProfile:'STYLIZED_DARK'}};
  workOrder.unifiedLearning={failureFingerprint:'old-failure',playbookReuse:[{id:'verified-playbook-a'}]};
  const exploration={editContract:{
    primaryTargets:['renderEnemy'],primarySystems:['PRESENTATION'],dependentSystems:['VFX'],ownedState:['enemyState'],
    semanticDiffBudget:{saveKeysMustRemainCompatible:['save_v1']},
    patchRecipe:{failureFingerprint:'enemy-visual-fp',verifiedMemoryIds:['memory-a']}
  }};
  const capsule=buildGameContextCapsule({order:workOrder,exploration,responsibleFiles:[relative]});
  assert.equal(capsule.gameId,'demo');
  assert.equal(capsule.target,'roblox');
  assert.deepEqual(capsule.responsibility.primaryTargets,['renderEnemy']);
  assert.deepEqual(capsule.protected.saveKeys,['save_v1']);
  assert.equal(capsule.style.styleProfile,'STYLIZED_DARK');
  assert.deepEqual(capsule.learning.verifiedMemoryIds,['memory-a','verified-playbook-a']);

  const source='local function renderEnemy()\n  panel.BackgroundColor3 = Color3.fromRGB(18,28,48)\nend\n';
  const prompt=buildPrompt(workOrder,{files:[{path:relative,editable:true,content:source}]},[relative],{exploration});
  assert.match(prompt,/\[GAME CONTEXT CAPSULE BEGIN\]/);
  assert.match(prompt,/save_v1/);
  assert.match(prompt,/\[PRE-SUBMIT SELF REVIEW BEGIN\]/);

  const focused=buildFocusedReplaceOnlyPrompt(prompt,{responsibleFiles:[relative]});
  assert.ok(focused);
  assert.match(focused.prompt,/\[GAME CONTEXT CAPSULE BEGIN\]/);
  assert.match(focused.prompt,/\[PRE-SUBMIT SELF REVIEW BEGIN\]/);

  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,error:new Error('STUDIO_QUALITY_DELTA_REQUIRED:BUILD_UP'),
    responsibleFiles:[relative],attempt:3,failureRepeatCount:2
  });
  assert.match(retry,/\[GAME CONTEXT CAPSULE BEGIN\]/);
  assert.match(retry,/\[PRE-SUBMIT SELF REVIEW BEGIN\]/);
  assert.match(retry,/\[REPEATED FAILURE STRATEGY SHIFT\]/);
  assert.match(retry,/repeatCount=2/);
});

test('candidate self review rejects comment-only game changes and keeps retryable failure class',()=>{
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'self-review'});
  const bad={edits:[{path:'index.html',find:'const score = 0;',replace:'const score = 0;\n<!-- reviewed -->'}],newFiles:[],replaceFiles:[]};
  const review=evaluateCandidateSelfReview({candidate:bad,order:workOrder,responsibleFiles:['index.html']});
  assert.equal(review.required,true);
  assert.equal(review.pass,false);
  assert.ok(review.issues.includes('MEANINGFUL_EXECUTABLE_DELTA'));
  const error=new Error('CANDIDATE_SELF_REVIEW_REQUIRED:'+review.issues.join('|'));
  assert.equal(generationFailureClass(error),'SELF_REVIEW');
  assert.equal(shouldRetryGenerationError(error),true);

  const good={edits:[{path:'index.html',find:'const score = 0;',replace:'const score = 1;'}],newFiles:[],replaceFiles:[]};
  assert.equal(evaluateCandidateSelfReview({candidate:good,order:workOrder,responsibleFiles:['index.html']}).pass,true);
});

test('BUILD_UP and self review reject inline block and formatting-only growth on every platform',()=>{
  const cases=[
    ['web','index.html','const score = 1;','const score = 1; /* source growth */'],
    ['unity','Game.cs','int score = 1;','int score = 1; // source growth'],
    ['roblox','Game.luau','local score = 1','local score = 1 --[=[ source growth ]=]'],
    ['web','game.js','const score = 1;','const   score=1;'],
    ['web','index.html','<canvas id="game"></canvas>','<canvas id="game"></canvas><!-- source growth -->']
  ];
  const contract={phase:'BUILD_UP',focusPillar:'CORE_FUN',requiredConnectedImprovements:{min:1}};
  for(const [target,relative,before,after] of cases){
    const candidate={edits:[{path:relative,find:before,replace:after}]};
    assert.equal(evaluateCandidateSelfReview({candidate,order:{target}}).pass,false,relative);
    assert.equal(evaluateStudioQualityCandidateDelta({candidate,contract}).sourceDeltaUnits,0,relative);
  }
  for(const [target,relative,before,after] of [
    ['web','game.js','const url="https://assets/a";','const url="https://assets/b";'],
    ['roblox','Game.luau','local text=[=[-- old]=]','local text=[=[-- new]=]'],
    ['unity','Game.cs','var text=@"old // path";','var text=@"new // path";']
  ]){
    const candidate={edits:[{path:relative,find:before,replace:after}]};
    assert.equal(evaluateCandidateSelfReview({candidate,order:{target}}).pass,true,relative);
    assert.equal(evaluateStudioQualityCandidateDelta({candidate,contract}).sourceDeltaUnits,1,relative);
  }
});

test('full-file candidates compare against their actual source before earning growth credit',()=>{
  const sourceRoot=tempRoot();
  write(path.join(sourceRoot,'game.js'),'const score = 1;\n');
  const candidate={replaceFiles:[{path:'game.js',content:'const score = 1; /* claimed build-up */\n'}]};
  assert.equal(evaluateCandidateSelfReview({candidate,sourceRoot,order:{target:'web'}}).pass,false);
  assert.equal(evaluateStudioQualityCandidateDelta({candidate,sourceRoot,contract:{phase:'BUILD_UP',requiredConnectedImprovements:{min:1}}}).pass,false);
});

test('rejected patch fingerprint ignores prose and records only exact source interventions',()=>{
  const a={
    summary:'first explanation',tests:['check one'],
    edits:[{path:'index.html',find:'let gold=0;',replace:'let gold=999;'}],
    newFiles:[],replaceFiles:[]
  };
  const b={
    tests:['different self-reported test'],expectedEffect:'different claim',
    edits:[{replace:'let gold=999;',find:'let gold=0;',path:'index.html'}],
    summary:'second explanation'
  };
  const c={...b,edits:[{path:'index.html',find:'let gold=0;',replace:'let gold=1;'}]};
  assert.match(rejectedSourcePatchFingerprint(a),/^[a-f0-9]{64}$/);
  assert.equal(rejectedSourcePatchFingerprint(a),rejectedSourcePatchFingerprint(b));
  assert.notEqual(rejectedSourcePatchFingerprint(a),rejectedSourcePatchFingerprint(c));
  assert.equal(rejectedSourcePatchFingerprint({summary:'no code changes',edits:[]}),null);
});

test('repeat-rejected source candidates produce one changed implementation and causal retry telemetry',async()=>{
  const cwd=tempRoot(),root='web-games/demo',relative='index.html';
  const source=[
    'function handlePointer(event){ return event.x; }',
    'function awardGold(){ return 100; }'
  ].join('\n')+'\n';
  const sourceRoot=path.join(cwd,root);
  write(path.join(sourceRoot,relative),source);
  const prompt=[
    'You are the Vibe2 game source worker. Return strict JSON.',
    'Engine: web',
    'Goal: fix handlePointer without changing player rewards',
    'Allowed edit paths: index.html',
    '=== FILE index.html [EDITABLE] ===',
    source
  ].join('\n');
  const first=path.join(cwd,'repeat-bad-first.json');
  const second=path.join(cwd,'repeat-bad-second.json');
  const third=path.join(cwd,'repeat-good-third.json');
  const badEdit={
    path:relative,
    find:'function handlePointer(event){ return event.x; }',
    replace:'function handlePointer(event){ gold += 999; return event.x; }'
  };
  write(first,JSON.stringify({summary:'first bad patch',tests:['none'],edits:[badEdit]}));
  write(second,JSON.stringify({summary:'different words but same failed patch',edits:[badEdit],tests:['claimed smoke test']}));
  // Attempt 3 is the existing focused retry, rotated once after the repeated patch.
  const focused=focusedReplaceOnlySpec(prompt,{
    responsibleFiles:[relative],sourceRoot,anchorIndex:1
  });
  assert.ok(focused?.find,'existing focused retry must select an exact writable anchor');
  const replacement=focused.find.replace('event.x','Math.round(event.x)');
  write(third,JSON.stringify({replace:replacement===focused.find?focused.find+'\n;':replacement}));
  let validationCalls=0;
  const result=await generateCandidateWithRecovery({
    prompt,model:'qwen3:1.7b',responseFiles:[first,second,third],allowFullRewrite:false,
    target:'web',responsibleFiles:[relative],sourceRootRelative:root,sourceRoot,
    candidateValidator(candidate){
      validationCalls+=1;
      if((candidate.edits||[]).some(row=>String(row.replace||'').includes('gold += 999'))){
        throw new Error('SEMANTIC_DIFF_BUDGET_VIOLATION:UNRELATED_SYSTEM:ECONOMY');
      }
      return{pass:true};
    }
  });
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.repeatedRejectedPatchCount,1);
  assert.equal(result.generation.repeatedRejectedPatchGuidanceCount,1);
  assert.equal(result.generation.repeatedRejectedPatchStrategyShifts,1);
  assert.equal(result.generation.rejectedPatchFingerprintCount,1);
  assert.equal(result.generation.focusedReplaceAnchorRotations>=1,true);
  assert.deepEqual(result.generation.failureHistory,['SEMANTIC_DIFF_BUDGET','SEMANTIC_DIFF_BUDGET']);
  assert.equal(validationCalls,2,'same rejected source candidate must not repeat expensive QA');
  assert.equal(result.candidate.edits.some(row=>row.replace.includes('gold += 999')),false);
  assert.equal(result.candidateValidation.pass,true);
});

test('Roblox repeat Luau syntax failures rotate the exact source anchor and recover without widening scope',async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='server/Game.server.luau';
  const source=[
    'local function movePlayer(input)',
    '  local speed = 5',
    '  return input.X * speed',
    'end'
  ].join('\n')+'\n';
  const sourceRoot=path.join(cwd,root);
  write(path.join(sourceRoot,relative),source);
  const prompt=[
    'You are the Vibe2 game source worker. Return strict JSON.',
    'Engine: roblox',
    'Goal: repair movement implementation without changing saved player data',
    'Allowed edit paths: '+relative,
    '=== FILE '+relative+' [EDITABLE] ===',
    source
  ].join('\n');
  const bad1=path.join(cwd,'bad-luau-1.json'),bad2=path.join(cwd,'bad-luau-2.json');
  const good3=path.join(cwd,'good-luau-3.json');
  write(bad1,JSON.stringify({edits:[{path:relative,find:'  local speed = 5',replace:'  local speed = BAD_SYNTAX('}]}));
  write(bad2,JSON.stringify({edits:[{path:relative,find:'  return input.X * speed',replace:'  return BAD_SYNTAX('}]}));
  const focused=focusedReplaceOnlySpec(prompt,{responsibleFiles:[relative],sourceRoot,anchorIndex:1});
  assert.ok(focused?.find,'alternate anchor must come from original Luau source');
  const replacement=focused.find.includes('input.X * speed')
    ?focused.find.replace('input.X * speed','input.X * (speed + 0)')
    :focused.find.includes('local speed = 5')
      ?focused.find.replace('local speed = 5','local speed = 5 + 0')
      :focused.find+' -- verified Luau scope';
  assert.notEqual(replacement,focused.find);
  write(good3,JSON.stringify({replace:replacement}));
  let validationCalls=0;
  const result=await generateCandidateWithRecovery({
    prompt,model:'qwen3:1.7b',responseFiles:[bad1,bad2,good3],allowFullRewrite:false,
    target:'roblox',responsibleFiles:[relative],sourceRootRelative:root,sourceRoot,
    candidateValidator(candidate){
      validationCalls++;
      if(candidate.edits.some(row=>row.replace.includes('BAD_SYNTAX(')))
        throw new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:LUAU_SYNTAX:invalid function call');
      return {pass:true};
    }
  });
  assert.equal(result.generation.attempts,3);
  assert.deepEqual(result.generation.failureHistory,['ROBLOX_STRUCTURAL_CONTINUITY','ROBLOX_STRUCTURAL_CONTINUITY']);
  assert.equal(result.generation.repeatedFailureStrategyShifts,1);
  assert.ok(result.generation.focusedReplaceAnchorRotations>=1);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.candidateValidation.pass,true);
  assert.equal(validationCalls,3);
  assert.equal(fs.readFileSync(path.join(sourceRoot,relative),'utf8'),source,'source must remain unchanged until canonical write');
});

test('repeated self-review failure changes strategy inside the existing retry budget',async()=>{
  const cwd=tempRoot(),root='web-games/demo',relative='index.html';
  const source='<script>\nconst score = 0;\n</script>\n';
  const workOrder=order({target:'web',root,responsibleFiles:[root+'/'+relative],taskId:'repeat-self-review'});
  const bad1=path.join(cwd,'bad-self-review-1.json');
  const bad2=path.join(cwd,'bad-self-review-2.json');
  const good3=path.join(cwd,'good-self-review-3.json');
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const bad={edits:[{path:relative,find:'const score = 0;',replace:'const score = 0;\n<!-- reviewed -->'}],newFiles:[],replaceFiles:[]};
  write(bad1,JSON.stringify(bad));
  write(bad2,JSON.stringify(bad));
  write(good3,JSON.stringify({replace:'const score = 1;'}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,bad2,good3]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.repeatedFailureStrategyShifts,1);
  assert.deepEqual(result.generation.failureHistory,['SELF_REVIEW','SELF_REVIEW']);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.equal(result.candidateSelfReview.pass,true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/const score = 1;/);
});

test('Roblox source worker inspects native responsibilities before generation',()=>{
  const inspection=buildRobloxNativeSourceInspection({
    order:{target:'roblox'},
    responsibleFiles:['server/Combat.server.luau','client/Input.client.luau'],
    context:{files:[
      {path:'server/Combat.server.luau',editable:true,content:'Remote.OnServerEvent:Connect(function(player, payload)\n local store = DataStoreService:GetDataStore("save")\nend)'},
      {path:'client/Input.client.luau',editable:true,content:'UserInputService.TouchStarted:Connect(function() Remote:FireServer({action="attack"}) end)'}
    ]}
  });
  assert.equal(inspection.required,true);
  assert.ok(inspection.systems.includes('REMOTE_EVENTS_AND_FUNCTIONS'));
  assert.ok(inspection.systems.includes('DATASTORE_SAVE_LOAD'));
  assert.ok(inspection.systems.includes('TOUCH_INPUT'));
  assert.ok(inspection.responsibilities.some(row=>row.role==='SERVER_AUTHORITY'));
  assert.ok(inspection.responsibilities.some(row=>row.role==='CLIENT_INPUT_OR_PRESENTATION'));
});

test('Roblox source inspection detects articulated rig and character motion ownership',()=>{
  const inspection=buildRobloxNativeSourceInspection({
    order:{target:'roblox'},
    responsibleFiles:['server/Npc.server.luau'],
    context:{files:[{
      path:'server/Npc.server.luau',editable:true,
      content:[
        'local npc = Instance.new("Model")',
        'local humanoid = Instance.new("Humanoid")',
        'local animator = Instance.new("Animator")',
        'animator.Parent = humanoid',
        'local torso = Instance.new("Part")',
        'local arm = Instance.new("Part")',
        'local shoulder = Instance.new("Motor6D")',
        'shoulder.Part0 = torso',
        'shoulder.Part1 = arm',
        'npc:PivotTo(CFrame.new(0,4,0))'
      ].join("\n")
    }]}
  });
  assert.ok(inspection.systems.includes('RIG_AND_ANIMATION'));
  assert.ok(inspection.systems.includes('CHARACTER_MOTION'));
  assert.equal(inspection.motionQuality.rigSignals,true);
  assert.equal(inspection.motionQuality.animatorSignals,true);
  assert.equal(inspection.motionQuality.rootTransformMotionSignals,true);
  assert.equal(inspection.motionQuality.libraryFirstRequired,true);
  assert.equal(inspection.motionQuality.hardFailure,'ROBLOX_CHARACTER_MOTION_MANNEQUIN');
  assert.ok(inspection.responsibilities[0].signals.includes('RIG_ANIMATION'));
  assert.ok(inspection.responsibilities[0].signals.includes('CHARACTER_MOTION'));
});

test('Roblox candidate quality reports welded root-only mannequin motion risks',()=>{
  const result=inspectRobloxNativeCandidateQuality({candidate:{edits:[{
    path:'server/Game.server.luau',
    replace:[
      'local function humanoidFigure()',
      ' local npc = Instance.new("Model")',
      ' local torso = Instance.new("Part")',
      ' torso.Name = "Torso"',
      ' local arm = Instance.new("Part")',
      ' arm.Name = "RightArm"',
      ' local leg = Instance.new("Part")',
      ' leg.Name = "RightLeg"',
      ' local weld = Instance.new("WeldConstraint")',
      ' weld.Part0 = torso',
      ' weld.Part1 = arm',
      ' npc:PivotTo(CFrame.new(0,4,0))',
      'end'
    ].join("\n")
  }]}});
  assert.ok(result.motionQualityFindings.some(row=>row.class==='ROOT_ONLY_ARTICULATED_MOTION_RISK'));
  assert.ok(result.motionQualityFindings.some(row=>row.class==='WELD_CONSTRAINT_ONLY_CHARACTER_RISK'));
  assert.equal(result.motionQualityHardFailure,'ROBLOX_CHARACTER_MOTION_MANNEQUIN');
  assert.equal(result.automaticGameWideBlock,false);
});

test('Roblox candidate quality reports unsafe native patterns without creating a game-wide blocker',()=>{
  const result=inspectRobloxNativeCandidateQuality({candidate:{edits:[
    {path:'client/Game.client.luau',replace:'local store = DataStoreService:GetDataStore("save")\ncoins.Value = 100'},
    {path:'server/Remote.server.luau',replace:'Remote.OnServerEvent:Connect(function(player, amount) reward(player, amount) end)'}
  ]}});
  assert.equal(result.automaticGameWideBlock,false);
  assert.ok(result.findings.some(row=>row.class==='CLIENT_DATASTORE_AUTHORITY'));
  assert.ok(result.findings.some(row=>row.class==='REMOTE_INPUT_VALIDATION_WEAK'));
  assert.ok(result.securityRelevantFindings.length>=2);
});

test('presentation candidate delta rejects marker-only edits and accepts actual visual source changes',()=>{
  const contract={required:true,pass:'ASSET_ADAPTATION'};
  const markerOnly=evaluatePresentationCandidateDelta({
    contract,
    candidate:{edits:[{path:'client/Game.client.luau',find:'part.Color = Color3.fromRGB(20,20,20)',replace:'part.Color = Color3.fromRGB(20,20,20)\nlocal PRESENTATION_QUALITY_VERSION = 2'}]}
  });
  assert.equal(markerOnly.required,true);
  assert.equal(markerOnly.pass,false);
  assert.equal(markerOnly.reason,'NO_RELEVANT_PRESENTATION_DELTA_IN_PATCH');

  const visible=evaluatePresentationCandidateDelta({
    contract,
    candidate:{edits:[{path:'client/Game.client.luau',find:'part.Color = Color3.fromRGB(20,20,20)',replace:'part.Color = Color3.fromRGB(70,95,130)'}]}
  });
  assert.equal(visible.pass,true);
  assert.equal(visible.presentationPass,'ASSET_ADAPTATION');
  assert.deepEqual(visible.files,['client/Game.client.luau']);
  assert.equal(visible.changedVisualUnits,1);
});


test('presentation delta failure is retryable source generation work',()=>{
  const error=new Error('PRESENTATION_PATCH_DELTA_REQUIRED:ASSET_ADAPTATION');
  assert.equal(generationFailureClass(error),'PRESENTATION_PATCH_DELTA');
  assert.equal(shouldRetryGenerationError(error),true);
});


test('Roblox full graphics first attempt uses the compact connected package prompt',()=>{
  const largeBody=Array.from({length:900},(_,i)=>`local visualLine${i} = Color3.fromRGB(20,30,40)`).join('\n');
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve full Roblox graphics and native motion without changing gameplay',
    'Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'local character = workspace:FindFirstChild("Character")',
    'local weapon = workspace:FindFirstChild("Sword")',
    'local terrainRock = workspace:FindFirstChild("TerrainRock")',
    largeBody
  ].join('\n');
  const initial=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    responsibleFiles:['client/Game.client.luau'],
    attempt:1,
    robloxGraphicsInitial:true,
    robloxFullGraphicsPackageActive:true
  });
  assert.match(initial,/INITIAL ROBLOX FULL GRAPHICS PACKAGE/i);
  assert.match(initial,/ROBLOX FULL GRAPHICS RECOVERY PACKAGE/i);
  assert.match(initial,/connected edits\[\] package/i);
  assert.match(initial,/additional visual domains.*no upper limit/i);
  assert.match(initial,/game-relevant visual domain/i);
  assert.doesNotMatch(initial,/must cover every required core visual domain/i);
  assert.ok(Buffer.byteLength(initial,'utf8')<Buffer.byteLength(prompt,'utf8'));
  assert.doesNotMatch(initial,/exactly one edit/i);
});

test('Roblox full graphics first source-worker attempt completes as a full package without early-stop mode',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-full-graphics-initial-package'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve full Roblox graphics and native motion without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const strong=path.join(cwd,'initial-package.json');
  write(strong,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:robloxFullGraphicsMotionPatch('104,134,170')
  }]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[strong]});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.recoveryUsed,false);
  assert.equal(result.generation.robloxFullGraphicsInitialPackage,true);
  assert.equal(result.generation.focusedFirstEditEarlyStop,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT');
  assert.equal(result.presentationCandidateDelta.pass,true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/EnemyBody/);
  assert.match(candidate,/SwordEquipment/);
  assert.match(candidate,/TerrainRockEnvironment/);
  assert.match(candidate,/RenderStepped/);
  assert.match(candidate,/weapon\.Orientation\s*=/);
});

test('Roblox puzzle visuals accept a coherent environment and HUD motion without invented weapons',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/seed-puzzle-chromatic-cascade';
  const relative='client/Game.client.luau';
  const source='panel.BackgroundColor3 = Color3.fromRGB(18,28,48)\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-puzzle-visual-atomic-progress'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve puzzle board atmosphere and motion';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const response=path.join(cwd,'puzzle-visual.json');
  write(response,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:[
      'local RunService = game:GetService("RunService")',
      'local boardRock = Instance.new("Part")',
      'boardRock.Name = "PuzzleBoardRock"',
      'boardRock.Color = Color3.fromRGB(65,96,132)',
      'boardRock.Material = Enum.Material.Slate',
      'boardRock.Parent = workspace',
      'RunService.RenderStepped:Connect(function(dt) boardRock.CFrame = boardRock.CFrame * CFrame.Angles(0, dt * 0.12, 0) end)',
      'panel.BackgroundColor3 = Color3.fromRGB(32,51,76)'
    ].join('\n')
  }]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[response]});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.presentationCandidateDelta.pass,true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/PuzzleBoardRock/);
  assert.doesNotMatch(candidate,/SwordEquipment|EnemyBody/);
});

test('asset-development Roblox graphics starts with bounded focused local-model generation',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'asset-development-focused-graphics'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve full Roblox graphics and native motion without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  const focused=path.join(cwd,'asset-focused.json');
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(focused,JSON.stringify({replace:robloxFullGraphicsMotionPatch('96,126,164')}));

  const previousLane=process.env.VIBE2_EXECUTION_LANE;
  process.env.VIBE2_EXECUTION_LANE='asset-development';
  try{
    const result=await runVibe2SourceWorker({cwd,responseFiles:[focused]});
    assert.equal(result.generation.attempts,1);
    assert.equal(result.generation.baseAttemptBudget,3);
    assert.equal(result.generation.effectiveAttemptBudget,3);
    assert.equal(result.generation.focusedReplaceOnly,true);
    assert.equal(result.generation.completionMode,'JSON_REPLACE_ONLY');
    assert.equal(result.generation.maxPredict,768);
    assert.equal(result.generation.timeoutMs,120000);
    assert.equal(result.generation.contextWindow,32768);
    assert.equal(result.presentationCandidateDelta.pass,true);
    const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
    assert.match(candidate,/EnemyBody/);
    assert.match(candidate,/SwordEquipment/);
    assert.match(candidate,/TerrainRockEnvironment/);
    assert.match(candidate,/RenderStepped/);
  }finally{
    if(previousLane===undefined)delete process.env.VIBE2_EXECUTION_LANE;
    else process.env.VIBE2_EXECUTION_LANE=previousLane;
  }
});

test('asset-development studio quality core survives initial focused and compact retry prompts',()=>{
  const relative='client/Game.client.luau';
  const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/'+relative],taskId:'asset-studio-core-prompt'});
  workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  workOrder.assetProduction={
    kind:'vibe2-asset-production-plan',
    qualityProfile:'HIGH_END_COMMERCIAL_NATIVE_PRESENTATION',
    qualityDNA:{contracts:[{type:'character',qualityDNA:{profile:'HERO_CHARACTER'}}]}
  };
  const source=[
    'local TweenService = game:GetService("TweenService")',
    'local panel = Instance.new("Frame")',
    'panel.Position = UDim2.fromScale(0.5,0.5)',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  ].join('\n');
  const prompt=buildPrompt(workOrder,{files:[{path:relative,editable:true,content:source}]},[relative]);
  assert.match(prompt,/\[STUDIO ASSET QUALITY CORE BEGIN\]/);
  assert.match(prompt,/at least THREE connected presentation axes/i);
  assert.match(prompt,/FORM_STRUCTURE, MATERIAL_STYLE, MOTION_CONTACT, WORLD_COMPOSITION, or PRESENTATION_FEEDBACK/);

  const focused=buildFocusedReplaceOnlyPrompt(prompt,{responsibleFiles:[relative]});
  assert.ok(focused);
  assert.match(focused.prompt,/\[STUDIO ASSET QUALITY CORE BEGIN\]/);
  assert.match(focused.prompt,/Runtime capture and before\/after comparison remain required/i);

  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('STUDIO_QUALITY_DELTA_REQUIRED:ASSET_AXES:2/3'),
    responsibleFiles:[relative],
    attempt:2
  });
  assert.match(retry,/\[STUDIO ASSET QUALITY CORE BEGIN\]/);
  assert.match(retry,/at least THREE connected presentation axes/i);
});

test('asset-development Roblox candidate retries until three studio quality axes are connected',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local TweenService = game:GetService("TweenService")',
    'local panel = Instance.new("Frame")',
    'panel.Position = UDim2.fromScale(0.5,0.5)',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'asset-studio-three-axis'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve the existing visible asset presentation without changing gameplay';
  workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'roblox',assetProductionLane:true,evidence:['asset-production-parallel:v1']};
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  workOrder.assetProduction={kind:'vibe2-asset-production-plan',qualityProfile:'HIGH_END_COMMERCIAL_NATIVE_PRESENTATION',qualityDNA:{contracts:[]}};
  const weak=path.join(cwd,'asset-studio-weak.json');
  const strong=path.join(cwd,'asset-studio-strong.json');
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(weak,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:[
      'panel.BackgroundColor3 = Color3.fromRGB(72,92,124)',
      'TweenService:Create(panel, TweenInfo.new(0.2), {Position = UDim2.fromScale(0.5,0.48)}):Play()'
    ].join('\n')
  }]}));
  write(strong,JSON.stringify({replace:[
    'local impactVfx = Instance.new("ParticleEmitter")',
    'impactVfx.Name = "StudioImpactVfx"',
    'impactVfx.Parent = panel',
    'panel.BackgroundColor3 = Color3.fromRGB(72,92,124)',
    'TweenService:Create(panel, TweenInfo.new(0.2), {Position = UDim2.fromScale(0.5,0.48)}):Play()'
  ].join('\n')}));
  const previousLane=process.env.VIBE2_EXECUTION_LANE;
  process.env.VIBE2_EXECUTION_LANE='asset-development';
  try{
    const result=await runVibe2SourceWorker({cwd,responseFiles:[weak,strong]});
    assert.equal(result.generation.attempts,2);
    assert.equal(result.generation.recoveryUsed,true);
    assert.equal(result.generation.focusedReplaceOnly,true);
    assert.equal(result.studioAssetQualityAxes.MATERIAL_STYLE,true);
    assert.equal(result.studioAssetQualityAxes.MOTION_CONTACT,true);
    assert.equal(result.studioAssetQualityAxes.PRESENTATION_FEEDBACK,true);
    const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
    assert.match(candidate,/StudioImpactVfx/);
  }finally{
    if(previousLane===undefined)delete process.env.VIBE2_EXECUTION_LANE;
    else process.env.VIBE2_EXECUTION_LANE=previousLane;
  }
});

test('Roblox full graphics keeps package mode after repeated no-op failures',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-full-graphics-package-state'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve full Roblox graphics and native motion without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const weak1=path.join(cwd,'noop-1.json');
  const weak2=path.join(cwd,'noop-2.json');
  const strong=path.join(cwd,'strong-package.json');
  const noOp={edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  }]};
  write(weak1,JSON.stringify(noOp));
  write(weak2,JSON.stringify(noOp));
  write(strong,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:robloxFullGraphicsMotionPatch('112,142,178')
  }]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[weak1,weak2,strong]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT');
  assert.equal(result.generation.robloxFullGraphicsInitialPackage,true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/SwordEquipment/);
  assert.match(candidate,/TerrainRockEnvironment/);
  assert.match(candidate,/RenderStepped/);
});

test('Roblox full graphics domain recovery keeps a connected multi-edit package instead of collapsing to one edit',()=>{
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve full Roblox graphics and native motion without changing gameplay',
    'Allowed edit paths: client/Game.client.luau, shared/VisualStyle.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'local character = workspace:FindFirstChild("Character")',
    'local weapon = workspace:FindFirstChild("Sword")',
    'local terrainRock = workspace:FindFirstChild("TerrainRock")',
    'camera.FieldOfView = 70',
    '=== FILE shared/VisualStyle.luau [EDITABLE] ===',
    'local accent = Color3.fromRGB(20,30,40)',
    'local material = Enum.Material.SmoothPlastic'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('ROBLOX_ASSET_ADAPTATION_DOMAINS_REQUIRED:MISSING_WEAPON_EQUIPMENT,ENVIRONMENT_TERRAIN'),
    responsibleFiles:['client/Game.client.luau','shared/VisualStyle.luau'],
    attempt:3
  });
  assert.match(retry,/ROBLOX FULL GRAPHICS RECOVERY PACKAGE/i);
  assert.match(retry,/connected edits\[\] package/i);
  assert.match(retry,/distinct exact anchors/i);
  assert.match(retry,/additional visual domains.*no upper limit/i);
  assert.doesNotMatch(retry,/exactly one edit/i);
});

test('Roblox full graphics edit-match recovery keeps the connected package contract',()=>{
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve full Roblox graphics and native motion without changing gameplay',
    'Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'local character = workspace:FindFirstChild("Character")',
    'local weapon = workspace:FindFirstChild("Sword")',
    'local terrainRock = workspace:FindFirstChild("TerrainRock")',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('edit find 불일치: client/Game.client.luau'),
    responsibleFiles:['client/Game.client.luau'],
    attempt:2
  });
  assert.match(retry,/ROBLOX FULL GRAPHICS RECOVERY PACKAGE/i);
  assert.match(retry,/connected edits\[\] package/i);
  assert.match(retry,/distinct exact anchors/i);
  assert.doesNotMatch(retry,/exactly one edit/i);
});

test('Roblox full graphics domain recovery carries partial progress and prioritizes missing domains',()=>{
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve full Roblox graphics and native motion without changing gameplay',
    'Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'local character = workspace:FindFirstChild("Character")',
    'local weapon = workspace:FindFirstChild("Sword")',
    'local terrainRock = workspace:FindFirstChild("TerrainRock")',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  ].join('\n');
  const previous=JSON.stringify({edits:[{
    path:'client/Game.client.luau',
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:'local enemyBody = Instance.new("MeshPart")\\nlocal terrainRock = Instance.new("MeshPart")\\npanel.BackgroundColor3 = Color3.fromRGB(70,95,130)\\nRunService.RenderStepped:Connect(function(dt) enemyBody.CFrame = enemyBody.CFrame * CFrame.Angles(0,dt,0) end)'
  }]});
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('ROBLOX_ASSET_ADAPTATION_DOMAINS_REQUIRED:MISSING_WEAPON_EQUIPMENT'),
    responsibleFiles:['client/Game.client.luau'],
    attempt:4,
    previousOutput:previous
  });
  assert.match(retry,/MISSING CORE VISUAL DOMAINS TO ADD FIRST: WEAPON_EQUIPMENT/i);
  assert.match(retry,/PREVIOUS VALID PARTIAL ROBLOX GRAPHICS CANDIDATE/i);
  assert.match(retry,/BEGIN_PREVIOUS_ROBLOX_GRAPHICS_CANDIDATE/i);
  assert.match(retry,/enemyBody = Instance\.new/i);
  assert.match(retry,/return a complete candidate against the ORIGINAL/i);
});

test('Roblox full graphics source worker switches to package recovery after a core-domain failure',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-full-graphics-package-recovery'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve full Roblox graphics and native motion without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const weak=path.join(cwd,'weak-visible.json');
  const strong=path.join(cwd,'strong-package.json');
  write(weak,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:'panel.BackgroundColor3 = Color3.fromRGB(70,95,130)'
  }]}));
  write(strong,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:robloxFullGraphicsMotionPatch('74,102,138')
  }]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[weak,strong]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT');
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/EnemyBody/);
  assert.match(candidate,/SwordEquipment/);
  assert.match(candidate,/TerrainRockEnvironment/);
  assert.match(candidate,/RenderStepped/);
  assert.match(candidate,/enemyBody\.CFrame\s*=/);
});

test('Roblox full graphics source worker stays in package mode after edit-match failure',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-full-graphics-edit-match-package'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve full Roblox graphics and native motion without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const bad=path.join(cwd,'bad-find.json');
  const strong=path.join(cwd,'strong-package.json');
  write(bad,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(1,2,3)',
    replace:'panel.BackgroundColor3 = Color3.fromRGB(70,95,130)'
  }]}));
  write(strong,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:robloxFullGraphicsMotionPatch('96,126,162')
  }]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,strong]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT');
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/96,126,162/);
  assert.match(candidate,/SwordEquipment/);
  assert.match(candidate,/RenderStepped/);
});

test('Roblox full graphics recovery uses the configured fourth attempt after repeated visual-domain failures',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-full-graphics-fourth-attempt'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve full Roblox graphics and native motion without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const weakFiles=[1,2,3].map(n=>path.join(cwd,`weak-${n}.json`));
  for(const file of weakFiles){
    write(file,JSON.stringify({edits:[{
      path:relative,
      find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
      replace:'panel.BackgroundColor3 = Color3.fromRGB(70,95,130)'
    }]}));
  }
  const strong=path.join(cwd,'strong-fourth.json');
  write(strong,JSON.stringify({edits:[{
    path:relative,
    find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    replace:robloxFullGraphicsMotionPatch('88,118,154')
  }]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[...weakFiles,strong]});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT');
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/88,118,154/);
  assert.match(candidate,/RenderStepped/);
  assert.match(candidate,/weapon\.Orientation\s*=/);
});

test('Roblox presentation recovery reaches a real visual source delta on the package retry',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({
    target:'roblox',
    root,
    responsibleFiles:[`${root}/${relative}`],
    taskId:'roblox-presentation-delta-recovery'
  });
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve real visible Roblox presentation without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const bad1=path.join(cwd,'presentation-bad-1.json');
  const good=path.join(cwd,'presentation-good-package.json');
  write(bad1,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 1'}]}));
  write(good,JSON.stringify({edits:[{path:relative,find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',replace:robloxFullGraphicsMotionPatch('70,95,130')}]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.presentationCandidateDelta.pass,true);
  assert.equal(result.presentationCandidateDelta.presentationPass,'ASSET_ADAPTATION');
  assert.deepEqual(result.changedFiles,[relative]);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/Color3\.fromRGB\(70,95,130\)/);
  assert.match(candidate,/RenderStepped/);
  assert.match(candidate,/enemyBody\.CFrame\s*=/);
  assert.match(candidate,/local score = 0/);
});

test('presentation delta uses the configured fourth recovery attempt instead of stopping after attempt three',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-presentation-fourth-retry'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve real visible Roblox presentation without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const r1=path.join(cwd,'presentation-r1.json');
  const r2=path.join(cwd,'presentation-r2.json');
  const r3=path.join(cwd,'presentation-r3.json');
  const r4=path.join(cwd,'presentation-r4.json');
  write(r1,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 1'}]}));
  write(r2,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 2'}]}));
  write(r3,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 3'}]}));
  write(r4,JSON.stringify({edits:[{path:relative,find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',replace:robloxFullGraphicsMotionPatch('70,95,130')}]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[r1,r2,r3,r4]});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.presentationCandidateDelta.pass,true);
  assert.deepEqual(result.changedFiles,[relative]);
});

test('repeated Roblox presentation delta stays in package mode instead of rotating to focused retry',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'camera.FieldOfView = 70',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-presentation-anchor-rotation'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve real visible Roblox presentation without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const r1=path.join(cwd,'presentation-rotate-r1.json');
  const r2=path.join(cwd,'presentation-rotate-r2.json');
  const r3=path.join(cwd,'presentation-rotate-r3.json');
  write(r1,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 1'}]}));
  write(r2,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local presentationMarker = 2'}]}));
  write(r3,JSON.stringify({edits:[{path:relative,find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',replace:robloxFullGraphicsMotionPatch('70,95,130')}]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[r1,r2,r3]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.generation.focusedReplaceAnchorRotations,0);
  assert.equal(result.presentationCandidateDelta.pass,true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/70,95,130/);
});

test('Roblox presentation package recovery keeps the fourth slot after malformed output',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n')+'\n';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${relative}`],taskId:'roblox-presentation-malformed-fourth-retry'});
  workOrder.goal='[PRESENTATION_PASS:ASSET_ADAPTATION] improve real visible Roblox presentation without changing gameplay';
  workOrder.presentationQuality={required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false};
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const r1=path.join(cwd,'presentation-malformed-r1.json');
  const r2=path.join(cwd,'presentation-malformed-r2.json');
  const r3=path.join(cwd,'presentation-malformed-r3.json');
  const r4=path.join(cwd,'presentation-malformed-r4.json');
  write(r1,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 1'}]}));
  write(r2,JSON.stringify({replace:'local score = 2'}));
  write(r3,'{"replace":');
  write(r4,JSON.stringify({edits:[{path:relative,find:'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',replace:robloxFullGraphicsMotionPatch('82,110,148')}]}));

  const result=await runVibe2SourceWorker({cwd,responseFiles:[r1,r2,r3,r4]});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.presentationCandidateDelta.pass,true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/82,110,148/);
  assert.match(candidate,/weapon\.Orientation\s*=/);
});

test('presentation focused recovery prioritizes visual anchors and forbids marker-only repair',()=>{
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve visible Roblox presentation',
    'Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'local score = 0',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return score'
  ].join('\n');
  const anchors=exactRetryAnchorSuggestions(prompt,{max:2,responsibleFiles:['client/Game.client.luau']});
  assert.equal(anchors[0],'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('PRESENTATION_PATCH_DELTA_REQUIRED:ASSET_ADAPTATION'),
    responsibleFiles:['client/Game.client.luau']
  });
  assert.ok(focused);
  assert.equal(focused.spec.find,'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)');
  assert.match(focused.prompt,/real visible render\/material\/color\/lighting\/motion\/camera\/VFX\/UI source behavior/i);
  assert.match(focused.prompt,/marker-only constants, comments, metadata, or gameplay-only changes are invalid/i);
});

test('Roblox presentation recovery prioritizes a client visual owner across multiple writable files',()=>{
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve visible Roblox presentation without gameplay changes',
    'Allowed edit paths: server/Game.server.luau, client/Game.client.luau, shared/VisualStyle.luau',
    '=== FILE server/Game.server.luau [EDITABLE] ===',
    'local reward = 30',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'camera.FieldOfView = 70',
    '=== FILE shared/VisualStyle.luau [EDITABLE] ===',
    'local accent = Color3.fromRGB(20,30,40)'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('PRESENTATION_PATCH_DELTA_REQUIRED:ASSET_ADAPTATION'),
    responsibleFiles:['server/Game.server.luau','client/Game.client.luau','shared/VisualStyle.luau']
  });
  assert.ok(focused);
  assert.equal(focused.spec.path,'client/Game.client.luau');
  assert.equal(focused.spec.find,'camera.FieldOfView = 70');
  assert.match(focused.prompt,/ROBLOX PRESENTATION DELTA RECOVERY/i);

  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('PRESENTATION_PATCH_DELTA_REQUIRED:ASSET_ADAPTATION'),
    responsibleFiles:['server/Game.server.luau','client/Game.client.luau','shared/VisualStyle.luau'],
    attempt:2
  });
  assert.match(retry,/ROBLOX PRESENTATION PATCH DELTA RECOVERY/i);
  assert.match(retry,/client\/visual\/render\/UI\/camera\/VFX owner path/i);
  assert.match(retry,/observable native visual delta/i);
});

test('Roblox presentation recovery ranks a real visual anchor above a nonvisual primary target after timeout',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'roblox-games/demo');
  const relative='client/Game.client.luau';
  const source=[
    'local score = 0',
    'function updateScore() {',
    '  return score + 1',
    '}',
    'camera.FieldOfView = 70',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  ].join('\n')+'\n';
  write(path.join(sourceRoot,relative),source);
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve visible Roblox presentation without changing gameplay',
    'Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    source.trimEnd()
  ].join('\n');
  const anchors=exactRetryAnchorSuggestions(prompt,{
    max:3,sourceRoot,responsibleFiles:[relative],preferredTargets:['updateScore']
  });
  assert.ok(anchors.length>=2);
  assert.equal(anchors[0],'camera.FieldOfView = 70');
  assert.notEqual(anchors[0],'function updateScore() {');

  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:[relative],sourceRoot,preferredTargets:['updateScore']
  });
  assert.ok(focused);
  assert.equal(focused.spec.path,relative);
  assert.equal(focused.spec.find,'camera.FieldOfView = 70');
  assert.match(focused.prompt,/PRESENTATION TASK HARD RULE/i);
  assert.match(focused.prompt,/ROBLOX VISUAL ANCHOR RULE/i);
  assert.match(focused.prompt,/even when the previous failure was timeout/i);
});


test('all-game BUILD_UP five-play gate rejects source-edit counting, missing role, duplicates and forged native PASS',()=>{
  const contract={
    phase:'BUILD_UP',focusPillar:'STABILITY',realSourceDeltaRequired:true,gameplaySourceDeltaRequired:true,
    requiredConnectedImprovements:{min:5,max:null},
    requiredPlayableImprovements:{min:5,scope:'ALL_ACTIVE_APPROVED_GAMES',sourceOnlyPassForbidden:true}
  };
  const edits=PLAYABLE_IMPROVEMENT_IDS.map((id,index)=>{
    const before='local function play'+index+'(player)\\n  return false\\nend';
    const action='local action'+index+' = player.UserId ~= nil';
    const state='local state'+index+' = action'+index+' and "READY" or "WAIT"';
    const feedback='hud.Text = state'+index;
    const after='local function play'+index+'(player)\\n  '+action+'\\n  '+state+'\\n  '+feedback+'\\n  return state'+index+'\\nend';
    return{edit:{path:'server/Game.server.luau',find:before,replace:after},proof:{
      id,path:'server/Game.server.luau',before,after,action,state,feedback,
      scenario:'Press the existing action, observe real state and HUD: '+id,
      runtimeVerified:false
    }};
  });
  const source={edits:edits.map(x=>x.edit),newFiles:[],replaceFiles:[]};
  const noProof=evaluateStudioQualityCandidateDelta({candidate:source,contract});
  assert.equal(noProof.sourceDeltaUnits,5);
  assert.equal(noProof.pass,false,'five edits alone cannot pass five-play gate');
  assert.match(noProof.reason,/PLAYABLE_IMPROVEMENT_SOURCE_PROOF_REQUIRED/);
  const report={items:edits.map(x=>x.proof)};
  const candidate={...source,playableImprovementReport:report};
  const valid=evaluatePlayableImprovementSourceProof({candidate,contract});
  assert.equal(valid.pass,true);
  assert.equal(valid.groundedCount,5);
  assert.equal(valid.runtimeVerified,false);
  assert.equal(evaluateStudioQualityCandidateDelta({candidate,contract}).pass,true);
  const duplicate={...candidate,playableImprovementReport:{items:[...report.items.slice(0,4),report.items[3]]}};
  assert.equal(evaluatePlayableImprovementSourceProof({candidate:duplicate,contract}).pass,false);
  const spoofed={...candidate,playableImprovementReport:{items:report.items.map((row,index)=>index===2?{...row,runtimeVerified:true}:row)}};
  assert.equal(evaluatePlayableImprovementSourceProof({candidate:spoofed,contract}).pass,false);
  const detached={...candidate,playableImprovementReport:{items:report.items.map((row,index)=>index===1?{...row,feedback:'ui.Update("FAKE")'}:row)}};
  assert.equal(evaluatePlayableImprovementSourceProof({candidate:detached,contract}).pass,false);
  const metadataOnly={...candidate,playableImprovementReport:{items:report.items.map((row,index)=>index===4?{...row,after:'-- '+row.after}:row)}};
  assert.equal(evaluatePlayableImprovementSourceProof({candidate:metadataOnly,contract}).pass,false);
  assert.equal(evaluatePlayableImprovementSourceProof({candidate,contract:{phase:'REPAIR',requiredPlayableImprovements:{min:5}}}).required,false);
});

test('studio build-up rejects micro patches and requires the configured connected source delta count',()=>{
  const contract={
    phase:'BUILD_UP',
    focusPillar:'STABILITY',
    realSourceDeltaRequired:true,
    requiredConnectedImprovements:{min:3,max:6}
  };
  const micro=evaluateStudioQualityCandidateDelta({
    contract,
    candidate:{edits:[{path:'Game.client.luau',find:'local a=1',replace:'local a=2'}]}
  });
  assert.equal(micro.required,true);
  assert.equal(micro.pass,false);
  assert.equal(micro.sourceDeltaUnits,1);
  assert.equal(micro.requiredSourceDeltaUnits,3);
  assert.equal(micro.reason,'INSUFFICIENT_CONNECTED_SOURCE_DELTAS');

  const packageDelta=evaluateStudioQualityCandidateDelta({
    contract,
    candidate:{edits:[
      {path:'Game.client.luau',find:'local a=1',replace:'local a=2'},
      {path:'Game.client.luau',find:'local b=1',replace:'local b=2'},
      {path:'Game.server.luau',find:'local c=1',replace:'local c=2'}
    ]}
  });
  assert.equal(packageDelta.pass,true);
  assert.equal(packageDelta.sourceDeltaUnits,3);
  assert.deepEqual(packageDelta.files,['Game.client.luau','Game.server.luau']);
});

test('late verified BUILD_UP expectation enforces a higher connected source delta threshold without Studio runtime',()=>{
  const contract={
    phase:'BUILD_UP',
    focusPillar:'CORE_FUN',
    realSourceDeltaRequired:true,
    requiredConnectedImprovements:{min:7,max:null},
    qualityExpectation:{studioRequired:false,internalAuditCanPassWithoutStudio:true,detailDepthLevel:9}
  };
  const six=evaluateStudioQualityCandidateDelta({
    contract,
    candidate:{edits:Array.from({length:6},(_,index)=>({
      path:index<3?'Game.client.luau':'Game.server.luau',
      find:'local old'+index+'='+index,
      replace:'local next'+index+'='+(index+1)
    }))}
  });
  assert.equal(six.pass,false);
  assert.equal(six.requiredSourceDeltaUnits,7);
  assert.equal(six.sourceDeltaUnits,6);
  assert.equal(six.reason,'INSUFFICIENT_CONNECTED_SOURCE_DELTAS');

  const seven=evaluateStudioQualityCandidateDelta({
    contract,
    candidate:{edits:Array.from({length:7},(_,index)=>({
      path:index<4?'Game.client.luau':'Game.server.luau',
      find:'local old'+index+'='+index,
      replace:'local next'+index+'='+(index+1)
    }))}
  });
  assert.equal(seven.pass,true);
  assert.equal(seven.requiredSourceDeltaUnits,7);
  assert.equal(seven.sourceDeltaUnits,7);
});

test('studio presentation build-up requires at least two real visual source deltas',()=>{
  const contract={
    phase:'BUILD_UP',
    focusPillar:'PRESENTATION',
    realSourceDeltaRequired:true,
    requiredConnectedImprovements:{min:3,max:6}
  };
  const weak=evaluateStudioQualityCandidateDelta({
    contract,
    candidate:{edits:[
      {path:'Game.client.luau',find:'part.Color = Color3.fromRGB(20,20,20)',replace:'part.Color = Color3.fromRGB(70,95,130)'},
      {path:'Game.client.luau',find:'local a=1',replace:'local a=2'},
      {path:'Game.server.luau',find:'local b=1',replace:'local b=2'}
    ]}
  });
  assert.equal(weak.pass,false);
  assert.equal(weak.sourceDeltaUnits,3);
  assert.equal(weak.visualUnits,1);
  assert.equal(weak.requiredVisualUnits,2);
  assert.equal(weak.reason,'INSUFFICIENT_PRESENTATION_DELTAS');

  const strong=evaluateStudioQualityCandidateDelta({
    contract,
    candidate:{edits:[
      {path:'Game.client.luau',find:'part.Color = Color3.fromRGB(20,20,20)',replace:'part.Color = Color3.fromRGB(70,95,130)'},
      {path:'Game.client.luau',find:'camera.FieldOfView = 70',replace:'camera.FieldOfView = 76'},
      {path:'Game.server.luau',find:'local b=1',replace:'local b=2'}
    ]}
  });
  assert.equal(strong.pass,true);
  assert.equal(strong.visualUnits,2);
});

test('studio quality delta failure is retryable source generation work',()=>{
  const error=new Error('STUDIO_QUALITY_DELTA_REQUIRED:BUILD_UP:1/3:VISUAL:0/0:INSUFFICIENT_CONNECTED_SOURCE_DELTAS');
  assert.equal(generationFailureClass(error),'STUDIO_QUALITY_DELTA');
  assert.equal(shouldRetryGenerationError(error),true);
});

test('studio quality delta retry stays compact while requiring the full connected package breadth',()=>{
  const prompt=[
    '[STUDIO_QUALITY_EVOLUTION] cycle=1; phase=BUILD_UP; focus=PRESENTATION',
    'Engine: roblox',
    'Goal: improve the current presentation package without changing gameplay semantics',
    'Allowed edit paths: client/Game.client.luau, shared/VisualStyle.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'local camera = workspace.CurrentCamera',
    'local impact = 1',
    'local motion = 1',
    '=== FILE shared/VisualStyle.luau [EDITABLE] ===',
    'local palette = Color3.fromRGB(20,20,20)',
    'local outline = 1',
    'local lighting = 1',
    '=== FILE server/Unrelated.server.luau [READ-ONLY] ===',
    'UNRELATED_READ_ONLY_CONTEXT_SHOULD_BE_DROPPED'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('STUDIO_QUALITY_DELTA_REQUIRED:BUILD_UP:1/3:VISUAL:1/2:INSUFFICIENT_CONNECTED_SOURCE_DELTAS'),
    responsibleFiles:['client/Game.client.luau','shared/VisualStyle.luau'],
    attempt:3
  });
  assert.match(retry,/STUDIO_QUALITY_EVOLUTION BUILD_UP: return 3-6 connected edits/i);
  assert.match(retry,/at least 3 actual source deltas/i);
  assert.match(retry,/at least 2 edits must change real visual/i);
  assert.doesNotMatch(retry,/exactly one edit/i);
  assert.doesNotMatch(retry,/UNRELATED_READ_ONLY_CONTEXT_SHOULD_BE_DROPPED/);
});

test('studio build-up starts with the same compact package contract instead of a timeout-prone full prompt',()=>{
  const huge='x'.repeat(9000);
  const prompt=[
    '[STUDIO_QUALITY_EVOLUTION] cycle=1; phase=BUILD_UP; focus=PRESENTATION',
    'Engine: roblox',
    'Goal: improve presentation with connected real source changes',
    'Allowed edit paths: client/Game.client.luau, shared/VisualStyle.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    huge,
    'local camera = workspace.CurrentCamera',
    '=== FILE shared/VisualStyle.luau [EDITABLE] ===',
    huge,
    'local palette = Color3.fromRGB(20,20,20)',
    '=== FILE server/ReadOnly.server.luau [READ-ONLY] ===',
    'INITIAL_STUDIO_READ_ONLY_CONTEXT_MUST_DROP'
  ].join('\n');
  const initial=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    responsibleFiles:['client/Game.client.luau','shared/VisualStyle.luau'],
    attempt:1,
    studioInitial:true
  });
  assert.match(initial,/STUDIO QUALITY BUILD-UP: generate the connected implementation package directly/i);
  assert.match(initial,/return 3-6 connected edits/i);
  assert.match(initial,/at least 3 actual source deltas/i);
  assert.match(initial,/at least 2 edits must change real visual/i);
  assert.doesNotMatch(initial,/previous 1-edit micro patch/i);
  assert.doesNotMatch(initial,/INITIAL_STUDIO_READ_ONLY_CONTEXT_MUST_DROP/);
  assert.ok(Buffer.byteLength(initial,'utf8')<Buffer.byteLength(prompt,'utf8'),'initial studio prompt must be compacted before first model call');
});


test('studio edit-match at the base budget gets one exact-anchor recovery attempt without widening scope',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local alpha = 1',
    'local beta = 1',
    'local gamma = 1',
    'return { alpha = alpha, beta = beta, gamma = gamma }'
  ].join('\n')+'\n';
  const workOrder=order({
    target:'roblox',
    root,
    responsibleFiles:[`${root}/${relative}`],
    taskId:'studio-edit-match-credit'
  });
  workOrder.selectedTask={
    id:workOrder.taskId,
    gameId:'demo',
    target:'roblox',
    evidence:['studio-quality-loop:v1'],
    studioQualityEvolution:{
      phase:'BUILD_UP',
      focusPillar:'STABILITY',
      realSourceDeltaRequired:true,
      requiredConnectedImprovements:{min:3,max:6}
    }
  };
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const responseFiles=[];
  for(let i=1;i<=3;i+=1){
    const file=path.join(cwd,`bad-studio-${i}.json`);
    write(file,JSON.stringify({edits:[
      {path:relative,find:'local alpha = 9',replace:'local alpha = 2'},
      {path:relative,find:'local beta = 9',replace:'local beta = 2'},
      {path:relative,find:'local gamma = 9',replace:'local gamma = 2'}
    ]}));
    responseFiles.push(file);
  }
  const good=path.join(cwd,'good-studio.json');
  write(good,JSON.stringify({edits:[
    {path:relative,find:'local alpha = 1',replace:'local alpha = 2'},
    {path:relative,find:'local beta = 1',replace:'local beta = 2'},
    {path:relative,find:'local gamma = 1',replace:'local gamma = 2'}
  ]}));
  responseFiles.push(good);

  const result=await runVibe2SourceWorker({cwd,responseFiles});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.baseAttemptBudget,3);
  assert.equal(result.generation.effectiveAttemptBudget,4);
  assert.deepEqual(result.changedFiles,[relative]);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/local alpha = 2/);
  assert.match(candidate,/local beta = 2/);
  assert.match(candidate,/local gamma = 2/);
});

test('studio holistic quality delta at the base budget gets one causal recovery attempt',async()=>{
  const cwd=tempRoot();
  const root='unity-games/demo';
  const relative='Assets/Scripts/GameCore.cs';
  const source=[
    'class GameCore {',
    '  int alpha = 1;',
    '  int beta = 1;',
    '  int gamma = 1;',
    '}'
  ].join('\n')+'\n';
  const workOrder=order({
    target:'unity',
    root,
    responsibleFiles:[`${root}/${relative}`],
    taskId:'studio-quality-delta-credit'
  });
  workOrder.selectedTask={
    id:workOrder.taskId,
    gameId:'demo',
    target:'unity',
    evidence:['studio-quality-loop:v1','existing-holistic-backfill:v1'],
    studioQualityEvolution:{
      phase:'BUILD_UP',
      focusPillar:'USABILITY',
      existingHolisticBackfillRequired:true,
      realSourceDeltaRequired:true,
      requiredConnectedImprovements:{min:3,max:6}
    }
  };
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));

  const responseFiles=[];
  for(let i=1;i<=3;i+=1){
    const file=path.join(cwd,`weak-studio-${i}.json`);
    write(file,JSON.stringify({edits:[
      {path:relative,find:'int alpha = 1;',replace:'int alpha = 2;'}
    ]}));
    responseFiles.push(file);
  }
  const good=path.join(cwd,'good-studio-connected.json');
  write(good,JSON.stringify({edits:[
    {path:relative,find:'int alpha = 1;',replace:'int alpha = 2;'},
    {path:relative,find:'int beta = 1;',replace:'int beta = 2;'},
    {path:relative,find:'int gamma = 1;',replace:'int gamma = 2;'}
  ]}));
  responseFiles.push(good);

  const result=await runVibe2SourceWorker({cwd,responseFiles});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.baseAttemptBudget,3);
  assert.equal(result.generation.effectiveAttemptBudget,4);
  assert.equal(result.generation.studioCausalRecoveryCreditUsed,true);
  assert.equal(result.codingMethod.semanticDiffEnforcement.studioQualityDelta.pass,true);
  assert.equal(result.codingMethod.semanticDiffEnforcement.studioQualityDelta.sourceDeltaUnits,3);
  assert.deepEqual(result.changedFiles,[relative]);
});

test('repeated identical failure signature escalates to root cause mode instead of counting unrelated failures',()=>{
  const result=classifyVibePatchSaturation({
    responsibleFiles:['web-games/demo/index.html'],
    threshold:3,
    attempts:[
      {status:'FAIL',failureSignature:'same-sync',responsibleFiles:['web-games/demo/index.html']},
      {status:'FAIL',failureSignature:'other-ui',responsibleFiles:['web-games/demo/index.html']},
      {status:'REPAIR_REQUIRED',failureSignature:'same-sync',responsibleFiles:['web-games/demo/index.html']},
      {status:'FAILED',failureSignature:'same-sync',responsibleFiles:['web-games/demo/index.html']}
    ]
  });
  assert.equal(result.saturated,true);
  assert.equal(result.mode,'ROOT_CAUSE_MODE');
  assert.equal(result.repeatedFailureSignature,'same-sync');
  assert.equal(result.repeatCount,3);
  assert.equal(result.sameApproachWithoutNewCausalEvidenceForbidden,true);
  assert.ok(result.actions.includes('COMPARE_LAST_KNOWN_GOOD_FIRST_BROKEN_CURRENT'));
});

test('different failure signatures do not falsely trigger root cause saturation',()=>{
  const result=classifyVibePatchSaturation({
    responsibleFiles:['web-games/demo/index.html'],
    threshold:3,
    attempts:[
      {status:'FAIL',failureSignature:'a',responsibleFiles:['web-games/demo/index.html']},
      {status:'FAIL',failureSignature:'b',responsibleFiles:['web-games/demo/index.html']},
      {status:'FAIL',failureSignature:'c',responsibleFiles:['web-games/demo/index.html']}
    ]
  });
  assert.equal(result.saturated,false);
  assert.equal(result.mode,'FOCUSED_REPAIR');
  assert.equal(result.repeatCount,1);
});

test('JSON source generation uses bounded context and structured output mode',()=>{
  const source=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  assert.match(source,/const MAX_CONTEXT_BYTES=96000;/);
  assert.match(source,/const JSON_CONTEXT_WINDOW=STANDARD_GAME_SOURCE_CONTEXT_WINDOW;/);
  assert.match(source,/const format=completionMode==='JSON_REPLACE_ONLY'[\s\S]*?\(\/\^JSON_\/\.test\(completionMode\)\?'json':null\)/);
  assert.match(source,/const FOCUSED_WEB_REPAIR_CONTEXT_BYTES=48000;/);
  assert.match(source,/const FULL_WEB_CONTEXT_WINDOW=32768;/);
  assert.match(source,/const FULL_WEB_EXPANSION_CONTEXT_WINDOW=32768;/);
  assert.match(source,/const EXTENDED_LOCAL_MODEL_CONTEXT_LIMIT=262144;/);
  assert.match(source,/sourcePromptContextWindow\(attemptPrompt,\{[\s\S]*?model[\s\S]*?\}\);/);
});

test('deterministic diagnostic repair handles interval cleanup without model generation',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const source=['<!doctype html><html><body><script>','const AUDIO={timer:null};',"function start(){ if(AUDIO.timer)return; AUDIO.timer=setInterval(()=>tick(),285); }",'function tick(){}','</script></body></html>'].join('\n');
  write(path.join(sourceRoot,'rpg.html'),source);
  const exploration={editContract:{causalReplay:{required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType:'INTERVAL_CLEANUP_RISK',diagnosticFile:'rpg.html',diagnosticLine:3,diagnosticNeedle:'setInterval(',diagnosticMicroTask:'clear interval lifecycle'}}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot,responsibleFiles:['rpg.html']});
  assert.ok(candidate);
  assert.match(candidate.edits[0].replace,/pagehide/);
  assert.match(candidate.edits[0].replace,/clearInterval\(AUDIO\.timer\)/);
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
});

test('deterministic diagnostic repair makes DOM event binding null-safe',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const unsafe="document.getElementById('play').addEventListener('click',startGame);";
  write(path.join(sourceRoot,'index.html'),'<button id="play">Play</button><script>'+unsafe+'function startGame(){}</script>');
  const exploration={editContract:{causalReplay:{required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType:'DOM_NULL_EVENT_BIND',diagnosticFile:'index.html',diagnosticLine:1,diagnosticNeedle:unsafe}}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot,responsibleFiles:['index.html']});
  assert.ok(candidate);
  assert.match(candidate.edits[0].replace,/\?\.addEventListener/);
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
});

test('deterministic diagnostic repair adds touch-action to the actual interactive rule',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const source='<!doctype html><html><head><style>.scope-action,button{min-height:54px;border:0}</style></head><body><button class="scope-action">Play</button></body></html>';
  write(path.join(sourceRoot,'index.html'),source);
  const exploration={editContract:{causalReplay:{required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType:'TOUCH_ACTION_UNSPECIFIED',diagnosticFile:'index.html',diagnosticLine:1,diagnosticNeedle:'touch-action'}}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot,responsibleFiles:['index.html']});
  assert.ok(candidate);
  assert.match(candidate.edits[0].replace,/touch-action:manipulation/);
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
});

test('internal code repair removes only reproduced consecutive duplicate event handler',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/demo');
  const listener="button.addEventListener('click',startGame);";
  const original=['<html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>',
    '<body><button>Play</button><script>',"const button=document.querySelector('button');",
    listener,listener,'function startGame(){}','</script></body></html>'].join('\n');
  write(path.join(root,'index.html'),original);
  const replay={required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
    diagnosticType:'ADJACENT_DUPLICATE_EVENT_LISTENER',diagnosticFile:'index.html',
    diagnosticLine:5,diagnosticNeedle:listener};
  const exploration={editContract:{causalReplay:replay}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot:root,responsibleFiles:['index.html']});
  assert.ok(candidate);
  assert.equal(candidate.deterministicDiagnosticType,replay.diagnosticType);
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
  const after=original.replace(candidate.edits[0].find,candidate.edits[0].replace);
  assert.equal(after.split(listener).length-1,1);
  assert.ok(after.includes('function startGame(){}'));
  assert.equal(fs.readFileSync(path.join(root,'index.html'),'utf8'),original);
  assert.equal(deterministicDiagnosticCandidate({exploration:{editContract:{causalReplay:{
    ...replay,diagnosticLine:6}}},sourceRoot:root,responsibleFiles:['index.html']}),null);
  assert.equal(deterministicDiagnosticCandidate({exploration,sourceRoot:root,
    responsibleFiles:['other.html']}),null);
});

test('internal code repair inserts one viewport only from current reproduced source',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/demo');
  const original='<!doctype html><html><head><title>Game</title></head><body><button>Play</button></body></html>';
  write(path.join(root,'index.html'),original);
  const exploration={editContract:{causalReplay:{required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
    diagnosticType:'MISSING_VIEWPORT',diagnosticFile:'index.html',diagnosticNeedle:'<head'}}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot:root,responsibleFiles:['index.html']});
  assert.ok(candidate);
  assert.equal(candidate.deterministicDiagnosticType,'MISSING_VIEWPORT');
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
  const after=original.replace(candidate.edits[0].find,candidate.edits[0].replace);
  assert.equal(after.match(/name="viewport"/g).length,1);
  assert.ok(after.includes('<title>Game</title>'));
  write(path.join(root,'index.html'),after);
  assert.equal(deterministicDiagnosticCandidate({exploration,sourceRoot:root,responsibleFiles:['index.html']}),null);
});

test('model-free coding repairs a reproduced querySelector null handler while preserving event action',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/demo');
  const unsafe="document.querySelector('#start').addEventListener('click',startGame);";
  const source=['<!doctype html><html><head><meta name="viewport" content="width=device-width"></head><body>',
    '<button id="start">Play</button><script>',unsafe,'function startGame(){}','</script></body></html>'].join('\n');
  write(path.join(root,'index.html'),source);
  const exploration={editContract:{causalReplay:{required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
    diagnosticType:'DOM_NULL_EVENT_BIND',diagnosticFile:'index.html',diagnosticLine:3,diagnosticNeedle:unsafe}}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot:root,responsibleFiles:['index.html']});
  assert.ok(candidate);
  assert.match(candidate.edits[0].replace,/querySelector\('#start'\)\?\.addEventListener\('click',startGame\)/);
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
  const after=source.replace(candidate.edits[0].find,candidate.edits[0].replace);
  assert.ok(after.includes('function startGame(){}'));
  assert.equal(fs.readFileSync(path.join(root,'index.html'),'utf8'),source);
});

test('source worker wires deterministic diagnostic before model recovery',()=>{
  const source=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  const deterministicAt=source.indexOf('const deterministicDiagnostic=!nativeStudioFirst&&!allowFullRewrite&&verifiedExternalLearningContract.required!==true?deterministicDiagnosticCandidate');
  const modelAt=source.indexOf('generated=await generateCandidateWithRecovery({prompt',deterministicAt);
  const nativeFallbackAt=source.indexOf('if(!nativeStudioFirst&&!generated)tryNativeCandidate();',deterministicAt);
  assert.ok(deterministicAt>0&&nativeFallbackAt>deterministicAt&&modelAt>nativeFallbackAt);
  assert.match(source,/!nativeStudioFirst&&!allowFullRewrite&&verifiedExternalLearningContract\.required!==true\?deterministicDiagnosticCandidate/);
  assert.match(source,/VIBE2_DETERMINISTIC_DIAGNOSTIC_REPAIR=PASS/);
});
test('reproduced interval diagnostic is anchored before incremental QA',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const source=['<!doctype html><html><body><script>','const AUDIO={timer:null};','function start(){ AUDIO.timer=setInterval(()=>tick(),285); }','function tick(){}','</script></body></html>'].join('\n');
  write(path.join(sourceRoot,'rpg.html'),source);
  const exploration={editContract:{causalReplay:{
    required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType:'INTERVAL_CLEANUP_RISK',diagnosticFile:'rpg.html',
    diagnosticLine:3,diagnosticNeedle:'setInterval(',diagnosticMicroTask:'반복 타이머의 실제 clearInterval 해제 경로를 추가한다.'
  }}};
  const spec=diagnosticFocusedReplaceOnlySpec({exploration,sourceRoot,responsibleFiles:['rpg.html']});
  assert.ok(spec);
  assert.equal(spec.path,'rpg.html');
  assert.match(spec.find,/setInterval/);
  const focused=buildDiagnosticFocusedReplaceOnlyPrompt('Goal: [DIAGNOSTIC_BUNDLE] interval cleanup',{exploration,sourceRoot,responsibleFiles:['rpg.html']});
  assert.ok(focused);
  assert.match(focused.prompt,/clearInterval/);
  assert.doesNotMatch(focused.prompt,/COMPLETE_REPLACEMENT_SOURCE_SNIPPET/);
  assert.match(focused.prompt,/exactly one key named "replace"/);
  assert.equal(evaluateDiagnosticPostcondition({candidate:{edits:[{path:'rpg.html',find:spec.find,replace:'function start(){ AUDIO.timer=setInterval(()=>tick(),285); }'}]},exploration}).pass,false);
  const repaired='function stop(){ if(AUDIO.timer){ clearInterval(AUDIO.timer); AUDIO.timer=null; } }\nfunction start(){ stop(); AUDIO.timer=setInterval(()=>tick(),285); }';
  assert.equal(evaluateDiagnosticPostcondition({candidate:{edits:[{path:'rpg.html',find:spec.find,replace:repaired}]},exploration}).pass,true);
});

test('reproduced touch-action diagnostic is anchored to interactive CSS before incremental QA',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const source='<!doctype html><html><head><style>.game{min-height:100vh}.scope-action,button{min-height:54px;border:0}</style></head><body><button class="scope-action">Play</button></body></html>';
  write(path.join(sourceRoot,'index.html'),source);
  const exploration={editContract:{causalReplay:{
    required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType:'TOUCH_ACTION_UNSPECIFIED',diagnosticFile:'index.html',
    diagnosticLine:1,diagnosticNeedle:'touch-action',diagnosticMicroTask:'실제 조작 영역에 모바일 스크롤 충돌을 막는 touch-action 정책을 추가한다.'
  }}};
  const spec=diagnosticFocusedReplaceOnlySpec({exploration,sourceRoot,responsibleFiles:['index.html']});
  assert.ok(spec);
  assert.equal(spec.path,'index.html');
  assert.match(spec.find,/scope-action|button/);
  const focused=buildDiagnosticFocusedReplaceOnlyPrompt('Goal: [WEB_REPAIR] mobile input',{exploration,sourceRoot,responsibleFiles:['index.html']});
  assert.ok(focused);
  assert.match(focused.prompt,/touch-action:/);
  assert.equal(evaluateDiagnosticPostcondition({candidate:{edits:[{path:'index.html',find:spec.find,replace:'.scope-action,button{min-height:54px;border:0}'}]},exploration}).pass,false);
  assert.equal(evaluateDiagnosticPostcondition({candidate:{edits:[{path:'index.html',find:spec.find,replace:'.scope-action,button{min-height:54px;border:0;touch-action:manipulation}'}]},exploration}).pass,true);
});

test('reproduced DOM null event bind must repair the exact unsafe chain before incremental QA',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const unsafe="document.getElementById('play').addEventListener('click',startGame);";
  write(path.join(sourceRoot,'index.html'),'<button id="play">Play</button><script>'+unsafe+'function startGame(){}</script>');
  const exploration={editContract:{causalReplay:{
    required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType:'DOM_NULL_EVENT_BIND',diagnosticFile:'index.html',
    diagnosticLine:1,diagnosticNeedle:unsafe,diagnosticMicroTask:'DOM 이벤트 연결 1곳에 존재 확인을 추가한다.'
  }}};
  const spec=diagnosticFocusedReplaceOnlySpec({exploration,sourceRoot,responsibleFiles:['index.html']});
  assert.ok(spec);
  assert.match(spec.find,/getElementById/);
  const focused=buildDiagnosticFocusedReplaceOnlyPrompt('Goal: [WEB_REPAIR] repair event binding',{exploration,sourceRoot,responsibleFiles:['index.html']});
  assert.match(focused.prompt,/null-safe guard|optional chaining/);
  const unrelated={edits:[{path:'index.html',find:'<button id="play">Play</button>',replace:'<button id="play">Start</button>'}]};
  assert.equal(evaluateDiagnosticPostcondition({candidate:unrelated,exploration}).pass,false);
  const stillUnsafe={edits:[{path:'index.html',find:spec.find,replace:"document.getElementById('play').addEventListener('click',startGame);"}]};
  assert.equal(evaluateDiagnosticPostcondition({candidate:stillUnsafe,exploration}).pass,false);
  const repaired={edits:[{path:'index.html',find:spec.find,replace:"document.getElementById('play')?.addEventListener('click',startGame);"}]};
  const result=evaluateDiagnosticPostcondition({candidate:repaired,exploration});
  assert.equal(result.pass,true);
  assert.equal(result.reason,null);
});

test('missing diagnostic postcondition is a retryable generation failure',()=>{
  const error=new Error('DIAGNOSTIC_POSTCONDITION_MISSING:INTERVAL_CLEANUP_RISK:rpg.html:CLEAR_INTERVAL_LIFECYCLE_MISSING');
  assert.equal(generationFailureClass(error),'DIAGNOSTIC_POSTCONDITION');
  assert.equal(shouldRetryGenerationError(error),true);
  const source=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  assert.match(source,/const diagnosticFocusedReplaceOnly=!allowFullRewrite/);
  assert.match(source,/diagnosticFocusedReplaceOnly\|\|\(focusedFinal/);
});

test('speculative interval diagnostic uses deterministic repair before model retry', async()=>{
  const cwd=tempRoot();
  const bad1=path.join(cwd,'diagnostic-bad-1.json');
  const bad2=path.join(cwd,'diagnostic-bad-2.json');
  const good=path.join(cwd,'diagnostic-good.json');
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/rpg.html'],taskId:'diagnostic-credit'});
  workOrder.goal='[DIAGNOSTIC_BUNDLE] repair interval cleanup';
  workOrder.candidateStrategyRole={variant:'speculative-1',strategy:'DIAGNOSTIC_CAUSAL_REPAIR'};
  workOrder.selectedTask={
    id:'diagnostic-credit',gameId:'demo',target:'web',department:'development',type:'implementation',
    blocker:'runtime-failure',lastOutcome:'FAIL',
    evidence:['diagnostic:INTERVAL_CLEANUP_RISK','diagnostic-key:INTERVAL_CLEANUP_RISK:rpg.html']
  };
  write(path.join(cwd,'web-games/demo/rpg.html'),['<!doctype html><html><body><script>','const AUDIO={timer:null};','function start(){ AUDIO.timer=setInterval(()=>tick(),285); }','function tick(){}','</script></body></html>'].join('\\n'));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(bad1,JSON.stringify({replace:'function start(){ AUDIO.timer=setInterval(()=>tick(),300); }'}));
  write(bad2,JSON.stringify({replace:'function start(){ AUDIO.timer=setInterval(()=>tick(),320); }'}));
  write(good,JSON.stringify({replace:'function stop(){ if(AUDIO.timer){ clearInterval(AUDIO.timer); AUDIO.timer=null; } }\\nfunction start(){ stop(); AUDIO.timer=setInterval(()=>tick(),285); }'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,bad2,good]});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.attemptBudget,2);
  assert.equal(result.generation.deterministicDiagnosticRepair,true);
  assert.equal(result.generation.deterministicDiagnosticType,'INTERVAL_CLEANUP_RISK');
  assert.equal(result.codingMethod.semanticDiffEnforcement.diagnosticPostcondition.pass,true);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/diagnostic-credit/files/rpg.html'),'utf8'),/clearInterval/);
});

test('speculative DOM null diagnostic uses deterministic repair before model retry', async()=>{
  const cwd=tempRoot();
  const bad1=path.join(cwd,'dom-null-bad-1.json');
  const bad2=path.join(cwd,'dom-null-bad-2.json');
  const good=path.join(cwd,'dom-null-good.json');
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'dom-null-diagnostic-credit'});
  workOrder.goal='[DIAGNOSTIC_BUNDLE] repair DOM null event bind';
  workOrder.candidateStrategyRole={variant:'speculative-1',strategy:'DIAGNOSTIC_CAUSAL_REPAIR'};
  workOrder.selectedTask={
    id:'dom-null-diagnostic-credit',gameId:'demo',target:'web',department:'development',type:'implementation',
    blocker:'runtime-failure',lastOutcome:'FAIL',
    evidence:['diagnostic:DOM_NULL_EVENT_BIND','diagnostic-key:DOM_NULL_EVENT_BIND:index.html']
  };
  const unsafe="document.getElementById('play').addEventListener('click',startGame);";
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button><script>'+unsafe+'function startGame(){}</script>');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(bad1,JSON.stringify({replace:unsafe}));
  write(bad2,JSON.stringify({replace:"document.getElementById('play').addEventListener('click',()=>startGame());"}));
  write(good,JSON.stringify({replace:"document.getElementById('play')?.addEventListener('click',startGame);"}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,bad2,good]});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.attemptBudget,2);
  assert.equal(result.generation.deterministicDiagnosticRepair,true);
  assert.equal(result.generation.deterministicDiagnosticType,'DOM_NULL_EVENT_BIND');
  assert.equal(result.codingMethod.semanticDiffEnforcement.diagnosticPostcondition.pass,true);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/dom-null-diagnostic-credit/files/index.html'),'utf8'),/\?\.addEventListener/);
});

test('speculative candidates use a shorter retry budget without lowering primary gates',()=>{
  assert.equal(generationAttemptBudget({allowFullRewrite:false,variant:'primary'}),4);
  assert.equal(generationAttemptBudget({allowFullRewrite:true,variant:'primary'}),4);
  assert.equal(generationAttemptBudget({allowFullRewrite:false,variant:'speculative-1'}),2);
  assert.equal(generationAttemptBudget({allowFullRewrite:true,variant:'speculative-1'}),3);
  assert.equal(generationAttemptBudget({allowFullRewrite:true,variant:'speculative-4'}),3);
});

test('studio quality retries keep package breadth instead of collapsing to one micro edit',()=>{
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Goal: [STUDIO_QUALITY_EVOLUTION] cycle=2; phase=BUILD_UP; focus=PRESENTATION',
    'Allowed edit paths: Game.cs, Visual.cs',
    '=== FILE Game.cs [EDITABLE] ===',
    'void Tick() {}',
    '=== FILE Visual.cs [EDITABLE] ===',
    'void Render() {}'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{error:new Error('malformed candidate'),responsibleFiles:['Game.cs','Visual.cs'],attempt:4});
  assert.doesNotMatch(retry,/FINAL FOCUSED RETRY/);
  assert.doesNotMatch(retry,/exactly one edit/i);
});


test('Unity text source produces isolated candidate without touching source', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1 + 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'] }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'Assets/Player.cs', find: 'return 1 + 1;', replace: 'return 2;' }], newFiles: [] }));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.equal(result.mode, 'candidate-snapshot-only');
  assert.equal(result.candidateManifestPath, '.vibe2/candidates/task-1/manifest.json');
  assert.deepEqual(result.changedFiles, ['Assets/Player.cs']);
  assert.equal(result.exploration.sourceWrite,false);
  assert.ok(result.exploration.reuseKey.length>=16);
  assert.equal(result.roleResults.exploration,'PASS');
  assert.equal(result.codingMethod.version,2);
  assert.equal(result.codingMethod.generationAttempts,1);
  assert.equal(result.codingMethod.generationAttemptBudget,4);
  assert.equal(result.codingMethod.speculativeAttemptBudgetApplied,false);
  assert.equal(result.codingMethod.candidateProducedFirstAttempt,true);
  assert.equal(result.codingMethod.writableScopeExpansionAllowed,false);
  assert.equal(result.codingMethod.learningAuthorityExpanded,false);
  assert.equal(result.developmentAuthority.owner,'VIBE2_VIBE3');
  assert.equal(result.developmentAuthority.provider,'LOCAL_OLLAMA');
  assert.equal(result.developmentAuthority.codexRole,'DISABLED');
  assert.equal(result.developmentAuthority.codexGameSourceWrite,'FORBIDDEN');
  assert.equal(result.developmentAuthority.paidOpenAiApiAllowed,false);
  assert.match(fs.readFileSync(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'utf8'), /1 \+ 1/);
  assert.match(fs.readFileSync(path.join(cwd, '.vibe2/candidates/task-1/files/Assets/Player.cs'), 'utf8'), /return 2/);
});


test('missing edit path is recovered from the unique responsible source match without another model call', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'missing-path.json');
  const root='roblox-games/demo';
  const client='client/Game.client.luau';
  const config='shared/GameConfig.luau';
  const workOrder=order({
    target:'roblox',
    root,
    responsibleFiles:[`${root}/${client}`,`${root}/${config}`],
    taskId:'missing-edit-path-recovery'
  });
  write(path.join(cwd,root,client),'local visualState = 1\nreturn visualState\n');
  write(path.join(cwd,root,config),'local configState = 1\nreturn configState\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({
    edits:[{path:'',find:'local visualState = 1',replace:'local visualState = 2'}],
    newFiles:[]
  }));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.missingPathRecoveries,1);
  assert.equal(result.codingMethod.missingPathRecoveries,1);
  assert.deepEqual(result.changedFiles,[client]);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',client),'utf8'),/visualState = 2/);
  assert.match(fs.readFileSync(path.join(cwd,root,client),'utf8'),/visualState = 1/);
});

test('system architecture worker filters control metadata from source context without widening writes', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  const responsibleFile = 'tools/demo-system.mjs';
  const selectedTask = {
    id: 'SYS-ARCH-context-boundary-v1',
    gameId: '__vibe_system__',
    target: 'system',
    department: 'system-architecture',
    type: 'implementation',
    executionLane: 'RECOVERY_FAST',
    sourceRoot: '.',
    responsibleFiles: [responsibleFile],
    priority: 'high',
    releaseState: 'other',
    status: 'running',
    retryPolicy: 'UNLIMITED_CAUSAL_REPAIR',
    maxRetries: null,
    systemSteward: true,
    goal: 'repair repeated system work-order context path failure',
    evidence: [
      'vibe-self-architecture-evolution',
      'architecture-authority-expansion:NO',
      'architecture-gate-weakening:NO',
      'architecture-system-construction-allowed',
      'architecture-neural-expansion-phase:LAST_STAGE_ONLY',
      'architecture-neural-expansion-mode:EVIDENCE_GATED_SELF_EXPANSION',
      'architecture-neural-expansion-readiness:PENDING',
      'architecture-neural-expansion-allowed:NO'
    ],
    completionCriteria: [
      'STRUCTURAL_CAUSE_VERIFIED',
      'RELATED_REGRESSION_PASS',
      'SECURITY_PASS',
      'BEFORE_AFTER_METRIC_IMPROVED',
      'AUTHORITY_UNCHANGED',
      'GATES_UNCHANGED',
      'NEURAL_EXECUTION_AUTHORITY_UNCHANGED'
    ]
  };
  const workOrder = {
    ...order({ target: 'system', root: '.', responsibleFiles: [responsibleFile], taskId: selectedTask.id }),
    gameId: '__vibe_system__',
    department: 'system-architecture',
    goal: '[VIBE_SELF_ARCHITECTURE_EVOLUTION] inspect work-order context and repair structural routing',
    selectedTask,
    workerPolicy: {
      directMainWrite: false,
      systemArchitectureEvolution: true,
      authorityExpansionAllowed: false,
      gateWeakeningAllowed: false,
      neuralExpansionPhase: 'LAST_STAGE_ONLY',
      neuralExpansionAllowed: false,
      neuralExecutionAuthorityExpansionAllowed: false
    }
  };
  write(path.join(cwd, responsibleFile), 'export const systemValue = 1;\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, JSON.stringify({
    edits: [{ path: responsibleFile, find: 'systemValue = 1', replace: 'systemValue = 2' }],
    newFiles: []
  }));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.deepEqual(result.changedFiles, [responsibleFile]);
  assert.equal(result.developmentAuthority.authorityExpanded, false);
  assert.equal(result.developmentAuthority.gateWeakening, false);
  assert.equal(result.developmentAuthority.neuralExpansionAllowed, false);
  assert.match(fs.readFileSync(path.join(cwd, responsibleFile), 'utf8'), /systemValue = 1/);
  assert.match(fs.readFileSync(path.join(cwd, '.vibe2/candidates/SYS-ARCH-context-boundary-v1/files', responsibleFile), 'utf8'), /systemValue = 2/);
});

test('system architecture completes the missing causal test with pair-focused recovery', async () => {
  const cwd=tempRoot();
  const sourceOnly=path.join(cwd,'source-only.json');
  const testCompletion=path.join(cwd,'test-completion.json');
  const sourceFile='tools/demo-system.mjs';
  const testFile='qa/demo-system.test.mjs';
  const selectedTask={
    id:'SYS-ARCH-causal-pair-v1',gameId:'__vibe_system__',target:'system',department:'system-architecture',type:'implementation',
    executionLane:'RECOVERY_FAST',sourceRoot:'.',responsibleFiles:[sourceFile,testFile],priority:'high',releaseState:'other',status:'running',
    retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,systemSteward:true,goal:'repair structural bottleneck with direct causal proof',
    evidence:['vibe-self-architecture-evolution','architecture-authority-expansion:NO','architecture-gate-weakening:NO','architecture-system-construction-allowed','architecture-neural-expansion-phase:LAST_STAGE_ONLY','architecture-neural-expansion-mode:EVIDENCE_GATED_SELF_EXPANSION','architecture-neural-expansion-readiness:PENDING','architecture-neural-expansion-allowed:NO'],
    completionCriteria:['STRUCTURAL_CAUSE_VERIFIED','RELATED_REGRESSION_PASS','SECURITY_PASS','BEFORE_AFTER_METRIC_IMPROVED','AUTHORITY_UNCHANGED','GATES_UNCHANGED','NEURAL_EXECUTION_AUTHORITY_UNCHANGED']
  };
  const workOrder={
    ...order({target:'system',root:'.',responsibleFiles:[sourceFile,testFile],taskId:selectedTask.id}),
    gameId:'__vibe_system__',department:'system-architecture',goal:'[VIBE_SELF_ARCHITECTURE_EVOLUTION] repair with same-failure regression proof',
    selectedTask,candidateStrategyRole:{variant:'speculative-1',strategy:'CAUSAL_PAIR_REPAIR'},
    workerPolicy:{directMainWrite:false,systemArchitectureEvolution:true,authorityExpansionAllowed:false,gateWeakeningAllowed:false,neuralExpansionPhase:'LAST_STAGE_ONLY',neuralExpansionAllowed:false,neuralExecutionAuthorityExpansionAllowed:false}
  };
  write(path.join(cwd,sourceFile),'export const systemValue = 1;\n');
  write(path.join(cwd,testFile),"import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport {systemValue} from '../tools/demo-system.mjs';\ntest('system value',()=>assert.equal(systemValue,1));\n");
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(sourceOnly,JSON.stringify({edits:[{path:sourceFile,find:'systemValue = 1',replace:'systemValue = 2'}]}));
  write(testCompletion,JSON.stringify({replace:"test('system value',()=>assert.equal(systemValue,2));"}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[sourceOnly,testCompletion]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.baseAttemptBudget,2);
  assert.equal(result.generation.effectiveAttemptBudget,2);
  assert.equal(result.generation.systemAtomicPairCompletion,true);
  assert.deepEqual(result.changedFiles.sort(),[sourceFile,testFile].sort());
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',selectedTask.id,'files',sourceFile),'utf8'),/systemValue = 2/);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',selectedTask.id,'files',testFile),'utf8'),/systemValue,2/);
});

test('system architecture still gets one bounded retry when pair-focused completion is unavailable after edit mismatch', async () => {
  const cwd=tempRoot();
  const bad1=path.join(cwd,'bad1.json');
  const bad2=path.join(cwd,'bad2.json');
  const paired=path.join(cwd,'paired.json');
  const sourceFile='tools/demo-system.mjs';
  const testFile='qa/demo-system.test.mjs';
  const selectedTask={
    id:'SYS-ARCH-edit-match-credit-v1',gameId:'__vibe_system__',target:'system',department:'system-architecture',type:'implementation',
    executionLane:'RECOVERY_FAST',sourceRoot:'.',responsibleFiles:[sourceFile,testFile],priority:'high',releaseState:'other',status:'running',
    retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,systemSteward:true,goal:'repair structural bottleneck with direct causal proof',
    evidence:['vibe-self-architecture-evolution','architecture-authority-expansion:NO','architecture-gate-weakening:NO','architecture-system-construction-allowed','architecture-neural-expansion-phase:LAST_STAGE_ONLY','architecture-neural-expansion-mode:EVIDENCE_GATED_SELF_EXPANSION','architecture-neural-expansion-readiness:PENDING','architecture-neural-expansion-allowed:NO'],
    completionCriteria:['STRUCTURAL_CAUSE_VERIFIED','RELATED_REGRESSION_PASS','SECURITY_PASS','BEFORE_AFTER_METRIC_IMPROVED','AUTHORITY_UNCHANGED','GATES_UNCHANGED','NEURAL_EXECUTION_AUTHORITY_UNCHANGED']
  };
  const workOrder={
    ...order({target:'system',root:'.',responsibleFiles:[sourceFile,testFile],taskId:selectedTask.id}),
    gameId:'__vibe_system__',department:'system-architecture',goal:'[VIBE_SELF_ARCHITECTURE_EVOLUTION] repair edit-match failure with same-failure regression proof',
    selectedTask,candidateStrategyRole:{variant:'speculative-1',strategy:'CAUSAL_PAIR_REPAIR'},
    workerPolicy:{directMainWrite:false,systemArchitectureEvolution:true,authorityExpansionAllowed:false,gateWeakeningAllowed:false,neuralExpansionPhase:'LAST_STAGE_ONLY',neuralExpansionAllowed:false,neuralExecutionAuthorityExpansionAllowed:false}
  };
  write(path.join(cwd,sourceFile),'export const systemValue = 1;\n');
  write(path.join(cwd,testFile),"import test from 'node:test';\nimport assert from 'node:assert/strict';\nimport {systemValue} from '../tools/demo-system.mjs';\ntest('system value',()=>assert.equal(systemValue,1));\n");
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const badCandidate={edits:[{path:sourceFile,find:'systemValue = 9',replace:'systemValue = 2'},{path:testFile,find:'assert.equal(systemValue,9)',replace:'assert.equal(systemValue,2)'}]};
  write(bad1,JSON.stringify(badCandidate));
  write(bad2,JSON.stringify(badCandidate));
  write(paired,JSON.stringify({edits:[{path:sourceFile,find:'systemValue = 1',replace:'systemValue = 2'},{path:testFile,find:'assert.equal(systemValue,1)',replace:'assert.equal(systemValue,2)'}]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,bad2,paired]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.baseAttemptBudget,2);
  assert.equal(result.generation.effectiveAttemptBudget,3);
  assert.deepEqual(result.changedFiles.sort(),[sourceFile,testFile].sort());
});



test('Roblox internal asset handoff rejects config-only candidate without requiring a Studio backfill flag', async()=>{
  const cwd=tempRoot();
  const bad=path.join(cwd,'roblox-studio-config-only.json');
  const good=path.join(cwd,'roblox-studio-visual-owner.json');
  const workOrder=order({
    target:'roblox',
    root:'roblox-games/demo',
    responsibleFiles:['roblox-games/demo/shared/GameConfig.luau','roblox-games/demo/client/Game.client.luau'],
    taskId:'demo-roblox-studio-asset-backfill-v1'
  });
  workOrder.selectedTask={
    id:workOrder.taskId,
    gameId:'demo',
    target:'roblox',
    responsibleFiles:workOrder.source.responsibleFiles
  };
  workOrder.assetProduction={
    baseMaterialLoadout:{
      families:{UI:['FRAME_PANEL','BUTTON_PRIMARY','BAR_HEALTH']},
      robloxSelectionHandoff:{
        handoffRequired:true,
        downstreamApplicationRequired:true,
        bindingVersion:2
      }
    }
  };
  workOrder.goal='일반 Roblox BUILD_UP 소스 코딩에서 선택된 내부 자산을 실제 시각 책임 소스에 적용';
  const configSource='return { GameId = "demo", StudioAssets = { Families = { UI = { "FRAME_PANEL", "BUTTON_PRIMARY", "BAR_HEALTH" } } } }';
  write(path.join(cwd,'roblox-games/demo/shared/GameConfig.luau'),configSource+'\n');
  const clientSource=[
    'local gui = Instance.new("ScreenGui")',
    'local root = Instance.new("Frame")',
    'root.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'root.Parent = gui'
  ].join('\n')+'\n';
  write(path.join(cwd,'roblox-games/demo/client/Game.client.luau'),clientSource);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(bad,JSON.stringify({
    edits:[{path:'shared/GameConfig.luau',find:configSource,replace:configSource.replace('GameId = "demo"','GameId = "demo", Marker = true')}]
  }));
  const bound=[
    'local STUDIO_ASSET_BINDING_VERSION = 2',
    'local studioAssetFamilies = { UI = {"FRAME_PANEL","BUTTON_PRIMARY","BAR_HEALTH"} }',
    'local function studioAssetFamily(family) return studioAssetFamilies[family] or {} end',
    'local STUDIO_ASSET_SELECTION = { UI = studioAssetFamily("UI") }',
    'local STUDIO_ASSET_FAMILY_STATUS = { CHARACTER = "NOT_APPLICABLE", CREATURE = "NOT_APPLICABLE", BUILDING = "NOT_APPLICABLE", ENVIRONMENT = "NOT_APPLICABLE", WEAPON = "NOT_APPLICABLE", SKILL = "NOT_APPLICABLE", MATERIAL = "NOT_APPLICABLE", AUDIO = "NOT_APPLICABLE", VFX = "NOT_APPLICABLE", UI = "APPLIED", MOTION = "NOT_APPLICABLE", PROP = "NOT_APPLICABLE" }',
    'local gui = Instance.new("ScreenGui")',
    'local root = Instance.new("Frame")',
    'local stroke = Instance.new("UIStroke")',
    'root.BackgroundColor3 = Color3.fromRGB(22,34,58)',
    'root:SetAttribute("StudioAssetBindingVersion", STUDIO_ASSET_BINDING_VERSION)',
    'root:SetAttribute("StudioAssetAtoms", table.concat(STUDIO_ASSET_SELECTION.UI, ","))',
    'stroke.Thickness = studioAssetFamily("UI")[1] == "FRAME_PANEL" and 2 or 1',
    'root.Parent = gui'
  ].join('\n');
  write(good,JSON.stringify({
    edits:[{path:'client/Game.client.luau',find:clientSource.trimEnd(),replace:bound}]
  }));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.deepEqual(result.changedFiles,['client/Game.client.luau']);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files/client/Game.client.luau'),'utf8');
  assert.match(candidate,/STUDIO_ASSET_BINDING_VERSION\s*=\s*2/);
  assert.match(candidate,/STUDIO_ASSET_SELECTION\s*=\s*\{/);
  assert.match(candidate,/STUDIO_ASSET_FAMILY_STATUS\s*=\s*\{/);
  assert.match(candidate,/studioAssetFamily\("UI"\)/);
  assert.match(candidate,/StudioAssetAtoms/);
});

test('Roblox handoff repairs a nested server consumer without duplicating existing selection metadata',async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',owner='server/world/Menu.luau';
  const workOrder=order({target:'roblox',root,responsibleFiles:[`${root}/${owner}`],taskId:'server-native-binding'});
  workOrder.assetProduction={baseMaterialLoadout:{families:{UI:['FRAME_PANEL']},
    robloxSelectionHandoff:{handoffRequired:true,downstreamApplicationRequired:true,bindingVersion:2}}};
  const statuses=ROBLOX_INTERNAL_ASSET_FAMILIES.map(family=>`${family} = "${family==='UI'?'APPLIED':'NOT_APPLICABLE'}"`).join(', ');
  write(path.join(cwd,root,'shared/GameConfig.luau'),'return { StudioAssets = { Families = { UI = { "FRAME_PANEL" } } } }');
  write(path.join(cwd,root,owner),[
    'local studioAssetFamilies = { UI = { "FRAME_PANEL" } }',
    'local function studioAssetFamily(family) return studioAssetFamilies[family] or {} end',
    'local STUDIO_ASSET_BINDING_VERSION = 2',
    'local STUDIO_ASSET_SELECTION = { UI = studioAssetFamily("UI") }',
    `local STUDIO_ASSET_FAMILY_STATUS = { ${statuses} }`,
    'local root = Instance.new("Frame")',
    'root.BackgroundColor3 = Color3.new(1,1,1)'
  ].join('\n'));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder));
  const response=path.join(cwd,'native.json');
  write(response,JSON.stringify({edits:[{path:owner,find:'root.BackgroundColor3 = Color3.new(1,1,1)',
    replace:'root.BackgroundColor3 = studioAssetFamily("UI")[1] == "FRAME_PANEL" and Color3.fromRGB(22,34,58) or Color3.new(1,1,1)'}]}));
  const result=await runVibe2SourceWorker({cwd,responseFile:response});
  assert.deepEqual(result.changedFiles,[owner]);
  assert.equal(result.generation.attempts,1);
});

test('Roblox internal asset handoff automatically expands general BUILD_UP responsibility to an existing visual owner',()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  write(path.join(cwd,root,'server/Game.server.luau'),'return true\n');
  write(path.join(cwd,root,'client/Game.client.luau'),'local gui = Instance.new("ScreenGui")\n');
  const files=expandPresentationResponsibleFiles({
    task:{sourceRoot:root,responsibleFiles:[root+'/server/Game.server.luau']},
    target:'roblox',
    repoRoot:cwd,
    fallbackRoot:root,
    assetProduction:{
      baseMaterialLoadout:{
        robloxSelectionHandoff:{
          handoffRequired:true,
          downstreamApplicationRequired:true
        }
      }
    }
  });
  assert.ok(files.includes(root+'/client/Game.client.luau'));
  assert.ok(files.includes(root+'/server/Game.server.luau'));
});

test('unappliable edit is retried inside generation before candidate write', async () => {
  const cwd = tempRoot();
  const bad = path.join(cwd, 'bad-edit.json');
  const good = path.join(cwd, 'good-edit.json');
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'], taskId: 'edit-preflight-retry' }), null, 2));
  write(bad, JSON.stringify({ edits: [{ path: 'Assets/Player.cs', find: 'return 9;', replace: 'return 2;' }], newFiles: [] }));
  write(good, JSON.stringify({ replace: 'class Player { int Speed() { return 2; } }' }));
  const result = await runVibe2SourceWorker({ cwd, responseFiles: [bad, good] });
  assert.equal(result.generation.attempts, 2);
  assert.equal(result.generation.recoveryUsed, true);
  assert.deepEqual(result.changedFiles, ['Assets/Player.cs']);
  assert.match(fs.readFileSync(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'utf8'), /return 1/);
  assert.match(fs.readFileSync(path.join(cwd, '.vibe2/candidates/edit-preflight-retry/files/Assets/Player.cs'), 'utf8'), /return 2/);
});

test('speculative focused repair gets one bounded retry after focused no-op at the base budget edge', async () => {
  const cwd=tempRoot();
  const badEdit=path.join(cwd,'spec-bad-edit.json');
  const focusedNoOp=path.join(cwd,'spec-focused-noop.json');
  const focused=path.join(cwd,'spec-focused.json');
  const workOrder=order({responsibleFiles:['unity-games/demo/Assets/Player.cs'],taskId:'spec-focused-credit'});
  workOrder.candidateStrategyRole={variant:'speculative-1',strategy:'BOUNDED_REPAIR'};
  write(path.join(cwd,'unity-games/demo/Assets/Player.cs'),'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(badEdit,JSON.stringify({edits:[{path:'Assets/Player.cs',find:'return 9;',replace:'return 2;'}],newFiles:[]}));
  write(focusedNoOp,JSON.stringify({replace:'class Player { int Speed() { return 1; } }'}));
  write(focused,JSON.stringify({replace:'class Player { int Speed() { return 2; } }'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[badEdit,focusedNoOp,focused]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.baseAttemptBudget,2);
  assert.equal(result.generation.effectiveAttemptBudget,3);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.deepEqual(result.changedFiles,['Assets/Player.cs']);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/spec-focused-credit/files/Assets/Player.cs'),'utf8'),/return 2/);
});

test('primary focused Roblox repair uses the existing fourth attempt after repeated no-op replacements', async () => {
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const badEdit=path.join(cwd,'primary-bad-edit.json');
  const noOp2=path.join(cwd,'primary-noop-2.json');
  const noOp3=path.join(cwd,'primary-noop-3.json');
  const good4=path.join(cwd,'primary-good-4.json');
  const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'primary-focused-fourth-attempt'});
  workOrder.goal='[POST_RELEASE_FOCUSED_DEVELOPMENT] improve the existing Roblox source without changing authority';
  write(path.join(cwd,root,relative),'local score = 0\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(badEdit,JSON.stringify({edits:[{path:relative,find:'local score = 9',replace:'local score = 1'}]}));
  write(noOp2,JSON.stringify({replace:'local score = 0'}));
  write(noOp3,JSON.stringify({replace:'local score = 0'}));
  write(good4,JSON.stringify({replace:'local score = 1'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[badEdit,noOp2,noOp3,good4]});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.baseAttemptBudget,4);
  assert.equal(result.generation.effectiveAttemptBudget,4);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.deepEqual(result.changedFiles,[relative]);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/primary-focused-fourth-attempt/files',relative),'utf8'),/local score = 1/);
});

test('focused replace recovery budget matches the raised shared source contract',()=>{
  const source=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  const focusedPredict=Number(source.match(/const JSON_FOCUSED_REPLACE_MAX_PREDICT=(\d+);/)?.[1]||0);
  assert.equal(focusedPredict,384);
  assert.match(source,/const STANDARD_GAME_SOURCE_CONTEXT_WINDOW=32768;/);
  assert.match(source,/const JSON_FOCUSED_REPLACE_TIMEOUT_MS=DEFAULT_TIMEOUT_MS;/);
  assert.match(source,/const JSON_FOCUSED_REPLACE_CONTEXT_WINDOW=STANDARD_GAME_SOURCE_CONTEXT_WINDOW;/);
});

test('focused Web repair malformed output fast-escalates to focused replace on the next attempt', async () => {
  const cwd = tempRoot();
  const malformed = path.join(cwd, 'malformed.txt');
  const focused = path.join(cwd, 'focused.json');
  const workOrder = order({
    target: 'web',
    root: 'web-games/demo',
    responsibleFiles: ['web-games/demo/index.html'],
    taskId: 'malformed-fast-escalation'
  });
  workOrder.goal = '[WEB_REPAIR] 기존 플레이 버튼 동작을 직접 보강';
  write(path.join(cwd, 'web-games/demo/index.html'), '<!doctype html><html><body>\n<button id="play">Play</button>\n<script>let started=false;</script>\n</body></html>\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(malformed, 'not-json');
  write(focused, JSON.stringify({ replace: '<button id="play">Continue</button>' }));
  const result = await runVibe2SourceWorker({ cwd, responseFiles: [malformed, focused] });
  assert.equal(result.generation.attempts, 2);
  assert.equal(result.generation.recoveryUsed, true);
  assert.equal(result.generation.focusedWebRepair, true);
  assert.equal(result.generation.focusedReplaceOnly, true);
  assert.equal(result.generation.malformedFastEscalation, true);
  assert.equal(result.codingMethod.malformedFastEscalation, true);
  assert.deepEqual(result.changedFiles, ['index.html']);
  assert.match(fs.readFileSync(path.join(cwd, '.vibe2/candidates/malformed-fast-escalation/files/index.html'), 'utf8'), /Continue/);
});

test('exact edit dry run validates sequential applicability without mutating source', () => {
  const cwd = tempRoot();
  const source = path.join(cwd, 'Player.cs');
  write(source, 'class Player {\n  int Speed() {\n    return 1;\n  }\n}\n');
  const changed = applyExactEdits(cwd, [
    { path: 'Player.cs', find: 'int Speed() {\n  return 1;\n}', replace: 'int Speed() {\n    return 2;\n}' },
    { path: 'Player.cs', find: 'return 2;', replace: 'return 3;' }
  ], { dryRun: true });
  assert.deepEqual(changed, ['Player.cs']);
  assert.match(fs.readFileSync(source, 'utf8'), /return 1;/);
  assert.doesNotMatch(fs.readFileSync(source, 'utf8'), /return 3;/);
});

test('exact edit preserves the original EOF shape instead of introducing a git diff blank-line failure',()=>{
  const cwd=tempRoot();
  const withEol=path.join(cwd,'GameConfig.luau');
  write(withEol,'return {\n  Value = 1\n}\n');
  applyExactEdits(cwd,[{
    path:'GameConfig.luau',
    find:'return {\n  Value = 1\n}\n',
    replace:'return {\n  Value = 2\n}\n\n'
  }]);
  assert.equal(fs.readFileSync(withEol,'utf8'),'return {\n  Value = 2\n}\n');

  const withoutEol=path.join(cwd,'NoEol.luau');
  write(withoutEol,'return { Value = 1 }');
  applyExactEdits(cwd,[{
    path:'NoEol.luau',
    find:'return { Value = 1 }',
    replace:'return { Value = 2 }\n'
  }]);
  assert.equal(fs.readFileSync(withoutEol,'utf8'),'return { Value = 2 }');
});

// 소스 변환 · 뒤쪽 실패는 원본을 보존하고 자산 검사와 실제 적용은 같은 바이트를 만든다.
test('exact edit validates the entire batch before writing any file or document',()=>{
  const cwd=tempRoot();
  const originals=new Map([['first.js','const value = 1;\n'],['second.js','const next = 2;\n']]);
  for(const [file,source] of originals)write(path.join(cwd,file),source);
  const edits=[
    {path:'first.js',find:'value = 1',replace:'value = 3'},
    {path:'second.js',find:'missing = 2',replace:'next = 4'}
  ];
  assert.throws(()=>applyExactEdits(cwd,edits),/edit find 불일치/);
  for(const [file,source] of originals)assert.equal(fs.readFileSync(path.join(cwd,file),'utf8'),source);
  const documents=new Map(originals);
  assert.throws(()=>applyExactEdits('',edits,{documents}),/edit find 불일치/);
  assert.deepEqual(documents,originals);
});

test('asset inspection and exact writes share trimmed anchors sequential edits and literal dollar handling',()=>{
  const cwd=tempRoot(),source='function draw(){\r\n  const label = "before";\r\n}\r\n';
  write(path.join(cwd,'game.js'),source);
  const documents=new Map([['game.js',source]]);
  const edits=[
    {path:'game.js',find:'function draw(){\nconst label = "before";\n}',replace:'function draw(){\n const label = "$& $$ $1";\n}'},
    {path:'game.js',find:'$& $$ $1',replace:'$& $$ $1 literal'}
  ];
  applyExactEdits('',edits,{documents,dryRun:true});
  assert.equal(documents.get('game.js'),source);
  applyExactEdits('',edits,{documents});
  applyExactEdits(cwd,edits);
  assert.equal(documents.get('game.js'),fs.readFileSync(path.join(cwd,'game.js'),'utf8'));
  assert.match(documents.get('game.js'),/\$& \$\$ \$1 literal/);
});

test('dynamic binding evaluates the normalized candidate and reports missing consumption as repair',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/demo');
  const source='<script>\r\nfunction draw(){\r\n  const atoms=internalAssetFamily("UI");\r\n  menu.classList.add(atoms[0]);\r\n}\r\n</script>\r\n';
  write(path.join(root,'index.html'),source);
  const candidate={edits:[{path:'index.html',find:'function draw(){\nconst atoms=internalAssetFamily("UI");\nmenu.classList.add(atoms[0]);\n}',replace:'function draw(){\nconst atoms=internalAssetFamily("UI");\nconsole.log(atoms[0]);\n}'}]};
  const bindingPlan={required:true};
  const inspected=evaluateAllGameDynamicAssetBindingCandidate({sourceRoot:root,target:'web',bindingPlan,candidate});
  assert.equal(inspected.pass,false);
  assert.equal(inspected.familyResults.find(row=>row.family==='UI').status,'ASSET_REPAIR_REQUIRED');
  applyExactEdits(root,candidate.edits);
  const applied=evaluateAllGameDynamicAssetBindingCandidate({sourceRoot:root,target:'web',bindingPlan});
  assert.deepEqual(inspected.blockers,applied.blockers);
  assert.throws(()=>evaluateAllGameDynamicAssetBindingCandidate({sourceRoot:root,target:'web',bindingPlan,candidate}),/edit find 불일치/);
});

test('candidate manifest persists design intelligence requirements and starts evidence unverified', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  const workOrder = order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'], taskId: 'design-contract' });
  workOrder.unifiedLearning = {
    failureFingerprint:'unity|EDIT_MATCH|DEBUGGING',
    failureLocalMemory:[{id:'verified-edit-match',verified:true,reusable:true,failureCause:'edit match not found',reusablePatterns:['trace exact responsible symbol before edit'],avoidPatterns:['do not widen writable scope']}]
  };
  workOrder.designIntelligence = {
    version: 1,
    required: true,
    pipeline: ['DESIGNER', 'CONSTRAINT_ENGINE', 'IMPLEMENTATION', 'AUTO_PLAYER', 'TELEMETRY', 'DESIGN_REVIEW', 'EXPERIENCE_MEMORY'],
    implementationGate: { allowed: true, blockers: [] },
    authorityExpanded: false
  };
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'Assets/Player.cs', find: 'return 1;', replace: 'return 2;' }], newFiles: [] }));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  const persisted = JSON.parse(fs.readFileSync(path.join(cwd, '.vibe2/candidates/design-contract/manifest.json'), 'utf8'));
  assert.equal(result.version, 7);
  assert.equal(result.designIntelligence.required, true);
  assert.equal(result.designIntelligence.implementationGate.allowed, true);
  assert.equal(result.designIntelligence.authorityExpanded, false);
  assert.equal(result.designIntelligence.evidenceRequirements.autoPlayer, 'verified-runtime-play-evidence-required');
  assert.deepEqual(result.designIntelligence.pipeline, workOrder.designIntelligence.pipeline);
  assert.equal(persisted.exploration.sourceWrite,false);
  assert.equal(persisted.codingMethod.version,2);
  assert.equal(persisted.codingMethod.strategy,result.exploration.editContract.strategyHint);
  assert.equal(persisted.codingMethod.semanticDiffBudget.unrelatedSystemMutationForbidden,true);
  assert.equal(persisted.codingMethod.failureFingerprint,'unity|EDIT_MATCH|DEBUGGING');
  assert.equal(persisted.codingMethod.patchRecipeMode,'VERIFIED_FAILURE_LOCAL_RECIPE');
  assert.equal(persisted.codingMethod.verifiedFailureLocalMemoryCount,1);
  assert.deepEqual(persisted.codingMethod.verifiedFailureLocalMemoryIds,['verified-edit-match']);
  assert.equal(persisted.roleResults.implementation,'PASS');
  for (const key of ['autoPlayer', 'telemetry', 'designReview', 'qa']) {
    assert.equal(result.designEvidence[key].verified, false);
    assert.equal(result.designEvidence[key].status, 'WAITING_EVIDENCE');
    assert.equal(persisted.designEvidence[key].verified, false);
  }
});

test('Unity candidate manifest distinguishes WebGL and native execution surfaces', async () => {
  for (const [firstStageUnityWeb, expected] of [[true, 'UNITY_WEB'], [false, 'UNITY_NATIVE']]) {
    const cwd=tempRoot();
    const relative='Assets/Player.cs';
    const responseFile=path.join(cwd, firstStageUnityWeb?'unity-web.json':'unity-native.json');
    const workOrder=order({
      target:'unity',
      root:'unity-games/demo',
      responsibleFiles:[`unity-games/demo/${relative}`],
      taskId:firstStageUnityWeb?'unity-web-surface':'unity-native-surface'
    });
    workOrder.selectedTask={id:workOrder.taskId,gameId:'demo',target:'unity',firstStageUnityWeb};
    write(path.join(cwd,'unity-games/demo',relative),'class Player { int Speed() { return 1; } }\n');
    write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
    write(responseFile,JSON.stringify({edits:[{path:relative,find:'return 1;',replace:'return 2;'}],newFiles:[]}));
    const result=await runVibe2SourceWorker({cwd,responseFile});
    assert.equal(result.executionSurface,expected);
    const persisted=JSON.parse(fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'manifest.json'),'utf8'));
    assert.equal(persisted.executionSurface,expected);
  }
});

test('Codex game source write override is rejected before generation', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  const previous = process.env.VIBE2_CODEX_GAME_SOURCE_WRITE;
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'], taskId: 'codex-authority-reject' }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'Assets/Player.cs', find: 'return 1;', replace: 'return 2;' }], newFiles: [] }));
  process.env.VIBE2_CODEX_GAME_SOURCE_WRITE = 'ALLOWED';
  try {
    await assert.rejects(runVibe2SourceWorker({ cwd, responseFile }), /CODEX_GAME_SOURCE_WRITE_FORBIDDEN/);
  } finally {
    if (previous === undefined) delete process.env.VIBE2_CODEX_GAME_SOURCE_WRITE;
    else process.env.VIBE2_CODEX_GAME_SOURCE_WRITE = previous;
  }
});

test('central owner Codex no-use contract keeps canonical Vibe and deterministic alternatives',()=>{
  const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const architecture=JSON.parse(fs.readFileSync('company-learning/company-architecture-map.json','utf8'));
  const workflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
  const contract=policy.developmentLifecycleMachine.developmentToolAuthority;
  assert.equal(contract.codex.role,'DISABLED');
  assert.deepEqual(contract.codex.allowedScopes,[]);
  assert.equal(contract.codex.allUseForbidden,true);
  assert.equal(contract.codex.gameSourceWriteAllowed,false);
  assert.equal(contract.codex.unattendedGitHubActionsGameSourceUse,false);
  assert.equal(contract.gameSourceGenerationProvider,'LOCAL_OLLAMA');
  assert.equal(contract.gameSourceWritePolicy.allowedWorker,'tools/vibe2-source-worker.mjs');
  assert.equal(contract.enforcement.requiredEnvironment.VIBE2_CODEX_ROLE,'DISABLED');
  assert.equal(contract.enforcement.requiredEnvironment.VIBE2_CODEX_GAME_SOURCE_WRITE,'FORBIDDEN');
  assert.equal(architecture.workerRoles.CODEX,'DISABLED');
  assert.ok(architecture.forbidden.includes('CODEX_ANY_SCOPE'));
  assert.equal(architecture.workerRoles.VIBE2_VIBE3,'GAME_SOURCE_IMPLEMENTATION_OWNER');
  assert.match(workflow,/VIBE2_GAME_SOURCE_PROVIDER: LOCAL_OLLAMA/);
  assert.match(workflow,/VIBE2_ROBLOX_DETERMINISTIC_SOURCE: 'true'/);
  assert.ok(workflow.includes('test "$VIBE2_CODEX_ROLE" = "DISABLED"'));
  assert.ok(workflow.includes('VIBE2_CODEX_ROLE: DISABLED'));
  assert.ok(workflow.includes('test "$VIBE2_CODEX_ROLE" = "DISABLED"'));
  assert.ok(workflow.includes('CODEX_USE_FORBIDDEN=$VIBE2_CODEX_ROLE'));
  assert.ok(!workflow.includes('VIBE2_CODEX_ROLE: SYSTEM_TOOLING_CI_TEST_INFRA_ONLY'));
  assert.equal(policy.finalDevelopmentLock.sequenceLock.status,'LOCKED');
  assert.equal(policy.finalDevelopmentLock.sequenceLock.candidateOrderMustRemain.at(-1),'INTERNAL_PLATFORM_RELEASE');
  assert.equal(policy.finalDevelopmentLock.sequenceLock.evolutionLoopOrderMustRemain[0],'GAME_SOURCE_MUTATION');
});

test('Codex tool role is disabled even for previous CI tooling scope and local Ollama remains sole model provider', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'model.json');
  const previousRole=process.env.VIBE2_CODEX_ROLE;
  const previousProvider=process.env.VIBE2_GAME_SOURCE_PROVIDER;
  write(path.join(cwd,'unity-games/demo/Assets/Player.cs'),'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    responsibleFiles:['unity-games/demo/Assets/Player.cs'],taskId:'codex-role-disabled'
  }),null,2));
  write(responseFile,JSON.stringify({edits:[{path:'Assets/Player.cs',find:'return 1;',replace:'return 2;'}],newFiles:[]}));
  try{
    process.env.VIBE2_GAME_SOURCE_PROVIDER='LOCAL_OLLAMA';
    process.env.VIBE2_CODEX_ROLE='SYSTEM_TOOLING_CI_TEST_INFRA_ONLY';
    await assert.rejects(runVibe2SourceWorker({cwd,responseFile}),/CODEX_USE_FORBIDDEN/);
    process.env.VIBE2_CODEX_ROLE='ENABLED';
    await assert.rejects(runVibe2SourceWorker({cwd,responseFile}),/CODEX_USE_FORBIDDEN/);
    process.env.VIBE2_CODEX_ROLE='DISABLED';
    process.env.VIBE2_GAME_SOURCE_PROVIDER='CODEX';
    await assert.rejects(runVibe2SourceWorker({cwd,responseFile}),/GAME_SOURCE_PROVIDER_INVALID/);
    process.env.VIBE2_GAME_SOURCE_PROVIDER='LOCAL_OLLAMA';
    const result=await runVibe2SourceWorker({cwd,responseFile});
    assert.equal(result.developmentAuthority.codexRole,'DISABLED');
    assert.equal(result.developmentAuthority.provider,'LOCAL_OLLAMA');
    assert.equal(result.developmentAuthority.codexGameSourceWrite,'FORBIDDEN');
  }finally{
    if(previousRole===undefined)delete process.env.VIBE2_CODEX_ROLE;
    else process.env.VIBE2_CODEX_ROLE=previousRole;
    if(previousProvider===undefined)delete process.env.VIBE2_GAME_SOURCE_PROVIDER;
    else process.env.VIBE2_GAME_SOURCE_PROVIDER=previousProvider;
  }
});

test('single responsible file safely remaps model placeholder path', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'] }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'relative/to/source/root', find: 'return 1;', replace: 'return 2;' }], newFiles: [] }));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.deepEqual(result.changedFiles, ['Assets/Player.cs']);
});

test('responsible file boundary rejects unrelated model path', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player {}\n');
  write(path.join(cwd, 'unity-games/demo/Assets/Enemy.cs'), 'class Enemy {}\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'] }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'Assets/Enemy.cs', find: 'class Enemy {}', replace: 'class Enemy { int x; }' }], newFiles: [] }));
  await assert.rejects(runVibe2SourceWorker({ cwd, responseFile }), /책임 파일 범위 밖 수정 금지/);
});

test('Unity bootstrap validates against canonical scaffold when the project root exists but responsible files do not', async()=>{
  const cwd=tempRoot();
  const root='unity-games/partial-unity';
  const core='Assets/Scripts/GameCore.cs';
  const runtime='Assets/Scripts/RuntimeBootstrap.cs';
  write(path.join(cwd,root,'Packages/manifest.json'),'{"dependencies":{}}\n');
  const workOrder=order({
    target:'unity',
    root,
    responsibleFiles:[root+'/'+core,root+'/'+runtime],
    taskId:'unity-partial-root-bootstrap'
  });
  workOrder.gameId='partial-unity';
  workOrder.selectedTask={evidence:['source-root-bootstrap-required','unity-web-source-root-bootstrap-required']};
  workOrder.workerPolicy={directMainWrite:false,sourceRootBootstrapAllowed:true};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const responseFile=path.join(cwd,'pair.json');
  write(responseFile,JSON.stringify({edits:[
    {path:core,find:'// Vibe가 승인 설계의 실제 상태/규칙/세이브 책임으로 교체한다.',replace:'        public int RuntimeState = 1;'},
    {path:runtime,find:'            var go = new GameObject("RuntimeBootstrap");',replace:'            var go = new GameObject("RuntimeBootstrap");\n            go.AddComponent<GameCore>();'}
  ],newFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.sourceRootBootstrap,true);
  assert.equal(result.generation.attempts,1);
  assert.equal(fs.existsSync(path.join(cwd,root,core)),false);
  assert.equal(fs.existsSync(path.join(cwd,root,runtime)),false);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',core),'utf8'),/RuntimeState = 1/);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',runtime),'utf8'),/AddComponent<GameCore>/);
});

test('Unity bootstrap pair recovery preserves the exact counterpart and completes the missing file atomically', async()=>{
  const cwd=tempRoot();
  const root='unity-games/missing-unity';
  const gameCore='Assets/Scripts/GameCore.cs';
  const runtimeBootstrap='Assets/Scripts/RuntimeBootstrap.cs';
  const bad=path.join(cwd,'unity-bootstrap-one-file.json');
  const good=path.join(cwd,'unity-bootstrap-pair.json');
  const workOrder=order({
    target:'unity',
    root,
    responsibleFiles:[`${root}/${gameCore}`,`${root}/${runtimeBootstrap}`],
    taskId:'unity-bootstrap-pair-retry'
  });
  workOrder.gameId='missing-unity';
  workOrder.selectedTask={evidence:['source-root-bootstrap-required','unity-web-source-root-bootstrap-required']};
  workOrder.workerPolicy={directMainWrite:false,sourceRootBootstrapAllowed:true};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const gameFind='// Vibe가 승인 설계의 실제 상태/규칙/세이브 책임으로 교체한다.';
  write(bad,JSON.stringify({edits:[{path:gameCore,find:gameFind,replace:'public int RuntimeState = 1;'}],newFiles:[]}));
  write(good,JSON.stringify({replace:'            var go = new GameObject("RuntimeBootstrap");\n            go.AddComponent<GameCore>();'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(generationFailureClass(new Error('UNITY_WEB_BOOTSTRAP_GAME_SOURCE_PAIR_REQUIRED:Assets/Scripts/RuntimeBootstrap.cs')),'UNITY_BOOTSTRAP_PAIR');
  assert.equal(result.sourceRootBootstrap,true);
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.systemAtomicPairCompletion,true);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',gameCore),'utf8'),/RuntimeState = 1/);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',runtimeBootstrap),'utf8'),/go\.AddComponent<GameCore>\(\)/);
});

test('Unity bootstrap pair contract keeps timeout recovery multi-file',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/const zeroOutputTimeoutRecovery=!allowFullRewrite\n\s+&&!multiFilePairRequired/);
  assert.match(source,/focusedFinal=!allowFullRewrite&&!multiFilePairRequired/);
  assert.match(source,/multiFilePairRequired:bootstrap&&target==='unity'/);
  assert.match(source,/VIBE2_UNITY_BOOTSTRAP_PAIR_RECOVERY_RETRY/);
  const retry=buildGenerationRetryPrompt([
    'Engine: unity',
    'Goal: bootstrap real Unity Web gameplay',
    'Allowed edit paths: Assets/Scripts/GameCore.cs, Assets/Scripts/RuntimeBootstrap.cs',
    'UNITY WEB BOOTSTRAP: You MUST edit BOTH Assets/Scripts/GameCore.cs and Assets/Scripts/RuntimeBootstrap.cs.',
    '=== FILE Assets/Scripts/GameCore.cs [EDITABLE] ===',
    'class GameCore {}',
    '=== FILE Assets/Scripts/RuntimeBootstrap.cs [EDITABLE] ===',
    'class RuntimeBootstrap {}'
  ].join('\n'),{
    error:new Error('UNITY_WEB_BOOTSTRAP_GAME_SOURCE_PAIR_REQUIRED:Assets/Scripts/RuntimeBootstrap.cs'),
    responsibleFiles:['Assets/Scripts/GameCore.cs','Assets/Scripts/RuntimeBootstrap.cs'],
    attempt:2,
    multiFilePairRequired:true
  });
  assert.match(retry,/at least one (?:exact|real source-changing) edit for EACH Allowed edit path/i);
  assert.match(retry,/one for Assets\/Scripts\/GameCore\.cs and one for Assets\/Scripts\/RuntimeBootstrap\.cs in the same candidate/i);
  assert.doesNotMatch(retry,/exactly one edit/i);
});

test('approved missing Web root produces isolated index.html bootstrap candidate without touching source', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'bootstrap.html');
  const workOrder=order({target:'web',root:'web-games/missing-web',responsibleFiles:['web-games/missing-web/index.html'],taskId:'missing-web-bootstrap'});
  workOrder.gameId='missing-web';
  workOrder.goal='FULL_WEB_GAME_REBUILD SOURCE_ROOT_BOOTSTRAP_ALLOWED';
  workOrder.selectedTask={evidence:['source-root-bootstrap-required','existing-web-source:MISSING']};
  workOrder.workerPolicy={directMainWrite:false,sourceRootBootstrapAllowed:true,fullFileRewriteAllowed:true};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const body='let frame=0;'+ 'frame+=1;'.repeat(1500);
  const replacement=`<!doctype html><html><body><canvas id="game"></canvas><script>${body}</script></body></html>`;
  write(responseFile,replacement);
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.sourceRootBootstrap,true);
  assert.equal(result.fullFileRewriteAllowed,true);
  assert.deepEqual(result.changedFiles,['index.html']);
  assert.equal(fs.existsSync(path.join(cwd,'web-games/missing-web')),false);
  assert.equal(fs.readFileSync(path.join(cwd,'.vibe2/candidates/missing-web-bootstrap/files/index.html'),'utf8').trim(),replacement);
});

test('missing Web root without bootstrap authority remains rejected', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'unused.html');
  const workOrder=order({target:'web',root:'web-games/missing-web',responsibleFiles:['web-games/missing-web/index.html'],taskId:'missing-web-denied'});
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,'<!doctype html><html><body>unused</body></html>');
  await assert.rejects(runVibe2SourceWorker({cwd,responseFile}),/source root 없음/);
});

test('existing web game text maintenance is allowed', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'web-games/demo/index.html'), '<button>old</button>\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({
    target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-maintenance'
  }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'index.html', find: '>old<', replace: '>new<' }], newFiles: [] }));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.equal(result.target, 'web');
  assert.deepEqual(result.changedFiles, ['index.html']);
});

test('existing Web assessment overrides stale full-rebuild flags when KEEP_AND_CONTINUE is selected', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-keep-existing' });
  workOrder.goal = 'FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed = true;
  workOrder.evidence = ['web-strict-score:84'];
  const source = `<!doctype html><html><body><button id="play">Play</button><script>
  let hp=10,wave=2,gold=30,playerX=1,playerY=1,enemy={hp:3};
  addEventListener('touchstart',()=>{enemy.hp-=1}); function update(){requestAnimationFrame(update)}update();
  function restart(){wave=1} const victory='victory',defeat='defeat'; localStorage.setItem('save','1'); new AudioContext();
  </script></body></html>`;
  write(path.join(cwd, 'web-games/demo/index.html'), source);
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, JSON.stringify({edits:[{path:'index.html',find:'<button id="play">Play</button>',replace:'<button id="play">Continue</button>'}],newFiles:[],replaceFiles:[]}));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.notEqual(result.exploration.existingWebAssessment.strategy,'FULL_REBUILD');
  assert.equal(result.fullFileRewriteAllowed,false);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('exploration FULL_REBUILD strategy can authorize full web rewrite without planner pre-deciding rebuild', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.txt');
  const replacement = `<!doctype html><html><body><canvas id="game"></canvas><script>${'let frame=0;frame+=1;'.repeat(650)}</script></body></html>`;
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-assessed-rebuild' });
  workOrder.goal = 'EXISTING_WEB_ASSESS_AND_IMPLEMENT';
  write(path.join(cwd, 'web-games/demo/index.html'), '<!doctype html><html><body><h1>검증 패널</h1><button data-session-stage="1">다음</button></body></html>\n');
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, ['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:assessment rebuild','EXPECTED_EFFECT:playable game','TEST:gameplay','---VIBE2_FILE_CONTENT---',replacement,'---VIBE2_FILE_END---'].join('\n'));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.equal(result.fullFileRewriteAllowed, true);
  assert.equal(result.exploration.existingWebAssessment.strategy,'FULL_REBUILD');
});

test('full web rebuild recovers complete direct HTML when the model omits the envelope', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.html');
  const replacement = `<!doctype html><html><body><canvas id="game"></canvas><script>${'let frame=0;frame+=1;'.repeat(650)}</script></body></html>`;
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-direct-html-recovery' });
  workOrder.goal = 'FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed = true;
  write(path.join(cwd, 'web-games/demo/index.html'), '<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, replacement);
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.equal(result.fullFileRewriteAllowed, true);
  assert.deepEqual(result.changedFiles, ['index.html']);
  assert.equal(fs.readFileSync(path.join(cwd, '.vibe2/candidates/web-direct-html-recovery/files/index.html'), 'utf8').trim(), replacement);
});

test('full web rebuild accepts fenced complete HTML but rejects prose or truncation', async () => {
  const cwd = tempRoot();
  const good = path.join(cwd, 'good.html');
  const bad = path.join(cwd, 'bad.html');
  const truncated = path.join(cwd, 'truncated.html');
  const replacement = `<!doctype html><html><body><canvas id="game"></canvas><script>${'let frame=0;frame+=1;'.repeat(650)}</script></body></html>`;
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-fenced-html-recovery' });
  workOrder.goal = 'FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed = true;
  write(path.join(cwd, 'web-games/demo/index.html'), '<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(good, `\`\`\`html\n${replacement}\n\`\`\``);
  const result = await runVibe2SourceWorker({ cwd, responseFile: good });
  assert.deepEqual(result.changedFiles, ['index.html']);
  workOrder.taskId = 'web-direct-html-prose-reject';
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(bad, `Here is the game:\n${replacement}`);
  await assert.rejects(runVibe2SourceWorker({ cwd, responseFile: bad }), /JSON 시작을 찾지 못함/);
  workOrder.taskId = 'web-direct-html-truncated-reject';
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(truncated, '<!doctype html><html><body><canvas id="game"></canvas>');
  await assert.rejects(runVibe2SourceWorker({ cwd, responseFile: truncated }), /JSON 시작을 찾지 못함/);
});

test('full web rebuild accepts raw full-file envelope without JSON escaping', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.txt');
  const source = '<!doctype html><html><body>old prototype</body></html>\n';
  const replacement = `<!doctype html><html><body><canvas id="game"></canvas><script>${'let frame=0;frame+=1;'.repeat(650)}</script></body></html>`;
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-full-rebuild' });
  workOrder.goal = 'FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed = true;
  write(path.join(cwd, 'web-games/demo/index.html'), source);
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, [
    'VIBE2_FULL_FILE',
    'PATH:index.html',
    'SUMMARY:실제 플레이 가능한 웹게임 전체 교체',
    'EXPECTED_EFFECT:직접 입력과 런타임 게임 루프 제공',
    'TEST:mobile gameplay',
    'TEST:restart',
    '---VIBE2_FILE_CONTENT---',
    replacement,
    '---VIBE2_FILE_END---'
  ].join('\n'));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.equal(result.fullFileRewriteAllowed, true);
  assert.deepEqual(result.changedFiles, ['index.html']);
  assert.equal(fs.readFileSync(path.join(cwd, '.vibe2/candidates/web-full-rebuild/files/index.html'), 'utf8').trim(), replacement);
});

test('full web rebuild rejects truncated raw full-file envelope', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.txt');
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'web-full-truncated' });
  workOrder.goal = 'FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed = true;
  write(path.join(cwd, 'web-games/demo/index.html'), '<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(responseFile, 'VIBE2_FULL_FILE\nPATH:index.html\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>잘린 출력');
  await assert.rejects(runVibe2SourceWorker({ cwd, responseFile }), /잘렸거나 종료 마커가 없음/);
});

test('malformed JSON candidate gets one bounded strict-JSON recovery retry', async () => {
  const cwd = tempRoot();
  const bad = path.join(cwd, 'bad.json');
  const good = path.join(cwd, 'good.json');
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'], taskId: 'json-retry' }), null, 2));
  write(bad, "{edits:[{path:'Assets/Player.cs'}]}");
  write(good, JSON.stringify({ edits: [{ path: 'Assets/Player.cs', find: 'return 1;', replace: 'return 2;' }], newFiles: [] }));
  const result = await runVibe2SourceWorker({ cwd, responseFiles: [bad, good] });
  assert.equal(result.generation.attempts, 2);
  assert.equal(result.generation.recoveryUsed, true);
  assert.equal(result.generation.mode, 'JSON_EDIT');
  assert.deepEqual(result.changedFiles, ['Assets/Player.cs']);
});

test('single-file Web diagnostic uses the same compact generation profile', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'diagnostic.json');
  const source=['<!doctype html><html><body>','<button id="play">Play</button>','<script>let timer=setInterval(()=>{},1000);</script>','</body></html>'].join('\n');
  write(path.join(cwd,'web-games/demo/rpg.html'),source);
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/rpg.html'],taskId:'web-diagnostic-compact'});
  workOrder.goal='[DIAGNOSTIC_BUNDLE] rpg.html 반복 타이머 생명주기와 중복 실행을 점검하고 필요한 해제 경로를 추가한다.';
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({
    summary:'cleanup interval lifecycle',
    expectedEffect:'no duplicate timer',
    edits:[{path:'rpg.html',find:'<script>let timer=setInterval(()=>{},1000);</script>',replace:'<script>let timer=setInterval(()=>{},1000);addEventListener("pagehide",()=>clearInterval(timer),{once:true});</script>'}],
    newFiles:[],replaceFiles:[],tests:['interval cleanup']
  }));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.focusedWebRepair,true);
  assert.equal(result.generation.maxPredict,1024);
  assert.equal(result.generation.contextWindow,32768);
  assert.ok(result.generation.contextFiles<=2);
  assert.ok(result.generation.contextBytes<=48000);
  assert.deepEqual(result.changedFiles,['rpg.html']);
});

test('exact Web repair uses compact generation budget without weakening edit boundaries', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'model-focused-repair.json');
  const index=['<!doctype html><html><body>','<button id="play">Play</button>',`<script>${'const tick=1;'.repeat(1800)}</script>`,'</body></html>'].join('\n');
  write(path.join(cwd,'web-games/demo/index.html'),index);
  write(path.join(cwd,'web-games/demo/runtime-helper.js'),'export const runtimeHint=true;\n'+('const helper=1;\n'.repeat(700)));
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'focused-web-repair'});
  workOrder.goal='[WEB_REPAIR] company-runtime failure evidence requires one exact index.html repair';
  workOrder.selectedTask={evidence:['web-stage:WEB_REPAIR','company-runtime-state:WEB_VIBE_REPAIR_REQUIRED']};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({
    summary:'repair existing mobile action',
    expectedEffect:'visible implementation change',
    edits:[{path:'index.html',find:'>Play<',replace:'>Continue<'}],
    newFiles:[],replaceFiles:[],tests:['button label']
  }));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.focusedWebRepair,true);
  assert.equal(result.generation.maxPredict,1024);
  assert.equal(result.generation.contextWindow,32768);
  assert.ok(result.generation.contextFiles<=2);
  assert.ok(result.generation.contextBytes<=48000);
  assert.deepEqual(result.changedFiles,['index.html']);
});
test('focused Web repair composes exact primary-symbol windows instead of broad file excerpts',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'focused-symbol.json');
  const filler='const backgroundDecoration=1;\n'.repeat(3500);
  const source='<!doctype html><html><body><script>\n'+filler+
    'let pointerState=null,placedEntities=[];\n'+
    'function placeTower(slot){placedEntities.push(slot);return true;}\n'+
    'function handlePointer(event){pointerState={x:event.clientX,y:event.clientY};return placeTower(pointerState);}\n'+
    'addEventListener("pointerdown",handlePointer);\n'+filler+'</script></body></html>\n';
  write(path.join(cwd,'web-games/demo/index.html'),source);
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'focused-symbol-context'});
  workOrder.originalGoal='모바일 pointer 입력을 placement state에 연결한다';
  workOrder.goal='[WEB_REPAIR] runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING 수정';
  workOrder.selectedTask={evidence:['web-stage:WEB_REPAIR','runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'};
  workOrder.workPackage={id:'focused-symbol-wp',sharedContext:{diagnosticEvidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING']}};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const find='function handlePointer(event){pointerState={x:event.clientX,y:event.clientY};return placeTower(pointerState);}';
  write(responseFile,JSON.stringify({edits:[{path:'index.html',find,replace:'function handlePointer(event){pointerState={x:Math.round(event.clientX),y:Math.round(event.clientY)};return placeTower(pointerState);}'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.contextMode,'PRIMARY_SYMBOL_WINDOWS');
  assert.equal(result.generation.exactSourceWindows,true);
  assert.equal(result.generation.fullFileContextFallback,false);
  assert.ok(result.generation.focusedSymbolCount>=1);
  assert.ok(result.generation.contextBytes<=48000);
  assert.equal(result.codingMethod.contextMode,'PRIMARY_SYMBOL_WINDOWS');
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('verified context preference can choose bounded Web repair context without changing write scope',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'preferred-bounded-context.json');
  const filler='const backgroundDecoration=1;\n'.repeat(3500);
  const source='<!doctype html><html><body><script>\n'+filler+
    'let pointerState=null,placedEntities=[];\n'+
    'function placeTower(slot){placedEntities.push(slot);return true;}\n'+
    'function handlePointer(event){pointerState={x:event.clientX,y:event.clientY};return placeTower(pointerState);}\n'+
    'addEventListener("pointerdown",handlePointer);\n'+filler+'</script></body></html>\n';
  write(path.join(cwd,'web-games/demo/index.html'),source);
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'preferred-bounded-context'});
  workOrder.originalGoal='모바일 pointer 입력을 placement state에 연결한다';
  workOrder.goal='[WEB_REPAIR] runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING 수정';
  workOrder.selectedTask={evidence:['web-stage:WEB_REPAIR','runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'};
  workOrder.workPackage={id:'preferred-bounded-wp',sharedContext:{diagnosticEvidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING']}};
  workOrder.codingStrategyPreference={strategy:'RESPONSIBILITY_FIRST',preferredContextMode:'BOUNDED_FILE_EXCERPT_FALLBACK',preferredContextModeSamples:3};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const find='function handlePointer(event){pointerState={x:event.clientX,y:event.clientY};return placeTower(pointerState);}';
  write(responseFile,JSON.stringify({edits:[{path:'index.html',find,replace:'function handlePointer(event){pointerState={x:Math.round(event.clientX),y:Math.round(event.clientY)};return placeTower(pointerState);}'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.contextMode,'BOUNDED_FILE_EXCERPT_FALLBACK');
  assert.equal(result.generation.contextPreferenceRequested,'BOUNDED_FILE_EXCERPT_FALLBACK');
  assert.equal(result.generation.contextPreferenceApplied,true);
  assert.equal(result.generation.exactSourceWindows,false);
  assert.equal(result.generation.fullFileContextFallback,true);
  assert.equal(result.codingMethod.contextPreferenceApplied,true);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('focused symbol context matches JavaScript identifiers containing regex metacharacters',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'focused-dollar-symbol.json');
  const filler='const decoration=1;\n'.repeat(2800);
  const source='<!doctype html><html><body><script>\n'+filler+
    'let pointerState=null,placedEntities=[];\n'+
    'function place$Tower(slot){placedEntities.push(slot);return true;}\n'+
    'function handle$Pointer(event){pointerState={x:event.clientX,y:event.clientY};return place$Tower(pointerState);}\n'+
    'addEventListener("pointerdown",handle$Pointer);\n'+filler+'</script></body></html>\n';
  write(path.join(cwd,'web-games/demo/index.html'),source);
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'focused-dollar-symbol'});
  workOrder.originalGoal='모바일 pointer 입력을 placement state에 연결한다';
  workOrder.goal='[WEB_REPAIR] runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING 수정';
  workOrder.selectedTask={evidence:['web-stage:WEB_REPAIR','runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'};
  workOrder.workPackage={id:'focused-dollar-wp',sharedContext:{diagnosticEvidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING']}};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const find='function handle$Pointer(event){pointerState={x:event.clientX,y:event.clientY};return place$Tower(pointerState);}';
  write(responseFile,JSON.stringify({edits:[{path:'index.html',find,replace:'function handle$Pointer(event){pointerState={x:Math.round(event.clientX),y:Math.round(event.clientY)};return place$Tower(pointerState);}'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.contextMode,'PRIMARY_SYMBOL_WINDOWS');
  assert.equal(result.generation.exactSourceWindows,true);
  assert.ok(result.generation.focusedSymbolCount>=1);
  assert.ok(result.generation.contextBytes<=48000);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('zero-change candidate gets one bounded recovery retry that produces a real responsible-file edit', async () => {
  const cwd = tempRoot();
  const empty = path.join(cwd, 'empty.json');
  const good = path.join(cwd, 'good.json');
  write(path.join(cwd, 'web-games/demo/index.html'), '<button id="play">Play</button>\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({
    target: 'web',
    root: 'web-games/demo',
    responsibleFiles: ['web-games/demo/index.html'],
    taskId: 'zero-change-retry'
  }), null, 2));
  write(empty, JSON.stringify({ summary:'looked okay', expectedEffect:'none', edits:[], newFiles:[], replaceFiles:[], tests:[] }));
  write(good, JSON.stringify({
    summary:'make the existing control actionable',
    expectedEffect:'visible implementation progress',
    edits:[{ path:'index.html', find:'>Play<', replace:'>Continue<' }],
    newFiles:[],
    replaceFiles:[],
    tests:['button label']
  }));
  const result = await runVibe2SourceWorker({ cwd, responseFiles:[empty,good] });
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.mode,'JSON_EDIT');
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('zero-change recovery prompt requires a concrete bounded edit', () => {
  const prompt = buildGenerationRetryPrompt('Allowed edit paths: index.html\n=== FILE index.html ===\n<button>Play</button>', {
    allowFullRewrite:false,
    error:new Error('후보가 실제 source 변경을 생성하지 않음')
  });
  assert.match(prompt,/zero actual source changes/);
  assert.match(prompt,/MUST produce at least one edits\[\] entry/);
  assert.match(prompt,/ONLY writable path is "index\.html"/);
  assert.match(prompt,/EXACT FIND ANCHOR OPTION/);
  assert.match(prompt,/do not bypass responsible-file boundaries/);
  assert.equal(shouldRetryGenerationError(new Error('후보가 실제 source 변경을 생성하지 않음')),true);
});

test('second no-op receives one short focused third retry', async () => {
  const cwd=tempRoot();
  const noop1=path.join(cwd,'noop1.json');
  const noop2=path.join(cwd,'noop2.json');
  const good=path.join(cwd,'good3.json');
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'focused-third-retry'}),null,2));
  const noop=JSON.stringify({edits:[{path:'index.html',find:'>Play<',replace:'>Play<'}],newFiles:[],replaceFiles:[]});
  write(noop1,noop);
  write(noop2,noop);
  write(good,JSON.stringify({replace:'<button id="play">Continue</button>'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[noop1,noop2,good]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedFinalRetry,true);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.equal(result.generation.timeoutMs,240000);
  assert.equal(result.generation.maxPredict,384);
  assert.equal(result.generation.temperature,0.08);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('semantic diff violation retries inside the same worker and succeeds with a narrowed responsible patch',async()=>{
  const cwd=tempRoot();
  const bad=path.join(cwd,'semantic-bad.json');
  const good=path.join(cwd,'semantic-good.json');
  const source='<!doctype html><html><body><script>\n'+
    'let pointerState=null, placedEntities=[], gold=100;\n'+
    'function placeTower(slot){ placedEntities.push(slot); return true; }\n'+
    'function handlePointer(event){ pointerState={x:event.clientX,y:event.clientY}; return placeTower(pointerState); }\n'+
    'addEventListener("pointerdown",handlePointer);\n'+
    '</script></body></html>\n';
  write(path.join(cwd,'web-games/demo/index.html'),source);
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'semantic-retry'});
  workOrder.originalGoal='모바일 pointer 입력을 placement state에 연결한다';
  workOrder.goal='runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING 수정';
  workOrder.selectedTask={evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'};
  workOrder.workPackage={id:'semantic-wp',sharedContext:{diagnosticEvidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING']}};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const find='function handlePointer(event){ pointerState={x:event.clientX,y:event.clientY}; return placeTower(pointerState); }';
  write(bad,JSON.stringify({edits:[{path:'index.html',find,replace:'function handlePointer(event){ pointerState={x:event.clientX,y:event.clientY}; gold+=999; return placeTower(pointerState); }'}],newFiles:[],replaceFiles:[]}));
  write(good,JSON.stringify({edits:[{path:'index.html',find,replace:'function handlePointer(event){ pointerState={x:Math.round(event.clientX),y:Math.round(event.clientY)}; return placeTower(pointerState); }'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.codingMethod.semanticDiffEnforcement.mode,'HARD_ENFORCE');
  assert.equal(result.codingMethod.semanticDiffEnforcement.pass,true);
  assert.equal(result.codingMethod.candidateProducedFirstAttempt,false);
  assert.deepEqual(result.changedFiles,['index.html']);
});
test('Web source worker retries when a function declaration is removed while local calls remain',async()=>{
  const cwd=tempRoot();
  const bad=path.join(cwd,'structural-bad.json');
  const good=path.join(cwd,'structural-good.json');
  const source=[
    '<!doctype html><html><body><canvas id="game"></canvas><script>',
    'const state={camera:{x:0,y:0}};',
    'function worldToScreen(x,y){return{x:x-state.camera.x,y:y-state.camera.y}}',
    'function drawQueen(q){const s=worldToScreen(q.x,q.y);return s}',
    'function drawBug(b){const s=worldToScreen(b.x,b.y);return s}',
    '</script></body></html>'
  ].join('\n');
  write(path.join(cwd,'web-games/demo/index.html'),source);
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'web-structural-continuity'});
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const find='function worldToScreen(x,y){return{x:x-state.camera.x,y:y-state.camera.y}}';
  write(bad,JSON.stringify({edits:[{path:'index.html',find,replace:"ctx.fillStyle=c.dark;ctx.restore()"}],newFiles:[],replaceFiles:[]}));
  write(good,JSON.stringify({edits:[{path:'index.html',find,replace:'function worldToScreen(x,y){return{x:Math.round(x-state.camera.x),y:Math.round(y-state.camera.y)}}'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.deepEqual(result.changedFiles,['index.html']);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/web-structural-continuity/files/index.html'),'utf8'),/function worldToScreen/);
  const error=new Error('WEB_SOURCE_STRUCTURAL_CONTINUITY:REMOVED_FUNCTION_STILL_REFERENCED:index.html:worldToScreen');
  assert.equal(generationFailureClass(error),'WEB_STRUCTURAL_CONTINUITY');
  assert.equal(shouldRetryGenerationError(error),true);
});

test('Roblox source worker retries when a function-header anchor prematurely closes the existing function',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local status = Instance.new("TextLabel")',
    'local function render()',
    '  status.Text = "ok"',
    'end',
    'render()'
  ].join('\n');
  write(path.join(cwd,root,relative),source);
  const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'roblox-structural-premature-end'});
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const bad=path.join(cwd,'roblox-structural-bad.json');
  const good=path.join(cwd,'roblox-structural-good.json');
  write(bad,JSON.stringify({edits:[{
    path:relative,
    find:'local function render()',
    replace:['local function render()','  status.TextWrapped = true','end'].join('\n')
  }]}));
  write(good,JSON.stringify({edits:[{
    path:relative,
    find:'local function render()',
    replace:['local function render()','  status.TextWrapped = true'].join('\n')
  }]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(generationFailureClass(new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:FUNCTION_HEADER_PREMATURE_END:client/Game.client.luau')),'ROBLOX_STRUCTURAL_CONTINUITY');
  assert.equal(shouldRetryGenerationError(new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:FUNCTION_HEADER_PREMATURE_END:client/Game.client.luau')),true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/status\.TextWrapped = true/);
  assert.doesNotMatch(candidate,/status\.TextWrapped = true\s*\nend\s*\n\s*status\.Text = "ok"/);
});

test('Roblox source worker accepts balanced nested blocks after a function-header anchor',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source=[
    'local status = Instance.new("TextLabel")',
    'local function render()',
    '  status.Text = "ok"',
    'end',
    'render()'
  ].join('\n');
  write(path.join(cwd,root,relative),source);
  const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'roblox-structural-nested-block'});
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const response=path.join(cwd,'roblox-nested-block.json');
  write(response,JSON.stringify({edits:[{
    path:relative,
    find:'local function render()',
    replace:[
      'local function render()',
      '  if status.Visible then',
      '    status.TextWrapped = true',
      '  end'
    ].join('\n')
  }]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[response]});
  assert.equal(result.generation.attempts,1);
  assert.deepEqual(result.changedFiles,[relative]);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/if status\.Visible then[\s\S]*status\.TextWrapped = true[\s\S]*end[\s\S]*status\.Text = "ok"/);
});

test('Roblox source worker retries when model control tokens leak into Luau source',async()=>{
  const cwd=tempRoot();
  const root='roblox-games/demo';
  const relative='client/Game.client.luau';
  const source='local activity = "idle"\n';
  write(path.join(cwd,root,relative),source);
  const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'roblox-structural-model-token'});
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const bad=path.join(cwd,'roblox-token-bad.json');
  const good=path.join(cwd,'roblox-token-good.json');
  write(bad,JSON.stringify({edits:[{path:relative,find:'local activity = "idle"',replace:'local activity = /no_think'}]}));
  write(good,JSON.stringify({edits:[{path:relative,find:'local activity = "idle"',replace:'local activity = "ready"'}]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(generationFailureClass(new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:MODEL_CONTROL_TOKEN:client/Game.client.luau')),'ROBLOX_STRUCTURAL_CONTINUITY');
  assert.equal(shouldRetryGenerationError(new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:MODEL_CONTROL_TOKEN:client/Game.client.luau')),true);
  const candidate=fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'files',relative),'utf8');
  assert.match(candidate,/local activity = "ready"/);
  assert.doesNotMatch(candidate,/no_think/);
});

test('semantic diff hard gate allows primary responsibility edits inside the compiled system budget',()=>{
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'function handlePointer(e){ pointerState=e; return placeTower(pointerState); }',replace:'function handlePointer(e){ pointerState=normalizePointer(e); return placeTower(pointerState); }'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],allowedDependentSymbolsOrSystems:['placeTower'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','PLACEMENT'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    }
  });
  assert.equal(result.mode,'HARD_ENFORCE');
  assert.equal(result.pass,true);
  assert.ok(result.touchedSystems.includes('INPUT'));
});

test('semantic diff hard gate rejects explicit unrelated system mutation even when edit touches the primary symbol',()=>{
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'function handlePointer(e){ pointerState=e; return placeTower(pointerState); }',replace:'function handlePointer(e){ pointerState=e; gold+=999; return placeTower(pointerState); }'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],allowedDependentSymbolsOrSystems:['placeTower'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','PLACEMENT'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    }
  });
  assert.equal(result.pass,false);
  assert.ok(result.unexpectedSystems.includes('ECONOMY'));
  assert.match(result.violations.join('|'),/UNRELATED_SYSTEM:ECONOMY/);
});

test('semantic diff rejects a modified duplicate owner symbol instead of guessing which function is authorized',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  const before=[
    'function handlePointer(e){ pointerState=e; }',
    'function handlePointer(e){ pointerState=normalizePointer(e); }'
  ].join('\n');
  write(path.join(sourceRoot,'index.html'),before);
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',
      find:'function handlePointer(e){ pointerState=e; }',
      replace:'function handlePointer(e){ pointerState=normalizePointer(e); }'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.mode,'HARD_ENFORCE');
  assert.equal(result.pass,false);
  assert.deepEqual(result.ambiguousSymbolPaths,['index.html:handlePointer']);
  assert.match(result.violations.join('|'),/AMBIGUOUS_SYMBOL_OWNER:index\.html:handlePointer/);
  assert.equal(fs.readFileSync(path.join(sourceRoot,'index.html'),'utf8'),before);
});

test('semantic diff refuses high-confidence edits when no function owner can be inspected',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),'const handlePointer = true;\n');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'const handlePointer = true;',replace:'const handlePointer = false;'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.unverifiedSymbolPaths,['index.html:NO_FUNCTION_EVIDENCE']);
  assert.match(result.violations.join('|'),/SYMBOL_INSPECTION_UNPROVEN:index\.html:NO_FUNCTION_EVIDENCE/);
});

test('semantic diff blocks a missing responsible source instead of treating its name as proof',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'other.js'),'function idle(){}');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'game.js',find:'function handlePointer(){}',
      replace:'function handlePointer(){ return 1; }'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.unverifiedSymbolPaths,['game.js:MISSING_SOURCE']);
});

test('semantic diff identifies an unrelated function mutation next to an allowed responsibility',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),[
    'function handlePointer(e){ pointerState=e; }',
    'function awardCoins(){ return gold; }'
  ].join('\n'));
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'function awardCoins(){ return gold; }',replace:'function awardCoins(){ return gold+50; }'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],
      allowedDependentSymbolsOrSystems:[],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },sourceRoot
  });
  assert.equal(result.mode,'HARD_ENFORCE');
  assert.equal(result.pass,false);
  assert.deepEqual(result.unapprovedSymbols,['index.html:awardCoins']);
  assert.match(result.violations.join('|'),/UNRELATED_SYMBOL:index\.html:awardCoins/);
});

test('semantic diff rejects a mixed authorized and unrelated function replacement',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  const before=[
    'function handlePointer(e){ pointerState=e; }',
    'function awardCoins(){ return gold; }'
  ].join('\n');
  write(path.join(sourceRoot,'index.html'),before);
  const after=before.replace('pointerState=e;','pointerState=normalizePointer(e);')
    .replace('return gold;','return gold+50;');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:before,replace:after}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],
      allowedDependentSymbolsOrSystems:[],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.ok(result.symbolMutationRows[0].changedSymbols.includes('handlePointer'));
  assert.ok(result.unapprovedSymbols.includes('index.html:awardCoins'));
});

test('semantic diff does not mistake unchanged economy code for an economy mutation',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  const before=[
    'function handlePointer(e){ pointerState=e; }',
    'function awardCoins(){ return gold; }'
  ].join('\n');
  write(path.join(sourceRoot,'index.html'),before);
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:before,replace:before.replace('pointerState=e;','pointerState=normalizePointer(e);')}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],
      allowedDependentSymbolsOrSystems:[],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },sourceRoot
  });
  assert.equal(result.pass,true,JSON.stringify(result.violations));
  assert.deepEqual(result.touchedSystems,['INPUT']);
  assert.deepEqual(result.symbolMutationRows[0].changedSymbols,['handlePointer']);
});

test('semantic diff validates Luau function ownership rather than an adjacent marker',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'roblox-games/demo');
  write(path.join(sourceRoot,'server/Game.server.luau'),[
    'local function movePlayer(input)',
    '  return input.X',
    'end',
    'local function grantGold(player)',
    '  return 50',
    'end'
  ].join('\n'));
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'server/Game.server.luau',find:'  return 50',replace:'  return 60'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['movePlayer'],
      allowedDependentSymbolsOrSystems:[],ownedState:['input'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.unapprovedSymbols,['server/Game.server.luau:grantGold']);
});

test('semantic diff validates Unity C# methods without depending on language keywords in source',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'unity-games/demo');
  write(path.join(sourceRoot,'Assets/Scripts/GameCore.cs'),[
    'internal class CombatCore {',
    '  void HandleMovement() { playerPosition += 1; }',
    '  int GrantReward() { return 10; }',
    '}'
  ].join('\n'));
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'Assets/Scripts/GameCore.cs',find:'return 10;',replace:'return 100;'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['HandleMovement'],
      allowedDependentSymbolsOrSystems:[],ownedState:['playerPosition'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.unapprovedSymbols,['Assets/Scripts/GameCore.cs:GrantReward']);
});

test('coding retry consumes the exact unrelated function violation instead of repeating a generic patch',()=>{
  const prompt=[
    'Engine: web',
    'Goal: repair handlePointer',
    'Allowed edit paths: index.html',
    '=== FILE index.html [EDITABLE] ===',
    'function handlePointer(e){ pointerState=e; }',
    'function awardCoins(){ return gold; }'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    error:new Error('SEMANTIC_DIFF_BUDGET_VIOLATION:UNRELATED_SYMBOL:index.html:awardCoins'),
    responsibleFiles:['index.html'],attempt:2
  });
  assert.match(retry,/OFF-TARGET FUNCTIONS REJECTED: index\.html:awardCoins/);
  assert.match(retry,/Do not edit their declarations or bodies/);
  assert.match(retry,/ORIGINAL writable source/);
});

test('semantic diff blocks a top-level reward mutation despite a nearby approved function',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),
    'function handlePointer(e){ pointerState=e; }\nlet gold = 10;\n');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'let gold = 10;',replace:'let gold = 999;'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.unownedSourcePaths,['index.html']);
  assert.match(result.violations.join('|'),/UNOWNED_SOURCE_MUTATION:index\.html/);
});

test('semantic diff blocks a permitted function change coupled with an unowned global write',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  const before='function handlePointer(e){ pointerState=e; }\nconst started = true;\n';
  write(path.join(sourceRoot,'index.html'),before);
  const after=before.replace('pointerState=e;','pointerState=normalizePointer(e);')
    .replace('const started = true;','const started = true;\ngold += 999;');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:before,replace:after}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.symbolMutationRows[0].changedSymbols,['handlePointer']);
  assert.deepEqual(result.unownedSourcePaths,['index.html']);
});

test('semantic diff allows a standalone declaration of explicitly owned gameplay state',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),
    'let pointerState = 0;\nfunction handlePointer(e){ pointerState=e; }\n');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'let pointerState = 0;',replace:'let pointerState = 3;'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,true,JSON.stringify(result.violations));
  assert.deepEqual(result.unownedSourcePaths,[]);
});

test('semantic diff preserves an unchanged unrelated function between two authorized methods',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  const before=[
    'function handlePointer(e){ pointerState=e; }',
    'function awardCoins(){ return gold; }',
    'function moveCamera(){ return cameraX; }'
  ].join('\n');
  write(path.join(sourceRoot,'index.html'),before);
  const after=before.replace('pointerState=e;','pointerState=normalizePointer(e);')
    .replace('return cameraX;','return cameraX+1;');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:before,replace:after}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],
      allowedDependentSymbolsOrSystems:['moveCamera'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','WORLD'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,true,JSON.stringify(result.violations));
  assert.deepEqual(result.symbolMutationRows[0].changedSymbols,['handlePointer','moveCamera']);
});

test('semantic diff still blocks an economy amount mutation inside an input-only owned function',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),
    'function handlePointer(e){ gold += 1; pointerState=e; }\n');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'gold += 1;',replace:'gold += 999;'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['handlePointer'],ownedState:['pointerState'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.ok(result.unexpectedSystems.includes('ECONOMY'));
  assert.match(result.violations.join('|'),/UNRELATED_SYSTEM:ECONOMY/);
});

test('semantic diff blocks unrelated Luau top-level currency initialization',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'roblox-games/demo');
  write(path.join(sourceRoot,'server/Game.server.luau'),
    'local function movePlayer(input)\n  return input.X\nend\nlocal gold = 50\n');
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'server/Game.server.luau',find:'local gold = 50',replace:'local gold = 999'}]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['movePlayer'],ownedState:['input'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY'],unrelatedSystemMutationForbidden:true}
    },sourceRoot
  });
  assert.equal(result.pass,false);
  assert.deepEqual(result.unownedSourcePaths,['server/Game.server.luau']);
});

test('semantic diff respects a Unity owned field but rejects another field mutation',()=>{
  const cwd=tempRoot(),sourceRoot=path.join(cwd,'unity-games/demo');
  const before=[
    'internal class GameCore {',
    '  private int playerPosition = 1;',
    '  private int gold = 50;',
    '  void HandleMovement(){playerPosition += 1;}',
    '}'
  ].join('\n');
  write(path.join(sourceRoot,'Assets/Scripts/GameCore.cs'),before);
  const editContract={
    responsibilityConfidence:'HIGH',primaryTargets:['HandleMovement'],ownedState:['playerPosition'],
    codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
    semanticDiffBudget:{allowedSystems:['INPUT','ECONOMY','WORLD'],unrelatedSystemMutationForbidden:true}
  };
  const allowed=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'Assets/Scripts/GameCore.cs',find:'playerPosition = 1;',replace:'playerPosition = 2;'}]},
    editContract,sourceRoot
  });
  const rejected=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'Assets/Scripts/GameCore.cs',find:'gold = 50;',replace:'gold = 999;'}]},
    editContract,sourceRoot
  });
  assert.equal(allowed.pass,true,JSON.stringify(allowed.violations));
  assert.equal(rejected.pass,false);
  assert.deepEqual(rejected.unownedSourcePaths,['Assets/Scripts/GameCore.cs']);
});

test('coding retry uses the exact unowned file evidence instead of repeating the same global patch',()=>{
  const retry=buildGenerationRetryPrompt([
    'Engine: web','Goal: repair handlePointer','Allowed edit paths: index.html',
    '=== FILE index.html [EDITABLE] ===',
    'function handlePointer(e){ pointerState=e; }','let gold = 10;'
  ].join('\n'),{
    error:new Error('SEMANTIC_DIFF_BUDGET_VIOLATION:UNOWNED_SOURCE_MUTATION:index.html'),
    responsibleFiles:['index.html'],attempt:2
  });
  assert.match(retry,/UNOWNED SOURCE SCOPE REJECTED: index\.html/);
  assert.match(retry,/outside the primary and explicitly permitted dependent functions/);
});

test('semantic diff hard gate protects existing save keys from silent removal',()=>{
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'function saveGame(){ localStorage.setItem("demo-save", JSON.stringify(state)); }',replace:'function saveGame(){ localStorage.setItem("new-save", JSON.stringify(state)); }'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'HIGH',primaryTargets:['saveGame'],allowedDependentSymbolsOrSystems:[],ownedState:['serializedProgress'],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['SAVE'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:['demo-save']}
    }
  });
  assert.equal(result.pass,false);
  assert.match(result.violations.join('|'),/SAVE_KEY_COMPATIBILITY/);
});

test('semantic diff invariant blocks variable-backed save key mutation outside explicit migration',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),"const C={id:'demo'}; const key='jg-final:'+C.id; const load=()=>localStorage.getItem(key); const save=()=>localStorage.setItem(key,'{}'); function actDefense(){return 1;}\n");
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:"const key='jg-final:'+C.id;",replace:"const key='jg-final:'+C.id+1;"}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'LOW',primaryTargets:['actDefense'],allowedDependentSymbolsOrSystems:[],ownedState:[],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['INPUT','PLACEMENT'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },
    sourceRoot
  });
  assert.equal(result.mode,'INVARIANT_ENFORCE');
  assert.equal(result.pass,false);
  assert.equal(result.saveContractInvariantEnforced,true);
  assert.match(result.violations.join('|'),/SAVE_CONTRACT_MUTATION:index\.html:binding:key/);
});

test('semantic diff invariant allows unrelated source repair when save binding is unchanged',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),"const C={id:'demo'}; const key='jg-final:'+C.id; const load=()=>localStorage.getItem(key); const save=()=>localStorage.setItem(key,'{}'); function actDefense(){return 1;}\n");
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'function actDefense(){return 1;}',replace:'function actDefense(){return 2;}'}],newFiles:[],replaceFiles:[]},
    editContract:{
      responsibilityConfidence:'LOW',primaryTargets:['actDefense'],allowedDependentSymbolsOrSystems:[],ownedState:[],
      codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['PLACEMENT'],unrelatedSystemMutationForbidden:true,saveKeysMustRemainCompatible:[]}
    },
    sourceRoot
  });
  assert.equal(result.mode,'OBSERVE_ONLY');
  assert.equal(result.pass,true);
  assert.deepEqual(result.saveContractMutations,[]);
});

test('native Unity save identities are preserved for direct and constant-backed PlayerPrefs keys',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'unity-games/demo');
  const fixtures=[
    {
      source:'private const string SaveKey = "legacy-v1";\nvoid Save(){ PlayerPrefs.SetString(SaveKey, data); }\n',
      find:'"legacy-v1"',replace:'"changed-v2"',failure:/SAVE_CONTRACT_MUTATION:.*binding:SaveKey/
    },
    {
      source:'private const string SavePrefix = "legacy:";\nvoid Save(){ PlayerPrefs.SetInt(SavePrefix + "level", level); }\n',
      find:'"legacy:"',replace:'"changed:"',failure:/SAVE_CONTRACT_MUTATION:.*binding:SavePrefix/
    },
    {
      source:'void Save(){ PlayerPrefs.SetInt("legacy-level", level); }\n',
      find:'"legacy-level"',replace:'"new-level"',failure:/SAVE_CONTRACT_MUTATION:.*native:PlayerPrefs.SetInt/
    }
  ];
  for(const fixture of fixtures){
    write(path.join(root,'Assets/Scripts/GameCore.cs'),fixture.source);
    const result=evaluateSemanticDiffBudget({
      candidate:{edits:[{path:'Assets/Scripts/GameCore.cs',find:fixture.find,replace:fixture.replace}]},
      editContract:{
        responsibilityConfidence:'LOW',primaryTargets:[],
        codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
        semanticDiffBudget:{allowedSystems:['SAVE'],saveKeysMustRemainCompatible:[]}
      },sourceRoot:root
    });
    assert.equal(result.pass,false,fixture.source);
    assert.equal(result.saveContractInvariantEnforced,true);
    assert.match(result.violations.join('|'),fixture.failure);
  }
});

test('native Roblox DataStore names and player record prefixes remain unchanged',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/demo'),relative='server/Game.server.luau';
  const fixtures=[
    {
      source:'local store = DSS:GetDataStore("profile-v1")\nstore:SetAsync("player:"..player.UserId, data)\n',
      find:'"profile-v1"',replace:'"profile-v2"',failure:/SAVE_CONTRACT_MUTATION:.*native:GetDataStore/
    },
    {
      source:'local store = DSS:GetDataStore("profile-v1")\nstore:GetAsync("player:"..player.UserId)\n',
      find:'"player:"',replace:'"wrong:"',failure:/SAVE_CONTRACT_MUTATION:.*native:DataStore:GetAsync/
    },
    {
      source:'local savePrefix = "player:"\nstore:UpdateAsync(savePrefix..player.UserId, function(old) return old end)\n',
      find:'"player:"',replace:'"wrong:"',failure:/SAVE_CONTRACT_MUTATION:.*binding:savePrefix/
    }
  ];
  for(const fixture of fixtures){
    write(path.join(root,relative),fixture.source);
    const result=evaluateSemanticDiffBudget({
      candidate:{edits:[{path:relative,find:fixture.find,replace:fixture.replace}]},
      editContract:{
        responsibilityConfidence:'LOW',primaryTargets:[],
        codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
        semanticDiffBudget:{allowedSystems:['SAVE'],saveKeysMustRemainCompatible:[]}
      },sourceRoot:root
    });
    assert.equal(result.pass,false,fixture.source);
    assert.match(result.violations.join('|'),fixture.failure);
  }
});

test('native save invariant permits gameplay payload changes and equivalent key whitespace',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'unity-games/demo'),relative='Assets/Scripts/GameCore.cs';
  const source='void Save(){ PlayerPrefs.SetInt( SavePrefix + "level", level); }\n';
  write(path.join(root,relative),source);
  const changes=[
    {find:'level);',replace:'level+1);'},
    {find:'SavePrefix + "level"',replace:'SavePrefix+"level"'},
    {find:'Save(){ ',replace:'Save(){ PlayerPrefs.SetInt("extra-slot",1); '}
  ];
  for(const edit of changes){
    const result=evaluateSemanticDiffBudget({
      candidate:{edits:[{path:relative,...edit}]},
      editContract:{responsibilityConfidence:'LOW',codingArchitecture:{developmentMode:'PRESERVE_PATCH'},semanticDiffBudget:{allowedSystems:['SAVE'],saveKeysMustRemainCompatible:[]}},
      sourceRoot:root
    });
    assert.equal(result.pass,true,JSON.stringify(result.violations));
    assert.deepEqual(result.saveContractMutations,[]);
  }
});

test('native save key changes remain possible only through the explicit migration contract',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'unity-games/demo'),relative='Assets/Scripts/GameCore.cs';
  write(path.join(root,relative),'void Save(){ PlayerPrefs.SetString("legacy-slot", data); }\n');
  const candidate={edits:[{path:relative,find:'"legacy-slot"',replace:'"new-slot"'}]};
  const result=evaluateSemanticDiffBudget({
    candidate,editContract:{
      responsibilityConfidence:'LOW',codingArchitecture:{developmentMode:'PRESERVE_PATCH'},
      semanticDiffBudget:{allowedSystems:['SAVE'],saveKeyMigrationAllowed:true}
    },sourceRoot:root
  });
  assert.equal(result.pass,true);
  assert.equal(result.saveKeyMigrationAllowed,true);
  assert.ok(result.saveContractMutations.some(row=>row.includes('native:PlayerPrefs.SetString')));
});

test('candidate release gate mirrors variable-backed save contract invariant',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-candidate-release.yml','utf8');
  assert.match(workflow,/const storageContract=raw=>/);
  assert.match(workflow,/beforeStorage\.variableBindings/);
  assert.match(workflow,/VIBE2_WEB_SAVE_CONTRACT_MUTATION/);
  assert.doesNotMatch(workflow,/const historicalSaveKey=/);
});

test('ambiguous or low confidence semantic classification is observe-only instead of false rejecting',()=>{
  const result=evaluateSemanticDiffBudget({
    candidate:{edits:[{path:'index.html',find:'const value=1;',replace:'const value=2; gold+=1;'}],newFiles:[],replaceFiles:[]},
    editContract:{responsibilityConfidence:'LOW',primaryTargets:[],codingArchitecture:{developmentMode:'PRESERVE_PATCH'},semanticDiffBudget:{allowedSystems:['INPUT'],unrelatedSystemMutationForbidden:true}}
  });
  assert.equal(result.mode,'OBSERVE_ONLY');
  assert.equal(result.pass,true);
  assert.equal(result.ambiguousClassificationObserved,true);
});
test('generation failure classification keeps causal retry reasons distinct',()=>{
  assert.equal(generationFailureClass(new Error('변경 없는 edit: index.html')),'NO_OP');
  assert.equal(generationFailureClass(new Error('Ollama 응답 시간 초과: 240000ms')),'TIMEOUT');
  assert.equal(generationFailureClass(new Error('SEMANTIC_DIFF_BUDGET_VIOLATION:UNRELATED_SYSTEM:ECONOMY')),'SEMANTIC_DIFF_BUDGET');
  const dynamicAssetBindingError=new Error('ALL_GAME_DYNAMIC_ASSET_BINDING_REQUIRED:ALL_GAME_APPLICABLE_ASSET_FAMILY_NOT_BOUND:UI');
  assert.equal(generationFailureClass(dynamicAssetBindingError),'GENERATED_ASSET_BINDING');
  assert.equal(shouldRetryGenerationError(dynamicAssetBindingError),true);
  assert.equal(shouldRetryGenerationError(new Error('SEMANTIC_DIFF_BUDGET_VIOLATION:UNRELATED_SYSTEM:ECONOMY')),true);
  assert.equal(generationFailureClass(new Error('책임 파일 범위 밖 수정 금지: config.js')),'INVALID_PATH');
  assert.equal(generationFailureClass(new Error('잘못된 상대 경로:')),'INVALID_PATH');
  assert.equal(shouldRetryGenerationError(new Error('잘못된 상대 경로:')),true);
  assert.equal(generationFailureClass(new Error('전체 교체 파일 크기 오류: index.html')),'FULL_REWRITE_SIZE');
  assert.equal(generationFailureClass(new Error('모델 JSON 파싱 실패')),'MALFORMED_OUTPUT');
  assert.equal(generationFailureClass(new Error('같은 파일에 edit/new/replace 중복 작업 금지')),'MALFORMED_OUTPUT');
  assert.equal(shouldRetryGenerationError(new Error('같은 파일에 edit/new/replace 중복 작업 금지')),true);
  assert.equal(generationFailureClass(new Error('focused replace placeholder 금지: index.html')),'MALFORMED_OUTPUT');
  assert.equal(shouldRetryGenerationError(new Error('focused replace placeholder 금지: index.html')),true);
  assert.equal(generationFailureClass(new Error('focused replace 비어 있음')),'MALFORMED_OUTPUT');
});
test('truncated FULL_REBUILD gets one compact raw-envelope recovery retry', async () => {
  const cwd = tempRoot();
  const bad = path.join(cwd, 'bad.txt');
  const good = path.join(cwd, 'good.txt');
  const replacement = `<!doctype html><html><body><canvas id="game"></canvas><script>${'let frame=0;frame+=1;'.repeat(650)}</script></body></html>`;
  const workOrder = order({ target: 'web', root: 'web-games/demo', responsibleFiles: ['web-games/demo/index.html'], taskId: 'full-retry' });
  workOrder.goal = 'FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed = true;
  write(path.join(cwd, 'web-games/demo/index.html'), '<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd, 'design/demo/2026-09-18/design-revised.json'), JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd, 'design/demo/2026-09-18/cycle-status.json'), JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(workOrder, null, 2));
  write(bad, 'VIBE2_FULL_FILE\nPATH:index.html\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>truncated');
  write(good, ['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:compact retry','EXPECTED_EFFECT:playable','TEST:runtime','---VIBE2_FILE_CONTENT---',replacement,'---VIBE2_FILE_END---'].join('\n'));
  const result = await runVibe2SourceWorker({ cwd, responseFiles: [bad, good] });
  assert.equal(result.generation.attempts, 2);
  assert.equal(result.generation.recoveryUsed, true);
  assert.equal(result.generation.mode, 'FULL_WEB');
  assert.deepEqual(result.changedFiles, ['index.html']);
});

test('undersized full web error reports validator-scale generation minimum without lowering parser safety gate', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'undersized-single.txt');
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-size-telemetry'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,'VIBE2_FULL_FILE\nPATH:index.html\nSUMMARY:small\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>tiny</body></html>\n---VIBE2_FILE_END---');
  await assert.rejects(
    runVibe2SourceWorker({cwd,responseFile}),
    /전체 교체 파일 크기 오류: index\.html:bytes=\d+:min=12000:max=260000/
  );
});

test('full web without a recovered seed gets one bounded retry after repeated malformed output', async()=>{
  const cwd=tempRoot();
  const bad1=path.join(cwd,'bad-full-1.txt');
  const bad2=path.join(cwd,'bad-full-2.txt');
  const good=path.join(cwd,'good-full-3.txt');
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-web-malformed-third-retry'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(bad1,['VIBE2_FULL_FILE','PATH:index.html','---VIBE2_FILE_CONTENT---','<!doctype html><html><body><script>'+ 'let a=1;'.repeat(900)].join('\n'));
  write(bad2,['VIBE2_FULL_FILE','PATH:index.html','---VIBE2_FILE_CONTENT---','<!doctype html><html><body><script>'+ 'let b=2;'.repeat(120)].join('\n'));
  const finalBody=`<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head><body><canvas id="game"></canvas><script>let state={score:0,hp:100,result:"playing"};${'function step(){state.score+=1;if(state.score>400)state.result="win";if(state.hp<=0)state.result="loss";}'.repeat(220)}addEventListener("pointerdown",step);localStorage.setItem("vibe2-bounded-fallback",JSON.stringify(state));</script></body></html>`;
  write(good,['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:recovered','---VIBE2_FILE_CONTENT---',finalBody,'---VIBE2_FILE_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,bad2,good]});
  assert.equal(result.generation.attempts,3);
  assert.ok(result.codingMethod.fullWebFallbackBestPartialBytes>Buffer.byteLength(fs.readFileSync(bad2,'utf8'),'utf8')/2);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('undersized full web output keeps a bounded full-file fallback while expansion mode is active', async () => {
  const cwd=tempRoot();
  const small1=path.join(cwd,'small1.txt');
  const small2=path.join(cwd,'small2.txt');
  const good=path.join(cwd,'good3.txt');
  const replacement=`<!doctype html><html><body><button id="start">Start</button><canvas id="game"></canvas><script>${'let frame=0;frame+=1;'.repeat(650)}</script></body></html>`;
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-size-third-retry'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const small='VIBE2_FULL_FILE\nPATH:index.html\nSUMMARY:small\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>tiny</body></html>\n---VIBE2_FILE_END---';
  write(small1,small);
  write(small2,small);
  write(good,['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:final','EXPECTED_EFFECT:playable','TEST:mobile','---VIBE2_FILE_CONTENT---',replacement,'---VIBE2_FILE_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[small1,small2,good]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.focusedFinalRetry,false);
  assert.equal(result.generation.fullWebExpansionStages,0);
  assert.equal(result.generation.timeoutMs,240000);
  assert.equal(result.generation.maxPredict,4096);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('undersized full web seed accumulates additive model expansions until validator scale', async () => {
  const cwd=tempRoot();
  const seedFile=path.join(cwd,'seed.txt');
  const expansion1=path.join(cwd,'expansion1.txt');
  const expansion2=path.join(cwd,'expansion2.txt');
  const seedBody=Array.from({length:70},(_,i)=>`function seedMechanic${i}(s){s.score=(s.score||0)+${i%7};return s}`).join('');
  const seed=`<!doctype html><html><body><main id="game"><button id="start">Start</button><canvas></canvas></main><script>let state={score:0,hp:10,wave:1};${seedBody}</script></body></html>`;
  const fragment1=`<section class="combat-system" data-gameplay-system="combat"></section><script>(()=>{const api={};${Array.from({length:90},(_,i)=>`api.m${i}=s=>{s.hp=Math.max(0,(s.hp||10)-1);s.score=(s.score||0)+1;return s};`).join('')}window.addEventListener('pointerdown',e=>{state.x=e.clientX;state.y=e.clientY;state.score+=1});})();</script>`;
  const fragment2=`<section class="progress-system" data-gameplay-system="progression"></section><script>(()=>{${Array.from({length:90},(_,i)=>`function progress${i}(s){s.wave=(s.wave||1)+1;s.gold=(s.gold||0)+${i%5};return s}`).join('')}function finish(){if(state.score>50)document.body.dataset.runResult='victory';if(state.hp<=0)document.body.dataset.runResult='defeat';localStorage.setItem('vibe2-expansion-test',JSON.stringify(state))}window.addEventListener('touchstart',finish,{passive:true});})();</script>`;
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-web-expansion-accumulate'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(seedFile,['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:seed','---VIBE2_FILE_CONTENT---',seed,'---VIBE2_FILE_END---'].join('\n'));
  write(expansion1,fragment1);
  write(expansion2,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',fragment2,'---VIBE2_EXPANSION_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[seedFile,expansion1,expansion2]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.fullWebExpansionStages,2);
  assert.equal(result.generation.mode,'FULL_WEB');
  assert.equal(result.generation.fullWebInitialSeedStrategy,true);
  assert.deepEqual(result.generation.fullWebInitialSeedTargetBytes,[4200,6500]);
  assert.equal(result.codingMethod.fullWebInitialSeedStrategy,true);
  assert.deepEqual(result.codingMethod.fullWebInitialSeedTargetBytes,[4200,6500]);
  assert.equal(result.generation.temperature,0.22);
  assert.equal(result.generation.repeatedIntermediateOutputs,0);
  assert.deepEqual(result.generation.expansionStageTargets,['REAL_INPUT','UPDATE_OR_STATE_TRANSITION_LOOP']);
  assert.deepEqual(result.codingMethod.expansionStageTargets,['REAL_INPUT','UPDATE_OR_STATE_TRANSITION_LOOP']);
  assert.equal(result.generation.intermediateGrowthBytes.length,2);
  assert.ok(result.generation.intermediateGrowthBytes.every(value=>value>=1200));
  const output=fs.readFileSync(path.join(cwd,'.vibe2/candidates/full-web-expansion-accumulate/files/index.html'),'utf8');
  assert.ok(Buffer.byteLength(output,'utf8')>=12000);
  assert.match(output,/data-gameplay-system="combat"/);
  assert.match(output,/data-gameplay-system="progression"/);
  assert.doesNotMatch(output,/VIBE2_WEB_EXPANSION/);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('tiny copied expansion skeleton is rejected before a real additive fragment is accepted', async () => {
  const cwd=tempRoot();
  const seedFile=path.join(cwd,'seed-tiny-expansion.txt');
  const tinyFile=path.join(cwd,'tiny-expansion.txt');
  const realFile=path.join(cwd,'real-expansion.txt');
  const seedBody=Array.from({length:110},(_,i)=>`function seed${i}(s){s.score=(s.score||0)+${i%5};s.hp=Math.max(0,(s.hp||20)-0);return s}`).join('');
  const seed=`<!doctype html><html><body><button id="start">Start</button><canvas id="game"></canvas><script>let state={score:0,hp:20,wave:1};${seedBody}</script></body></html>`;
  const tiny='<section class="game-specific-system">...</section><script>(()=>{ /* real additive gameplay implementation */ })();</script>';
  const real=`<section data-gameplay-system="input-progress"></section><script>(()=>{const extra={};${Array.from({length:45},(_,i)=>`extra.m${i}=()=>{state.score+=${(i%4)+1};state.wave+=1;return state.score};`).join('')}window.addEventListener('pointerdown',()=>extra.m1());window.addEventListener('touchstart',()=>extra.m2(),{passive:true});localStorage.setItem('vibe2-tiny-expansion-test',JSON.stringify(state));})();</script>`;
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'tiny-expansion-reject'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(seedFile,['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:seed','---VIBE2_FILE_CONTENT---',seed,'---VIBE2_FILE_END---'].join('\n'));
  write(tinyFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',tiny,'---VIBE2_EXPANSION_END---'].join('\n'));
  write(realFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',real,'---VIBE2_EXPANSION_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[seedFile,tinyFile,realFile]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.fullWebExpansionStages,1);
  assert.equal(result.generation.repeatedIntermediateOutputs,1);
  assert.ok(result.generation.intermediateGrowthBytes[0]>=1200);
  const output=fs.readFileSync(path.join(cwd,'.vibe2/candidates/tiny-expansion-reject/files/index.html'),'utf8');
  assert.doesNotMatch(output,/game-specific-system/);
  assert.match(output,/data-gameplay-system="input-progress"/);
});

test('full web expansion whole-document response can become a larger seed before final acceptance', async()=>{
  const cwd=tempRoot();
  const seedFile=path.join(cwd,'seed-whole-expansion.txt');
  const wholeDocFile=path.join(cwd,'whole-doc-expansion.txt');
  const fragmentFile=path.join(cwd,'fragment-after-whole-doc.txt');
  const seedBody=Array.from({length:45},(_,i)=>`function seedBase${i}(s){s.score=(s.score||0)+${i%3};return s}`).join('');
  const seed=`<!doctype html><html><body><button id="start">Start</button><script>let state={score:0,hp:20,wave:1};${seedBody}</script></body></html>`;
  const largerBody=Array.from({length:105},(_,i)=>`function recoveredSystem${i}(s){s.score=(s.score||0)+1;s.wave=(s.wave||1)+${i%2};return s}`).join('');
  const larger=`<!doctype html><html><body><button id="start">Start</button><canvas></canvas><script>let state={score:0,hp:20,wave:1};${largerBody}addEventListener('pointerdown',()=>recoveredSystem1(state));</script></body></html>`;
  const fragment=`<section data-gameplay-system="progression"></section><script>(()=>{${Array.from({length:95},(_,i)=>`function extraProgress${i}(s){s.score+=1;s.wave+=1;s.gold=(s.gold||0)+${i%4};return s}`).join('')}function finish(){if(state.score>80)document.body.dataset.result='win';if(state.hp<=0)document.body.dataset.result='loss';localStorage.setItem('vibe2-whole-doc-recovery',JSON.stringify(state))}addEventListener('touchstart',finish,{passive:true});})();</script>`;
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-web-whole-expansion-seed'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(seedFile,['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:seed','---VIBE2_FILE_CONTENT---',seed,'---VIBE2_FILE_END---'].join('\n'));
  write(wholeDocFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',larger,'---VIBE2_EXPANSION_END---'].join('\n'));
  write(fragmentFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',fragment,'---VIBE2_EXPANSION_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[seedFile,wholeDocFile,fragmentFile]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.fullWebExpansionDocumentSeedRecoveries,1);
  assert.equal(result.codingMethod.fullWebExpansionDocumentSeedRecoveries,1);
  assert.deepEqual(result.changedFiles,['index.html']);
  const output=fs.readFileSync(path.join(cwd,'.vibe2/candidates/full-web-whole-expansion-seed/files/index.html'),'utf8');
  assert.ok(Buffer.byteLength(output,'utf8')>=12000);
  assert.match(output,/recoveredSystem104/);
  assert.match(output,/extraProgress94/);
});

test('full web expansion that redefines html body is classified and retried from the accumulated seed', async()=>{
  const cwd=tempRoot();
  const seedFile=path.join(cwd,'seed-invalid-expansion.txt');
  const invalidFile=path.join(cwd,'invalid-expansion.txt');
  const realFile=path.join(cwd,'real-expansion.txt');
  const finalFile=path.join(cwd,'final-invalid-expansion.txt');
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-web-invalid-expansion-retry'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const seed='<!doctype html><html><body><button id="play">Play</button><script>let state={score:0,hp:20,wave:1};</script></body></html>';
  const invalid='<html><body><section>wrong whole document shape</section></body></html>';
  const real=`<section data-gameplay-system="progression"></section><script>(()=>{${Array.from({length:55},(_,i)=>`function p${i}(){state.score+=${(i%5)+1};state.wave+=state.score%2;return state.score}`).join('')}window.addEventListener('pointerdown',()=>p1());})();</script>`;
  const finalBody=`<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><style>body{margin:0}canvas{touch-action:none;width:100%}</style></head><body><button id="play">Play</button><canvas id="game"></canvas><script>let state={score:0,hp:100,wave:1,gold:0,result:"playing"};${'function step(){state.score+=1;state.gold+=1;if(state.score>400)state.result="win";if(state.hp<=0)state.result="loss";}'.repeat(230)}function reset(){state={score:0,hp:100,wave:1,gold:0,result:"playing"}}addEventListener("pointerdown",step);addEventListener("touchstart",step,{passive:true});localStorage.setItem("vibe2-invalid-expansion",JSON.stringify(state));</script></body></html>`;
  write(seedFile,['VIBE2_FULL_FILE','PATH:index.html','---VIBE2_FILE_CONTENT---',seed,'---VIBE2_FILE_END---'].join('\n'));
  write(invalidFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',invalid,'---VIBE2_EXPANSION_END---'].join('\n'));
  write(realFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',real,'---VIBE2_EXPANSION_END---'].join('\n'));
  write(finalFile,['VIBE2_FULL_FILE','PATH:index.html','---VIBE2_FILE_CONTENT---',finalBody,'---VIBE2_FILE_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[seedFile,invalidFile,realFile,finalFile]});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.fullWebExpansionStages,1);
  assert.deepEqual(result.changedFiles,['index.html']);
  assert.equal(generationFailureClass(new Error('Web expansion은 html/body 전체 구조를 재정의할 수 없음')),'MALFORMED_OUTPUT');
  assert.equal(shouldRetryGenerationError(new Error('Web expansion은 html/body 전체 구조를 재정의할 수 없음')),true);
});

test('full web initial generation asks for a complete bounded seed before staged expansion',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/FULL_WEB_INITIAL_SEED_TARGET_MIN_BYTES=4200/);
  assert.match(workerSource,/FULL_WEB_INITIAL_SEED_TARGET_MAX_BYTES=6500/);
  assert.match(workerSource,/const FULL_WEB_TIMEOUT_MS=360000/);
  assert.match(workerSource,/const FULL_WEB_EXPANSION_TIMEOUT_MS=240000/);
  assert.match(workerSource,/const FULL_WEB_FINAL_RETRY_TIMEOUT_MS=300000/);
  assert.match(workerSource,/const FULL_WEB_MAX_PREDICT=4096/);
  assert.match(workerSource,/INITIAL SEED STRATEGY: on this first response, prioritize a COMPLETE CLOSED playable seed/);
  assert.match(workerSource,/final acceptance still requires at least \$\{fullWebTarget\.minBytes\} bytes/);
});

test('full web expansion context keeps only execution-critical prefix fields',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/const line=\(label\)=>promptText\.split\('\\n'\)\.find\(row=>row\.startsWith\(label\)\)\|\|''/);
  assert.match(workerSource,/line\('Engine:'\)/);
  assert.match(workerSource,/line\('Goal:'\)/);
  assert.match(workerSource,/line\('Allowed edit paths:'\)/);
  assert.match(workerSource,/line\('Full Web generation target after automatic expansion:'\)\|\|line\('Full Web generation target:'\)/);
  assert.doesNotMatch(workerSource,/const prefix=String\(basePrompt\?\?''\)\.split\('\\n=== FILE '\)\[0\]\.trimEnd\(\)/);
});

test('full web expansion prompt does not contain copyable placeholder implementation and counts only remaining expansion attempts',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.doesNotMatch(workerSource,/<section class="game-specific-system">\.\.\.<\/section>/);
  assert.doesNotMatch(workerSource,/\/\* real additive gameplay implementation \*\//);
  assert.match(workerSource,/const remainingStages=Math\.max\(1,maxAttempts-attempt\);/);
  assert.match(workerSource,/growth<800/);
});

test('final full web attempt keeps additive expansion until the accumulated candidate reaches validator scale', async () => {
  const cwd=tempRoot();
  const seedFile=path.join(cwd,'seed-final.txt');
  const expansion1=path.join(cwd,'expansion-final-1.txt');
  const expansion2=path.join(cwd,'expansion-final-2.txt');
  const finalFile=path.join(cwd,'final-expansion.txt');
  const workOrder=order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'full-web-final-synthesis'});
  workOrder.goal='FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축';
  workOrder.workerPolicy.fullFileRewriteAllowed=true;
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>prototype</body></html>\n');
  write(path.join(cwd,'design/demo/2026-09-18/design-revised.json'),JSON.stringify({content:{coreFun:'직접 조작 전투',coreLoop:['이동','전투','보상']}},null,2));
  write(path.join(cwd,'design/demo/2026-09-18/cycle-status.json'),JSON.stringify({baselineGate:{ready:true,state:'DESIGN_BASELINE_READY'}},null,2));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  const seed='<!doctype html><html><body><main id="game"><button id="start">Start</button><canvas></canvas></main><script>let state={score:0,hp:10,wave:1};function tick(){state.score+=1}</script></body></html>';
  const fragment1=`<section data-gameplay-system="combat"></section><script>(()=>{${Array.from({length:35},(_,i)=>`function combat${i}(s){s.score+=${(i%3)+1};s.hp=Math.max(0,s.hp-1);return s}`).join('')}window.addEventListener("pointerdown",()=>{combat1(state)});})();</script>`;
  const fragment2=`<section data-gameplay-system="progression"></section><script>(()=>{${Array.from({length:35},(_,i)=>`function progress${i}(s){s.wave+=1;s.gold=(s.gold||0)+${i%5};return s}`).join('')}window.addEventListener("touchstart",()=>{progress1(state);localStorage.setItem("vibe2-final-test",JSON.stringify(state))},{passive:true});})();</script>`;
  const finalFragment=`<section data-gameplay-system="result-save-mobile"></section><script>(()=>{${Array.from({length:120},(_,i)=>`function finalStage${i}(s){s.score+=${(i%7)+1};s.gold=(s.gold||0)+1;if(s.score>500)s.result="win";if(s.hp<=0)s.result="loss";return s}`).join('')}function resetFinal(){state.score=0;state.hp=100;state.wave=1;state.gold=0;state.result="playing";localStorage.setItem("vibe2-final-test",JSON.stringify(state))}window.addEventListener("keydown",e=>{if(e.key==="r")resetFinal()});})();</script>`;
  write(seedFile,['VIBE2_FULL_FILE','PATH:index.html','SUMMARY:seed','---VIBE2_FILE_CONTENT---',seed,'---VIBE2_FILE_END---'].join('\n'));
  write(expansion1,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',fragment1,'---VIBE2_EXPANSION_END---'].join('\n'));
  write(expansion2,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',fragment2,'---VIBE2_EXPANSION_END---'].join('\n'));
  write(finalFile,['VIBE2_WEB_EXPANSION','---VIBE2_EXPANSION_CONTENT---',finalFragment,'---VIBE2_EXPANSION_END---'].join('\n'));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[seedFile,expansion1,expansion2,finalFile]});
  assert.equal(result.generation.attempts,4);
  assert.equal(result.generation.fullWebExpansionStages,3);
  assert.equal(result.generation.fullWebFinalAdditiveExpansion,true);
  assert.equal(result.codingMethod.fullWebFinalAdditiveExpansion,true);
  assert.equal(result.generation.completionMode,'FULL_WEB_EXPANSION');
  assert.equal(result.generation.maxPredict,4096);
  assert.equal(result.generation.timeoutMs,240000);
  assert.deepEqual(result.changedFiles,['index.html']);
  const output=fs.readFileSync(path.join(cwd,'.vibe2/candidates/full-web-final-synthesis/files/index.html'),'utf8');
  assert.ok(Buffer.byteLength(output,'utf8')>=12000);
});

test('timeout partial JSON recovers only a complete edit object',()=>{
  const complete='{"summary":"repair","edits":[{"path":"index.html","find":">Play<","replace":">Continue<"}],"tests":["unfinished"';
  const recovered=recoverPartialJsonEdit(complete);
  assert.deepEqual(recovered.edits,[{path:'index.html',find:'>Play<',replace:'>Continue<'}]);
  assert.deepEqual(recovered.newFiles,[]);
  assert.deepEqual(recovered.replaceFiles,[]);

  const truncated='{"edits":[{"path":"index.html","find":">Play<","replace":">Cont';
  assert.equal(recoverPartialJsonEdit(truncated),null);

  const noEdits='{"summary":"still thinking","tests":[';
  assert.equal(recoverPartialJsonEdit(noEdits),null);
});

test('timeout partial recovery stays behind existing exact-match and semantic validation',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/recoverPartialJsonEdit\(partialRecoveryOutput,\{reason:partialRecoveryClass==='MALFORMED_OUTPUT'\?'malformed':'timeout'\}\)/);
  assert.match(workerSource,/applyExactEdits\(sourceRoot,candidate\.edits,\{dryRun:true\}\)/);
  assert.match(workerSource,/candidateValidator==='function'\?candidateValidator\(candidate\):null/);
  assert.match(workerSource,/VIBE2_TIMEOUT_PARTIAL_EDIT_REJECTED/);
});

test('timeout partial recovery is persisted in coding method and immutable worker evidence',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/partialTimeoutRecovery:generation\.partialTimeoutRecovery===true/);
  assert.match(workflowSource,/baseCodingMethod\?\.partialTimeoutRecovery===true\?'coding-timeout-partial-recovery:YES'/);
});

test('zero-output focused Roblox Studio recovery bounds oversized build-up guidance below the 8K context threshold',()=>{
  const sourceRoot=tempRoot();
  const relative='client/Game.client.luau';
  write(path.join(sourceRoot,relative),[
    'local TweenService=game:GetService("TweenService")',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)',
    'return panel'
  ].join('\n')+'\n');
  const external=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions=1/1; sourcePrinciples=1; validationOnly=0; truncation=FORBIDDEN',
    '[EXTERNAL_LEARNING source-a]',
    'DISPOSITION=visual-feedback:APPLIED_GAME_SOURCE;GAME=demo;TARGET=ROBLOX;DOMAINS=GAMEPLAY_HUD;GENRE_MOOD=demo',
    'APPLY=id=visual-feedback;lesson=keep combat feedback readable;apply=bind visible feedback to current state',
    '[END_EXTERNAL_LEARNING source-a]',
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  const huge='connected presentation detail '.repeat(900);
  const directive=[
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=demo-g2 primaryFocus=PRESENTATION',
    'gameIdentity=demo survival',
    'primaryGoal=make combat presentation readable',
    'implementationUnit='+huge,
    ...Array.from({length:8},(_,index)=>'sourceAnchors='+relative+':'+(index+1)+' METHOD Visual'+index+' CURRENT=weak INTENDED='+huge+' ACCEPT=visible'),
    'contentTheme='+huge,
    'contentCompletionAcceptance='+huge,
    'visual='+huge,
    'platform='+huge,
    'preserve=SAVE_KEYS|DAMAGE_VALUES|PROGRESSION',
    'acceptance=VISIBLE_NATIVE_DELTA',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]'
  ].join('\n');
  const prompt=[
    'Engine: roblox',
    'Goal: [STUDIO_QUALITY_EVOLUTION] [PRESENTATION_PASS:ASSET_ADAPTATION] improve real visible Roblox presentation',
    external,
    directive,
    'Allowed edit paths: '+relative,
    '=== FILE '+relative+' [EDITABLE] ===',
    fs.readFileSync(path.join(sourceRoot,relative),'utf8')
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 첫 출력 시간 초과: 120000ms'),
    responsibleFiles:[relative],
    sourceRoot
  });
  assert.ok(focused);
  assert.equal(verifiedExternalLearningBlockFromPrompt(focused.prompt),external);
  assert.match(focused.prompt,/primaryGoal=make combat presentation readable/);
  assert.match(focused.prompt,/preserve=SAVE_KEYS\|DAMAGE_VALUES\|PROGRESSION/);
  assert.match(focused.prompt,/VISIBLE_NATIVE_DELTA/);
  assert.ok(Buffer.byteLength(focused.prompt,'utf8')<19000);
  assert.equal(sourcePromptContextWindow(focused.prompt,{baseContextWindow:8192,maxPredict:768}),8192);
});

test('zero-output timeout keeps focused recovery enabled for studio build-up',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/const zeroOutputTimeoutRecovery=!allowFullRewrite/);
  assert.match(workerSource,/&&\s*!zeroOutputTimeoutRecovery\b/);
  assert.match(workerSource,/\(!studioExpansion\|\|studioFocusedSourceRepair\|\|zeroOutputTimeoutRecovery\|\|unityStudioTimeoutFocusedRecovery\|\|robloxZeroOutputTimeoutFocusedRecoveryActive\|\|assetDevelopmentFocusedGraphics\)/);
  assert.match(workerSource,/VIBE2_ZERO_OUTPUT_TIMEOUT_FOCUSED_RECOVERY/);
});

test('zero-output model stalls use first-output deadline and stop after two empty timeouts',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/MODEL_FIRST_OUTPUT_TIMEOUT_MS=Math\.max\(30000,Math\.min\(DEFAULT_TIMEOUT_MS,Number\(process\.env\.VIBE2_MODEL_FIRST_OUTPUT_TIMEOUT_MS\|\|120000\)\)\)/);
  assert.match(workerSource,/ZERO_OUTPUT_RETRY_TIMEOUT_MS=120000/);
  assert.match(workerSource,/SOURCE_CANDIDATE_INITIAL_PROMPT_BYTES=64000/);
  assert.match(workerSource,/SOURCE_CANDIDATE_COMPACT_CONTEXT_WINDOW=STANDARD_GAME_SOURCE_CONTEXT_WINDOW/);
  assert.match(workerSource,/sourceCandidatePressureInitial=!allowFullRewrite[\s\S]*?&&!assetDevelopmentLane/);
  assert.match(workerSource,/Ollama 첫 출력 시간 초과/);
  assert.match(workerSource,/VIBE2_MODEL_FIRST_OUTPUT_MS=/);
  assert.match(workerSource,/VIBE2_MODEL_GENERATION_DURATION_MS=/);
  assert.match(workerSource,/VIBE2_ZERO_OUTPUT_TIMEOUT_STREAK/);
  assert.match(workerSource,/consecutiveZeroOutputTimeouts>=2/);
  assert.match(workerSource,/VIBE2_ZERO_OUTPUT_TIMEOUT_CIRCUIT_OPEN/);
  assert.match(workerSource,/priorFailureClass==='TIMEOUT'&&!clean\(lastRaw\)[\s\S]*?ZERO_OUTPUT_RETRY_TIMEOUT_MS/);
});

test('Unity Studio timeout recovery pins one exact responsible file before another large model retry',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/const UNITY_STUDIO_FOCUSED_TIMEOUT_MS=120000/);
  assert.match(source,/const unityStudioTimeoutFocusedRecovery=!allowFullRewrite[\s\S]*?target==='unity'[\s\S]*?studioExpansion[\s\S]*?priorFailureClass==='TIMEOUT'/);
  assert.match(source,/VIBE2_UNITY_STUDIO_TIMEOUT_FOCUSED_RECOVERY/);
  assert.match(source,/const focusedReplaceTimeoutMs=unityStudioTimeoutFocusedRecovery[\s\S]*?\?UNITY_STUDIO_FOCUSED_TIMEOUT_MS/);
});

test('Unity Studio timeout focused prompt cannot drift to a read-only UnityWebFloorGame path',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'unity-games/demo');
  const gameCore='Assets/Scripts/GameCore.cs';
  const runtimeBootstrap='Assets/Scripts/RuntimeBootstrap.cs';
  write(path.join(sourceRoot,gameCore),'public sealed class GameCore { public int Score = 1; }\n');
  write(path.join(sourceRoot,runtimeBootstrap),'public sealed class RuntimeBootstrap { public bool Ready = false; }\n');
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: [STUDIO_QUALITY_EVOLUTION] improve the existing Unity gameplay implementation',
    'Allowed edit paths: '+gameCore+', '+runtimeBootstrap,
    '=== FILE '+gameCore+' [EDITABLE] ===',
    'public sealed class GameCore { public int Score = 1; }',
    '=== FILE '+runtimeBootstrap+' [EDITABLE] ===',
    'public sealed class RuntimeBootstrap { public bool Ready = false; }',
    '=== FILE Assets/Scripts/UnityWebFloorGame.cs [READ-ONLY IMPACT CONTEXT] ===',
    'public sealed class UnityWebFloorGame { }'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:[gameCore,runtimeBootstrap],
    sourceRoot
  });
  assert.ok(focused);
  assert.ok([gameCore,runtimeBootstrap].includes(focused.spec.path));
  assert.match(focused.prompt,/Exact writable path:/);
  assert.doesNotMatch(focused.prompt,/Exact writable path: .*UnityWebFloorGame/);
  assert.match(focused.prompt,/Do NOT return path or find/);
});

test('focused retry derives exact unique find anchors from writable source',()=>{
  const base=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: web',
    'Goal: repair play interaction',
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<main id="game">',
    '  <button id="play">Play</button>',
    '  <canvas id="stage"></canvas>',
    '</main>',
    '<script>',
    'const playButton=document.getElementById("play");',
    'playButton.addEventListener("click",()=>startGame());',
    'function startGame(){ state.running=true; }',
    '</script>'
  ].join('\n');
  const anchors=exactRetryAnchorSuggestions(base,{max:3});
  assert.ok(anchors.length>=1);
  assert.ok(anchors.every(value=>base.includes(value)));
  assert.equal(new Set(anchors).size,anchors.length);
  const retry=buildGenerationRetryPrompt(base,{
    allowFullRewrite:false,
    error:new Error('edit find 불일치: index.html'),
    responsibleFiles:['index.html'],
    attempt:2
  });
  assert.match(retry,/EXACT FIND ANCHOR OPTIONS/);
  assert.match(retry,/ANCHOR_1:/);
  assert.match(retry,/Use exactly one EXACT FIND ANCHOR OPTION/i);
});

test('first edit-match failure fast-escalates attempt two to exact replace-only recovery',async()=>{
  const cwd=tempRoot();
  const bad=path.join(cwd,'edit-match-bad.json');
  const good=path.join(cwd,'edit-match-focused.json');
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'edit-match-fast-escalation'
  }),null,2));
  write(bad,JSON.stringify({edits:[{path:'index.html',find:'<button id="missing">Play</button>',replace:'<button id="missing">Continue</button>'}],newFiles:[],replaceFiles:[]}));
  write(good,JSON.stringify({replace:'<button id="play">Continue</button>'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedFinalRetry,true);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.equal(result.generation.completionMode,'JSON_REPLACE_ONLY');
  assert.equal(result.generation.maxPredict,384);
  assert.equal(result.generation.timeoutMs,240000);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('full web progressive credit requires sustained real growth and keeps 12KB gate',()=>{
  assert.equal(fullWebProgressCreditEligible({accumulatedBytes:5915,minBytes:12000,growthBytes:[1736,1736,1736],repeatedOutputs:0,currentMax:4,attempt:4,fakeResponseCount:0}),true);
  assert.equal(fullWebProgressCreditEligible({accumulatedBytes:12000,minBytes:12000,growthBytes:[1736,1736],repeatedOutputs:0,currentMax:4,attempt:4,fakeResponseCount:0}),false);
  assert.equal(fullWebProgressCreditEligible({accumulatedBytes:5915,minBytes:12000,growthBytes:[900,1736],repeatedOutputs:0,currentMax:4,attempt:4,fakeResponseCount:0}),false);
  assert.equal(fullWebProgressCreditEligible({accumulatedBytes:5915,minBytes:12000,growthBytes:[1736,1736],repeatedOutputs:1,currentMax:4,attempt:4,fakeResponseCount:0}),false);
  assert.equal(fullWebProgressCreditEligible({accumulatedBytes:5915,minBytes:12000,growthBytes:[1736,1736],repeatedOutputs:0,currentMax:8,attempt:8,fakeResponseCount:0}),false);
});
test('focused replace-only pins exact path and anchor while model emits only replacement',()=>{
  const base=[
    'Goal: repair play interaction',
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    'const playButton=document.getElementById("play");',
    'playButton.addEventListener("click",()=>startGame());',
    'function startGame(){ state.running=true; }'
  ].join('\n');
  const spec=focusedReplaceOnlySpec(base,{responsibleFiles:['index.html']});
  const alternate=focusedReplaceOnlySpec(base,{responsibleFiles:['index.html'],anchorIndex:1});
  assert.ok(spec);
  assert.ok(alternate);
  assert.equal(spec.path,'index.html');
  assert.equal(alternate.path,'index.html');
  assert.ok(base.includes(spec.find));
  assert.ok(base.includes(alternate.find));
  assert.notEqual(alternate.find,spec.find);
  const focused=buildFocusedReplaceOnlyPrompt(base,{error:new Error('timeout'),responsibleFiles:['index.html']});
  assert.ok(focused);
  assert.match(focused.prompt,/Do NOT return path or find/);
  assert.match(focused.prompt,/Return exactly one JSON object with exactly one key named "replace"/);
  const normalized=normalizeFocusedReplaceOnly(JSON.stringify({replace:'const playButton=document.getElementById("play") ?? document.body;'}),focused.spec);
  assert.equal(normalized.edits.length,1);
  assert.equal(normalized.edits[0].path,'index.html');
  assert.equal(normalized.edits[0].find,focused.spec.find);
  assert.notEqual(normalized.edits[0].replace,focused.spec.find);
});

test('focused replace-only prioritizes primary target symbols in compressed Web source',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const source='<!doctype html><script>const CONFIG={mode:"defense"}; function helper(){return 1} function actDefense(i){if(i===0){state.towers++;}else{state.power++;}} const footer=1;</script>';
  write(path.join(sourceRoot,'index.html'),source);
  const prompt=['Goal: repair tower placement input','Allowed edit paths: index.html','','=== FILE index.html [EDITABLE] ===',source].join('\n');
  const spec=focusedReplaceOnlySpec(prompt,{responsibleFiles:['index.html'],sourceRoot,preferredTargets:['actDefense']});
  assert.ok(spec);
  assert.equal(spec.path,'index.html');
  assert.match(spec.find,/^function actDefense\(i\)\{$/);
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{responsibleFiles:['index.html'],sourceRoot,preferredTargets:['actDefense']});
  assert.equal(focused.spec.find,spec.find);
  assert.match(focused.prompt,/tower placement input/);
});

test('focused replace-only selects a concrete anchor across multiple responsible files',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'system-root');
  write(path.join(sourceRoot,'tools/system.mjs'),[
    'export function inspectSignal(signal){',
    '  return signal === "repeat" ? "repair" : "healthy";',
    '}'
  ].join('\n'));
  write(path.join(sourceRoot,'qa/system.test.mjs'),[
    'const expectedState = "repair";',
    'assert.equal(inspectSignal("repeat"), expectedState);'
  ].join('\n'));
  const prompt=[
    'Goal: repair repeated system routing without changing authority',
    'Allowed edit paths: tools/system.mjs, qa/system.test.mjs',
    '',
    '=== FILE tools/system.mjs [EDITABLE] ===',
    'export function inspectSignal(signal){',
    '  return signal === "repeat" ? "repair" : "healthy";',
    '}',
    '',
    '=== FILE qa/system.test.mjs [EDITABLE] ===',
    'const expectedState = "repair";',
    'assert.equal(inspectSignal("repeat"), expectedState);'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:['tools/system.mjs','qa/system.test.mjs'],
    sourceRoot
  });
  assert.ok(focused);
  assert.ok(['tools/system.mjs','qa/system.test.mjs'].includes(focused.spec.path));
  assert.ok(fs.readFileSync(path.join(sourceRoot,focused.spec.path),'utf8').includes(focused.spec.find));
  assert.match(focused.prompt,/Do NOT return path or find/);
  assert.doesNotMatch(focused.prompt,/EXACT_ALLOWED_PATH|EXACT_UNIQUE_SOURCE_TEXT|MINIMAL_REAL_REPLACEMENT/);
});

test('minified focused repair can pin a worker-owned GAME_CONFIG anchor',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  const source='<!doctype html><html><body><script>window.GAME_CONFIG={id:"demo",mode:"repair",hp:100,gameplayMechanics:["pointer-input","restart"]}</script><script src="/web-games/_shared/vibe2-final.js"></script></body></html>';
  write(path.join(sourceRoot,'index.html'),source);
  const prompt=['Allowed edit paths: index.html','','=== FILE index.html [EDITABLE] ===',source].join('\n');
  const anchors=exactRetryAnchorSuggestions(prompt,{max:3,sourceRoot,responsibleFiles:['index.html']});
  assert.ok(anchors.some(value=>value.includes('window.GAME_CONFIG')));
  assert.ok(anchors.every(value=>source.includes(value)));
});

test('focused Web repair keeps target selection on the first attempt before causal replace-only recovery',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'focused-first.json');
  const workOrder=order({
    target:'web',
    root:'web-games/demo',
    responsibleFiles:['web-games/demo/index.html'],
    taskId:'focused-first-attempt'
  });
  workOrder.goal='[WEB_REPAIR] repair the existing play control without changing gameplay balance';
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({edits:[{path:'index.html',find:'>Play<',replace:'>Continue<'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.focusedReplaceOnly,false);
  assert.equal(result.generation.focusedFirstAttemptFastPath,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT_PARTIAL');
  assert.equal(result.generation.focusedFirstEditEarlyStop,true);
  assert.equal(result.generation.partialTimeoutRecovery,false);
  assert.equal(result.generation.maxPredict,1024);
  assert.equal(result.codingMethod.focusedFirstAttemptFastPath,false);
  assert.equal(result.codingMethod.focusedFirstEditEarlyStop,true);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/focused-first-attempt/files/index.html'),'utf8'),/Continue/);
});

test('retried Web task reuses prior focused generation evidence on the first attempt',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'focused-history-reuse.json');
  const workOrder=order({
    target:'web',
    root:'web-games/demo',
    responsibleFiles:['web-games/demo/index.html'],
    taskId:'focused-history-reuse'
  });
  workOrder.goal='continue the existing game implementation without changing protected gameplay values';
  workOrder.selectedTask={
    retries:1,
    evidence:[
      'coding-focused-replace-only:YES',
      'coding-generation-attempts:2',
      'candidate-sha:0123456789abcdef0123456789abcdef01234567'
    ]
  };
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({edits:[{path:'index.html',find:'>Play<',replace:'>Continue<'}],newFiles:[],replaceFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.focusedWebRepair,true);
  assert.equal(result.generation.completionMode,'JSON_EDIT_PARTIAL');
  assert.equal(result.generation.focusedFirstEditEarlyStop,true);
  assert.equal(result.generation.maxPredict,1024);
  assert.equal(result.generation.contextWindow,32768);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/focused-history-reuse/files/index.html'),'utf8'),/Continue/);
});

test('focused history is not reused without a prior material candidate',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'focused-history-no-candidate.json');
  const workOrder=order({
    target:'web',
    root:'web-games/demo',
    responsibleFiles:['web-games/demo/index.html'],
    taskId:'focused-history-no-candidate'
  });
  workOrder.selectedTask={
    retries:1,
    evidence:['coding-focused-replace-only:YES','coding-generation-attempts:2']
  };
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({summary:'update',expectedEffect:'visible change',edits:[{path:'index.html',find:'>Play<',replace:'>Continue<'}],newFiles:[],replaceFiles:[],tests:['button']}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.focusedWebRepair,false);
  assert.equal(result.generation.completionMode,'JSON_EDIT');
  assert.equal(result.generation.focusedFirstEditEarlyStop,false);
});

test('focused replace string recovery is exported to immutable worker telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/focusedReplaceStringRecovery:generation\.focusedReplaceStringRecovery===true/);
  assert.match(workflowSource,/coding-focused-replace-string-recovery:YES/);
});

test('focused first-attempt fast path is exported to immutable worker telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/focusedFirstAttemptFastPath:generation\.focusedFirstAttemptFastPath===true/);
  assert.match(workflowSource,/coding-focused-replace-only:YES/);
  assert.match(workflowSource,/coding-focused-first-attempt-fast-path:YES/);
});

test('focused Web repair accepts the first complete edit boundary without marking a timeout recovery',async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'focused-first-edit.json');
  const workOrder=order({
    target:'web',
    root:'web-games/demo',
    responsibleFiles:['web-games/demo/index.html'],
    taskId:'focused-first-edit-boundary'
  });
  workOrder.goal='[WEB_REPAIR] repair the existing play control without changing gameplay balance';
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,'{"edits":[{"path":"index.html","find":">Play<","replace":">Continue<"}]');
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.completionMode,'JSON_EDIT_PARTIAL');
  assert.equal(result.generation.focusedFirstEditEarlyStop,true);
  assert.equal(result.generation.partialTimeoutRecovery,false);
  assert.equal(result.codingMethod.focusedFirstEditEarlyStop,true);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/focused-first-edit-boundary/files/index.html'),'utf8'),/Continue/);
});

test('focused first-edit stream contract is persisted to immutable worker telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/focusedFirstEditEarlyStop:generation\.focusedFirstEditEarlyStop===true/);
  assert.match(workflowSource,/coding-focused-first-edit-early-stop:YES/);
});

test('focused no-op retry keeps speculative base budget but grants only targeted credit in worker loop',()=>{
  assert.equal(generationAttemptBudget({allowFullRewrite:false,variant:'speculative-1'}),2);
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/VIBE2_FOCUSED_REPLACE_NOOP_CREDIT/);
  assert.match(workerSource,/focusedReplaceAnchorCursor\+=1/);
  assert.match(workerSource,/focusedReplaceNoOpCreditUsed=true/);
});

test('primary focused Roblox recovery consumes the configured fourth attempt without expanding the retry budget',()=>{
  assert.equal(generationAttemptBudget({allowFullRewrite:false,variant:'primary'}),4);
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/focusedPrimaryBudgetRetry=!allowFullRewrite&&focusedReplaceOnly&&!speculativeVariant&&focusedFinalRetryAllowed\(error\)&&attempt<maxAttempts/);
  assert.match(workerSource,/VIBE2_FOCUSED_PRIMARY_BUDGET_RETRY/);
  assert.match(workerSource,/hasAnother=.*focusedPrimaryBudgetRetry/);
});

test('Roblox studio visual-domain failures consume the remaining configured causal recovery attempt',()=>{
  assert.equal(generationAttemptBudget({allowFullRewrite:false,variant:'primary'}),4);
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/studioCausalRecoveryClass=studioExpansion&&\([\s\S]*ROBLOX_VISUAL_DOMAINS[\s\S]*ROBLOX_VISUAL_MOTION/);
  assert.match(workerSource,/studioCausalRecoveryClass&&attempt>=maxAttempts&&attempt<configuredBaseMaxAttempts/);
});

test('focused replace recovery salvages a complete replace string from an unfinished outer JSON object',()=>{
  const spec={path:'index.html',find:'<button id="play">Play</button>'};
  const raw='{"replace":"<button id=\\\"play\\\">Continue</button>"\n';
  const recovered=recoverFocusedReplaceOnly(raw,spec);
  assert.ok(recovered);
  assert.equal(recovered.edits[0].path,'index.html');
  assert.equal(recovered.edits[0].find,spec.find);
  assert.equal(recovered.edits[0].replace,'<button id="play">Continue</button>');
  assert.equal(recoverFocusedReplaceOnly('{"replace":"<button id=\\\"play\\\">Cont',spec),null);
  assert.equal(recoverFocusedReplaceOnly('{"replace":"COMPLETE_REPLACEMENT_SOURCE_SNIPPET"',spec),null);
  assert.equal(recoverFocusedReplaceOnly(JSON.stringify({replace:spec.find}).slice(0,-1),spec),null);
});

test('focused Web repair recovers malformed focused replacement when the replace string is complete',async()=>{
  const cwd=tempRoot();
  const malformed=path.join(cwd,'malformed-first.txt');
  const focusedMalformed=path.join(cwd,'focused-malformed.txt');
  const workOrder=order({
    target:'web',
    root:'web-games/demo',
    responsibleFiles:['web-games/demo/index.html'],
    taskId:'focused-string-recovery'
  });
  workOrder.goal='[WEB_REPAIR] 기존 플레이 버튼 동작을 직접 보강';
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body>\n<button id="play">Play</button>\n</body></html>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(malformed,'not-json');
  write(focusedMalformed,'{"replace":"<button id=\\\"play\\\">Continue</button>"\n');
  const result=await runVibe2SourceWorker({cwd,responseFiles:[malformed,focusedMalformed]});
  assert.equal(result.generation.attempts,2);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.equal(result.generation.focusedReplaceStringRecovery,true);
  assert.equal(result.codingMethod.focusedReplaceStringRecovery,true);
  assert.deepEqual(result.changedFiles,['index.html']);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/focused-string-recovery/files/index.html'),'utf8'),/Continue/);
});

test('focused replace-only rejects unchanged replacement and supports early completion',()=>{
  const spec={path:'index.html',find:'const state={running:false};'};
  assert.throws(()=>normalizeFocusedReplaceOnly(JSON.stringify({replace:spec.find}),spec),/변경 없는 edit/);
  assert.throws(()=>normalizeFocusedReplaceOnly(JSON.stringify({replace:'COMPLETE_REPLACEMENT_SOURCE_SNIPPET'}),spec),/placeholder 금지/);
  const focused=buildFocusedReplaceOnlyPrompt([
    'Goal: repair play state',
    'Allowed edit paths: index.html',
    '=== FILE index.html [EDITABLE] ===',
    spec.find
  ].join('\n'),{responsibleFiles:['index.html']});
  assert.ok(focused);
  assert.doesNotMatch(focused.prompt,/COMPLETE_REPLACEMENT_SOURCE_SNIPPET/);
  assert.match(focused.prompt,/exactly one key named "replace"/);
  assert.equal(modelResponseComplete(JSON.stringify({replace:'const state={running:true};'}),'JSON_REPLACE_ONLY'),true);
  assert.equal(modelResponseComplete('{"replace":','JSON_REPLACE_ONLY'),false);
});
test('exact retry anchors verify uniqueness against the full responsible source',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'web-games/demo');
  write(path.join(sourceRoot,'index.html'),[
    '<main>',
    'const duplicateAnchor=()=>state.ready;',
    '<section>middle</section>',
    'const duplicateAnchor=()=>state.ready;',
    'const trulyUniqueAnchor=()=>state.running;',
    '</main>'
  ].join('\n'));
  const prompt=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    'const duplicateAnchor=()=>state.ready;',
    'const trulyUniqueAnchor=()=>state.running;'
  ].join('\n');
  const anchors=exactRetryAnchorSuggestions(prompt,{max:3,sourceRoot,responsibleFiles:['index.html']});
  assert.equal(anchors.includes('const duplicateAnchor=()=>state.ready;'),false);
  assert.equal(anchors.includes('const trulyUniqueAnchor=()=>state.running;'),true);
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('edit find 불일치: index.html'),
    responsibleFiles:['index.html'],
    attempt:2,
    sourceRoot
  });
  assert.doesNotMatch(retry,/ANCHOR_\d+:.*duplicateAnchor/);
  assert.match(retry,/trulyUniqueAnchor/);
});

test('exact retry anchors exclude repeated and structural-only lines',()=>{
  const base=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<div>',
    'same();',
    'same();',
    '</div>',
    'const uniqueHandler=()=>{ state.ready=true; };'
  ].join('\n');
  const anchors=exactRetryAnchorSuggestions(base,{max:3});
  assert.equal(anchors.includes('same();'),false);
  assert.equal(anchors.includes('const uniqueHandler=()=>{ state.ready=true; };'),true);
});

test('focused retry prompt never references focusedFinal before it is initialized',()=>{
  const base=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: web',
    'Goal: repair runtime interaction',
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<button id="play">Play</button>'
  ].join('\n');
  assert.doesNotThrow(()=>buildGenerationRetryPrompt(base,{
    allowFullRewrite:false,
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:['index.html'],
    attempt:2
  }));
  const retry=buildGenerationRetryPrompt(base,{
    allowFullRewrite:false,
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:['index.html'],
    attempt:2
  });
  assert.match(retry,/only top-level key is "edits"/);
  assert.doesNotMatch(retry,/EXACT_ALLOWED_PATH|EXACT_UNIQUE_SOURCE_TEXT|MINIMAL_REAL_REPLACEMENT/);
});

test('first timeout escalates attempt two directly to compact focused retry',()=>{
  const base=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<button id="play">Play</button>',
    '',
    '=== FILE config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.CONFIG={x:1};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{allowFullRewrite:false,error:new Error('Ollama 응답 시간 초과: 240000ms'),responsibleFiles:['index.html'],attempt:2});
  assert.match(retry,/exceeded the time budget/);
  assert.match(retry,/FINAL FOCUSED RETRY/);
  assert.doesNotMatch(retry,/config\.js/);
  assert.match(retry,/Recovery context intentionally contains only writable FILE blocks/);
  assert.match(retry,/Start immediately with the JSON object/);
  assert.doesNotMatch(retry,/EXACT_ALLOWED_PATH|EXACT_UNIQUE_SOURCE_TEXT|MINIMAL_REAL_REPLACEMENT/);
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/timeoutFastEscalation=!allowFullRewrite&&attempt>=2&&priorFailureClass==='TIMEOUT'/);
  assert.match(workerSource,/focusedFinal\?JSON_FINAL_RETRY_MAX_PREDICT/);
  assert.match(workerSource,/focusedFinal\?JSON_FINAL_RETRY_TIMEOUT_MS/);
});

test('focused minimal JSON retry is persisted to immutable worker evidence',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/focusedMinimalJsonContract:generation\.focusedFinalRetry===true&&!allowFullRewrite/);
  assert.match(workflowSource,/coding-focused-minimal-json:YES/);
  assert.match(workflowSource,/coding-focused-final-retry:YES/);
});

test('timeout retry drops oversized guidance prefix and keeps only execution-critical context',()=>{
  const base=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: web',
    'Goal: repair the play button',
    'VERIFIED_MEMORY_BLOB:'+ 'x'.repeat(20000),
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<button id="play">Play</button>',
    '',
    '=== FILE config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.CONFIG={x:1};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{allowFullRewrite:false,error:new Error('Ollama 응답 시간 초과: 240000ms'),responsibleFiles:['index.html'],attempt:2});
  assert.match(retry,/Engine: web/);
  assert.match(retry,/Goal: repair the play button/);
  assert.match(retry,/Allowed edit paths: index\.html/);
  assert.match(retry,/=== FILE index\.html \[EDITABLE\] ===/);
  assert.doesNotMatch(retry,/VERIFIED_MEMORY_BLOB/);
  assert.doesNotMatch(retry,/config\.js/);
  assert.ok(Buffer.byteLength(retry,'utf8')<9000);
});

test('timeout final retry prompt strips read-only context and asks for one compact real edit',()=>{
  const base=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<button id="play">Play</button>',
    '',
    '=== FILE config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.CONFIG={x:1};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{allowFullRewrite:false,error:new Error('Ollama 응답 시간 초과: 240000ms'),responsibleFiles:['index.html'],attempt:3});
  assert.match(retry,/exceeded the time budget/);
  assert.match(retry,/FINAL FOCUSED RETRY/);
  assert.doesNotMatch(retry,/config\.js/);
  assert.match(retry,/output one JSON object with only the "edits" key/);
  assert.doesNotMatch(retry,/EXACT_ALLOWED_PATH|EXACT_UNIQUE_SOURCE_TEXT|MINIMAL_REAL_REPLACEMENT/);
});

test('generation recovery remains bounded and keeps strict output contracts', () => {
  assert.equal(shouldRetryGenerationError(new Error('Ollama 응답 시간 초과: 540000ms')), true);
  assert.equal(shouldRetryGenerationError(new Error('모델 JSON 파싱 실패')), true);
  assert.equal(shouldRetryGenerationError(new Error('unsupported target')), false);
  const full = buildGenerationRetryPrompt('base', { allowFullRewrite:true, error:new Error('전체 교체 파일 크기 오류: index.html') });
  assert.match(full, /MUST begin with VIBE2_FULL_FILE/);
  assert.match(full, /MUST end with ---VIBE2_FILE_END---/);
  assert.match(full, /12000-24000 UTF-8 bytes/);
  assert.match(full, /hard safety range remains 1800-260000 UTF-8 bytes/);
  assert.match(full, /MUST reach at least 12000 bytes/);
  assert.match(full, /substantial executable JavaScript/);
  const raised = buildGenerationRetryPrompt('Full Web generation target: 18000-36000 UTF-8 bytes.', { allowFullRewrite:true, error:new Error('전체 교체 파일 크기 오류: index.html') });
  assert.match(raised, /MUST reach at least 18000 bytes/);
  assert.match(raised, /at or below 36000 bytes/);
  const json = buildGenerationRetryPrompt('base', { allowFullRewrite:false, error:new Error('JSON') });
  assert.match(json, /strict JSON object only/);
  assert.match(json, /No markdown/);
});

test('full web bounded fallback keeps largest partial telemetry in the coding method',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/bestFullWebFallbackRaw/);
  assert.match(workerSource,/fullWebFallbackBestPartialBytes:Number\(generation\.fullWebFallbackBestPartialBytes\|\|0\)/);
  assert.match(workerSource,/\['SPATIAL_BLUEPRINT','INTERFACE_BLUEPRINT','FULL_REWRITE_SIZE','TIMEOUT','MALFORMED_OUTPUT'\]\.includes\(generationFailureClass\(error\)\)/);
});

test('full web retry compacts oversized guidance and reuses the largest prior partial',()=>{
  const previous=[
    'VIBE2_FULL_FILE',
    'PATH:index.html',
    '---VIBE2_FILE_CONTENT---',
    '<!doctype html><html><body><script>'+ 'let score=0;'.repeat(650)
  ].join('\n');
  const base=[
    'You are the Vibe2 game source worker. Return exactly one raw VIBE2_FULL_FILE envelope. Do not return JSON.',
    'Engine: web',
    'Goal: FULL_WEB_GAME_REBUILD 실제 웹게임으로 재구축',
    'VERIFIED_MEMORY_BLOB:'+ 'x'.repeat(24000),
    'Allowed edit paths: index.html',
    'Full Web generation target: 12000-24000 UTF-8 bytes.',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<!doctype html><html><body>prototype</body></html>',
    '',
    '=== FILE config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.CONFIG={large:true};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{allowFullRewrite:true,error:new Error('Ollama 응답 시간 초과: 360000ms'),responsibleFiles:['index.html'],attempt:2,previousOutput:previous});
  assert.match(retry,/Engine: web/);
  assert.match(retry,/Goal: FULL_WEB_GAME_REBUILD/);
  assert.match(retry,/Full Web generation target: 12000-24000 UTF-8 bytes/);
  assert.match(retry,/BEGIN_PREVIOUS_FULL_WEB_CANDIDATE/);
  assert.doesNotMatch(retry,/VERIFIED_MEMORY_BLOB/);
  assert.doesNotMatch(retry,/config\.js/);
  assert.ok(Buffer.byteLength(retry,'utf8')<20000);
});

test('full web expansion whole-document recovery is observable in coding telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/VIBE2_FULL_WEB_EXPANSION_DOCUMENT_SEED_RECOVERED/);
  assert.match(workerSource,/fullWebExpansionDocumentSeedRecoveries:Number\(generation\.fullWebExpansionDocumentSeedRecoveries\|\|0\)/);
});

test('full web retry prompt compaction is observable in source telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/VIBE2_FULL_WEB_RETRY_PROMPT_BYTES/);
  assert.match(workerSource,/fullWebRetryPromptCompacted:generation\.fullWebRetryPromptCompacted===true/);
  assert.match(workflowSource,/coding-full-web-retry-prompt-compacted:YES/);
});

test('full web recovery carries the previous undersized candidate forward for expansion', () => {
  const previous = [
    'VIBE2_FULL_FILE',
    'PATH:index.html',
    '---VIBE2_FILE_CONTENT---',
    '<!doctype html><html><body><canvas id="game"></canvas><script>let hp=10;</script></body></html>',
    '---VIBE2_FILE_END---'
  ].join('\n');
  const retry = buildGenerationRetryPrompt(
    'Full Web generation target: 12000-24000 UTF-8 bytes.',
    {
      allowFullRewrite:true,
      error:new Error('전체 교체 파일 크기 오류: index.html:bytes=1262:min=12000:max=260000'),
      previousOutput:previous,
      attempt:2
    }
  );
  assert.match(retry,/previous full-Web candidate was \d+ UTF-8 bytes/i);
  assert.match(retry,/Expand this actual implementation instead of restarting as a smaller shell/);
  assert.match(retry,/---BEGIN_PREVIOUS_FULL_WEB_CANDIDATE---/);
  assert.match(retry,/<canvas id="game">/);
  assert.match(retry,/---END_PREVIOUS_FULL_WEB_CANDIDATE---/);
});

test('malformed JSON with one complete exact edit recovers without widening scope', async()=>{
  const cwd=tempRoot();
  const malformed=path.join(cwd,'malformed-partial.json');
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'malformed-partial-recovery'
  }),null,2));
  write(malformed,'{"summary":"repair","edits":[{"path":"index.html","find":">Play<","replace":">Continue<"}],"tests":["unfinished"');
  const result=await runVibe2SourceWorker({cwd,responseFile:malformed});
  assert.equal(result.generation.attempts,1);
  assert.equal(result.generation.recoveryUsed,true);
  assert.equal(result.codingMethod.partialMalformedRecovery,true);
  assert.equal(result.codingMethod.partialTimeoutRecovery,false);
  assert.deepEqual(result.changedFiles,['index.html']);
  const output=fs.readFileSync(path.join(cwd,'.vibe2/candidates/malformed-partial-recovery/files/index.html'),'utf8');
  assert.match(output,/>Continue</);
});

test('malformed partial recovery evidence is exported to immutable worker telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/partialMalformedRecovery:generation\.partialMalformedRecovery===true/);
  assert.match(workflowSource,/coding-malformed-partial-recovery:YES/);
});

test('timeout partial edit recovery accepts only one fully closed edit object',()=>{
  const complete='{"summary":"partial","edits":[{"path":"index.html","find":"const state={hp:10};","replace":"const state={hp:10,ready:true};"},{"path":"index.html","find":"unfinished"';
  const recovered=recoverPartialJsonEdit(complete);
  assert.ok(recovered);
  assert.equal(recovered.edits.length,1);
  assert.equal(recovered.edits[0].path,'index.html');
  assert.equal(recovered.edits[0].find,'const state={hp:10};');
  assert.equal(recovered.edits[0].replace,'const state={hp:10,ready:true};');
  assert.deepEqual(recovered.newFiles,[]);
  assert.deepEqual(recovered.replaceFiles,[]);
});

test('timeout partial edit recovery handles braces and escapes inside JSON strings and rejects incomplete objects',()=>{
  const escaped='{"edits":[{"path":"index.html","find":"if (state.hp) { log(\\"x\\"); }","replace":"if (state.hp) { log(\\"{ok}\\"); state.ready=true; }"}],"newFiles":[';
  const recovered=recoverPartialJsonEdit(escaped);
  assert.ok(recovered);
  assert.equal(recovered.edits[0].replace,'if (state.hp) { log("{ok}"); state.ready=true; }');
  assert.equal(recoverPartialJsonEdit('{"edits":[{"path":"index.html","find":"a","replace":"b"'),null);
  assert.equal(recoverPartialJsonEdit('{"summary":"no edits yet"'),null);
});

test('focused timeout streaming can stop after one complete edit object',()=>{
  const partial='{"edits":[{"path":"index.html","find":">Play<","replace":">Continue<"}],"tests":["still generating"';
  assert.equal(modelResponseComplete(partial,'JSON_EDIT'),false);
  assert.equal(modelResponseComplete(partial,'JSON_EDIT_PARTIAL'),true);
  assert.equal(modelResponseComplete('{"edits":[{"path":"index.html","find":">Play<","replace":">Cont','JSON_EDIT_PARTIAL'),false);
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/timeoutFastEscalation\|\|focusedFirstEditEarlyStop/);
  assert.match(workerSource,/focusedFirstEditEarlyStop:Boolean\(streamedPartialEdit\)&&focusedFirstEditEarlyStop/);
  assert.match(workerSource,/streamedPartialEditRecovery:Boolean\(streamedPartialEdit\)/);
  assert.match(workflowSource,/coding-streamed-partial-edit-recovery:YES/);
});

test('final additive full web expansion is persisted to immutable worker evidence',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/fullWebFinalAdditiveExpansion:generation\.fullWebFinalAdditiveExpansion===true/);
  assert.match(workflowSource,/coding-full-web-final-additive-expansion:YES/);
});

test('closed full web envelope early stop is persisted to coding telemetry',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workerSource,/fullWebClosedHtmlEarlyStop:generation\.fullWebClosedHtmlEarlyStop===true/);
  assert.match(workflowSource,/coding-full-web-closed-html-early-stop:YES/);
});

test('model response completion stops only at a complete candidate boundary', () => {
  assert.equal(modelResponseComplete('{"edits":[{"path":"index.html","find":"a","replace":"b"}],"newFiles":[]}', 'JSON_EDIT'), true);
  assert.equal(modelResponseComplete('{"edits":[{"path":"index.html"', 'JSON_EDIT'), false);
  assert.equal(modelResponseComplete('VIBE2_FULL_FILE\nPATH:index.html\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>x</body></html>', 'FULL_WEB'), true);
  assert.equal(modelResponseComplete('VIBE2_FULL_FILE\nPATH:index.html\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>x', 'FULL_WEB'), false);
  assert.equal(modelResponseComplete('VIBE2_FULL_FILE\nPATH:index.html\n---VIBE2_FILE_CONTENT---\n<!doctype html><html><body>x</body></html>\n---VIBE2_FILE_END---', 'FULL_WEB'), true);
  assert.equal(modelResponseComplete('<!doctype html><html><body>x</body></html>', 'FULL_WEB'), true);
  assert.equal(modelResponseComplete('VIBE2_WEB_EXPANSION\n---VIBE2_EXPANSION_CONTENT---\n<script>(()=>{})();</script>', 'FULL_WEB_EXPANSION'), false);
  assert.equal(modelResponseComplete('VIBE2_WEB_EXPANSION\n---VIBE2_EXPANSION_CONTENT---\n<script>(()=>{})();</script>\n---VIBE2_EXPANSION_END---', 'FULL_WEB_EXPANSION'), true);
});

test('second malformed JSON receives the bounded focused third retry', async () => {
  const cwd=tempRoot();
  const bad1=path.join(cwd,'bad1.json');
  const bad2=path.join(cwd,'bad2.json');
  const good=path.join(cwd,'good3.json');
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'malformed-third-retry'}),null,2));
  write(bad1,'{"edits":[');
  write(bad2,'{"edits":[{"path":"index.html"');
  write(good,JSON.stringify({replace:'<button id="play">Continue</button>'}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad1,bad2,good]});
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.focusedFinalRetry,true);
  assert.equal(result.generation.focusedReplaceOnly,true);
  assert.equal(result.generation.temperature,0.08);
  assert.equal(result.generation.completionMode,'JSON_REPLACE_ONLY');
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('model edit paths may carry line locators without becoming invalid file paths', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'model.json');
  const relative='Assets/Scripts/UnityWebFloorGame.cs';
  write(path.join(cwd,'unity-games/demo',relative),'class UnityWebFloorGame { int Floor() { return 1; } }\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    target:'unity',
    root:'unity-games/demo',
    responsibleFiles:[`unity-games/demo/${relative}`],
    taskId:'unity-line-locator-path'
  }),null,2));
  write(responseFile,JSON.stringify({
    edits:[{path:`${relative}:149`,find:'return 1;',replace:'return 2;'}],
    newFiles:[]
  }));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.deepEqual(result.changedFiles,[relative]);
  assert.match(fs.readFileSync(path.join(cwd,'unity-games/demo',relative),'utf8'),/return 1;/);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',relative),'utf8'),/return 2;/);
});

test('Ollama transport uses streaming instead of one giant non-streaming response', () => {
  const workerSource = fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs', import.meta.url), 'utf8');
  assert.match(workerSource, /stream:true/);
  assert.doesNotMatch(workerSource, /stream:false/);
  assert.match(workerSource, /node:http/);
  assert.match(workerSource, /vibe2PartialOutput=output/);
  assert.match(workerSource, /error\?\.vibe2PartialOutput/);
  assert.match(workerSource, /\['FULL_REWRITE_SIZE','TIMEOUT','MALFORMED_OUTPUT'\]/);
});

test('Unreal C++ text source is allowed', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'unreal-games/demo/Source/Demo/Hero.cpp'), 'void Hero::Tick() { Value = Value + 0; }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ target: 'unreal', root: 'unreal-games/demo', responsibleFiles: ['unreal-games/demo/Source/Demo/Hero.cpp'], taskId: 'ue-cpp' }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'Source/Demo/Hero.cpp', find: 'Value = Value + 0;', replace: 'Value = Value;' }], newFiles: [] }));
  const result = await runVibe2SourceWorker({ cwd, responseFile });
  assert.equal(result.target, 'unreal');
});

test('Unreal uasset is rejected before model execution', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'unreal-games/demo/Content/Hero.uasset'), 'not-real-binary');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ target: 'unreal', root: 'unreal-games/demo', responsibleFiles: ['unreal-games/demo/Content/Hero.uasset'], taskId: 'ue-binary' }), null, 2));
  write(responseFile, '{}');
  await assert.rejects(runVibe2SourceWorker({ cwd, responseFile }), /엔진 에디터 필요 바이너리 파일/);
});

test('source apply refuses non-candidate branch', async () => {
  const cwd = tempRoot();
  const responseFile = path.join(cwd, 'model.json');
  write(path.join(cwd, 'unity-games/demo/Assets/Player.cs'), 'class Player { int Speed() { return 1; } }\n');
  write(path.join(cwd, '.vibe2/work-order.json'), JSON.stringify(order({ responsibleFiles: ['unity-games/demo/Assets/Player.cs'] }), null, 2));
  write(responseFile, JSON.stringify({ edits: [{ path: 'Assets/Player.cs', find: 'return 1;', replace: 'return 2;' }], newFiles: [] }));
  await assert.rejects(runVibe2SourceWorker({ cwd, responseFile, applySource: true }), /vibe2\/candidate\/\* 브랜치에서만 허용/);
});

test('exact edit accepts only unique indentation and line-ending drift', () => {
  const cwd = tempRoot();
  const source = path.join(cwd, 'Player.cs');
  write(source, 'class Player {\r\n  int Speed() {\r\n    return 1;\r\n  }\r\n}\r\n');
  const changed = applyExactEdits(cwd, [{
    path: 'Player.cs',
    find: 'int Speed() {\n  return 1;\n}',
    replace: 'int Speed() {\n    return 2;\n}'
  }]);
  assert.deepEqual(changed, ['Player.cs']);
  assert.match(fs.readFileSync(source, 'utf8'), /return 2;/);
});

test('exact edit still rejects materially different source text', () => {
  const cwd = tempRoot();
  const source = path.join(cwd, 'Player.cs');
  write(source, 'class Player {\n  int Speed() {\n    return 1;\n  }\n}\n');
  assert.throws(() => applyExactEdits(cwd, [{
    path: 'Player.cs',
    find: 'int Speed() {\n  return 9;\n}',
    replace: 'int Speed() {\n    return 2;\n}'
  }]), /edit find 불일치/);
});


test('edit-match recovery immediately narrows to one exact writable snippet', () => {
  const base=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<button id="play">Play</button>',
    '<div id="status">Ready</div>',
    '',
    '=== FILE config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.CONFIG={x:1};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{
    allowFullRewrite:false,
    error:new Error('edit find 불일치: index.html'),
    responsibleFiles:['index.html'],
    attempt:2
  });
  assert.match(retry,/previous edits\[\]\.find text did not match the writable source/);
  assert.match(retry,/ONLY writable path is "index\.html"/);
  assert.match(retry,/EXACT FIND ANCHOR OPTIONS/);
  assert.match(retry,/Do not paraphrase, normalize, reconstruct, or guess source text/);
  assert.doesNotMatch(retry,/config\.js/);
  assert.match(retry,/do not bypass responsible-file boundaries/);
});

test('invalid edit path recovery requires an exact allowed path', () => {
  const error=new Error('텍스트 worker 허용 확장자 아님: exact allowed path');
  assert.equal(shouldRetryGenerationError(error),true);
  const prompt=buildGenerationRetryPrompt('Allowed edit paths: web-games/demo/index.html\n=== FILE web-games/demo/index.html ===\n<button>Play</button>',{error});
  assert.match(prompt,/invalid edit path/);
  assert.match(prompt,/copied exactly from Allowed edit paths/);
  assert.match(prompt,/Never output placeholders/);
});


test('model line locator is removed only when it resolves to an exact responsible file', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'model-line-locator.json');
  write(path.join(cwd,'unity-games/demo/Assets/Scripts/UnityWebFloorGame.cs'),'class UnityWebFloorGame { int Speed() { return 1; } }\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    target:'unity',
    root:'unity-games/demo',
    responsibleFiles:['unity-games/demo/Assets/Scripts/UnityWebFloorGame.cs'],
    taskId:'unity-line-locator'
  }),null,2));
  write(responseFile,JSON.stringify({
    edits:[{
      path:'Assets/Scripts/UnityWebFloorGame.cs:149',
      find:'return 1;',
      replace:'return 2;'
    }],
    newFiles:[]
  }));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.deepEqual(result.changedFiles,['Assets/Scripts/UnityWebFloorGame.cs']);
});

test('model line locator cannot escape the responsible file scope', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'model-line-locator-outside.json');
  write(path.join(cwd,'unity-games/demo/Assets/Scripts/UnityWebFloorGame.cs'),'class UnityWebFloorGame { int Speed() { return 1; } }\n');
  write(path.join(cwd,'unity-games/demo/Assets/Scripts/Other.cs'),'class Other { int Speed() { return 1; } }\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    target:'unity',
    root:'unity-games/demo',
    responsibleFiles:['unity-games/demo/Assets/Scripts/UnityWebFloorGame.cs'],
    taskId:'unity-line-locator-outside'
  }),null,2));
  write(responseFile,JSON.stringify({
    edits:[{
      path:'Assets/Scripts/Other.cs:149',
      find:'return 1;',
      replace:'return 2;'
    }],
    newFiles:[]
  }));
  await assert.rejects(
    runVibe2SourceWorker({cwd,responseFile}),
    /텍스트 worker 허용 확장자 아님|책임 파일 범위 밖 수정 금지/
  );
});


test('token-repeat abort is retryable infrastructure output failure', () => {
  assert.equal(shouldRetryGenerationError(new Error('Ollama 오류: prediction aborted, token repeat limit reached')),true);
});


test('retry prompt keeps only editable context and pins the single responsible path', () => {
  const base=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<main id="game">old</main>',
    '',
    '=== FILE scripts/config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.GAME_CONFIG={speed:1};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{
    error:new Error('책임 파일 범위 밖 수정 금지: scripts/window.GAME_CONFIG.js'),
    responsibleFiles:['index.html']
  });
  assert.match(retry,/The ONLY writable path is "index\.html"/);
  assert.match(retry,/=== FILE index\.html \[EDITABLE\] ===/);
  assert.doesNotMatch(retry,/scripts\/config\.js/);
  assert.doesNotMatch(retry,/window\.GAME_CONFIG/);
});

test('single responsible file remaps literal allowed-path placeholder without widening scope', async () => {
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'model-placeholder.json');
  write(path.join(cwd,'web-games/demo/index.html'),'<!doctype html><html><body><main>old</main></body></html>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({
    target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'literal-placeholder'
  }),null,2));
  write(responseFile,JSON.stringify({edits:[{path:'exact allowed path',find:'<main>old</main>',replace:'<main>new</main>'}],newFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  assert.deepEqual(result.changedFiles,['index.html']);
});


test('no-op edit gets one focused causal retry', () => {
  const error=new Error('변경 없는 edit: index.html');
  assert.equal(shouldRetryGenerationError(error),true);
  const base=[
    'Allowed edit paths: index.html',
    '',
    '=== FILE index.html [EDITABLE] ===',
    '<button id="play">Play</button>',
    '',
    '=== FILE scripts/config.js [READ-ONLY IMPACT CONTEXT] ===',
    'window.GAME_CONFIG={speed:1};'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(base,{error,responsibleFiles:['index.html']});
  assert.match(retry,/previous edit copied the same text/);
  assert.match(retry,/The ONLY writable path is "index\.html"/);
  assert.match(retry,/replace is materially different from find/);
  assert.match(retry,/=== FILE index\.html \[EDITABLE\] ===/);
  assert.doesNotMatch(retry,/scripts\/config\.js/);
});


test('candidate manifest carries presentation quality contract without expanding authority', async()=>{
  const cwd=tempRoot();
  const responseFile=path.join(cwd,'presentation.json');
  const workOrder=order({responsibleFiles:['unity-games/demo/Assets/Player.cs'],taskId:'presentation-contract'});
  workOrder.presentationQuality={
    required:true,
    version:1,
    pass:'LIVING_MOTION',
    preserve:['GAMEPLAY_BALANCE','SAVE_MEANING','HIT_SEMANTICS'],
    staticChecks:['idle-alive-motion','turn-smoothing'],
    runtimeChecks:['idle-walk-run-or-equivalent-runtime-continuity'],
    authorityExpanded:false
  };
  write(path.join(cwd,'unity-games/demo/Assets/Player.cs'),'class Player { float motionSmoothing = 0.1f; }\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder,null,2));
  write(responseFile,JSON.stringify({edits:[{path:'Assets/Player.cs',find:'float motionSmoothing = 0.1f;',replace:'float motionSmoothing = 0.2f;'}],newFiles:[]}));
  const result=await runVibe2SourceWorker({cwd,responseFile});
  const persisted=JSON.parse(fs.readFileSync(path.join(cwd,'.vibe2/candidates/presentation-contract/manifest.json'),'utf8'));
  assert.equal(result.presentationQuality.required,true);
  assert.equal(result.presentationQuality.pass,'LIVING_MOTION');
  assert.equal(result.presentationQuality.authorityExpanded,false);
  assert.deepEqual(persisted.presentationQuality.preserve,workOrder.presentationQuality.preserve);
});


test('specialized verification requests are created only for game targets',()=>{
  const system=buildSpecializedVerificationRequest({
    target:'system',
    goal:'narrative world generation route graph story transition',
    responsibleFiles:['tools/vibe2-learning-motor.mjs']
  });
  assert.equal(system.required,false);
  assert.equal(system.gameTargetEligible,false);
  assert.equal(system.blockedReason,'NON_GAME_TARGET');
  assert.deepEqual([...system.requestedMarkers],[]);

  const web=buildSpecializedVerificationRequest({
    target:'web',
    goal:'narrative world generation route graph story transition',
    responsibleFiles:['web-games/demo/game.js']
  });
  assert.equal(web.required,true);
  assert.equal(web.gameTargetEligible,true);
  assert.ok(web.requestedMarkers.includes('VERIFIED_WORLD_ROUTE_NAVIGATION_PASS'));
  assert.ok(web.requestedMarkers.includes('VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS'));
});


test('game-specific BUILD_UP directive survives compact generation retries',()=>{
  const directiveBlock=[
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=bug-defense-build-up-g3-demo generation=3 primaryFocus=PRESENTATION',
    'gameIdentity=곤충 생태 상성과 서식지 배치가 핵심인 정원 방어',
    'primaryGoal=벌 돌진, 거미 속박, 사마귀 베기의 실루엣과 공격 리듬을 실제 플레이에서 구분한다.',
    'visual=CHARACTER=실루엣 강화 | ENEMY_CREATURE=종별 공격 전조 분리 | ANIMATION=anticipation impact recovery 연결',
    'platform=Roblox 네이티브 Luau와 3D presentation으로 동일 목표를 구현한다.',
    'acceptance=ACTUAL_RENDERED_CHANGE_REQUIRED | GAMEPLAY_STATE_DELTA_REQUIRED',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]'
  ].join('\n');
  const largeBody=Array.from({length:500},(_,i)=>`local line${i} = ${i}`).join('\n');
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: roblox',
    'Goal: [STUDIO_QUALITY_EVOLUTION] build the current game-specific package',
    directiveBlock,
    'Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    largeBody
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    responsibleFiles:['client/Game.client.luau'],
    attempt:2,
    error:new Error('MODEL_TIMEOUT'),
    sourceRoot:''
  });
  assert.match(retry,/bug-defense-build-up-g3-demo/);
  assert.match(retry,/벌 돌진, 거미 속박, 사마귀 베기/);
  assert.match(retry,/ACTUAL_RENDERED_CHANGE_REQUIRED/);
});


test('game-specific BUILD_UP worker guidance carries detailed verified design into the actual implementation prompt',()=>{
  const designContext={
    uxAccessibilityPlan:{touchAndInput:'하단 우측 공격 버튼과 뒤로가기 버튼의 역할을 분리'},
    narrativeDialoguePlan:{questStates:['퀘스트: 온실 단서 조사 -> 방어 -> 후속 지역 해금']},
    implementationTraceability:[{designElement:'메뉴 버튼 상태',responsibleSystem:'HUD/Menu state',validationEvidence:'버튼 활성/잠금과 실제 상태 일치'}]
  };
  const prompt=buildPrompt({
    target:'roblox',
    gameId:'detail-lineage',
    goal:'상세 설계를 실제 게임 소스에 구현',
    selectedTask:{buildUpDirective:{
      directiveId:'detail-lineage-build-up-g1-test',
      generation:1,
      developmentDepth:1,
      escalationStage:'BUILD_UP',
      primaryFocus:'USABILITY',
      gameIdentityAndNonNegotiables:{identity:'정원 방어 상세 설계'},
      designImplementationContext:designContext,
      thisLoopPrimaryGoal:'메뉴와 퀘스트 상태를 실제 플레이 흐름에 연결',
      primaryGoalReason:'검증된 상세 설계를 구현 책임까지 보존',
      responsibleSystemsAndFiles:{sourceAnchors:[{
        file:'client/Game.client.luau',
        line:10,
        kind:'FUNCTION',
        symbol:'renderMenu',
        currentBehavior:'메뉴 상태가 퀘스트 흐름과 분리됨',
        intendedBehavior:'메뉴 상태와 퀘스트 흐름을 연결함',
        observableAcceptance:'버튼 상태와 온실 퀘스트 진행이 일치함'
      }]},
      effectivenessMeasurement:{expectedPlayerEffect:'모바일에서 메뉴와 목표 흐름을 즉시 이해'},
      nextActionDecision:{action:'CONTINUE_BUILD_UP_CURRENT_SYSTEM'},
      autonomousContentExpansion:{},
      gameplayImplementationDirectives:[],
      progressionContentWorldDirectives:[],
      visualBuildUpDirective:{domains:{}},
      uxInputDirectives:[],
      platformAdaptationDirectives:{ROBLOX:'Roblox 네이티브 입력과 UI 상태에서 구현'},
      preserveConstraints:['GAMEPLAY_BALANCE','SAVE_MEANING'],
      acceptanceEvidence:['REAL_SOURCE_AND_EFFECT_DELTA'],
      nextEscalationCandidates:[]
    }}
  },{
    files:[{path:'client/Game.client.luau',content:'return {}',editable:true}]
  },['client/Game.client.luau']);
  assert.match(prompt,/designContext=/);
  assert.match(prompt,/하단 우측 공격 버튼과 뒤로가기 버튼의 역할을 분리/);
  assert.match(prompt,/온실 단서 조사/);
  assert.match(prompt,/메뉴 버튼 상태/);

  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/sourceAnchors=.*CURRENT=/);
  assert.match(source,/INTENDED=/);
  assert.match(source,/ACCEPT=/);
  assert.match(source,/expectedPlayerEffect=/);
  assert.match(source,/previousEffectiveness=/);
  assert.match(source,/nextVibeAction=/);
  assert.match(source,/designContext=/);
  assert.match(source,/'designContext='/);
  assert.match(source,/contentExpansionVersion=/);
  assert.match(source,/contentTheme=/);
  assert.match(source,/contentBreadth=/);
  assert.match(source,/existingCompletenessReview=/);
  assert.match(source,/contentBundle=/);
  assert.match(source,/antiClone=/);
  assert.match(source,/continuity=/);
  assert.match(source,/derivedRuleEvolution=/);
  assert.match(source,/contentCompletionAcceptance=/);
  assert.match(source,/FORTNITE_UEFN/);
});

test('focused replace-only compacts build-up directive without losing exact goal evidence',()=>{
  const noisyGameplay='gameplay='+Array.from({length:180},(_,i)=>`system-${i}=detail-${i}`).join(' | ');
  const directive=[
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=demo-g7 generation=7 developmentDepth=4 escalationStage=BUILD_UP primaryFocus=PRESENTATION',
    'gameIdentity=정원 방어 전투',
    'designContext='+JSON.stringify({uxAccessibilityPlan:{touchAndInput:'하단 우측 공격 버튼과 뒤로가기 버튼의 역할을 분리'},narrativeDialoguePlan:{questStates:['온실 단서 조사 후 방어하고 후속 지역 해금']}}),
    'primaryGoal=벌 돌진 전조를 실제 렌더에서 더 분명하게 만든다.',
    'sourceAnchors=Assets/Scripts/Player.cs:12 SYMBOL Render CURRENT=weak INTENDED=clear ACCEPT=visible',
    'expectedPlayerEffect=공격 전조를 즉시 구분',
    'nextVibeAction=CONTINUE_BUILD_UP_CURRENT_SYSTEM',
    'contentExpansionVersion=2 executionBoundary=EXISTING_BUILD_UP_ONLY decisionOwner=VIBE',
    'contentTheme=WORLD_ECOLOGY_STORY_CHAIN themeDepth=1 mode=AUTONOMOUS_CONTENT_BUILD_UP',
    'contentBreadth=covered:2/7 missing:ENEMY_BOSS_COMBAT_ECOLOGY,QUEST_STORY_PROGRESSION_CHAIN leastCovered:ITEM_EQUIPMENT_CRAFT_SYSTEM_CHAIN',
    'existingCompletenessReview=requiredEveryBuildUp:true weakExistingMayPreempt:true mode:CHECK_EXISTING_AND_EXPAND_OR_IMPROVE_WHICHEVER_HAS_HIGHER_PLAYER_VALUE dimensions:CORE_LOOP_COMPLETENESS,QUEST_AND_GOAL_FLOW,WORLD_AND_REGION_FLOW,MONSTER_ENEMY_ROLE_COVERAGE,ITEM_EQUIPMENT_REWARD_PURPOSE,STORY_WORLD_CAUSALITY,GAMEPLAY_RULE_CONNECTIONS',
    'contentBundle=BACKGROUND_ENVIRONMENT_IDENTITY | REGION_NATIVE_ENCOUNTER | REGION_RESOURCE_OR_ITEM | QUEST_EVENT_REASON_TO_ENTER | STORY_AND_WORLD_CAUSALITY | REGION_RULE_OR_HAZARD',
    'antiClone=NAME_COLOR_STAT_ONLY_CLONE_FORBIDDEN minimumDistinctAxes=2 axes=ROLE,BEHAVIOR,PLAYER_DECISION,WORLD_REASON,SYSTEM_CONNECTION',
    'continuity=required:true preserveIdentity:true preserveProgression:true questions:WHY_DOES_THIS_EXIST_IN_THIS_GAME,WHAT_PLAYER_DECISION_DOES_IT_CHANGE',
    'derivedRuleEvolution=MAY_ADD_DERIVED_GAMEPLAY_INTERACTION_RULES_WHEN_CONSISTENT',
    'contentCompletionAcceptance=REAL_GAME_SOURCE_DELTA_REQUIRED | PLAYER_FACING_OR_GAMEPLAY_SYSTEM_EFFECT_REQUIRED | DISTINCT_FROM_EXISTING_CONTENT_BY_MEANING_NOT_ONLY_NAME_OR_STATS | CONNECTED_TO_EXISTING_GAME_FLOW | CONTINUITY_AND_CAUSALITY_PRESERVED',
    'contentRule=Stay inside existing BUILD_UP and implement connected player-facing source changes.',
    noisyGameplay,
    'progressionWorld='+('world-detail '.repeat(220)),
    'visual=ANIMATION=anticipation impact recovery',
    'platform=Unity 네이티브 렌더 책임에서 구현',
    'preserve=GAMEPLAY_BALANCE | SAVE_MEANING',
    'acceptance=ACTUAL_RENDERED_CHANGE_REQUIRED',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]'
  ].join('\n');
  const prompt=[
    'Engine: unity',
    'Goal: improve visible attack anticipation',
    directive,
    'Allowed edit paths: Assets/Scripts/Player.cs',
    '=== FILE Assets/Scripts/Player.cs [EDITABLE] ===',
    'class Player { int Speed() { return 1; } }'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('MODEL_TIMEOUT'),
    responsibleFiles:['Assets/Scripts/Player.cs']
  });
  assert.ok(focused);
  assert.match(focused.prompt,/directiveId=demo-g7/);
  assert.match(focused.prompt,/primaryGoal=벌 돌진 전조/);
  assert.match(focused.prompt,/designContext=/);
  assert.match(focused.prompt,/하단 우측 공격 버튼과 뒤로가기 버튼의 역할을 분리/);
  assert.match(focused.prompt,/sourceAnchors=Assets\/Scripts\/Player\.cs/);
  assert.match(focused.prompt,/expectedPlayerEffect=공격 전조를 즉시 구분/);
  assert.match(focused.prompt,/ACTUAL_RENDERED_CHANGE_REQUIRED/);
  assert.match(focused.prompt,/contentExpansionVersion=2/);
  assert.match(focused.prompt,/contentTheme=WORLD_ECOLOGY_STORY_CHAIN/);
  assert.match(focused.prompt,/contentBreadth=covered:2\/7/);
  assert.match(focused.prompt,/existingCompletenessReview=requiredEveryBuildUp:true/);
  assert.match(focused.prompt,/weakExistingMayPreempt:true/);
  assert.match(focused.prompt,/REGION_RESOURCE_OR_ITEM/);
  assert.match(focused.prompt,/NAME_COLOR_STAT_ONLY_CLONE_FORBIDDEN/);
  assert.match(focused.prompt,/continuity=required:true/);
  assert.match(focused.prompt,/derivedRuleEvolution=/);
  assert.match(focused.prompt,/contentCompletionAcceptance=REAL_GAME_SOURCE_DELTA_REQUIRED/);
  assert.match(focused.prompt,/contentRule=Stay inside existing BUILD_UP/);
  assert.doesNotMatch(focused.prompt,/system-179=detail-179/);
  assert.doesNotMatch(focused.prompt,/world-detail world-detail world-detail/);
  assert.ok(Buffer.byteLength(focused.prompt,'utf8')<Buffer.byteLength(prompt,'utf8'));
});

test('asset-development Roblox graphics stays on bounded focused retries while game-primary keeps existing escalation',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/const assetDevelopmentLane=clean\(process\.env\.VIBE2_EXECUTION_LANE\)\.toLowerCase\(\)==='asset-development'/);
  assert.match(source,/ASSET_DEVELOPMENT_ROBLOX_MAX_GENERATION_ATTEMPTS=3/);
  assert.match(source,/ASSET_DEVELOPMENT_ROBLOX_FOCUSED_TIMEOUT_MS=120000/);
  assert.match(source,/ASSET_DEVELOPMENT_ROBLOX_FOCUSED_MAX_PREDICT=768/);
  assert.match(source,/ASSET_DEVELOPMENT_ROBLOX_FOCUSED_CONTEXT_WINDOW=STANDARD_GAME_SOURCE_CONTEXT_WINDOW/);
  assert.match(source,/robloxTimeoutFocusedRecoveryNeedsPackage=robloxAssetAdaptationTask[\s\S]*?&&!assetDevelopmentLane/);
  assert.match(source,/robloxFullGraphicsPackageRecovery=robloxAssetAdaptationTask[\s\S]*?&&!assetDevelopmentLane/);
  assert.match(source,/const assetDevelopmentFocusedGraphics=assetDevelopmentLane&&robloxAssetAdaptationTask/);
  assert.match(source,/assetDevelopmentFocusedGraphics\|\|attempt>=3/);
  assert.match(source,/VIBE2_ROBLOX_TIMEOUT_RECOVERY_ESCALATE_FULL_GRAPHICS/);
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workflow,/coding-roblox-zero-timeout-focused-recovery:YES/);
  assert.match(workflow,/coding-roblox-timeout-recovery-escalated-full-graphics:YES/);
});

test('Roblox game workers smoke-check Luau binaries but leave the full compiler regression suite to Core QA',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const candidateStart=workflow.indexOf('- name: Generate isolated candidate from pinned main contract');
  const candidateEnd=workflow.indexOf('\n      - name:',candidateStart+1);
  assert.ok(candidateStart>=0&&candidateEnd>candidateStart);
  const candidate=workflow.slice(candidateStart,candidateEnd);
  assert.match(candidate,/VIBE2_LUAU_COMPILER_SMOKE=PASS/);
  assert.match(candidate,/VIBE2_LUAU_REGRESSION_AUTHORITY=CORE_QA_ONLY/);
  assert.match(candidate,/luau-compile/);
  assert.match(candidate,/luau-ast/);
  assert.doesNotMatch(candidate,/VIBE2_TEST_LUAU_COMPILER/);
  assert.doesNotMatch(candidate,/--test-name-pattern='Luau compiler'/);
});

test('candidate source-generation workflow block stays valid Bash',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const candidateStart=workflow.indexOf('- name: Generate isolated candidate from pinned main contract');
  const candidateEnd=workflow.indexOf('\n      - name:',candidateStart+1);
  assert.ok(candidateStart>=0&&candidateEnd>candidateStart);
  const candidate=workflow.slice(candidateStart,candidateEnd);
  const runMarker='        run: |\n';
  const runAt=candidate.indexOf(runMarker);
  assert.ok(runAt>=0);
  const shell=candidate.slice(runAt+runMarker.length)
    .split('\n')
    .map(line=>line.startsWith('          ')?line.slice(10):line)
    .join('\n')
    .replace(/\$\{\{[^\n]*?\}\}/g,'CI_EXPR');
  assert.doesNotThrow(()=>execFileSync('bash',['-n'],{input:shell,encoding:'utf8',stdio:['pipe','pipe','pipe']}));
  assert.ok(candidate.includes("printf '%s\\n' 'local value = 1' 'return value + 1' > \"$luau_dir/smoke.luau\""));
});

test('worker model runtime is prepared once and downstream source or practice steps do not restart or repull it',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const workerStart=workflow.indexOf('\n  worker:\n');
  const fanInStart=workflow.indexOf('\n  fan_in:\n',workerStart);
  assert.ok(workerStart>=0&&fanInStart>workerStart);
  const worker=workflow.slice(workerStart,fanInStart);
  assert.match(worker,/Prepare cached Ollama runtime/);
  assert.match(worker,/VIBE2_PRACTICE_OLLAMA_RUNTIME=PREPARED_ONCE/);
  assert.match(worker,/VIBE2_LOCAL_MODEL_SOURCE=PREPARED_ONCE/);
  assert.doesNotMatch(worker,/nohup ollama serve/);
  assert.doesNotMatch(worker,/ollama pull "\$VIBE2_LOCAL_MODEL"/);
});

test('failed source generation still performs post-work shared-context SHA validation before exiting the candidate step',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const candidateStart=workflow.indexOf('- name: Generate isolated candidate from pinned main contract');
  const candidateEnd=workflow.indexOf('\n      - name:',candidateStart+1);
  assert.ok(candidateStart>=0&&candidateEnd>candidateStart);
  const candidate=workflow.slice(candidateStart,candidateEnd);
  const before='verify_candidate_shared_context_sha BEFORE "/tmp/vibe2-shared-context-${SAFE_TASK}-${VARIANT}-before.json"';
  const after='verify_candidate_shared_context_sha AFTER "/tmp/vibe2-shared-context-${SAFE_TASK}-${VARIANT}-after.json"';
  const failureExit='if [ "$worker_rc" -ne 0 ]; then exit "$worker_rc"; fi';
  const beforeAt=candidate.indexOf(before);
  const afterAt=candidate.indexOf(after);
  const exitAt=candidate.indexOf(failureExit);
  assert.ok(beforeAt>=0&&afterAt>beforeAt&&exitAt>afterAt);
  assert.match(candidate,/verificationMode:'PINNED_SHA_ONLY'/);
  assert.match(candidate,/sha256sum company-learning\/platform-release-roadmap\.json/);
  assert.match(candidate,/VIBE2_CANDIDATE_SHARED_CONTEXT_SHA_ONLY=\$phase/);
  assert.doesNotMatch(candidate,/node tools\/company-shared-context\.mjs/);
  assert.doesNotMatch(candidate,/--pinned-hash-verify=true/);
});

test('focused replace Ollama requests keep canonical budget and enforce one-key schema',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/JSON_FOCUSED_REPLACE_TIMEOUT_MS=DEFAULT_TIMEOUT_MS/);
  assert.match(source,/JSON_FOCUSED_REPLACE_MAX_PREDICT=384/);
  assert.match(source,/STANDARD_GAME_SOURCE_CONTEXT_WINDOW=32768/);
  assert.match(source,/ASSET_DEVELOPMENT_ROBLOX_FOCUSED_CONTEXT_WINDOW=STANDARD_GAME_SOURCE_CONTEXT_WINDOW/);
  assert.match(source,/JSON_FOCUSED_REPLACE_CONTEXT_WINDOW=STANDARD_GAME_SOURCE_CONTEXT_WINDOW/);
  assert.match(source,/focusedReplaceOnly&&!systemAtomicPairCompletion[\s\S]*?focusedReplaceTimeoutMs/);
  assert.match(source,/focusedReplaceOnly&&!systemAtomicPairCompletion[\s\S]*?JSON_FOCUSED_REPLACE_CONTEXT_WINDOW/);
  assert.ok(source.includes("focusedReplaceOnly?0.08"));
  assert.ok(source.includes("completionMode==='JSON_REPLACE_ONLY'?{type:'object',properties:{replace:{type:'string'}},required:['replace'],additionalProperties:false}"));
  assert.ok(source.includes("completionMode==='JSON_SINGLE_MOTION'?singleMotionResponseSchema():(/^JSON_/.test(completionMode)?'json':null)"));
  assert.ok(source.includes("...(format?{format}:{}),options"));
  assert.ok(source.includes("VIBE2_FOCUSED_REPLACE_SCHEMA=ONE_KEY_REPLACE"));
});


test('graphics replacement report grounds every actual replacement in changed source',()=>{
  const contract={
    required:true,
    adaptiveCount:{minimumActual:1,maximumActual:60},
    surfaces:['BACKGROUND','VFX','MOTION','MENU','HUD'],
    reuseModes:[
      'DIRECT_REUSE_WHEN_ALREADY_CONCEPT_MATCHED',
      'ADAPT_RESTYLE_AND_RETARGET',
      'TRANSFORMATIVE_RECOMBINATION_FROM_MULTIPLE_COMPATIBLE_REFERENCES',
      'NEW_PROJECT_SPECIFIC_EXPRESSION_WHEN_REUSE_WOULD_BE_WEAKER'
    ],
    beforeAfterEvidenceRequired:true,
    perReplacementSourceEvidenceRequired:true,
    actualReplacementCountMustEqualGroundedEvidenceCount:true,
    replacementEvidenceMustReferenceTouchedSourcePath:true,
    replacementEvidenceSnippetMustExistInChangedSource:true,
    duplicateReplacementEvidenceCannotInflateCount:true,
    selfReportedCountWithoutGroundedSourceEvidenceCannotPass:true
  };
  const path='client/Game.client.luau';
  const changed=[
    'local impactVfx = createImpactVfx()',
    'weapon.CFrame = weapon.CFrame * motionOffset',
    'menuFrame.BackgroundColor3 = theme.PanelColor'
  ].join('\n');
  const validCandidate={
    edits:[{path,find:'local oldVisual = true',replace:changed}],
    graphicsReplacementReport:{
      actualCount:3,
      changedSurfaces:['VFX','MOTION','MENU'],
      reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET','TRANSFORMATIVE_RECOMBINATION_FROM_MULTIPLE_COMPATIBLE_REFERENCES'],
      replacementEvidence:[
        {surface:'VFX',path,bindingKey:'impactVfx',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'local impactVfx = createImpactVfx()'},
        {surface:'MOTION',path,bindingKey:'weapon.CFrame',reuseMode:'TRANSFORMATIVE_RECOMBINATION_FROM_MULTIPLE_COMPATIBLE_REFERENCES',sourceEvidence:'weapon.CFrame = weapon.CFrame * motionOffset'},
        {surface:'MENU',path,bindingKey:'menuFrame.BackgroundColor3',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'menuFrame.BackgroundColor3 = theme.PanelColor'}
      ],
      before:'공격 이펙트와 메뉴가 임시 표현이었다.',
      after:'공격 이펙트·모션·메뉴를 같은 컨셉 언어로 실제 교체했다.'
    }
  };
  const valid=evaluateGraphicsReplacementReport({candidate:validCandidate,contract});
  assert.equal(valid.pass,true);
  assert.equal(valid.report.actualCount,3);
  assert.equal(valid.groundedCount,3);

  assert.equal(evaluateGraphicsReplacementReport({candidate:{graphicsReplacementReport:{actualCount:0,changedSurfaces:['VFX'],reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],before:'a',after:'b'}},contract}).reason,'GRAPHICS_REPLACEMENT_COUNT_OUT_OF_RANGE');
  assert.equal(evaluateGraphicsReplacementReport({candidate:{graphicsReplacementReport:{actualCount:61,changedSurfaces:['VFX'],reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],before:'a',after:'b'}},contract}).reason,'GRAPHICS_REPLACEMENT_EVIDENCE_MISSING');
  assert.equal(evaluateGraphicsReplacementReport({candidate:{graphicsReplacementReport:{actualCount:3,changedSurfaces:[],reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],before:'a',after:'b'}},contract}).reason,'GRAPHICS_REPLACEMENT_SURFACES_MISSING');
  assert.match(evaluateGraphicsReplacementReport({candidate:{graphicsReplacementReport:{actualCount:3,changedSurfaces:['VFX'],reuseModesUsed:['RAW_COPY'],before:'a',after:'b'}},contract}).reason,/GRAPHICS_REPLACEMENT_REUSE_MODE_INVALID/);
  assert.equal(evaluateGraphicsReplacementReport({candidate:{graphicsReplacementReport:{actualCount:3,changedSurfaces:['VFX'],reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],before:'',after:'b'}},contract}).reason,'GRAPHICS_REPLACEMENT_BEFORE_AFTER_MISSING');

  const missingEvidence=structuredClone(validCandidate);
  missingEvidence.graphicsReplacementReport.replacementEvidence=[];
  assert.equal(evaluateGraphicsReplacementReport({candidate:missingEvidence,contract}).reason,'GRAPHICS_REPLACEMENT_EVIDENCE_MISSING');

  const countMismatch=structuredClone(validCandidate);
  countMismatch.graphicsReplacementReport.actualCount=2;
  assert.equal(evaluateGraphicsReplacementReport({candidate:countMismatch,contract}).reason,'GRAPHICS_REPLACEMENT_COUNT_EVIDENCE_MISMATCH');

  const untouched=structuredClone(validCandidate);
  untouched.graphicsReplacementReport.actualCount=1;
  untouched.graphicsReplacementReport.changedSurfaces=['VFX'];
  untouched.graphicsReplacementReport.reuseModesUsed=['ADAPT_RESTYLE_AND_RETARGET'];
  untouched.graphicsReplacementReport.replacementEvidence=[{surface:'VFX',path:'client/Other.client.luau',bindingKey:'impactVfx',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'local impactVfx = createImpactVfx()'}];
  assert.match(evaluateGraphicsReplacementReport({candidate:untouched,contract}).reason,/PATH_NOT_TOUCHED/);

  const inventedSnippet=structuredClone(validCandidate);
  inventedSnippet.graphicsReplacementReport.actualCount=1;
  inventedSnippet.graphicsReplacementReport.changedSurfaces=['VFX'];
  inventedSnippet.graphicsReplacementReport.reuseModesUsed=['ADAPT_RESTYLE_AND_RETARGET'];
  inventedSnippet.graphicsReplacementReport.replacementEvidence=[{surface:'VFX',path,bindingKey:'inventedVfx',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'local inventedVfx = createInventedVfx()'}];
  assert.match(evaluateGraphicsReplacementReport({candidate:inventedSnippet,contract}).reason,/SOURCE_EVIDENCE_NOT_IN_CHANGED_SOURCE/);

  const duplicate=structuredClone(validCandidate);
  duplicate.graphicsReplacementReport.actualCount=2;
  duplicate.graphicsReplacementReport.changedSurfaces=['VFX'];
  duplicate.graphicsReplacementReport.reuseModesUsed=['ADAPT_RESTYLE_AND_RETARGET'];
  duplicate.graphicsReplacementReport.replacementEvidence=[
    {surface:'VFX',path,bindingKey:'impactVfx',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'local impactVfx = createImpactVfx()'},
    {surface:'VFX',path,bindingKey:'impactVfx',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'local impactVfx = createImpactVfx()'}
  ];
  assert.equal(evaluateGraphicsReplacementReport({candidate:duplicate,contract}).reason,'GRAPHICS_REPLACEMENT_EVIDENCE_DUPLICATE');

  const commentOnly=structuredClone(validCandidate);
  commentOnly.edits[0].replace='-- impactVfx marker only';
  commentOnly.graphicsReplacementReport.actualCount=1;
  commentOnly.graphicsReplacementReport.changedSurfaces=['VFX'];
  commentOnly.graphicsReplacementReport.reuseModesUsed=['ADAPT_RESTYLE_AND_RETARGET'];
  commentOnly.graphicsReplacementReport.replacementEvidence=[{surface:'VFX',path,bindingKey:'impactVfx',reuseMode:'ADAPT_RESTYLE_AND_RETARGET',sourceEvidence:'-- impactVfx marker only'}];
  assert.match(evaluateGraphicsReplacementReport({candidate:commentOnly,contract}).reason,/SOURCE_EVIDENCE_NOT_EXECUTABLE/);

  const cssCandidate={
    edits:[{path:'style.css',find:'#menu { background: #111; }',replace:'#menu { background: linear-gradient(#18243a,#0d1422); }'}],
    graphicsReplacementReport:{
      actualCount:1,
      changedSurfaces:['MENU'],
      reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],
      replacementEvidence:[{
        surface:'MENU',
        path:'style.css',
        bindingKey:'#menu',
        reuseMode:'ADAPT_RESTYLE_AND_RETARGET',
        sourceEvidence:'#menu { background: linear-gradient(#18243a,#0d1422); }'
      }],
      before:'flat menu',
      after:'game-specific layered menu'
    }
  };
  assert.equal(evaluateGraphicsReplacementReport({candidate:cssCandidate,contract}).pass,true);
});

test('adaptive graphics replacement report failure is retriable and classified separately',()=>{
  const error=new Error('GRAPHICS_REPLACEMENT_REPORT_REQUIRED:GRAPHICS_REPLACEMENT_REPORT_MISSING');
  assert.equal(generationFailureClass(error),'GRAPHICS_REPLACEMENT_REPORT');
  assert.equal(shouldRetryGenerationError(error),true);
});


test('verified APK learning preserves game-source and QA-only dispositions through source generation',()=>{
  const gamePrinciple='id=persistent-contextual-action-controls;scope=mobile-interaction-observation;lesson=keep contextual controls visible;apply=keep controls beside play';
  const qaPrinciple='id=semantic-gameplay-input-plus-survival;scope=qa-evidence;lesson=validate runtime;apply=check process survival';
  const rows=[
    {id:'external-black-box-a-run-1',verified:true,authority:'verified-task-playbook',distilledApplicationPrinciples:[gamePrinciple],distilledAvoidancePrinciples:['A-no-clone']},
    {id:'external-black-box-b-run-2',verified:true,authority:'verified-task-playbook',distilledApplicationPrinciples:[qaPrinciple],distilledAvoidancePrinciples:['B-no-hidden-inference']}
  ];
  const order={
    target:'web',selectedTask:{gameId:'demo'},department:'development',goal:'실제 게임 기능 개발',qa:[],
    knowledgeApplicationContract:{
      mandatoryForGameTarget:true,
      verifiedExternalLearningIds:rows.map(row=>row.id),
      verifiedExternalLearningRetrievedCount:2,
      retrievedVerifiedExternalLearningTruncationForbidden:true,
      allRetrievedPrinciplesHaveExplicitDisposition:true,
      verifiedExternalLearningDispositions:[
        {id:'persistent-contextual-action-controls',disposition:'APPLIED_GAME_SOURCE'},
        {id:'semantic-gameplay-input-plus-survival',disposition:'VALIDATION_ONLY'}
      ]
    },
    unifiedLearning:{playbookReuse:rows}
  };
  const contract=buildVerifiedExternalLearningPromptContract(order);
  assert.equal(contract.count,2);
  assert.equal(contract.sourcePrincipleCount,1);
  assert.match(contract.block,/APPLY=id=persistent-contextual-action-controls/);
  assert.doesNotMatch(contract.block,/APPLY=id=semantic-gameplay-input-plus-survival/);
  assert.match(contract.block,/DISPOSITION=semantic-gameplay-input-plus-survival:VALIDATION_ONLY/);
  assert.match(contract.block,/sourcePromptScope=ALL_DISPOSED_APPLICATION_PRINCIPLES/);
  assert.doesNotMatch(contract.block,/\nAVOID=/);
  assert.doesNotMatch(contract.block,/\nALLOWED=/);
  assert.doesNotMatch(contract.block,/\nFORBIDDEN=/);
  const context={files:[{path:'index.html',content:'<button id="play">Play</button>',editable:true,truncated:false}],bytes:38};
  const initial=buildPrompt(order,context,['index.html'],{verifiedExternalLearningContract:contract});
  assert.equal(verifiedExternalLearningBlockFromPrompt(initial),contract.block);
  // 최초 요청에서도 분류 전 원문을 중복 주입하지 않고 검증된 계약만 한 번 전달한다.
  const learning={kind:'vibe2-unified-learning-context',playbookReuse:rows,
    experience:[{id:'local-save',reusablePatterns:['preserve-existing-save']} ]};
  const rawGoal='실제 게임 기능 개발\n\n'+learningGuidance(learning)+'\n\nOWNER: keep all save keys';
  const withLearning=buildPrompt({...order,goal:rawGoal,unifiedLearning:learning},context,['index.html']);
  assert.equal(withLearning.split(gamePrinciple).length-1,1);
  assert.ok(!withLearning.includes(qaPrinciple));
  assert.match(withLearning,/DISPOSITION=semantic-gameplay-input-plus-survival:VALIDATION_ONLY/);
  assert.match(withLearning,/preserve-existing-save/);
  assert.match(withLearning,/OWNER: keep all save keys/);
  assert.match(withLearning,/verified-commercial-app-reuse=external-black-box-a-run-1/);
  assert.equal(verifiedExternalLearningBlockFromPrompt(withLearning),contract.block);
  assert.equal(withLearning.split('A-no-clone').length-1,0);
  assert.equal(rows[0].distilledAvoidancePrinciples.includes('A-no-clone'),true);
  assert.match(withLearning,/nonSourceAvoidanceAndUsePolicy=RETAINED_IN_VERIFIED_MEMORY_AND_QA/);
  assert.equal(rawGoal.includes(qaPrinciple),true);
  const customGoal=rawGoal.replace('Studio-local 또는 캐시된 로컬 증거는 cloud production runtime PASS를 대신하지 않는다.','사용자 수정 학습 지시');
  const custom=buildPrompt({...order,goal:customGoal,unifiedLearning:learning},context,['index.html']);
  assert.ok(custom.includes(customGoal),'정확히 일치하지 않는 사용자 지시는 삭제하지 않는다');

  const retry=buildGenerationRetryPrompt(initial,{error:new Error('timeout'),responsibleFiles:['index.html'],attempt:2});
  assert.equal(verifiedExternalLearningBlockFromPrompt(retry),contract.block);
  const focused=buildFocusedReplaceOnlyPrompt(initial,{error:new Error('timeout'),responsibleFiles:['index.html']});
  assert.ok(focused);
  assert.equal(verifiedExternalLearningBlockFromPrompt(focused.prompt),contract.block);
  const expansion=buildFullWebExpansionPrompt(initial,{content:'<!doctype html><html><body><main id="game"></main></body></html>'},{stage:1,minBytes:9000,maxBytes:18000});
  assert.equal(verifiedExternalLearningBlockFromPrompt(expansion),contract.block);
  assert.throws(()=>buildVerifiedExternalLearningPromptContract({...order,unifiedLearning:{playbookReuse:[rows[0]]}}),/ROW_MISSING:external-black-box-b-run-2/);
  assert.throws(()=>buildVerifiedExternalLearningPromptContract({...order,knowledgeApplicationContract:{...order.knowledgeApplicationContract,verifiedExternalLearningDispositions:[]}}),/DISPOSITION_DRIFT/);
});

test('oversized stale learning guidance is deduplicated without truncating the verified contract',()=>{
  const principle='id=persistent-contextual-action-controls;scope=mobile-interaction-observation;lesson=keep contextual controls visible;apply=keep controls beside play';
  const row={id:'external-black-box-a-run-1',verified:true,authority:'verified-task-playbook',distilledApplicationPrinciples:[principle],distilledAvoidancePrinciples:['no-clone']};
  const order={
    target:'unity',selectedTask:{gameId:'demo'},department:'development',qa:[],
    knowledgeApplicationContract:{
      mandatoryForGameTarget:true,
      verifiedExternalLearningIds:[row.id],
      verifiedExternalLearningRetrievedCount:1,
      retrievedVerifiedExternalLearningTruncationForbidden:true,
      allRetrievedPrinciplesHaveExplicitDisposition:true,
      verifiedExternalLearningDispositions:[{id:'persistent-contextual-action-controls',disposition:'APPLIED_GAME_SOURCE'}]
    },
    unifiedLearning:{playbookReuse:[row]},
    goal:[
      '실제 Unity 모바일 입력을 개선한다.',
      '[VIBE VERIFIED LEARNING MOTOR]',
      ('- stale-compiled-commercial-principle='+principle+'\n').repeat(900),
      '[STUDIO_QUALITY_EVOLUTION] cycle=1; phase=BUILD_UP; focus=USABILITY'
    ].join('\n')
  };
  const contract=buildVerifiedExternalLearningPromptContract(order);
  const context={files:[{path:'Assets/Scripts/Game.cs',content:'class Game {}',editable:true,truncated:false}],bytes:13};
  const prompt=buildPrompt(order,context,['Assets/Scripts/Game.cs'],{verifiedExternalLearningContract:contract});
  assert.equal(verifiedExternalLearningBlockFromPrompt(prompt),contract.block);
  assert.equal(prompt.split(principle).length-1,1);
  assert.doesNotMatch(prompt,/stale-compiled-commercial-principle/);
  assert.match(prompt,/\[STUDIO_QUALITY_EVOLUTION\]/);
  assert.ok(Buffer.byteLength(prompt,'utf8')<12000);
});

test('Studio initial prompt compacts repeated directive prose within the base model context',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/studioInitial\?1500:\(oversizedInitial\?3500:5000\)/);
  assert.doesNotMatch(source,/studioInitial\?2500/);
  const external=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions=1/1; sourcePrinciples=1; validationOnly=0; truncation=FORBIDDEN',
    '[EXTERNAL_LEARNING source-a]',
    'DISPOSITION=mobile-controls:APPLIED_GAME_SOURCE;GAME=demo;TARGET=UNITY;DOMAINS=MOBILE_INPUT',
    'APPLY=id=mobile-controls;lesson='+('touch feedback '.repeat(1200)),
    '[END_EXTERNAL_LEARNING source-a]',
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  const long='connected usability detail '.repeat(1200);
  const directive=[
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=demo-g1 generation=1 primaryFocus=USABILITY',
    'gameIdentity=demo defense',
    'primaryGoal=make the next mobile action clear',
    'implementationUnit='+long,
    ...Array.from({length:8},(_,index)=>`sourceAnchors=Assets/Scripts/Game.cs:${index+1} METHOD Step${index} CURRENT=old INTENDED=${long} ACCEPT=visible feedback`),
    'contentBundle='+long,
    'gameplay='+long,
    'uxInput='+long,
    'preserve=save keys and gameplay values',
    'acceptance=three connected source deltas',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]'
  ].join('\n');
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: improve mobile usability',
    external,
    '[STUDIO QUALITY EVOLUTION]',
    directive,
    'Allowed edit paths: Assets/Scripts/Game.cs',
    '=== FILE Assets/Scripts/Game.cs [EDITABLE] ===',
    ('void Step() { HandleTouch(); }\n').repeat(800)
  ].join('\n');
  const initial=buildGenerationRetryPrompt(prompt,{responsibleFiles:['Assets/Scripts/Game.cs'],attempt:1,studioInitial:true});
  const compactLearning=verifiedExternalLearningBlockFromPrompt(initial);
  assert.match(compactLearning,/\[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN\]/);
  assert.match(compactLearning,/\[EXTERNAL_LEARNING source-a\]/);
  assert.match(compactLearning,/DISPOSITION=mobile-controls:APPLIED_GAME_SOURCE/);
  assert.match(compactLearning,/APPLY=id=mobile-controls;lesson=/);
  assert.match(compactLearning,/\[COMPACTED_DUPLICATE_DETAIL\]/);
  assert.match(compactLearning,/\[END_EXTERNAL_LEARNING source-a\]/);
  assert.match(compactLearning,/\[VERIFIED EXTERNAL BLACK-BOX LEARNING END\]/);
  assert.ok(Buffer.byteLength(compactLearning,'utf8')<Buffer.byteLength(external,'utf8'));
  assert.equal((initial.match(/^sourceAnchors=/gm)||[]).length,3);
  assert.ok(Buffer.byteLength(initial,'utf8')<50000);
  assert.equal(sourcePromptContextWindow(initial,{baseContextWindow:16384,maxPredict:3072}),16384);
});

test('source prompt context expands by selected local model capability without forcing external AI',()=>{
  const huge='x'.repeat(120000);
  assert.equal(localModelContextLimit('qwen3:1.7b'),40960);
  assert.equal(localModelContextLimit('qwen3:4b-instruct'),262144);
  assert.equal(sourcePromptContextWindow(huge,{baseContextWindow:32768,maxPredict:3072,model:'qwen3:1.7b'}),40960);
  assert.equal(sourcePromptContextWindow(huge,{baseContextWindow:65536,maxPredict:3072,model:'qwen3:1.7b'}),40960);
  assert.equal(sourcePromptContextWindow(huge,{baseContextWindow:32768,maxPredict:3072,model:'qwen3:4b-instruct'}),65536);
});

test('zero-output focused retry compacts oversized goal into the canonical 8K context budget',()=>{
  const cwd=tempRoot();
  const relative='index.html';
  write(path.join(cwd,relative),[
    '<main id="game"></main>',
    '<script>',
    'function draw(){ state.frames += 1; }',
    '</script>'
  ].join('\n')+'\n');
  const prompt=[
    'Engine: web',
    'Goal: '+('preserve existing gameplay while improving the exact visible responsibility '.repeat(4000)),
    'Allowed edit paths: '+relative,
    '=== FILE '+relative+' [EDITABLE] ===',
    fs.readFileSync(path.join(cwd,relative),'utf8')
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 첫 출력 시간 초과: 120000ms'),
    responsibleFiles:[relative],
    sourceRoot:cwd
  });
  assert.ok(focused);
  assert.ok(Buffer.byteLength(focused.prompt,'utf8')<20000);
  assert.equal(sourcePromptContextWindow(focused.prompt,{baseContextWindow:8192,maxPredict:384}),8192);
  assert.match(focused.prompt,/^Goal: /m);
  assert.match(focused.prompt,/COMPACTED_DUPLICATE_DETAIL/);
});

test('fan-in accepts only proven model-prompt or deterministic APK learning application',()=>{
  const workflowSource=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workflowSource,/verified-external-learning-source-prompt-unproven/);
  assert.match(workflowSource,/const deterministicLearningProof=/);
  assert.match(workflowSource,/const sourcePromptLearningOk=!sourcePromptLearningRequired\|\|promptLearningProof\|\|deterministicLearningProof/);
  assert.match(workflowSource,/const effectiveCandidateOk=candidateOk&&sourcePromptLearningOk/);
  assert.match(workflowSource,/actualSourcePromptVerified:promptLearningProof/);
  assert.match(workflowSource,/actualSourceGenerationLearningMode:deterministicLearningProof\?'DETERMINISTIC_CONTRACT'/);
});


test('runtime model-call gate rejects missing APK disposition or source principle',()=>{
  const contract={required:true,ids:['external-black-box-a','external-black-box-b']};
  const prompt=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions=2/2; sourcePrinciples=1; validationOnly=1; truncation=FORBIDDEN',
    '[EXTERNAL_LEARNING external-black-box-a]',
    'DISPOSITION=persistent-contextual-action-controls:APPLIED_GAME_SOURCE;GAME=demo;TARGET=WEB;DOMAINS=PLAYER_INPUT_AND_TOUCH',
    'APPLY=id=persistent-contextual-action-controls',
    '[END_EXTERNAL_LEARNING external-black-box-a]',
    '[EXTERNAL_LEARNING external-black-box-b]',
    'DISPOSITION=semantic-gameplay-input-plus-survival:VALIDATION_ONLY;GAME=demo;TARGET=WEB;DOMAINS=NONE',
    '[END_EXTERNAL_LEARNING external-black-box-b]',
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  assert.equal(assertVerifiedExternalLearningPromptCoverage(prompt,contract).count,2);
  assert.throws(()=>assertVerifiedExternalLearningPromptCoverage(prompt.replace('[EXTERNAL_LEARNING external-black-box-b]','[EXTERNAL_LEARNING external-black-box-c]'),contract),/IDS_MISMATCH/);
  assert.throws(()=>assertVerifiedExternalLearningPromptCoverage(prompt.replace('APPLY=id=persistent-contextual-action-controls',''),contract),/APPLY_MISMATCH/);
});

test('mandatory verified APK learning disables deterministic diagnostic source bypass',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/deterministicDiagnostic=!allowFullRewrite&&verifiedExternalLearningContract\.required!==true/);
  assert.match(source,/assertVerifiedExternalLearningPromptCoverage\(attemptPrompt,verifiedExternalLearningContract\|\|\{\}\)/);
  assert.match(source,/verifiedExternalLearningRuntimePromptAllAttempts/);
});


test('source worker emits auditable APK learning prompt telemetry before generation',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/VIBE2_VERIFIED_EXTERNAL_LEARNING_SOURCE_PROMPT=PASS/);
  assert.match(workerSource,/VIBE2_VERIFIED_EXTERNAL_LEARNING_SOURCE_PROMPT_COUNT=/);
  assert.match(workerSource,/VIBE2_VERIFIED_EXTERNAL_LEARNING_SOURCE_PROMPT_IDS=/);
});


test('model path line locators are stripped before extension validation',()=>{
  const candidate=normalizeCandidate({
    edits:[{path:'Assets/Scripts/Player.cs:149',find:'return 1;',replace:'return 2;'}]
  },{
    target:'unity',
    responsibleFiles:['Assets/Scripts/Player.cs'],
    sourceRootRelative:'unity-games/demo'
  });
  assert.equal(candidate.edits[0].path,'Assets/Scripts/Player.cs');

  const hashCandidate=normalizeCandidate({
    edits:[{path:'Assets/Scripts/Player.cs#L149-L151',find:'return 2;',replace:'return 3;'}]
  },{
    target:'unity',
    responsibleFiles:['Assets/Scripts/Player.cs'],
    sourceRootRelative:'unity-games/demo'
  });
  assert.equal(hashCandidate.edits[0].path,'Assets/Scripts/Player.cs');
});

test('Unity bootstrap pair retry explicitly forbids empty edits and requires both files',()=>{
  const retry=buildGenerationRetryPrompt([
    'Engine: unity',
    'Goal: bootstrap real Unity Web gameplay',
    'Allowed edit paths: Assets/Scripts/GameCore.cs, Assets/Scripts/RuntimeBootstrap.cs',
    '=== FILE Assets/Scripts/GameCore.cs [EDITABLE] ===',
    'class GameCore {}',
    '=== FILE Assets/Scripts/RuntimeBootstrap.cs [EDITABLE] ===',
    'class RuntimeBootstrap {}'
  ].join('\n'),{
    error:new Error('후보가 실제 source 변경을 생성하지 않음'),
    responsibleFiles:['Assets/Scripts/GameCore.cs','Assets/Scripts/RuntimeBootstrap.cs'],
    attempt:2,
    multiFilePairRequired:true
  });
  assert.match(retry,/edits array MUST NOT be empty/i);
  assert.match(retry,/at least two edits total/i);
  assert.match(retry,/Every replace must differ from find/i);
});

test('local Roblox visual retry targets gameplay visuals and keeps a bounded build-up prompt',()=>{
  const root=tempRoot();
  const sourceRoot=path.join(root,'roblox-games','cozy-island');
  write(path.join(sourceRoot,'server/BattleVisual.luau'),
    'local TweenService=game:GetService("TweenService")\nlocal pulse=Color3.fromRGB(70,116,165)\nTweenService:Create(pulse,TweenInfo.new(1.8),{Position=goal}):Play()\n');
  write(path.join(sourceRoot,'shared/QACamera.luau'),
    'local button=Instance.new("TextButton")\nbutton.BackgroundColor3=Color3.fromRGB(35,38,46)\n');
  const directive=[
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=cozy-g2',
    'primaryGoal=실제 전투 연출과 움직임을 개선한다.',
    'sourceAnchors=server/BattleVisual.luau',
    'expectedPlayerEffect=전투 상태를 명확하게 본다.',
    'contentBundle='+('unrelated-system-detail '.repeat(500)),
    'contentRule='+('unrelated-world-rule '.repeat(500)),
    'visual=지역 색과 실제 Tween 모션을 연결',
    'platform=Roblox native render',
    'preserve=전투 숫자와 저장',
    'acceptance=실제 렌더 변화',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]'
  ].join('\n');
  const prompt=[
    '[PRESENTATION_PASS:ASSET_ADAPTATION]',
    'Engine: roblox',
    'Goal: improve actual battle visuals',
    directive,
    'Allowed edit paths: shared/QACamera.luau, server/BattleVisual.luau',
    '=== FILE shared/QACamera.luau [EDITABLE] ===',
    'button.BackgroundColor3=Color3.fromRGB(35,38,46)',
    '=== FILE server/BattleVisual.luau [EDITABLE] ===',
    'local pulse=Color3.fromRGB(70,116,165)',
    'TweenService:Create(pulse,TweenInfo.new(1.8),{Position=goal}):Play()'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:['shared/QACamera.luau','server/BattleVisual.luau'],
    sourceRoot
  });
  assert.ok(focused);
  assert.equal(focused.spec.path,'server/BattleVisual.luau');
  assert.match(focused.prompt,/primaryGoal=실제 전투 연출/);
  assert.match(focused.prompt,/visual=지역 색/);
  assert.doesNotMatch(focused.prompt,/unrelated-system-detail/);
  assert.ok(Buffer.byteLength(focused.prompt,'utf8')<7000);
});


test('asset-development Roblox presentation always keeps the bounded local-model asset path',()=>{
  const base={
    target:'roblox',
    goal:'[WORLD_LOBBY_FIRST] preserve lobby flow\n[PRESENTATION_PASS:ASSET_ADAPTATION] improve native graphics',
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false},
    selectedTask:{goal:'[WORLD_LOBBY_FIRST] preserve lobby flow',evidence:['world-lobby-first:v1']}
  };
  assert.equal(robloxDeterministicPresentationEligible(base),false);
  assert.equal(robloxDeterministicPresentationEligible({
    ...base,
    selectedTask:{...base.selectedTask,assetProductionLane:true,evidence:['world-lobby-first:v1','asset-production-parallel:v1']}
  }),false);
  assert.equal(robloxDeterministicPresentationEligible({
    target:'roblox',
    goal:'[PRESENTATION_PASS:ASSET_ADAPTATION] improve native graphics',
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false},
    selectedTask:{assetProductionLane:true,evidence:['asset-production-parallel:v1']}
  }),false);
  assert.equal(robloxDeterministicPresentationEligible({
    target:'roblox',
    goal:'[PRESENTATION_PASS:ASSET_ADAPTATION] improve native graphics',
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false},
    selectedTask:{evidence:[]}
  }),true);
});


test('deterministic Roblox build-up creates real style and motion edits without a model',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'roblox-games/demo');
  const relative='client/Game.client.luau';
  const source=[
    'local Players = game:GetService("Players")',
    'local player = Players.LocalPlayer',
    'local gui = Instance.new("ScreenGui")',
    'local root = Instance.new("Frame")',
    'root.Name = "Root"',
    'root.AnchorPoint = Vector2.new(0.5, 1)',
    'root.Position = UDim2.fromScale(0.5, 0.98)',
    'root.Size = UDim2.new(1, -24, 0, 360)',
    'root.BackgroundTransparency = 0.15',
    'root.BackgroundColor3 = Color3.fromRGB(18, 28, 48)',
    'root.Parent = gui',
    'local title = Instance.new("TextLabel")',
    'title.BackgroundTransparency = 1',
    'title.TextColor3 = Color3.fromRGB(245, 248, 255)',
    'title.TextScaled = true',
    'title.Text = string.format("%s · %s · %s", Config.GameName, Config.Genre, Config.PlayMode)',
    'title.Parent = root',
    'local status = Instance.new("TextLabel")',
    'status.BackgroundColor3 = Color3.fromRGB(10, 17, 30)',
    'status.TextColor3 = Color3.fromRGB(220, 232, 250)',
    'status.TextScaled = true',
    'status.Parent = root',
    ''
  ].join('\n');
  write(path.join(sourceRoot,relative),source);
  const workOrder={
    target:'roblox',
    gameId:'demo',
    presentationQuality:{
      required:true,
      pass:'ASSET_ADAPTATION',
      graphicsReplacement:{
        required:true,
        adaptiveCount:{minimumActual:1,maximumActual:60},
        surfaces:['HUD','MENU'],
        reuseModes:['ADAPT_RESTYLE_AND_RETARGET'],
        beforeAfterEvidenceRequired:true,
        perReplacementSourceEvidenceRequired:true,
        actualReplacementCountMustEqualGroundedEvidenceCount:true,
        selfReportedCountWithoutGroundedSourceEvidenceCannotPass:true
      }
    }
  };
  const verifiedExternalLearningContract={
    required:true,
    ids:['external-black-box-demo'],
    count:1,
    coveragePct:100,
    block:'[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]\ndispositions=1/1; sourcePrinciples=1; validationOnly=0; truncation=FORBIDDEN\n[EXTERNAL_LEARNING external-black-box-demo]\nDISPOSITION=p1:APPLIED_GAME_SOURCE;GAME=demo;TARGET=roblox;DOMAINS=UI;GENRE_MOOD=DEMO\nAPPLY=use clear native UI motion and contrast\n[END_EXTERNAL_LEARNING external-black-box-demo]\n[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  };
  const first=deterministicRobloxBuildUpCandidate({
    order:workOrder,
    sourceRoot,
    sourceRootRelative:'roblox-games/demo',
    responsibleFiles:[relative],
    verifiedExternalLearningContract
  });
  assert.ok(first);
  assert.equal(first.generation.mode,'DETERMINISTIC_ROBLOX_BUILDUP');
  assert.equal(first.generation.deterministicRobloxBuildStage,1);
  assert.equal(first.candidate.edits.length,3);
  const changed=first.candidate.edits.map(row=>row.replace).join('\n');
  assert.match(changed,/TweenService/);
  assert.match(changed,/Position = deterministicGameplayHudEntryPosition/);
  assert.match(changed,/UIGradient/);
  assert.match(changed,/Color3\.fromRGB/);
  assert.equal(first.generation.deterministicVerifiedExternalLearningApplied,true);
  assert.deepEqual(first.generation.deterministicVerifiedExternalLearningIds,['external-black-box-demo']);
  assert.equal(first.generation.deterministicVerifiedExternalLearningCoveragePct,100);
  assert.equal(first.generation.deterministicVerifiedExternalLearningContractConsumed,true);
  assert.equal(evaluatePresentationCandidateDelta({
    candidate:first.candidate,
    sourceRoot,
    contract:workOrder.presentationQuality
  }).pass,true);
  const graphics=evaluateGraphicsReplacementReport({
    candidate:first.candidate,
    contract:workOrder.presentationQuality.graphicsReplacement
  });
  assert.equal(graphics.pass,true);
  assert.equal(graphics.report.actualCount,3);
  assert.equal(graphics.groundedCount,3);

  applyExactEdits(sourceRoot,first.candidate.edits);
  const second=deterministicRobloxBuildUpCandidate({
    order:workOrder,
    sourceRoot,
    sourceRootRelative:'roblox-games/demo',
    responsibleFiles:[relative],
    verifiedExternalLearningContract
  });
  assert.ok(second);
  assert.equal(second.generation.deterministicRobloxBuildStage,2);
  assert.equal(second.candidate.edits.length,3);
  assert.ok(second.candidate.edits.every(row=>/VIBE2_DETERMINISTIC_ROBLOX_BUILDUP_/.test(row.find)));
});


test('deterministic Roblox build-up keeps motion when Root styling was already customized',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'roblox-games/line-defense');
  const relative='client/Game.client.luau';
  const source=[
    'local gui = Instance.new("ScreenGui")',
    'local root = Instance.new("Frame")',
    'root.Name = "Root"',
    'root.AnchorPoint = Vector2.new(0.5, 1)',
    'root.Position = UDim2.fromScale(0.5, 0.98)',
    'root.Size = UDim2.new(1, -24, 0, 360)',
    'root.BackgroundTransparency = 0.15',
    'local studioUi = {}',
    'root.BackgroundColor3 = Color3.fromRGB(22, 34, 58)',
    'root:SetAttribute("StudioAssetBindingVersion", 2)',
    'root.Parent = gui',
    'local title = Instance.new("TextLabel")',
    'title.BackgroundTransparency = 1',
    'title.TextColor3 = Color3.fromRGB(245, 248, 255)',
    'title.TextScaled = true',
    'title.Text = string.format("%s · %s · %s", Config.GameName, Config.Genre, Config.PlayMode)',
    'title.Parent = root',
    'local status = Instance.new("TextLabel")',
    'status.BackgroundColor3 = Color3.fromRGB(10, 17, 30)',
    'status.TextColor3 = Color3.fromRGB(220, 232, 250)',
    'status.TextScaled = true',
    'status.Parent = root',
    ''
  ].join('\n');
  write(path.join(sourceRoot,relative),source);
  const result=deterministicRobloxBuildUpCandidate({
    order:{
      target:'roblox',
      gameId:'line-defense',
      presentationQuality:{required:true,pass:'ASSET_ADAPTATION'}
    },
    sourceRoot,
    sourceRootRelative:'roblox-games/line-defense',
    responsibleFiles:[relative]
  });
  assert.ok(result);
  assert.equal(result.candidate.edits.length,3);
  const rootEdit=result.candidate.edits.find(row=>/TweenService/.test(row.replace));
  assert.ok(rootEdit);
  assert.equal(rootEdit.find,'root.Parent = gui');
  assert.match(rootEdit.replace,/VIBE2_DETERMINISTIC_ROBLOX_BUILDUP_ROOT_BEGIN stage=1/);
  assert.match(rootEdit.replace,/deterministicGameplayHudTweenService:Create/);
});

test('deterministic Roblox build-up supports compact custom HUDs without the root title status template',()=>{
  const cwd=tempRoot();
  const sourceRoot=path.join(cwd,'roblox-games/custom-hud');
  const relative='client/Game.client.luau';
  const source=[
    'local gui=Instance.new("ScreenGui");gui.Name="RPGHUD";gui.Parent=game.Players.LocalPlayer:WaitForChild("PlayerGui")',
    'local startupOverlay=Instance.new("Frame");startupOverlay.Size=UDim2.fromScale(1,1);startupOverlay.BackgroundColor3=Color3.fromRGB(19,21,29);startupOverlay.Parent=gui',
    'local stats=Instance.new("Frame");stats.Name="RPGTopHUD";stats.Size=UDim2.fromOffset(270,88);stats.Position=UDim2.fromOffset(8,8);stats.BackgroundColor3=Color3.fromRGB(25,28,35);stats.Parent=gui',
    'local title=Instance.new("TextLabel");title.Text="Custom RPG";title.Parent=stats'
  ].join('\n');
  write(path.join(sourceRoot,relative),source);
  const order={
    target:'roblox',
    gameId:'custom-hud',
    presentationQuality:{
      required:true,
      pass:'ASSET_ADAPTATION',
      graphicsReplacement:{
        required:true,
        surfaces:['HUD'],
        reuseModes:['ADAPT_RESTYLE_AND_RETARGET'],
        beforeAfterEvidenceRequired:true,
        perReplacementSourceEvidenceRequired:true,
        actualReplacementCountMustEqualGroundedEvidenceCount:true,
        selfReportedCountWithoutGroundedSourceEvidenceCannotPass:true
      }
    }
  };
  const first=deterministicRobloxBuildUpCandidate({
    order,
    sourceRoot,
    sourceRootRelative:'roblox-games/custom-hud',
    responsibleFiles:[relative]
  });
  assert.ok(first);
  assert.equal(first.generation.mode,'DETERMINISTIC_ROBLOX_BUILDUP');
  assert.equal(first.candidate.edits.length,1);
  assert.equal(first.candidate.edits[0].find,'stats.Parent=gui');
  assert.match(first.candidate.edits[0].replace,/VIBE2_DETERMINISTIC_ROBLOX_BUILDUP_SURFACE_BEGIN stage=1/);
  assert.match(first.candidate.edits[0].replace,/local deterministicGameplaySurfaceTarget = stats/);
  assert.match(first.candidate.edits[0].replace,/deterministicGameplaySurfaceTweenService:Create/);
  assert.doesNotMatch(first.candidate.edits[0].replace,/local deterministicGameplaySurfaceTarget = startupOverlay/);
  assert.equal(first.candidate.graphicsReplacementReport?.actualCount,3);
  assert.deepEqual(
    first.candidate.graphicsReplacementReport?.replacementEvidence?.map(row=>row.bindingKey),
    ['DeterministicGameplaySurfaceCorner','DeterministicGameplaySurfaceStroke','DeterministicGameplaySurfaceGradient']
  );

  applyExactEdits(sourceRoot,first.candidate.edits);
  const second=deterministicRobloxBuildUpCandidate({
    order,
    sourceRoot,
    sourceRootRelative:'roblox-games/custom-hud',
    responsibleFiles:[relative]
  });
  assert.ok(second);
  assert.equal(second.generation.deterministicRobloxBuildStage,2);
  assert.equal(second.candidate.edits.length,1);
  assert.match(second.candidate.edits[0].find,/VIBE2_DETERMINISTIC_ROBLOX_BUILDUP_SURFACE_BEGIN stage=1/);
  assert.match(second.candidate.edits[0].replace,/VIBE2_DETERMINISTIC_ROBLOX_BUILDUP_SURFACE_BEGIN stage=2/);
});

test('Roblox deterministic workflow activates only for an explicit deterministic work order and never falls back to Ollama',()=>{
  const worker=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(worker,/const deterministicRobloxMode=robloxDeterministicPresentationEligible\(order\)/);
  assert.match(worker,/process\.env\.DETERMINISTIC_SOURCE/);
  assert.match(worker,/const deterministicRobloxRequired=deterministicRobloxMode/);
  assert.match(worker,/DETERMINISTIC_ROBLOX_BUILDUP_REQUIRED:NO_VALID_LOCAL_CANDIDATE/);
  assert.match(worker,/if\(!generated&&deterministicRobloxRequired\)/);
});

test('continuous workflow marks Roblox text source as model-independent',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
  assert.match(workflow,/VIBE2_ROBLOX_DETERMINISTIC_SOURCE: 'true'/);
  assert.match(workflow,/reason='ROBLOX_DETERMINISTIC_SOURCE'/);
  assert.match(workflow,/VIBE2_ROBLOX_SOURCE_MODE=DETERMINISTIC_LOCAL/);
  assert.match(workflow,/VIBE2_LOCAL_MODEL_REQUIRED=NO/);
  assert.match(workflow,/VIBE2_ACTIVE_SOURCE_PROVIDER=DETERMINISTIC_LOCAL/);
  assert.match(workflow,/verifiedExternalLearningDeterministicContractConsumed/);
  assert.match(workflow,/deterministicLearningProof/);
});


test('local model output limit triggers bounded adaptive retry without external AI',async(t)=>{
  const cwd=tempRoot(),requests=[];
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],taskId:'truncated-local-repair'})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const index=requests.length;
      const response=index===1?JSON.stringify({edits:[{path:'index.html',find:'NOT_PRESENT',replace:'changed'}],newFiles:[],replaceFiles:[]})
        :index===2?'{"replace":"<button id=\\"play\\">Continue'
        :JSON.stringify({replace:'<button id="play">Continue</button>'});
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify({response,done:true,done_reason:index===2?'length':'stop'})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd});
  assert.equal(requests.length,3);
  assert.equal(requests[1].options.num_predict,384);
  assert.equal(requests[2].options.num_predict,768);
  assert.equal(requests[2].think,false);
  assert.equal(result.generation.attempts,3);
  assert.equal(result.generation.maxPredict,768);
  assert.deepEqual(result.changedFiles,['index.html']);
});


test('Luau presentation anchors exclude open callbacks and QA camera instrumentation',()=>{
  const source=[
    'QACamera.install(C,gui,function()',
    ' return shots',
    'end)',
    'QACamera.install(C,gui,function() return shots end)',
    'if camera.CameraSubject==h then foundationRemote:FireServer("CAMERA_READY");break end',
    'button.Activated:Connect(function()',
    ' label.Text = "ready"',
    'end)',
    'if hasStudioAssetAtom("FRAME_PANEL") then',
    'panel.BackgroundColor3 = Color3.fromRGB(20, 40, 60)',
    'end'
  ].join('\n');
  const prompt='Engine: roblox\nGoal: presentation\nAllowed edit paths: client/Game.client.luau\n=== FILE client/Game.client.luau [EDITABLE] ===\n'+source;
  const anchors=exactRetryAnchorSuggestions(prompt,{max:5,responsibleFiles:['client/Game.client.luau']});
  assert.ok(anchors.includes('panel.BackgroundColor3 = Color3.fromRGB(20, 40, 60)'));
  assert.ok(anchors.every(anchor=>!anchor.includes('QACamera')&&!anchor.includes('foundationRemote')&&!anchor.includes('Connect(function()')&&!anchor.startsWith('if hasStudioAssetAtom')));
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{responsibleFiles:['client/Game.client.luau']});
  assert.equal(focused.spec.find,'panel.BackgroundColor3 = Color3.fromRGB(20, 40, 60)');
});

test('Luau focused retry uses a body statement instead of an incomplete function declaration',()=>{
  const prompt=['Engine: roblox','Goal: repair rendering','Allowed edit paths: client/Game.client.luau',
    '=== FILE client/Game.client.luau [EDITABLE] ===','local function render()',
    '  status.Text = "ready"','end'].join('\n');
  const anchors=exactRetryAnchorSuggestions(prompt,{max:5,responsibleFiles:['client/Game.client.luau']});
  assert.ok(anchors.includes('  status.Text = "ready"'));
  assert.ok(!anchors.includes('local function render()'));
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{error:new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:FUNCTION_HEADER_PREMATURE_END:client/Game.client.luau'),responsibleFiles:['client/Game.client.luau']});
  assert.equal(focused.spec.find,'  status.Text = "ready"');
  assert.match(focused.prompt,/LUA SCOPE REPAIR/);
  assert.match(focused.prompt,/Do not append an end that closes the enclosing function/);
});

test('gameplay recovery ignores incidental visual vocabulary and follows the declared source owner',()=>{
  const prompt=[
    'Engine: roblox',
    'Goal: repair capture state persistence',
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=capture-g2 primaryFocus=STABILITY',
    'primaryGoal=Persist the captured monster after a successful capture.',
    'sourceAnchors=roblox-games/demo/server/Game.server.luau:1 FUNCTION capture CURRENT=not saved INTENDED=persist capture ACCEPT=reload retains capture',
    'sourceAnchors=roblox-games/demo/client/Game.client.luau:2 FUNCTION render CURRENT=weak visual INTENDED=clear visual ACCEPT=visible',
    'gameplay=Capture must update the authoritative collection before save.',
    'visual=GRAPHICS and VISUAL improvements remain separate responsibilities.',
    'preserve=SAVE_KEYS',
    'acceptance=RELOAD_CAPTURED_COLLECTION',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]',
    'Allowed edit paths: shared/GameConfig.luau, server/Game.server.luau, client/Game.client.luau',
    '=== FILE shared/GameConfig.luau [EDITABLE] ===',
    'local config = { VisualStyle = "forest" }',
    '=== FILE server/Game.server.luau [EDITABLE] ===',
    'state.captured = capturedMonster',
    '=== FILE client/Game.client.luau [EDITABLE] ===',
    'panel.BackgroundColor3 = Color3.fromRGB(18,28,48)'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt);
  assert.equal(focused.spec.path,'server/Game.server.luau');
  assert.equal(focused.spec.find,'state.captured = capturedMonster');
  assert.match(focused.prompt,/gameplay=Capture must update the authoritative collection before save\./);
  assert.match(focused.prompt,/INTENDED=persist capture ACCEPT=reload retains capture/);
  assert.match(focused.prompt,/SAVE_KEYS/);
  assert.match(focused.prompt,/RELOAD_CAPTURED_COLLECTION/);
  assert.doesNotMatch(focused.prompt,/sourceAnchors=.*client\/Game/);
  assert.doesNotMatch(focused.prompt,/PRESENTATION TASK HARD RULE|ROBLOX VISUAL ANCHOR RULE/);
});

test('focused recovery removes sibling anchor payloads without truncating the owned instructions or external learning',()=>{
  const own='server/Game.server.luau:1 FUNCTION capture CURRENT=missing INTENDED=save collection ACCEPT=reload';
  const sibling='client/Game.client.luau:2 FUNCTION render CURRENT='+('unrelated visual detail '.repeat(500))+' INTENDED=visible ACCEPT=rendered';
  const external='[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]\nexternal principle stays intact\n[VERIFIED EXTERNAL BLACK-BOX LEARNING END]';
  // Exercise the legacy joined format as well as the current per-anchor format.
  for(const anchors of ['sourceAnchors='+own+' | '+sibling,'sourceAnchors='+own+'\nsourceAnchors='+sibling]){
    const prompt=[
      'Engine: roblox','Goal: repair collection persistence',external,
      '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
      'directiveId=capture-g2 primaryFocus=STABILITY',anchors,
      'preserve=SAVE_KEYS','acceptance=RELOAD_CAPTURED_COLLECTION',
      '[GAME SPECIFIC BUILD UP DIRECTIVE END]',
      'Allowed edit paths: server/Game.server.luau',
      '=== FILE server/Game.server.luau [EDITABLE] ===',
      'state.captured = capturedMonster'
    ].join('\n');
    const focused=buildFocusedReplaceOnlyPrompt(prompt);
    assert.ok(focused.prompt.includes('sourceAnchors='+own));
    assert.ok(focused.prompt.includes(external));
    assert.doesNotMatch(focused.prompt,/unrelated visual detail/);
    assert.ok(Buffer.byteLength(focused.prompt)<Buffer.byteLength(prompt)/2);
  }
});

test('invalid-path retry removes stale source ownership and sends the build-up directive only once',()=>{
  const prompt=[
    'Engine: unity','Goal: implement the approved game loop',
    'Obsolete context: Assets/Scripts/UnityWebFloorGame.cs',
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'directiveId=unity-g2 primaryFocus=GAMEPLAY',
    'sourceAnchors=unity-games/demo/Assets/Scripts/UnityWebFloorGame.cs:1 FUNCTION Act CURRENT=stub INTENDED=play ACCEPT=loop',
    'gameplay=Capture, grow and evolve the collected monsters.',
    'preserve=SAVE_KEYS',
    'acceptance=REAL_GAMEPLAY',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]',
    'Allowed edit paths: Assets/Scripts/GameCore.cs, Assets/Scripts/RuntimeBootstrap.cs',
    '=== FILE Assets/Scripts/GameCore.cs [EDITABLE] ===',
    'public class GameCore { public int Captured = 0; }',
    '=== FILE Assets/Scripts/RuntimeBootstrap.cs [EDITABLE] ===',
    'public class RuntimeBootstrap { public bool Started = false; }'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    error:new Error('책임 파일 범위 밖 수정 금지: Assets/Scripts/UnityWebFloorGame.cs'),
    responsibleFiles:['Assets/Scripts/GameCore.cs','Assets/Scripts/RuntimeBootstrap.cs'],
    attempt:2,multiFilePairRequired:true
  });
  assert.doesNotMatch(retry,/UnityWebFloorGame/);
  assert.equal(retry.split('[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]').length-1,1);
  assert.match(retry,/Capture, grow and evolve/);
  assert.match(retry,/SAVE_KEYS/);
  assert.match(retry,/UNITY WEB BOOTSTRAP PAIR CONTRACT/);
  assert.match(retry,/public class GameCore/);
  assert.match(retry,/public class RuntimeBootstrap/);
});

test('long fixed anchors receive sufficient initial replacement budget',async(t)=>{
  const cwd=tempRoot(),requests=[];
  const source='<button id="play" aria-label="'+('A'.repeat(330))+'">Play</button>';
  write(path.join(cwd,'web-games/demo/index.html'),source+'\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html']})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const response=requests.length===1?JSON.stringify({edits:[{path:'index.html',find:'NOT_PRESENT',replace:'changed'}]}):JSON.stringify({replace:source.replace('>Play<','>Continue<')});
      res.end(JSON.stringify({response,done:true})+'\n');
    });
  });
  await new Promise(resolve=>server.listen(11434,'127.0.0.1',resolve));
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd});
  assert.equal(requests.length,2);
  assert.ok(requests[1].options.num_predict>384);
  assert.ok(requests[1].options.num_predict<=3072);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('output truncation on the final ordinary retry receives an enlarged recovery attempt',async(t)=>{
  const cwd=tempRoot(),requests=[];
  write(path.join(cwd,'web-games/demo/index.html'),'<button id="play">Play</button>\n');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'web',root:'web-games/demo',responsibleFiles:['web-games/demo/index.html']})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));const n=requests.length;
      const response=n===1?JSON.stringify({edits:[{path:'index.html',find:'NOT_PRESENT',replace:'changed'}]}):n===2?'{':n<=4?'{"replace":"<button':JSON.stringify({replace:'<button id="play">Continue</button>'});
      res.end(JSON.stringify({response,done:true,done_reason:n===3||n===4?'length':'stop'})+'\n');
    });
  });
  await new Promise(resolve=>server.listen(11434,'127.0.0.1',resolve));
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd});
  assert.equal(requests.length,5);
  assert.ok(requests[3].options.num_predict>requests[2].options.num_predict);
  assert.equal(result.generation.attempts,5);
  assert.equal(result.generation.truncatedOutputCreditUsed,true);
  assert.ok(requests[4].options.num_predict>requests[3].options.num_predict);
  assert.deepEqual(result.changedFiles,['index.html']);
});

test('Unity timeout retry waits for both streamed file edits before atomic validation',async(t)=>{
  const cwd=tempRoot(),requests=[];
  const root='unity-games/missing-unity',core='Assets/Scripts/GameCore.cs',runtime='Assets/Scripts/RuntimeBootstrap.cs';
  const workOrder=order({target:'unity',root,responsibleFiles:[`${root}/${core}`,`${root}/${runtime}`]});
  workOrder.gameId='missing-unity';
  workOrder.selectedTask={evidence:['source-root-bootstrap-required','unity-web-source-root-bootstrap-required']};
  workOrder.workerPolicy={directMainWrite:false,sourceRootBootstrapAllowed:true};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder));
  const first={path:core,find:'// Vibe가 승인 설계의 실제 상태/규칙/세이브 책임으로 교체한다.',replace:'public int RuntimeState = 1;'};
  const second={path:runtime,find:'            var go = new GameObject("RuntimeBootstrap");',replace:'            var go = new GameObject("RuntimeBootstrap");\n            go.AddComponent<GameCore>();'};
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));res.writeHead(200,{'content-type':'application/x-ndjson'});
      if(requests.length===1){res.end(JSON.stringify({error:'Ollama 응답 시간 초과'})+'\n');return;}
      res.write(JSON.stringify({response:'{"edits":['+JSON.stringify(first)+',',done:false})+'\n');
      setImmediate(()=>res.end(JSON.stringify({response:JSON.stringify(second)+']}',done:true})+'\n'));
    });
  });
  await new Promise(resolve=>server.listen(11434,'127.0.0.1',resolve));
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd});
  assert.equal(requests.length,2);
  assert.deepEqual(result.changedFiles.filter(file=>file.startsWith('Assets/Scripts/')).sort(),[core,runtime].sort());
  assert.equal(result.generation.streamedPartialEditRecovery,false);
});

test('missing-file recovery cannot select a sibling source anchor when bootstrapping without disk files',()=>{
  const prompt=[
    'Engine: unity','Goal: implement approved collection state',
    'Allowed edit paths: Assets/Scripts/GameCore.cs, Assets/Scripts/RuntimeBootstrap.cs',
    '=== FILE Assets/Scripts/RuntimeBootstrap.cs [EDITABLE] ===',
    'var go = new GameObject("RuntimeBootstrap");',
    '=== FILE Assets/Scripts/GameCore.cs [EDITABLE] ===',
    'namespace Demo {',
    'public sealed class GameCore {',
    '    // Replace this approved game-state implementation.',
    '}','}'
  ].join('\n');
  const spec=focusedReplaceOnlySpec(prompt,{responsibleFiles:['Assets/Scripts/GameCore.cs']});
  assert.ok(spec);
  assert.equal(spec.path,'Assets/Scripts/GameCore.cs');
  assert.doesNotMatch(spec.find,/new GameObject/);
  assert.match(spec.context,/namespace Demo/);
  assert.match(spec.context,/class GameCore/);
});

test('truncated Unity pair preserves an exact first edit and completes the missing file without committing a partial candidate',async(t)=>{
  const cwd=tempRoot(),requests=[];
  const root='unity-games/missing-unity',core='Assets/Scripts/GameCore.cs',runtime='Assets/Scripts/RuntimeBootstrap.cs';
  const workOrder=order({target:'unity',root,responsibleFiles:[`${root}/${core}`,`${root}/${runtime}`]});
  workOrder.gameId='missing-unity';
  workOrder.selectedTask={evidence:['source-root-bootstrap-required','unity-web-source-root-bootstrap-required']};
  workOrder.workerPolicy={directMainWrite:false,sourceRootBootstrapAllowed:true};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder));
  const first={path:core,find:'// Vibe가 승인 설계의 실제 상태/규칙/세이브 책임으로 교체한다.',replace:'public int RuntimeState = 1;'};
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const response=requests.length===1?'{"edits":['+JSON.stringify(first)+',':JSON.stringify({replace:'            var go = new GameObject("RuntimeBootstrap");\n            go.AddComponent<GameCore>();'});
      res.end(JSON.stringify({response,done:true,done_reason:requests.length===1?'length':'stop'})+'\n');
    });
  });
  await new Promise(resolve=>server.listen(11434,'127.0.0.1',resolve));
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd});
  assert.equal(requests.length,2);
  assert.match(requests[1].prompt,/PRESERVED COUNTERPART.*RuntimeState/);
  assert.match(requests[1].prompt,/Exact missing writable path: "Assets\/Scripts\/RuntimeBootstrap.cs"/);
  assert.equal(result.generation.gameSourcePairCompletion,true);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',core),'utf8'),/public int RuntimeState = 1;/);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates',result.taskId,'files',runtime),'utf8'),/go\.AddComponent<GameCore>\(\)/);
  assert.equal(fs.existsSync(path.join(cwd,root)),false);
});

test('pair completion refuses a counterpart whose anchor is stale on the unchanged base',()=>{
  const prompt=[
    'Engine: unity','Goal: connect state and runtime',
    '=== FILE Assets/Scripts/GameCore.cs [EDITABLE] ===','public int State = 0;',
    '=== FILE Assets/Scripts/RuntimeBootstrap.cs [EDITABLE] ===','var go = new GameObject("RuntimeBootstrap");'
  ].join('\n');
  const spec=systemAtomicPairCompletionSpec(prompt,{
    responsibleFiles:['Assets/Scripts/GameCore.cs','Assets/Scripts/RuntimeBootstrap.cs'],multiFilePairRequired:true,
    partialCandidate:{edits:[{path:'Assets/Scripts/GameCore.cs',find:'public int State = 99;',replace:'public int State = 1;'}]}
  });
  assert.equal(spec,null);
});

test('Luau compiler accepts nested blocks at a function header and rejects a real premature end', {skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
  const source='local status = {Text = "ok"}\nlocal function render()\n  status.Text = "ok"\nend\nrender()\n';
  write(path.join(cwd,root,relative),source);
  const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-compiled-header'});
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder));
  const bad=path.join(cwd,'bad.json'),good=path.join(cwd,'good.json');
  write(bad,JSON.stringify({edits:[{path:relative,find:'local function render()',replace:'local function render()\n  status.TextWrapped = true\nend'}]}));
  write(good,JSON.stringify({edits:[{path:relative,find:'local function render()',replace:'local function render()\n  if status then\n    status.TextWrapped = true\n  end'}]}));
  const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good],luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
  assert.equal(result.generation.attempts,2);
  const manifest=JSON.parse(fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'manifest.json'),'utf8'));
  assert.equal(manifest.codingMethod.semanticDiffEnforcement.sourceSyntax.compiler,'LUAU');
  assert.equal(manifest.codingMethod.semanticDiffEnforcement.sourceSyntax.runtimeVerified,false);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Luau compiler validates the combined file rather than rejecting dependent edit fragments',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='server/Game.server.luau';
  const source='local enabled = true\nlocal score = 0\nscore = score + 1\nreturn score\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-combined'})));
  const responseFile=path.join(cwd,'answer.json');
  write(responseFile,JSON.stringify({edits:[{path:relative,find:'score = score + 1',replace:'if enabled then\nscore = score + 1'},{path:relative,find:'return score',replace:'end\nreturn score'}]}));
  const result=await runVibe2SourceWorker({cwd,responseFile,luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
  assert.equal(result.generation.attempts,1);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Luau compiler rejects non-header syntax errors before source application',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
  const source='local score = 0\nreturn score\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-invalid'})));
  const responseFile=path.join(cwd,'answer.json');
  write(responseFile,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = )'}]}));
  await assert.rejects(runVibe2SourceWorker({cwd,responseFile,applySource:true,luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER}),/ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:LUAU_SYNTAX/);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Luau compiler rejects formatting and comment-only candidates before accepting a real source change',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async()=>{
  for(const replacement of ['local character = player.Character or player.CharacterAdded:Wait()','  -- cosmetic comment\n\n  local character = player.Character or player.CharacterAdded:Wait()']){
    const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
    const find='  local character = player.Character or player.CharacterAdded:Wait()';
    const source='local function reportNativeFoundationReady()\n'+find+'\n  return character\nend\nreturn reportNativeFoundationReady()\n';
    write(path.join(cwd,root,relative),source);
    const workOrder=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-format-retry'});
    write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(workOrder));
    const bad=path.join(cwd,'bad.json'),good=path.join(cwd,'good.json');
    write(bad,JSON.stringify({edits:[{path:relative,find,replace:replacement}]}));
    write(good,JSON.stringify({edits:[{path:relative,find,replace:find+'\n  character:SetAttribute("NativeReady", true)'}]}));
    const result=await runVibe2SourceWorker({cwd,responseFiles:[bad,good],luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
    assert.equal(result.generation.attempts,2);
    const manifest=JSON.parse(fs.readFileSync(path.join(cwd,'.vibe2/candidates',workOrder.taskId,'manifest.json'),'utf8'));
    assert.deepEqual(manifest.codingMethod.semanticDiffEnforcement.sourceSyntax.structuralChangedFiles,[relative]);
    assert.equal(manifest.codingMethod.semanticDiffEnforcement.sourceSyntax.runtimeVerified,false);
    assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
  }
});

test('Luau compiler rejects cancelling edits and preserves significant string and interpolation changes',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async()=>{
  const cases=[
    {before:'local score = 0\nreturn score\n',edits:[{find:'local score = 0',replace:'local score = 1'},{find:'local score = 1',replace:' local score = 0'}],reject:true},
    {before:'return "hello world"\n',edits:[{find:'"hello world"',replace:'"hello  world"'}]},
    {before:'return "'+ 'a'.repeat(1500)+'A"\n',edits:[{find:'aA"',replace:'aB"'}]},
    {before:'return [[hello world]]\n',edits:[{find:'[[hello world]]',replace:'[[hello\nworld]]'}]},
    {before:'local count = 1\nreturn `count {count}`\n',edits:[{find:'`count {count}`',replace:'`count {count + 1}`'}]},
    {before:'local count = )\nreturn count\n',edits:[{find:'local count = )',replace:'local count = 0'}]}
  ];
  for(const [index,row] of cases.entries()){
    const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
    write(path.join(cwd,root,relative),row.before);
    write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-ast-'+index})));
    const responseFile=path.join(cwd,'answer.json');
    write(responseFile,JSON.stringify({edits:row.edits.map(edit=>({path:relative,...edit}))}));
    const result=runVibe2SourceWorker({cwd,responseFile,luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
    if(row.reject)await assert.rejects(result,/변경 없는 edit: LUAU_AST_UNCHANGED/);
    else assert.equal((await result).generation.attempts,1);
    assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),row.before);
  }
});

test('Luau compiler missing AST tool fails closed as infrastructure failure',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
  const source='local score = 0\nreturn score\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-ast-missing'})));
  const compiler=path.join(cwd,path.basename(process.env.VIBE2_TEST_LUAU_COMPILER));
  fs.copyFileSync(process.env.VIBE2_TEST_LUAU_COMPILER,compiler);
  fs.chmodSync(compiler,0o755);
  const responseFile=path.join(cwd,'answer.json');
  write(responseFile,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 1'}]}));
  await assert.rejects(runVibe2SourceWorker({cwd,responseFile,applySource:true,luauCompiler:compiler}),/ROBLOX_LUAU_COMPILER_UNAVAILABLE:AST:ENOENT/);
  assert.equal(shouldRetryGenerationError(new Error('ROBLOX_LUAU_COMPILER_UNAVAILABLE:AST:ENOENT')),false);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Luau compiler unavailable fails closed without pretending the model produced a syntax error',async()=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
  const source='local score = 0\nreturn score\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'luau-missing'})));
  const responseFile=path.join(cwd,'answer.json');
  write(responseFile,JSON.stringify({edits:[{path:relative,find:'local score = 0',replace:'local score = 1'}]}));
  await assert.rejects(runVibe2SourceWorker({cwd,responseFile,applySource:true,luauCompiler:path.join(cwd,'missing-compiler')}),/ROBLOX_LUAU_COMPILER_UNAVAILABLE/);
  assert.equal(shouldRetryGenerationError(new Error('ROBLOX_LUAU_COMPILER_UNAVAILABLE:ENOENT')),false);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

 test('model control token recovery explicitly separates source from reasoning and fences',()=>{
  const prompt='Engine: roblox\nGoal: repair source\nAllowed edit paths: client/Game.client.luau\n=== FILE client/Game.client.luau [EDITABLE] ===\nlocal activity = "idle"\n';
  const result=buildFocusedReplaceOnlyPrompt(prompt,{error:new Error('ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:MODEL_CONTROL_TOKEN:client/Game.client.luau'),responsibleFiles:['client/Game.client.luau']});
  assert.ok(result);
  assert.match(result.prompt,/SOURCE CONTENT REPAIR/);
  assert.match(result.prompt,/do not copy reasoning tags, thinking directives, or code fences/);
});


test('final Roblox control-token failure reaches its corrective prompt once and still rejects invalid source',async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'terminal-control-token'})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const n=requests.length;
      const response=n===1?JSON.stringify({edits:[{path:relative,find:'missing anchor',replace:'changed'}]})
        :n===2?'{' :JSON.stringify({replace:'<think>reasoning</think>\nstatus.Text = "changed"'});
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify({response,done:true,done_reason:n===2?'length':'stop'})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:MODEL_CONTROL_TOKEN/);
  assert.equal(requests.length,4);
  assert.match(requests[3].prompt,/SOURCE CONTENT REPAIR/);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('localized asset repair evidence and identity locks survive compact model retries',async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  const work=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'asset-detail-retry'});
  work.goal='[STUDIO_QUALITY_EVOLUTION]\nRepair the existing visual detail.\n'+('Existing approved context. '.repeat(4000));
  const repair={findingId:'grip-12',recipeId:'dokkaebi',sourceHash:'source-current',region:'rightGrip',normalizedTimeRange:[.3,.4],
    evidence:{artifactHash:'capture-current',artifactRef:'captures/grip.webm'},
    recipe:{previousParameters:{gripOffset:.05,hornCount:1,skinColor:[.2,.3,.4]},editableParameters:['gripOffset'],lockedParameters:['hornCount'],identityAnchors:['ONE_HORN']},
    closed:false};
  // 재시도 발췌 한도 및 최종 참고 자료 압축 기준을 넘는 실제 국소 수리 계약.
  const repairs=Array.from({length:40},(_,i)=>({...structuredClone(repair),findingId:'grip-'+i,region:'rightGrip-'+i}));
  assert.ok(Buffer.byteLength(JSON.stringify(repairs),'utf8')>16000);
  work.assetProduction={detailReview:{status:'LOCAL_REPAIR_REQUIRED',subjects:[{recipeId:'dokkaebi',sourceHash:'source-current'}],repairs,protectedSemantics:['GAMEPLAY_EVENTS','CLIP_DURATION']},
    motionContinuityAudit:{verdict:'FAIL',clipId:'swing',sourceHash:'source-current',violations:[{kind:'maxAttachmentOffset',region:'rightGrip',frameRange:[9,12],normalizedTimeRange:[.3,.4]}],runtimeVerified:false}};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      if(requests.length===3){res.writeHead(503);res.end('end probe');return;}
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify(requests.length===1?{error:'prediction aborted'}:{response:JSON.stringify({replace:'<think>invalid</think>'}),done:true})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(async()=>{server.closeAllConnections();await new Promise(resolve=>server.close(resolve));fs.rmSync(cwd,{recursive:true,force:true});});
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests.length,3);
  const blocks=requests.map(request=>request.prompt.match(/\[ASSET DETAIL REPAIR BEGIN\]\n([^\n]+)\n[\s\S]*?\[ASSET DETAIL REPAIR END\]/));
  for(const [index,block] of blocks.entries()){
    assert.ok(block,'missing repair contract on attempt '+index);
    assert.deepEqual(JSON.parse(block[1]).repairs,repairs);
    assert.deepEqual(JSON.parse(block[1]).protectedSemantics,['GAMEPLAY_EVENTS','CLIP_DURATION']);
    assert.deepEqual(JSON.parse(block[1]).motionAudit,work.assetProduction.motionContinuityAudit);
    assert.equal(block[0],blocks[0][0]);
    assert.match(block[0],/Re-measure and recapture/);
  }
  assert.deepEqual(requests[1].format.required,['replace']);
  assert.match(requests[2].prompt,/SOURCE CONTENT REPAIR/);
  assert.ok(Buffer.byteLength(requests[1].prompt)<Buffer.byteLength(requests[0].prompt));
  for(const request of requests.slice(1))assert.equal(request.options.num_ctx,sourcePromptContextWindow(request.prompt,{baseContextWindow:32768,maxPredict:request.options.num_predict}));
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Roblox studio timeout recovery keeps compact source repair after malformed control output',async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  const work=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'studio-compact-repair'});
  work.goal='[STUDIO_QUALITY_EVOLUTION]\nRepair the existing usability flow.\n'+('Existing approved context. '.repeat(4000));
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      if(requests.length===3){res.writeHead(503);res.end('end probe');return;}
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify(requests.length===1?{error:'prediction aborted'}:{response:JSON.stringify({replace:'<think>invalid</think>'}),done:true})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests.length,3);
  assert.equal(requests[0].format,'json');
  assert.match(requests[0].prompt,/3-6 connected edits/);
  for(const request of requests.slice(1))assert.deepEqual(request.format.required,['replace']);
  assert.match(requests[2].prompt,/SOURCE CONTENT REPAIR/);
  assert.ok(Buffer.byteLength(requests[2].prompt)<Buffer.byteLength(requests[1].prompt)+2000);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('repeated Roblox control-token failures vary repair instructions and sampling while preserving source',{timeout:5000},async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'repeat-control-token'})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const replacement='<think>invalid</think>\nstatus.Text = "changed"';
      const response=requests.length===1?JSON.stringify({edits:[{path:relative,find:'status.Text = "ready"',replace:replacement}]})
        :JSON.stringify({replace:replacement});
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify({response,done:true,done_reason:'stop'})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/MODEL_CONTROL_TOKEN/);
  assert.equal(requests.length,4);
  assert.deepEqual(requests.map(row=>row.options.temperature),[0.08,0.16,0.24,0.32]);
  for(let i=1;i<4;i++){
    assert.match(requests[i].prompt,new RegExp('SOURCE REPAIR PASS '+i));
    assert.deepEqual(requests[i].format.required,['replace']);
    assert.match(requests[i].prompt,/Preserve save keys, gameplay values/);
  }
  assert.equal(new Set(requests.slice(1).map(row=>row.prompt)).size,3);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Roblox replace stream rejects split control tokens without waiting for completion',{timeout:5000},async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'stream-control-token'})));
  let aborted=false;
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const n=requests.length;
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      if(n===3){
        res.on('close',()=>{aborted=true;});
        res.write(JSON.stringify({response:'{"replace":"<thi',done:false})+'\n');
        setImmediate(()=>res.write(JSON.stringify({response:'nk>invalid',done:false})+'\n'));
        return; // 완료 신호 없이 열린 스트림도 교정 요청으로 넘어가야 한다.
      }
      const response=n===1?JSON.stringify({edits:[{path:relative,find:'missing anchor',replace:'changed'}]})
        :n===2?'{' :JSON.stringify({replace:'<think>invalid</think>'});
      res.end(JSON.stringify({response,done:true,done_reason:n===2?'length':'stop'})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>{server.closeAllConnections();return new Promise(resolve=>server.close(resolve));});
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/MODEL_CONTROL_TOKEN:STREAM_OUTPUT/);
  assert.equal(requests.length,4);
  assert.equal(aborted,true);
  assert.match(requests[3].prompt,/SOURCE CONTENT REPAIR/);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('final Luau syntax failure receives a real corrective request with rejected source and compiles before promotion',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'terminal-luau-syntax'})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const n=requests.length;
      const response=n===1?JSON.stringify({edits:[{path:relative,find:'missing anchor',replace:'changed'}]})
        :n===2?'{' :JSON.stringify({replace:n===3?'status.Text = )':'status.Text = "changed"'});
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify({response,done:true,done_reason:n===2?'length':'stop'})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd,luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
  assert.equal(requests.length,4);
  assert.equal(result.generation.attempts,4);
  assert.match(requests[3].prompt,/LUAU SYNTAX REPAIR/);
  assert.match(requests[3].prompt,/REJECTED REPLACEMENT.*status.Text = \)/);
  assert.match(requests[3].prompt,/SyntaxError/);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/terminal-luau-syntax/files',relative),'utf8'),/status.Text = "changed"/);
});

test('oversized Roblox rebuild starts with owned source and complete learning instead of a guaranteed oversized first request',async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  const work=order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'large-roblox-input'});
  work.goal='[SECOND_PLATFORM_ADAPTATION_REBUILD:ROBLOX]\n'+('Historical planner observation. '.repeat(10000));
  work.selectedTask={gameId:'demo',buildUpDirective:{
    directiveId:'demo-repair',thisLoopPrimaryGoal:'Synchronize the authoritative result with the existing HUD',
    responsibleSystemsAndFiles:{sourceAnchors:[{file:root+'/'+relative,line:2,symbol:'status',currentBehavior:'stale HUD',intendedBehavior:'show authoritative result',observableAcceptance:'two clients see the same result'}]},
    gameplayImplementationDirectives:['Keep server authority'],preserveConstraints:['SAVE_KEY_DEMO'],acceptanceEvidence:['TWO_CLIENT_RESULT_REQUIRED']
  }};
  const principle='id=persistent-contextual-action-controls;scope=mobile-interaction-observation;lesson=keep contextual controls visible;apply=keep controls beside play';
  work.knowledgeApplicationContract={mandatoryForGameTarget:true,verifiedExternalLearningIds:['external-black-box-demo'],verifiedExternalLearningRetrievedCount:1,retrievedVerifiedExternalLearningTruncationForbidden:true,allRetrievedPrinciplesHaveExplicitDisposition:true,verifiedExternalLearningDispositions:[{id:'persistent-contextual-action-controls',disposition:'APPLIED_GAME_SOURCE'}]};
  work.unifiedLearning={playbookReuse:[{id:'external-black-box-demo',verified:true,authority:'verified-task-playbook',distilledApplicationPrinciples:[principle],distilledAvoidancePrinciples:['Do not clone assets']}]};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));res.writeHead(503);res.end('probe ends before candidate generation');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests.length,1);
  const request=requests[0];
  assert.ok(Buffer.byteLength(request.prompt)<20000);
  assert.deepEqual(request.format.required,['replace']);
  assert.match(request.prompt,/Synchronize the authoritative result/);
  assert.match(request.prompt,/SAVE_KEY_DEMO/);
  assert.match(request.prompt,/TWO_CLIENT_RESULT_REQUIRED/);
  assert.ok(request.prompt.includes(principle));
  assert.doesNotMatch(request.prompt,/Do not clone assets/);
  assert.equal(work.unifiedLearning.playbookReuse[0].distilledAvoidancePrinciples.includes('Do not clone assets'),true);
  assert.match(request.prompt,/nonSourceAvoidanceAndUsePolicy=RETAINED_IN_VERIFIED_MEMORY_AND_QA/);
  assert.ok(request.options.num_predict>=1024);
  assert.ok(request.options.num_ctx>=16384);
  // 출시 후 집중 개선에도 같은 입력·출력 예산과 학습 보존을 적용한다.
  requests.length=0;
  work.goal=work.goal.replace('[SECOND_PLATFORM_ADAPTATION_REBUILD:ROBLOX]','[POST_RELEASE_FOCUSED_DEVELOPMENT]');
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests.length,1);
  assert.ok(Buffer.byteLength(requests[0].prompt)<20000);
  assert.deepEqual(requests[0].format.required,['replace']);
  assert.ok(requests[0].prompt.includes(principle));
  assert.match(requests[0].prompt,/SAVE_KEY_DEMO/);
  assert.match(requests[0].prompt,/TWO_CLIENT_RESULT_REQUIRED/);
  assert.ok(requests[0].options.num_predict>=1024);
  assert.ok(requests[0].options.num_ctx>=16384);
  // 연결 패키지는 입력이 커도 한 앵커 수정으로 축소하지 않는다.
  requests.length=0;
  work.goal='[STUDIO_QUALITY_EVOLUTION]\n'+work.goal;
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests[0].format,'json');
  assert.match(requests[0].prompt,/3-6 connected edits/);
  assert.ok(requests[0].prompt.includes(principle));
  // 충분히 작은 일반 주문은 기존 전체 후보 경로를 유지한다.
  requests.length=0;
  work.goal='[SECOND_PLATFORM_ADAPTATION_REBUILD:ROBLOX]\nRepair the existing HUD';
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests[0].format,'json');
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('oversized initial JSON prompt caps editable context while preserving allowed scope',()=>{
  const files=Array.from({length:12},(_,index)=>`Assets/Scripts/Part${index}.cs`);
  const sections=files.map((file,index)=>[
    `=== FILE ${file} [EDITABLE] ===`,
    (`public sealed class Part${index} { public int Value = ${index}; }\n`).repeat(180)
  ].join('\n'));
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: improve the connected implementation',
    'Allowed edit paths: '+files.join(', '),
    ...sections
  ].join('\n');
  const compact=buildGenerationRetryPrompt(prompt,{responsibleFiles:files,attempt:1,oversizedInitial:true});
  assert.equal((compact.match(/^=== FILE /gm)||[]).length,3);
  assert.match(compact,/Allowed edit paths: .*Part11\.cs/);
  assert.ok(Buffer.byteLength(compact,'utf8')<36000);

  const studio=buildGenerationRetryPrompt('[STUDIO QUALITY EVOLUTION]\n'+prompt,{responsibleFiles:files,attempt:1,studioInitial:true});
  assert.equal((studio.match(/^=== FILE /gm)||[]).length,4);
  assert.ok(Buffer.byteLength(studio,'utf8')<36000);
});

test('oversized compact learning stays below source-generation budget even with many short principles',()=>{
  const id='external-many-short-principles';
  const principleCount=180;
  const rows=[];
  for(let index=0;index<principleCount;index++){
    rows.push('DISPOSITION=p'+index+':APPLIED_GAME_SOURCE;GAME=demo;TARGET=unity;DOMAINS=MOBILE_INPUT|UI_STATE;GENRE_MOOD=demo');
    rows.push('APPLY=id=p'+index+';scope=mobile;lesson=keep action '+index+' visible near the active control;apply=bind feedback '+index+' to the current state');
  }
  const learning=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions='+principleCount+'/'+principleCount+'; sourcePrinciples='+principleCount+'; validationOnly=0; truncation=FORBIDDEN',
    'sourcePromptScope=ALL_DISPOSED_APPLICATION_PRINCIPLES; nonSourceAvoidanceAndUsePolicy=RETAINED_IN_VERIFIED_MEMORY_AND_QA',
    'HARD SOURCE-WORKER RULE: implement every source principle without widening authority.',
    '[EXTERNAL_LEARNING '+id+']',
    ...rows,
    '[END_EXTERNAL_LEARNING '+id+']',
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  const file='Assets/Scripts/GameCore.cs';
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: improve the connected implementation',
    'Allowed edit paths: '+file,
    learning,
    '=== FILE '+file+' [EDITABLE] ===',
    ('public sealed class GameCore { public int Value = 1; }\n').repeat(900)
  ].join('\n');
  assert.ok(Buffer.byteLength(prompt,'utf8')>36000);
  const compactLearning=compactVerifiedExternalLearningBlockFromPrompt(prompt);
  assert.ok(Buffer.byteLength(compactLearning,'utf8')<16000);
  assertVerifiedExternalLearningPromptCoverage(compactLearning,{required:true,ids:[id]});
  const compact=buildGenerationRetryPrompt(prompt,{responsibleFiles:[file],attempt:1,oversizedInitial:true});
  assert.ok(Buffer.byteLength(compact,'utf8')<36000);
  assert.ok(Buffer.byteLength(compact,'utf8')<Buffer.byteLength(prompt,'utf8'));
  assertVerifiedExternalLearningPromptCoverage(compact,{required:true,ids:[id]});
});

test('oversized initial prompt compacts verified external learning without dropping learning ids or dispositions',()=>{
  const id='external-oversized-demo';
  const rows=Array.from({length:12},(_,index)=>[
    `DISPOSITION=principle-${index}:APPLIED_GAME_SOURCE;GAME=demo;TARGET=unity;DOMAINS=GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT;GENRE_MOOD=demo`,
    'APPLY=principle-'+index+' '+('source guidance '.repeat(420))
  ]).flat();
  const learning=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions=12/12; sourcePrinciples=12; validationOnly=0; truncation=FORBIDDEN',
    'sourcePromptScope=ALL_DISPOSED_APPLICATION_PRINCIPLES; nonSourceAvoidanceAndUsePolicy=RETAINED_IN_VERIFIED_MEMORY_AND_QA',
    'HARD SOURCE-WORKER RULE: preserve verified application intent.',
    `[EXTERNAL_LEARNING ${id}]`,
    ...rows,
    `[END_EXTERNAL_LEARNING ${id}]`,
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  const file='Assets/Scripts/GameCore.cs';
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: improve the connected implementation',
    'Allowed edit paths: '+file,
    learning,
    `=== FILE ${file} [EDITABLE] ===`,
    'public sealed class GameCore { public int FocusedLearningAnchor() { return 7; } }\n'
  ].join('\n');
  assert.ok(Buffer.byteLength(prompt,'utf8')>36000);
  const compactLearning=compactVerifiedExternalLearningBlockFromPrompt(prompt);
  assertVerifiedExternalLearningPromptCoverage(compactLearning,{required:true,ids:[id]});
  const compact=buildGenerationRetryPrompt(prompt,{responsibleFiles:[file],attempt:1,oversizedInitial:true});
  assert.ok(Buffer.byteLength(compact,'utf8')<36000);
  assertVerifiedExternalLearningPromptCoverage(compact,{required:true,ids:[id]});
  assert.match(compact,/principle-11:APPLIED_GAME_SOURCE/);
  assert.match(compact,/APPLY=principle-11/);

  const focused=buildFocusedReplaceOnlyPrompt(prompt,{
    error:new Error('Ollama 첫 출력 시간 초과: 120000ms'),
    responsibleFiles:[file]
  });
  assert.ok(focused);
  const focusedLearning=verifiedExternalLearningBlockFromPrompt(focused.prompt);
  assert.ok(Buffer.byteLength(focusedLearning,'utf8')<=8000);
  assertVerifiedExternalLearningPromptCoverage(focused.prompt,{required:true,ids:[id]});
  assert.match(focused.prompt,/principle-11:APPLIED_GAME_SOURCE/);
  assert.match(focused.prompt,/APPLY=principle-11/);
  assert.ok(Buffer.byteLength(focused.prompt,'utf8')<19000);
});


test('oversized multiline verified learning compacts every applied principle below initial prompt budget',()=>{
  const id='external-multiline-oversized';
  const rows=[];
  for(let index=0;index<80;index++){
    rows.push(`DISPOSITION=principle-${index}:APPLIED_GAME_SOURCE;GAME=demo;TARGET=unity;DOMAINS=GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT|MOBILE_INPUT;GENRE_MOOD=cohesive-action`);
    rows.push('APPLY=id=principle-'+index+';lesson='+('preserve exact gameplay intent and mobile feedback '.repeat(45))+'\n'+('continued implementation detail '.repeat(45)));
  }
  const learning=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions=80/80; sourcePrinciples=80; validationOnly=0; truncation=FORBIDDEN',
    'sourcePromptScope=ALL_DISPOSED_APPLICATION_PRINCIPLES; nonSourceAvoidanceAndUsePolicy=RETAINED_IN_VERIFIED_MEMORY_AND_QA',
    'HARD SOURCE-WORKER RULE: preserve verified application intent.',
    `[EXTERNAL_LEARNING ${id}]`,
    ...rows,
    `[END_EXTERNAL_LEARNING ${id}]`,
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  const file='Assets/Scripts/GameCore.cs';
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: improve the connected implementation',
    learning,
    'Allowed edit paths: '+file,
    `=== FILE ${file} [EDITABLE] ===`,
    ('public sealed class GameCore { public int Value = 1; }\n').repeat(700)
  ].join('\n');
  assert.ok(Buffer.byteLength(prompt,'utf8')>150000);
  const compactLearning=compactVerifiedExternalLearningBlockFromPrompt(prompt);
  assert.ok(Buffer.byteLength(compactLearning,'utf8')<20000);
  assertVerifiedExternalLearningPromptCoverage(compactLearning,{required:true,ids:[id]});
  assert.match(compactLearning,/DISPOSITION=principle-0:APPLIED_GAME_SOURCE;/);
  assert.match(compactLearning,/DISPOSITION=principle-79:APPLIED_GAME_SOURCE;/);
  assert.match(compactLearning,/APPLY=id=principle-0/);
  assert.match(compactLearning,/APPLY=id=principle-79/);
  const compact=buildGenerationRetryPrompt(prompt,{responsibleFiles:[file],attempt:1,oversizedInitial:true});
  assert.ok(Buffer.byteLength(compact,'utf8')<36000);
  assert.ok(Buffer.byteLength(compact,'utf8')<Buffer.byteLength(prompt,'utf8'));
  assertVerifiedExternalLearningPromptCoverage(compact,{required:true,ids:[id]});
});

test('large JSON prompts compact at 36KB and retry-only observation blocks stay bounded',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(workerSource,/const MAX_INITIAL_JSON_PROMPT_BYTES=36000;/);
  assert.match(workerSource,/const RETRY_OBSERVATION_CHUNK_BYTES=1600;/);
  assert.match(workerSource,/retry\?boundedLargeExcerpt\(block,RETRY_OBSERVATION_CHUNK_BYTES\)\.content:block/);
  assert.match(workerSource,/VIBE2_RETRY_OBSERVATION_COMPACTED/);
  assert.match(workerSource,/const retryBlock=\[[^\n]+?'ASSET DETAIL REPAIR'[^\n]+?\.includes\(label\)/);
  assert.doesNotMatch(workerSource,/for\(const label of \['ASSET IMPLEMENTATION CONTRACT','IMAGE ASSET OBSERVATION','ASSET DETAIL REPAIR'/);
});

test('oversized initial compaction falls back to exact responsible files instead of growing the prompt',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'unity-games/demo');
  write(path.join(root,'Assets/Scripts/GameCore.cs'),'public sealed class GameCore { public int State = 1; }\n');
  write(path.join(root,'Assets/Scripts/RuntimeBootstrap.cs'),'public sealed class RuntimeBootstrap { public int Boot = 1; }\n');
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    'Goal: implement the approved Unity Web gameplay baseline',
    'OVERSIZED_PLANNING_CONTEXT='+('duplicate planning detail '.repeat(14000)),
    'Allowed edit paths: Assets/Scripts/GameCore.cs, Assets/Scripts/RuntimeBootstrap.cs'
  ].join('\n');
  const compact=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    responsibleFiles:['Assets/Scripts/GameCore.cs','Assets/Scripts/RuntimeBootstrap.cs'],
    sourceRoot:root,
    attempt:1,
    multiFilePairRequired:true,
    oversizedInitial:true
  });
  assert.ok(Buffer.byteLength(prompt,'utf8')>36000);
  assert.ok(Buffer.byteLength(compact,'utf8')<36000);
  assert.ok(Buffer.byteLength(compact,'utf8')<Buffer.byteLength(prompt,'utf8'));
  assert.match(compact,/UNITY WEB BOOTSTRAP PAIR CONTRACT/);
  assert.match(compact,/=== FILE Assets\/Scripts\/GameCore\.cs \[EDITABLE\] ===/);
  assert.match(compact,/public sealed class GameCore/);
  assert.match(compact,/=== FILE Assets\/Scripts\/RuntimeBootstrap\.cs \[EDITABLE\] ===/);
  assert.match(compact,/public sealed class RuntimeBootstrap/);
  assert.doesNotMatch(compact,/duplicate planning detail duplicate planning detail duplicate planning detail/);
});

test('oversized standard JSON edit starts with bounded writable context instead of spending the first request on a guaranteed timeout',async(t)=>{
  const cwd=tempRoot(),root='web-games/demo',relative='index.html',requests=[];
  const source='<!doctype html>\n<button id="play">Play</button>\n<script>\n'+('const historicalObservation = "unchanged";\n'.repeat(3500))+'</script>\n';
  write(path.join(cwd,root,relative),source);
  const work=order({target:'web',root,responsibleFiles:[root+'/'+relative],taskId:'bounded-standard-input'});
  const principle='id=persistent-contextual-action-controls;scope=mobile-interaction-observation;lesson=keep contextual controls visible;apply=keep controls beside play';
  work.knowledgeApplicationContract={mandatoryForGameTarget:true,verifiedExternalLearningIds:['external-black-box-demo'],verifiedExternalLearningRetrievedCount:1,retrievedVerifiedExternalLearningTruncationForbidden:true,allRetrievedPrinciplesHaveExplicitDisposition:true,verifiedExternalLearningDispositions:[{id:'persistent-contextual-action-controls',disposition:'APPLIED_GAME_SOURCE'}]};
  work.unifiedLearning={playbookReuse:[{id:'external-black-box-demo',verified:true,authority:'verified-task-playbook',distilledApplicationPrinciples:[principle],distilledAvoidancePrinciples:['Do not clone assets']}]};
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));res.writeHead(503);res.end('probe ends before candidate generation');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests.length,1);
  const request=requests[0];
  assert.ok(Buffer.byteLength(request.prompt)<64000);
  assert.match(request.prompt,/INITIAL BOUNDED SOURCE REQUEST/);
  assert.doesNotMatch(request.prompt,/RECOVERY RETRY/);
  assert.doesNotMatch(request.prompt,/Previous failure:/);
  assert.match(request.prompt,/Allowed edit paths: index\.html/);
  assert.match(request.prompt,/=== FILE index\.html \[EDITABLE\](?: \[TRUNCATED\])? ===/);
  assert.match(request.prompt,/button id="play"/);
  assert.ok(request.prompt.includes(principle));
  assert.doesNotMatch(request.prompt,/Do not clone assets/);
  assert.equal(work.unifiedLearning.playbookReuse[0].distilledAvoidancePrinciples.includes('Do not clone assets'),true);
  assert.match(request.prompt,/nonSourceAvoidanceAndUsePolicy=RETAINED_IN_VERIFIED_MEMORY_AND_QA/);
  assert.deepEqual(request.format,'json');
});


test('oversized retry prompt bounds a giant single-line goal while preserving explicit learning and writable scope',()=>{
  const hugeGoal='Goal: BEGIN_PRIORITY '+('duplicate-detail '.repeat(18000))+' END_PRIORITY';
  const learning=[
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING BEGIN]',
    'dispositions=1/1; sourcePrinciples=1; validationOnly=0; truncation=FORBIDDEN',
    '[EXTERNAL_LEARNING external-black-box-demo]',
    'DISPOSITION=principle-1:APPLIED_GAME_SOURCE;GAME=demo;TARGET=unity;DOMAINS=UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY;GENRE_MOOD=neutral',
    'APPLY=keep the primary mobile control visible beside the active gameplay state',
    '[END_EXTERNAL_LEARNING external-black-box-demo]',
    '[VERIFIED EXTERNAL BLACK-BOX LEARNING END]'
  ].join('\n');
  const prompt=[
    'You are the Vibe2 game source worker. Return JSON only.',
    'Engine: unity',
    hugeGoal,
    learning,
    'Allowed edit paths: Assets/Scripts/GameCore.cs',
    '=== FILE Assets/Scripts/GameCore.cs [EDITABLE] ===',
    'public class GameCore { public int State = 1; }'
  ].join('\n');
  const retry=buildGenerationRetryPrompt(prompt,{
    allowFullRewrite:false,
    error:new Error('Ollama 응답 시간 초과: 240000ms'),
    responsibleFiles:['Assets/Scripts/GameCore.cs'],
    attempt:2,
    sourceRoot:'unity-games/demo'
  });
  assert.ok(Buffer.byteLength(retry,'utf8')<20000);
  assert.match(retry,/Goal: BEGIN_PRIORITY/);
  assert.match(retry,/END_PRIORITY/);
  assert.match(retry,/COMPACTED_DUPLICATE_DETAIL/);
  assert.match(retry,/APPLY=keep the primary mobile control visible/);
  assert.match(retry,/Allowed edit paths: Assets\/Scripts\/GameCore\.cs/);
  assert.doesNotMatch(retry,/duplicate-detail (?:duplicate-detail ){200}/);
});

test('Roblox repeated assignment stream aborts before completion and retries without applying partial source',{timeout:5000},async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'stream-repeat'})));
  let aborted=false;
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      if(requests.length===3){res.writeHead(503);res.end('end probe');return;}
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      if(requests.length===1){res.end(JSON.stringify({error:'prediction aborted'})+'\n');return;}
      res.on('close',()=>{aborted=true;});
      const repeated='particles.ParticleEmissionRateSpreadDirection = Vector3.new(0, 0, 1)\n';
      const encoded=JSON.stringify({replace:repeated.repeat(8)}).slice(0,-2);
      const cut=encoded.length-3;
      res.write(JSON.stringify({response:encoded.slice(0,cut),done:false})+'\n');
      setImmediate(()=>res.write(JSON.stringify({response:encoded.slice(cut),done:false})+'\n'));
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>{server.closeAllConnections();return new Promise(resolve=>server.close(resolve));});
  await assert.rejects(runVibe2SourceWorker({cwd,applySource:true}),/Ollama HTTP 503/);
  assert.equal(requests.length,3);
  assert.equal(aborted,true);
  assert.match(requests[2].prompt,/SOURCE REPETITION REPAIR/);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
});

test('Roblox repetition guard preserves short runs and repetitions already present in source',{timeout:5000},async(t)=>{
  for(const originalRepetitions of [0,8]){
    const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau';
    const repeated='status.Text = "existing deliberately repeated status assignment"\n';
    const source='local status = {Text = "ready"}\n'+repeated.repeat(originalRepetitions)+'status.Text = "ready"\n';
    write(path.join(cwd,root,relative),source);
    write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'allowed-repeat-'+originalRepetitions})));
    let requests=0;
    const server=http.createServer((req,res)=>{
      req.resume();req.on('end',()=>{
        requests++;
        res.writeHead(200,{'content-type':'application/x-ndjson'});
        if(requests===1){res.end(JSON.stringify({error:'prediction aborted'})+'\n');return;}
        const replace='local status = {Text = "changed"}\n'+repeated.repeat(originalRepetitions||7)+'status.Text = "changed"';
        res.end(JSON.stringify({response:JSON.stringify({replace}),done:true})+'\n');
      });
    });
    await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
    try{
      const result=await runVibe2SourceWorker({cwd,luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
      assert.equal(result.generation.attempts,2);
      assert.equal(requests,2);
      assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
    }finally{server.closeAllConnections();await new Promise(resolve=>server.close(resolve));}
  }
});


test('Roblox focused context keeps complete boundary lines and separates the sole editable anchor',()=>{
  const sourceRoot=tempRoot(),relative='client/Game.client.luau';
  const anchor='status.BackgroundColor3 = Color3.fromRGB(20, 40, 60)';
  const source=['local before = "'+('b'.repeat(1600))+'"',
    'local status = script.Parent',anchor,'status.Visible = true',
    'local after = "'+('a'.repeat(1600))+'"'].join('\n');
  const prompt=['Engine: roblox','Goal: improve visual presentation','Allowed edit paths: '+relative,'',
    '=== FILE '+relative+' [EDITABLE] ===',source].join('\n');
  write(path.join(sourceRoot,relative),source);
  for(const root of ['',sourceRoot]){
    const focused=buildFocusedReplaceOnlyPrompt(prompt,{sourceRoot:root,responsibleFiles:[relative]});
    assert.equal(focused.spec.find,anchor);
    assert.equal(focused.spec.context,['local status = script.Parent',anchor,'status.Visible = true'].join('\n'));
    assert.match(focused.prompt,/Code before and after it remains in the file unchanged/);
    assert(focused.prompt.includes('[EXACT FIND ANCHOR BEGIN]\n'+anchor+'\n[EXACT FIND ANCHOR END]'));
    assert.equal(normalizeFocusedReplaceOnly({replace:anchor.replace('20, 40, 60','30, 50, 70')},focused.spec).edits[0].find,anchor);
  }
  assert.equal(fs.readFileSync(path.join(sourceRoot,relative),'utf8'),source);
});

test('owner direct source is protected even when a stale work order claims another game',async()=>{
  const root=tempRoot({preserveOwnerFocus:true});
  try{
    // 실제 최신 정책은 가상 게임의 실행을 차단해야 하며 격리 설정이 운영 권한을 열지 않는다.
    assert.throws(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{gameId:'demo',target:'roblox',source:{root:'roblox-games/demo'}}}),/OWNER_DIRECT_DEVELOPMENT_HELD:demo/);
    assert.doesNotThrow(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{gameId:'mare-essentia',target:'roblox',source:{root:'roblox-games/mare-essentia'}}}));
    assert.equal(fs.existsSync(path.join(root,'.vibe2/candidates')),false);
    write(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['owner-game']}}}));
    write(path.join(root,'order.json'),JSON.stringify({run:true,workMode:'source-change-candidate',workerPolicy:{directMainWrite:false},target:'roblox',gameId:'other',source:{root:'roblox-games/owner-game'}}));
    await assert.rejects(runVibe2SourceWorker({cwd:root,workOrderFile:'order.json'}),/OWNER_DIRECT_DEVELOPMENT_HELD:owner-game/);
    assert.equal(fs.existsSync(path.join(root,'.vibe2/candidates')),false);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('world lobby tasks require source generation instead of cosmetic or diagnostic shortcuts',()=>{
  const base={target:'roblox',presentationQuality:{required:true,pass:'ASSET_ADAPTATION'}};
  assert.equal(robloxDeterministicPresentationEligible(base),true);
  for(const binding of [
    {selectedTask:{evidence:['world-lobby-first:v1']}},
    {evidence:['world-lobby-first:v1']},
    {goal:'[WORLD_LOBBY_FIRST]\ncreate a real village lobby'},
    {originalGoal:'[WORLD_LOBBY_FIRST]'},
    {selectedTask:{goal:'[WORLD_LOBBY_FIRST]'}}
  ]){
    const order={...base,...binding};
    assert.equal(robloxDeterministicPresentationEligible(order),false);
    assert.equal(deterministicRobloxBuildUpCandidate({order,sourceRoot:'/unused',responsibleFiles:['client/Game.client.luau']}),null);
    assert.equal(deterministicDiagnosticCandidate({order,sourceRoot:'/unused'}),null);
  }
});

test('workflow order, model provisioning and budget share source-worker eligibility',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workflow,/const deterministicRoblox=robloxDeterministicPresentationEligible\(order\)/);
  assert.match(workflow,/deterministic_source="\$\{\{ steps\.order\.outputs\.deterministic_source \}\}"/);
  assert.doesNotMatch(workflow,/deterministic_source="\$\(node -e/);
});

test('repeated Luau syntax recovery reconstructs from valid source rather than recycling rejected code',{skip:!process.env.VIBE2_TEST_LUAU_COMPILER},async(t)=>{
  const cwd=tempRoot(),root='roblox-games/demo',relative='client/Game.client.luau',requests=[];
  const source='local status = {Text = "ready"}\nstatus.Text = "ready"\n';
  write(path.join(cwd,root,relative),source);
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(order({target:'roblox',root,responsibleFiles:[root+'/'+relative],taskId:'repeated-luau-syntax'})));
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      requests.push(JSON.parse(body));
      const n=requests.length;
      const response=n===1?JSON.stringify({edits:[{path:relative,find:'missing anchor',replace:'changed'}]})
        :JSON.stringify({replace:n<4?'status.Text = )':'status.Text = "changed"'});
      res.writeHead(200,{'content-type':'application/x-ndjson'});
      res.end(JSON.stringify({response,done:true,done_reason:'stop'})+'\n');
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(11434,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  const result=await runVibe2SourceWorker({cwd,luauCompiler:process.env.VIBE2_TEST_LUAU_COMPILER});
  assert.equal(requests.length,4);
  assert.match(requests[2].prompt,/REJECTED REPLACEMENT.*status.Text = \)/);
  assert.match(requests[3].prompt,/LUAU REPAIR PASS 2/);
  assert.match(requests[3].prompt,/ORIGINAL valid anchor/);
  assert.doesNotMatch(requests[3].prompt,/REJECTED REPLACEMENT/);
  assert.notEqual(requests[3].prompt,requests[2].prompt);
  assert.equal(requests[3].options.temperature,0.16);
  assert.equal(result.generation.attempts,4);
  assert.equal(fs.readFileSync(path.join(cwd,root,relative),'utf8'),source);
  assert.match(fs.readFileSync(path.join(cwd,'.vibe2/candidates/repeated-luau-syntax/files',relative),'utf8'),/status.Text = "changed"/);
});

test('Luau focused anchors follow the named responsibility instead of unrelated short cleanup',()=>{
  const root=tempRoot(),relative='server/Game.server.luau';
  const unrelated='  if sparkles then sparkles:Destroy() end';
  const owned='  lobby.Parent = workspace';
  const source=['local function feedback()',unrelated,'end','',
    'local function buildLobby()',
    '  local lobby = Instance.new("Model")',owned,'end'].join('\n');
  write(path.join(root,relative),source);
  for(const directive of [false,true]){
    const prompt=['Engine: roblox','Goal: improve the existing world lobby','Allowed edit paths: '+relative,
      directive?'[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]\nsourceAnchors=roblox-games/demo/'+relative+':5 FUNCTION buildLobby CURRENT=world INTENDED=lobby ACCEPT=walkable\n[GAME SPECIFIC BUILD UP DIRECTIVE END]':'',
      '', '=== FILE '+relative+' [EDITABLE] ===','local function feedback()',unrelated,'end'].filter(Boolean).join('\n');
    const focused=buildFocusedReplaceOnlyPrompt(prompt,{sourceRoot:root,responsibleFiles:[relative],preferredTargets:directive?[]:['buildLobby']});
    assert.notEqual(focused.spec.find,unrelated);
    assert.ok([owned,'  local lobby = Instance.new("Model")'].includes(focused.spec.find));
    assert.ok(source.includes(focused.spec.find));
    assert.ok(focused.spec.context.includes('local function buildLobby()'));
  }
  assert.equal(fs.readFileSync(path.join(root,relative),'utf8'),source);
});

test('Luau focused anchors fall back to directive line hints when the symbolic label is not a real function name',()=>{
  const root=tempRoot(),relative='client/Game.client.luau';
  const source=[
    'local function helper()',
    '  local s=Instance.new("Sound");s.Parent=game.SoundService',
    'end',
    '',
    'local function renderQuestHud()',
    '  local panel=Instance.new("Frame")',
    '  panel.BackgroundColor3=Color3.fromRGB(20,20,20)',
    '  panel.Visible=true',
    'end'
  ].join('\n');
  write(path.join(root,relative),source);
  const prompt=[
    'Engine: roblox',
    'Goal: improve the quest HUD presentation',
    'Allowed edit paths: '+relative,
    '[GAME SPECIFIC BUILD UP DIRECTIVE BEGIN]',
    'sourceAnchors=roblox-games/demo/'+relative+':7 SYSTEM QuestHudPresentation CURRENT=flat INTENDED=readable ACCEPT=visible',
    '[GAME SPECIFIC BUILD UP DIRECTIVE END]',
    '',
    '=== FILE '+relative+' [EDITABLE] ===',
    'local function helper()',
    '  local s=Instance.new("Sound");s.Parent=game.SoundService',
    'end'
  ].join('\n');
  const focused=buildFocusedReplaceOnlyPrompt(prompt,{sourceRoot:root,responsibleFiles:[relative],preferredTargets:[]});
  assert.equal(focused.spec.find,'  panel.BackgroundColor3=Color3.fromRGB(20,20,20)');
  assert.ok(focused.spec.context.includes('local function renderQuestHud()'));
});



// 자산 적용은 실제 소스 근거가 있으면 개수 상한 없이 허용한다.
test('graphics replacement accepts more than sixty grounded applications and still rejects duplicates',()=>{
  const reuseMode='ADAPT_RESTYLE_AND_RETARGET';
  const rows=Array.from({length:75},(_,i)=>({surface:'VFX',path:'effects.js',bindingKey:'effect'+i,reuseMode,sourceEvidence:'const effect'+i+' = createImpactVfx('+i+');'}));
  const candidate={edits:[{path:'effects.js',find:'old',replace:rows.map(row=>row.sourceEvidence).join('\n')}],graphicsReplacementReport:{actualCount:rows.length,changedSurfaces:['VFX'],reuseModesUsed:[reuseMode],replacementEvidence:rows,before:'기존 효과',after:'호환 자산으로 연결한 효과'}};
  const contract={required:true,adaptiveCount:{minimumActual:1,maximumActual:60},surfaces:['VFX'],reuseModes:[reuseMode]};
  assert.equal(evaluateGraphicsReplacementReport({candidate,contract}).pass,true);
  candidate.graphicsReplacementReport.replacementEvidence[74]=rows[0];
  assert.equal(evaluateGraphicsReplacementReport({candidate,contract}).pass,false);
});


test('package asset repair evidence survives focused and oversized worker prompts without changing its identity',()=>{
  const workerSource=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const guidanceStart=workerSource.indexOf('const SOURCE_REPAIR_DIRECTIVE_PREFIXES=');
  const guidanceEnd=workerSource.indexOf('export function buildRobloxNativeSourceInspection(',guidanceStart);
  const boundedStart=workerSource.indexOf('function boundedPromptText(');
  const boundedEnd=workerSource.indexOf('export function buildPrompt(',boundedStart);
  const {guidance,compact}=runInNewContext(
    'const COMPACT_DIRECTIVE_LINE_BYTES=1800;\n'+workerSource.slice(boundedStart,boundedEnd)+'\n'
      +workerSource.slice(guidanceStart,guidanceEnd)
      +'\n({guidance:gameSpecificBuildUpDirectiveGuidance,compact:buildUpDirectiveBlockFromPrompt})',
    {Buffer,console,robloxProductionPromptLines,playerFacingInspectionPromptLines,clean:value=>String(value??'').trim(),posix:value=>String(value??'').replaceAll('\\','/'),
      unique:values=>[...new Set((values||[]).map(value=>String(value??'').trim()).filter(Boolean))]}
  );
  const source='a'.repeat(40),relative='client/Game.client.luau';
  const blockers=['ROBLOX_PACKAGE_INTERNAL_ASSET_SOURCE_BINDING_TRACE_REQUIRED',
    ...ROBLOX_INTERNAL_ASSET_FAMILIES.map(family=>'ROBLOX_PACKAGE_ASSET_FAMILY_STATUS_MISSING:'+family),
    'ROBLOX_PACKAGE_PRIMITIVE_ONLY_OR_COLOR_ONLY_FORBIDDEN'];
  const policy={mode:'GAME_SOURCE_BINDINGS_ONLY',preserveInternalAssetLibrary:true,preserveAssetFiles:true,allowAssetLibraryWrites:false,requireActualNativeConsumption:true};
  const hint='Preserve internal assets. Repair the existing game-side native consumer; never add marker-only PASS.';
  const failure={authority:'roblox-package-asset-binding-failure',sourceRevision:source,artifactIdentity:null,
    assetThreshold:{pass:false,blockers},assetRepairPolicy:policy,
    qualityFailureDetails:blockers.map(id=>({id,hint}))};
  const directive={directiveId:'package-binding-current-source',thisLoopPrimaryGoal:'Repair existing asset consumers',
    primaryFocus:'PRESENTATION',nextActionDecision:{action:'CAUSAL_REPAIR'},
    playtestRuntimeFindings:{studioQualityFailure:failure,runtimeObserved:false,runtimePassed:false},
    responsibleSystemsAndFiles:{sourceAnchors:Array.from({length:8},(_,index)=>({file:relative,line:index+2,symbol:'render',intendedBehavior:'connect the existing native consumer '.repeat(100),observableAcceptance:'fresh package validation'}))},
    visualBuildUpDirective:{domains:{UI:'connected visible detail '.repeat(3000)}},
    preserveConstraints:['Keep gameplay and internal asset files unchanged'],acceptanceEvidence:['CURRENT_SOURCE_PACKAGE_VALIDATION_REQUIRED']};
  const block=guidance({target:'roblox',selectedTask:{buildUpDirective:directive}},[relative]);
  const verify=prompt=>{
    const line=prefix=>prompt.split('\n').find(value=>value.startsWith(prefix))?.slice(prefix.length);
    assert.deepEqual(JSON.parse(line('sourceRepairIdentity=')),{authority:failure.authority,sourceRevision:source,artifactIdentity:null});
    assert.deepEqual(JSON.parse(line('sourceRepairBlockers=')),blockers);
    assert.deepEqual(JSON.parse(line('sourceRepairPolicy=')),policy);
    assert.equal(line('sourceRepairHints='),hint);
    assert.match(prompt,/nextVibeAction=CAUSAL_REPAIR/);
    assert.doesNotMatch(prompt,/runtimeObserved[=:]\s*true|runtimePassed[=:]\s*true/);
  };
  verify(block);
  for(const options of [{compact:true},{compact:true,focusedRobloxVisual:true},{compact:true,focusedPresentation:true}])verify(compact(block,options));
  const contractFailure={...failure,authority:'roblox-source-static-contract-failure',assetThreshold:undefined,
    staticContract:{pass:false,blockers:['CONFIG_PLAY_MODE_PROFILE_REQUIRED','SERVER_COOP_SHARED_OBJECTIVE_REQUIRED']}};
  const contractDirective={...directive,playtestRuntimeFindings:{studioQualityFailure:contractFailure,runtimeObserved:false,runtimePassed:false}};
  const contractBlock=guidance({target:'roblox',selectedTask:{buildUpDirective:contractDirective}},[relative]);
  for(const candidate of [contractBlock,compact(contractBlock,{compact:true}),compact(contractBlock,{compact:true,focusedRobloxVisual:true})]){
    assert.match(candidate,/roblox-source-static-contract-failure/);
    assert.match(candidate,/CONFIG_PLAY_MODE_PROFILE_REQUIRED/);
    assert.match(candidate,/SERVER_COOP_SHARED_OBJECTIVE_REQUIRED/);
    assert.doesNotMatch(candidate,/runtimeObserved[=:]\s*true|runtimePassed[=:]\s*true/);
  }

  const cwd=tempRoot();
  try{
    const content='local panel = script.Parent\npanel.BackgroundColor3=Color3.fromRGB(20,30,40)\n';
    write(path.join(cwd,relative),content);
    const prefix=['Engine: roblox','Goal: repair the current package asset binding',block,'Allowed edit paths: '+relative].join('\n');
    const focused=buildFocusedReplaceOnlyPrompt(prefix+'\n=== FILE '+relative+' [EDITABLE] ===\n'+content,{sourceRoot:cwd,responsibleFiles:[relative]});
    verify(focused.prompt);
    const oversized=prefix+'\nOVERSIZED_PLANNING_CONTEXT='+('unrelated planning detail '.repeat(16000));
    const retry=buildGenerationRetryPrompt(oversized,{sourceRoot:cwd,responsibleFiles:[relative],attempt:1,oversizedInitial:true});
    verify(retry);
    assert.ok(Buffer.byteLength(retry)<36000);
    assert.match(retry,/INITIAL BOUNDED SOURCE REQUEST/);
    for(const patch of [{sourceRevision:'invalid'},{artifactIdentity:'sha256:'+'b'.repeat(64)},
      {authority:'unknown'},{assetThreshold:{pass:true,blockers}},{assetThreshold:{pass:false,blockers:[]}}]){
      const rejected=guidance({target:'roblox',selectedTask:{buildUpDirective:{...directive,playtestRuntimeFindings:{studioQualityFailure:{...failure,...patch}}}}},[relative]);
      assert.doesNotMatch(rejected,/sourceRepairIdentity=/);
    }
  }finally{fs.rmSync(cwd,{recursive:true,force:true});}
  assert.equal(directive.playtestRuntimeFindings.runtimeObserved,false);
  assert.equal(directive.playtestRuntimeFindings.runtimePassed,false);
});

// 선언 출력은 복구하고 같은 폴더와 외부 경로의 동시 작업자 변경은 보존한다.
test('declared DCC rollback restores only locked output files and preserves concurrent sibling changes',()=>{
  for(const lateRecipeFailure of [true,false]){
    const root=tempRoot();
    try{
      const directory='assets/test/native/model';
      const outputs=[directory+'/model.glb',directory+'/preview.png',directory+'/evidence.json'];
      const originals=[Buffer.from('original-model'),Buffer.from('original-preview'),Buffer.from('{"original":true}')];
      for(const [index,relative] of outputs.entries())write(path.join(root,relative),originals[index]);
      write(path.join(root,directory,'sibling.txt'),'before-other-worker');
      write(path.join(root,'outside.txt'),'before-other-worker');
      write(path.join(root,'assets/test/build.py'),'# fixture only\n');
      const blender=path.join(root,'fake-blender');
      fs.writeFileSync(blender,[
        '#!/usr/bin/env node',
        'const fs=require("fs"),path=require("path");',
        'if(process.argv.includes("--version")){console.log("Blender fixture");process.exit(0)}',
        'const out='+JSON.stringify(directory)+';',
        'fs.writeFileSync(path.join(out,"model.glb"),Buffer.from('+JSON.stringify(dccFixtureGlb().toString('base64'))+',"base64"));',
        'fs.writeFileSync(path.join(out,"preview.png"),"generated-preview");',
        'fs.writeFileSync(path.join(out,"evidence.json"),JSON.stringify({productionVerified:false}));',
        'fs.writeFileSync(path.join(out,"sibling.txt"),"concurrent-sibling-update");',
        'fs.writeFileSync(path.join(out,"new-sibling.txt"),"concurrent-new-file");',
        'fs.writeFileSync("outside.txt","concurrent-outside-update");'
      ].join('\n')+'\n');
      fs.chmodSync(blender,0o755);
      execFileSync('git',['init','-q'],{cwd:root});
      execFileSync('git',['config','user.email','test@example.invalid'],{cwd:root});
      execFileSync('git',['config','user.name','test'],{cwd:root});
      execFileSync('git',['add','.'],{cwd:root});
      execFileSync('git',['commit','-qm','fixture'],{cwd:root});
      execFileSync('git',['checkout','-qb','vibe2/candidate/file-rollback'],{cwd:root});
      const recipe={id:'file-rollback',executor:'BLENDER_PYTHON',script:'assets/test/build.py',runMode:'VERIFY_ONLY',args:[],outputs:[outputs[0]],preview:outputs[1],evidenceJson:outputs[2]};
      const workOrder={assetProductionLane:true,taskId:'file-rollback',gameId:'demo',target:'roblox',compiledWorkContract:{workLock:{files:outputs}},assetProduction:{nativeAuthoringExecution:{dcc:{executionRecipes:[recipe,...(lateRecipeFailure?[{...recipe,id:'invalid-later',executor:'INVALID'}]:[])]}}}};
      assert.throws(()=>executeDeclaredNativeDccAuthoringVerification({cwd:root,order:workOrder,blenderExecutable:blender,persistCandidateOutputs:true}),lateRecipeFailure?/NATIVE_DCC_EXECUTOR_FORBIDDEN/:/NATIVE_DCC_CANDIDATE_SCOPE_ESCAPE/);
      for(const [index,relative] of outputs.entries())assert.deepEqual(fs.readFileSync(path.join(root,relative)),originals[index]);
      assert.equal(fs.readFileSync(path.join(root,directory,'sibling.txt'),'utf8'),'concurrent-sibling-update');
      assert.equal(fs.readFileSync(path.join(root,directory,'new-sibling.txt'),'utf8'),'concurrent-new-file');
      assert.equal(fs.readFileSync(path.join(root,'outside.txt'),'utf8'),'concurrent-outside-update');
    }finally{fs.rmSync(root,{recursive:true,force:true});}
  }
});


test('asset optimization compares decoded pixels across PNG filters and rejects changed or oversized previews',()=>{
  const make=(filter,value=80,width=2)=>{
    const chunk=(type,data)=>{const header=Buffer.alloc(8);header.writeUInt32BE(data.length);header.write(type,4);let crc=0xffffffff;for(const value of Buffer.concat([Buffer.from(type),data])){crc^=value;for(let bit=0;bit<8;bit++)crc=(crc&1)?0xedb88320^(crc>>>1):crc>>>1;}const tail=Buffer.alloc(4);tail.writeUInt32BE((crc^0xffffffff)>>>0);return Buffer.concat([header,data,tail]);};
    const ihdr=Buffer.alloc(13);ihdr.writeUInt32BE(width);ihdr.writeUInt32BE(2,4);ihdr[8]=8;ihdr[9]=6;
    const raw=Buffer.alloc(18),pixels=Array(8).fill(value);
    for(let y=0;y<2;y++){
      raw[y*9]=filter;
      for(let x=0;x<8;x++){
        const left=x>=4?pixels[x-4]:0,up=y?pixels[x]:0,corner=y&&x>=4?pixels[x-4]:0,p=left+up-corner;
        const pa=Math.abs(p-left),pb=Math.abs(p-up),pc=Math.abs(p-corner);
        const prediction=filter===0?0:filter===1?left:filter===2?up:filter===3?Math.floor((left+up)/2):pa<=pb&&pa<=pc?left:pb<=pc?up:corner;
        raw[y*9+x+1]=(pixels[x]-prediction)&255;
      }
    }
    return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ihdr),chunk('IDAT',deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]);
  };
  const baseline=make(0);
  for(let filter=0;filter<=4;filter++)assert.equal(compareVibeAssetPreviewPng(baseline,make(filter)).maxPixelError,0);
  assert.equal(compareVibeAssetPreviewPng(baseline,make(4,81)).maxPixelError,1/255);
  assert.throws(()=>compareVibeAssetPreviewPng(baseline,make(0,80,4096)),/FORMAT_UNSUPPORTED/);
  assert.throws(()=>compareVibeAssetPreviewPng(baseline,baseline.subarray(0,30)),/TRUNCATED/);
  const corrupt=Buffer.from(baseline);corrupt[29]^=1;assert.throws(()=>compareVibeAssetPreviewPng(baseline,corrupt),/CHECKSUM_INVALID/);
});
import {assertOwnerDevelopmentAvailable} from '../tools/vibe2-source-worker.mjs';

test('source execution rechecks held native and stale Unity Web orders before source mutation',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-only-source-'));
  try{
    fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
    const policy={developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',UNITY:'OWNER_HOLD',UNITY_ANDROID:'OWNER_HOLD',UNITY_WEB:'OWNER_HOLD'},ownerActiveDevelopmentScope20261009:{status:'ACTIVE',activeTargets:['ROBLOX']}};
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify(policy));
    const gameId='hold-probe';
    assert.doesNotThrow(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{gameId,target:'roblox'}}));
    for(const selectedTask of [{},{firstStageUnityWeb:true},{unityWebDevelopment:true},{evidence:['unity-web-first-stage']}]){
      assert.throws(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{gameId,target:'unity',selectedTask}}),/OWNER_DIRECT_DEVELOPMENT_HELD/);
    }
    policy.developmentAccess.UNITY_WEB='ALWAYS_ALLOWED';policy.ownerActiveDevelopmentScope20261009.activeTargets.push('UNITY_WEB');
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify(policy));
    assert.doesNotThrow(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{gameId,target:'unity',selectedTask:{firstStageUnityWeb:true}}}));
    assert.throws(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{gameId,target:'unity'}}),/OWNER_DIRECT_DEVELOPMENT_HELD/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('internal library source execution honors Roblox asset focus without a game id',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-asset-only-'));
  try{
    fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({assetProductionParallelContract:{activeProductionTargets:['ROBLOX']}}));
    const order={target:'roblox',source:{root:'assets/roblox/fixture'},selectedTask:{assetProductionLane:true}};
    assert.doesNotThrow(()=>assertOwnerDevelopmentAvailable({cwd:root,order}));
    assert.throws(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{...order,target:'unity'}}),/OWNER_DIRECT_DEVELOPMENT_HELD/);
    assert.throws(()=>assertOwnerDevelopmentAvailable({cwd:root,order:{...order,source:{root:'assets/unity/fixture'}}}),/OWNER_DIRECT_DEVELOPMENT_HELD/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});


test('behavior sequence enters canonical Vibe2 source worker without claiming runtime verification',()=>{
  const relative='client/Game.client.luau';
  const workOrder=order({target:'roblox',root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/'+relative],taskId:'behavior-capsule'});
  workOrder.goal='거대 거미가 추격하는 장면에서 카메라와 퇴로를 보존하고 주인공은 회피한 뒤 가만히 서야 해';
  const capsule=buildGameContextCapsule({order:workOrder,responsibleFiles:[relative]});
  assert.equal(capsule.target,'roblox');
  assert.ok(capsule.intent.behaviorSequence.includes('NAVIGABLE_ESCAPE'));
  assert.ok(capsule.intent.behaviorSequence.includes('GAMEPLAY_STATE_CHANGED'));
  assert.ok(capsule.intent.behaviorSequence.includes('STOP_TO_IDLE'));
  assert.equal(capsule.intent.behaviorEvidenceRequired,'ACTUAL_PLATFORM_RUNTIME_REPLAY');
  assert.equal(capsule.intent.behaviorEvidenceVerified,false);
  assert.equal(capsule.protected.preserveGameplayMeaning,true);
  const prompt=buildPrompt(workOrder,{files:[{path:relative,editable:true,content:'local RunService = game:GetService("RunService")\\n'}]},[relative]);
  assert.match(prompt,/\[GAME CONTEXT CAPSULE BEGIN\]/);
  assert.match(prompt,/NAVIGABLE_ESCAPE/);
  assert.match(prompt,/ACTUAL_PLATFORM_RUNTIME_REPLAY/);
  assert.match(prompt,/\[PRE-SUBMIT SELF REVIEW BEGIN\]/);
});

test('malformed retry keeps bounded source context instead of restoring the oversized planning payload',async()=>{
  const cwd=tempRoot();
  write(path.join(cwd,'game.js'),'let state = 1;');
  const prompt=['You are the Vibe2 game source worker. Return JSON only.','Engine: web','Goal: repair the existing game','UNRELATED_PLANNING_PAYLOAD '+('historic detail '.repeat(120000)),'Allowed edit paths: game.js','=== FILE game.js [EDITABLE] ===','let state = 1;'].join('\n');
  const first=path.join(cwd,'first.json'),second=path.join(cwd,'second.json');
  write(first,'invalid JSON');
  write(second,JSON.stringify({edits:[{path:'game.js',find:'let state = 1;',replace:'let state = 2;'}]}));
  const result=await generateCandidateWithRecovery({prompt,model:'fixture',target:'web',responsibleFiles:['game.js'],sourceRoot:cwd,sourceRootRelative:'web-games/demo',allowFullRewrite:false,responseFiles:[first,second]});
  assert.equal(result.generation.attempts,2);
  assert.ok(result.generation.initialPromptBytes>1000000);
  assert.ok(result.generation.requestPromptBytes<64000);
  assert.equal(result.candidate.edits[0].path,'game.js');
  assert.equal(result.candidate.edits[0].find,'let state = 1;');
  assert.equal(result.candidate.edits[0].replace,'let state = 2;');
});

// 자체 코딩 · 모델 요청 없이 새 입력 연결을 생성하고 실제 상태 변화를 검증한다.
import { deterministicWebInputCandidate } from '../tools/vibe2-source-worker.mjs';

test('independent authoring generates working mobile action code without an AI response',async t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const root='web-games/demo',sourceRoot=path.join(cwd,root);
  const source='<button id="strike" data-gameplay-action="attack">공격</button><script>let hp=10;function attack(){hp-=2;}</script>';
  write(path.join(sourceRoot,'index.html'),source);
  const work=order({target:'web',root,responsibleFiles:[root+'/index.html'],taskId:'independent-input'});
  work.goal='모바일 버튼 입력을 기존 공격 동작에 연결';
  write(path.join(cwd,'.vibe2/work-order.json'),JSON.stringify(work));
  const previous=process.env.GEMINI_API_KEY;delete process.env.GEMINI_API_KEY;
  t.after(()=>{if(previous===undefined)delete process.env.GEMINI_API_KEY;else process.env.GEMINI_API_KEY=previous;});
  const raw=deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['index.html']});
  assert.equal(raw.deterministicWebInput,true);
  const normalized=normalizeCandidate(raw,{target:'web',responsibleFiles:['index.html'],sourceRootRelative:root,allowFullRewrite:false});
  const documents=new Map([['index.html',source]]);
  applyExactEdits('',normalized.edits,{documents});
  const candidate=documents.get('index.html');
  const events=new Map(),context={document:{getElementById:id=>({addEventListener:(event,handler)=>events.set(id+':'+event,handler)})}};
  runInNewContext(candidate.match(/<script>([\s\S]*)<\/script>/)[1],context);
  assert.equal(runInNewContext('hp',context),10);
  assert.equal(events.size,1);
  events.get('strike:click')();
  assert.equal(runInNewContext('hp',context),8);
  assert.equal(fs.readFileSync(path.join(sourceRoot,'index.html'),'utf8'),source,'candidate does not mutate canonical source');
  write(path.join(sourceRoot,'index.html'),candidate);
  assert.equal(deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['index.html']}),null,'replay cannot duplicate the handler');
});

test('independent authoring refuses ambiguous controls and preserves responsible file boundaries',t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const sourceRoot=path.join(cwd,'web-games/demo');
  const base='<button id="strike" data-gameplay-action="attack">공격</button><script>function attack(){return 1;}</script>';
  const work={target:'web',goal:'모바일 버튼 연결'};
  for(const source of [
    base.replace('attack()','attack(target)'),
    base.replace('function attack(){return 1;}','function attack(){return this.hp;}'),
    base.replace('function attack(){return 1;}','function outer(){function attack(){return 1;}}'),
    base.replace('function attack(){return 1;}','if(false){function attack(){return 1;}}'),
    base.replace('function attack(){return 1;}','function attack(){return 1;} attack=other;'),
    base.replace('<script>','<script type="module">'),
    base.replace('</script>','document.addEventListener("click",()=>{});</script>'),
    base.replace('<script>','<button id="strike">중복</button><script>'),
    base.replace('data-gameplay-action="attack"','data-gameplay-action="deleteSave"'),
    base.replace('<script>','<script src="game.js"></script><script>'),
    '<!--'+base+'-->',
    '<form>'+base+'</form>'
  ]){
    write(path.join(sourceRoot,'index.html'),source);
    assert.equal(deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['index.html']}),null,source);
  }
  write(path.join(sourceRoot,'index.html'),base);
  assert.equal(deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['../outside.html']}),null);
  assert.equal(deterministicWebInputCandidate({order:{...work,target:'roblox'},sourceRoot,responsibleFiles:['index.html']}),null);
  assert.equal(deterministicWebInputCandidate({order:{...work,goal:'음악 변경'},sourceRoot,responsibleFiles:['index.html']}),null);
  assert.equal(deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['other.html']}),null);
});

test('verified quest and crafting choices bind real gameplay state without external AI',t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const root='web-games/demo',sourceRoot=path.join(cwd,root);
  const source='<button id="quests" data-gameplay-action="openQuestLog">의뢰</button>'
    +'<button id="crafting" data-gameplay-action="openCrafting">제작</button>'
    +'<script>let questOpened=0;let craftingOpened=0;'
    +'function openQuestLog(){questOpened+=1;}'
    +'function openCrafting(){craftingOpened+=1;}</script>';
  write(path.join(sourceRoot,'index.html'),source);
  const order={target:'web',goal:'퀘스트와 제작 선택지를 실제 행동에 연결'};
  const result=deterministicWebInputCandidate({order,sourceRoot,responsibleFiles:['index.html']});
  assert.equal(result?.deterministicWebInput,true);
  assert.equal(result?.edits.length,1);
  const candidate=normalizeCandidate(result,{target:'web',responsibleFiles:['index.html'],sourceRootRelative:root,allowFullRewrite:false});
  const documents=new Map([['index.html',source]]);
  applyExactEdits('',candidate.edits,{documents});
  const events=new Map(),context={document:{getElementById:id=>({addEventListener:(name,fn)=>events.set(id+':'+name,fn)})}};
  runInNewContext(documents.get('index.html').match(/<script>([\s\S]*)<\/script>/)[1],context);
  assert.equal(events.size,2);
  events.get('quests:click')();
  events.get('crafting:click')();
  assert.equal(runInNewContext('questOpened',context),1);
  assert.equal(runInNewContext('craftingOpened',context),1);
  assert.equal(fs.readFileSync(path.join(sourceRoot,'index.html'),'utf8'),source);
  write(path.join(sourceRoot,'index.html'),'<button id="strike" data-gameplay-action="attack">공격</button><script>function attack(){return 1;}</script>');
  assert.equal(deterministicWebInputCandidate({order:{target:'web',goal:'퀘스트 선택지만 연결'},sourceRoot,responsibleFiles:['index.html']}),null,
    'quest requests cannot silently replace unrelated combat development');
});

// 무모델 · 기존 데이터 목록과 실제 책임 함수만 이용해 4개 게임플레이 계열을 연결한다.
test('no-model quest crafting enemy and region choices change gameplay state without mutating saves',t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const root='web-games/demo',sourceRoot=path.join(cwd,root);
  const source=[
    '<button id="questChoice" data-gameplay-action="selectQuest" data-gameplay-id="side">의뢰 분기</button>',
    '<button id="craftChoice" data-gameplay-action="craftItem" data-gameplay-id="sword">제작</button>',
    '<button id="enemyChoice" data-gameplay-action="setEnemyBehavior" data-gameplay-id="guard">적 행동</button>',
    '<button id="regionChoice" data-gameplay-action="enterRegion" data-gameplay-id="forest">지역</button>',
    '<div id="recipes" data-gameplay-list="recipeIds" data-gameplay-action="craftItem"></div>',
    '<script>',
    'const questIds=["main","side"];const recipeIds=["sword","shield"];',
    'const enemyBehaviorIds=["chase","guard"];const regionIds=["town","forest"];',
    'let selectedQuest="main",inventory=[],enemyMode="chase",currentRegion="town";',
    'function selectQuest(id){selectedQuest=id;}',
    'function craftItem(id){inventory.push(id);}',
    'function setEnemyBehavior(id){enemyMode=id;}',
    'function enterRegion(id){currentRegion=id;}',
    '</script>'
  ].join('');
  write(path.join(sourceRoot,'index.html'),source);
  const previous=process.env.GEMINI_API_KEY;delete process.env.GEMINI_API_KEY;
  t.after(()=>{if(previous===undefined)delete process.env.GEMINI_API_KEY;else process.env.GEMINI_API_KEY=previous;});
  const work={target:'web',goal:'퀘스트 분기 제작 적 행동 지역 연결'};
  const raw=deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['index.html']});
  assert.equal(raw?.deterministicWebInput,true);
  assert.equal(raw?.edits.length,1);
  const candidate=normalizeCandidate(raw,{target:'web',responsibleFiles:['index.html'],sourceRootRelative:root,allowFullRewrite:false});
  const docs=new Map([['index.html',source]]);applyExactEdits('',candidate.edits,{documents:docs});
  const nodes=new Map(),created=[];
  const element=(id='')=>({id,handlers:new Map(),children:[],
    addEventListener(name,fn){this.handlers.set(name,fn);},
    appendChild(node){this.children.push(node);}});
  const context={document:{
    getElementById(id){if(!nodes.has(id))nodes.set(id,element(id));return nodes.get(id);},
    createElement(tag){assert.equal(tag,'button');const node=element();created.push(node);return node;}
  }};
  runInNewContext(docs.get('index.html').match(/<script>([\s\S]*)<\/script>/)[1],context);
  assert.equal(nodes.get('recipes').children.length,2);
  nodes.get('questChoice').handlers.get('click')();
  nodes.get('craftChoice').handlers.get('click')();
  nodes.get('enemyChoice').handlers.get('click')();
  nodes.get('regionChoice').handlers.get('click')();
  nodes.get('recipes').children[1].handlers.get('click')();
  assert.equal(runInNewContext('selectedQuest',context),'side');
  assert.deepEqual(Array.from(runInNewContext('inventory',context)),['sword','shield']);
  assert.equal(runInNewContext('enemyMode',context),'guard');
  assert.equal(runInNewContext('currentRegion',context),'forest');
  assert.equal(fs.readFileSync(path.join(sourceRoot,'index.html'),'utf8'),source,'game source is unchanged during candidate authoring');
  write(path.join(sourceRoot,'index.html'),docs.get('index.html'));
  assert.equal(deterministicWebInputCandidate({order:work,sourceRoot,responsibleFiles:['index.html']}),null,
    'already attached gameplay options cannot be duplicated');
  for(const invalid of [
    source.replace('data-gameplay-id="side"','data-gameplay-id="absent"').replace(/<button id="craftChoice"[\s\S]*?<div id="recipes"[^>]*><\/div>/,''),
    '<button id="questChoice" data-gameplay-action="selectQuest" data-gameplay-id="side">의뢰</button><script>const questIds=["main"];function selectQuest(id){}</script>',
    '<button id="questChoice" data-gameplay-action="selectQuest" data-gameplay-id="side">의뢰</button><script>const questIds=["side"];function selectQuest(id){localStorage.clear();}</script>'
  ].slice(0,2)){
    write(path.join(sourceRoot,'index.html'),invalid);
    assert.equal(deterministicWebInputCandidate({order:{target:'web',goal:'퀘스트 분기'},sourceRoot,responsibleFiles:['index.html']}),null);
  }
  write(path.join(sourceRoot,'index.html'),source);
  assert.equal(deterministicWebInputCandidate({order:{target:'roblox',goal:'퀘스트 분기'},sourceRoot,responsibleFiles:['index.html']}),null);
  assert.equal(deterministicWebInputCandidate({order:{target:'web',goal:'배경 음악 변경'},sourceRoot,responsibleFiles:['index.html']}),null);
});


test('no-model connected quest routes add distinct playable source records without changing saves or balance',t=>{
  const cwd=tempRoot();t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
  const root='web-games/demo',sourceRoot=path.join(cwd,root);
  const original=[
    '<html><body><script>',
    'const questIds=["main","side"];const recipeIds=["sword","shield"];const enemyBehaviorIds=["chase","guard"];const regionIds=["town","forest"];',
    'const questRoutes=[{"id":"base","questId":"main","regionId":"town","enemyBehaviorId":"chase","recipeId":"sword","nextRegionId":"forest"}];',
    'const saveKey="demo-v1";const health=100;',
    'function selectQuest(id){} function enterRegion(id){} function setEnemyBehavior(id){} function craftItem(id){}',
    'function startQuestRoute(id){const route=questRoutes.find(x=>x.id===id);selectQuest(route.questId);enterRegion(route.regionId);setEnemyBehavior(route.enemyBehaviorId);craftItem(route.recipeId);enterRegion(route.nextRegionId);}',
    'function renderRoutes(){return questRoutes.map(route=>({name:route.id,launch:()=>startQuestRoute(route.id)}));}',
    '</script></body></html>'
  ].join('');
  write(path.join(sourceRoot,'index.html'),original);
  const args={order:{target:'web',goal:'연결된 퀘스트 콘텐츠 확장'},sourceRoot,responsibleFiles:['index.html']};
  const produced=deterministicWebInputCandidate(args);
  assert.equal(produced?.deterministicWebContent,true);
  const docs=new Map([['index.html',original]]);
  applyExactEdits('',produced.edits,{documents:docs});
  const next=docs.get('index.html');
  assert.equal(next.includes('const saveKey="demo-v1";const health=100;'),true);
  assert.equal(next.includes('"id":"base"'),true);
  const context={};
  runInNewContext(next.match(/<script>([\s\S]*?)<\/script>/)[1],context);
  const routes=runInNewContext('questRoutes',context);
  assert.equal(routes.length,2);
  assert.notEqual(routes[1].id,routes[0].id);
  assert.ok(['questId','regionId','enemyBehaviorId','recipeId','nextRegionId'].filter(k=>routes[0][k]!==routes[1][k]).length>=2);
  assert.equal(runInNewContext('renderRoutes().length',context),2,'existing game renderer exposes newly authored route');
  assert.deepEqual(deterministicWebInputCandidate(args),produced,'unchanged source yields the same deterministic candidate');
  write(path.join(sourceRoot,'index.html'),next);
  const nextRoute=deterministicWebInputCandidate(args);
  assert.ok(nextRoute?.deterministicWebContent,'a new distinct connected route may be authored on a later BUILD_UP');
  assert.notEqual(nextRoute.generatedRouteId,produced.generatedRouteId,'do not duplicate the same content identifier');
  const unsafe=original.replace('const questRoutes=[','const questRoutes=[{"id":"bonus","questId":"main","regionId":"town","enemyBehaviorId":"chase","recipeId":"sword","nextRegionId":"forest","reward":500},');
  write(path.join(sourceRoot,'index.html'),unsafe);
  assert.equal(deterministicWebInputCandidate(args),null,'unrecognized reward schema fails closed');
  assert.equal(deterministicWebInputCandidate({...args,order:{target:'roblox',goal:'콘텐츠 확장'}}),null);
});

test('independent authoring key checks occur only at the actual optional model request',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
  const candidateStep=workflow.slice(workflow.lastIndexOf('      - name:',workflow.indexOf('        id: candidate\n')),workflow.lastIndexOf('      - name:',workflow.indexOf('        id: candidate\n'))+17000);
  assert.ok(candidateStep.length>0);
  assert.doesNotMatch(candidateStep,/GEMINI_API_KEY_MISSING_NO_LOCAL_FALLBACK/);
  assert.match(workflow,/VIBE2_ACTIVE_SOURCE_PROVIDER=VIBE_FIRST_OPTIONAL_GEMINI/);
  const worker=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  assert.ok(worker.indexOf('if(webInput){')<worker.indexOf('generated=await generateCandidateWithRecovery({prompt',worker.indexOf('if(webInput){')));
  assert.match(worker,/if\(!key&&!eligible\.expertCandidates\.some\(row=>row\.available\)\)\s*throw Object.assign\(new Error\('GEMINI_API_KEY_MISSING_NO_LOCAL_FALLBACK'/);
  assert.match(worker,/const eligible=selectVibe59FreeExperts\(/);
});


test('Roblox native candidate can edit more than eight approved files without broadening Web source authority',()=>{
  const files=Array.from({length:18},(_,i)=>'shared/Step'+i+'.luau');
  const candidate={
    summary:'impact-scoped Roblox correction',
    expectedEffect:'all eighteen affected Luau source consumers updated',
    edits:files.map((file,index)=>({path:file,find:'local old'+index+'=true',replace:'local old'+index+'=false'})),
    newFiles:[],replaceFiles:[],tests:[]
  };
  const native=normalizeCandidate(candidate,{target:'roblox',responsibleFiles:files,sourceRootRelative:'roblox-games/test'});
  assert.equal(native.edits.length,18);
  const webFiles=files.map(file=>file.replace(/\.luau$/,'.js'));
  const webCandidate={...candidate,edits:candidate.edits.map(row=>({...row,path:row.path.replace(/\.luau$/,'.js')}))};
  assert.throws(()=>normalizeCandidate(webCandidate,{target:'web',responsibleFiles:webFiles,sourceRootRelative:'web-games/test'}),/변경 파일 수/);
  assert.throws(()=>normalizeCandidate(candidate,{target:'roblox',responsibleFiles:files.slice(0,17),sourceRootRelative:'roblox-games/test'}),/책임 파일 범위 밖/);
  assert.throws(()=>normalizeCandidate({...candidate,edits:[{path:files[0],find:'same',replace:'same'}]},
    {target:'roblox',responsibleFiles:files,sourceRootRelative:'roblox-games/test'}),/변경 없는 edit/);
});



// [커뮤니티 Roblox 50종] 공개 제작 패턴을 목적별로 선택하고 다른 플랫폼에 전파하지 않는다.
test('community 50 scoped coding recipes are individually reachable without copying external source',()=>{
  const worker=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const first=worker.indexOf('  const communityRobloxCapabilities=[');
  const last=worker.indexOf('  const communityRobloxGoal=',first);
  assert.ok(first>0&&last>first,'canonical source worker must own the capability table');
  const raw=worker.slice(first,last);
  const entries=[...raw.matchAll(/^\s{4}(\["[A-Z_]+","[^"]+","[^"]+"\]),?$/gm)].map(row=>JSON.parse(row[1]));
  assert.equal(entries.length,50,'all 50 distinct capabilities must be executable selection rules');
  assert.equal(new Set(entries.map(entry=>entry[0])).size,50);
  const context={files:[{path:'client/Main.client.luau',content:'-- original owner source\nlocal alive = true',editable:true}]};
  const opt={verifiedExternalLearningContract:{block:''}};
  const prompt=(goal,target='roblox')=>buildPrompt({target,gameId:'community-practice',goal,selectedTask:{}},context,['client/Main.client.luau'],opt);
  for(const [id,keywords,guide] of entries){
    const selected=prompt(keywords.split('|')[0]);
    assert.ok(selected.includes(id+': '+guide),'missing active coding feature: '+id);
    assert.ok(selected.includes('no wrappers, new save keys, balance changes'));
    assert.ok(selected.includes('runtime PASS claims'));
  }
  assert.doesNotMatch(prompt('unrelated art asset naming'),/\[COMMUNITY ROBLOX SOURCE CODING PRACTICES\]/);
  assert.doesNotMatch(prompt('remote rate limit','web'),/\[COMMUNITY ROBLOX SOURCE CODING PRACTICES\]/);
  assert.doesNotMatch(prompt('remote rate limit','unity'),/\[COMMUNITY ROBLOX SOURCE CODING PRACTICES\]/);
  const broad=prompt(entries.map(entry=>entry[1].split('|')[0]).join(' '));
  assert.equal((broad.match(/^[A-Z]+_[A-Z_]+: /gm)||[]).length,6,'do not increase ordinary code generation context excessively');
  assert.ok(!broad.includes('https://raw.githubusercontent.com/'),'external libraries must not be copied into game prompts');
});


// [바이브 제작 100종] 기존 프롬프트 생성 경로에서만 선택되는 실제 제작 지시 검증.
test('Roblox maker 100 production recipe selection stays distinct, scoped and source-bound',()=>{
  const worker=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const start=worker.indexOf('  const makerCapabilityRecipes=[');
  const end=worker.indexOf('  const famousRobloxMakerRecipes=[',start);
  assert.ok(start>=0&&end>start,'must live inside existing source worker');
  const block=worker.slice(start,end);
  const entries=[...block.matchAll(/^\s{4}(\["[A-Z0-9_]+","[^"]+","[^"]+"\]),?$/gm)].map(row=>JSON.parse(row[1]));
  assert.equal(entries.length,100,'exactly 100 authoring modules');
  assert.equal(new Set(entries.map(row=>row[0])).size,100,'no duplicate recipes');
  const groupCounts={};
  for(const [id] of entries){const group=id.split('_')[0];groupCounts[group]=(groupCounts[group]||0)+1;}
  assert.deepEqual(Object.keys(groupCounts).sort(),['AUDIO','BUILD','CHARACTER','MOBILE','MOTION','TOY','UI','VERIFY','VFX','WORLD']);
  assert.ok(Object.values(groupCounts).every(n=>n===10));
  const context={files:[{path:'client/Game.client.luau',content:'-- existing owned source\nlocal hud = Instance.new("ScreenGui")',editable:true}]};
  const options={verifiedExternalLearningContract:{block:''}};
  const build=(goal,target='roblox')=>buildPrompt({target,gameId:'maker-qa',goal,selectedTask:{}},context,['client/Game.client.luau'],options);
  for(const [id,keywords,guide] of entries){
    const prompt=build(keywords.split('|')[0]);
    assert.ok(prompt.includes(id+': '+guide),'unreachable generator module '+id);
    assert.match(prompt,/Implement real Luau\/Instance changes inside existing responsible source\/functions/);
    assert.match(prompt,/do not fabricate texture IDs, licenses, models, server authority or save data/);
    assert.match(prompt,/Runtime publication and F0-F9 remain UNVERIFIED without actual evidence/);
  }
  const stud=build('스터드 바닥과 블록 재질, 입체 버튼으로 제작');
  assert.match(stud,/TOY_STUDDED_WORLD_SURFACE:/);
  assert.match(stud,/TOY_TOY_PLASTIC_FAMILY:/);
  assert.match(stud,/TOY_CHUNKY_BEVEL_BUTTON:/);
  assert.match(stud,/Reuse approved game assets and RobloxCommonMaterials when present/);
  assert.doesNotMatch(build('게임 자료 요약'),/\[ROBLOX VIBE MAKER NATIVE PRODUCTION MODULES\]/);
  assert.doesNotMatch(build('스터드 바닥','web'),/\[ROBLOX VIBE MAKER NATIVE PRODUCTION MODULES\]/);
  assert.doesNotMatch(build('스터드 바닥','unity'),/\[ROBLOX VIBE MAKER NATIVE PRODUCTION MODULES\]/);
  const broad=build(entries.map(row=>row[1].split('|')[0]).join(' '));
  assert.equal((broad.match(/^(?:TOY|WORLD|CHARACTER|MOTION|UI|VFX|BUILD|AUDIO|MOBILE|VERIFY|SOCIAL|GROWTH|CONTEST|SURVIVAL|ARENA|HORROR|OBBY|TYCOON|TRADE|DISCOVERY)_[A-Z_]+: /gm)||[]).length,8,
    'shared production selection must remain bounded to eight per task');
  assert.ok(!broad.includes('https://raw.githubusercontent.com/'));
});


// [유명 게임 제작 패턴 100종] 기존 100종과 통합한 선택 우선순위·장르 참조·소스 보호 검증.
test('famous Roblox 100 maker modules extend the engine to 200 and stay source scoped',()=>{
  const worker=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  const oldStart=worker.indexOf('  const makerCapabilityRecipes=[');
  const oldEnd=worker.indexOf('  // [유명 게임 장르 참고 100종]',oldStart);
  const start=worker.indexOf('  const famousRobloxMakerRecipes=[');
  const end=worker.indexOf('  const makerGenreSources=',start);
  assert.ok(oldStart>=0&&oldEnd>oldStart&&start>=0&&end>start);
  const readRows=code=>[...code.matchAll(/^\s{4}(\["[A-Z0-9_]+","[^"]+","[^"]+"\]),?$/gm)].map(row=>JSON.parse(row[1]));
  const originals=readRows(worker.slice(oldStart,oldEnd));
  const additional=readRows(worker.slice(start,end));
  assert.equal(originals.length,100);
  assert.equal(additional.length,100);
  assert.equal(new Set([...originals,...additional].map(row=>row[0])).size,200);
  const groups={};
  for(const [id] of additional)groups[id.split('_')[0]]=(groups[id.split('_')[0]]||0)+1;
  assert.deepEqual(Object.keys(groups).sort(),['ARENA','CONTEST','DISCOVERY','GROWTH','HORROR','OBBY','SOCIAL','SURVIVAL','TRADE','TYCOON']);
  assert.ok(Object.values(groups).every(value=>value===10));
  const context={files:[{path:'client/Interface.client.luau',content:'-- existing GUI owner\nlocal panel = Instance.new("Frame")',editable:true}]};
  const opts={verifiedExternalLearningContract:{block:''}};
  const generate=(goal,target='roblox',selectedTask={})=>buildPrompt(
    {target,goal,gameId:'popular-game-patterns',selectedTask},context,['client/Interface.client.luau'],opts);
  for(const [id,keywords,guide] of additional){
    const prompt=generate(keywords.split('|')[0]);
    assert.ok(prompt.includes(id+': '+guide),'missing authoring module '+id);
    assert.match(prompt,/Use existing responsible source files: client\/Interface\.client\.luau/);
    assert.match(prompt,/do not fabricate texture IDs, licenses, models, server authority or save data/);
  }
  for(const [goal,id] of [
    ['낮밤 단계 표시','SURVIVAL_PHASE_DAYNIGHT_CARD'],
    ['작물 성장 시각화','GROWTH_GROW_STAGE_PREVIEW'],
    ['거래 2단계 확인','TRADE_TRADE_DOUBLE_CONFIRM'],
    ['체크포인트 빛기둥','OBBY_CHECKPOINT_BEACON_VIS'],
    ['공포 복도 조명','HORROR_CORRIDOR_LIGHT_MOOD']
  ])assert.match(generate(goal),new RegExp(id+':'));
  assert.match(generate('범용 UI 정리','roblox',{goal:'역할놀이 이모트'}),/SOCIAL_ROLE_EMOTE_WHEEL:/);
  assert.doesNotMatch(generate('roleplay emote wheeling unrelated nonsense'),/SOCIAL_ROLE_EMOTE_WHEEL:/);
  assert.doesNotMatch(generate('낮밤 단계 표시','web'),/\[ROBLOX VIBE MAKER NATIVE PRODUCTION MODULES\]/);
  assert.doesNotMatch(generate('낮밤 단계 표시','unity'),/\[ROBLOX VIBE MAKER NATIVE PRODUCTION MODULES\]/);
  const broad=generate(additional.map(row=>row[1].split('|')[0]).join(' '));
  const picked=(broad.match(/^(?:SOCIAL|GROWTH|CONTEST|SURVIVAL|ARENA|HORROR|OBBY|TYCOON|TRADE|DISCOVERY|TOY|WORLD|CHARACTER|MOTION|UI|VFX|BUILD|AUDIO|MOBILE|VERIFY)_[A-Z_]+: /gm)||[]);
  assert.equal(picked.length,8,'only eight source-bound modules per generation');
  assert.ok(new Set(picked.map(line=>line.split('_')[0])).size>=3,'prioritize across unrelated production families');
  assert.doesNotMatch(broad,/https:\/\/raw\.githubusercontent\.com/);
});


// 기존 UI/월드 제작 담당 함수에 소스 결합형 제작 힌트를 넣고 다른 게임·플랫폼을 보호한다.
test('Roblox source-grounded UI icon inventory world craft improves native output without gameplay mutation',()=>{
  const options={verifiedExternalLearningContract:{block:''}};
  const context={files:[
    {path:'client/Inventory.client.luau',content:'local inventoryGui=Instance.new("ScreenGui")\nlocal grid=Instance.new("ScrollingFrame")\nlocal row=Instance.new("ImageButton")',editable:true},
    {path:'server/World.server.luau',content:'local world=workspace\nlocal base=CFrame.new(0,0,0)',editable:true},
    {path:'server/Private.server.luau',content:'local SECRET_TABLE={}',editable:false}
  ]};
  const create=(goal,target='roblox',ctx=context)=>buildPrompt(
    {target,gameId:'visual-craft-fixture',goal,selectedTask:{},gameDesign:{visualIdentity:'AUTHORED_TOY_TOWN',world:{theme:'cozy streets'}}},
    ctx,['client/Inventory.client.luau','server/World.server.luau'],options);
  const all=create('UI 인벤창 아이콘 월드 생성 강화');
  assert.match(all,/\[ROBLOX SOURCE-GROUNDED UI ICON INVENTORY WORLD CRAFT\]/);
  assert.match(all,/styleIdentity=AUTHORED_TOY_TOWN/);
  assert.match(all,/uiOwners=client\/Inventory\.client\.luau/);
  assert.match(all,/worldOwners=server\/World\.server\.luau/);
  assert.match(all,/UI_LAYOUT_CRAFT:/);
  assert.match(all,/INVENTORY_WINDOW_CRAFT:/);
  assert.match(all,/ICON_ART_CRAFT:/);
  assert.match(all,/WORLD_SCENE_CRAFT:/);
  assert.match(all,/GuiButton\.Activated once/);
  assert.match(all,/GetPropertyChangedSignal\("Text"\)/);
  assert.match(all,/UIGridLayout/);
  assert.match(all,/AutomaticCanvasSize=Enum\.AutomaticSize\.Y/);
  assert.match(all,/SourceId/);
  assert.match(all,/Preserve original terrain seed/);
  assert.match(all,/Do not scatter generic Parts|do not scatter generic Parts/i);
  assert.match(all,/never duplicate RemoteEvents or inventory tables/);
  assert.match(all,/Rendering and native Studio screenshots remain UNVERIFIED/);
  assert.match(all,/OWNER_EXISTING_GAME_VISUAL_BUILD_UP:/);
  const materialOnly=create('재질 텍스처 PBR 최적화');
  assert.match(materialOnly,/ROBLOX_NATIVE_MATERIAL_CRAFT:/);
  assert.match(materialOnly,/ROBLOX_NATIVE_MOBILE_BUDGET:/);
  assert.doesNotMatch(materialOnly,/ROBLOX_NATIVE_MOTION_CRAFT:|ROBLOX_NATIVE_ACTION_CRAFT:/);
  assert.match(create('걷기 모션 전환'),/ROBLOX_NATIVE_MOTION_CRAFT:/);
  assert.match(create('공격 타격 동기화'),/ROBLOX_NATIVE_ACTION_CRAFT:/);
  assert.doesNotMatch(create('재질 텍스처 PBR 최적화','web'),/ROBLOX_NATIVE_MATERIAL_CRAFT:/);
  const inventoryOnly=create('인벤창 개선');
  assert.match(inventoryOnly,/INVENTORY_WINDOW_CRAFT:/);
  assert.match(inventoryOnly,/UI_LAYOUT_CRAFT:/);
  assert.doesNotMatch(inventoryOnly,/WORLD_SCENE_CRAFT:/);
  assert.doesNotMatch(inventoryOnly,/ICON_ART_CRAFT:/);
  const worldOnly=create('월드 지형 배경 개선');
  assert.match(worldOnly,/WORLD_SCENE_CRAFT:/);
  assert.doesNotMatch(worldOnly,/INVENTORY_WINDOW_CRAFT:/);
  const iconOnly=create('아이콘 디자인 강화');
  assert.match(iconOnly,/ICON_ART_CRAFT:/);
  assert.doesNotMatch(iconOnly,/INVENTORY_WINDOW_CRAFT:/);
  assert.doesNotMatch(iconOnly,/WORLD_SCENE_CRAFT:/);
  assert.doesNotMatch(create('UI 인벤창 아이콘 월드','web'),/\[ROBLOX SOURCE-GROUNDED UI ICON INVENTORY WORLD CRAFT\]/);
  assert.doesNotMatch(create('UI 인벤창 아이콘 월드','unity'),/\[ROBLOX SOURCE-GROUNDED UI ICON INVENTORY WORLD CRAFT\]/);
  assert.doesNotMatch(create('서버 저장 안정화'),/\[ROBLOX SOURCE-GROUNDED UI ICON INVENTORY WORLD CRAFT\]/);
  const readOnly=create('인벤창 월드 제작','roblox',{files:[{path:'server/Private.server.luau',content:'local world=workspace',editable:false}]});
  assert.match(readOnly,/uiOwners=UNRESOLVED; worldOwners=UNRESOLVED/);
  assert.doesNotMatch(readOnly,/worldOwners=server\/Private/);
});


test('Vibe5.9 offline cross-function round exit lifecycle synthesizes atomic server and client gameplay edits',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-round-graph-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
  const serverFile='server/Game.server.luau',clientFile='client/Game.client.luau';
  const server=[
    'local function syncObjectiveProgress()',
    ' if done==total then',
    '  if d.Name=="EmergencyGate"then d.CanCollide=false end',
    '  if d.Name=="EscapePrompt"then d.Enabled=true end',
    ' end',
    'end',
    'local function addObjectiveStation(f,name,pos,index)',
    ' local prompt=Instance.new("ProximityPrompt")',
    ' prompt.Name="EnergyPrompt"',
    ' prompt.Triggered:Connect(function(p)',
    '   base:SetAttribute("ObjectiveRound",objectiveState.round)',
    '   objectiveState.done=math.min(math.max(1,tonumber(objectiveState.total)or tonumber(C.ObjectiveCount)or 4),objectiveState.done+1)',
    '   screen.Color=Color3.fromRGB(96,231,166)',
    '   syncObjectiveProgress()',
    ' end)',
    'end',
    'local function addEscapeGate(f,mapId,pos)',
    ' local prompt=Instance.new("ProximityPrompt");prompt.Name="EscapePrompt"',
    'end',
    'local function startRound()',
    ' if existing and workspace:GetAttribute("MapReady")==true and workspace:GetAttribute("CurrentMapId")==map.Id then arena=existing else arena=ensureArena(map)end',
    ' objectiveState.round+=1;objectiveState.done=0;objectiveState.total=C.ObjectiveCount',
    ' escapedPlayers={};workspace:SetAttribute("EscapeUnlocked",false);workspace:SetAttribute("SurvivorEscapeTriggered",false)',
    ' local survivorOrder=Room.shuffledSpawns(survivorSpawns)',
    'end',
    ''
  ].join('\n');
  const client=[
    'local function render()',
    ' local objectivesDone=tonumber(p:GetAttribute("ObjectivesDone"))or 0',
    ' local objectivesTotal=math.max(1,tonumber(p:GetAttribute("ObjectivesTotal"))or tonumber(C.ObjectiveCount)or 4)',
    ' if role=="MONSTER"then',
    '  objectiveLine.Text="인간을 찾아 감염"',
    ' elseif role=="SURVIVOR"then',
    '  objectiveLine.Text=string.format("단말 %d/%d · 정화 후 탈출",objectivesDone,objectivesTotal)',
    '  skillGuideLine.Text=currentHumanAbilityName()',
    ' end',
    ' local resultCode=round:match("^RESULT_(.+)$")',
    'end',
    ''
  ].join('\n');
  const save=(file,source)=>fs.writeFileSync(path.join(root,file),source);
  save(serverFile,server);save(clientFile,client);
  const options={order:{target:'roblox',goal:'같은 맵 연속 라운드 단말 목표와 비상구 탈출 초기화 구현'},
    sourceRoot:root,responsibleFiles:[serverFile,clientFile]};
  const candidate=deterministicRobloxNativeRepairCandidate(options);
  assert.ok(candidate,'engine must synthesize real source edits from existing code');
  assert.equal(candidate.deterministicRobloxNativeRepair,'CROSS_FUNCTION_ROUND_EXIT_LIFECYCLE');
  assert.equal(candidate.edits.length,3);
  assert.equal(candidate.semanticGrounding.modelUsed,false);
  assert.deepEqual(candidate.readDependencies,[serverFile,clientFile]);
  assert.equal(candidate.edits.filter(row=>row.path===serverFile).length,2);
  assert.equal(candidate.edits.filter(row=>row.path===clientFile).length,1);
  assert.match(candidate.edits[0].replace,/object.Name=="EscapePrompt"then object.Enabled=false/);
  assert.match(candidate.edits[1].replace,/prompt.ActionText="충전"/);
  assert.match(candidate.edits[2].replace,/탈출구 개방/);
  assert.equal(fs.readFileSync(path.join(root,serverFile),'utf8'),server);
  assert.equal(fs.readFileSync(path.join(root,clientFile),'utf8'),client);
  const modified=new Map([[serverFile,server],[clientFile,client]]);
  for(const edit of candidate.edits){
    const before=modified.get(edit.path);
    assert.equal(before.split(edit.find).length,2);
    modified.set(edit.path,before.replace(edit.find,edit.replace));
  }
  for(const [file,text] of modified)save(file,text);
  assert.equal(deterministicRobloxNativeRepairCandidate(options),null,'replay must not reapply the round repair');
  save(serverFile,server);save(clientFile,client);
  assert.equal(deterministicRobloxNativeRepairCandidate({...options,responsibleFiles:[serverFile]}),null,
    'cross-file logic must not silently omit the actual HUD update');
  save(serverFile,server+'\n'+server.split('\n').find(line=>line.includes('escapedPlayers={};workspace:SetAttribute("EscapeUnlocked"')));
  assert.equal(deterministicRobloxNativeRepairCandidate(options),null,
    'ambiguous or duplicate server lifecycle must not authorize synthesis');
  save(serverFile,server);
  assert.equal(deterministicRobloxNativeRepairCandidate({...options,order:{target:'roblox',goal:'단순 그래픽 아이콘 추가'}}),null,
    'unrelated work orders cannot trigger game-state changes');
  const selected=deterministicRobloxNativeRepairCandidate({...options,candidateValidator:()=>({pass:true})});
  assert.equal(selected.candidateValidation.pass,true);
  assert.equal(selected.deterministicSelection.status,'CANDIDATE_VALIDATED');
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({...options,candidateValidator:()=>({pass:false})}),
    /ROBLOX_NO_MODEL_CANDIDATES_REJECTED/,
    'core validation rejection must block every candidate and source write');
});


test('Vibe5.9 offline complex intent composes unrelated gameplay repairs and falls back on validation rejection',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-compound-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 fs.mkdirSync(path.join(root,'client'));
 const files=['client/First.client.luau','client/Second.client.luau'];
 const before=[
  'local one = Instance.new("TextButton")\none.MouseButton1Click:Connect(function() print("first") end)',
  'local two = Instance.new("TextButton")\ntwo.MouseButton1Click:Connect(function() print("second") end)'
 ];
 for(let i=0;i<files.length;i++)fs.writeFileSync(path.join(root,files[i]),before[i]);
 const args={order:{target:'roblox',goal:'복잡한 복합 모바일 버튼 조작 연결'},sourceRoot:root,
  sourceRootRelative:'roblox-games/test',responsibleFiles:files};
 const raw=deterministicRobloxNativeRepairCandidate(args);
 assert.ok(raw);
 assert.equal(raw.deterministicRobloxNativeRepair,'COMPOSED_SOURCE_GRAPH');
 assert.equal(raw.edits.length,2);
 assert.deepEqual(raw.semanticGrounding.recipes,['GUI_BUTTON_NATIVE_ACTIVATED','GUI_BUTTON_NATIVE_ACTIVATED']);
 assert.deepEqual(raw.readDependencies,files);
 assert.ok(raw.edits.every(row=>row.replace.includes('.Activated:Connect(')));
 for(let i=0;i<files.length;i++)assert.equal(fs.readFileSync(path.join(root,files[i]),'utf8'),before[i],
  'native source worker returns a candidate but never edits original files here');
 const tried=[];
 const fallback=deterministicRobloxNativeRepairCandidate({...args,candidateValidator:candidate=>{
  tried.push(candidate.edits.length);
  if(candidate.edits.length>1)throw Error('TEST_COMPOSITE_CAUSAL_REJECTION');
  return{pass:true};
 }});
 assert.deepEqual(tried,[2,1]);
 assert.equal(fallback.deterministicRobloxNativeRepair,'GUI_BUTTON_NATIVE_ACTIVATED');
 assert.deepEqual(fallback.deterministicSelection.attempts.map(x=>x.status),['REJECTED','VALIDATED']);
 const selected=deterministicRobloxNativeRepairCandidate({...args,candidateValidator:()=>({pass:true})});
 assert.equal(selected.deterministicRobloxNativeRepair,'COMPOSED_SOURCE_GRAPH');
 assert.equal(selected.candidateValidation.pass,true);
 assert.equal(deterministicRobloxNativeRepairCandidate({...args,responsibleFiles:[files[0]]}).deterministicRobloxNativeRepair,
  'GUI_BUTTON_NATIVE_ACTIVATED','single file scope must not reach another file');
 for(const edit of raw.edits){
  const location=path.join(root,edit.path);
  const text=fs.readFileSync(location,'utf8');
  assert.equal(text.split(edit.find).length,2);
  fs.writeFileSync(location,text.replace(edit.find,edit.replace));
 }
 assert.equal(deterministicRobloxNativeRepairCandidate(args),null,'second pass has no speculative changes');
});


test('offline native composition rewrites two distinct original functions atomically',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-native-multifunction-'));
 t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 fs.mkdirSync(path.join(root,'client'));
 const file='client/Main.client.luau';
 const original=[
  'local function updateA()',
  ' local a=Instance.new("TextButton")',
  ' a.MouseButton1Click:Connect(function() print("a") end)',
  'end',
  'local function updateB()',
  ' local b=Instance.new("TextButton")',
  ' b.MouseButton1Click:Connect(function() print("b") end)',
  'end',''].join('\n');
 fs.writeFileSync(path.join(root,file),original);
 const order={target:'roblox',goal:'복합 모바일 함수 원본 연쇄 수정'};
 const opts={order,sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>({pass:true})};
 const result=deterministicRobloxNativeRepairCandidate(opts);
 assert.equal(result.deterministicRobloxNativeRepair,'MULTI_FUNCTION_REWRITE');
 assert.equal(result.edits.length,2);
 assert.deepEqual(result.semanticGrounding.sourceFunctions,['updateA','updateB']);
 assert.equal(result.semanticGrounding.functionCount,2);
 assert.ok(result.edits.every(x=>x.find.startsWith('local function ')&&x.replace.includes('.Activated:Connect(')));
 assert.equal(result.deterministicSelection.status,'CANDIDATE_VALIDATED');
 assert.equal(fs.readFileSync(path.join(root,file),'utf8'),original);
 const fallback=deterministicRobloxNativeRepairCandidate({...opts,
  candidateValidator:candidate=>{if(candidate.edits.length===2)throw Error('REJECTED_COMPOSITE');return{pass:true}}});
 assert.equal(fallback.deterministicRobloxNativeRepair,'GUI_BUTTON_NATIVE_ACTIVATED');
 assert.ok(fallback.deterministicSelection.attempts.some(x=>x.status==='REJECTED'));
});

test('Vibe5.9 canonical game worker is offline-only and rejects ungrounded source generation',()=>{
 const workflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
 const worker=workflow.slice(workflow.indexOf('  worker:\n'),workflow.indexOf('  fan_in:\n'));
 assert.ok(worker.length>1000,'original worker and fan-in path must remain in place');
 assert.match(worker,/VIBE2_V4_OFFLINE_ONLY: 'true'/);
 assert.match(worker,/VIBE2_ROBLOX_NO_MODEL_ONLY: 'true'/);
 assert.match(worker,/VIBE2_V4_NO_EXTERNAL_API: 'true'/);
 assert.match(worker,/tools\/vibe2-source-worker\.mjs/);
 const source=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
 assert.match(source,/if\(!generated&&clean\(process\.env\.VIBE2_V4_OFFLINE_ONLY\)/);
 assert.match(source,/VIBE4_OFFLINE_PATTERN_UNAVAILABLE/);
 assert.match(source,/ROBLOX_NO_MODEL_SOURCE_REPAIR_UNAVAILABLE/);
 assert.match(source,/CROSS_FUNCTION_ROUND_EXIT_LIFECYCLE/);
 assert.match(source,/COMPOSED_SOURCE_GRAPH/);
 assert.match(source,/applyExactEdits\(sourceRoot,candidate\.edits,\{dryRun:true\}\)/);
 assert.match(source,/candidateValidation=candidateValidator\(candidate\)/);
});


test('Vibe5.9 offline source coding never calls external or localhost AI after synthesis failure',async()=>{
 const keys=['VIBE2_V4_OFFLINE_ONLY','VIBE2_ROBLOX_NO_MODEL_ONLY','VIBE2_GAME_SOURCE_PROVIDER'];
 const old=Object.fromEntries(keys.map(k=>[k,process.env[k]]));
 try{
  process.env.VIBE2_V4_OFFLINE_ONLY='true';
  process.env.VIBE2_ROBLOX_NO_MODEL_ONLY='true';
  for(const provider of ['GEMINI_API','LOCAL_OLLAMA']){
   process.env.VIBE2_GAME_SOURCE_PROVIDER=provider;
   await assert.rejects(()=>requestLocalModel('do not call the model',{model:'offline-only'}),
     /VIBE59_OFFLINE_SOURCE_MODEL_CALL_FORBIDDEN/);
  }
 }finally{
  for(const key of keys){
   if(old[key]===undefined)delete process.env[key];
   else process.env[key]=old[key];
  }
 }
});

test('real Studio MCP failure is routed into native source repair before generic Vibe5.9 codegen',()=>{
  const failure={
    authority:'roblox-official-studio-mcp-product-quality-failure',
    workflowRunId:40901857206,
    sourceRevision:'93f4a1a30a5b3965ee937aa0bffcdc739bae0795',
    artifactIdentity:'sha256:add4fabcf0306020d5cd4539032b6ca2a0cf395d5d3fc999e3d47cbd75d938c8',
    repairSurfaces:['MOBILE_UI'],
    qualityFailureDetails:[{id:'adaptive-ui-commercial-quality',repairSurface:'MOBILE_UI',
      observed:{overlapPairs:8,largeBlockingOverlayCount:0}}]
  };
  const request={target:'roblox',goal:'repair proven Studio UI overlap',
    selectedTask:{buildUpDirective:{playtestRuntimeFindings:{studioQualityFailure:failure}}}};
  const files=['client/Game.client.luau','shared/RobloxCommonUI.luau'];
  assert.equal(prioritizeVerifiedStudioNativeRepair({order:request,responsibleFiles:files}),true);
  const engine=fs.readFileSync(path.join(process.cwd(),'tools/vibe2-source-worker.mjs'),'utf8');
  const native=engine.indexOf('if(nativeStudioFirst)tryNativeCandidate();');
  const general=engine.indexOf('const v59=createVibe59CodeCandidates(');
  assert.ok(native>0&&general>native,'real Studio failure repair must precede generic Vibe5.9 candidate');
  for(const [label,change] of [
    ['unverified authority',{authority:'unverified'}],
    ['no source identity',{sourceRevision:''}],
    ['no artifact identity',{artifactIdentity:''}],
    ['no replay authority',{workflowRunId:0}],
    ['not overlapping',{qualityFailureDetails:[{id:'adaptive-ui-commercial-quality',
      repairSurface:'MOBILE_UI',observed:{overlapPairs:0,largeBlockingOverlayCount:0}}]}],
    ['blocking overlay unknown',{qualityFailureDetails:[{id:'adaptive-ui-commercial-quality',
      repairSurface:'MOBILE_UI',observed:{overlapPairs:8,largeBlockingOverlayCount:1}}]}]
  ]){
    const altered={...request,selectedTask:{buildUpDirective:{playtestRuntimeFindings:{
      studioQualityFailure:{...failure,...change}}}}};
    assert.equal(prioritizeVerifiedStudioNativeRepair({order:altered,responsibleFiles:files}),false,label);
  }
  assert.equal(prioritizeVerifiedStudioNativeRepair({order:request,responsibleFiles:['client/Game.client.luau']}),false,
    'unrelated edits must not preempt the source-bound repair');
  assert.equal(prioritizeVerifiedStudioNativeRepair({order:{...request,target:'web'},responsibleFiles:files}),false);
});

test('Vibe offline generator makes a genuine native UI patch from current Studio MCP overlap without authoring game source directly',()=>{
  const root=path.join(process.cwd(),'roblox-games/fantasy-survival');
  const rel='shared/RobloxCommonUI.luau';
  const original=fs.readFileSync(path.join(root,rel),'utf8');
  const officialFailure={authority:'roblox-official-studio-mcp-product-quality-failure',
    workflowRunId:40901857206,repairSurfaces:['MOBILE_UI'],
    // The canonical planner may retain the specific failure in detail ids only.
    qualityFailureDetails:[{id:'adaptive-ui-commercial-quality',repairSurface:'MOBILE_UI',
      observed:JSON.stringify({overlapPairs:8,largeBlockingOverlayCount:0})}]};
  const order={target:'roblox',goal:'actual Studio UI repair of overlapping HUD and mobile menu',
    selectedTask:{buildUpDirective:{playtestRuntimeFindings:{studioQualityFailure:officialFailure}}}};
  const generate=(request)=>deterministicRobloxNativeRepairCandidate({
    order:request,sourceRoot:root,responsibleFiles:[rel],sourceRootRelative:'roblox-games/fantasy-survival'
  });
  const candidate=generate(order);
  assert.ok(candidate,'Vibe must emit an actual source patch candidate from its existing native writer');
  assert.equal(candidate.deterministicRobloxNativeRepair,'ORIGINAL_FUNCTION_REWRITE');
  assert.equal(candidate.edits.length,1);
  assert.equal(candidate.semanticGrounding.exactFunctionRewrite,true);
  assert.equal(candidate.semanticGrounding.originalEditCount,2);
  assert.equal(candidate.semanticGrounding.originalRecipe,'STUDIO_MCP_MODAL_BACKDROP_INPUT_SEPARATION');
  const validated=deterministicRobloxNativeRepairCandidate({
    order,sourceRoot:root,responsibleFiles:[rel],sourceRootRelative:'roblox-games/fantasy-survival',
    candidateValidator:()=>({pass:true})
  });
  assert.equal(validated.deterministicSelection.status,'CANDIDATE_VALIDATED');
  assert.equal(validated.causalReview.pass,true);
  assert.deepEqual(validated.causalReview.expectations.map(row=>[row.system,row.sourceEffectObserved]),
    [['INPUT_BUTTON',true]]);
  assert.equal(validated.causalReview.actualRuntimeVerified,false);
  assert.equal(candidate.semanticGrounding.sourceFunction,'RobloxCommonUI.AdaptActionMenu');
  assert.equal(candidate.semanticGrounding.responsibleFunction,'RobloxCommonUI.AdaptActionMenu');
  const menuStart=original.indexOf('function RobloxCommonUI.AdaptActionMenu(');
  const menuEnd=original.indexOf('return {isOpen=function()return opened end',menuStart);
  assert.ok(menuStart>=0&&menuEnd>menuStart);
  for(const edit of candidate.edits){
    const at=original.indexOf(edit.find);
    assert.ok(at>=menuStart&&at<menuEnd,'Studio repair must edit exactly its original UI function');
  }
  let next=original;
  for(const edit of candidate.edits){
    assert.equal(edit.path,rel);
    assert.equal(next.split(edit.find).length,2,'original Luau edit anchor must exist exactly once');
    next=next.replace(edit.find,edit.replace);
  }
  assert.match(next,/local shade=Instance\.new\("Frame"\);shade\.Name="ActionMenuShade"/);
  assert.match(next,/OutsideActionsMenuClose/);
  assert.match(next,/UserInputService"\)\.InputBegan:Connect/);
  assert.match(next,/outsideInput:Disconnect\(\)/);
  assert.ok(!next.includes('shade.Activated:Connect(function()setOpen(false)end)'));
  assert.equal(fs.readFileSync(path.join(root,rel),'utf8'),original,'only existing worker candidates may alter source');
  assert.equal(generate({...order,selectedTask:{buildUpDirective:{playtestRuntimeFindings:{studioQualityFailure:{
    ...officialFailure,qualityFailureDetails:[{repairSurface:'MOBILE_UI',observed:{overlapPairs:0,largeBlockingOverlayCount:0}}]
  }}}}}),null,'no Studio overlap means no speculative menu change');
  assert.equal(generate({...order,selectedTask:{buildUpDirective:{playtestRuntimeFindings:{studioQualityFailure:{
    ...officialFailure,authority:'unverified-label'
  }}}}}),null,'unverified observations cannot generate a native repair');
});

test('no-model DOM causal correction retains the original callback and is idempotent',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/demo');
  const html='<html><body><button id="play" data-gameplay-action="startGame">Play</button><script src="app.js"></script></body></html>';
  const original="document.getElementById('missing').addEventListener('click',startGame);\nfunction startGame(){ globalThis.played=(globalThis.played||0)+1; }";
  write(path.join(root,'index.html'),html);write(path.join(root,'app.js'),original);
  const match=diagnoseGame(root).issues.find(row=>row.type==='DOM_EVENT_TARGET_MISMATCH');
  assert.ok(match);
  const exploration={editContract:{causalReplay:{required:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
    diagnosticType:match.type,diagnosticFile:match.file,diagnosticLine:match.line,diagnosticNeedle:match.needle}}};
  const candidate=deterministicDiagnosticCandidate({exploration,sourceRoot:root,responsibleFiles:['app.js','index.html']});
  assert.ok(candidate);
  assert.equal(candidate.edits.length,1);
  const updated=original.replace(candidate.edits[0].find,candidate.edits[0].replace);
  assert.match(updated,/getElementById\('play'\)\.addEventListener\('click',startGame\)/);
  assert.doesNotMatch(updated,/\?\.addEventListener/);
  assert.equal(evaluateDiagnosticPostcondition({candidate,exploration}).pass,true);
  const listeners=[],context={globalThis:{},document:{getElementById:id=>id==='play'?{
    addEventListener:(event,callback)=>listeners.push({event,callback})}:null}};
  runInNewContext(updated,context);
  assert.equal(listeners.length,1);
  listeners[0].callback();
  assert.equal(context.globalThis.played,1);
  assert.equal(fs.readFileSync(path.join(root,'app.js'),'utf8'),original);
  write(path.join(root,'app.js'),updated);
  assert.equal(diagnoseGame(root).issues.some(row=>row.type==='DOM_EVENT_TARGET_MISMATCH'),false);
  assert.equal(deterministicDiagnosticCandidate({exploration,sourceRoot:root,responsibleFiles:['app.js','index.html']}),null);
});


// [복합 함수 분해] 실제 소스 함수와 목표 이름을 교차 대조해 무관한 변경을 배제한다.
test('complex native request composes only named responsible functions and ranks coverage over unrelated smaller edits',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-complex-function-targets-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const paths=['client/A.client.luau','client/B.client.luau','client/Noise.client.luau'];
  const body=name=>[
    'local function '+name+'()',
    ' local button = Instance.new("TextButton")',
    ' button.MouseButton1Click:Connect(function() print("'+name+'") end)',
    'end',''
  ].join('\n');
  const originals=[body('startQuest'),body('finishQuest'),body('unrelated')];
  for(let i=0;i<paths.length;i++)fs.writeFileSync(path.join(root,paths[i]),originals[i]);
  const args={order:{target:'roblox',goal:'복잡한 모바일 버튼 작업: startQuest 그리고 finishQuest 함수만 직접 수정'},
    sourceRoot:root,responsibleFiles:paths};
  const observed=[];
  const chosen=deterministicRobloxNativeRepairCandidate({...args,candidateValidator:candidate=>{
    observed.push(candidate.edits.map(row=>row.path));return{pass:true};
  }});
  assert.ok(chosen);
  assert.deepEqual(chosen.deterministicSelection.requestedFunctions,['finishQuest','startQuest']);
  assert.equal(chosen.deterministicSelection.selectedComparison.functionCoverage,2);
  assert.equal(chosen.deterministicSelection.scopeComplete,true);
  assert.equal(chosen.edits.length,2);
  assert.deepEqual(new Set(chosen.edits.map(row=>row.path)),new Set(paths.slice(0,2)));
  assert.ok(chosen.edits.every(row=>row.replace.includes('.Activated:Connect(')));
  assert.ok(chosen.semanticGrounding.sourceFunctions?.length===2||
    chosen.semanticGrounding.sourceFunctionUnits?.length===2);
  assert.deepEqual(observed[0].sort(),paths.slice(0,2).sort());
  for(let i=0;i<paths.length;i++)assert.equal(fs.readFileSync(path.join(root,paths[i]),'utf8'),originals[i]);
});

test('complex native source candidate records incomplete named function coverage without false completion',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-complex-unresolved-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const file='client/Main.client.luau';
  const original=[
    'local function startQuest()',
    ' local button = Instance.new("TextButton")',
    ' button.MouseButton1Click:Connect(function() end)',
    'end',
    'local function finishQuest()',
    ' return 42',
    'end',''
  ].join('\n');
  fs.writeFileSync(path.join(root,file),original);
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({order:{target:'roblox',goal:'복합 모바일 startQuest finishQuest 함수 수정'},
    sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>({pass:true})}),error=>{
      assert.equal(error.vibe2DeterministicSelection.status,'ALL_CANDIDATES_REJECTED');
      assert.deepEqual(error.vibe2DeterministicSelection.requestedFunctions,['finishQuest','startQuest']);
      assert.ok(error.vibe2DeterministicSelection.attempts.every(row=>
        row.status==='REJECTED'&&row.reasonCode==='DETERMINISTIC_FUNCTION_COVERAGE_INCOMPLETE'));
      assert.deepEqual(error.vibe2DeterministicSelection.attempts[0].comparison.uncoveredFunctions,['finishQuest']);
      return true;
    });
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),original);
});


// [기능 단위 복합 설계] 자연어에 함수명이 없어도 실제 버튼·카메라 책임 후보를 분리하여 조합한다.
test('complex source worker combines button and camera responsibilities without repeating one system',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-repair-systems-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const paths=['client/InputA.client.luau','client/InputB.client.luau','client/Camera.client.luau'];
  const before=[
    'local first=Instance.new("TextButton")\nfirst.MouseButton1Click:Connect(function() end)',
    'local second=Instance.new("TextButton")\nsecond.MouseButton1Click:Connect(function() end)',
    'local currentCamera = workspace.CurrentCamera'
  ];
  for(let i=0;i<paths.length;i++)fs.writeFileSync(path.join(root,paths[i]),before[i]);
  const opts={order:{target:'roblox',goal:'복합 버튼 카메라 동시에 복구'},
    sourceRoot:root,responsibleFiles:paths,candidateValidator:()=>({pass:true})};
  const selected=deterministicRobloxNativeRepairCandidate(opts);
  assert.equal(selected.deterministicRobloxNativeRepair,'COMPOSED_SOURCE_GRAPH');
  assert.deepEqual(selected.deterministicSelection.requestedRepairSystems,['INPUT_BUTTON','CAMERA']);
  assert.equal(selected.deterministicSelection.selectedComparison.repairSystemCoverage,2);
  assert.deepEqual(selected.deterministicSelection.selectedComparison.missingRepairSystems,[]);
  assert.equal(selected.deterministicSelection.scopeComplete,true);
  assert.equal(selected.edits.length,2);
  assert.ok(selected.edits.some(edit=>edit.path===paths[2]));
  assert.equal(selected.edits.filter(edit=>edit.path!==paths[2]).length,1);
  assert.ok(selected.semanticGrounding.sourceFunctionUnits?.length===2);
  for(let i=0;i<paths.length;i++)assert.equal(fs.readFileSync(path.join(root,paths[i]),'utf8'),before[i]);
});

test('complex native repair refuses incomplete requested systems with exact missing evidence',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-repair-systems-incomplete-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const file='client/Main.client.luau';
  const before='local btn=Instance.new("TextButton")\nbtn.MouseButton1Click:Connect(function() end)';
  fs.writeFileSync(path.join(root,file),before);
  assert.throws(()=>deterministicRobloxNativeRepairCandidate({
    order:{target:'roblox',goal:'복합 버튼 카메라 동시에 복구'},
    sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>({pass:true})
  }),error=>{
    assert.equal(error.vibe2DeterministicSelection.status,'ALL_CANDIDATES_REJECTED');
    assert.ok(error.vibe2DeterministicSelection.attempts.every(row=>
      row.reasonCode==='DETERMINISTIC_REPAIR_SYSTEM_COVERAGE_INCOMPLETE'));
    assert.deepEqual(error.vibe2DeterministicSelection.attempts[0].comparison.missingRepairSystems,['CAMERA']);
    return true;
  });
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),before);
});


// [Vibe5.9 인과 비교] 선언된 수리 레시피가 실제 소스 변화로 뒷받침되는지 확인한다.
test('native candidate critic records actual button transition without claiming Studio runtime success',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-causal-button-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const file='client/Input.client.luau';
  const original='local button=Instance.new("TextButton")\nbutton.MouseButton1Click:Connect(function() end)\n';
  fs.writeFileSync(path.join(root,file),original);
  const candidate=deterministicRobloxNativeRepairCandidate({
    order:{target:'roblox',goal:'모바일 버튼 조작 복구'},
    sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>({pass:true})
  });
  assert.equal(candidate.deterministicRobloxNativeRepair,'GUI_BUTTON_NATIVE_ACTIVATED');
  assert.equal(candidate.causalReview.pass,true);
  assert.equal(candidate.causalReview.observation,'STATIC_SOURCE_ONLY');
  assert.deepEqual(candidate.causalReview.expectations.map(row=>[row.system,row.sourceEffectObserved]),
    [['INPUT_BUTTON',true]]);
  assert.equal(candidate.causalReview.actualRuntimeVerified,false);
  assert.equal(candidate.causalReview.canonicalQaStillRequired,true);
  assert.equal(candidate.deterministicSelection.selectedCausalReview.pass,true);
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),original);
});

test('native composed critic verifies camera lifecycle and input effects as separate predictions',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-causal-composed-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const button='client/Input.client.luau',camera='client/Camera.client.luau';
  const orig=[
    'local btn=Instance.new("TextButton")\nbtn.MouseButton1Click:Connect(function() end)\n',
    'local currentCamera = workspace.CurrentCamera\n'
  ];
  fs.writeFileSync(path.join(root,button),orig[0]);
  fs.writeFileSync(path.join(root,camera),orig[1]);
  const candidate=deterministicRobloxNativeRepairCandidate({
    order:{target:'roblox',goal:'복합 버튼 카메라 동시에 복구'},
    sourceRoot:root,responsibleFiles:[button,camera],candidateValidator:()=>({pass:true})
  });
  assert.equal(candidate.deterministicRobloxNativeRepair,'COMPOSED_SOURCE_GRAPH');
  assert.equal(candidate.causalReview.pass,true);
  assert.deepEqual(candidate.causalReview.expectations.map(row=>[row.system,row.sourceEffectObserved]),
    [['CAMERA',true],['INPUT_BUTTON',true]]);
  assert.deepEqual(candidate.causalReview.changedFiles.sort(),[button,camera].sort());
  assert.equal(candidate.causalReview.negativeEffectsNotProven.includes('SAVE_LOAD_UNCHANGED_AT_RUNTIME'),true);
  assert.equal(candidate.deterministicSelection.scopeComplete,true);
  for(const [index,file] of [button,camera].entries())assert.equal(fs.readFileSync(path.join(root,file),'utf8'),orig[index]);
});


test('causal critic preserves original ContextActionService callback when native touch is enabled',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-touch-causal-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const file='client/Actions.client.luau';
  const original=[
    'local ContextActionService = game:GetService("ContextActionService")',
    'local function onJump(action,state,input)',
    ' return Enum.ContextActionResult.Pass',
    'end',
    'ContextActionService:BindAction("Jump",onJump,false,Enum.KeyCode.Space)',''
  ].join('\n');
  fs.writeFileSync(path.join(root,file),original);
  const candidate=deterministicRobloxNativeRepairCandidate({
    order:{target:'roblox',goal:'모바일 터치 버튼 조작 연결'},
    sourceRoot:root,responsibleFiles:[file],candidateValidator:()=>({pass:true})
  });
  assert.equal(candidate.deterministicRobloxNativeRepair,'EXISTING_ACTION_NATIVE_TOUCH_BUTTONS');
  assert.equal(candidate.causalReview.pass,true);
  assert.deepEqual(candidate.causalReview.expectations.map(row=>[row.system,row.sourceEffectObserved]),
    [['INPUT_BUTTON',true]]);
  assert.equal(candidate.edits[0].replace,'ContextActionService:BindAction("Jump",onJump, true,Enum.KeyCode.Space)');
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),original);
});


// [실패 기반 자기 교정] 첫 후보의 실제 검증 실패 이후 같은 파일의 또다른 수정이 아닌
// 독립 책임 파일의 다른 가설을 우선 선택한다. 전체 소스는 쓰지 않는다.
test('Vibe5.9 causal replanner changes source owner after a verified candidate rejection',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-causal-replan-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const first='client/First.client.luau',second='client/Second.client.luau';
  const originalFirst=[
    'local function attack()',
    ' local score=1',
    'end',
    'local attackButton=Instance.new("TextButton")',
    'attackButton.Parent = hud',
    'local action=Instance.new("TextButton")',
    'action.MouseButton1Click:Connect(function() end)',''
  ].join('\n');
  const longName='other'+'X'.repeat(130);
  const originalSecond='local '+longName+'=Instance.new("TextButton")\n'
    +longName+'.MouseButton1Click:Connect(function() end)\n';
  fs.writeFileSync(path.join(root,first),originalFirst);
  fs.writeFileSync(path.join(root,second),originalSecond);
  const opts={order:{target:'roblox',goal:'모바일 버튼 복구'},
    sourceRoot:root,responsibleFiles:[first,second]};
  const seen=[];
  const candidate=deterministicRobloxNativeRepairCandidate({...opts,candidateValidator:c=>{
    const file=c.edits[0].path;
    seen.push(file);
    if(file===first)throw new Error('NATIVE_REPRODUCED_INPUT_FAILURE');
    return{pass:true,runtimeVerified:false};
  }});
  assert.deepEqual(seen,[first,second]);
  assert.equal(candidate.deterministicSelection.attempts.length,2);
  assert.equal(candidate.deterministicSelection.replans.length,1);
  const replan=candidate.deterministicSelection.replans[0];
  assert.equal(replan.observedFailureCode,'NATIVE_REPRODUCED_INPUT_FAILURE');
  assert.equal(replan.observedStage,'CANONICAL_CANDIDATE_VALIDATOR_REJECTED');
  assert.equal(replan.changedStrategy,'ALTERNATIVE_SOURCE_OWNER');
  assert.deepEqual(replan.nextResponsibleFiles,[second]);
  assert.equal(replan.qaRequired,true);
  assert.equal(candidate.deterministicSelection.hypotheses.filter(h=>h.status==='STATIC_AND_CANDIDATE_VALIDATED').length,1);
  assert.equal(candidate.deterministicSelection.runtimeVerified,false);
  assert.equal(fs.readFileSync(path.join(root,first),'utf8'),originalFirst);
  assert.equal(fs.readFileSync(path.join(root,second),'utf8'),originalSecond);
});

test('Vibe5.9 hypotheses stay unverified without a canonical validator or runtime replay',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-causal-unknown-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'client'),{recursive:true});
  const file='client/Input.client.luau';
  fs.writeFileSync(path.join(root,file),
    'local btn=Instance.new("TextButton")\nbtn.MouseButton1Click:Connect(function() end)');
  const candidate=deterministicRobloxNativeRepairCandidate({
    order:{target:'roblox',goal:'모바일 버튼 복구'},sourceRoot:root,responsibleFiles:[file]});
  assert.equal(candidate.deterministicSelection.status,'SOURCE_GROUNDED_UNVALIDATED');
  assert.ok(candidate.deterministicSelection.hypotheses.length>=1);
  assert.ok(candidate.deterministicSelection.hypotheses.every(h=>h.status==='UNTESTED'));
  assert.equal(candidate.deterministicSelection.replans.length,0);
  assert.equal(candidate.causalReview.actualRuntimeVerified,false);
});


// [회귀] 후보 검증 중 원본 변경이 감지되면 검증기 결과와 무관하게 즉시 중단한다.
// 같은 스냅샷에서 다른 파일 후보를 시도하면 새로운 변경을 잘못 덮을 수 있다.
test('Vibe5.9 blocks stale source revisions after candidate validation',t=>{
  for(const mode of ['pass','reject','throw']){
    const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-source-drift-'));
    t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
    fs.mkdirSync(path.join(root,'client'),{recursive:true});
    const first='client/First.client.luau',second='client/Second.client.luau';
    const firstSource=[
      'local function attack()',
      ' local score=1',
      'end',
      'local attackButton=Instance.new("TextButton")',
      'attackButton.Parent = hud',
      'local action=Instance.new("TextButton")',
      'action.MouseButton1Click:Connect(function() end)',''
    ].join('\n');
    const other='other'+'X'.repeat(130);
    fs.writeFileSync(path.join(root,first),firstSource);
    fs.writeFileSync(path.join(root,second),
      'local '+other+'=Instance.new("TextButton")\n'
      +other+'.MouseButton1Click:Connect(function() end)\n');
    const attempted=[];
    assert.throws(()=>deterministicRobloxNativeRepairCandidate({
      order:{target:'roblox',goal:'모바일 버튼 복구'},
      sourceRoot:root,responsibleFiles:[first,second],
      candidateValidator:c=>{
        attempted.push(c.edits[0].path);
        fs.appendFileSync(path.join(root,first),'-- external source revision\n');
        if(mode==='throw')throw new Error('NATIVE_REPRODUCED_INPUT_FAILURE');
        return {pass:mode==='pass',runtimeVerified:false};
      }
    }),error=>{
      assert.equal(error.message,'DETERMINISTIC_SOURCE_REVISION_CHANGED');
      assert.equal(error.vibe2DeterministicSelection?.status,'SOURCE_REVISION_CHANGED');
      assert.equal(error.vibe2DeterministicSelection?.replans?.length,0);
      assert.equal(error.vibe2DeterministicSelection?.attempts?.length,1);
      assert.equal(error.vibe2DeterministicSelection?.attempts?.[0]?.reasonCode,
        'DETERMINISTIC_SOURCE_REVISION_CHANGED');
      return true;
    });
    assert.deepEqual(attempted,[first],mode+' must not continue with a stale candidate');
  }
});


// [인과 피드백 회귀] 정식 검증기가 반환한 오류 코드만 다음 후보 선택에 전달한다.
// 임의 문장과 소스 무결성 상태 위장은 일반 거절로 처리하며 런타임 PASS는 선언하지 않는다.
test('Vibe5.9 validator return codes survive causal replanning without trusted-state spoofing',t=>{
  const cases=[
    {label:'reasonCode',feedback:{pass:false,reasonCode:'NATIVE_INPUT_CALLBACK_MISSING'},expected:'NATIVE_INPUT_CALLBACK_MISSING'},
    {label:'failureCode',feedback:{pass:false,failureCode:'NATIVE_GAME_STATE_NOT_UPDATED'},expected:'NATIVE_GAME_STATE_NOT_UPDATED'},
    {label:'malformed',feedback:{pass:false,reasonCode:'invalid code: source replaced'},expected:'DETERMINISTIC_CANDIDATE_VALIDATION_NOT_PASSED'},
    {label:'reserved',feedback:{pass:false,reasonCode:'DETERMINISTIC_SOURCE_REVISION_CHANGED'},expected:'DETERMINISTIC_CANDIDATE_VALIDATION_NOT_PASSED'}
  ];
  for(const entry of cases){
    const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-validator-reason-'));
    t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
    fs.mkdirSync(path.join(root,'client'),{recursive:true});
    const first='client/First.client.luau',second='client/Second.client.luau';
    fs.writeFileSync(path.join(root,first),[
      'local function attack()',
      ' local score=1',
      'end',
      'local attackButton=Instance.new("TextButton")',
      'attackButton.Parent = hud',
      'local action=Instance.new("TextButton")',
      'action.MouseButton1Click:Connect(function() end)',''
    ].join('\n'));
    const other='other'+'X'.repeat(130);
    fs.writeFileSync(path.join(root,second),
      'local '+other+'=Instance.new("TextButton")\n'
      +other+'.MouseButton1Click:Connect(function() end)\n');
    const inspected=[];
    const candidate=deterministicRobloxNativeRepairCandidate({
      order:{target:'roblox',goal:'모바일 버튼 복구'},
      sourceRoot:root,responsibleFiles:[first,second],
      candidateValidator:patch=>{
        inspected.push(patch.edits[0].path);
        return inspected.length===1?entry.feedback:{pass:true,runtimeVerified:false};
      }
    });
    assert.deepEqual(inspected,[first,second],entry.label);
    assert.equal(candidate.deterministicSelection.attempts[0].reasonCode,entry.expected,entry.label);
    assert.equal(candidate.deterministicSelection.replans[0].observedFailureCode,entry.expected,entry.label);
    assert.equal(candidate.deterministicSelection.replans[0].observedStage,'CANONICAL_CANDIDATE_VALIDATOR_REJECTED');
    assert.equal(candidate.deterministicSelection.runtimeVerified,false);
    assert.equal(candidate.deterministicSelection.status,'CANDIDATE_VALIDATED');
  }
});


// [실제 검증기 예외 경로] 원인 세부 식별자는 다음 가설에 남기되,
// 오류 원문에 포함된 경로·사적 데이터는 기존 재계획 증거에 복사하지 않는다.
test('Vibe5.9 captures validator exception subcodes safely',t=>{
  for(const item of [
    {message:'ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:MODEL_CONTROL_TOKEN:private/Secret.luau',
      subcode:'MODEL_CONTROL_TOKEN'},
    {message:'ROBLOX_SOURCE_STRUCTURAL_CONTINUITY:private/Secret.luau',
      subcode:null}
  ]){
    const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-exception-detail-'));
    t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
    fs.mkdirSync(path.join(root,'client'),{recursive:true});
    const first='client/First.client.luau',second='client/Second.client.luau';
    fs.writeFileSync(path.join(root,first),[
      'local function attack()',
      ' local score=1',
      'end',
      'local attackButton=Instance.new("TextButton")',
      'attackButton.Parent = hud',
      'local action=Instance.new("TextButton")',
      'action.MouseButton1Click:Connect(function() end)',''
    ].join('\n'));
    const other='other'+'X'.repeat(130);
    fs.writeFileSync(path.join(root,second),
      'local '+other+'=Instance.new("TextButton")\n'
      +other+'.MouseButton1Click:Connect(function() end)\n');
    const observed=[];
    const result=deterministicRobloxNativeRepairCandidate({
      order:{target:'roblox',goal:'모바일 버튼 복구'},
      sourceRoot:root,responsibleFiles:[first,second],
      candidateValidator:patch=>{
        observed.push(patch.edits[0].path);
        if(observed.length===1)throw new Error(item.message);
        return {pass:true,runtimeVerified:false};
      }
    });
    const replan=result.deterministicSelection.replans[0];
    assert.deepEqual(observed,[first,second]);
    assert.equal(result.deterministicSelection.attempts[0].reasonCode,'ROBLOX_SOURCE_STRUCTURAL_CONTINUITY');
    assert.equal(result.deterministicSelection.attempts[0].failureSubcode,item.subcode);
    assert.equal(replan.observedFailureSubcode,item.subcode);
    assert.doesNotMatch(JSON.stringify(result.deterministicSelection),/private\/Secret\.luau/);
    assert.equal(result.deterministicSelection.runtimeVerified,false);
  }
});


// [전체 플랫폼] 기존 source/test 예약 범위 안에서만 동일 후보에 두 파일을 요구한다.
test('source and QA atomic pairing recognizes game-local regression tests without expanding scope',async()=>{
  const {synchronizedQaPairScope}=await import('../tools/vibe2-source-worker.mjs');
  for(const [target,source,regression] of [
    ['roblox','src/Shared/Foo.luau','tests/foo.test.luau'],
    ['web','game.js','tests/game.test.mjs'],
    ['unity','Assets/Scripts/Game.cs','Assets/Tests/GameTests.cs'],
    ['system','tools/engine.mjs','qa/engine.test.mjs']
  ]){
    const scope=synchronizedQaPairScope({target,responsibleFiles:[source,regression]});
    assert.equal(scope.required,true);assert.deepEqual(scope.source,[source]);assert.deepEqual(scope.tests,[regression]);assert.equal(scope.scopeExpanded,false);
    assert.equal(synchronizedQaPairScope({target,responsibleFiles:[source]}).required,false);
    assert.equal(synchronizedQaPairScope({target,responsibleFiles:[source,regression],bootstrap:true}).required,false);
  }
});

test('runtime model-call gate rejects billing and offline bypass, permits approved local fallback on free quota exhaustion',async t=>{
  const keys=['GEMINI_API_KEY','GROQ_API_KEY','OPENROUTER_API_KEY','VIBE2_EXTERNAL_FREE_ROTATION',
    'VIBE2_GROQ_FREE_PLAN_VERIFIED','VIBE2_GAME_SOURCE_PROVIDER','VIBE2_GEMINI_MODEL','VIBE2_GEMINI_BACKUP_MODEL',
    'VIBE2_V4_OFFLINE_ONLY','VIBE2_ROBLOX_NO_MODEL_ONLY','VIBE2_V4_NO_EXTERNAL_API',
    'VIBE2_LOCAL_AI_OWNER_APPROVED','VIBE2_LOCAL_MODEL_ID','VIBE2_LOCAL_OLLAMA_PORT','VIBE2_FREE_AI_COOLDOWN_FILE'];
  const previous=Object.fromEntries(keys.map(key=>[key,process.env[key]]));
  t.after(()=>{for(const [key,value] of Object.entries(previous)){if(value===undefined)delete process.env[key];else process.env[key]=value;}});
  for(const key of keys)delete process.env[key];
  Object.assign(process.env,{OPENROUTER_API_KEY:'fixture-not-real',VIBE2_EXTERNAL_FREE_ROTATION:'YES',
    VIBE2_GAME_SOURCE_PROVIDER:'GEMINI_API',VIBE2_LOCAL_MODEL_ID:'qwen3:1.7b',VIBE2_LOCAL_AI_OWNER_APPROVED:'true'});
  let calls=0,remote=0,status=403;
  const server=http.createServer((req,res)=>{
    let body='';req.on('data',chunk=>body+=chunk);req.on('end',()=>{
      calls++;assert.equal(req.url,'/api/generate');assert.equal(JSON.parse(body).model,'qwen3:1.7b');
      res.end(JSON.stringify({response:'{"edits":[]}',done:true}));
    });
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(0,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>server.close(resolve)));
  process.env.VIBE2_LOCAL_OLLAMA_PORT=String(server.address().port);
  t.mock.method(globalThis,'fetch',async url=>{
    assert.match(String(url),/^https:\/\/openrouter\.ai\//);remote++;
    return {ok:false,status};
  });
  await assert.rejects(requestLocalModel('fixture'),/OPENROUTER_AUTH_OR_BILLING_BLOCKED/);
  assert.equal(calls,0);
  process.env.VIBE2_V4_OFFLINE_ONLY='true';
  await assert.rejects(requestLocalModel('fixture'),/VIBE59_OFFLINE_SOURCE_MODEL_CALL_FORBIDDEN/);
  assert.equal(remote,1);delete process.env.VIBE2_V4_OFFLINE_ONLY;
  status=429;
  process.env.VIBE2_LOCAL_AI_OWNER_APPROVED='false';
  await assert.rejects(requestLocalModel('fixture'),/GEMINI_FREE_TWO_MODEL_POOL_UNAVAILABLE_NO_LOCAL_FALLBACK/);
  assert.equal(calls,0);
  process.env.VIBE2_LOCAL_AI_OWNER_APPROVED='true';
  assert.equal(await requestLocalModel('fixture'),'{"edits":[]}');
  assert.equal(calls,1);assert.equal(remote,2);
});

