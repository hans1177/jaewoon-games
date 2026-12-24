// 파일명: qa/vibe2-exploration-worker.test.mjs
// 역할: 읽기 전용 탐색 worker, 성능 sanity worker, 긴 package 보호 슬롯, 역할 분리와 fan-in review 계약을 검증한다.

import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { exploreVibe2WorkOrder, explorationGuidance, extractVibeSourceImportRefs, explorationOrderFingerprint } from '../tools/vibe2-exploration-worker.mjs';
import { analyzeVibe4CodeFlow } from '../tools/vibe2-v4-code-intelligence.mjs';
import {
  compileVibe59Requirements,composeVibe59Systems,synthesizeVibe59StateLogic,
  generateVibe59Tests,planVibe59Repairs,recallVibe59VerifiedSolutions,
  evaluateVibe59Completion,planVibe59SafeRefactor,createVibe59CodeCandidate,
  buildVibe59AutonomyPlan,synthesizeVibe59StateMachine,verifyVibe59GameScenarios,
  verifyVibe59GeneratedJavaScript,generateVibe59AutonomousProbes
} from '../tools/vibe2-v59-autonomy.mjs';
import { createVibe4OfflinePatternCandidate } from '../tools/vibe2-v4-pattern-coder.mjs';
import {inspectVibe59RobloxCoding} from '../tools/vibe59-roblox-coding.mjs';
import { requestVibe4LoopbackModel } from '../tools/vibe2-v4-loopback-model.mjs';
import http from 'node:http';
import { verifyPerformanceSanity } from '../tools/vibe2-performance-sanity.mjs';
import { finalizeVibe2FanInReview } from '../tools/vibe2-fan-in-review.mjs';
import { createVibeContinuousQueue, selectVibeQueueBatch, beginVibeQueueBatch, finishVibeQueueTask } from '../assets/vibe-continuous-queue.js';
import { buildWorkPackage } from '../tools/vibe2-work-package.mjs';

const tempRoot=()=>fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-explore-'));
const write=(file,content)=>{fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,content,'utf8');};
const runtime=JSON.parse(fs.readFileSync(new URL('../vibe2-runtime.json',import.meta.url),'utf8'));
const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');

function workOrder(){return{
  run:true,taskId:'demo-task',gameId:'demo',target:'unity',goal:'Player 이동 코드 영향 범위를 확인하고 안전하게 수정',
  source:{root:'unity-games/demo',responsibleFiles:['unity-games/demo/Assets/Player.cs'],ignoredPaths:[]},
  workPackage:{id:'demo-wp',sharedContext:{diagnosticEvidence:['diagnostic:PLAYER_MOVE']}}
};}

// [로블록스 소스 누락] 캐시·안내문이 불완전한 정적 검사를 안전 판정으로 취급하지 않는다.
test('canonical Vibe2 Roblox handoff warns when Vibe59 responsible source is unobserved',()=>{
  const report=explorationGuidance({
    reuseKey:'roblox-coverage-contract',
    responsibleFiles:['server/Large.server.luau'],
    impactFiles:['server/Large.server.luau'],
    robloxCoding:{
      files:[],warnings:[],diagnostics:[],
      scanCoverage:{
        requiredResponsibleFiles:1,observedResponsibleFiles:0,responsibleComplete:false,
        unscanned:[{path:'server/Large.server.luau',reason:'LUAU_SOURCE_LIMIT_EXCEEDED',responsible:true}]
      },
      qualityDirector:{priorityFindings:[],remoteLinks:[],functionLinks:[]}
    }
  });
  assert.match(report,/Vibe5\.9 Roblox 책임 소스 검증=0\/1/);
  assert.match(report,/불완전 · 위험 없음 판정 금지/);
  assert.match(report,/LUAU_SOURCE_LIMIT_EXCEEDED/);
  assert.match(report,/실제 Studio 실행 또는 보안 검증 통과의 증거가 아니다/);
});

// [바이브2 캐시 정합성] 새 검사 버전이 없는 구형 로블록스 인계 자료는 다시 분석한다.
test('Vibe2 Roblox exploration refuses obsolete Vibe59 source-integrity cache',()=>{
  const cwd=tempRoot(),root='roblox-games/source-integrity';
  write(path.join(cwd,root,'server/Combat.server.luau'),
    'local function inspect(player) return player end\ninspect(player)\n');
  const order={
    run:true,taskId:'roblox-integrity-check',gameId:'source-integrity',
    target:'roblox',goal:'combat source integrity analysis',
    source:{root,responsibleFiles:[root+'/server/Combat.server.luau'],ignoredPaths:[]},
    workPackage:{id:'roblox-integrity',sharedContext:{diagnosticEvidence:[]}}
  };
  const prior=process.env.VIBE2_EXPLORATION_FILE;
  delete process.env.VIBE2_EXPLORATION_FILE;
  try{
    const initial=exploreVibe2WorkOrder({cwd,order});
    assert.equal(initial.robloxCoding.scanCoverage.version,2);
    assert.equal(initial.robloxCoding.scanCoverage.responsibleComplete,true);
    const artifact=path.join(cwd,'.vibe2/source-integrity.json');
    write(artifact,JSON.stringify(initial));
    process.env.VIBE2_EXPLORATION_FILE=artifact;
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    write(artifact,JSON.stringify({
      ...initial,robloxCoding:{...initial.robloxCoding,
        scanCoverage:{...initial.robloxCoding.scanCoverage,version:1}}
    }));
    const refreshed=exploreVibe2WorkOrder({cwd,order});
    assert.equal(refreshed.reused,false);
    assert.equal(refreshed.robloxCoding.scanCoverage.version,2);
    assert.equal(refreshed.sourceWrite,false);
  }finally{
    if(prior===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=prior;
  }
});

test('canonical exploration guidance carries Roblox quality director without granting edit scope',()=>{
  const report=explorationGuidance({
    reuseKey:'roblox-director-contract',
    responsibleFiles:['client/Fight.client.luau'],
    impactFiles:['client/Fight.client.luau','server/Fight.server.luau'],
    robloxCoding:{
      files:[],warnings:[],diagnostics:[],
      qualityDirector:{
        priorityFindings:[{path:'client/Fight.client.luau',code:'COMBAT_CLIENT_DAMAGE',line:3,
          review:'서버 피해 판정',exactAnchorUnique:true}],
        remoteLinks:[{path:'client/Fight.client.luau',method:'FireServer',remote:'remote',
          expectedSignal:'OnServerEvent',possibleReceivers:['server/Fight.server.luau'],status:'POTENTIAL_RECEIVER'}]
      }
    }
  });
  assert.match(report,/Roblox 게임 감독 우선 검토=/);
  assert.match(report,/COMBAT_CLIENT_DAMAGE@3/);
  assert.match(report,/Roblox 원격 이벤트 영향 관계=/);
  assert.match(report,/실제 인스턴스 연결 증명이 아니고/);
  assert.match(report,/책임 파일의 정확한 함수·유일 앵커만 사용/);
});

test('exploration worker collects reusable impact context without changing source',()=>{
  const cwd=tempRoot();
  const player=path.join(cwd,'unity-games/demo/Assets/Player.cs');
  const helper=path.join(cwd,'unity-games/demo/Assets/PlayerHelper.cs');
  write(player,'class Player { int Speed() { return 1; } }\n');
  write(helper,'// Player.cs dependency\nclass PlayerHelper {}\n');
  const before=fs.readFileSync(player,'utf8');
  const result=exploreVibe2WorkOrder({cwd,order:workOrder()});
  assert.equal(result.role,'exploration');
  assert.equal(result.sourceWrite,false);
  assert.equal(result.reused,false);
  assert.ok(result.reuseKey.length>=16);
  assert.ok(result.impactFiles.includes('Assets/Player.cs'));
  assert.ok(result.contextFiles.includes('Assets/PlayerHelper.cs'));
  assert.deepEqual(result.diagnosticEvidence,['diagnostic:PLAYER_MOVE']);
  assert.equal(fs.readFileSync(player,'utf8'),before);
});


test('auto coding expands to direct source helpers only inside already reserved Web function owners',()=>{
 const cwd=tempRoot(),primary=path.join(cwd,'web-games/demo/index.js');
 const unrelated=path.join(cwd,'web-games/demo/other.js');
 const code=[
  'let health=12;',
  'function updateHud(){return health;}',
  'function applyDamage(amount){health-=amount;updateHud();return health;}',
  'function handleHit(){return applyDamage(2);}',
  'function unrelatedFeature(){return 77;}'
 ].join('\n');
 write(primary,code);
 write(unrelated,'function otherGameFeature(){return 22;}\n');
 const order={
  run:true,taskId:'reserved-helper-web',gameId:'demo',target:'web',
  goal:'applyDamage damage error repair with linked helpers',
  source:{root:'web-games/demo',responsibleFiles:['web-games/demo/index.js'],ignoredPaths:[]},
  workPackage:{id:'reserved-helper-wp',sharedContext:{diagnosticEvidence:[]}}
 };
 const result=exploreVibe2WorkOrder({cwd,order});
 const contract=result.editContract,plan=contract.reservedHelperEditPlan;
 assert.ok(contract.primaryTargets.includes('applyDamage'));
 assert.equal(plan.mode,'PRIMARY_PLUS_CAUSALLY_LINKED_RESERVED_HELPERS');
 assert.deepEqual(plan.allowedResponsibleFiles,['index.js']);
 assert.equal(plan.maximumAdditionalWritableFiles,0);
 assert.equal(plan.dependentFileRequiresNewCanonicalReservation,true);
 assert.equal(plan.unreservedImpactFilesReadOnly,true);
 assert.equal(result.sourceWrite,false);
 const names=plan.reservedHelperEdits.map(x=>x.symbol);
 assert.ok(names.includes('updateHud'));
 assert.ok(names.includes('handleHit'));
 assert.equal(names.includes('unrelatedFeature'),false);
 assert.equal(names.includes('otherGameFeature'),false);
 assert.ok(plan.reservedHelperEdits.every(x=>x.file==='index.js'
   &&x.writableWithinExistingReservation===true
   &&x.preserveSaveBalanceAndAuthorityRequired===true
   &&x.runtimeVerified===false));
 for(const helper of ['updateHud','handleHit'])
  assert.ok(contract.allowedDependentSymbolsOrSystems.includes(helper));
 assert.match(explorationGuidance(result),/예약된 파일 내 자동 수정 보조 함수=/);
 assert.match(explorationGuidance(result),/예약되지 않은 영향 파일은 읽기 전용/);
 assert.equal(fs.readFileSync(primary,'utf8'),code);
 assert.equal(fs.readFileSync(unrelated,'utf8'),'function otherGameFeature(){return 22;}\n');
 fs.rmSync(cwd,{recursive:true,force:true});
});

test('no-model source build-up turns actual helper state and saved-key calls into mandatory focused checks',t=>{
 const cwd=tempRoot();
 t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
 const file=path.join(cwd,'web-games/demo/app.js');
 const source=[
  'let health=12; let retryCount=0;',
  'function saveHealth(){localStorage.setItem("health-v1",String(health));}',
  'function trackHit(){retryCount++;return retryCount;}',
  'function scheduleUi(){setInterval(trackHit,300);addEventListener("touchstart",trackHit);}',
  'function applyDamage(amount){health-=amount;saveHealth();trackHit();scheduleUi();return health;}',
  'function onEnemyHit(){return applyDamage(2);}',
  'function unrelatedFeature(){return 99;}'
 ].join('\n');
 write(file,source);
 const order={run:true,taskId:'helper-qa-owner',gameId:'demo',target:'web',
  originalGoal:'TypeError at applyDamage() in combat gameplay',
  goal:'applyDamage damage failure',
  source:{root:'web-games/demo',responsibleFiles:['web-games/demo/app.js'],ignoredPaths:[]},
  workPackage:{id:'helper-qa',sharedContext:{diagnosticEvidence:[]}}};
 const handoff=exploreVibe2WorkOrder({cwd,order}),contract=handoff.editContract;
 const helpers=contract.reservedHelperEditPlan.reservedHelperEdits;
 assert.equal(contract.primaryTargets[0],'applyDamage');
 assert.ok(helpers.some(row=>row.symbol==='saveHealth'&&row.observedSaveKeys.includes('health-v1')));
 assert.ok(helpers.some(row=>row.symbol==='trackHit'&&row.observedStateWrites.includes('retryCount')));
 assert.ok(helpers.some(row=>row.symbol==='onEnemyHit'&&row.direction==='CALLER'));
 assert.ok(helpers.some(row=>row.symbol==='scheduleUi'&&row.observedEvents.includes('touchstart')
   &&row.observedTimers.interval===true));
 assert.ok(helpers.every(row=>row.file==='app.js'&&row.runtimeVerified===false));
 assert.ok(contract.requiredFocusedChecks.includes('RESERVED_HELPER_CALL_GRAPH_RECHECK'));
 assert.ok(contract.requiredFocusedChecks.includes('RESERVED_HELPER_OWNED_STATE_RECHECK'));
 assert.ok(contract.requiredFocusedChecks.includes('RESERVED_HELPER_SAVE_KEY_COMPATIBILITY'));
 assert.ok(contract.requiredFocusedChecks.includes('RESERVED_HELPER_EVENT_BINDING_RECHECK'));
 assert.ok(contract.requiredFocusedChecks.includes('RESERVED_HELPER_TIMER_LIFECYCLE_RECHECK'));
 assert.ok(contract.patchRecipe.focusedChecks.includes('RESERVED_HELPER_SAVE_KEY_COMPATIBILITY'));
 assert.ok(contract.preserveSemantics.includes('SAVE_KEY:health-v1'));
 assert.equal(contract.reservedHelperEditPlan.maximumAdditionalWritableFiles,0);
 assert.equal(handoff.sourceWrite,false);
 assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('reserved helper analysis uses real Luau calls, excludes fake comments and never authorizes unreserved files',()=>{
 const cwd=tempRoot();
 const code=[
  'local health = 10',
  '-- local phantom = function() return health end',
  'local renderHealth = function() return health end',
  'local applyDamage = function(amount)',
  ' health -= amount',
  ' renderHealth()',
  ' return health',
  'end',
  'local function takeHit() applyDamage(1) end',
  'local function unrelated() return 9 end'
 ].join('\n');
 const file=path.join(cwd,'roblox-games/demo/server/Game.server.luau');
 write(file,code);
 write(path.join(cwd,'roblox-games/demo/server/Other.luau'),
  'local function unreservedWriter() return 1 end\n');
 const order={
  run:true,taskId:'reserved-helper-roblox',gameId:'demo',target:'roblox',
  goal:'applyDamage damage failure repair',
  source:{root:'roblox-games/demo',responsibleFiles:['roblox-games/demo/server/Game.server.luau'],ignoredPaths:[]},
  workPackage:{id:'reserved-roblox-wp',sharedContext:{diagnosticEvidence:[]}}
 };
 const result=exploreVibe2WorkOrder({cwd,order});
 const plan=result.editContract.reservedHelperEditPlan;
 assert.ok(result.editContract.primaryTargets.includes('applyDamage'));
 assert.ok(plan.reservedHelperEdits.some(x=>x.symbol==='renderHealth'&&x.direction==='CALLEE'));
 assert.ok(plan.reservedHelperEdits.some(x=>x.symbol==='takeHit'&&x.direction==='CALLER'));
 assert.ok(plan.reservedHelperEdits.every(x=>x.file==='server/Game.server.luau'));
 assert.ok(plan.reservedHelperEdits.every(x=>!['phantom','unreservedWriter','unrelated'].includes(x.symbol)));
 assert.equal(plan.maximumAdditionalWritableFiles,0);
 assert.equal(result.sourceWrite,false);
 assert.equal(fs.readFileSync(file,'utf8'),code);
 fs.rmSync(cwd,{recursive:true,force:true});
});

test('Vibe4 local model has no network fallback, requires approval and loopback address',async()=>{
  let called=0,requestBody='';
  const server=http.createServer(async(req,res)=>{
    called++;
    let input='';for await(const chunk of req)input+=chunk.toString('utf8');
    requestBody=input;
    if(req.url!=='/api/generate'||req.method!=='POST'){res.writeHead(404);res.end();return;}
    res.writeHead(200,{'Content-Type':'application/json'});
    res.end(JSON.stringify({response:'{"edits":[]}',done:true}));
  });
  await new Promise((resolve,reject)=>server.once('error',reject).listen(0,'127.0.0.1',resolve));
  const port=server.address().port;
  try{
    await assert.rejects(requestVibe4LoopbackModel({model:'qwen2.5-coder:7b',prompt:'write code',port}),
      /VIBE4_LOCAL_MODEL_OWNER_APPROVAL_REQUIRED/);
    await assert.rejects(requestVibe4LoopbackModel({model:'qwen2.5-coder:7b',
      prompt:'write code',port:80,ownerApproved:true}),/VIBE4_LOCAL_PORT_INVALID/);
    await assert.rejects(requestVibe4LoopbackModel({model:'https://remote.example/a',
      prompt:'write code',port,ownerApproved:true}),/VIBE4_LOCAL_MODEL_ID_REQUIRED/);
    await assert.rejects(requestVibe4LoopbackModel({model:'../escape:latest',
      prompt:'write code',port,ownerApproved:true}),/VIBE4_LOCAL_MODEL_ID_REQUIRED/);
    assert.equal(called,0);
    const output=await requestVibe4LoopbackModel({
      model:'qwen2.5-coder:7b',prompt:'write code',port,
      ownerApproved:true,maxPredict:256,contextWindow:4096,timeoutMs:3000
    });
    assert.equal(output,'{"edits":[]}');
    assert.equal(called,1);
    const posted=JSON.parse(requestBody);
    assert.equal(posted.model,'qwen2.5-coder:7b');
    assert.equal(posted.stream,false);
    assert.equal(posted.options.num_predict,256);
    assert.equal(posted.options.num_ctx,4096);
    assert.equal(posted.images,undefined);
    await assert.rejects(requestVibe4LoopbackModel({model:'vision:local',prompt:'inspect',port,ownerApproved:true,images:['bad']}),/VIBE4_LOCAL_IMAGE_INVALID/);
    assert.equal(called,1);
    const png=Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),Buffer.alloc(128)]).toString('base64');
    await requestVibe4LoopbackModel({model:'vision:local',prompt:'inspect',port,ownerApproved:true,images:[png]});
    const visual=JSON.parse(requestBody);
    assert.deepEqual(visual.images,[png]);
    assert.equal(visual.format,'json');
    assert.equal(called,2);
  }finally{
    await new Promise(resolve=>server.close(resolve));
  }
});

test('Vibe4 coding worker supports self-hosted-only provider without changing candidate checks',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(source,/provider==='LOCAL_OLLAMA'/);
  assert.match(source,/VIBE2_LOCAL_AI_OWNER_APPROVED/);
  assert.match(source,/VIBE2_LOCAL_MODEL_ID/);
  assert.match(source,/VIBE2_V4_NO_EXTERNAL_API/);
  assert.match(source,/VIBE4_EXTERNAL_AI_DISABLED/);
  assert.match(source,/const candidateValidation=candidateValidator\(candidate\)/);
  assert.match(source,/generated=await generateCandidateWithRecovery/);
});

test('Vibe4 offline engine generates explicit speed threshold without touching game source',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/v4');
  const file=path.join(root,'src/monster.js');
  write(file,'function move(){\n  speed = baseSpeed;\n}\n');
  const before=fs.readFileSync(file,'utf8');
  const recipe={kind:'health-threshold-speed',path:'src/monster.js',find:'  speed = baseSpeed;',
    currentHealth:'hp',maximumHealth:'maxHp',speedOutput:'speed',baseSpeed:'baseSpeed',
    thresholdPercent:30,speedMultiplier:2,explicitOwnerParameters:true};
  const args={sourceRoot:root,responsibleFiles:['src/monster.js'],target:'web'};
  const result=createVibe4OfflinePatternCandidate({order:{vibe4DeterministicRecipe:recipe},...args});
  assert.match(result.edits[0].replace,/hp \/ maxHp <= 0\.3/);
  assert.match(result.edits[0].replace,/speed = baseSpeed \* 2;/);
  assert.doesNotMatch(result.edits[0].replace,/speed = speed \*/);
  assert.equal(result.proof.modelUsed,false);
  assert.equal(result.proof.runtimeVerified,false);
  assert.equal(fs.readFileSync(file,'utf8'),before);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,baseSpeed:'speed'}},...args
  }),/VIBE4_UNSAFE_SPEED_STATE/);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,expectedSourceSha256:'0'.repeat(64)}},...args
  }),/VIBE4_SOURCE_REVISION_MISMATCH/);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,explicitOwnerParameters:false}},...args
  }),/VIBE4_EXPLICIT_PARAMETERS_REQUIRED/);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,currentHealth:'hp;unsafe()'}},...args
  }),/VIBE4_INVALID_IDENTIFIER/);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:recipe},...args,responsibleFiles:['src/other.js']
  }),/VIBE4_UNAPPROVED_SOURCE/);
  write(file,'speed = baseSpeed;\nspeed = baseSpeed;\n');
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,find:'speed = baseSpeed;'}},...args
  }),/VIBE4_UNIQUE_EXISTING_ANCHOR_REQUIRED/);
});

test('Vibe4 offline-only mode fails closed before model generation and keeps existing validators',()=>{
  const code=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(code,/VIBE2_V4_OFFLINE_ONLY/);
  assert.match(code,/VIBE4_OFFLINE_PATTERN_UNAVAILABLE/);
  const guard=code.indexOf('VIBE4_OFFLINE_PATTERN_UNAVAILABLE');
  const request=code.indexOf('generated=await generateCandidateWithRecovery',guard);
  assert(guard>0&&request>guard);
  assert.match(code,/const candidateValidation=candidateValidator\(candidate\);\s*generated=\{candidate,candidateValidation,generation:\{attempts:1,recoveryUsed:false,\s*modelUsed:false,vibe4PatternId:/);
  assert.match(code,/applyExactEdits\(sourceRoot,candidate\.edits,\{dryRun:true\}\);/);
});

test('Vibe4 rejects symlinked parent paths even when relative path looks permitted',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/link-scope');
  const other=path.join(cwd,'other-game');
  write(path.join(root,'src/local.luau'),'return true\n');
  write(path.join(other,'Enemy.luau'),'hp = rawHp\n');
  fs.symlinkSync(other,path.join(root,'src/external'),'dir');
  const spec={kind:'bounded-stat',path:'src/external/Enemy.luau',
    find:'hp = rawHp',value:'rawHp',output:'hp',minimum:0,maximum:100,
    explicitOwnerParameters:true};
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:spec},sourceRoot:root,
    responsibleFiles:['src/external/Enemy.luau'],target:'roblox'
  }),/VIBE4_PATH_ESCAPE/);
});

test('Vibe4 offline code generator supports grounded Roblox stat clamp with no AI',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/v4');
  write(path.join(root,'Combat.luau'),'local hp=100\nhp = rawHp\n');
  const recipe={kind:'bounded-stat',path:'Combat.luau',find:'hp = rawHp',
    value:'rawHp',output:'hp',minimum:0,maximum:100,explicitOwnerParameters:true};
  const args={sourceRoot:root,responsibleFiles:['Combat.luau'],target:'roblox'};
  const generated=createVibe4OfflinePatternCandidate({
    order:{selectedTask:{vibe4DeterministicRecipe:recipe}},...args
  });
  assert.equal(generated.edits[0].replace,'hp = math.clamp(rawHp, 0, 100)');
  assert.deepEqual(generated.newFiles,[]);
  assert.equal(createVibe4OfflinePatternCandidate({order:{},...args}),null);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,minimum:200}},...args
  }),/VIBE4_INVALID_CLAMP_RANGE/);
  assert.throws(()=>createVibe4OfflinePatternCandidate({
    order:{vibe4DeterministicRecipe:{...recipe,path:'../escape.lua'}},...args
  }),/VIBE4_UNAPPROVED_SOURCE/);
});
test('Vibe4 source intelligence maps state writes and bound event handlers',()=>{
  const analysis=analyzeVibe4CodeFlow({target:'web',responsiblePaths:['src/actor.js'],files:[
    {path:'src/actor.js',source:'let hp=100;\nfunction onHit(){hp -= 5;}\nbutton.addEventListener("click",onHit);\n'},
    {path:'src/other.js',source:'// ignored = true\nfunction other(){}'}
  ]});
  assert.equal(analysis.authority,'advisory-code-flow-only');
  assert.equal(analysis.runtimeVerified,false);
  assert(analysis.sources[0].stateWrites.some(row=>row.symbol==='hp'));
  assert(analysis.sources[0].events.some(row=>row.event==='click'&&row.handler==='onHit'&&row.handlerDeclared));
  assert.equal(analysis.sources[1].stateWrites.length,0);
  const native=analyzeVibe4CodeFlow({target:'roblox',files:[{path:'Combat.luau',
    source:'local hp=100\nfunction onDamage() hp = hp - 5 end\npart.Touched:Connect(onDamage)\n'}]});
  assert(native.sources[0].events.some(row=>row.source==='part.Touched'&&row.handlerDeclared));
});
test('Vibe4 flow reasoning appears in existing read-only coding guidance',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/v4-flow');
  write(path.join(root,'src/actor.js'),
    'let hp=100;\nfunction hurt(){ hp -= 5; }\nbutton.addEventListener("click",hurt);\n');
  const order={run:true,taskId:'v4-flow',gameId:'v4-flow',target:'web',goal:'attack state',
    source:{root:'web-games/v4-flow',responsibleFiles:['web-games/v4-flow/src/actor.js'],ignoredPaths:[]},
    workPackage:{id:'v4-flow-pkg',sharedContext:{diagnosticEvidence:[]}}};
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.impactAnalysisSchemaVersion,6);
  assert.equal(result.codeFlow.sourceWrite,false);
  assert(result.codeFlow.sources[0].events.some(e=>e.handler==='hurt'));
  assert.match(explorationGuidance(result),/Vibe4 코드 상태·이벤트=/);
  assert.equal(result.sourceWrite,false);
});
test('Vibe5.9 requirements compile explicit approval separately from language suggestions',()=>{
  const r=compileVibe59Requirements({order:{goal:'평원 건축과 전투 몬스터',
    vibe59Spec:{ownerApproved:true,systems:['combat','building']}}});
  assert.deepEqual(r.explicitSystems,['combat','building']);
  assert(r.suggestedOnly.includes('world')||r.suggestedOnly.includes('ai'));
  assert.equal(r.sourceWrite,false);
  assert.throws(()=>compileVibe59Requirements({order:{vibe59Spec:{systems:['unknown']}}}),
    /VIBE59_SYSTEM_NOT_APPROVED/);
});
test('Vibe5.9 system composer keeps explicit events and exposes cycles',()=>{
  const s=composeVibe59Systems({systems:['combat','bestiary','saving'],bindings:[
    {from:'combat',to:'bestiary',event:'EnemyDefeated'},
    {from:'bestiary',to:'saving',event:'RegistrySaved'}
  ]});
  assert.deepEqual(s.cycleWarnings,[]);
  assert.equal(s.runtimeVerified,false);
  assert.throws(()=>composeVibe59Systems({systems:['combat'],bindings:[
    {from:'combat',to:'saving',event:'RegistrySaved'}
  ]}),/VIBE59_BINDING_UNAPPROVED/);
  const cycle=composeVibe59Systems({systems:['combat','saving'],bindings:[
    {from:'combat',to:'saving',event:'DamageEvent'},
    {from:'saving',to:'combat',event:'ReloadEvent'}
  ]});
  assert(cycle.cycleWarnings.length>0);
});
test('Vibe5.9 synthesizes composed multi-predicate behavior with bounded state updates',()=>{
  const rule={when:{kind:'and',items:[
    {kind:'compare',op:'lte',left:{kind:'ref',name:'hp'},right:{kind:'number',value:30}},
    {kind:'compare',op:'gt',left:{kind:'ref',name:'energy'},right:{kind:'number',value:0}}
  ]},then:[
    {action:'assign',output:'mode',value:{kind:'number',value:2}},
    {action:'subtract',output:'energy',value:{kind:'number',value:1}}
  ],otherwise:[{action:'assign',output:'mode',value:{kind:'number',value:1}}]};
  const web=synthesizeVibe59StateLogic({rule,target:'web'});
  const lua=synthesizeVibe59StateLogic({rule,target:'roblox'});
  assert.match(web.source,/hp <= 30/);
  assert.match(web.source,/energy = energy - 1;/);
  assert.match(lua.source,/ and /);
  assert.match(lua.source,/energy = energy - 1/);
  assert.throws(()=>synthesizeVibe59StateLogic({rule:{...rule,then:[
    {action:'assign',output:'energy;evil',value:{kind:'number',value:0}}
  ]}}),/VIBE59_ACTION_INVALID/);
  const cases=generateVibe59Tests({rule,target:'web',scenarios:[
    {name:'threshold',initialState:{hp:30,energy:1},expectedState:{mode:2,energy:0}},
    {name:'energy zero',initialState:{hp:30,energy:0},expectedState:{mode:1}}
  ]});
  assert.equal(cases.cases.length,2);
  assert.equal(cases.runnableAgainstRealGame,false);
  assert.equal(generateVibe59Tests({rule}).cases.length,0);
});
test('Vibe5.9 repair planning and prior verified memory do not hallucinate passes',()=>{
  const p=planVibe59Repairs({failures:['SyntaxError: unexpected token'],
    attempts:[],maxAttempts:2});
  assert.equal(p.automaticRetryPerformed,false);
  assert(p.strategies.length>0&&p.strategies.length<=2);
  const repeated=planVibe59Repairs({failures:['SyntaxError: unexpected token'],
    attempts:[{fingerprint:p.strategies[0].fingerprint}],maxAttempts:2});
  assert(repeated.strategies.every(x=>x.fingerprint!==p.strategies[0].fingerprint));
  const luau=planVibe59Repairs({failures:[
    'Game.server.luau(9106,17): CompileError: Out of local registers when trying to allocate wp: exceeded limit 200'
  ],attempts:[],maxAttempts:2});
  assert.equal(luau.automaticRetryPerformed,false);
  assert.equal(luau.strategies.length,2);
  assert(luau.strategies.every(x=>x.failureClass==='LUAU_REGISTER_LIMIT'));
  assert(luau.strategies.some(x=>x.strategy==='recompile-exact-luau-source-without-balance-or-save-change'));
  const m=recallVibe59VerifiedSolutions({request:'damage',samples:[
    {id:'not-verified',request:'damage',testsPass:false,runtimePass:false}
  ]});
  assert.equal(m.positiveCount,0);
  assert.equal(m.persistedByThisCall,false);
});
test('Vibe5.9 checks exact completion evidence rather than checking only source presence',()=>{
  const outcome=evaluateVibe59Completion({requirements:['combat','saving'],evidence:[
    {id:'combat',syntaxPass:true,testsPass:true,runtimePass:true,exactRevision:true,sourcePass:true},
    {id:'saving',syntaxPass:true,testsPass:true,runtimePass:false,exactRevision:true,sourcePass:true}
  ]});
  assert.deepEqual(outcome.missing,['saving']);
  assert.equal(outcome.complete,false);
  const empty=evaluateVibe59Completion({requirements:[],evidence:[]});
  assert.equal(empty.complete,false);
});
test('Vibe5.9 safe refactor returns conservative source edit only',()=>{
  const proposal=planVibe59SafeRefactor({source:
    'if (isVisible) { visible = true; } else { visible = false; }'});
  assert.equal(proposal.available,true);
  assert.equal(proposal.edits[0].replace,'visible = Boolean(isVisible);');
  assert.equal(proposal.runtimeEquivalentVerified,false);
  assert.equal(planVibe59SafeRefactor({target:'roblox',source:'if x then y = true end'}).available,false);
});
test('Vibe5.9 composed offline code candidate respects exact owner source and digest',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/v59-code');
  const file=path.join(root,'src/player.js');
  write(file,'function attack(){\n  mode = base;\n}\n');
  const old=fs.readFileSync(file,'utf8');
  const rule={when:{kind:'compare',op:'lte',
    left:{kind:'ref',name:'hp'},right:{kind:'number',value:30}},
    then:[{action:'assign',output:'mode',value:{kind:'number',value:2}}]};
  const request={ownerApproved:true,path:'src/player.js',find:'  mode = base;',rule,
    scenarios:[{name:'low HP',initialState:{hp:20},expectedState:{mode:2}}]};
  const args={sourceRoot:root,responsibleFiles:['src/player.js'],target:'web'};
  const generated=createVibe59CodeCandidate({order:{vibe59CodeRequest:request},...args});
  assert.match(generated.edits[0].replace,/hp <= 30/);
  assert.equal(generated.vibe59TestPlan.cases.length,1);
  assert.equal(fs.readFileSync(file,'utf8'),old);
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,path:'../other.js'}},...args}),
    /VIBE59_UNAPPROVED_SOURCE/);
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,sourceSha256:'0'.repeat(64)}},...args}),
    /VIBE59_STALE_SOURCE/);
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,ownerApproved:false}},...args}),
    /VIBE59_OWNER_EXPLICIT_CODING_SPEC_REQUIRED/);
  write(file,'mode = base;\nmode = base;\n');
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,find:'mode = base;'}},...args}),
    /VIBE59_ANCHOR_NOT_UNIQUE/);
});
test('Vibe5.9 completion and system planning are delivered in current exploration handoff',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/v59-flow');
  write(path.join(root,'src/combat.js'),'function hit(){return 10;}\n');
  const order={run:true,taskId:'v59-flow',gameId:'v59-flow',target:'web',goal:'combat save',
    vibe59Spec:{ownerApproved:true,systems:['combat','saving'],
      bindings:[{from:'combat',to:'saving',event:'HitRecorded'}]},
    source:{root:'web-games/v59-flow',responsibleFiles:['web-games/v59-flow/src/combat.js'],ignoredPaths:[]},
    workPackage:{id:'v59-pkg',sharedContext:{diagnosticEvidence:[]}}};
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.impactAnalysisSchemaVersion,6);
  assert.equal(result.autonomy59.version,'5.9');
  assert.equal(result.autonomy59.assembly.bindings.length,1);
  assert.equal(result.autonomy59.completion.complete,false);
  assert.equal(result.sourceWrite,false);
  assert.match(explorationGuidance(result),/Vibe5\.9 명세=/);
  const plan=buildVibe59AutonomyPlan({order});
  assert.equal(plan.localModel,'Vibe4 loopback adapter available, inference unverified');
});

test('Vibe5.9 compiles event-driven enemy states in two JS strategies and Luau',()=>{
  const machine={handlerName:'handleEnemyEvent',stateVariable:'enemyState',
    states:['idle','chase','attack'],events:['spot','close','lost'],
    transitions:[
      {from:'idle',event:'spot',to:'chase',when:{kind:'compare',op:'lte',
        left:{kind:'ref',name:'distance'},right:{kind:'number',value:12}},
        actions:[{action:'assign',output:'speed',value:{kind:'number',value:6}}]},
      {from:'chase',event:'close',to:'attack',
        actions:[{action:'subtract',output:'stamina',value:{kind:'number',value:1}}]},
      {from:'chase',event:'lost',to:'idle',actions:[]}
    ]};
  const oracle=verifyVibe59GameScenarios({machine,scenarios:[
    {name:'spot attack',initialState:{enemyState:'idle',distance:9,speed:2,stamina:4},
      events:['spot','close'],expectedState:{enemyState:'attack',speed:6,stamina:3},
      expectedConsumed:[true,true]},
    {name:'out of range',initialState:{enemyState:'idle',distance:99,speed:2},
      events:['spot'],expectedState:{enemyState:'idle',speed:2},expectedConsumed:[false]}
  ]});
  assert.equal(oracle.pass,true);
  assert.equal(oracle.runtimeVerified,false);
  const native=synthesizeVibe59StateMachine({machine,target:'roblox'});
  assert.match(native.source,/local function handleEnemyEvent\(eventName\)/);
  assert.match(native.source,/enemyState == "idle"/);
  for(const variant of ['chain','switch']){
    const js=synthesizeVibe59StateMachine({machine,target:'web',variant});
    const sandbox={enemyState:'idle',distance:9,speed:2,stamina:4};
    vm.runInNewContext(js.source,sandbox,{timeout:1000});
    assert.equal(sandbox.handleEnemyEvent('spot'),true);
    assert.equal(sandbox.enemyState,'chase');
    assert.equal(sandbox.speed,6);
    assert.equal(sandbox.handleEnemyEvent('close'),true);
    assert.equal(sandbox.enemyState,'attack');
    assert.equal(sandbox.stamina,3);
    assert.equal(sandbox.handleEnemyEvent('invalid'),false);
  }
});
test('Vibe5.9 blocks incorrect scenarios, duplicate transitions and illegal state changes',()=>{
  const machine={handlerName:'handleEnemyEvent',stateVariable:'enemyState',
    states:['idle','chase'],events:['spot'],
    transitions:[{from:'idle',event:'spot',to:'chase',actions:[]}]};
  const mismatch=verifyVibe59GameScenarios({machine,scenarios:[{
    initialState:{enemyState:'idle'},events:['spot'],expectedState:{enemyState:'idle'}
  }]});
  assert.equal(mismatch.pass,false);
  assert.equal(mismatch.counterexamples[0].differences[0].field,'enemyState');
  assert.throws(()=>synthesizeVibe59StateMachine({machine:{...machine,
    transitions:[...machine.transitions,...machine.transitions]}}),/VIBE59_MACHINE_AMBIGUOUS_TRANSITION/);
  assert.throws(()=>synthesizeVibe59StateMachine({machine:{...machine,handlerName:'unsafe()'}}),
    /VIBE59_MACHINE_IDENTIFIERS/);
  assert.throws(()=>synthesizeVibe59StateMachine({machine:{...machine,stateVariable:'monster.state'}}),
    /VIBE59_MACHINE_IDENTIFIERS/);
  assert.throws(()=>synthesizeVibe59StateMachine({machine:{...machine,handlerName:'while'}}),
    /VIBE59_MACHINE_IDENTIFIERS/);
  assert.throws(()=>synthesizeVibe59StateMachine({machine:{...machine,transitions:[
    {...machine.transitions[0],actions:[{action:'assign',output:'enemyState',
      value:{kind:'number',value:7}}]}]}}),/VIBE59_MACHINE_PROTECTED_STATE/);
  const rule={when:{kind:'compare',op:'lte',left:{kind:'ref',name:'hp'},
    right:{kind:'number',value:30}},then:[
      {action:'assign',output:'mode',value:{kind:'number',value:2}}]};
  const failed=verifyVibe59GameScenarios({rule,scenarios:[
    {name:'wrong requirement',initialState:{hp:20},expectedState:{mode:1}}
  ]});
  assert.equal(failed.pass,false);
});
test('Vibe5.9 generated game event handler passes existing scoped candidate contract',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/v59-machine');
  const file=path.join(root,'enemy.js');
  write(file,'let enemyState="idle";\nfunction enemyEvent(eventName){return false;}\n');
  const before=fs.readFileSync(file,'utf8');
  const machine={handlerName:'enemyEvent',stateVariable:'enemyState',
    states:['idle','chase'],events:['spot'],transitions:[{
      from:'idle',event:'spot',to:'chase',actions:[]}]};
  const req={ownerApproved:true,path:'enemy.js',find:'function enemyEvent(eventName){return false;}',
    machine,scenarios:[{name:'spot',initialState:{enemyState:'idle'},events:['spot'],
      expectedState:{enemyState:'chase'},expectedConsumed:[true]}]};
  const args={sourceRoot:root,responsibleFiles:['enemy.js'],target:'web'};
  const candidate=createVibe59CodeCandidate({order:{vibe59CodeRequest:req},...args});
  assert.equal(candidate.vibe59CodeKind,'STATE_MACHINE');
  assert.equal(candidate.vibe59TestPlan.pass,true);
  assert.equal(fs.readFileSync(file,'utf8'),before);
  assert.match(candidate.edits[0].replace,/function enemyEvent/);
  const alt=createVibe59CodeCandidate({order:{
    vibe59CodeRequest:{...req,codegenVariant:'switch'}},...args});
  assert.match(alt.edits[0].replace,/switch \(enemyState\)/);
  assert.throws(()=>createVibe59CodeCandidate({order:{
    vibe59CodeRequest:{...req,scenarios:[{...req.scenarios[0],
      expectedState:{enemyState:'idle'}}]}},...args}),/VIBE59_SCENARIO_COUNTEREXAMPLE/);
});

test('Vibe5.9 replays emitted JavaScript against independent owner-state expectations',()=>{
  const rule={when:{kind:'compare',op:'lte',left:{kind:'ref',name:'hp'},
    right:{kind:'number',value:30}},
    then:[{action:'assign',output:'mode',value:{kind:'number',value:2}}],
    otherwise:[{action:'assign',output:'mode',value:{kind:'number',value:1}}]};
  const scenarios=[
    {name:'low health',initialState:{hp:30,mode:0},expectedState:{mode:2}},
    {name:'normal',initialState:{hp:31,mode:0},expectedState:{mode:1}}
  ];
  const generated=synthesizeVibe59StateLogic({rule,target:'web'});
  const replay=verifyVibe59GeneratedJavaScript({source:generated.source,rule,scenarios});
  assert.equal(replay.syntaxPass,true);
  assert.equal(replay.testsPass,true);
  assert.equal(replay.cases.length,2);
  assert.equal(replay.runtimeVerified,false);
  const broken=verifyVibe59GeneratedJavaScript({
    source:generated.source.replace('mode = 2;','mode = 9;'),rule,scenarios});
  assert.equal(broken.syntaxPass,true);
  assert.equal(broken.pass,false);
  assert.equal(broken.counterexamples[0].differences[0].field,'mode');
  const syntax=verifyVibe59GeneratedJavaScript({source:'if (',rule,scenarios});
  assert.equal(syntax.syntaxPass,false);
});
test('Vibe5.9 machine autoselect records two generated strategies and bounded replay evidence',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/v59-strategy');
  write(path.join(root,'enemy.js'),'let phase="idle";\nfunction handleStep(eventName){return false;}\n');
  const machine={handlerName:'handleStep',stateVariable:'phase',states:['idle','chase'],
    events:['spot'],transitions:[{from:'idle',event:'spot',to:'chase',actions:[]}]};
  const request={ownerApproved:true,path:'enemy.js',
    find:'function handleStep(eventName){return false;}',machine,scenarios:[
      {name:'spot',initialState:{phase:'idle'},events:['spot'],
        expectedState:{phase:'chase'},expectedConsumed:[true]}
    ]};
  const candidate=createVibe59CodeCandidate({order:{vibe59CodeRequest:request},
    sourceRoot:root,responsibleFiles:['enemy.js'],target:'web'});
  assert.equal(candidate.vibe59Strategy,'chain');
  assert.equal(candidate.vibe59StrategiesChecked.length,2);
  assert(candidate.vibe59StrategiesChecked.every(x=>x.pass===true));
  assert.equal(candidate.vibe59JsReplay.pass,true);
  assert.equal(candidate.vibe59JsReplay.runtimeVerified,false);
});

test('Vibe5.9 generates boundary checks without inventing game design choices',()=>{
  const rule={when:{kind:'compare',op:'lte',left:{kind:'ref',name:'hp'},
    right:{kind:'number',value:30}},
    then:[{action:'assign',output:'mode',value:{kind:'number',value:2}}],
    otherwise:[{action:'assign',output:'mode',value:{kind:'number',value:1}}]};
  const probes=generateVibe59AutonomousProbes({rule});
  assert.equal(probes.generatedCaseCount,3);
  assert.deepEqual(probes.cases.map(x=>x.initialState.hp),[29,30,31]);
  assert.equal(probes.ownerExpectationVerified,false);
  assert.equal(probes.runtimeVerified,false);
  const emitted=synthesizeVibe59StateLogic({rule,target:'web'});
  const replay=verifyVibe59GeneratedJavaScript({source:emitted.source,rule,scenarios:probes.cases});
  assert.equal(replay.pass,true);
  assert.equal(replay.cases.length,3);
  assert.equal(replay.runtimeVerified,false);
});
test('Vibe5.9 automatically tests reachable unguarded transitions and unexpected events',()=>{
  const machine={handlerName:'transition',stateVariable:'state',
    states:['idle','running'],events:['start','stop'],
    transitions:[{from:'idle',event:'start',to:'running',
      actions:[{action:'assign',output:'speed',value:{kind:'number',value:5}}]},
      {from:'running',event:'stop',to:'idle',actions:[]}]};
  const probes=generateVibe59AutonomousProbes({machine});
  assert.equal(probes.generatedCaseCount,3);
  assert(probes.cases.some(x=>x.events[0]==='start'));
  assert(probes.cases.some(x=>x.events[0]==='__VIBE59_UNDECLARED_EVENT__'));
  assert.equal(verifyVibe59GameScenarios({machine,scenarios:probes.cases}).pass,true);
  const js=synthesizeVibe59StateMachine({machine,target:'web'});
  assert.equal(verifyVibe59GeneratedJavaScript({
    source:js.source,machine,scenarios:probes.cases}).pass,true);
});

test('Vibe5.9 Roblox recognizes RemoteEvent routing and client-side authority mistakes',()=>{
  const data=inspectVibe59RobloxCoding({responsiblePaths:['server/Combat.luau'],files:[
    {path:'server/Combat.luau',source:'remote.OnServerEvent:Connect(function(player, action) end)\nremote:FireClient(player)\nstats:SetAttribute("Health", 70)'},
    {path:'client/Hud.client.luau',source:'remote:FireServer("Attack")\nremote.OnServerEvent:Connect(function(player) end)\nlocal store=game:GetService("DataStoreService")'}
  ]});
  assert.equal(data.authority,'roblox-luau-static-analysis');
  assert.equal(data.runtimeVerified,false);
  assert.equal(data.files[0].side,'SERVER');
  assert.equal(data.files[1].side,'CLIENT');
  assert(data.files[0].events.some(x=>x.signal==='OnServerEvent'));
  assert(data.files[0].stateEffects.some(x=>x.method==='SetAttribute'));
  assert(data.files[1].calls.some(x=>x.method==='FireServer'));
  assert(data.warnings.some(x=>x.code==='SERVER_HANDLER_IN_CLIENT'));
  assert(data.warnings.some(x=>x.code==='CLIENT_DATASTORE_SERVICE'));
});
test('Vibe5.9 Roblox creates server-authoritative player-scoped Luau event code with original validation',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/source-generation');
  const file=path.join(root,'server/Combat.luau');
  write(file,'local remote=game.ReplicatedStorage.Remote\nlocal states={}\nlocal function mayAttack(player,eventName) return true end\n-- BIND');
  const machine={handlerName:'onAttack',stateVariable:'phase',states:['idle','fighting'],
    events:['hit'],transitions:[{from:'idle',to:'fighting',event:'hit',
    when:{kind:'compare',op:'gt',left:{kind:'ref',name:'stamina'},
      right:{kind:'number',value:0}},
    actions:[{action:'subtract',output:'stamina',value:{kind:'number',value:1}}]}]};
  const request={ownerApproved:true,path:'server/Combat.luau',find:'-- BIND',machine,
    robloxServerAction:{remoteVariable:'remote',playerStateTable:'states',authorizeFunction:'mayAttack'},
    scenarios:[{name:'hit',initialState:{phase:'idle',stamina:2},
      events:['hit'],expectedState:{phase:'fighting',stamina:1},expectedConsumed:[true]}]};
  const args={sourceRoot:root,responsibleFiles:['server/Combat.luau'],target:'roblox'};
  const before=fs.readFileSync(file,'utf8');
  const candidate=createVibe59CodeCandidate({order:{vibe59CodeRequest:request},...args});
  assert.equal(candidate.vibe59CodeKind,'ROBLOX_SERVER_ACTION');
  assert.equal(candidate.vibe59RobloxSafety.perPlayerState,true);
  assert.equal(candidate.vibe59TestPlan.pass,true);
  assert.equal(candidate.runtimeVerified,false);
  assert.deepEqual(candidate.newFiles,[]);
  assert.equal(fs.readFileSync(file,'utf8'),before);
  assert.match(candidate.edits[0].replace,/remote.OnServerEvent:Connect\(function\(player, eventName\)/);
  assert.match(candidate.edits[0].replace,/not mayAttack\(player, eventName\)/);
  assert.match(candidate.edits[0].replace,/local state = states\[player\]/);
  assert.match(candidate.edits[0].replace,/state.stamina = \(state.stamina - 1\)/);
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,
    robloxServerAction:{...request.robloxServerAction,authorizeFunction:'unknown'}}},...args}),
    /VIBE59_ROBLOX_EXISTING_BINDING_REQUIRED/);
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,
    robloxServerAction:{...request.robloxServerAction,remoteVariable:'remote;evil()'}}},...args}),
    /VIBE59_ROBLOX_BAD_IDENTIFIER/);
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{...request,
    scenarios:[{...request.scenarios[0],expectedState:{phase:'idle'}}]}},...args}),
    /VIBE59_SCENARIO_COUNTEREXAMPLE/);
});
test('Vibe5.9 Roblox refuses client source and second handler for the same server remote',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/safe-remote');
  const file=path.join(root,'server/Actions.luau');
  write(file,'local remote=game.ReplicatedStorage.Remote\nlocal states={}\nlocal function grant(player,eventName) return true end\n-- SLOT');
  const machine={handlerName:'onEvent',stateVariable:'mode',states:['idle','active'],
    events:['go'],transitions:[{from:'idle',to:'active',event:'go',actions:[]}]};
  const spec={ownerApproved:true,path:'server/Actions.luau',find:'-- SLOT',machine,
    robloxServerAction:{remoteVariable:'remote',playerStateTable:'states',authorizeFunction:'grant'},
    scenarios:[{name:'go',initialState:{mode:'idle'},events:['go'],expectedState:{mode:'active'}}]};
  const args={sourceRoot:root,responsibleFiles:['server/Actions.luau'],target:'roblox'};
  write(file,fs.readFileSync(file,'utf8').replace('-- SLOT',
    'remote.OnServerEvent:Connect(function(player) end)\n-- SLOT'));
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:spec},...args}),
    /VIBE59_ROBLOX_DUPLICATE_REMOTE_HANDLER/);
  const client=path.join(root,'client/Actions.client.luau');
  write(client,'local remote=1\nlocal states={}\nlocal function grant() end\n-- SLOT');
  assert.throws(()=>createVibe59CodeCandidate({order:{vibe59CodeRequest:{
    ...spec,path:'client/Actions.client.luau'}},
    sourceRoot:root,responsibleFiles:['client/Actions.client.luau'],target:'roblox'}),
    /VIBE59_ROBLOX_SERVER_SOURCE_REQUIRED/);
});
test('Roblox exploration sends Luau remotes and server responsibility to the coding worker',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/luau-intelligence');
  write(path.join(root,'server/Combat.luau'),
    'local remote=game.ReplicatedStorage.Remote\nremote.OnServerEvent:Connect(function(player, action) end)\n');
  const order={run:true,taskId:'roblox-code-intelligence',gameId:'luau-intelligence',
    target:'roblox',goal:'combat RemoteEvent',source:{root:'roblox-games/luau-intelligence',
      responsibleFiles:['roblox-games/luau-intelligence/server/Combat.luau'],ignoredPaths:[]},
    workPackage:{id:'robot',sharedContext:{diagnosticEvidence:[]}}};
  const handoff=exploreVibe2WorkOrder({cwd,order});
  assert.equal(handoff.robloxCoding.authority,'roblox-luau-static-analysis');
  assert(handoff.robloxCoding.files.some(x=>x.path==='server/Combat.luau'&&x.side==='SERVER'));
  assert.match(explorationGuidance(handoff),/Vibe5\.9 Roblox 책임 경로=/);
  assert.deepEqual(handoff.responsibleFiles,['server/Combat.luau']);
  assert.equal(handoff.sourceWrite,false);
});

test('static dependency parser identifies ESM, CommonJS and Roblox Luau sibling/parent modules',()=>{
  assert.deepEqual(extractVibeSourceImportRefs([
    "import {hit} from './combat.js';",
    "export {save} from '../save/store.js';",
    "import './boot.js';",
    "const legacy = require('./legacy');",
    "const optional = import('./async.js');"
  ].join('\n'),'web'),['../save/store.js','./async.js','./boot.js','./combat.js','./legacy']);
  const luau=[
    'local Combat = require(script.Parent.Combat)',
    'local Assets = require(script.Parent.Parent.Assets)',
    'local Skills = require(script.Parent:WaitForChild("Skills"))',
    'local Effects = require(script.Parent.Parent.shared.Effects)',
    'return Combat'
  ].join('\n');
  assert.deepEqual(extractVibeSourceImportRefs(luau,'roblox'),['../Assets','../shared/Effects','./Combat','./Skills']);
  assert.deepEqual(extractVibeSourceImportRefs(luau,'web'),[]);
});


test('Roblox module import parser follows nested WaitForChild and mixed dotted chains without guessed modules',()=>{
  const luau=[
    'local Inventory = require(script.Parent.Parent.shared:WaitForChild("Items"):WaitForChild("Inventory"))',
    "local Rewards = require(script.Parent:WaitForChild('Modules').Rewards)",
    'local Config = require(script.Parent.Parent.shared.Modules:WaitForChild("Config"))',
    'local Deep = require(script.Parent.Parent.Parent.Library.Runtime)',
    '-- require(script.Parent.FakeComment)',
    'return Inventory'
  ].join('\n');
  assert.deepEqual(extractVibeSourceImportRefs(luau,'roblox'),[
    '../../Library/Runtime','../shared/Items/Inventory','../shared/Modules/Config',
    './Modules/Rewards'
  ]);
  assert.deepEqual(extractVibeSourceImportRefs(luau,'web'),[]);
});

test('Luau module graph ignores fake requires in comments while preserving literal paths',()=>{
  const source=[
    '-- require(script.Parent.DecoyOne)',
    '--[[ require(script.Parent.DecoyTwo) ]]',
    '--[=[ require(script.Parent.DecoyThree) ]=]',
    'local text = "require(script.Parent.DecoyString)"',
    'local More = require(script.Parent:WaitForChild("Real--Module"))',
    'local Actual = require(script.Parent.Parent.shared:WaitForChild("Inventory"))'
  ].join('\n');
  assert.deepEqual(extractVibeSourceImportRefs(source,'roblox'),[
    '../shared/Inventory'
  ]);
  assert.deepEqual(extractVibeSourceImportRefs(source,'web'),[]);
});

test('Roblox coding explorer prioritizes exact required ModuleScripts among decoy modules without widening write scope',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/module-routing');
  const mainPath='client/Main.client.luau',modulePath='shared/Modules/Actions.luau';
  const source=[
    'local Actions = require(script.Parent.Parent.shared:WaitForChild("Modules"):WaitForChild("Actions"))',
    'local function performAction() return Actions.Run() end'
  ].join('\n')+'\n';
  write(path.join(root,mainPath),source);
  write(path.join(root,modulePath),'local Actions={}; function Actions.Run() return true end; return Actions\n');
  for(let i=0;i<20;i++)
    write(path.join(root,'shared/Unused'+String(i).padStart(2,'0')+'.luau'),
      'local M={}; function M.Noop() return 0 end; return M\n');
  const order={run:true,taskId:'roblox-nested-module',gameId:'module-routing',target:'roblox',
    goal:'repair the main input path with the existing ModuleScript',
    source:{root:'roblox-games/module-routing',responsibleFiles:['roblox-games/module-routing/'+mainPath],ignoredPaths:[]},
    workPackage:{id:'module-routing',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.ok(out.relatedFiles.some(row=>row.path===modulePath),'actual required module must beat unrelated files');
  assert.ok(out.sourceDependencies.some(row=>row.path===modulePath)
    ||out.sourceImpact.impactedSources.some(row=>row.path===modulePath)
    ||out.contextFiles.includes(modulePath),'required module must enter coding context');
  assert.deepEqual(out.responsibleFiles,[mainPath]);
  assert.deepEqual(out.editContract.allowedResponsibleFiles,[mainPath]);
  assert.equal(out.sourceWrite,false);
  assert.equal(fs.readFileSync(path.join(root,mainPath),'utf8'),source);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('Roblox coding engine follows three actual module hops and prioritizes source code over decoys',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/module-depth');
  const original=[
    'local Service = require(script.Parent.Parent.shared.Service)',
    'local function openInventory() return Service.Get() end'
  ].join('\n')+'\n';
  write(path.join(root,'client/Inventory.client.luau'),original);
  write(path.join(root,'shared/Service.luau'),
    'local Provider=require(script.Parent.internal.Provider); return Provider\n');
  write(path.join(root,'shared/internal/Provider.luau'),
    'local Reader=require(script.Parent.data.Reader); return Reader\n');
  write(path.join(root,'shared/internal/data/Reader.luau'),
    'local Reader={}; function Reader.Get() return true end; return Reader\n');
  for(let i=0;i<55;i++)write(path.join(root,'shared/Noise'+String(i).padStart(2,'0')+'.luau'),
    'local M={}; function M.Noop() return 0 end; return M\n');
  const order={run:true,taskId:'module-deep-coding',gameId:'module-depth',target:'roblox',
    goal:'repair openInventory and follow existing source owner call chain',
    source:{root:'roblox-games/module-depth',
      responsibleFiles:['roblox-games/module-depth/client/Inventory.client.luau'],ignoredPaths:[]},
    workPackage:{id:'module-depth',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.deepEqual(out.robloxModuleGraph.modules.map(row=>[row.path,row.depth]),[
    ['shared/Service.luau',1],
    ['shared/internal/Provider.luau',2],
    ['shared/internal/data/Reader.luau',3]
  ]);
  assert.ok(out.contextFiles.includes('shared/internal/data/Reader.luau'));
  assert.equal(out.robloxModuleGraph.sourceWrite,false);
  assert.equal(out.robloxModuleGraph.runtimeVerified,false);
  assert.deepEqual(out.editContract.allowedResponsibleFiles,['client/Inventory.client.luau']);
  assert.match(explorationGuidance(out),/Roblox 기존 모듈 연결=/);
  assert.equal(fs.readFileSync(path.join(root,'client/Inventory.client.luau'),'utf8'),original);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('Roblox coding engine does not guess ambiguous sibling ModuleScripts or reuse stale module evidence',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/ambiguous-module');
  write(path.join(root,'client/Start.client.luau'),
    'local Choice=require(script.Parent.Parent.shared.Choice); return Choice\n');
  write(path.join(root,'shared/Choice.luau'),'return {chosen = 1}\n');
  write(path.join(root,'shared/Choice/init.luau'),'return {chosen = 2}\n');
  const order={run:true,taskId:'module-ambiguous',gameId:'ambiguous-module',target:'roblox',
    goal:'inspect ambiguous existing module reference',
    source:{root:'roblox-games/ambiguous-module',
      responsibleFiles:['roblox-games/ambiguous-module/client/Start.client.luau'],ignoredPaths:[]},
    workPackage:{id:'module-ambiguous',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.equal(out.robloxModuleGraph.modules.length,0);
  assert.equal(out.robloxModuleGraph.unresolved[0]?.reason,'AMBIGUOUS');
  assert.deepEqual(out.editContract.allowedResponsibleFiles,['client/Start.client.luau']);
  const handoff=path.join(cwd,'.vibe2/exploration.json'),old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE=handoff;
  try{
    write(handoff,JSON.stringify({...out,robloxModuleGraph:undefined}));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
    write(handoff,JSON.stringify(out));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=old;
    fs.rmSync(cwd,{recursive:true,force:true});
  }
});

test('open-source-inspired repository map ranks actual Roblox owner and required modules over decoys',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/ranked-map');
  const owner='client/Controller.client.luau',module='shared/Combat.luau';
  const original=[
    'local Combat=require(script.Parent.Parent.shared.Combat)',
    'local function handleCombatInput() return Combat.Attack() end',
    'return handleCombatInput()'
  ].join('\n')+'\n';
  write(path.join(root,owner),original);
  write(path.join(root,module),[
    'local Combat={}',
    'function Combat.Attack() return true end',
    'function Combat.Block() return false end',
    'return Combat'
  ].join('\n')+'\n');
  for(let i=0;i<36;i++)write(path.join(root,'shared/Unrelated'+String(i).padStart(2,'0')+'.luau'),
    'local Ignore={}; function Ignore.Decoy() return 0 end; return Ignore\n');
  const order={run:true,taskId:'ranked-code-map',gameId:'ranked-map',target:'roblox',
    goal:'repair handleCombatInput and Combat.Attack behavior using existing ModuleScript',
    source:{root:'roblox-games/ranked-map',responsibleFiles:['roblox-games/ranked-map/'+owner],ignoredPaths:[]},
    workPackage:{id:'ranked-code-map',sharedContext:{diagnosticEvidence:[]}}};
  const result=exploreVibe2WorkOrder({cwd,order}),map=result.codingRepoMap;
  assert.equal(map.version,1);
  assert.equal(map.method,'PERSONALIZED_DEPENDENCY_RANKED_SYMBOL_MAP');
  assert.equal(map.sourceWrite,false);
  assert.equal(map.runtimeVerified,false);
  assert.ok(map.bytes<=map.maxBytes&&map.maxBytes===2400);
  assert.ok(map.entries.some(row=>row.path===owner&&row.symbol==='handleCombatInput'&&row.editable));
  assert.ok(map.entries.some(row=>row.path===module&&row.symbol==='Combat.Attack'&&!row.editable));
  assert.ok(map.entries.every(row=>[owner,module].includes(row.path)));
  assert.match(explorationGuidance(result),/BOUNDED ROBLOX CODE MAP/);
  assert.match(explorationGuidance(result),/CODE_MAP shared\/Combat\.luau::Combat\.Attack@/);
  assert.deepEqual(result.editContract.allowedResponsibleFiles,[owner]);
  assert.equal(fs.readFileSync(path.join(root,owner),'utf8'),original);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('Roblox repository map remains bounded on many symbols and stale cached maps are not reused',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/map-limit'),owner='server/Controller.server.luau';
  const functions=Array.from({length:90},(_,i)=>
    'local function action'+String(i).padStart(2,'0')+'() return '+i+' end').join('\n');
  write(path.join(root,owner),functions+'\n');
  for(let i=0;i<30;i++)write(path.join(root,'server/Unused'+i+'.luau'),
    'local function unused(){return 5} end\n');
  const order={run:true,taskId:'bounded-repo-map',gameId:'map-limit',target:'roblox',
    goal:'change action42 only and preserve other actions',
    source:{root:'roblox-games/map-limit',responsibleFiles:['roblox-games/map-limit/'+owner],ignoredPaths:[]},
    workPackage:{id:'map-limit',sharedContext:{diagnosticEvidence:[]}}};
  const first=exploreVibe2WorkOrder({cwd,order}),map=first.codingRepoMap;
  assert.ok(map.entries.length<=28);
  assert.ok(map.bytes<=2400);
  assert.ok(map.entries.filter(row=>row.path===owner).length<=8);
  assert.ok(map.entries.some(row=>row.symbol==='action42'),'goal-owned function must rank above unrelated symbols');
  assert.ok(map.entries.every(row=>row.editable===true));
  const artifact=path.join(cwd,'.vibe2/map.json'),old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE=artifact;
  try{
    write(artifact,JSON.stringify({...first,codingRepoMap:undefined}));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
    write(artifact,JSON.stringify(first));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=old;
    fs.rmSync(cwd,{recursive:true,force:true});
  }
});

test('Roblox coding engine grounds callable ModuleScript API in actual returned table functions',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/module-api');
  const start='client/Main.client.luau',module='shared/Inventory.luau';
  const source='local Inventory = require(script.Parent.Parent.shared.Inventory)\nreturn Inventory.Open()\n';
  const moduleSource=[
    'local Inventory = {}',
    'local Private = {}',
    'function Inventory.Open() return true end',
    'function Inventory:Close() return false end',
    'function Private.Secret() return true end',
    'local function LocalOnly() return true end',
    'return Inventory'
  ].join('\n')+'\n';
  write(path.join(root,start),source);
  write(path.join(root,module),moduleSource);
  const order={run:true,taskId:'roblox-api-proof',gameId:'module-api',target:'roblox',
    goal:'use already available Inventory module API instead of inventing a new method',
    source:{root:'roblox-games/module-api',
      responsibleFiles:['roblox-games/module-api/'+start],ignoredPaths:[]},
    workPackage:{id:'module-api',sharedContext:{diagnosticEvidence:[]}}};
  const report=exploreVibe2WorkOrder({cwd,order});
  const entry=report.robloxModuleGraph.moduleApi.find(row=>row.path===module);
  assert.equal(entry.returnedTable,'Inventory');
  assert.deepEqual(entry.methods,['Open','Close']);
  assert.equal(entry.evidence,'STATIC_RETURNED_TABLE');
  assert.equal(entry.sourceWrite,false);
  assert.equal(entry.runtimeVerified,false);
  assert.match(explorationGuidance(report),/Inventory\.luau:Open\/Close/);
  assert.deepEqual(report.editContract.allowedResponsibleFiles,[start]);
  assert.equal(fs.readFileSync(path.join(root,module),'utf8'),moduleSource);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('Roblox module coding engine keeps dynamically returned APIs unproven, not invented',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/module-api-dynamic');
  write(path.join(root,'client/Main.client.luau'),
    'local API=require(script.Parent.Parent.shared.Dynamic)\nreturn API.Execute()\n');
  write(path.join(root,'shared/Dynamic.luau'),[
    'local Dynamic = {}',
    'function Dynamic.Execute() return true end',
    'return makeDynamicApi(Dynamic)'
  ].join('\n')+'\n');
  const order={run:true,taskId:'dynamic-api-proof',gameId:'module-api-dynamic',target:'roblox',
    goal:'inspect existing API without declaring dynamic return proven',
    source:{root:'roblox-games/module-api-dynamic',
      responsibleFiles:['roblox-games/module-api-dynamic/client/Main.client.luau'],ignoredPaths:[]},
    workPackage:{id:'module-api-dynamic',sharedContext:{diagnosticEvidence:[]}}};
  const report=exploreVibe2WorkOrder({cwd,order}),entry=report.robloxModuleGraph.moduleApi[0];
  assert.equal(entry.path,'shared/Dynamic.luau');
  assert.deepEqual(entry.methods,[]);
  assert.equal(entry.evidence,'EXPORT_SHAPE_UNPROVEN');
  assert.equal(report.robloxModuleGraph.sourceWrite,false);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('open-source inspired repository rank keeps three-hop Roblox callers ahead of lexical decoys',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/repo-ranking');
  const owner='shared/Inventory.luau',source='local Inventory={}\nfunction Inventory.Get() return true end\nreturn Inventory\n';
  write(path.join(root,owner),source);
  write(path.join(root,'client/Hud.luau'),'local Inv=require(script.Parent.Parent.shared.Inventory)\nreturn Inv.Get()\n');
  write(path.join(root,'client/Panel.luau'),'local Hud=require(script.Parent.Hud)\nreturn Hud\n');
  write(path.join(root,'client/Screen.luau'),'local Panel=require(script.Parent.Panel)\nreturn Panel\n');
  for(let i=0;i<24;i++)write(path.join(root,'shared/InventoryNoise'+String(i).padStart(2,'0')+'.luau'),
    'local function noisy() return Get() end\nreturn noisy\n');
  const order={run:true,taskId:'repo-ranking',gameId:'repo-ranking',target:'roblox',
    goal:'fix Inventory Get and all linked player HUD functions',
    source:{root:'roblox-games/repo-ranking',
      responsibleFiles:['roblox-games/repo-ranking/'+owner],ignoredPaths:[]},
    workPackage:{id:'repo-ranking',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.equal(out.sourceLinkEvidence.method,'VERIFIED_3_HOP_DEPENDENCY_PRESELECTION');
  assert.equal(out.sourceLinkEvidence.maxDepth,3);
  assert.equal(out.sourceLinkEvidence.observedLinkCount,3);
  assert.ok(out.sourceLinkEvidence.paths.some(row=>row.path==='client/Screen.luau'));
  assert.ok(out.contextFiles.includes('client/Hud.luau'));
  assert.ok(out.contextFiles.includes('client/Panel.luau'));
  assert.ok(out.contextFiles.includes('client/Screen.luau'),
    'exact third-hop importer should not be evicted by namesake code');
  assert.deepEqual(out.editContract.allowedResponsibleFiles,[owner]);
  assert.equal(out.sourceWrite,false);
  assert.equal(out.sourceLinkEvidence.sourceWrite,false);
  assert.match(explorationGuidance(out),/검증된 의존 코드=/);
  assert.equal(fs.readFileSync(path.join(root,owner),'utf8'),source);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('repository rank rejects ambiguous Roblox module basenames without guessing',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/repo-ambiguous');
  write(path.join(root,'shared/Combat.luau'),'local Combat={}\nfunction Combat.Hit() return true end\nreturn Combat\n');
  write(path.join(root,'shared/Combat/init.luau'),'return {Hit=function() return false end}\n');
  write(path.join(root,'client/Ambiguous.luau'),
    'local Combat=require(script.Parent.Parent.shared.Combat)\nreturn Combat.Hit()\n');
  const order={run:true,taskId:'repo-ambiguous',gameId:'repo-ambiguous',target:'roblox',
    goal:'inspect Combat without speculative module choice',
    source:{root:'roblox-games/repo-ambiguous',
      responsibleFiles:['roblox-games/repo-ambiguous/shared/Combat.luau'],ignoredPaths:[]},
    workPackage:{id:'repo-ambiguous',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.equal(out.sourceLinkEvidence.observedLinkCount,0);
  assert.deepEqual(out.sourceLinkEvidence.paths,[]);
  assert.deepEqual(out.editContract.allowedResponsibleFiles,['shared/Combat.luau']);
  assert.equal(out.sourceLinkEvidence.authorityExpanded,false);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('focused dependency rank discovers multi-hop Web module tests without expanding edit scope',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/repo-ranking-web');
  const owner='src/core.js';
  write(path.join(root,owner),'export function getScore(){return 5}\n');
  write(path.join(root,'src/ui.js'),"import {getScore} from './core.js'; export function render(){return getScore()}\n");
  write(path.join(root,'src/main.js'),"import {render} from './ui.js'; export function start(){return render()}\n");
  write(path.join(root,'qa/start.test.js'),"import {start} from '../src/main.js'; if(start()!==5) throw Error('regression')\n");
  for(let i=0;i<25;i++)write(path.join(root,'src/getScoreNoise'+i+'.js'),
    'export function noise(){return getScore()}\n');
  const order={run:true,taskId:'repo-web-rank',gameId:'repo-ranking-web',target:'web',
    goal:'repair getScore and related UI integration regression',
    source:{root:'web-games/repo-ranking-web',responsibleFiles:['web-games/repo-ranking-web/'+owner],ignoredPaths:[]},
    workPackage:{id:'repo-web-rank',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.ok(out.sourceLinkEvidence.observedLinkCount>=3);
  assert.ok(out.sourceLinkEvidence.paths.some(row=>row.path==='src/main.js'));
  assert.ok(out.testTargets.includes('qa/start.test.js'));
  assert.deepEqual(out.editContract.allowedResponsibleFiles,[owner]);
  assert.equal(out.sourceWrite,false);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('Roblox module reverse dependencies find importers with alias calls and preserve reservation',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/module-reverse');
  const modulePath='shared/Inventory.luau';
  write(path.join(root,modulePath),'local Inventory={}; function Inventory.Get() return 1 end; return Inventory\n');
  write(path.join(root,'client/Hud.client.luau'),
    'local Inv = require(script.Parent.Parent.shared:WaitForChild("Inventory")); return Inv.Get()\n');
  write(path.join(root,'server/Store.server.luau'),
    'local Alias = require(script.Parent.Parent.shared.Inventory); return Alias.Get()\n');
  for(let i=0;i<18;i++)write(path.join(root,'client/Decoy'+i+'.luau'),
    'local T={}; function T.Noop() return 0 end; return T\n');
  const order={run:true,taskId:'roblox-module-reverse',gameId:'module-reverse',target:'roblox',
    goal:'repair original inventory module behavior',
    source:{root:'roblox-games/module-reverse',responsibleFiles:['roblox-games/module-reverse/'+modulePath],ignoredPaths:[]},
    workPackage:{id:'module-reverse',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.ok(out.relatedFiles.some(row=>row.path==='client/Hud.client.luau'));
  assert.ok(out.relatedFiles.some(row=>row.path==='server/Store.server.luau'));
  assert.deepEqual(out.editContract.allowedResponsibleFiles,[modulePath]);
  assert.equal(out.sourceWrite,false);
  fs.rmSync(cwd,{recursive:true,force:true});
});

test('relevant regression after eight decoy tests still wins through observed import dependencies',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/deep-test-discovery');
  write(path.join(root,'src/core.js'),'export function applyPatch(){return 17;}\n');
  write(path.join(root,'src/wrapper.js'),
    "import {applyPatch} from './core.js'; export function run(){return applyPatch()}\n");
  for(let i=0;i<12;i++)write(path.join(root,'qa/core-decoy-'+String(i).padStart(2,'0')+'.test.js'),
    'export function unrelated(){return 2;}\n');
  write(path.join(root,'qa/zz-functional.test.js'),
    "import {run} from '../src/wrapper.js'; if(run()!==17) throw Error('broken');\n");
  const order={run:true,taskId:'deep-tests',gameId:'deep-test-discovery',target:'web',goal:'fix core',
    source:{root:'web-games/deep-test-discovery',
      responsibleFiles:['web-games/deep-test-discovery/src/core.js'],ignoredPaths:[]},
    workPackage:{id:'deep-test-pkg',sharedContext:{diagnosticEvidence:[]}}};
  const result=exploreVibe2WorkOrder({cwd,order});
  assert(result.impactScanCoverage.testCandidatesConsidered>=13);
  assert.equal(result.sourceWrite,false);
  assert(result.sourceImpact.affectedTests.some(x=>x.path==='qa/zz-functional.test.js'));
  assert.equal(result.testTargets[0],'qa/zz-functional.test.js');
  assert.deepEqual(result.responsibleFiles,['src/core.js']);
  assert(!result.editContract.allowedResponsibleFiles.includes('qa/zz-functional.test.js'));
});

test('cached exploration cannot carry changed owner goal or responsibility into another implementation',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/order-fingerprint');
  write(path.join(root,'src/combat.js'),'export function attack(){return 1;}\n');
  write(path.join(root,'src/ui.js'),'export function render(){return 1;}\n');
  const order={run:true,taskId:'same-id',gameId:'order-fingerprint',target:'web',
    goal:'fix combat',source:{root:'web-games/order-fingerprint',
      responsibleFiles:['web-games/order-fingerprint/src/combat.js'],ignoredPaths:[]},
    selectedTask:{goal:'fix combat',evidence:['original-bug']},
    workPackage:{id:'fingerprint-package',sharedContext:{diagnosticEvidence:[]}}};
  const saved=exploreVibe2WorkOrder({cwd,order});
  assert.equal(saved.impactAnalysisSchemaVersion,6);
  assert.equal(saved.orderFingerprint,explorationOrderFingerprint(order));
  const artifact=path.join(cwd,'.vibe2/fingerprint.json');
  const old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE=artifact;
  write(artifact,JSON.stringify(saved));
  try{
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    const changedGoal={...order,goal:'fix the save load flow'};
    const reevaluated=exploreVibe2WorkOrder({cwd,order:changedGoal});
    assert.equal(reevaluated.reused,false);
    assert.notEqual(reevaluated.orderFingerprint,saved.orderFingerprint);
    const changedOwner={...order,source:{...order.source,
      responsibleFiles:['web-games/order-fingerprint/src/ui.js']}};
    const another=exploreVibe2WorkOrder({cwd,order:changedOwner});
    assert.equal(another.reused,false);
    assert.deepEqual(another.responsibleFiles,['src/ui.js']);
    const changedEvidence={...order,selectedTask:{...order.selectedTask,evidence:['different-failure']}};
    assert.equal(exploreVibe2WorkOrder({cwd,order:changedEvidence}).reused,false);
    const changedIgnore={...order,source:{...order.source,ignoredPaths:['src/ui.js']}};
    assert.equal(exploreVibe2WorkOrder({cwd,order:changedIgnore}).reused,false);
    const tampered={...saved,orderFingerprint:'missing-order-check'};
    write(artifact,JSON.stringify(tampered));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=old;
  }
});

test('saturated read-only source scan is reported and cannot reuse an incomplete impact graph',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/bounded-scan');
  write(path.join(root,'src/index.js'),'export function attack(){return 1;}\n');
  for(let i=0;i<181;i++)
    write(path.join(root,'src/module-'+String(i).padStart(3,'0')+'.js'),
      'export const value = '+i+';\n');
  const order={run:true,taskId:'bounded-scan',gameId:'bounded-scan',target:'web',
    goal:'fix attack',source:{root:'web-games/bounded-scan',
      responsibleFiles:['web-games/bounded-scan/src/index.js'],ignoredPaths:[]},
    workPackage:{id:'bounded-scan-pkg',sharedContext:{diagnosticEvidence:[]}}};
  const first=exploreVibe2WorkOrder({cwd,order});
  assert.equal(first.impactScanCoverage.scanLimitReached,true);
  assert.equal(first.fileDigests.length,180);
  assert.equal(first.sourceWrite,false);
  assert.match(explorationGuidance(first),/파일 스캔 상한 도달/);
  const file=path.join(cwd,'.vibe2/bounded.json'),old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE=file;
  try{
    write(file,JSON.stringify(first));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=old;
  }
});

test('exploration cache invalidates QA-only changes and requires complete impact digest coverage',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/cache-impact');
  write(path.join(root,'src/combat.js'),'export function hit(){ return 1; }\n');
  write(path.join(root,'src/weapon.js'),"import {hit} from './combat.js'; export function attack(){return hit()}\n");
  const testFile=path.join(root,'qa/weapon.test.js');
  write(testFile,"import {attack} from '../src/weapon.js'; if(attack()!==1)throw Error('damage');\n");
  const order={run:true,taskId:'cache-impact',gameId:'cache-impact',target:'web',goal:'combat hit',
    source:{root:'web-games/cache-impact',responsibleFiles:['web-games/cache-impact/src/combat.js'],ignoredPaths:[]},
    workPackage:{id:'cache-impact-wp',sharedContext:{diagnosticEvidence:[]}}};
  const first=exploreVibe2WorkOrder({cwd,order});
  assert.equal(first.impactAnalysisSchemaVersion,6);
  assert.equal(first.impactScanCoverage.runtimeVerified,false);
  assert(first.fileDigests.some(row=>row.path==='qa/weapon.test.js'));
  const artifact=path.join(cwd,'.vibe2/exploration.json');
  write(artifact,JSON.stringify(first));
  const old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE=artifact;
  try{
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    write(testFile,fs.readFileSync(testFile,'utf8')+'// new regression\n');
    const changed=exploreVibe2WorkOrder({cwd,order});
    assert.equal(changed.reused,false);
    assert.notEqual(changed.reuseKey,first.reuseKey);
    assert.equal(changed.sourceWrite,false);
    write(artifact,JSON.stringify({...changed,impactAnalysisSchemaVersion:1}));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=old;
  }
});

test('Roblox module impact identifies required sibling Luau and native test without widening write scope',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'roblox-games/rig');
  write(path.join(root,'shared/Combat.luau'),'local Combat={}; function Combat.Hit() return true end; return Combat\n');
  write(path.join(root,'shared/Effects.luau'),
    'local Combat=require(script.Parent.Combat); function EffectsAttack() return Combat.Hit() end\n');
  write(path.join(root,'qa/combat.test.luau'),
    'local Effects=require(script.Parent.Parent.shared.Effects); assert(true)\n');
  const order={run:true,taskId:'roblox-impact',gameId:'rig',target:'roblox',goal:'Combat Hit motion',
    source:{root:'roblox-games/rig',responsibleFiles:['roblox-games/rig/shared/Combat.luau'],ignoredPaths:[]},
    workPackage:{id:'rig-wp',sharedContext:{diagnosticEvidence:[]}}};
  const handoff=exploreVibe2WorkOrder({cwd,order});
  assert.equal(handoff.sourceImpact.runtimeVerified,false);
  assert.equal(handoff.impactAnalysisSchemaVersion,6);
  assert(handoff.sourceImpact.impactedSources.some(row=>row.path==='shared/Effects.luau'));
  assert(handoff.sourceImpact.affectedTests.some(row=>row.path==='qa/combat.test.luau'));
  assert.deepEqual(handoff.responsibleFiles,['shared/Combat.luau']);
  assert(!handoff.editContract.allowedResponsibleFiles.includes('shared/Effects.luau'));
});

test('exploration cache invalidates added and edited previously unrelated modules',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/inventory-scan');
  write(path.join(root,'src/combat.js'),'export function attack(){ return 5; }\n');
  write(path.join(root,'src/helper.js'),'export function unrelated(){ return 1; }\n');
  const order={run:true,taskId:'scan-inventory',gameId:'inventory-scan',target:'web',goal:'attack bug',
    source:{root:'web-games/inventory-scan',responsibleFiles:['web-games/inventory-scan/src/combat.js'],ignoredPaths:[]},
    workPackage:{id:'scan-wp',sharedContext:{diagnosticEvidence:[]}}};
  const original=exploreVibe2WorkOrder({cwd,order});
  assert.equal(original.impactAnalysisSchemaVersion,6);
  assert.equal(original.fileDigests.length,2);
  const artifact=path.join(cwd,'.vibe2/scanned.json');
  const old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE=artifact;
  try{
    write(artifact,JSON.stringify(original));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    write(path.join(root,'src/helper.js'),'export function helper(){ return attack(); }\n');
    const changed=exploreVibe2WorkOrder({cwd,order});
    assert.equal(changed.reused,false);
    assert(changed.sourceImpact.impactedSources.some(row=>row.path==='src/helper.js'));
    write(artifact,JSON.stringify(changed));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    write(path.join(root,'qa/combat.test.js'),
      "import {attack} from '../src/combat.js'; if(attack()!==5)throw Error('fail');\n");
    const added=exploreVibe2WorkOrder({cwd,order});
    assert.equal(added.reused,false);
    assert(added.testTargets.includes('qa/combat.test.js'));
    write(artifact,JSON.stringify(added));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    fs.unlinkSync(path.join(root,'qa/combat.test.js'));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;
    else process.env.VIBE2_EXPLORATION_FILE=old;
  }
});

test('reverse-dependent regression tests are prioritized over unrelated test path order',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/qa-priority');
  write(path.join(root,'src/combat.js'),'export function attack(){return 5;}\n');
  write(path.join(root,'src/player.js'),"import {attack} from './combat.js'; export function player(){return attack()}\n");
  write(path.join(root,'qa/a-unrelated.test.js'),'export function unrelated(){return 2;}\n');
  write(path.join(root,'qa/z-combat.test.js'),"import {player} from '../src/player.js'; if(player()!==5)throw Error('attack');\n");
  const order={run:true,taskId:'qa-priority',gameId:'qa-priority',target:'web',goal:'combat attack',
    source:{root:'web-games/qa-priority',responsibleFiles:['web-games/qa-priority/src/combat.js'],ignoredPaths:[]},
    workPackage:{id:'qa-priority-wp',sharedContext:{diagnosticEvidence:[]}}};
  const out=exploreVibe2WorkOrder({cwd,order});
  assert.equal(out.testTargets[0],'qa/z-combat.test.js');
  assert.equal(out.sourceWrite,false);
  assert(!out.editContract.allowedResponsibleFiles.includes('qa/z-combat.test.js'));
});

test('coding explorer uses Vibe3 reverse dependencies without mutating unrelated source',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/impact');
  write(path.join(root,'src/combat.js'),'export function resolveDamage(){ return 3; }\n');
  write(path.join(root,'src/weapon.js'),
    "import { resolveDamage } from './combat.js'; export function attack(){ return resolveDamage(); }\n");
  write(path.join(root,'qa/weapon.test.js'),
    "import { attack } from '../src/weapon.js'; if(attack()!==3) throw Error('damage');\n");
  const order={run:true,taskId:'impact-code',gameId:'impact',target:'web',goal:'combat damage fix',
    source:{root:'web-games/impact',responsibleFiles:['web-games/impact/src/combat.js'],ignoredPaths:[]},
    workPackage:{id:'impact-wp',sharedContext:{diagnosticEvidence:[]}}};
  const handoff=exploreVibe2WorkOrder({cwd,order});
  assert.equal(handoff.sourceWrite,false);
  assert.equal(handoff.sourceImpact.authority,'advisory-source-impact-only');
  assert.equal(handoff.sourceImpact.runtimeVerified,false);
  assert(handoff.sourceImpact.impactedSources.some(row=>row.path==='src/weapon.js'));
  assert(handoff.sourceImpact.affectedTests.some(row=>row.path==='qa/weapon.test.js'));
  assert.deepEqual(handoff.responsibleFiles,['src/combat.js']);
  assert(!handoff.editContract.allowedResponsibleFiles.includes('src/weapon.js'));
  assert.match(explorationGuidance(handoff),/Vibe3 연관 테스트=/);
});

test('missing source root stays blocked unless explicit Web bootstrap authority is present',()=>{
  const cwd=tempRoot();
  const blocked=workOrder();
  blocked.target='web';
  blocked.gameId='missing-web';
  blocked.source={root:'web-games/missing-web',responsibleFiles:['web-games/missing-web/index.html'],ignoredPaths:[]};
  assert.throws(()=>exploreVibe2WorkOrder({cwd,order:blocked}),/exploration source root 없음/);

  const allowed=structuredClone(blocked);
  allowed.taskId='missing-web-bootstrap';
  allowed.goal='FULL_WEB_GAME_REBUILD SOURCE_ROOT_BOOTSTRAP_ALLOWED';
  allowed.selectedTask={evidence:['source-root-bootstrap-required']};
  allowed.workerPolicy={sourceRootBootstrapAllowed:true};
  const result=exploreVibe2WorkOrder({cwd,order:allowed});
  assert.equal(result.bootstrap,true);
  assert.equal(result.sourceWrite,false);
  assert.equal(result.existingWebAssessment.strategy,'FULL_REBUILD');
  assert.deepEqual(result.responsibleFiles,['index.html']);
  assert.equal(fs.existsSync(path.join(cwd,'web-games/missing-web')),false);
});

test('missing Unity root stays blocked unless exact Unity Web bootstrap authority is present',()=>{
  const cwd=tempRoot();
  const blocked=workOrder();
  blocked.taskId='missing-unity-bootstrap-blocked';
  blocked.gameId='missing-unity';
  blocked.target='unity';
  blocked.source={
    root:'unity-games/missing-unity',
    responsibleFiles:[
      'unity-games/missing-unity/Assets/Scripts/GameCore.cs',
      'unity-games/missing-unity/Assets/Scripts/RuntimeBootstrap.cs'
    ],
    ignoredPaths:[]
  };
  assert.throws(()=>exploreVibe2WorkOrder({cwd,order:blocked}),/exploration source root 없음/);

  const allowed=structuredClone(blocked);
  allowed.taskId='missing-unity-bootstrap';
  allowed.selectedTask={evidence:['source-root-bootstrap-required','unity-web-source-root-bootstrap-required']};
  allowed.workerPolicy={sourceRootBootstrapAllowed:true};
  const result=exploreVibe2WorkOrder({cwd,order:allowed});
  assert.equal(result.bootstrap,true);
  assert.equal(result.sourceWrite,false);
  assert.deepEqual(result.responsibleFiles,['Assets/Scripts/GameCore.cs','Assets/Scripts/RuntimeBootstrap.cs']);
  assert.equal(fs.existsSync(path.join(cwd,'unity-games/missing-unity')),false);

  const wrongFiles=structuredClone(allowed);
  wrongFiles.source.responsibleFiles=['unity-games/missing-unity/Assets/Scripts/GameCore.cs'];
  assert.throws(()=>exploreVibe2WorkOrder({cwd,order:wrongFiles}),/exploration source root 없음/);
});

test('precomputed exploration artifact is reused instead of rescanning',()=>{
  const cwd=tempRoot();
  write(path.join(cwd,'unity-games/demo/Assets/Player.cs'),'class Player {}\n');
  const first=exploreVibe2WorkOrder({cwd,order:workOrder()});
  const handoff=path.join(cwd,'.vibe2/exploration.json');
  write(handoff,JSON.stringify(first,null,2));
  const old=process.env.VIBE2_EXPLORATION_FILE;
  process.env.VIBE2_EXPLORATION_FILE='.vibe2/exploration.json';
  try{
    const reused=exploreVibe2WorkOrder({cwd,order:workOrder()});
    assert.equal(reused.reused,true);
    assert.equal(reused.reuseKey,first.reuseKey);
    assert.equal(reused.reusedFrom,'.vibe2/exploration.json');
  }finally{
    if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;else process.env.VIBE2_EXPLORATION_FILE=old;
  }
});

test('native exploration discovers cross-file callees and invalidates source-stale or old-analysis handoffs',()=>{
  const cwd=tempRoot(),file=path.join(cwd,'unity-games/demo/Assets/Player.cs');
  write(file,'using UnityEngine; public class Player { private int score = 0; public void MovePlayer() { ResolvePath(); score += 1; } }');
  write(path.join(cwd,'unity-games/demo/Navigation/Routes.cs'),'public class Routes { public void ResolvePath() { } }');
  const order=workOrder(),first=exploreVibe2WorkOrder({cwd,order});
  assert.equal(first.editContract.responsibilityGraph.language,'csharp');
  assert.ok(first.sourceDependencies.some(row=>row.path==='Navigation/Routes.cs'&&row.symbol==='ResolvePath'&&row.direction==='CALLEE'));
  assert.deepEqual(first.responsibleFiles,['Assets/Player.cs']);
  const handoff=path.join(cwd,'.vibe2/exploration.json'),old=process.env.VIBE2_EXPLORATION_FILE;
  write(handoff,JSON.stringify(first));process.env.VIBE2_EXPLORATION_FILE=handoff;
  try{
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,true);
    write(file,'using UnityEngine; public class Player { private int score = 0; public void MovePlayer() { ResolvePath(); score += 2; } }');
    const refreshed=exploreVibe2WorkOrder({cwd,order});
    assert.equal(refreshed.reused,false);assert.notEqual(refreshed.reuseKey,first.reuseKey);
    write(handoff,JSON.stringify({...refreshed,codingAnalysisVersion:1}));
    assert.equal(exploreVibe2WorkOrder({cwd,order}).reused,false);
  }finally{if(old===undefined)delete process.env.VIBE2_EXPLORATION_FILE;else process.env.VIBE2_EXPLORATION_FILE=old;fs.rmSync(cwd,{recursive:true,force:true});}
});

test('existing Web exploration emits a preservation strategy before implementation',()=>{
  const cwd=tempRoot();
  const web=path.join(cwd,'web-games/demo/index.html');
  const designRoot=path.join(cwd,'design/demo/2026-09-18');
  write(web,`<!doctype html><html><head><meta name="viewport" content="width=device-width"></head><body><canvas></canvas><script>
  let hp=10,wave=2,gold=30,playerX=1,playerY=1,enemy={hp:3};
  addEventListener('touchstart',()=>{enemy.hp-=1}); function update(){requestAnimationFrame(update)}update();
  function restart(){wave=1} const victory='victory',defeat='defeat'; localStorage.setItem('save','1'); new AudioContext();
  </script></body></html>`);
  write(path.join(designRoot,'design-revised.json'),JSON.stringify({content:{coreFun:'위치를 선택해 방어 유닛을 배치하고 적의 경로를 막는다',coreLoop:['위치 선택','유닛 배치','적 이동과 전투','보상으로 강화']}},null,2));
  write(path.join(designRoot,'cycle-status.json'),JSON.stringify({baselineGate:{state:'DESIGN_BASELINE_READY',ready:true}},null,2));
  const before=fs.readFileSync(web,'utf8');
  const order={
    run:true,taskId:'web-assess',gameId:'demo',target:'web',goal:'[EXISTING_WEB_ASSESS_AND_IMPLEMENT]',
    source:{root:'web-games/demo',responsibleFiles:['web-games/demo/index.html'],ignoredPaths:[]},
    selectedTask:{evidence:['web-strict-score:84']},evidence:['web-strict-score:84'],
    workPackage:{id:'web-wp',sharedContext:{diagnosticEvidence:[]}}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.sourceWrite,false);
  assert.equal(result.existingWebAssessment.strategy,'PARTIAL_REPAIR');
  assert.equal(result.existingWebAssessment.fullRewriteAllowed,false);
  assert.equal(result.existingWebAssessment.evidence.validationScore,84);
  assert.ok(result.existingWebAssessment.reasons.includes('CURRENT_APPROVED_SCOPE_GAPS_REMAIN'));
  assert.equal(fs.readFileSync(web,'utf8'),before);
});

test('exploration compiles responsibility graph coding architecture and semantic edit contract for source worker',()=>{
  const cwd=tempRoot();
  const web=path.join(cwd,'web-games/contract-demo/index.html');
  write(web,'<!doctype html><html><body><canvas id="game"></canvas><script>\n'+
    'let selectedSlot=null, placedEntities=[], gold=100;\n'+
    'function saveGame(){ localStorage.setItem("contract-demo-save",JSON.stringify({gold,placedEntities})); }\n'+
    'function renderPlacement(){ document.body.dataset.placed=String(placedEntities.length); }\n'+
    'function placeTower(slot){ if(!slot||gold<10)return false; gold-=10; placedEntities.push({slot}); saveGame(); renderPlacement(); return true; }\n'+
    'function handlePointer(event){ selectedSlot={x:event.clientX,y:event.clientY}; return placeTower(selectedSlot); }\n'+
    'addEventListener("pointerdown",handlePointer);\n'+
    '</script></body></html>');
  const order={
    run:true,taskId:'contract-task',gameId:'contract-demo',target:'web',
    originalGoal:'모바일 pointer 입력으로 위치를 선택해 tower placement가 실제 world state에 반영되도록 고친다',
    goal:'모바일 pointer placement input failure를 수정한다',
    source:{root:'web-games/contract-demo',responsibleFiles:['web-games/contract-demo/index.html'],ignoredPaths:[]},
    selectedTask:{evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'},
    workPackage:{id:'contract-wp',sharedContext:{diagnosticEvidence:['MOBILE_PLACEMENT_INPUT_MISSING']}},
    unifiedLearning:{failureFingerprint:'web|MOBILE_PLACEMENT_INPUT_MISSING|MOBILE_INPUT|PLACEMENT',failureLocalMemory:[
      {id:'verified-local',verified:true,reusable:true,failureCause:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING',reusablePatterns:['trace pointer input to placement state'],avoidPatterns:['do not rewrite economy']},
      {id:'unverified-local',verified:false,reusable:true,failureCause:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING',reusablePatterns:['unsafe guess'],avoidPatterns:[]}
    ]}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.editContract.mode,'COMPILED_EDIT_CONTRACT');
  assert.equal(result.editContract.strategyHint,'CAUSAL_TRACE_FIRST');
  assert.ok(result.editContract.primaryTargets.length>=1);
  assert.ok(result.editContract.responsibilityGraph.nodeCount>=4);
  assert.deepEqual(result.editContract.allowedResponsibleFiles,['index.html']);
  assert.ok(result.editContract.preserveSemantics.includes('SAVE_KEY:contract-demo-save'));
  assert.equal(result.editContract.semanticDiffBudget.unrelatedSystemMutationForbidden,true);
  assert.equal(result.editContract.semanticDiffBudget.impactPredictionDoesNotGrantWriteAuthority,true);
  for(const system of result.editContract.readOnlyImpactSystems||[]) {
    if(!(result.editContract.primarySystems||[]).includes(system) && !(result.editContract.directDependentSystems||[]).includes(system)) {
      assert.equal((result.editContract.semanticDiffBudget.allowedSystems||[]).includes(system),false);
    }
  }
  assert.equal(result.editContract.patchRecipe.mode,'VERIFIED_FAILURE_LOCAL_RECIPE');
  assert.equal(result.editContract.patchRecipe.verifiedMemoryCount,1);
  assert.deepEqual(result.editContract.patchRecipe.verifiedMemoryIds,['verified-local']);
  assert.ok(result.editContract.patchRecipe.reusePatterns.includes('trace pointer input to placement state'));
  assert.equal(result.editContract.patchRecipe.reusePatterns.includes('unsafe guess'),false);
  assert.equal(result.editContract.patchRecipe.scopeExpansionAllowed,false);
  assert.equal(result.editContract.patchRecipe.qaBypassAllowed,false);
  assert.ok(result.editContract.codingArchitecture.invariantIds.includes('INPUT_TO_STATE_CAUSALITY'));
  assert.equal(result.editContract.writableScopeExpansionAllowed,false);
  const guidance=explorationGuidance(result);
  assert.ok(guidance.includes('[COMPILED EDIT CONTRACT]'));
  assert.ok(guidance.includes('주 책임 심볼='));
  assert.ok(guidance.includes('Semantic diff 허용 시스템='));
  assert.ok(guidance.includes('[PATCH RECIPE] mode=VERIFIED_FAILURE_LOCAL_RECIPE'));
  assert.ok(guidance.includes('verified reuse=trace pointer input to placement state'));
});

test('exploration downgrades repeated overconfident responsibility and adds matched hotspot focused QA without widening scope',()=>{
  const cwd=tempRoot();
  const web=path.join(cwd,'web-games/hot-demo/index.html');
  write(web,'<!doctype html><html><body><script>\n'+
    'let pointerState=null, placedEntities=[];\n'+
    'function renderPlacement(){ document.body.dataset.count=String(placedEntities.length); }\n'+
    'function placeTower(slot){ placedEntities.push(slot); renderPlacement(); return true; }\n'+
    'function handlePointer(event){ pointerState={x:event.clientX,y:event.clientY}; return placeTower(pointerState); }\n'+
    'addEventListener("pointerdown",handlePointer);\n'+
    '</script></body></html>');
  const base={
    run:true,taskId:'hot-base',gameId:'hot-demo',target:'web',
    originalGoal:'pointer 입력을 placement state와 연결한다',goal:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING 수정',
    source:{root:'web-games/hot-demo',responsibleFiles:['web-games/hot-demo/index.html'],ignoredPaths:[]},
    selectedTask:{evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'},
    workPackage:{id:'hot-wp',sharedContext:{diagnosticEvidence:['MOBILE_PLACEMENT_INPUT_MISSING']}}
  };
  const first=exploreVibe2WorkOrder({cwd,order:base});
  assert.equal(first.editContract.responsibilityConfidence,'HIGH');
  const symbol=first.editContract.primaryTargets[0];
  const system=first.editContract.primarySystems[0];
  const calibrated={...base,taskId:'hot-calibrated',responsibilityCalibration:{recommendation:'DOWNGRADE_HIGH_TO_MEDIUM',extraReadOnlyExploration:true},regressionHotspotRisk:{riskLevel:'HIGH',entries:[
    {gameId:'hot-demo',kind:'SYMBOL',name:symbol,verifiedRegressionFailures:3,verifiedPasses:0},
    ...(system?[{gameId:'hot-demo',kind:'SYSTEM',name:system,verifiedRegressionFailures:3,verifiedPasses:0}]:[])
  ]}};
  const result=exploreVibe2WorkOrder({cwd,order:calibrated});
  assert.equal(result.editContract.rawResponsibilityConfidence,'HIGH');
  assert.equal(result.editContract.responsibilityConfidence,'MEDIUM');
  assert.equal(result.editContract.responsibilityCalibration.applied,true);
  assert.equal(result.editContract.responsibilityCalibration.extraReadOnlyExploration,true);
  assert.ok(result.editContract.regressionHotspotRisk.matched.some(row=>row.kind==='SYMBOL'&&row.name===symbol));
  assert.ok(result.editContract.requiredFocusedChecks.some(check=>check==='HOTSPOT_RECHECK:SYMBOL:'+symbol));
  assert.equal(result.editContract.writableScopeExpansionAllowed,false);
});
test('causal replay remains plan-only without verified prepatch reproduction even when a test target exists',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'web-games/replay-demo');
  write(path.join(root,'index.js'),'export function placeTower(slot){ return Boolean(slot); }\n');
  write(path.join(root,'qa/placement.test.mjs'),"import test from 'node:test'; test('placement',()=>{});\n");
  const order={
    run:true,taskId:'replay-plan-only',gameId:'replay-demo',target:'web',goal:'runtime-failure:PLACEMENT_BROKEN 수정',
    source:{root:'web-games/replay-demo',responsibleFiles:['web-games/replay-demo/index.js'],ignoredPaths:[]},
    selectedTask:{evidence:['runtime-failure:PLACEMENT_BROKEN'],lastOutcome:'FAIL'},
    workPackage:{id:'replay-wp',sharedContext:{diagnosticEvidence:['runtime-failure:PLACEMENT_BROKEN']}}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.editContract.causalReplay.required,true);
  assert.equal(result.editContract.causalReplay.prePatchReproduced,false);
  assert.equal(result.editContract.causalReplay.executable,false);
  assert.equal(result.editContract.causalReplay.mode,'PLAN_ONLY');
  assert.equal(result.editContract.causalReplay.status,'NO_VERIFIED_PREPATCH_REPRODUCTION');
});

test('causal replay becomes executable only with explicit prepatch reproduction evidence and supported test target',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'web-games/replay-ready');
  write(path.join(root,'index.js'),'export function placeTower(slot){ return Boolean(slot); }\n');
  write(path.join(root,'qa/placement.test.mjs'),"import test from 'node:test'; test('placement',()=>{});\n");
  const order={
    run:true,taskId:'replay-ready',gameId:'replay-ready',target:'web',goal:'runtime-failure:PLACEMENT_BROKEN 수정',
    source:{root:'web-games/replay-ready',responsibleFiles:['web-games/replay-ready/index.js'],ignoredPaths:[]},
    selectedTask:{evidence:['runtime-failure:PLACEMENT_BROKEN','causal-replay-prepatch:FAIL_REPRODUCED'],lastOutcome:'FAIL'},
    workPackage:{id:'replay-ready-wp',sharedContext:{diagnosticEvidence:['runtime-failure:PLACEMENT_BROKEN','causal-replay-prepatch:FAIL_REPRODUCED']}}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.editContract.causalReplay.prePatchReproduced,true);
  assert.equal(result.editContract.causalReplay.executable,true);
  assert.equal(result.editContract.causalReplay.mode,'NODE_TEST_TARGETS');
  assert.ok(result.editContract.causalReplay.nodeTestTargets.includes('qa/placement.test.mjs'));
  assert.ok(result.editContract.requiredFocusedChecks.includes('CAUSAL_REPLAY_POSTPATCH_REQUIRED'));
  assert.equal(result.editContract.causalReplay.canonicalQaStillRequired,true);
});
test('studio build-up and optimize ignore stale repair evidence while preserving normal fan-in QA',()=>{
  for(const phase of ['BUILD_UP','OPTIMIZE']){
    const cwd=tempRoot();
    const gameId=`studio-${phase.toLowerCase().replace('_','-')}`;
    const root=path.join(cwd,'web-games',gameId);
    write(path.join(root,'index.js'),[
      'const players=new Map();',
      'function serverAuthoritativeSync(id,state){ players.set(id,state); return players.size; }',
      'function saveGame(){ localStorage.setItem("studio-save","1"); }'
    ].join('\n')+'\n');
    write(path.join(root,'qa/network-sync.test.mjs'),"import test from 'node:test'; test('two clients sync',()=>{});\n");
    const order={
      run:true,taskId:`${gameId}-studio-evolution-v1`,gameId,target:'web',
      goal:'studio quality package with preserved gameplay semantics',
      source:{root:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.js`],ignoredPaths:[]},
      selectedTask:{
        evidence:['runtime-failure:STALE_SIGNAL','causal-replay-prepatch:FAIL_REPRODUCED'],
        lastOutcome:'FAIL',
        studioQualityEvolution:{phase}
      },
      workPackage:{id:`${gameId}-wp`,sharedContext:{diagnosticEvidence:['runtime-failure:STALE_SIGNAL']}}
    };
    const result=exploreVibe2WorkOrder({cwd,order});
    assert.equal(result.editContract.gameRepair.required,false);
    assert.equal(result.editContract.gameRepair.originalScenarioReplay.required,false);
    assert.equal(result.editContract.gameRepair.invariants.required,false);
    assert.equal(result.editContract.gameRepair.saveMigration.required,false);
    assert.equal(result.editContract.gameRepair.multiplayerLifecycle.required,false);
    assert.equal(result.editContract.gameRepair.multiplayerLifecycle.automation.required,false);
    assert.equal(result.editContract.causalReplay.required,false);
    assert.equal(result.editContract.gameRepair.directResponsibleSystemRepairRequired,false);
    assert.equal(result.editContract.requiredFocusedChecks.some(check=>check.startsWith('GAME_REPAIR_')),false);
  }
});

test('exploration compiles autonomous multiplayer game repair contract and root-cause escalation',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'web-games/multi-repair');
  write(path.join(root,'index.js'),[
    'const players=new Map();',
    'function serverAuthoritativeSync(id,state){ players.set(id,state); return players.size; }',
    'function saveGame(){ localStorage.setItem("multi-save","1"); }'
  ].join('\n')+'\n');
  write(path.join(root,'qa/network-sync.test.mjs'),"import test from 'node:test'; test('two clients sync',()=>{});\n");
  const order={
    run:true,taskId:'multi-repair',gameId:'multi-repair',target:'web',
    goal:'multiplayer network sync join rejoin 오류를 자동으로 수정한다',
    source:{root:'web-games/multi-repair',responsibleFiles:['web-games/multi-repair/index.js'],ignoredPaths:[]},
    selectedTask:{evidence:['runtime-failure:MULTIPLAYER_SYNC','causal-replay-prepatch:FAIL_REPRODUCED'],lastOutcome:'FAIL',recurrenceCount:3,failureStage:'WEB_RUNTIME',failureSignature:'MULTIPLAYER_SYNC'},
    workPackage:{id:'multi-repair-wp',sharedContext:{diagnosticEvidence:['runtime-failure:MULTIPLAYER_SYNC','causal-replay-prepatch:FAIL_REPRODUCED'],gameRepair:{repeatCount:3,lastKnownGoodRevision:'good-sha',firstBrokenRevision:'bad-sha',currentRevision:'current-sha'}}}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.editContract.gameRepair.required,true);
  assert.equal(result.editContract.gameRepair.repairMode,'ROOT_CAUSE_MODE');
  assert.equal(result.editContract.gameRepair.saveMigration.required,true);
  assert.equal(result.editContract.gameRepair.multiplayerLifecycle.required,true);
  assert.equal(result.editContract.gameRepair.multiplayerLifecycle.userAssistanceRequired,false);
  assert.equal(result.editContract.gameRepair.multiplayerLifecycle.minimumPlayers,2);
  assert.equal(result.editContract.gameRepair.multiplayerLifecycle.automation.required,true);
  assert.equal(result.editContract.gameRepair.multiplayerLifecycle.automation.minimumSyntheticOrRealClients,2);
  assert.equal(result.editContract.gameRepair.revisions.lastKnownGoodRevision,'good-sha');
  assert.equal(result.editContract.gameRepair.revisions.firstBrokenRevision,'bad-sha');
  assert.equal(result.editContract.gameRepair.revisions.currentRevision,'current-sha');
  assert.ok(result.editContract.requiredFocusedChecks.includes('GAME_REPAIR_AUTONOMOUS_MULTI_CLIENT_LIFECYCLE_VALIDATION'));
});

test('performance sanity is read only, requires exploration evidence, and budgets candidate growth',()=>{
  const cwd=tempRoot();
  const player=path.join(cwd,'unity-games/demo/Assets/Player.cs');
  write(player,'a'.repeat(882000));
  execFileSync('git',['init','-q'],{cwd});
  execFileSync('git',['config','user.email','vibe2-test@example.invalid'],{cwd});
  execFileSync('git',['config','user.name','Vibe2 Test'],{cwd});
  execFileSync('git',['add','.'],{cwd});
  execFileSync('git',['commit','-qm','baseline'],{cwd});
  const baseMainSha=String(execFileSync('git',['rev-parse','HEAD'],{cwd,encoding:'utf8'})).trim();
  const manifest={sourceRoot:'unity-games/demo',changedFiles:['Assets/Player.cs'],baseMainSha,exploration:{reuseKey:'reuse-1',sourceWrite:false}};

  fs.appendFileSync(player,'b'.repeat(50000),'utf8');
  const pass=verifyPerformanceSanity({root:cwd,manifest});
  assert.equal(pass.pass,true);
  assert.equal(pass.role,'performance');
  assert.equal(pass.sourceWrite,false);
  assert.equal(pass.fileGrowth[0].baseBytes,882000);
  assert.equal(pass.fileGrowth[0].growthBytes,50000);
  assert.ok(pass.checks.some(row=>row.name==='single-file-growth-budget'&&row.pass));

  const fail=verifyPerformanceSanity({root:cwd,manifest:{...manifest,exploration:null}});
  assert.equal(fail.pass,false);
  assert.ok(fail.checks.some(row=>row.name==='exploration-handoff-present'&&!row.pass));

  fs.appendFileSync(player,'c'.repeat(260001),'utf8');
  const oversizedGrowth=verifyPerformanceSanity({root:cwd,manifest});
  assert.equal(oversizedGrowth.pass,false);
  assert.equal(oversizedGrowth.fileGrowth[0].growthBytes,310001);
  assert.ok(oversizedGrowth.checks.some(row=>row.name==='single-file-growth-budget'&&!row.pass));
});

test('long functional package owner gets the protected slot before short work',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {id:'short-critical',gameId:'short',target:'web',goal:'short',sourceRoot:'web-games/short',responsibleFiles:['a.js'],status:'queued',priority:'critical',releaseState:'development-confirmed',packageId:'short-wp',packageRole:'implementation-owner',packageWorkUnits:1},
    {id:'long-owner',gameId:'long',target:'web',goal:'long',sourceRoot:'web-games/long',responsibleFiles:['b.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'long-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true}
  ]});
  const selected=selectVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(selected.selected[0].id,'long-owner');
  assert.equal(selected.longWorkProtectedSlotUsed,true);
  assert.equal(selected.longWorkOwnerTaskId,'long-owner');
});

test('protected slot skips a conflicting long owner and selects the next eligible long owner',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {id:'active-qa',gameId:'conflict',target:'web',goal:'qa wait',sourceRoot:'web-games/conflict',responsibleFiles:['a.js'],status:'running',blocker:'candidate-awaiting-qa-and-deployment'},
    {id:'long-conflict',gameId:'conflict',target:'web',goal:'blocked long',sourceRoot:'web-games/conflict',responsibleFiles:['a.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'long-conflict-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'long-eligible',gameId:'eligible',target:'web',goal:'eligible long',sourceRoot:'web-games/eligible',responsibleFiles:['b.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'long-eligible-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'short-critical',gameId:'short',target:'web',goal:'short',sourceRoot:'web-games/short',responsibleFiles:['c.js'],status:'queued',priority:'critical',releaseState:'development-confirmed',packageId:'short-wp',packageRole:'implementation-owner',packageWorkUnits:1}
  ]});
  const selected=selectVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(selected.selected[0].id,'long-eligible');
  assert.equal(selected.longWorkProtectedSlotUsed,true);
  assert.equal(selected.longWorkOwnerTaskId,'long-eligible');
  assert.equal(selected.deferredConflicts.filter(row=>row.task.id==='long-conflict').length,1);
});

test('released QA waiting long owner does not keep the protected worker slot occupied',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {id:'long-awaiting-qa',gameId:'old',target:'web',goal:'old long',sourceRoot:'web-games/old',responsibleFiles:['a.js'],status:'running',blocker:'candidate-awaiting-qa-and-deployment',packageId:'old-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'long-next',gameId:'next',target:'web',goal:'next long',sourceRoot:'web-games/next',responsibleFiles:['b.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'next-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'short-critical',gameId:'short',target:'web',goal:'short',sourceRoot:'web-games/short',responsibleFiles:['c.js'],status:'queued',priority:'critical',releaseState:'development-confirmed',packageId:'short-wp',packageRole:'implementation-owner',packageWorkUnits:1}
  ]});
  const selected=selectVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(selected.capacityRunning.length,0);
  assert.equal(selected.selected[0].id,'long-next');
  assert.equal(selected.longWorkProtectedSlotUsed,true);
  assert.equal(selected.longWorkOwnerTaskId,'long-next');
});

test('scheduler flow starts eligible long work, keeps conflicts, and dispatches next work after finish',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {id:'active-qa',gameId:'conflict',target:'web',goal:'qa wait',sourceRoot:'web-games/conflict',responsibleFiles:['a.js'],status:'running',blocker:'candidate-awaiting-qa-and-deployment',packageId:'old-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'long-conflict',gameId:'conflict',target:'web',goal:'blocked long',sourceRoot:'web-games/conflict',responsibleFiles:['a.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'long-conflict-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'long-safe',gameId:'safe',target:'web',goal:'safe long',sourceRoot:'web-games/safe',responsibleFiles:['b.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'long-safe-wp',packageRole:'implementation-owner',packageWorkUnits:6,packageLongWorkProtected:true},
    {id:'short-critical',gameId:'short',target:'web',goal:'short',sourceRoot:'web-games/short',responsibleFiles:['c.js'],status:'queued',priority:'critical',releaseState:'development-confirmed',packageId:'short-wp',packageRole:'implementation-owner',packageWorkUnits:1}
  ]});
  const started=beginVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(started.started,true);
  assert.deepEqual(started.tasks.map(task=>task.id),['long-safe']);
  assert.equal(started.selection.longWorkProtectedSlotUsed,true);
  assert.equal(started.selection.longWorkOwnerTaskId,'long-safe');
  assert.equal(started.selection.deferredConflicts.filter(row=>row.task.id==='long-conflict').length,1);

  const finished=finishVibeQueueTask(started.queue,{taskId:'long-safe',outcome:'PASS'});
  assert.equal(finished.updated,true);
  assert.equal(finished.queue.tasks.find(task=>task.id==='long-safe').status,'verified');
  assert.equal(finished.next.selected[0].id,'short-critical');
  assert.equal(finished.dispatchNext,true);
  assert.ok(finished.next.deferredConflicts.some(row=>row.task.id==='long-conflict'));
});

test('work package declares separate read only verification roles and keeps implementation write ownership',()=>{
  const pkg=buildWorkPackage({
    project:{gameId:'demo',name:'Demo',projectPath:'web-games/demo'},
    tasks:[{id:'feature',gameId:'demo',target:'web',sourceRoot:'web-games/demo',goal:'feature',responsibleFiles:['web-games/demo/index.js'],taskWorkUnits:5,evidence:[]}]
  });
  assert.equal(pkg.accepted,true);
  assert.equal(pkg.tasks[0].packageRole,'implementation-owner');
  assert.equal(pkg.packageContext.roles.exploration,'read-only-exploration-worker');
  assert.equal(pkg.packageContext.roles.performance,'performance-sanity-worker');
  assert.equal(pkg.packageContext.roles.regression,'single-fan-in-regression-worker');
  assert.equal(pkg.packageContext.roles.review,'fan-in-package-review-worker');
  assert.ok(pkg.completionCriteria.includes('exploration-handoff-produced-and-reused'));
  assert.ok(pkg.completionCriteria.includes('performance-sanity-pass'));
  assert.ok(pkg.completionCriteria.includes('fan-in-package-review-pass'));
});

test('fan in review passes only after exploration implementation test and performance roles passed',()=>{
  const complete={
    version:5,maxConcurrentTasks:20,tasks:[{
      id:'ready',gameId:'demo',target:'web',goal:'ready',status:'running',blocker:'candidate-awaiting-qa-and-deployment',sourceRoot:'web-games/demo',responsibleFiles:['index.js'],
      evidence:['role-result:exploration:PASS','role-result:implementation:PASS','role-result:test:PASS','role-result:performance:PASS','vibe2/candidate/ready-primary-run']
    }]
  };
  const readyResult={
    version:6,
    taskId:'ready',
    outcome:'PASS',
    candidateBranch:'vibe2/candidate/ready-primary-run',
    baseMainSha:'abc123',
    candidateIdentity:{taskId:'ready',gameId:'demo',target:'web',sourceRoot:'web-games/demo',baseMainSha:'abc123'}
  };
  const pass=finalizeVibe2FanInReview({queue:complete,results:[readyResult],taskIds:['ready']});
  assert.equal(pass.pass,true);
  assert.ok(pass.queue.tasks[0].evidence.includes('role-result:regression:PASS'));
  assert.ok(pass.queue.tasks[0].evidence.includes('role-result:review:PASS'));
  assert.equal(pass.releaseCandidates.length,1);
  assert.equal(pass.releaseCandidates[0].candidateBranch,'vibe2/candidate/ready-primary-run');

  const missing=structuredClone(complete);
  missing.tasks[0].id='missing';
  missing.tasks[0].evidence=missing.tasks[0].evidence.filter(x=>x!=='role-result:performance:PASS');
  const missingResult={...readyResult,taskId:'missing',candidateIdentity:{...readyResult.candidateIdentity,taskId:'missing'}};
  const blocked=finalizeVibe2FanInReview({queue:missing,results:[missingResult],taskIds:['missing']});
  assert.equal(blocked.pass,false);
  assert.ok(blocked.queue.tasks[0].evidence.includes('role-result:review:BLOCKED'));
  assert.ok(blocked.queue.tasks[0].evidence.includes('package-review-missing:performance'));
});

test('fan in blocks unverified game repair and accepts autonomous multiplayer evidence',()=>{
  const baseTask={
    gameId:'demo',target:'web',goal:'repair',status:'running',blocker:'candidate-awaiting-qa-and-deployment',
    sourceRoot:'web-games/demo',responsibleFiles:['index.js'],
    evidence:['role-result:exploration:PASS','role-result:implementation:PASS','role-result:test:PASS','role-result:performance:PASS']
  };
  const blockedQueue={version:5,maxConcurrentTasks:20,tasks:[{...baseTask,id:'repair-blocked',evidence:[...baseTask.evidence,'vibe2/candidate/repair-blocked-primary-run']}]};
  const blockedResult={
    version:15,taskId:'repair-blocked',outcome:'PASS',candidateBranch:'vibe2/candidate/repair-blocked-primary-run',baseMainSha:'abc123',
    candidateIdentity:{taskId:'repair-blocked',gameId:'demo',target:'web',sourceRoot:'web-games/demo',baseMainSha:'abc123'},
    gameRepairQa:{
      required:true,prePatchReproduced:true,responsibleSystem:'NETWORK_SYNC',originalScenarioReplay:'PASS',
      invariants:'PASS',saveMigration:'NOT_APPLICABLE',multiplayerLifecycle:'PENDING_AUTONOMOUS_HARNESS_EVIDENCE',
      multiplayerAutomation:{userAssistanceRequired:false},readyForFanIn:false
    }
  };
  const blocked=finalizeVibe2FanInReview({queue:blockedQueue,results:[blockedResult],taskIds:['repair-blocked']});
  assert.equal(blocked.pass,false);
  assert.ok(blocked.reviewed[0].missing.includes('game-repair-multiplayer-lifecycle'));
  assert.equal(blocked.releaseCandidates.length,0);

  const passQueue={version:5,maxConcurrentTasks:20,tasks:[{...baseTask,id:'repair-pass',evidence:[...baseTask.evidence,'vibe2/candidate/repair-pass-primary-run']}]};
  const passResult={
    ...blockedResult,taskId:'repair-pass',candidateBranch:'vibe2/candidate/repair-pass-primary-run',
    candidateIdentity:{...blockedResult.candidateIdentity,taskId:'repair-pass'},
    gameRepairQa:{
      ...blockedResult.gameRepairQa,multiplayerLifecycle:'PASS_AUTOMATED_HARNESS',
      multiplayerAutomation:{userAssistanceRequired:false,minimumSyntheticOrRealClients:2},readyForFanIn:true
    }
  };
  const pass=finalizeVibe2FanInReview({queue:passQueue,results:[passResult],taskIds:['repair-pass']});
  assert.equal(pass.pass,true);
  assert.equal(pass.releaseCandidates.length,1);
  assert.ok(pass.queue.tasks[0].evidence.includes('game-repair-source-evidence:PASS'));
  const staticResult=structuredClone(passResult);
  Object.assign(staticResult.gameRepairQa,{multiplayerLifecycle:'PASS_STATIC_CODE_CONTRACT',
    multiplayerSourceContract:{pass:true,verificationScope:'STATIC_CODE_CONTRACT',actualMultiplayerPlayVerified:false,
      checks:{clientReceive:true,serverBoundary:true},sourceHashes:[{path:'server',sha256:'a'.repeat(64)}]}});
  assert.equal(finalizeVibe2FanInReview({queue:structuredClone(passQueue),results:[staticResult],taskIds:['repair-pass']}).pass,true);
  staticResult.gameRepairQa.multiplayerSourceContract.checks.clientReceive=false;
  assert.equal(finalizeVibe2FanInReview({queue:structuredClone(passQueue),results:[staticResult],taskIds:['repair-pass']}).pass,false);
  assert.ok(pass.queue.tasks[0].evidence.includes('game-repair-user-assistance-required:NO'));
});

test('fan in review skips retrying failures instead of blocking queue persistence',()=>{
  const queue={version:5,maxConcurrentTasks:20,tasks:[{id:'retry',gameId:'demo',target:'web',goal:'retry',status:'queued',lastOutcome:'FAIL',retries:1,sourceRoot:'web-games/demo',evidence:['failure-cause:incremental-qa-failed']}]};
  const result=finalizeVibe2FanInReview({queue,taskIds:['retry']});
  assert.equal(result.pass,true);
  assert.equal(result.reviewed.length,0);
  assert.equal(result.skipped.length,1);
  assert.equal(result.queue.tasks[0].status,'queued');
});

test('central runtime keeps exploration reuse long slot and six separated roles enabled',()=>{
  assert.equal(runtime.workManagement.reusableWorkerContext,true);
  assert.equal(runtime.continuous.longWorkProtectedSlots,1);
  assert.equal(runtime.coordination.sameFileParallelWrite,false);
  assert.equal(runtime.coordination.sharedPreparationSinglePass,true);
  assert.equal(runtime.workers.exploration.configured,true);
  assert.equal(runtime.workers.exploration.sourceWrite,false);
  assert.equal(runtime.workers.performance.sourceWrite,false);
  assert.equal(runtime.workers.review.sourceWrite,false);
  assert.equal(runtime.workPackages.explorationMode,'task-local-exploration-handoff');
  assert.equal(runtime.workPackages.reusableMachineHandoff,true);
  for(const role of ['read-only-exploration-worker','source-write-implementation-worker','incremental-qa-worker','performance-sanity-worker','single-fan-in-regression-worker','fan-in-package-review-worker'])assert.ok(runtime.workPackages.parallelRoles.includes(role),role);
});

test('continuous workflow executes task-local exploration before implementation and review after regression',()=>{
  assert.equal(/\n  exploration:\n/.test(workflow),false);
  assert(workflow.includes('Build task-local exploration handoff'));
  assert(workflow.includes('needs: [reserve]'));
  assert.equal(workflow.includes('needs: [reserve, model_cache]'),false,'external-only worker cannot depend on a retired local model cache');
  assert.equal(workflow.includes('needs: [reserve, model_cache, exploration]'),false);
  assert(workflow.includes('VIBE2_TASK_LOCAL_EXPLORATION=PASS'));
  assert(workflow.includes('VIBE2_EXPLORATION_FILE=.vibe2/exploration.json'));
  assert(workflow.indexOf('Build task-local exploration handoff') < workflow.indexOf('Generate isolated candidate from pinned main contract'));
  assert(workflow.includes('Run impact-first incremental QA role'));
  assert(workflow.includes("const gameRepairQa=incrementalQaReport?.gameRepairQa"));
  assert(workflow.includes('game-repair-user-assistance-required:NO'));
  assert(workflow.includes('Run read-only performance sanity role'));
  assert(workflow.includes('VIBE2_REGRESSION_ROLE=PASS'));
  assert(workflow.includes('tools/vibe2-fan-in-review.mjs'));
  assert(workflow.includes('VIBE2_REVIEW_ROLE_SOURCE_WRITE=NO'));
  assert(!workflow.includes('git push origin HEAD:main'));
});


test('exact deterministic diagnostic is reproduced prepatch and becomes diagnostic rescan replay',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'web-games/diagnostic-replay');
  write(path.join(root,'index.js'),'let timer=null; function start(){ timer=setInterval(()=>{},1000); }\n');
  const order={
    run:true,taskId:'diagnostic-replay',gameId:'diagnostic-replay',target:'web',
    goal:'반복 타이머 생명주기 문제를 수정한다',
    source:{root:'web-games/diagnostic-replay',responsibleFiles:['web-games/diagnostic-replay/index.js'],ignoredPaths:[]},
    selectedTask:{evidence:['diagnostic:INTERVAL_CLEANUP_RISK','diagnostic-key:INTERVAL_CLEANUP_RISK:index.js'],lastOutcome:'FAIL'},
    workPackage:{id:'diagnostic-replay-wp',sharedContext:{diagnosticEvidence:['diagnostic:INTERVAL_CLEANUP_RISK','diagnostic-key:INTERVAL_CLEANUP_RISK:index.js']}}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.editContract.causalReplay.required,true);
  assert.equal(result.editContract.causalReplay.prePatchReproduced,true);
  assert.equal(result.editContract.causalReplay.executable,true);
  assert.equal(result.editContract.causalReplay.mode,'DIAGNOSTIC_RESCAN');
  assert.equal(result.editContract.causalReplay.status,'READY_FOR_POSTPATCH_DIAGNOSTIC_RESCAN');
  assert.equal(result.editContract.causalReplay.diagnosticType,'INTERVAL_CLEANUP_RISK');
  assert.equal(result.editContract.causalReplay.diagnosticFile,'index.js');
  assert.equal(result.editContract.causalReplay.diagnosticLine,1);
  assert.equal(result.editContract.causalReplay.diagnosticNeedle,'setInterval(');
  assert.match(result.editContract.causalReplay.diagnosticMicroTask,/반복 타이머/);
  assert.equal(result.editContract.causalReplay.verifiedResponsibleSystem,'GAME_RUNTIME');
  assert.equal(result.editContract.causalReplay.authorityExpanded,false);
  const guidance=explorationGuidance(result);
  assert.match(guidance,/\[CAUSAL REPLAY CONTRACT\] mode=DIAGNOSTIC_RESCAN; prepatch=REPRODUCED; executable=YES/);
  assert.match(guidance,/CAUSAL DIAGNOSTIC TARGET=INTERVAL_CLEANUP_RISK:index\.js; line=1; needle=setInterval\(; verified-system=GAME_RUNTIME/);
  assert.match(guidance,/CAUSAL DIAGNOSTIC REPAIR=.*반복 타이머/);
  assert.match(guidance,/HARD IMPLEMENTATION POSTCONDITION: the first source edit must directly address the exact diagnostic target/);
  assert.match(guidance,/does not weaken or replace canonical QA/);
});

test('diagnostic evidence does not claim prepatch reproduction when exact issue is absent',()=>{
  const cwd=tempRoot();
  const root=path.join(cwd,'web-games/diagnostic-cleared');
  write(path.join(root,'index.js'),'let timer=null; function start(){ timer=setInterval(()=>{},1000); } function stop(){ clearInterval(timer); }\n');
  const order={
    run:true,taskId:'diagnostic-cleared',gameId:'diagnostic-cleared',target:'web',
    goal:'반복 타이머 생명주기 문제를 수정한다',
    source:{root:'web-games/diagnostic-cleared',responsibleFiles:['web-games/diagnostic-cleared/index.js'],ignoredPaths:[]},
    selectedTask:{evidence:['diagnostic:INTERVAL_CLEANUP_RISK','diagnostic-key:INTERVAL_CLEANUP_RISK:index.js'],lastOutcome:'FAIL'},
    workPackage:{id:'diagnostic-cleared-wp',sharedContext:{diagnosticEvidence:['diagnostic:INTERVAL_CLEANUP_RISK','diagnostic-key:INTERVAL_CLEANUP_RISK:index.js']}}
  };
  const result=exploreVibe2WorkOrder({cwd,order});
  assert.equal(result.editContract.causalReplay.prePatchReproduced,false);
  assert.equal(result.editContract.causalReplay.executable,false);
  assert.equal(result.editContract.causalReplay.mode,'PLAN_ONLY');
  assert.equal(result.editContract.causalReplay.verifiedResponsibleSystem,null);
  assert.equal(result.editContract.causalReplay.authorityExpanded,false);
});


test('successful runtime evidence and verification requirements do not manufacture a game repair failure',()=>{
  const cwd=tempRoot();
  write(path.join(cwd,'web-games/healthy/index.js'),'function play(){return 1;}\n');
  const order={run:true,taskId:'healthy-next',gameId:'healthy',target:'web',goal:'continue approved development',source:{root:'web-games/healthy',responsibleFiles:['web-games/healthy/index.js'],ignoredPaths:[]},selectedTask:{lastOutcome:'PASS',evidence:['roblox-runtime-verification-required','roblox-runtime:PASS','game-repair-full-regression:PASS','failure-class:NONE','recovery-policy:UNLIMITED_CAUSAL_REPAIR']},workPackage:{id:'healthy-wp',sharedContext:{diagnosticEvidence:[]}}};
  const healthy=exploreVibe2WorkOrder({cwd,order});
  assert.equal(healthy.editContract.gameRepair.required,false);
  assert.equal(healthy.editContract.causalReplay.required,false);
  assert.equal(healthy.editContract.gameRepair.fullRegressionFanInRequired,true);
  const broken=exploreVibe2WorkOrder({cwd,order:{...order,selectedTask:{...order.selectedTask,evidence:[...order.selectedTask.evidence,'runtime-failure:PLAYER_MOVE_BROKEN']}}});
  assert.equal(broken.editContract.gameRepair.required,true);
  assert.equal(broken.editContract.causalReplay.required,true);
});

test('DOM causal replay keeps the actual button ID and callback as prepatch evidence',()=>{
  const cwd=tempRoot(),root=path.join(cwd,'web-games/causal-button');
  write(path.join(root,'index.html'),'<html><body><button id="play" data-gameplay-action="startGame">Play</button><script src="app.js"></script></body></html>');
  write(path.join(root,'app.js'),"document.getElementById('missing').addEventListener('click',startGame);\nfunction startGame(){}");
  const evidence=['diagnostic:DOM_EVENT_TARGET_MISMATCH','diagnostic-key:DOM_EVENT_TARGET_MISMATCH:app.js'];
  const order={run:true,taskId:'causal-button',gameId:'causal-button',target:'web',
    goal:'실제 시작 버튼의 이벤트 연결을 복구',
    source:{root:'web-games/causal-button',responsibleFiles:['web-games/causal-button/app.js'],ignoredPaths:[]},
    selectedTask:{evidence,lastOutcome:'FAIL'},
    workPackage:{id:'causal-button-wp',sharedContext:{diagnosticEvidence:evidence}}};
  const result=exploreVibe2WorkOrder({cwd,order});
  const replay=result.editContract.causalReplay;
  assert.equal(replay.executable,true);
  assert.equal(replay.mode,'DIAGNOSTIC_RESCAN');
  assert.equal(replay.diagnosticType,'DOM_EVENT_TARGET_MISMATCH');
  assert.deepEqual(replay.diagnosticDomTarget,{pageFile:'index.html',expectedId:'play',callback:'startGame',lookupKind:'getElementById'});
});

test('Vibe5.9 repair planning matches canonical failure classes and keeps bounded strategy evidence',()=>{
 for(const [failure,kind,expected] of [
  ['regression assertion failed','TEST_OR_REGRESSION','isolate-failed-expectation'],
  ['wrong file selected','RESPONSIBILITY','restore-authorized-file-scope'],
  ['protected save state changed','PROTECTED_STATE','restore-protected-state-before-regeneration'],
  ['fps performance degraded','PERFORMANCE','profile-observed-bottleneck'],
  ['unclassified failure','UNKNOWN','collect-more-causal-evidence']
 ]){
  const result=planVibe59Repairs({failures:[{error:failure}],maxAttempts:2});
  assert.equal(result.failuresObserved,1);
  assert.equal(result.strategies[0].failureClass,kind);
  assert.equal(result.strategies[0].strategy,expected);
  assert.equal(result.automaticRetryPerformed,false);
  const next=planVibe59Repairs({failures:[{reason:failure}],attempts:[{fingerprint:result.strategies[0].fingerprint}],maxAttempts:2});
  assert.ok(next.strategies.every(x=>x.fingerprint!==result.strategies[0].fingerprint));
  assert.ok(next.strategies.length<=1);
 }
 assert.equal(planVibe59Repairs({failures:['regression assertion failed'],attempts:[{},{}],maxAttempts:2}).strategies.length,0);
});


test('Vibe5.9 candidate tournament skips unchanged code and compares final function replay',t=>{
 const cwd=tempRoot(),root=path.join(cwd,'web-games/v59-tournament');
 t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
 const machine={handlerName:'handleStep',stateVariable:'phase',states:['idle','chase'],
  events:['spot'],transitions:[{from:'idle',event:'spot',to:'chase',actions:[]}]};
 const chain=synthesizeVibe59StateMachine({machine,target:'web',variant:'chain'}).source;
 const file=path.join(root,'enemy.js'),original='let phase="idle";\n'+chain+'\n';
 write(file,original);
 const req={ownerApproved:true,path:'enemy.js',find:chain,machine,scenarios:[
  {name:'spot',initialState:{phase:'idle'},events:['spot'],expectedState:{phase:'chase'},expectedConsumed:[true]},
  {name:'already chasing',initialState:{phase:'chase'},events:['spot'],expectedState:{phase:'chase'},expectedConsumed:[false]}
 ]};
 const args={sourceRoot:root,responsibleFiles:['enemy.js'],target:'web'};
 const run=request=>createVibe59CodeCandidate({order:{vibe59CodeRequest:request},...args});
 const candidate=run(req);
 assert.equal(candidate.vibe59Strategy,'switch');
 assert.equal(candidate.vibe59StrategiesChecked.length,2);
 assert.equal(candidate.vibe59StrategiesChecked.find(x=>x.variant==='chain').rejection,'NO_SOURCE_DELTA');
 assert.equal(candidate.vibe59StrategiesChecked.find(x=>x.variant==='chain').selected,false);
 const chosen=candidate.vibe59StrategiesChecked.find(x=>x.selected);
 assert.equal(chosen.pass,true);
 assert.equal(chosen.sourceChanged,true);
 assert.equal(chosen.verifiedCaseCount,candidate.vibe59JsReplay.cases.length);
 assert.equal(chosen.sourceBytes,Buffer.byteLength(candidate.edits[0].replace));
 assert.equal(candidate.runtimeVerified,false);
 assert.equal(candidate.sourceWrite,false);
 assert.equal(fs.readFileSync(file,'utf8'),original);
 assert.throws(()=>run({...req,codegenVariant:'chain'}),/VIBE59_NOOP/);
 const rewritten=run({...req,find:undefined,rewriteExistingFunction:true,functionName:'handleStep'});
 assert.equal(rewritten.vibe59Strategy,'switch');
 assert.equal(rewritten.vibe59JsReplay.pass,true);
 assert.equal(rewritten.vibe59StrategiesChecked.find(x=>x.selected).sourceBytes,Buffer.byteLength(rewritten.edits[0].replace));
});

test('Vibe5.9 candidate tournament preserves exact generated compound guards and rejects foreign behavior',t=>{
 const cwd=tempRoot(),root=path.join(cwd,'web-games/v59-guard-preserve');
 t.after(()=>fs.rmSync(cwd,{recursive:true,force:true}));
 const machine={handlerName:'handleStep',stateVariable:'phase',states:['idle','chase'],events:['spot'],
  transitions:[{from:'idle',event:'spot',to:'chase',when:{kind:'and',items:[
   {kind:'compare',op:'gt',left:{kind:'ref',name:'hp'},right:{kind:'number',value:0}},
   {kind:'compare',op:'eq',left:{kind:'ref',name:'ready'},right:{kind:'boolean',value:true}}
  ]}}]};
 const scenarios=[
  {name:'yes',initialState:{phase:'idle',hp:5,ready:true},events:['spot'],
   expectedState:{phase:'chase',hp:5,ready:true},expectedConsumed:[true]},
  {name:'no',initialState:{phase:'idle',hp:0,ready:true},events:['spot'],
   expectedState:{phase:'idle',hp:0,ready:true},expectedConsumed:[false]},
  {name:'not ready',initialState:{phase:'idle',hp:5,ready:false},events:['spot'],
   expectedState:{phase:'idle',hp:5,ready:false},expectedConsumed:[false]}];
 const file=path.join(root,'enemy.js');
 const chain=synthesizeVibe59StateMachine({machine,target:'web',variant:'chain'}).source;
 const run=()=>createVibe59CodeCandidate({target:'web',sourceRoot:root,responsibleFiles:['enemy.js'],
  order:{vibe59CodeRequest:{ownerApproved:true,path:'enemy.js',rewriteExistingFunction:true,machine,scenarios}}});
 write(file,chain);
 const result=run();
 assert.equal(result.vibe59Strategy,'switch');
 assert.equal(result.vibe59JsReplay.pass,true);
 assert.equal(fs.readFileSync(file,'utf8'),chain);
 for(const extra of ['updateHUD();','score = 1;']){
  const modified=chain.replace('phase = "chase";','phase = "chase";\n    '+extra);
  write(file,modified);
  assert.throws(run,/FUNCTION_REWRITE_EXISTING_BEHAVIOR/);
  assert.equal(fs.readFileSync(file,'utf8'),modified);
 }
});

test('Vibe5.9 protects save and responsibility boundaries before syntax and performance repair',()=>{
  const observed=['SyntaxError: unexpected token','protected state regression: save progression changed','SyntaxError: unexpected token'];
  const plan=planVibe59Repairs({failures:observed,maxAttempts:2});
  assert.equal(plan.strategies[0].failureClass,'PROTECTED_STATE');
  assert.equal(plan.strategies[1].failureClass,'PROTECTED_STATE');
  assert.equal(plan.failuresObserved,3);
  assert.equal(plan.automaticRetryPerformed,false);
  const next=planVibe59Repairs({failures:observed,attempts:plan.strategies,maxAttempts:3});
  assert.equal(next.strategies.length,1);
  assert.equal(next.strategies[0].failureClass,'SYNTAX');
});
