// 파일명: qa/vibe2-queue-control.test.mjs
// 역할: DAG/shard/responsible-file-conflict/work-stealing/backpressure/speculative fan-in 큐 계약을 검증한다.

import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {runInNewContext} from 'node:vm';
import {
  synchronizeOwnerDevelopmentHolds,
  assignQueuedRegressionFiles,
  SOURCE_CODEGEN_SHA256,
  ASSET_SOURCE_CODEGEN_SHA256,
  webSourceRetiredInCatalog,
  completeOwnerExclusiveGameScope,
  enqueueVibeTask,
  reserveNextVibeTask,
  reserveVibeTaskBatch,
  markVibeTaskAwaiting,
  releaseVibeTaskExecutionSlot,
  releaseCompletedWorkerArtifactSlots,
  workerArtifactTaskKey,
  settleVibeTask,
  applyVibeFanInResults,
  recordVibeNeuronResult,
  buildNeuralWorkerTransaction,
  recoverFixedFullWebTransportFailures,
  recoverFixedSourceCandidateGenerationFailures,
  recoverFixedAssetWorkOrderFailures,
  recoverStaleRunningReservations,
  recoverCompletedRunningReservations,
  recoverTransientWorkLockBlocks,
  recoverFanInRegressionFailure,
  verifyVibeWorkerSynchronization,
  packVibeQueueStorage,
  unpackVibeQueueStorage,
  readVibeQueueStorage,
  assertVibeQueueBlobSize,
  runQueueCommand
} from '../tools/vibe2-queue-control.mjs';
import { createVibeContinuousQueue, selectVibeQueueBatch, finishVibeQueueTask } from '../assets/vibe-continuous-queue.js';



test('폐기된 웹 소스 예약을 보류하고 정상 웹과 네이티브 작업은 보존한다',()=>{
  const retired={id:'bug-defense',canonical:{sources:{web:{state:'PERMANENTLY_REMOVED_REJECTED_TEST'}}}};
  const restored={...retired,canonical:{sources:{web:{state:'ACTIVE'}}}};
  const available={id:'fantasy-survival',canonical:{sources:{web:{state:'ACTIVE'}}}};
  const make=(id,gameId,target,sourceRoot)=>({
    id,gameId,target,sourceRoot,status:'queued',department:'development',
    type:'implementation',priority:'high',goal:'continue real game',
    responsibleFiles:[sourceRoot+'/index.html'],evidence:[]
  });
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
    make('old-web','bug-defense','web','web-games/bug-defense'),
    make('native','bug-defense','roblox','roblox-games/bug-defense'),
    make('live-web','fantasy-survival','web','web-games/fantasy-survival'),
    make('new-web','new-web-game','web','web-games/new-web-game')
  ]});
  assert.equal(webSourceRetiredInCatalog(retired),true);
  assert.equal(webSourceRetiredInCatalog(available),false);
  const catalog={games:[retired,available,{id:'new-web-game',canonical:{sources:{web:{state:'NEEDS_BOOTSTRAP'}}}}]};
  const held=synchronizeOwnerDevelopmentHolds(queue,{}, {catalog});
  const byId=new Map(held.tasks.map(item=>[item.id,item]));
  assert.equal(byId.get('old-web').ownerDevelopmentHold,true);
  assert.equal(byId.get('old-web').status,'queued','절대로 작업 이력을 삭제하거나 완료로 위조하지 않는다');
  for(const id of ['native','live-web','new-web'])assert.equal(byId.get(id).ownerDevelopmentHold,false);
  const reopened=synchronizeOwnerDevelopmentHolds(held,{}, {catalog:{games:[restored,available]}});
  assert.equal(reopened.tasks.find(task=>task.id==='old-web').ownerDevelopmentHold,false);
});

test('오너 마력숲 최우선 바이브 구현 예약은 기존 3종 집중개발보다 우선, 나머지는 계속 진행',()=>{
  const policy={developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}};
  const task=(id,gameId)=>({id,gameId,target:'roblox',department:'development',
    type:'implementation',goal:'implement current Roblox game',status:'queued',priority:'normal',
    sourceRoot:'roblox-games/'+gameId,responsibleFiles:['server/Game.server.luau']});
  const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[
    task('ordinary-roblox','party-rpg'),task('forest','fantasy-survival')
  ]});
  const one=reserveVibeTaskBatch(queue,{policy,maxConcurrentTasks:1,lane:'game-primary'});
  assert.deepEqual(one.tasks.map(t=>t.id),['forest']);
  const two=reserveVibeTaskBatch(queue,{policy,maxConcurrentTasks:2,lane:'game-primary'});
  assert.deepEqual(new Set(two.tasks.map(t=>t.id)),new Set(['forest','ordinary-roblox']));
});

test('focused existing queues get exact game-platform priority and spare workers still develop other games',()=>{
  const policy={developmentLifecycleMachine:{focusedDevelopmentCaretakers:{
    enabled:true,ownerFocusedGameIds:['party-rpg','insect-survival','deep-diver'],
    ownerFocusedGamePlatforms:{'party-rpg':'ROBLOX','insect-survival':'WEB','deep-diver':'WEB'},
    completionPursuit:{enabled:true,nonFocusedDevelopmentContinues:true}
  }},developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}};
  const task=(id,gameId,target)=>({id,gameId,target,department:'development',type:'implementation',
    goal:'develop',status:'queued',sourceRoot:`${target}-games/${gameId}`,
    responsibleFiles:[`${id}.js`],priority:'normal'});
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
    task('normal-older','ordinary','roblox'),
    task('wrong-platform','deep-diver','roblox'),
    task('focus-rpg','party-rpg','roblox'),
    task('focus-web','insect-survival','web')
  ]});
  const synced=synchronizeOwnerDevelopmentHolds(queue,policy);
  assert.equal(synced.tasks.find(item=>item.id==='focus-rpg').ownerFocusedCaretaker,true);
  assert.equal(synced.tasks.find(item=>item.id==='focus-web').ownerFocusedCaretaker,true);
  assert.equal(synced.tasks.find(item=>item.id==='wrong-platform').ownerFocusedCaretaker,false);
  assert.equal(synced.tasks.find(item=>item.id==='normal-older').priority,'normal');
  const first=reserveVibeTaskBatch(queue,{policy,maxConcurrentTasks:1,lane:'game-primary'});
  assert.equal(first.tasks[0].id,'focus-rpg');
  const spare=reserveVibeTaskBatch(queue,{policy,maxConcurrentTasks:4,lane:'game-primary'});
  assert.deepEqual(new Set(spare.tasks.map(item=>item.id)),
    new Set(['normal-older','wrong-platform','focus-rpg','focus-web']));
  assert.ok(spare.tasks.every(item=>item.ownerDevelopmentHold===false));
});

test('focused Web queue beats ordinary Roblox without starving remaining capacity',()=>{
  const policy={developmentLifecycleMachine:{focusedDevelopmentCaretakers:{
    enabled:true,ownerFocusedGameIds:['simple-rpg','insect-survival','cozy-island'],
    ownerFocusedGamePlatforms:{'simple-rpg':'ROBLOX','insect-survival':'WEB','cozy-island':'WEB'},
    completionPursuit:{enabled:true,nonFocusedDevelopmentContinues:true}
  }},developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}};
  const tasks=[
    {id:'ordinary-roblox',gameId:'ordinary',target:'roblox',department:'development',type:'implementation',
      status:'queued',goal:'develop',sourceRoot:'roblox-games/ordinary',responsibleFiles:['server/a.luau'],priority:'normal'},
    {id:'focused-web',gameId:'insect-survival',target:'web',department:'development',type:'implementation',
      status:'queued',goal:'develop',sourceRoot:'web-games/insect-survival',responsibleFiles:['index.html'],priority:'normal'}
  ];
  const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks});
  const one=reserveVibeTaskBatch(queue,{policy,maxConcurrentTasks:1,lane:'game-primary'});
  assert.deepEqual(one.tasks.map(task=>task.id),['focused-web']);
  const two=reserveVibeTaskBatch(queue,{policy,maxConcurrentTasks:2,lane:'game-primary'});
  assert.deepEqual(new Set(two.tasks.map(task=>task.id)),new Set(['ordinary-roblox','focused-web']));
});

const continuousWorkflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');

 
test('free AI quota exhaustion waits for provider retry window without using game retry budget',()=>{
  const resumeAt=new Date(Date.now()+60*60*1000).toISOString();
  const task={
    id:'quota-source-game',gameId:'quota-source-game',target:'roblox',department:'development',type:'implementation',
    goal:'preserve playable game while generating source',sourceRoot:'roblox-games/quota-source-game',
    responsibleFiles:['server/Game.server.luau'],status:'running',retries:2,maxRetries:4,
    reservationId:'quota-lease-1',reservationRunId:'4001',reservedAt:new Date().toISOString(),evidence:[]
  };
  const result={
    taskId:task.id,reservationId:task.reservationId,variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'EXTERNAL_AI_UNAVAILABLE',
      message:'GEMINI_FREE_TWO_MODEL_POOL_UNAVAILABLE_NO_LOCAL_FALLBACK:gemini-3.8-flash:HTTP_429,gemini-3.5-flash-lite:HTTP_429:NEXT_RETRY_AT='+resumeAt}
  };
  const settled=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[task]}),[result]);
  const waiting=settled.queue.tasks.find(row=>row.id===task.id);
  assert.equal(settled.applied[0].outcome,'DEFERRED_EXTERNAL_QUOTA');
  assert.equal(waiting.status,'blocked');
  assert.equal(waiting.blocker,'EXTERNAL_AI_QUOTA_COOLDOWN');
  assert.equal(waiting.retries,2,'rate limit must not consume game retry budget');
  assert.equal(waiting.reservationId,null,'provider cooling must free the old execution lease');
  assert.ok(waiting.evidence.includes('external-ai-quota-retry-at:'+settled.applied[0].retryAt));
  const early=recoverStaleRunningReservations(settled.queue,{nowMs:Date.parse(resumeAt)-1000});
  assert.equal(early.recovered,0);
  assert.equal(early.queue.tasks[0].status,'blocked');
  const ready=recoverStaleRunningReservations(early.queue,{nowMs:Date.parse(resumeAt)+1000});
  assert.equal(ready.recovered,1);
  assert.equal(ready.queue.tasks[0].status,'queued');
  assert.equal(ready.queue.tasks[0].retries,2);
  assert.equal(ready.queue.tasks[0].blocker,null);
});


// [무모델] 새 로블록스 원본 생성기 버전은 즉시 1회 재검토하고, 동일 버전 재실패는 차단한다.
// [공급자 복구] 다른 무료 제공자 오류는 Gemini 풀 한도 증거를 무효화하지 않는다.
test('canonical Gemini pool failures defer only verified two-slot provider cooldowns',()=>{
  const now=new Date().toISOString(),resumeAt=new Date(Date.now()+3600000).toISOString();
  const base={id:'free-provider-wait',gameId:'game-a',target:'web',department:'development',
    type:'implementation',goal:'fix existing source',sourceRoot:'web-games/game-a',
    responsibleFiles:['index.html'],status:'running',retries:3,maxRetries:5,
    reservationId:'provider-lease',reservationRunId:'7788',reservedAt:now,evidence:[]};
  const prefix='GEMINI_FREE_TWO_MODEL_POOL_UNAVAILABLE_NO_LOCAL_FALLBACK:';
  const allowed=[
    prefix+'gemini-3.8-flash:HTTP_429,gemini-3.5-flash-lite:HTTP_429,OPENROUTER:google/gemma-4-31b-it:free:HTTP_400:NEXT_RETRY_AT='+resumeAt,
    prefix+'gemini-3.8-flash:HTTP_404,gemini-3.5-flash-lite:COOLDOWN:NEXT_RETRY_AT='+resumeAt,
    prefix+'gemini-3.8-flash:HTTP_503,gemini-3.5-flash-lite:TRANSPORT_OR_TIMEOUT:NEXT_RETRY_AT='+resumeAt
  ];
  const denied=[
    'OPENROUTER:google/gemma-4-31b-it:free:HTTP_429:NEXT_RETRY_AT='+resumeAt,
    prefix+'gemini-3.8-flash:HTTP_429,gemini-3.5-flash-lite:HTTP_400:NEXT_RETRY_AT='+resumeAt,
    prefix+'gemini-3.8-flash:HTTP_429:NEXT_RETRY_AT='+resumeAt,
    prefix+'gemini-3x8-flash:HTTP_429,gemini-3.5-flash-lite:HTTP_429:NEXT_RETRY_AT='+resumeAt,
    prefix+'gemini-3.8-flash:HTTP_429,gemini-3.5-flash-lite:HTTP_429:CONTENT_POLICY_BLOCKED:NEXT_RETRY_AT='+resumeAt
  ];
  for(const [expected,messages] of [[true,allowed],[false,denied]]){
    for(const message of messages){
      const result={taskId:base.id,reservationId:base.reservationId,variant:'primary',outcome:'FAIL',
        blocker:'source-candidate-generation-failed',
        candidateFailure:{class:'EXTERNAL_AI_UNAVAILABLE',message}};
      const settled=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[base]}),[result]);
      assert.equal(settled.applied.some(row=>row.outcome==='DEFERRED_EXTERNAL_QUOTA'),expected,message);
      if(expected){
        assert.equal(settled.queue.tasks[0].status,'blocked');
        assert.equal(settled.queue.tasks[0].blocker,'EXTERNAL_AI_QUOTA_COOLDOWN');
        assert.equal(settled.queue.tasks[0].retries,3);
        assert.equal(settled.queue.tasks[0].reservationId,null);
      }
    }
  }
});

test('model-free Roblox source misses retry once per source worker revision without hourly delay',()=>{
  const first={id:'no-model-roblox',gameId:'island-a',target:'roblox',department:'development',type:'implementation',
    goal:'repair exact existing source',sourceRoot:'roblox-games/island-a',responsibleFiles:['server/Game.server.luau'],
    status:'running',retries:3,maxRetries:3,reservationId:'no-model-lease',
    reservationRunId:'4077',reservedAt:new Date().toISOString(),evidence:[]};
  const second={...first,id:'independent-native',gameId:'island-b',sourceRoot:'roblox-games/island-b',
    status:'queued',retries:0,reservationId:null,reservationRunId:null,reservedAt:null};
  const result={taskId:first.id,reservationId:first.reservationId,variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'NO_MODEL_SOURCE_REPAIR_UNAVAILABLE',
      message:'ROBLOX_NO_MODEL_SOURCE_REPAIR_UNAVAILABLE: verified responsible-source edit required'}};
  const settled=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[first,second]}),[result]);
  const task=settled.queue.tasks.find(x=>x.id===first.id);
  assert.equal(settled.applied[0].outcome,'DEFERRED_NO_MODEL');
  assert.equal(settled.applied[0].retryMode,'SOURCE_WORKER_REVISION');
  assert.equal(task.status,'blocked');
  assert.equal(task.blocker,'SOURCE_MODEL_UNAVAILABLE');
  assert.equal(task.lastOutcome,'MODEL_FREE_SOURCE_NOT_APPLICABLE');
  assert.equal(task.retries,3,'absence of an external model must not exhaust game retries');
  assert.equal(task.reservationId,null);
  assert.equal(task.neuronExpectedVariants,0);
  assert.ok(task.evidence.includes('model-free-deterministic-unavailable:v1'));
  assert.ok(task.evidence.includes('source-no-model-failure-kind:DETERMINISTIC_ROBLOX'));
  assert.ok(!task.evidence.some(x=>x.startsWith('source-no-model-retry-at:')),'native codegen should never get an artificial hourly retry');
  const selected=reserveVibeTaskBatch(settled.queue,{maxConcurrentTasks:1,lane:'game-primary'});
  assert.deepEqual(selected.tasks.map(t=>t.id),['no-model-roblox'],
    'existing canonical reserve must immediately retry the native task after generator revision');
  assert.equal(selected.queue.tasks.find(t=>t.id==='independent-native').status,'queued');
  const recovered=recoverStaleRunningReservations(settled.queue,{nowMs:Date.now()});
  const next=recovered.queue.tasks.find(x=>x.id===first.id);
  assert.equal(recovered.recovered,1);
  assert.equal(next.status,'queued');
  assert.equal(next.retries,3);
  assert.equal(next.blocker,null);
  assert.equal(next.lastOutcome,'MODEL_FREE_NATIVE_CODEGEN_RECHECK');
  assert.notEqual(next.status,'done');
  assert.equal(next.evidence.filter(x=>x.startsWith('source-no-model-codegen-sha256:')).length,1);
  const replay={...next,status:'running',reservationId:'next-lease'};
  const repeat=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[replay]}),
    [{...result,reservationId:'next-lease'}]);
  const unchanged=recoverStaleRunningReservations(repeat.queue,{nowMs:Date.now()+2*60*60*1000});
  assert.equal(unchanged.recovered,0,'same generator revision must not cause an infinite retry cycle');
  assert.equal(unchanged.queue.tasks.find(x=>x.id===first.id).status,'blocked');
  const oldCodegen=repeat.queue.tasks[0];
  const oldFingerprint='source-no-model-codegen-sha256:'+'0'.repeat(64);
  const changed={...oldCodegen,evidence:[
    ...(oldCodegen.evidence||[]).filter(v=>!v.startsWith('source-no-model-codegen-sha256:')
      &&!v.startsWith('source-no-model-attempt-sha256:')),
    oldFingerprint]};
  const afterUpgrade=recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[changed]}),{nowMs:Date.now()});
  assert.equal(afterUpgrade.recovered,1,'changed source worker revision must immediately admit a new attempt');
  assert.equal(afterUpgrade.queue.tasks[0].status,'queued');
  assert.equal(afterUpgrade.queue.tasks[0].evidence.filter(v=>v.startsWith('source-no-model-codegen-sha256:')).length,1);
});


test('official Studio evidence change retries one native causal candidate, same cause stays deduplicated',()=>{
  const failure=(count,run)=>({authority:'roblox-official-studio-mcp-product-quality-failure',
    workflowRunId:run,repairSurfaces:['MOBILE_UI'],qualityFailureDetails:[{
      id:'adaptive-ui-commercial-quality',repairSurface:'MOBILE_UI',
      observed:JSON.stringify({overlapPairs:count,largeBlockingOverlayCount:0})}]});
  const task={id:'studio-queue-evidence',gameId:'fantasy-survival',target:'roblox',
    department:'development',type:'implementation',goal:'repair current studio UI source',
    sourceRoot:'roblox-games/fantasy-survival',responsibleFiles:['shared/RobloxCommonUI.luau'],
    status:'blocked',blocker:'SOURCE_MODEL_UNAVAILABLE',retries:5,maxRetries:5,
    evidence:['source-no-model-failure-kind:DETERMINISTIC_ROBLOX'],
    buildUpDirective:{directiveId:'native-studio-quality',gameId:'fantasy-survival',
      playtestRuntimeFindings:{studioQualityFailure:failure(8,4077)}}};
  const recover=task=>recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[task]}),{nowMs:Date.now()});
  const initial=recover(task);
  assert.equal(initial.recovered,1);
  const first=initial.queue.tasks[0];
  assert.ok(first.evidence.some(x=>x.startsWith('source-no-model-attempt-sha256:')));
  const blocked={...first,status:'blocked',blocker:'SOURCE_MODEL_UNAVAILABLE'};
  assert.equal(recover(blocked).recovered,0,'identical cause and worker must remain blocked');
  const same={...blocked,buildUpDirective:{...blocked.buildUpDirective,
    playtestRuntimeFindings:{studioQualityFailure:failure(8,4078)}}};
  assert.equal(recover(same).recovered,0,'new run id alone is not improved evidence');
  const improved={...blocked,buildUpDirective:{...blocked.buildUpDirective,
    playtestRuntimeFindings:{studioQualityFailure:failure(5,4079)}}};
  const second=recover(improved);
  assert.equal(second.recovered,1,'new official actionable UI observation reopens the same original source');
  assert.equal(second.queue.tasks[0].lastOutcome,'MODEL_FREE_NATIVE_STUDIO_EVIDENCE_RECHECK');
  assert.equal(second.queue.tasks[0].retries,5,'evidence recheck does not consume retries');
  assert.equal(second.queue.tasks[0].evidence.filter(x=>x.startsWith('source-no-model-attempt-sha256:')).length,2);
  const back={...second.queue.tasks[0],status:'blocked',blocker:'SOURCE_MODEL_UNAVAILABLE',
    buildUpDirective:task.buildUpDirective};
  assert.equal(recover(back).recovered,0,'old attempted observation must not restart a failure loop');
  const spoof={...blocked,buildUpDirective:{...blocked.buildUpDirective,
    playtestRuntimeFindings:{studioQualityFailure:{
      ...failure(5,4080),authority:'unverified-label'}}}};
  assert.equal(recover(spoof).recovered,0,'unverified metadata cannot reopen a blocked native task');
  const missing={...blocked,buildUpDirective:{...blocked.buildUpDirective,playtestRuntimeFindings:{}}};
  assert.equal(recover(missing).recovered,0,'missing Studio evidence must not create another attempt for unchanged codegen');
});

test('offline pattern-coder source revision reopens only the exact safe game without waiting six hours',()=>{
  const generatorFiles=[
    'vibe2-v4-pattern-coder.mjs','vibe2-source-worker.mjs','vibe2-v59-autonomy.mjs',
    'vibe2-complex-intent.mjs','vibe2-complex-work-planner.mjs',
    'vibe2-game-source-index.mjs','company-build-up-directive.mjs'
  ];
  const digest=(rewritePattern)=>createHash('sha256').update(generatorFiles.map(file=>{
    const raw=fs.readFileSync(new URL('../tools/'+file,import.meta.url),'utf8');
    const content=file==='vibe2-v4-pattern-coder.mjs'&&rewritePattern
      ?raw+'\n// prior offline generator candidate without the new behavior\n':raw;
    return file+'\n'+content;
  }).join('\n')).digest('hex');
  assert.equal(SOURCE_CODEGEN_SHA256,digest(false),
    'offline recheck fingerprint must include executable Vibe4 pattern-coder source');
  const priorSha=digest(true);
  assert.notEqual(priorSha,SOURCE_CODEGEN_SHA256);
  const retryAt=new Date(Date.now()+6*60*60*1000).toISOString();
  const base={id:'forest-offline',gameId:'forest',target:'web',
    department:'development',type:'implementation',
    sourceRoot:'web-games/forest',responsibleFiles:['index.html'],
    status:'blocked',blocker:'OFFLINE_RECIPE_UNAVAILABLE',retries:2,
    evidence:['source-offline-pattern-codegen-sha256:'+priorSha,
      'source-offline-pattern-retry-at:'+retryAt]};
  const revived=recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[base]}),
    {nowMs:Date.now()});
  assert.equal(revived.recovered,1,'new offline generator must retry before six-hour deadline');
  const task=revived.queue.tasks[0];
  assert.equal(task.status,'queued');
  assert.equal(task.retries,2);
  assert.equal(task.lastOutcome,'OFFLINE_RECIPE_CAPABILITY_RECHECK');
  assert.ok(task.evidence.includes('source-offline-pattern-codegen-sha256:'+SOURCE_CODEGEN_SHA256));
  const unchanged=recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[
    {...task,status:'blocked',blocker:'OFFLINE_RECIPE_UNAVAILABLE'}
  ]}),{nowMs:Date.now()});
  assert.equal(unchanged.recovered,0,'unchanged generator must not cause a tight retry loop');
  for(const field of ['ownerDevelopmentHold','ownerDevelopmentStopped','requiresOwnerDecision',
    'protectedChange','paidResourceRequired','securityReviewRequired','securityQuarantined']){
    const held={...base,[field]:true};
    const normalized=createVibeContinuousQueue({tasks:[held]});
    assert.equal(normalized.tasks[0][field],true,field+' must survive canonical normalization');
    const gated=recoverStaleRunningReservations(normalized,
      {nowMs:Date.now()+7*60*60*1000});
    assert.equal(gated.recovered,0,field+' must stay fail-closed even on code revision');
    assert.equal(gated.queue.tasks[0].status,'blocked');
    assert.equal(gated.queue.tasks[0].blocker,'OFFLINE_RECIPE_UNAVAILABLE');
    assert.deepEqual(gated.queue.tasks[0].evidence,held.evidence);
  }
});

test('zero-attempt Vibe4 missing pattern defers and frees capacity without pretending source QA passed',()=>{
  const base={id:'owner-offline-missing',gameId:'owner-web-game',target:'web',
    department:'development',type:'implementation',goal:'owner change requires a verified source recipe',
    sourceRoot:'web-games/owner-web-game',responsibleFiles:['index.html'],
    status:'running',retries:2,maxRetries:2,reservationId:'owner-offline-lease',
    reservationRunId:'4083',reservedAt:new Date().toISOString(),evidence:[]};
  const other={...base,id:'independent-game',gameId:'another-game',
    status:'queued',reservationId:null,reservationRunId:null,reservedAt:null,retries:0};
  const failed={taskId:base.id,reservationId:base.reservationId,variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'VIBE4_OFFLINE_PATTERN_UNAVAILABLE',
      message:'VIBE4_OFFLINE_PATTERN_UNAVAILABLE: no proven offline candidate for the requested owner scope'},
    metrics:{candidateGenerationAttempts:0}};
  const settled=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[base,other]}),[failed]);
  assert.equal(settled.applied[0].outcome,'DEFERRED_OFFLINE_RECIPE');
  assert.equal(settled.applied[0].capability,'VERIFIED_SOURCE_BOUND_RECIPE_REQUIRED');
  const waiting=settled.queue.tasks.find(row=>row.id===base.id);
  assert.equal(waiting.status,'blocked');
  assert.equal(waiting.blocker,'OFFLINE_RECIPE_UNAVAILABLE');
  assert.equal(waiting.retries,2);
  assert.equal(waiting.lastOutcome,'OFFLINE_RECIPE_CAPABILITY_GAP');
  assert.equal(waiting.reservationId,null);
  assert.equal(waiting.neuronExpectedVariants,0);
  assert.ok(!waiting.evidence.includes('source-qa-verified'));
  assert.ok(waiting.evidence.includes('offline-recipe-capability-gap:v1'));
  assert.equal(settled.applied[0].retryMode,'SOURCE_WORKER_REVISION');
  assert.equal(settled.applied[0].retryAt,undefined);
  assert.ok(waiting.evidence.includes('source-offline-pattern-retry-mode:SOURCE_WORKER_REVISION'));
  assert.equal(waiting.evidence.some(value=>value.startsWith('source-offline-pattern-retry-at:')),false);
  const muchLater=Date.now()+12*60*60*1000;
  assert.equal(recoverStaleRunningReservations(settled.queue,{nowMs:muchLater}).recovered,0,
    'six-hour elapsed time is not new causal evidence');
  const oldGenerator={...waiting,evidence:waiting.evidence.filter(v=>!v.startsWith('source-offline-pattern-codegen-sha256:'))};
  const revised=recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[oldGenerator]}),{nowMs:Date.now()});
  assert.equal(revised.recovered,1,'a real generator revision bypasses the six-hour wait');
  const blockedAgain={...revised.queue.tasks[0],status:'blocked',blocker:'OFFLINE_RECIPE_UNAVAILABLE'};
  assert.equal(recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[blockedAgain]}),{nowMs:muchLater}).recovered,0,
    'the same revision cannot reopen a failure loop even after twelve hours');
  const independent=reserveVibeTaskBatch(settled.queue,{maxConcurrentTasks:1,lane:'game-primary'});
  assert.deepEqual(independent.tasks.map(row=>row.id),['independent-game']);
  const resumed=recoverStaleRunningReservations(settled.queue,{nowMs:muchLater});
  assert.equal(resumed.recovered,0);
  assert.equal(resumed.queue.tasks.find(row=>row.id===base.id).status,'blocked');
  assert.equal(resumed.queue.tasks.find(row=>row.id===base.id).retries,2);
  const replay={...waiting,status:'running',reservationId:'next-lease'};
  const again=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[replay]}),
    [{...failed,reservationId:'next-lease'}]);
  assert.equal(again.queue.tasks[0].evidence.filter(v=>v.startsWith('source-offline-pattern-codegen-sha256:')).length,1);
  assert.equal(again.applied[0].retryMode,'SOURCE_WORKER_REVISION');
  assert.equal(recoverStaleRunningReservations(again.queue,{nowMs:muchLater}).recovered,0,
    'same generator must remain blocked after another identical failure');
});

test('unverified offline failures cannot masquerade as recipe capability gaps',()=>{
  const base={id:'invalid-offline',gameId:'game',target:'web',department:'development',type:'implementation',
    goal:'repair game',responsibleFiles:['index.html'],sourceRoot:'web-games/game',status:'running',
    retries:0,maxRetries:2,reservationId:'lease',evidence:[]};
  const failed={taskId:base.id,reservationId:'lease',variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'VIBE4_OFFLINE_PATTERN_UNAVAILABLE',message:'malformed result'},
    metrics:{candidateGenerationAttempts:1}};
  const result=applyVibeFanInResults(createVibeContinuousQueue({tasks:[base]}),[failed]);
  assert.notEqual(result.applied[0].outcome,'DEFERRED_OFFLINE_RECIPE');
  assert.notEqual(result.queue.tasks[0].blocker,'OFFLINE_RECIPE_UNAVAILABLE');
});

test('missing model credentials defer exact source mutation but leave other queued tasks runnable',()=>{
  const target={id:'missing-model-web',gameId:'browser-game',target:'web',department:'development',type:'implementation',
    goal:'existing file repair',sourceRoot:'web-games/browser-game',responsibleFiles:['index.html'],
    status:'running',retries:1,maxRetries:2,reservationId:'web-model-lease',reservationRunId:'4078',
    reservedAt:new Date().toISOString(),evidence:[]};
  const result={taskId:target.id,reservationId:target.reservationId,variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',candidateFailure:{class:'EXTERNAL_AI_UNAVAILABLE',
    message:'GEMINI_API_KEY_MISSING_NO_LOCAL_FALLBACK'}};
  const settled=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[target]}),[result]);
  assert.equal(settled.applied[0].outcome,'DEFERRED_NO_MODEL');
  assert.equal(settled.queue.tasks[0].status,'blocked');
  assert.equal(settled.queue.tasks[0].retries,1);
  assert.equal(settled.queue.tasks[0].blocker,'SOURCE_MODEL_UNAVAILABLE');
  assert.ok(settled.queue.tasks[0].evidence.includes('source-no-model-failure-kind:EXTERNAL_AI'));
  assert.equal(recoverStaleRunningReservations(settled.queue,{nowMs:Date.now()}).recovered,0,
    'external model availability must still respect the existing provider cooldown');
  const replay={...settled.queue.tasks[0],status:'running',reservationId:'web-model-lease-2'};
  const repeat=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[replay]}),
    [{...result,reservationId:'web-model-lease-2'}]);
  assert.equal(repeat.queue.tasks[0].evidence.filter(x=>x.startsWith('source-no-model-retry-at:')).length,1,
    'the periodic retry marker must be deduplicated instead of growing queue storage');
});

// 웹 상시 두 게임: 실제 예약·완료·대기 복구를 거쳐 서로 다른 게임을 유지한다.
test('canonical web target fills two distinct games and refills a released game without cancelling native work',()=>{
  const policy={developmentSpeedExecution:{webGameFlow:{enabled:true,targetConcurrentGames:2}}};
  const task=(id,gameId,target='web',extra={})=>({id,gameId,target,goal:'develop',department:'development',type:'implementation',status:'queued',sourceRoot:`${target}-games/${gameId}`,responsibleFiles:[`${id}.js`],...extra});
  const reservation={id:'web-two:1',runId:'live-web',reservedAt:new Date().toISOString()};
  const queue=createVibeContinuousQueue({maxConcurrentTasks:8,tasks:[task('a-1','a'),task('a-2','a'),task('b','b'),task('c','c'),task('roblox','r','roblox'),task('unity','u','unity')]});
  const first=reserveVibeTaskBatch(queue,{maxConcurrentTasks:8,lane:'game-primary',policy,reservation});
  assert.deepEqual([...first.selection.webGameFlow.activeGameIds].sort(),['a','b']);
  assert.equal(first.tasks.filter(t=>t.gameId==='a').length,2);
  assert.ok(first.tasks.some(t=>t.target==='roblox')&&first.tasks.some(t=>t.target==='unity'));
  assert.equal(first.queue.tasks.find(t=>t.id==='c').status,'queued');
  const waiting=markVibeTaskAwaiting(first.queue,{taskId:'b',blocker:'candidate-awaiting-qa-and-deployment'});
  const next=reserveVibeTaskBatch(waiting,{maxConcurrentTasks:8,lane:'game-primary',policy,reservation});
  assert.deepEqual(next.tasks.map(t=>t.id),['c']);
  assert.deepEqual([...next.selection.webGameFlow.activeGameIds].sort(),['a','c']);
  assert.equal(next.queue.tasks.find(t=>t.id==='b').status,'running');
  assert.equal(next.queue.tasks.find(t=>t.id==='roblox').status,'running');
});

test('web target preserves holds, exact file conflicts and existing excess work while reporting real shortage',()=>{
  const policy={developmentSpeedExecution:{webGameFlow:{enabled:true,targetConcurrentGames:2}},ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['held']}}};
  const tasks=['held','a','b','c'].map(id=>({id,gameId:id,target:'web',goal:'develop',department:'development',type:'implementation',status:'queued',sourceRoot:`web-games/${id}`,responsibleFiles:['index.html']}));
  const one=reserveVibeTaskBatch({tasks:tasks.slice(0,2),maxConcurrentTasks:4},{policy});
  assert.deepEqual(one.tasks.map(t=>t.id),['a']);assert.equal(one.selection.webGameFlow.shortfall,1);
  const reservation={id:'current',runId:'current',reservedAt:new Date().toISOString()};
  const excess=tasks.slice(1).map(t=>({...t,status:'running',reservationId:'current',reservationRunId:'current',reservedAt:reservation.reservedAt}));
  const next=reserveVibeTaskBatch({tasks:[...excess,{...tasks[1],id:'new',gameId:'new',sourceRoot:'web-games/new'}],maxConcurrentTasks:8},{policy,reservation});
  assert.equal(next.tasks.length,0);assert.equal(next.queue.tasks.filter(t=>t.status==='running').length,3);
  const locked=reserveVibeTaskBatch({tasks:[excess[0],{...tasks[1],id:'a-conflict'},tasks[2]],maxConcurrentTasks:4},{policy,reservation});
  assert.deepEqual(locked.tasks.map(t=>t.id),['b']);
});

test('web two-game floor is reserved before ordinary platform weight and never applies to learning or assets',()=>{
  const policy={developmentSpeedExecution:{webGameFlow:{enabled:true,targetConcurrentGames:2}}};
  const tasks=['roblox','unity','web'].flatMap(target=>Array.from({length:8},(_,i)=>({id:`${target}-${i}`,gameId:`${target}-${i}`,target,goal:'develop',department:'development',type:'implementation',status:'queued',sourceRoot:`${target}-games/${target}-${i}`,responsibleFiles:['index.js']})));
  const result=reserveVibeTaskBatch({tasks,maxConcurrentTasks:9},{policy,maxConcurrentTasks:9});
  assert.equal(new Set(result.tasks.filter(t=>t.target==='web').map(t=>t.gameId)).size,2);
  assert.equal(result.tasks.filter(t=>t.target==='unity').length,1);
  assert.equal(result.tasks.filter(t=>t.target==='roblox').length,6);
  const assets=reserveVibeTaskBatch({tasks:tasks.filter(t=>t.target==='web').map(t=>({...t,assetProductionLane:true})),maxConcurrentTasks:8},{policy,lane:'asset-development',maxConcurrentTasks:8});
  assert.equal(assets.tasks.length,8);assert.equal(assets.selection.webGameFlow.target,0);
});

function add(queue, id, gameId, target='unity', extra={}) {
  return enqueueVibeTask(queue,{ id, gameId, target, goal:`${id} 작업`, sourceRoot:`${target}-games/${gameId}`, ...extra });
}

test('enqueue and reservation retain the exact single-object motion source binding',()=>{
  const unit={objectId:'ghost-one',clipId:'walk',sourcePath:'Motion.luau',sourceHash:'current-source',sourceWindow:'function Motion.walk() end',objectBindingEvidence:'ghost-one',clipBindingEvidence:'Motion.walk',objectCount:1,motionCount:1,estimatedModificationMinutes:60,lockedSource:['Motion.walk'],preservedAxes:{}};
  const queue=add(createVibeContinuousQueue(),'ghost-one-walk','fantasy-survival','roblox',{
    assetProductionLane:true,responsibleFiles:['roblox-games/fantasy-survival/Motion.luau'],
    evidence:['asset-production-parallel:v1','single-object-motion-repair:v1'],motionRepairWorkUnit:unit
  });
  assert.deepEqual(queue.tasks[0].motionRepairWorkUnit,unit);
  unit.lockedSource.push('later caller mutation');
  assert.deepEqual(queue.tasks[0].motionRepairWorkUnit.lockedSource,['Motion.walk']);
  const reserved=reserveNextVibeTask(queue,{lane:'asset-development',policy:{}});
  assert.equal(reserved.reserved,true);
  assert.deepEqual(reserved.task.motionRepairWorkUnit,queue.tasks[0].motionRepairWorkUnit);
});

test('asset detail review survives existing queue normalization and reservation without granting execution authority',()=>{
  const review={styles:['CARTOON'],platforms:['ROBLOX'],captureContract:{cameraHash:'camera',lightingHash:'light',actionId:'idle',seed:1,durationSeconds:1,normalizedTimes:[0,.5,1]},
    captures:[{recipeId:'prop',sourceHash:'original',artifactRef:'qa/prop.png',artifactHash:'current-capture'}],
    findings:[{id:'defect',recipeId:'prop',failureCode:'OVERLAP',region:'base',parameterKeys:['clearance'],normalizedTimeRange:[0,1]}]};
  const queue=add(createVibeContinuousQueue(),'detail-prop','fantasy-survival','roblox',{
    assetProductionLane:true,responsibleFiles:['roblox-games/fantasy-survival/World.luau'],
    evidence:['asset-production-parallel:v1'],assetDetailReview:review
  });
  const baseline=structuredClone(review);
  review.findings[0].parameterKeys.push('unrelated');
  assert.deepEqual(queue.tasks[0].assetDetailReview,baseline);
  const restored=createVibeContinuousQueue(JSON.parse(JSON.stringify(queue)));
  const reserved=reserveNextVibeTask(restored,{lane:'asset-development',policy:{}});
  assert.equal(reserved.reserved,true);
  assert.deepEqual(reserved.task.assetDetailReview,baseline);
  assert.notEqual(reserved.task.status,'verified');
  const plain=createVibeContinuousQueue({tasks:[{id:'plain'}]}).tasks[0];
  assert.equal(Object.hasOwn(plain,'assetDetailReview'),false);
});

test('internal asset focus reserves 63 independent objects without consuming game presentation tasks',()=>{
  const tasks=Array.from({length:100},(_,i)=>({id:'motion-'+i,gameId:'fantasy-survival',target:'roblox',department:'graphics',type:'implementation',goal:'motion',assetProductionLane:true,ownerDirective:true,priority:'critical',status:'queued',sourceRoot:'assets/roblox/world-ghosts/motions',responsibleFiles:['assets/roblox/world-ghosts/motions/ghost-'+i+'.luau'],motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:'ghost-'+i,clipId:'walk'}}));
  tasks.push({id:'game-presentation',gameId:'other',target:'roblox',goal:'game',assetProductionLane:true,status:'queued',priority:'critical',ownerDirective:true,responsibleFiles:['roblox-games/other/client/Game.client.luau']});
  const policy={assetProductionParallelContract:{parallelism:{internalAssetFocus:{enabled:true}}}};
  const batch=reserveVibeTaskBatch({tasks,maxConcurrentTasks:256},{lane:'asset-development',maxConcurrentTasks:64,policy});
  assert.equal(batch.tasks.length,63);
  assert.equal(new Set(batch.tasks.flatMap(task=>task.responsibleFiles)).size,63);
  assert.ok(batch.tasks.every(task=>task.motionRepairWorkUnit?.scope==='INTERNAL_ASSET_LIBRARY'));
  assert.equal(batch.queue.tasks.find(task=>task.id==='game-presentation').status,'queued');
  const next=reserveVibeTaskBatch(batch.queue,{lane:'asset-development',maxConcurrentTasks:64,policy});
  assert.equal(next.tasks.length,0);
});

test('shared queue retains first and latest shadow observations without growing on every retry',()=>{
  const evidence=[
    'source-revision:abc','neural-work-graph-shadow:first','neural-event-shadow:first','neural-shadow-feedback:first',
    'neural-root-cause:first','neural-work-graph-shadow:middle','neural-event-shadow:middle','neural-shadow-feedback:middle',
    'failure-cause:real','neural-work-graph-shadow:latest','neural-event-shadow:latest','neural-shadow-feedback:latest',
    'neural-root-cause:latest'
  ];
  const first=createVibeContinuousQueue({tasks:[{id:'evidence',gameId:'evidence',target:'roblox',evidence}]});
  const retained=first.tasks[0].evidence;
  assert.deepEqual(retained.filter(value=>value.startsWith('neural-work-graph-shadow:')),['neural-work-graph-shadow:first','neural-work-graph-shadow:latest']);
  assert.deepEqual(retained.filter(value=>value.startsWith('neural-event-shadow:')),['neural-event-shadow:first','neural-event-shadow:latest']);
  assert.deepEqual(retained.filter(value=>value.startsWith('neural-shadow-feedback:')),['neural-shadow-feedback:first','neural-shadow-feedback:latest']);
  assert.ok(retained.includes('source-revision:abc'));
  assert.ok(retained.includes('failure-cause:real'));
  assert.deepEqual(retained.filter(value=>value.startsWith('neural-root-cause:')),['neural-root-cause:first','neural-root-cause:latest']);
  assert.deepEqual(createVibeContinuousQueue(first).tasks[0].evidence,retained);
});

test('legacy Roblox roots cannot reserve overlapping source files in one wave',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[
    {id:'release-focus',goal:'Repair shared Roblox client',gameId:'same',target:'roblox',department:'development',type:'implementation',status:'queued',
      sourceRoot:'roblox-games/same',responsibleFiles:['roblox-games/same/client/Game.client.luau'],releaseState:'release-confirmed',priority:'high'},
    {id:'second-gate',goal:'Repair shared Roblox client',gameId:'same',target:'roblox',department:'development',type:'implementation',status:'queued',
      sourceRoot:'roblox:same',responsibleFiles:['roblox-games/same/client/Game.client.luau'],priority:'normal'},
    {id:'studio-repair',goal:'Repair shared Roblox client',gameId:'same',target:'roblox',department:'development',type:'implementation',status:'queued',
      responsibleFiles:['roblox-games/same/client/Game.client.luau'],priority:'normal'}
  ]});
  assert.ok(queue.tasks.every(row=>row.sourceRoot==='roblox-games/same'));
  const selected=selectVibeQueueBatch(queue,{lane:'game-primary',maxConcurrentTasks:20});
  assert.equal(selected.selected.length,1);
  assert.equal(selected.selected[0].id,'release-focus');
  const reserved=reserveVibeTaskBatch(queue,{lane:'game-primary',maxConcurrentTasks:20});
  assert.equal(reserved.matrix.length,1);
  assert.equal(reserved.matrix[0].taskId,'release-focus');
});

test('runtime-evidence wait releases ordinary file locks only after CAUSAL_REPAIR routing',()=>{
  const common={
    gameId:'repair-game',target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/repair-game',
    responsibleFiles:['roblox-games/repair-game/client/Game.client.luau']
  };
  const waiting={
    id:'runtime-wait',goal:'await exact runtime evidence',status:'running',
    blocker:'candidate-awaiting-runtime-evidence',buildUpNextAction:'CAUSAL_REPAIR',...common
  };
  const repair={
    id:'source-repair',goal:'repair failed Studio product path',status:'queued',
    priority:'critical',retryPolicy:'UNLIMITED_CAUSAL_REPAIR',...common
  };
  const released=selectVibeQueueBatch(createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[waiting,repair]}),{
    lane:'game-primary',maxConcurrentTasks:4
  });
  assert.deepEqual(released.selected.map(task=>task.id),['source-repair']);
  assert.equal(released.deferredConflicts.some(row=>row.task.id==='source-repair'),false);

  const retainedWaiting={
    ...waiting,
    retainedResponsibleFileLocks:['roblox-games/repair-game/client/Game.client.luau']
  };
  const retained=selectVibeQueueBatch(createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[retainedWaiting,repair]}),{
    lane:'game-primary',maxConcurrentTasks:4
  });
  assert.equal(retained.selected.some(task=>task.id==='source-repair'),false);
  const conflict=retained.deferredConflicts.find(row=>row.task.id==='source-repair');
  assert.ok(conflict);
  assert.equal(conflict.reason,'responsible-file-conflict');
  assert.equal(conflict.conflictTaskId,'runtime-wait');
});


test('slot-released fan-in wait releases ordinary source conflicts while explicit retained locks still serialize',()=>{
  const file='unity-games/demo/Assets/Scripts/PrototypeAnimatedVisuals.cs';
  const common={
    gameId:'demo',target:'unity',department:'development',type:'implementation',
    sourceRoot:'unity-games/demo',responsibleFiles:[file]
  };
  const running={
    id:'demo-unity-web-repair-v1',goal:'finish existing worker result fan-in',
    status:'running',executionLane:'game-primary',...common
  };
  const asset={
    id:'demo-unity-presentation-asset-adaptation-v1',goal:'native presentation asset adaptation',
    status:'queued',executionLane:'asset-development',assetProductionLane:true,...common
  };

  const released=releaseVibeTaskExecutionSlot(createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[running,asset]}),{
    taskId:running.id,evidence:['worker-artifact-slot-release:v1']
  });
  assert.equal(released.released,true);
  const waiting=released.queue.tasks.find(row=>row.id===running.id);
  assert.equal(waiting.blocker,'slot-released-awaiting-fan-in');
  assert.deepEqual([...waiting.retainedResponsibleFileLocks],[]);

  const available=selectVibeQueueBatch(released.queue,{lane:'asset-development',maxConcurrentTasks:4});
  assert.equal(available.selected.some(row=>row.id===asset.id),true);
  assert.equal(available.deferredConflicts.some(row=>row.task.id===asset.id),false);

  const legacyWaiting={
    ...running,
    blocker:'slot-released-awaiting-fan-in',
    evidence:['worker-artifact-slot-release:v1'],
    retainedResponsibleFileLocks:[file]
  };
  const legacy=selectVibeQueueBatch(createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[legacyWaiting,asset]}),{
    lane:'asset-development',maxConcurrentTasks:4
  });
  assert.equal(legacy.selected.some(row=>row.id===asset.id),true);
  assert.equal(legacy.deferredConflicts.some(row=>row.task.id===asset.id),false);

  const retainedQueue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
    {...running,retainedResponsibleFileLocks:[file]},
    asset
  ]});
  const retainedRelease=releaseVibeTaskExecutionSlot(retainedQueue,{
    taskId:running.id,evidence:['worker-artifact-slot-release:v1']
  });
  const retainedTask=retainedRelease.queue.tasks.find(row=>row.id===running.id);
  assert.deepEqual([...retainedTask.retainedResponsibleFileLocks],[file]);
  assert.ok(retainedTask.evidence.includes('worker-slot-explicit-retained-locks:v1'));
  const blocked=selectVibeQueueBatch(retainedRelease.queue,{lane:'asset-development',maxConcurrentTasks:4});
  assert.equal(blocked.selected.some(row=>row.id===asset.id),false);
  const conflict=blocked.deferredConflicts.find(row=>row.task.id===asset.id);
  assert.ok(conflict);
  assert.equal(conflict.reason,'responsible-file-conflict');
  assert.equal(conflict.conflictTaskId,running.id);
});

test('transient work lock conflicts are requeued without consuming retry budget or poisoning failure learning',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[{
    id:'visual-lock',gameId:'visual-game',target:'roblox',department:'development',type:'implementation',
    goal:'presentation pass',status:'running',sourceRoot:'roblox-games/visual-game',
    responsibleFiles:['client/Game.client.luau'],retries:2,maxRetries:null,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',
    evidence:['presentation-pass:ASSET_ADAPTATION']
  }]});
  const result=applyVibeFanInResults(queue,[{
    taskId:'visual-lock',variant:'primary',outcome:'BLOCKED',blocker:'work-lock-conflict:not-acquired',
    evidence:['worker-route:text-source-worker']
  }]);
  const task=result.queue.tasks.find(row=>row.id==='visual-lock');
  assert.equal(task.status,'queued');
  assert.equal(task.retries,2);
  assert.equal(task.blocker,null);
  assert.equal(task.lastOutcome,'DEFERRED_BY_WORK_LOCK');
  assert.ok(task.evidence.includes('recovery:transient-work-lock-requeue-v1'));
  assert.ok(task.evidence.includes('transient-work-lock-deferred:work-lock-conflict:not-acquired'));
  assert.equal(task.evidence.some(value=>value==='failure-cause:work-lock-conflict:not-acquired'),false);
  assert.equal(result.applied[0].outcome,'REQUEUED_TRANSIENT_LOCK');
});

test('fan-in index preserves each task identity after earlier groups requeue and queue normalization',()=>{
  const tasks=['first','middle','last'].map(id=>({
    id,gameId:id,target:'roblox',department:'development',type:'implementation',
    goal:'verified scoped asset fix',status:'running',sourceRoot:`roblox-games/${id}`,
    responsibleFiles:['client/Game.client.luau'],retries:1,evidence:[]
  }));
  const queue=createVibeContinuousQueue({maxConcurrentTasks:8,tasks});
  const merged=applyVibeFanInResults(queue,[
    {taskId:'last',variant:'primary',outcome:'BLOCKED',blocker:'work-lock-conflict:last'},
    {taskId:'unknown',variant:'primary',outcome:'PASS'},
    {taskId:'first',variant:'primary',outcome:'BLOCKED',blocker:'work-lock-conflict:first'}
  ]);
  const byId=new Map(merged.queue.tasks.map(task=>[task.id,task]));
  assert.deepEqual(merged.queue.tasks.map(task=>task.id),['first','middle','last']);
  assert.equal(byId.get('last').status,'queued');
  assert.equal(byId.get('first').status,'queued');
  assert.equal(byId.get('middle').status,'running');
  assert.equal(byId.get('middle').retries,1);
  assert.ok(byId.get('first').evidence.includes('transient-work-lock-deferred:work-lock-conflict:first'));
  assert.ok(byId.get('last').evidence.includes('transient-work-lock-deferred:work-lock-conflict:last'));
  assert.deepEqual(merged.applied.map(row=>row.outcome),['REQUEUED_TRANSIENT_LOCK','STALE_RESULT_SKIPPED','REQUEUED_TRANSIENT_LOCK']);
});

test('existing blocked work-lock tasks are recovered before the next reserve cycle',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[{
    id:'old-visual-lock',gameId:'old-visual',target:'roblox',department:'development',type:'implementation',
    goal:'presentation pass',status:'blocked',blocker:'work-lock-conflict:worker-task-lock-mismatch',
    sourceRoot:'roblox-games/old-visual',responsibleFiles:['client/Game.client.luau'],retries:0,
    evidence:['presentation-pass:ASSET_ADAPTATION']
  }]});
  const recovered=recoverTransientWorkLockBlocks(queue);
  const task=recovered.queue.tasks.find(row=>row.id==='old-visual-lock');
  assert.equal(recovered.recovered,1);
  assert.equal(task.status,'queued');
  assert.equal(task.blocker,null);
  assert.equal(task.retries,0);
  assert.equal(task.lastOutcome,'DEFERRED_BY_WORK_LOCK');
});

test('worker preflight requires exact live Vibe reservation identity',()=>{
  const reservation={id:'sync:1',runId:'sync-run',runAttempt:2,reservedAt:'2026-09-20T14:18:00Z'};
  const reserved=reserveVibeTaskBatch(createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[{
    id:'sync-task',gameId:'sync-game',target:'web',department:'development',type:'implementation',
    goal:'sync',status:'queued',sourceRoot:'web-games/sync-game',responsibleFiles:['index.html']
  }]}),{policy:{},maxConcurrentTasks:20,lane:'game-primary',reservation});
  const pass=verifyVibeWorkerSynchronization(reserved.queue,{
    taskId:'sync-task',reservationId:'sync:1',reservationRunId:'sync-run',reservationRunAttempt:2,reservedAt:'2026-09-20T14:18:00Z'
  });
  assert.equal(pass.pass,true);
  assert.deepEqual(pass.failures,[]);
  const stale=verifyVibeWorkerSynchronization(reserved.queue,{
    taskId:'sync-task',reservationId:'wrong',reservationRunId:'sync-run',reservationRunAttempt:2,reservedAt:'2026-09-20T14:18:00Z'
  });
  assert.equal(stale.pass,false);
  assert.ok(stale.failures.includes('RESERVATION_ID_MISMATCH'));
});

test('legacy done state migrates to verified checkpoint and PASS never emits terminal done',()=>{
  const legacy=createVibeContinuousQueue({tasks:[{
    id:'legacy-done',gameId:'legacy',target:'web',department:'development',type:'implementation',
    goal:'legacy',status:'done',sourceRoot:'web-games/legacy'
  }]});
  assert.equal(legacy.tasks[0].status,'verified');
  const queued=createVibeContinuousQueue({tasks:[{
    id:'pass-checkpoint',gameId:'pass',target:'web',department:'development',type:'implementation',
    goal:'pass',status:'queued',sourceRoot:'web-games/pass'
  }]});
  const settled=settleVibeTask(queued,{taskId:'pass-checkpoint',outcome:'PASS',evidence:['qa-pass']});
  assert.equal(settled.queue.tasks[0].status,'verified');
  assert.ok(settled.queue.tasks[0].evidence.includes('signal-state:VERIFIED_CHECKPOINT'));
  assert.ok(settled.queue.tasks[0].evidence.includes('signal-continuity:NEXT_CAUSAL_INPUT'));
  assert.equal(settled.next.brainLive,true);
});

test('queue ingress preserves explicit atomic graphics metadata and evidence',()=>{
  const queue=enqueueVibeTask(createVibeContinuousQueue(),{
    id:'atomic-ingress',
    gameId:'g',
    target:'web',
    department:'development',
    type:'implementation',
    goal:'그래픽 표현 개선',
    sourceRoot:'web-games/g',
    responsibleFiles:['web-games/g/index.html'],
    estimatedRisk:'high',
    speculativeEligible:true,
    atomicNeuronMode:'PER_TASK_MICRO_FANIN',
    atomicCompletionRequired:true,
    evidence:['presentation-pass:LIVING_MOTION','atomic-neuron-stream:presentation']
  });
  const task=queue.tasks[0];
  assert.equal(task.atomicNeuronMode,'PER_TASK_MICRO_FANIN');
  assert.equal(task.atomicCompletionRequired,true);
  assert.equal(task.estimatedRisk,'high');
  assert.equal(task.speculativeEligible,true);
  assert.ok(task.evidence.includes('presentation-pass:LIVING_MOTION'));
  assert.ok(task.evidence.includes('atomic-neuron-stream:presentation'));
});

test('queue normalization preserves studio quality cycle state and package handoff',()=>{
  const queue=createVibeContinuousQueue({tasks:[{
    id:'studio-cycle',
    gameId:'g',
    target:'unity',
    department:'development',
    type:'implementation',
    goal:'[STUDIO_QUALITY_EVOLUTION] cycle=3; phase=OPTIMIZE; focus=PRESENTATION',
    sourceRoot:'unity-games/g',
    responsibleFiles:['unity-games/g/Assets/Scripts/GameCore.cs'],
    studioQualityEvolution:{
      version:1,cycle:3,phase:'OPTIMIZE',focusPillar:'PRESENTATION',
      baselineId:'g-studio-evolution-v2',baselineSource:'VERIFIED_QUEUE_TASK',
      explicitGap:'attack readability',designIsImplementationCeiling:false,
      requiredConnectedImprovements:{min:3,max:6},
      requiredPlayableImprovements:{min:5,scope:'ALL_ACTIVE_APPROVED_GAMES',sourceOnlyPassForbidden:true},
      realSourceDeltaRequired:true,visibleRenderDeltaRequired:true,
      protectedRegressionForbidden:true,nextCycleRequired:true
    },
    packageContext:{
      explorationMode:'dedicated-exploration-worker-handoff',
      sourceRoot:'unity-games/g',
      responsibleFiles:['unity-games/g/Assets/Scripts/GameCore.cs'],
      studioQualityEvolution:{
        version:1,cycle:3,phase:'OPTIMIZE',focusPillar:'PRESENTATION',
        baselineId:'g-studio-evolution-v2',
        requiredConnectedImprovements:{min:3,max:6},
      requiredPlayableImprovements:{min:5,scope:'ALL_ACTIVE_APPROVED_GAMES',sourceOnlyPassForbidden:true},
        realSourceDeltaRequired:true,visibleRenderDeltaRequired:true,
        protectedRegressionForbidden:true,nextCycleRequired:true
      }
    }
  }]});
  const task=queue.tasks[0];
  assert.equal(task.studioQualityEvolution?.cycle,3);
  assert.equal(task.studioQualityEvolution?.phase,'OPTIMIZE');
  assert.equal(task.studioQualityEvolution?.focusPillar,'PRESENTATION');
  assert.equal(task.studioQualityEvolution?.visibleRenderDeltaRequired,true);
  assert.equal(task.packageContext?.studioQualityEvolution?.cycle,3);
  assert.equal(task.packageContext?.studioQualityEvolution?.requiredConnectedImprovements?.min,3);
  assert.equal(task.studioQualityEvolution?.requiredPlayableImprovements?.min,5);
  assert.equal(task.packageContext?.studioQualityEvolution?.requiredPlayableImprovements?.min,5);
  assert.equal(task.studioQualityEvolution?.requiredPlayableImprovements?.sourceOnlyPassForbidden,true);
});

test('reserve persists atomic graphics schema migration even when no task can be newly reserved',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-atomic-graphics-migration-'));
  const queueFile=path.join(dir,'queue.json');
  fs.writeFileSync(queueFile,JSON.stringify({maxConcurrentTasks:256,scheduling:{atomicNeuronCompletion:true},tasks:[{
    id:'legacy-running-presentation',
    gameId:'fantasy-survival',
    target:'web',
    department:'development',
    type:'implementation',
    goal:'[PRESENTATION_PASS:ASSET_ADAPTATION] 그래픽 개선',
    status:'running',
    sourceRoot:'web-games/fantasy-survival',
    responsibleFiles:['web-games/fantasy-survival/index.html'],
    reservationId:'prior:1',
    reservationRunId:'prior',
    reservedAt:new Date().toISOString(),
    neuronExpectedVariants:3,
    neuronResults:[],
    evidence:['presentation-pass:ASSET_ADAPTATION']
  }]},null,2));
  const result=runQueueCommand({command:'reserve',queue:queueFile,max:'20',min:'20'});
  const persisted=JSON.parse(fs.readFileSync(queueFile,'utf8')).tasks[0];
  assert.equal(result.reserved,false);
  assert.equal(result.schemaMigrated,true);
  assert.equal(persisted.atomicNeuronMode,'PER_TASK_MICRO_FANIN');
  assert.equal(persisted.atomicCompletionRequired,true);
  assert.equal(persisted.estimatedRisk,'high');
  assert.equal(persisted.speculativeEligible,true);
  assert.ok(persisted.evidence.includes('atomic-neuron-stream:presentation'));
  assert.ok(persisted.evidence.includes('atomic-neuron-micro-fanin:per-task'));
  assert.ok(persisted.evidence.includes('graphics-atomic-candidate-isolation-required'));
});

test('legacy presentation tasks migrate into atomic graphics neuron metadata on queue normalization',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks:[{
    id:'legacy-presentation',
    gameId:'fantasy-survival',
    target:'web',
    department:'development',
    type:'implementation',
    goal:'[PRESENTATION_PASS:ASSET_ADAPTATION] 그래픽 개선',
    status:'running',
    sourceRoot:'web-games/fantasy-survival',
    responsibleFiles:['web-games/fantasy-survival/index.html'],
    estimatedRisk:'medium',
    speculativeEligible:false,
    evidence:['presentation-quality-pipeline:v1','presentation-pass:ASSET_ADAPTATION'],
    neuronExpectedVariants:3
  }]});
  const task=queue.tasks[0];
  assert.equal(task.status,'running');
  assert.equal(task.estimatedRisk,'high');
  assert.equal(task.speculativeEligible,true);
  assert.equal(task.atomicNeuronMode,'PER_TASK_MICRO_FANIN');
  assert.equal(task.atomicCompletionRequired,true);
  assert.equal(task.neuronExpectedVariants,3);
  assert.ok(task.evidence.includes('atomic-neuron-stream:presentation'));
  assert.ok(task.evidence.includes('atomic-neuron-micro-fanin:per-task'));
  assert.ok(task.evidence.includes('graphics-atomic-candidate-isolation-required'));
});

test('learning-idle lane reservation uses its own cap instead of game adaptive cap',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-lane-'));
  const queueFile=path.join(dir,'queue.json');
  const controlFile=path.join(dir,'control.json');
  fs.writeFileSync(queueFile,JSON.stringify({maxConcurrentTasks:256,tasks:[
    {id:'game',gameId:'g',target:'web',department:'development',type:'implementation',goal:'game',status:'verified',sourceRoot:'web-games/g',responsibleFiles:['index.html']},
    ...Array.from({length:4},(_,i)=>({id:`learn-${i}`,gameId:`learn-${i}`,target:'roblox',department:'development',type:'research',goal:'practice',status:'queued',evidence:['learning-practice-only']}))
  ]},null,2));
  fs.writeFileSync(controlFile,JSON.stringify({version:3,currentMax:20,lastDecision:'HOLD'},null,2));
  const result=runQueueCommand({command:'reserve-batch',queue:queueFile,control:controlFile,lane:'learning-idle',max:'4',min:'1'});
  assert.equal(result.executionLane,'learning-idle');
  assert.equal(result.reservationMaxConcurrentTasks,1);
  assert.equal(result.adaptiveControl.currentMax,20);
  assert.equal(result.tasks.length,1);
  assert.ok(result.tasks.every(task=>task.executionLane==='LEARNING_IDLE'));
  assert.equal(result.tasks.some(task=>task.id==='game'),false);
});

test('game-primary keeps adaptive telemetry but canonical reservation is fixed at 128',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-game-primary-summary-'));
  const queueFile=path.join(dir,'queue.json');
  const controlFile=path.join(dir,'control.json');
  const batchFile=path.join(dir,'batch.json');
  const running=Array.from({length:7},(_,i)=>({
    id:`running-${i}`,gameId:`running-${i}`,target:'roblox',department:'development',type:'implementation',
    goal:'running',status:'running',sourceRoot:`roblox-games/running-${i}`,responsibleFiles:['index.html'],evidence:[],
    reservationId:'prior:1',reservationRunId:'prior',reservedAt:new Date().toISOString()
  }));
  const queued=Array.from({length:90},(_,i)=>({
    id:`queued-${i}`,gameId:`queued-${i}`,target:'roblox',department:'development',type:'implementation',
    goal:'queued',status:'queued',sourceRoot:`roblox-games/queued-${i}`,responsibleFiles:['index.html'],evidence:[]
  }));
  fs.writeFileSync(queueFile,JSON.stringify({maxConcurrentTasks:256,tasks:[...running,...queued]},null,2));
  fs.writeFileSync(controlFile,JSON.stringify({version:4,currentMax:20,lastDecision:'HOLD'},null,2));

  const summary=runQueueCommand({command:'summary',queue:queueFile,control:controlFile,lane:'game-primary',max:'256',min:'20'});
  assert.equal(summary.summary.persistentMaxConcurrentTasks,256);
  assert.equal(summary.adaptiveMaxConcurrentTasks,20);
  assert.equal(summary.reservationMaxConcurrentTasks,128);
  assert.equal(summary.summary.requestedMaxConcurrentTasks,128);
  assert.equal(summary.summary.effectiveMaxConcurrentTasks,128);
  assert.equal(summary.summary.freeSlots,121);

  const reserved=runQueueCommand({
    command:'reserve-batch',queue:queueFile,control:controlFile,lane:'game-primary',max:'256',min:'20',
    'reservation-id':'current:1','reservation-run':'current','reserved-at':'2026-09-20T10:01:00Z',output:batchFile
  });
  const batch=JSON.parse(fs.readFileSync(batchFile,'utf8'));
  assert.equal(reserved.adaptiveMaxConcurrentTasks,20);
  assert.equal(reserved.reservationMaxConcurrentTasks,128);
  assert.equal(batch.scheduler.persistentMaxConcurrentTasks,256);
  assert.equal(batch.scheduler.adaptiveMaxConcurrentTasks,20);
  assert.equal(batch.scheduler.effectiveMaxConcurrentTasks,128);
  assert.equal(batch.scheduler.freeSlotsBeforeReservation,121);
  assert.equal(reserved.tasks.length,90);
  assert.equal(reserved.summary.effectiveMaxConcurrentTasks,128);
  assert.equal(reserved.summary.freeSlots,31);
});

test('settling the final dependency emits shadow DAG readiness evidence without scheduler authority',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
    {
      id:'dep-a',gameId:'dep-a',target:'web',department:'development',type:'implementation',
      goal:'dependency A',status:'running',sourceRoot:'web-games/dep-a',responsibleFiles:['index.html'],
      reservationId:'run-1:1',reservationRunId:'run-1',reservedAt:new Date().toISOString()
    },
    {
      id:'next-b',gameId:'next-b',target:'web',department:'development',type:'implementation',
      goal:'next B',status:'queued',sourceRoot:'web-games/next-b',responsibleFiles:['index.html'],
      dependencies:['dep-a']
    },
    {
      id:'still-waiting',gameId:'still-waiting',target:'web',department:'development',type:'implementation',
      goal:'still waiting',status:'queued',sourceRoot:'web-games/still-waiting',responsibleFiles:['index.html'],
      dependencies:['dep-a','dep-x']
    },
    {
      id:'dep-x',gameId:'dep-x',target:'web',department:'development',type:'implementation',
      goal:'dependency X',status:'queued',sourceRoot:'web-games/dep-x',responsibleFiles:['index.html']
    }
  ]});

  const settled=settleVibeTask(queue,{taskId:'dep-a',outcome:'PASS',evidence:['verified:done'],retryable:false});
  assert.equal(settled.dependencyShadowEvents.length,1);
  assert.equal(settled.dependencyShadowEvents[0].taskId,'next-b');
  assert.equal(settled.dependencyShadowEvents[0].actionKind,'REEVALUATE_DEPENDENCY_GRAPH');
  assert.equal(settled.dependencyShadowEvents[0].wouldFireWithoutPhase2Authority,true);
  assert.equal(settled.dependencyShadowEvents[0].fireAllowed,false);

  const next=settled.queue.tasks.find(task=>task.id==='next-b');
  const eventMarker=next.evidence.find(value=>value.startsWith('neural-event-shadow:'));
  assert.ok(eventMarker);
  const event=JSON.parse(decodeURIComponent(eventMarker.slice('neural-event-shadow:'.length)));
  assert.equal(event.eventType,'DEPENDENCY_READY');
  assert.equal(event.actionKind,'REEVALUATE_DEPENDENCY_GRAPH');
  assert.equal(event.fireAllowed,false);
  assert.equal(event.workerCreationAllowed,false);
  assert.equal(event.queueMutationAllowed,false);
  assert.equal(event.waveReorderAllowed,false);

  const graphMarker=next.evidence.find(value=>value.startsWith('neural-work-graph-shadow:'));
  assert.ok(graphMarker);
  const graph=JSON.parse(decodeURIComponent(graphMarker.slice('neural-work-graph-shadow:'.length)));
  assert.equal(graph.dependencyCount,1);
  assert.equal(graph.unsatisfiedDependencyCount,0);
  assert.equal(graph.executionAllowed,false);
  assert.equal(graph.authorityPromotionAllowed,false);

  const waiting=settled.queue.tasks.find(task=>task.id==='still-waiting');
  assert.equal(waiting.evidence.some(value=>value.startsWith('neural-dependency-ready:')),false);
  const selected=selectVibeQueueBatch(settled.queue,{maxConcurrentTasks:4,lane:'game-primary'}).selected.map(task=>task.id);
  assert.ok(selected.includes('next-b'));
});

test('auxiliary fan-in never mutates game-primary adaptive control',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-aux-fanin-'));
  const queueFile=path.join(dir,'queue.json');
  const controlFile=path.join(dir,'control.json');
  const inputFile=path.join(dir,'results.json');
  const reservation={id:'aux-run:1',runId:'aux-run',runAttempt:1,reservedAt:'2026-09-19T10:00:00Z'};
  const queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks:[
    {id:'learn',gameId:'learn',target:'web',department:'development',type:'research',goal:'practice',status:'queued',evidence:['learning-practice-only']}
  ]});
  const reserved=reserveVibeTaskBatch(queue,{maxConcurrentTasks:1,lane:'learning-idle',reservation});
  fs.writeFileSync(queueFile,JSON.stringify(reserved.queue,null,2));
  fs.writeFileSync(controlFile,JSON.stringify({version:3,currentMax:20,lastDecision:'HOLD',lastReason:'TEST'},null,2));
  fs.writeFileSync(inputFile,JSON.stringify({results:[{taskId:'learn',reservationId:'aux-run:1',variant:'primary',outcome:'PASS',evidence:['practice-pass'],metrics:{requestedMax:1,effectiveMax:1,workerStartedAt:1,workerFinishedAt:2}}]},null,2));
  const before=fs.readFileSync(controlFile,'utf8');
  const result=runQueueCommand({command:'fan-in',queue:queueFile,control:controlFile,input:inputFile,lane:'learning-idle',min:'1'});
  const after=fs.readFileSync(controlFile,'utf8');
  assert.equal(result.executionLane,'learning-idle');
  assert.equal(result.adaptiveEligible,false);
  assert.equal(after,before);
});

test('queue normalization exposes explicit execution lanes and release wait is dynamic',()=>{
  let queue=createVibeContinuousQueue({tasks:[
    {id:'game',gameId:'g',target:'web',department:'development',type:'implementation',goal:'game',status:'queued'},
    {id:'recovery',gameId:'sys',target:'web',department:'system-supervision',type:'research',goal:'recover',status:'queued',systemSteward:true},
    {id:'control',gameId:'sys2',target:'web',department:'system-supervision',type:'research',goal:'control',status:'queued'},
    {id:'learn',gameId:'learn',target:'web',department:'development',type:'research',goal:'learn',status:'queued',evidence:['learning-practice-only']}
  ]});
  assert.equal(queue.tasks.find(t=>t.id==='game').executionLane,'GAME_PRIMARY');
  assert.equal(queue.tasks.find(t=>t.id==='recovery').executionLane,'RECOVERY_FAST');
  assert.equal(queue.tasks.find(t=>t.id==='control').executionLane,'CONTROL_FAST');
  assert.equal(queue.tasks.find(t=>t.id==='learn').executionLane,'LEARNING_IDLE');
  queue={...queue,tasks:queue.tasks.map(t=>t.id==='game'?{...t,status:'running',blocker:'candidate-awaiting-qa-and-deployment'}:t)};
  queue=createVibeContinuousQueue(queue);
  assert.equal(queue.tasks.find(t=>t.id==='game').executionLane,'RELEASE_WAIT');
});

test('durable supervised evidence restores a stripped supervision contract',()=>{
  const queue=createVibeContinuousQueue({tasks:[{
    id:'supervised-recover',gameId:'game-a',target:'web',department:'development',type:'implementation',goal:'major web repair',
    status:'queued',sourceRoot:'web-games/game-a',responsibleFiles:['web-games/game-a/index.html'],
    evidence:['supervised-web-build:required','automatic-promotion:blocked-until-supervised-approval']
  }]});
  const task=queue.tasks[0];
  assert.equal(task.productionMode,'SUPERVISED_VIBE_COAUTHORING');
  assert.equal(task.supervisionApproved,false);
  assert.equal(task.supervisionContract.required,true);
  assert.equal(task.supervisionContract.automaticPromotionAllowed,false);
  assert.ok(task.supervisionContract.hardReject.includes('VALIDATION_ONLY_PATCH'));
});
test('supervised review wait preserves supervision state and releases worker capacity',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[
    {
      id:'supervised-wait',gameId:'game-a',target:'web',department:'development',type:'implementation',goal:'major web build',
      status:'running',sourceRoot:'web-games/game-a',responsibleFiles:['web-games/game-a/index.html'],
      blocker:'candidate-awaiting-supervised-review',productionMode:'SUPERVISED_VIBE_COAUTHORING',supervisionApproved:false,
      supervisionContract:{required:true,mode:'ASSISTANT_SUPERVISED_VIBE_COAUTHORING',automaticPromotionAllowed:false,protectedSemantics:['SAVE_KEY_AND_SAVE_MEANING']},
      supervisionReview:{verified:true,decision:'REVISE',rationale:'모바일 입력 실제 연결 필요',evidence:['review:1'],avoidPatterns:['검증 버튼 대체 금지']}
    },
    {id:'independent',gameId:'game-b',target:'web',department:'development',type:'implementation',goal:'other game',status:'queued',sourceRoot:'web-games/game-b',responsibleFiles:['web-games/game-b/index.html']}
  ]});
  const waiting=queue.tasks.find(task=>task.id==='supervised-wait');
  assert.equal(waiting.executionLane,'RELEASE_WAIT');
  assert.equal(waiting.productionMode,'SUPERVISED_VIBE_COAUTHORING');
  assert.equal(waiting.supervisionContract.required,true);
  assert.deepEqual([...waiting.supervisionContract.protectedSemantics],['SAVE_KEY_AND_SAVE_MEANING']);
  assert.equal(waiting.supervisionReview.decision,'REVISE');
  assert.deepEqual([...waiting.supervisionReview.avoidPatterns],['검증 버튼 대체 금지']);
  const selected=selectVibeQueueBatch(queue,{maxConcurrentTasks:2});
  assert.equal(selected.capacityRunning.length,0);
  assert.equal(selected.selected.some(task=>task.id==='independent'),true);
});
test('legacy central policy evidence is migrated to the roadmap authority during queue normalization', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'legacy-policy',gameId:'legacy',target:'web',sourceRoot:'web-games/legacy',goal:'legacy',
    status:'queued',evidence:['central-policy:COMPANY_FLOW.md','owner-directive:existing']
  }]});
  assert.equal(queue.tasks[0].evidence.includes('central-policy:COMPANY_FLOW.md'),false);
  assert.equal(queue.tasks[0].evidence.includes('central-policy:company-learning/platform-release-roadmap.json'),true);
  assert.equal(queue.tasks[0].evidence.includes('owner-directive:existing'),true);
});

test('historical deployment recovery flag survives queue normalization', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'historical-flag-contract',
    gameId:'historical-game',
    target:'roblox',
    department:'development',
    type:'implementation',
    goal:'maintain historical deployment',
    releaseState:'development-confirmed',
    status:'queued',
    postReleaseFocused:true,
    historicalDeploymentRecovery:true,
    packageLongWorkProtected:true,
    packageRole:'implementation-owner'
  }]});
  assert.equal(queue.tasks[0].historicalDeploymentRecovery,true);
});

test('registered historical maintenance shares the protected post-release slot', () => {
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {
      id:'general-release',gameId:'general-release',target:'web',department:'development',type:'implementation',
      goal:'general release work',releaseState:'release-confirmed',status:'queued',priority:'critical'
    },
    {
      id:'historical-focus',gameId:'historical-focus',target:'roblox',department:'development',type:'implementation',
      goal:'historical maintenance',releaseState:'development-confirmed',status:'queued',priority:'critical',
      postReleaseFocused:true,historicalDeploymentRecovery:true,packageLongWorkProtected:true,packageRole:'implementation-owner'
    }
  ]});
  const selected=selectVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(selected.postReleaseFocusedSlotUsed,true);
  assert.equal(selected.postReleaseFocusedTaskId,'historical-focus');
  assert.equal(selected.selected[0].id,'historical-focus');
});

test('ordinary development-confirmed Roblox task cannot claim the post-release protected slot', () => {
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {
      id:'general-release',gameId:'general-release',target:'web',department:'development',type:'implementation',
      goal:'general release work',releaseState:'release-confirmed',status:'queued',priority:'critical'
    },
    {
      id:'ordinary-dev-focus',gameId:'ordinary-dev-focus',target:'roblox',department:'development',type:'implementation',
      goal:'ordinary development',releaseState:'development-confirmed',status:'queued',priority:'critical',
      postReleaseFocused:true
    }
  ]});
  const selected=selectVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(selected.postReleaseFocusedSlotUsed,false);
  assert.equal(selected.postReleaseFocusedTaskId,null);
  assert.equal(selected.selected[0].id,'general-release');
});

test('owner directive preempts release and development work', () => {
  let queue=createVibeContinuousQueue();
  queue=add(queue,'dev','dev','unity',{releaseState:'development-confirmed'});
  queue=add(queue,'release','release','web',{releaseState:'release-confirmed'});
  queue=add(queue,'owner','owner','unity',{ownerDirective:true});
  assert.equal(reserveNextVibeTask(queue,{policy:{}}).task.id,'owner');
});

test('release-confirmed preempts development-confirmed', () => {
  let queue=createVibeContinuousQueue();
  queue=add(queue,'dev','dev','unity',{priority:'critical',releaseState:'development-confirmed'});
  queue=add(queue,'release','release','web',{priority:'normal',releaseState:'release-confirmed'});
  assert.equal(reserveNextVibeTask(queue,{policy:{}}).task.id,'release');
});

test('development implementation preempts nonblocking system supervision research', () => {
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {
      id:'supervisor-research',gameId:'system-supervision',target:'web',department:'system-supervision',type:'research',
      goal:'inspect bottleneck',priority:'critical',releaseState:'release-confirmed',status:'queued'
    },
    {
      id:'game-implementation',gameId:'game-live',target:'web',department:'development',type:'implementation',
      goal:'implement game source',priority:'normal',releaseState:'development-confirmed',status:'queued',
      responsibleFiles:['web-games/game-live/index.html']
    }
  ]});
  assert.equal(selectVibeQueueBatch(queue,{maxConcurrentTasks:1}).selected[0].id,'game-implementation');
});

test('system steward protection still preempts ordinary development implementation', () => {
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {
      id:'steward-repair',gameId:'system-steward',target:'web',department:'system-supervision',type:'research',
      goal:'repair machine state',priority:'critical',releaseState:'other',status:'queued',systemSteward:true
    },
    {
      id:'game-implementation',gameId:'game-live',target:'web',department:'development',type:'implementation',
      goal:'implement game source',priority:'critical',releaseState:'development-confirmed',status:'queued',
      responsibleFiles:['web-games/game-live/index.html']
    }
  ]});
  assert.equal(selectVibeQueueBatch(queue,{maxConcurrentTasks:1}).selected[0].id,'steward-repair');
});

test('game-primary reserve lane excludes recovery control and learning tasks from the 20-wave budget',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[
    {id:'control-fast',gameId:'system-steward',target:'web',department:'system-supervision',type:'research',goal:'repair control',status:'queued',priority:'critical',systemSteward:true},
    {id:'learning-idle',gameId:'learning',target:'web',department:'development',type:'research',goal:'practice',status:'queued',priority:'low',evidence:['learning-practice-only']},
    {id:'game-a',gameId:'game-a',target:'web',department:'development',type:'implementation',goal:'implement a',sourceRoot:'web-games/game-a',responsibleFiles:['index.html'],status:'queued'},
    {id:'game-b',gameId:'game-b',target:'web',department:'development',type:'implementation',goal:'implement b',sourceRoot:'web-games/game-b',responsibleFiles:['index.html'],status:'queued'}
  ]});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:2});
  assert.deepEqual(new Set(reserved.tasks.map(task=>task.id)),new Set(['game-a','game-b']));
  assert.equal(reserved.selection.lane,'game-primary');
  assert.deepEqual(new Set(reserved.selection.laneDeferred.map(task=>task.id)),new Set(['control-fast','learning-idle']));
});

test('recovery-fast lane runs disjoint system work in parallel while responsible-file locks stay exclusive',()=>{
  const runner=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
  const start=runner.indexOf('\n  recovery_fast:');
  const end=runner.indexOf('\n  continuous:',start);
  assert.ok(start>=0&&end>start);
  const recoveryBlock=runner.slice(start,end);
  assert.match(recoveryBlock,/execution_lane: recovery-fast/);
  assert.match(recoveryBlock,/lane_max: '5'/);

  const tasks=[
    ['sys-a','tools/a.mjs'],
    ['sys-b','tools/b.mjs'],
    ['sys-c','tools/c.mjs'],
    ['sys-a-conflict','tools/a.mjs']
  ].map(([id,file])=>({
    id,gameId:'__vibe_system__',target:'system',department:'system-architecture',type:'implementation',
    goal:'repair '+id,status:'queued',priority:'critical',systemSteward:true,sourceRoot:'.',responsibleFiles:[file]
  }));
  const queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks});
  const bounded=selectVibeQueueBatch(queue,{maxConcurrentTasks:5,lane:'recovery-fast'});
  assert.equal(bounded.selected.length,3);
  assert.deepEqual(new Set(bounded.selected.map(task=>task.id)),new Set(['sys-a','sys-b','sys-c']));
  assert.ok(bounded.selected.every(task=>task.executionLane==='RECOVERY_FAST'));
  const conflict=bounded.deferredConflicts.find(row=>row.task.id==='sys-a-conflict');
  assert.ok(conflict);
  assert.equal(conflict.reason,'responsible-file-conflict');
  assert.equal(conflict.conflictTaskId,'sys-a');
  assert.equal(conflict.conflictExecutionLane,'RECOVERY_FAST');
});

test('running nondevelopment lane work does not consume game-primary worker capacity',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[
    {id:'control-running',gameId:'system-control',target:'web',department:'system-supervision',type:'research',goal:'control',status:'running',priority:'critical'},
    {id:'game-a',gameId:'game-a',target:'web',department:'development',type:'implementation',goal:'implement a',sourceRoot:'web-games/game-a',responsibleFiles:['index.html'],status:'queued'},
    {id:'game-b',gameId:'game-b',target:'web',department:'development',type:'implementation',goal:'implement b',sourceRoot:'web-games/game-b',responsibleFiles:['index.html'],status:'queued'}
  ]});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:2});
  assert.equal(reserved.selection.capacityRunning.length,0);
  assert.equal(reserved.tasks.length,2);
});

test('independent source roots fan out in one reservation batch', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'u1','u1','unity',{releaseState:'release-confirmed'});
  queue=add(queue,'w1','w1','web',{releaseState:'development-confirmed'});
  queue=add(queue,'w2','w2','web',{releaseState:'development-confirmed'});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4});
  assert.equal(reserved.tasks.length,3);
  assert.deepEqual(new Set(reserved.tasks.map(t=>t.id)),new Set(['u1','w1','w2']));
  assert.equal(reserved.selection.workStealingUsed,false);
});

test('reservation identity is persisted on reserved tasks and worker matrix', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'reserved','reserved','web',{priority:'critical',estimatedRisk:'high'});
  const reservation={id:'35340000000:1',runId:'35340000000',runAttempt:1,reservedAt:'2026-09-18T12:00:00Z'};
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4,reservation});
  assert.equal(reserved.tasks[0].reservationId,reservation.id);
  assert.equal(reserved.tasks[0].reservationRunId,reservation.runId);
  assert.equal(reserved.tasks[0].reservationRunAttempt,1);
  assert.equal(reserved.tasks[0].reservedAt,reservation.reservedAt);
  assert.equal(reserved.matrix[0].reservationId,reservation.id);
  assert.equal(reserved.matrix[0].reservedAt,reservation.reservedAt);
});

test('reservation batch and worker matrix preserve scheduler priority order instead of persistent queue order', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:3,tasks:[]});
  queue=add(queue,'older-generic','older-generic','unity',{priority:'low',releaseState:'development-confirmed'});
  queue=add(queue,'middle-generic','middle-generic','unity',{priority:'high',releaseState:'development-confirmed'});
  queue=add(queue,'newer-holistic','newer-holistic','unity',{
    priority:'critical',
    releaseState:'development-confirmed',
    evidence:['existing-holistic-backfill:v1'],
    studioQualityEvolution:{version:1,cycle:1,phase:'BUILD_UP',focusPillar:'USABILITY',existingHolisticBackfillRequired:true}
  });
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:3,lane:'game-primary'});
  const selectedOrder=reserved.selection.selected.map(task=>task.id);
  assert.deepEqual(selectedOrder,['newer-holistic','middle-generic','older-generic']);
  assert.deepEqual(reserved.tasks.map(task=>task.id),selectedOrder);
  assert.deepEqual(reserved.matrix.map(row=>row.taskId),selectedOrder);
});

test('same source root may fan out when responsibility files are concrete and disjoint', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[]});
  queue=add(queue,'a','same','web',{responsibleFiles:['a.js']});
  queue=add(queue,'b','same','web',{responsibleFiles:['b.js']});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:20});
  assert.equal(reserved.tasks.length,2);
});

test('same source root never creates a game-wide lock; only overlapping responsibility files serialize', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[]});
  queue=add(queue,'a','same','web',{responsibleFiles:['shared.js']});
  queue=add(queue,'b','same','web',{responsibleFiles:['shared.js']});
  queue=add(queue,'c','same','web');
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:20});
  assert.equal(reserved.tasks.length,2);
  assert.ok(reserved.tasks.some(row=>row.id==='c'));
  assert.ok(reserved.selection.deferredConflicts.some(row=>row.reason==='responsible-file-conflict'));
  assert.equal(reserved.selection.deferredConflicts.some(row=>row.reason==='source-root-conflict'),false);
});

test('DAG dependency starts only after predecessor PASS', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'base','a','web');
  queue=add(queue,'after','b','web',{dependencies:['base']});
  let reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4});
  assert.deepEqual(reserved.tasks.map(t=>t.id),['base']);
  let done=settleVibeTask(reserved.queue,{taskId:'base',outcome:'PASS',evidence:['pass']});
  const next=selectVibeQueueBatch(done.queue,{maxConcurrentTasks:4});
  assert.equal(next.selected[0].id,'after');
});

test('awaiting QA holds only its responsible file and same-game disjoint work continues', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'first','game-a','unity',{responsibleFiles:['Assets/Scripts/Combat.cs']});
  queue=add(queue,'same-next','game-a','unity',{responsibleFiles:['Assets/Scripts/Progression.cs']});
  queue=add(queue,'other','game-b','web',{responsibleFiles:['index.html']});
  let reserved=reserveVibeTaskBatch(queue,{maxConcurrentTasks:1,policy:{}});
  assert.deepEqual(reserved.tasks.map(t=>t.id),['first']);
  queue=markVibeTaskAwaiting(reserved.queue,{taskId:'first',blocker:'candidate-awaiting-qa-and-deployment'});
  const next=selectVibeQueueBatch(queue,{maxConcurrentTasks:4});
  assert.equal(next.selected.some(t=>t.id==='same-next'),true);
  assert.equal(next.selected.some(t=>t.id==='other'),true);
  assert.equal(next.deferredConflicts.some(row=>row.task.id==='same-next'),false);
});

test('completed single worker releases capacity and ordinary source locks before fan-in without adding QA pressure', () => {
  const queue=createVibeContinuousQueue({
    maxConcurrentTasks:2,
    tasks:[
      {id:'first',gameId:'game-a',target:'web',goal:'first',status:'running',responsibleFiles:['first.js']},
      {id:'other-running',gameId:'game-b',target:'web',goal:'other',status:'running',responsibleFiles:['b.js']},
      {id:'same-root',gameId:'game-a',target:'web',goal:'same',status:'queued',responsibleFiles:['first.js']},
      {id:'refill',gameId:'game-c',target:'web',goal:'refill',status:'queued',responsibleFiles:['c.js']}
    ]
  });
  const released=releaseVibeTaskExecutionSlot(queue,{taskId:'first',evidence:['worker-finished']});
  assert.equal(released.released,true);
  const batch=selectVibeQueueBatch(released.queue,{maxConcurrentTasks:2});
  assert.equal(batch.capacityRunning.length,1);
  assert.equal(batch.releasedWorkerSlots.length,1);
  assert.equal(batch.backpressure.awaitingQaCount,0);
  assert.equal(batch.selected.length,1);
  assert.equal(batch.selected.some(t=>t.id==='same-root'),true);
  const second=releaseVibeTaskExecutionSlot(released.queue,{taskId:'first'});
  assert.equal(second.released,false);
  assert.equal(second.reason,'ALREADY_RELEASED');
});

test('completed worker artifacts release capacity and ordinary source locks before slow cohort fan-in', () => {
  const queue=createVibeContinuousQueue({
    maxConcurrentTasks:2,
    tasks:[
      {id:'artifact-task',gameId:'game-a',target:'web',department:'development',type:'implementation',goal:'artifact',status:'running',sourceRoot:'web-games/shared-lock',reservationRunId:'123',reservationId:'123:1',neuronExpectedVariants:2,responsibleFiles:['shared.js']},
      {id:'other-running',gameId:'game-b',target:'web',department:'development',type:'implementation',goal:'other',status:'running',reservationRunId:'999',reservationId:'999:1',responsibleFiles:['b.js']},
      {id:'same-lock',gameId:'game-c',target:'web',department:'development',type:'implementation',goal:'same',status:'queued',sourceRoot:'web-games/shared-lock',responsibleFiles:['shared.js']},
      {id:'refill',gameId:'game-d',target:'web',department:'development',type:'implementation',goal:'refill',status:'queued',responsibleFiles:['free.js']}
    ]
  });
  const safe=workerArtifactTaskKey('artifact-task');
  const partial=releaseCompletedWorkerArtifactSlots(queue,{runArtifacts:[{runId:'123',artifactNames:[`vibe2-result-${safe}-primary`]}]});
  assert.equal(partial.released,0);
  const complete=releaseCompletedWorkerArtifactSlots(queue,{runArtifacts:[{runId:'123',artifactNames:[`vibe2-result-${safe}-primary`,`vibe2-result-${safe}-speculative-1`]}]});
  assert.equal(complete.released,1);
  assert.deepEqual(complete.releasedTaskIds,['artifact-task']);
  const task=complete.queue.tasks.find(row=>row.id==='artifact-task');
  assert.match(task.blocker,/slot-released.*fan-in/);
  assert.equal(task.reservationRunId,'123');
  assert.deepEqual(task.retainedResponsibleFileLocks,[]);
  const selection=selectVibeQueueBatch(complete.queue,{maxConcurrentTasks:2});
  assert.equal(selection.selected.length,1);
  assert.equal(selection.selected.some(row=>row.id==='same-lock'),true);
});

// [예약 OOM 회귀] 증거가 없으면 거대한 큐 복원을 실행하지 않고 원본 상태를 그대로 둔다.
test('empty completed-worker artifact index skips queue parse without releasing any execution slot',()=>{
  const folder=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-no-worker-results-'));
  try{
    const file=path.join(folder,'.vibe2','queue.json');
    const input=path.join(folder,'artifacts.json');
    fs.mkdirSync(path.dirname(file),{recursive:true});
    const queue=JSON.stringify({tasks:[{
      id:'forest-queued',gameId:'fantasy-survival',target:'roblox',
      department:'development',type:'implementation',goal:'continue source work',status:'queued'
    }]})+'\n';
    fs.writeFileSync(file,queue);
    for(const probe of [
      {version:1,runs:[]},
      {version:1,runs:[{runId:'123',artifactNames:['metadata-only']}]}
    ]){
      fs.writeFileSync(input,JSON.stringify(probe));
      const result=runQueueCommand({command:'release-completed-worker-artifacts',queue:file,input});
      assert.equal(result.released,0);
      assert.equal(result.updated,false);
      assert.equal(result.queueStateRecovered,false);
      assert.equal(result.summary.nextTaskId,'UNCHANGED_UNREAD');
      assert.equal(fs.readFileSync(file,'utf8'),queue,'zero results must not mutate canonical state');
    }
    fs.writeFileSync(input,JSON.stringify({version:1,unexpected:true}));
    assert.throws(()=>runQueueCommand({command:'release-completed-worker-artifacts',queue:file,input}),
      /VIBE2_WORKER_ARTIFACT_INDEX_INVALID/,'malformed evidence must not pass');
    assert.equal(fs.readFileSync(file,'utf8'),queue);
    fs.rmSync(input);
    assert.throws(()=>runQueueCommand({command:'release-completed-worker-artifacts',queue:file,input}),
      /VIBE2_WORKER_ARTIFACT_INDEX_INVALID/,'missing evidence must not pass');
  }finally{fs.rmSync(folder,{recursive:true,force:true});}
});

test('worker artifact release ignores artifacts from a different reservation run', () => {
  const queue=createVibeContinuousQueue({tasks:[{id:'artifact-stale',gameId:'g',target:'web',department:'development',type:'implementation',goal:'x',status:'running',reservationRunId:'200',reservationId:'200:1',neuronExpectedVariants:1}]});
  const safe=workerArtifactTaskKey('artifact-stale');
  const released=releaseCompletedWorkerArtifactSlots(queue,{runArtifacts:[{runId:'199',artifactNames:[`vibe2-result-${safe}-primary`]}]});
  assert.equal(released.released,0);
  assert.equal(released.queue.tasks[0].blocker,null);
});

test('stale slot-release callback never overwrites a real awaiting-QA blocker', () => {
  let queue=add(createVibeContinuousQueue(),'task','task','web');
  queue=reserveNextVibeTask(queue,{policy:{}}).queue;
  queue=markVibeTaskAwaiting(queue,{taskId:'task',blocker:'candidate-awaiting-qa-and-deployment'});
  const released=releaseVibeTaskExecutionSlot(queue,{taskId:'task'});
  assert.equal(released.released,false);
  assert.equal(released.reason,'ALREADY_RELEASED');
  assert.equal(released.queue.tasks[0].blocker,'candidate-awaiting-qa-and-deployment');
});

test('queue-local waiting QA pressure does not globally collapse unrelated lanes', () => {
  for(const count of [0,2,4,6,8]){
    const tasks=Array.from({length:count},(_,i)=>({id:`run-${i}`,gameId:`g-${i}`,target:'web',sourceRoot:`web-games/g-${i}`,goal:'run',status:'running',blocker:'candidate-awaiting-qa-and-deployment'}));
    const queue=createVibeContinuousQueue({maxConcurrentTasks:30,tasks});
    const batch=selectVibeQueueBatch(queue,{maxConcurrentTasks:30});
    assert.equal(batch.effectiveMaxConcurrentTasks,30);
    assert.equal(batch.capacityRunning.length,0);
  }
});

test('critical high-risk task creates three variants even if legacy opt-in flag is absent', () => {
  let queue=createVibeContinuousQueue({tasks:[],maxConcurrentTasks:4});
  queue=add(queue,'critical-risk','critical-risk','web',{priority:'critical',estimatedRisk:'high',speculativeEligible:false});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4});
  assert.equal(reserved.matrix[0].speculativeVariants,3);
});

test('high-risk opt-in task creates three speculative worker variants', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'risky','risky','web',{estimatedRisk:'high',speculativeEligible:true});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4});
  assert.equal(reserved.matrix[0].speculativeVariants,3);
});

test('high-risk Roblox task stays single-candidate so native repair reaches QA without speculative fan-in delay', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'roblox-risk','roblox-risk','roblox',{priority:'critical',estimatedRisk:'high',speculativeEligible:true});
  const reserved=reserveVibeTaskBatch(queue,{maxConcurrentTasks:4});
  assert.equal(reserved.matrix[0].speculativeVariants,1);
});

test('primary task coverage consumes the worker budget before speculative variants', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  for(let i=0;i<4;i++) queue=add(queue,`primary-first-${i}`,`primary-first-${i%2}`,'web',{responsibleFiles:[`part-${i}.js`],priority:'critical',estimatedRisk:'high',speculativeEligible:true});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4});
  assert.equal(reserved.tasks.length,4);
  assert.deepEqual(reserved.matrix.map(row=>row.speculativeVariants),[1,1,1,1]);
  assert.equal(reserved.matrix.reduce((sum,row)=>sum+row.speculativeVariants,0),4);
});

test('spare speculative slot prefers short repair over long full web rebuild without dropping either primary',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:3,tasks:[
    {
      id:'alpha-web-base-implementation-v1',gameId:'alpha',target:'web',department:'development',type:'implementation',
      goal:'FULL_WEB_GAME_REBUILD actual game',status:'queued',priority:'critical',estimatedRisk:'high',speculativeEligible:true,
      packageLongWorkProtected:true,responsibleFiles:['index.html']
    },
    {
      id:'beta-web-runtime-repair-v1',gameId:'beta',target:'web',department:'development',type:'implementation',
      goal:'targeted runtime repair',status:'queued',priority:'critical',estimatedRisk:'high',speculativeEligible:true,
      packageLongWorkProtected:true,responsibleFiles:['index.html']
    }
  ]});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:3});
  assert.equal(reserved.tasks.length,2);
  assert.deepEqual(reserved.matrix.map(row=>row.speculativeVariants),[1,2]);
  assert.deepEqual(reserved.matrix.map(row=>row.speculativePriority),[2,0]);
  assert.equal(reserved.matrix.reduce((sum,row)=>sum+row.speculativeVariants,0),3);
});

test('spare adaptive worker slots are shared across high-risk tasks before a third variant', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'risk-a','risk-a','web',{priority:'critical',estimatedRisk:'high',speculativeEligible:true});
  queue=add(queue,'risk-b','risk-b','web',{priority:'critical',estimatedRisk:'high',speculativeEligible:true});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4});
  assert.deepEqual(reserved.matrix.map(row=>row.speculativeVariants),[2,2]);
  assert.equal(reserved.matrix.reduce((sum,row)=>sum+row.speculativeVariants,0),4);
});

test('runner pressure suppresses only optional speculative variants while preserving primary task coverage', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'pressure-a','pressure-a','web',{priority:'critical',estimatedRisk:'high',speculativeEligible:true});
  queue=add(queue,'pressure-b','pressure-b','web',{priority:'critical',estimatedRisk:'high',speculativeEligible:true});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},
    maxConcurrentTasks:4,
    speculativeExpansionAllowed:false,
    speculativeExpansionReason:'ADAPTIVE_RUNNER_PRESSURE'
  });
  assert.equal(reserved.tasks.length,2);
  assert.equal(reserved.primaryTaskCount,2);
  assert.equal(reserved.workerCount,2);
  assert.equal(reserved.speculativeExpansionAllowed,false);
  assert.equal(reserved.speculativeExpansionReason,'ADAPTIVE_RUNNER_PRESSURE');
  assert.deepEqual(reserved.matrix.map(row=>row.speculativeVariants),[1,1]);
  assert.ok(reserved.tasks.every(task=>task.neuronExpectedVariants===1));
});

test('reserve-batch reads adaptive pressure while preserving native primary coverage without native speculation',()=>{
  const makeFiles=(name,control)=>{
    const dir=fs.mkdtempSync(path.join(os.tmpdir(),name));
    const queueFile=path.join(dir,'queue.json');
    const controlFile=path.join(dir,'control.json');
    const batchFile=path.join(dir,'batch.json');
    fs.writeFileSync(queueFile,JSON.stringify({maxConcurrentTasks:4,tasks:[{
      id:'risky-roblox',gameId:'gem-survivor',target:'roblox',department:'development',type:'implementation',
      goal:'targeted runtime repair',status:'queued',priority:'critical',estimatedRisk:'high',speculativeEligible:true,
      sourceRoot:'roblox-games/gem-survivor',responsibleFiles:['server/Game.server.luau']
    }]},null,2));
    fs.writeFileSync(controlFile,JSON.stringify(control,null,2));
    return{queueFile,controlFile,batchFile};
  };

  const pressured=makeFiles('vibe2-spec-pressure-',{
    version:4,currentMax:4,lastDecision:'DOWN',lastReason:'FAILURE_RATE+RUNNER_CAPACITY',
    lastTelemetry:{workerCount:4,effectiveMax:4,effectivePeakUtilizationPct:50,failureRatePct:50,pressureLevel:'HIGH',bottleneck:'SOURCE_CANDIDATE_GENERATION'}
  });
  const suppressed=runQueueCommand({
    command:'reserve-batch',queue:pressured.queueFile,control:pressured.controlFile,lane:'game-primary',max:'4',min:'4',
    'reservation-id':'pressure:1','reservation-run':'pressure','reserved-at':'2026-09-26T00:00:00Z',output:pressured.batchFile
  });
  const suppressedBatch=JSON.parse(fs.readFileSync(pressured.batchFile,'utf8'));
  assert.equal(suppressed.speculativeExpansion.allowed,false);
  assert.equal(suppressed.speculativeExpansionAllowed,false);
  assert.equal(suppressed.tasks.length,1);
  assert.equal(suppressed.matrix[0].speculativeVariants,1);
  assert.equal(suppressedBatch.scheduler.primaryTaskCount,1);
  assert.equal(suppressedBatch.scheduler.workerCount,1);
  assert.equal(suppressedBatch.scheduler.speculativeExpansionAllowed,false);
  assert.match(suppressedBatch.scheduler.speculativeExpansionReason,/ADAPTIVE_RUNNER_PRESSURE/);

  const healthy=makeFiles('vibe2-spec-healthy-',{
    version:4,currentMax:4,lastDecision:'UP',lastReason:'HEALTHY_FAST_RAMP',
    lastTelemetry:{workerCount:4,effectiveMax:4,effectivePeakUtilizationPct:100,failureRatePct:0,pressureLevel:'LOW',bottleneck:'NONE'}
  });
  const restored=runQueueCommand({
    command:'reserve-batch',queue:healthy.queueFile,control:healthy.controlFile,lane:'game-primary',max:'4',min:'4',
    'reservation-id':'healthy:1','reservation-run':'healthy','reserved-at':'2026-09-26T00:01:00Z',output:healthy.batchFile
  });
  const healthyBatch=JSON.parse(fs.readFileSync(healthy.batchFile,'utf8'));
  assert.equal(restored.speculativeExpansion.allowed,true);
  assert.equal(restored.speculativeExpansionAllowed,true);
  assert.equal(restored.tasks.length,1);
  assert.equal(restored.matrix[0].speculativeVariants,1);
  assert.equal(healthyBatch.scheduler.primaryTaskCount,1);
  assert.equal(healthyBatch.scheduler.workerCount,1);
  assert.equal(healthyBatch.scheduler.speculativeExpansionAllowed,true);
  assert.equal(healthyBatch.scheduler.speculativeExpansionReason,'AVAILABLE');
});

test('neural worker sample is evaluated as one immutable atomic transaction', () => {
  const row={
    taskId:'atomic-neural',
    reservationId:'atomic-run:1',
    variant:'primary',
    outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'MALFORMED_OUTPUT'},
    roleResults:{exploration:'PASS',implementation:'FAIL',test:'FAIL',performance:'FAIL'},
    neuralDiagnosis:{
      mode:'PHASE1_SHADOW_ADVISORY',
      responsibility:{system:'SOURCE_GENERATION',confidence:.91},
      actionRecommendation:{failureStage:'WEB_REPAIR'},
      bottleneck:{score:81}
    },
    evidence:['actions-run:atomic-run']
  };
  const tx=buildNeuralWorkerTransaction(row);
  assert.equal(Object.isFrozen(tx),true);
  assert.equal(Object.isFrozen(tx.evidence),true);
  assert.equal(tx.sampleId,'atomic-neural|atomic-run:1|primary');
  assert.equal(tx.feedback.mode,'PHASE1_SHADOW_FEEDBACK');
  assert.equal(tx.critic.mode,'PHASE1_SHADOW_CRITIC');
  assert.ok(tx.rootCause);
  assert.equal(tx.eventRoute.mode,'PHASE2_SHADOW_EVENT_ROUTER');
  const atomic=tx.evidence.filter(value=>value.startsWith('neural-atomic-transaction:'));
  assert.equal(atomic.length,1);
  const payload=JSON.parse(decodeURIComponent(atomic[0].slice('neural-atomic-transaction:'.length)));
  assert.equal(payload.sampleId,tx.sampleId);
  assert.equal(payload.feedback,'MATCH');
  assert.equal(payload.critic,'PIPELINE_SUPPORTED');
  assert.equal(payload.route,'REQUEST_EVIDENCE');
});

test('fan-in persists neural shadow calibration without granting learning or routing authority', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[]});
  queue=add(queue,'neural-feedback','neural-feedback','web',{estimatedRisk:'high',speculativeEligible:true});
  queue=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:2}).queue;
  const merged=applyVibeFanInResults(queue,[{
    taskId:'neural-feedback',
    variant:'primary',
    outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'MALFORMED_OUTPUT'},
    roleResults:{exploration:'PASS',implementation:'FAIL',test:'FAIL',performance:'FAIL'},
    neuralDiagnosis:{
      mode:'PHASE1_SHADOW_ADVISORY',
      responsibility:{system:'SOURCE_GENERATION',confidence:.91},
      actionRecommendation:{failureStage:'WEB_REPAIR'},
      bottleneck:{score:81}
    },
    evidence:['actions-run:neural-feedback-test']
  }]);
  const task=merged.queue.tasks.find(row=>row.id==='neural-feedback');
  const atomicMarkers=task.evidence.filter(value=>value.startsWith('neural-atomic-transaction:'));
  assert.equal(atomicMarkers.length,1);
  const marker=task.evidence.find(value=>value.startsWith('neural-shadow-feedback:'));
  assert.ok(marker);
  const payload=JSON.parse(decodeURIComponent(marker.slice('neural-shadow-feedback:'.length)));
  assert.equal(payload.predictedResponsibility,'SOURCE_GENERATION');
  assert.equal(payload.observedResponsibility,'SOURCE_GENERATION');
  assert.equal(payload.matchState,'MATCH');
  assert.equal(payload.rootCauseVerified,false);
  assert.equal(payload.learningEligible,false);
  assert.equal(payload.authorityPromotionEligible,false);
  assert.ok(task.evidence.includes('neural-shadow-match:MATCH'));
  const eventMarker=task.evidence.find(value=>value.startsWith('neural-event-shadow:'));
  assert.ok(eventMarker);
  const eventPayload=JSON.parse(decodeURIComponent(eventMarker.slice('neural-event-shadow:'.length)));
  assert.equal(eventPayload.version,3);
  assert.equal(eventPayload.eventIdentityVersion,2);
  assert.equal(eventPayload.eventType,'WORKER_RESULT');
  assert.match(eventPayload.eventId,/\|WORKER_RESULT$/);
  assert.equal(eventPayload.fireAllowed,false);
  assert.equal(eventPayload.workerCreationAllowed,false);
  assert.equal(eventPayload.queueMutationAllowed,false);
  const graphMarker=task.evidence.find(value=>value.startsWith('neural-work-graph-shadow:'));
  assert.ok(graphMarker);
  const graphPayload=JSON.parse(decodeURIComponent(graphMarker.slice('neural-work-graph-shadow:'.length)));
  assert.equal(graphPayload.eventType,'WORKER_RESULT');
  assert.equal(graphPayload.executionAllowed,false);
  assert.equal(graphPayload.workerCreationAllowed,false);
  assert.equal(graphPayload.queueMutationAllowed,false);
  const criticMarker=task.evidence.find(value=>value.startsWith('neural-shadow-critic:'));
  assert.ok(criticMarker);
  const criticPayload=JSON.parse(decodeURIComponent(criticMarker.slice('neural-shadow-critic:'.length)));
  assert.equal(criticPayload.verdict,'PIPELINE_SUPPORTED');
  assert.equal(criticPayload.actionFiringAllowed,false);
  assert.equal(criticPayload.authorityPromotionEligible,false);
  assert.equal(merged.applied[0].neuralFeedback[0].authorityPromotionEligible,false);
  assert.equal(merged.neuralCalibration.durableEvidenceSamples,1);
  assert.equal(merged.neuralCalibration.matches,1);
  assert.equal(merged.neuralEventTelemetry.total,1);
  assert.equal(merged.neuralEventTelemetry.byEventType.WORKER_RESULT,1);
  assert.equal(merged.neuralEventTelemetry.unauthorizedFireCount,0);
  assert.equal(merged.neuralEventTelemetry.safetyInvariantPass,true);
  assert.equal(merged.neuralEventTelemetry.phase2AuthorityReady,false);
  assert.equal(merged.neuralCalibration.phase2AuthorityReady,false);
  assert.equal(merged.neuralCalibration.automaticAuthorityEscalationForbidden,true);
});

test('fan-in accepts first passing speculative variant and keeps task awaiting full QA', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'risky','risky','web',{estimatedRisk:'high',speculativeEligible:true});
  queue=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4}).queue;
  const merged=applyVibeFanInResults(queue,[
    {taskId:'risky',variant:'primary',outcome:'FAIL',durationMs:900,evidence:['primary-fail']},
    {taskId:'risky',variant:'speculative',outcome:'PASS',durationMs:700,evidence:['spec-pass'],blocker:'candidate-awaiting-qa-and-deployment'}
  ]);
  const task=merged.queue.tasks.find(t=>t.id==='risky');
  assert.equal(task.status,'running');
  assert.equal(task.blocker,'candidate-awaiting-qa-and-deployment');
  assert.ok(task.evidence.includes('speculative-winner:speculative'));
});

test('fan-in preserves verified per-variant coding failure provenance without blaming unclassified infrastructure failure', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'strategy-risk','strategy-risk','web',{estimatedRisk:'high',speculativeEligible:true});
  queue=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4}).queue;
  const fp='web|MOBILE_PLACEMENT_INPUT_MISSING';
  const merged=applyVibeFanInResults(queue,[
    {taskId:'strategy-risk',variant:'primary',outcome:'FAIL',durationMs:900,evidence:['actions-run:negative-run'],candidateFailure:{class:'EDIT_MATCH'},codingMethod:{strategy:'RESPONSIBILITY_FIRST',failureFingerprint:fp,implementationPass:false,incrementalQaPass:false,performanceSanityPass:false}},
    {taskId:'strategy-risk',variant:'speculative-1',outcome:'FAIL',durationMs:850,evidence:['actions-run:negative-run'],candidateFailure:{class:'OTHER'},codingMethod:{strategy:'DEPENDENCY_SAFE_COHERENT_PATCH',failureFingerprint:fp,implementationPass:false,incrementalQaPass:false,performanceSanityPass:false}},
    {taskId:'strategy-risk',variant:'speculative-2',outcome:'PASS',durationMs:700,evidence:['spec-pass'],blocker:'candidate-awaiting-qa-and-deployment',codingMethod:{strategy:'CAUSAL_TRACE_FIRST',failureFingerprint:fp,implementationPass:true,incrementalQaPass:true,performanceSanityPass:true}}
  ]);
  const task=merged.queue.tasks.find(t=>t.id==='strategy-risk');
  const markers=task.evidence.filter(value=>value.startsWith('coding-strategy-negative:'));
  assert.equal(markers.length,1);
  const payload=JSON.parse(decodeURIComponent(markers[0].slice('coding-strategy-negative:'.length)));
  assert.equal(payload.variant,'primary');
  assert.equal(payload.strategy,'RESPONSIBILITY_FIRST');
  assert.equal(payload.failureFingerprint,fp);
  assert.equal(payload.failureClass,'EDIT_MATCH');
  assert.equal(payload.verifiedBy,'IMMUTABLE_WORKER_RESULT');
  assert.equal(payload.infrastructureFailure,false);
  assert.equal(task.evidence.some(value=>value.includes('DEPENDENCY_SAFE_COHERENT_PATCH')),false);
});

test('semantic diff budget failures become contextual negative coding-strategy evidence',()=>{
  let queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[]});
  queue=add(queue,'semantic-risk','semantic-risk','web',{estimatedRisk:'high',speculativeEligible:true});
  queue=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:2}).queue;
  const fp='web|PLACEMENT_BROKEN';
  const merged=applyVibeFanInResults(queue,[
    {taskId:'semantic-risk',variant:'primary',outcome:'FAIL',durationMs:500,evidence:['actions-run:semantic-negative'],candidateFailure:{class:'SEMANTIC_DIFF_BUDGET'},codingMethod:{strategy:'PRIMARY_RESPONSIBILITY_MINIMAL',failureFingerprint:fp,implementationPass:false,incrementalQaPass:false,performanceSanityPass:false}},
    {taskId:'semantic-risk',variant:'speculative-1',outcome:'PASS',durationMs:600,evidence:['candidate-ok'],blocker:'candidate-awaiting-qa-and-deployment',codingMethod:{strategy:'DEPENDENCY_SAFE_COHERENT_PATCH',failureFingerprint:fp,implementationPass:true,incrementalQaPass:true,performanceSanityPass:true}}
  ]);
  const task=merged.queue.tasks.find(t=>t.id==='semantic-risk');
  const marker=task.evidence.find(value=>value.startsWith('coding-strategy-negative:'));
  assert.ok(marker);
  const payload=JSON.parse(decodeURIComponent(marker.slice('coding-strategy-negative:'.length)));
  assert.equal(payload.failureClass,'SEMANTIC_DIFF_BUDGET');
  assert.equal(payload.strategy,'PRIMARY_RESPONSIBILITY_MINIMAL');
  assert.equal(payload.failureFingerprint,fp);
  assert.equal(payload.infrastructureFailure,false);
});
test('asset neuron callback collapses legacy speculative expectation to one result', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'asset-one',gameId:'asset-one',target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/asset-one',goal:'presentation asset adaptation',status:'running',
    reservationId:'run-1:1',reservationRunId:'run-1',reservationRunAttempt:1,reservedAt:'2026-09-28T17:00:00Z',
    neuronExpectedVariants:3,neuronResults:[]
  }]});
  const row={
    taskId:'asset-one',reservationId:'run-1:1',variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed'
  };
  const result=recordVibeNeuronResult(queue,row,{expectedVariants:1,collapseExpectedVariants:true});
  assert.equal(result.ready,true);
  assert.equal(result.expectedVariants,1);
  assert.equal(result.resultCount,1);
  assert.equal(result.reason,'TASK_MICRO_FANIN_COMPLETE');
});

test('fan-in safely reconciles queued task only when reservation identity matches', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'race','race','web',{priority:'critical',estimatedRisk:'high'});
  const reservation={id:'run-1:1',runId:'run-1',runAttempt:1,reservedAt:'2026-09-18T12:00:00Z'};
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4,reservation});
  const reset=createVibeContinuousQueue({
    maxConcurrentTasks:4,
    tasks:reserved.queue.tasks.map(task=>task.id==='race'?{...task,status:'queued',blocker:null}:task)
  });
  const merged=applyVibeFanInResults(reset,[{
    taskId:'race',reservationId:'run-1:1',variant:'primary',outcome:'PASS',
    evidence:['candidate-branch'],blocker:'candidate-awaiting-qa-and-deployment'
  }]);
  const task=merged.queue.tasks.find(t=>t.id==='race');
  assert.equal(task.status,'running');
  assert.equal(task.blocker,'candidate-awaiting-qa-and-deployment');
  assert.ok(task.evidence.includes('fan-in-reconciled-reservation:run-1:1'));
  assert.equal(merged.applied[0].outcome,'AWAIT');
});

test('fan-in skips stale reservation result without mutating requeued task', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[]});
  queue=add(queue,'race','race','web',{priority:'critical',estimatedRisk:'high'});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:4,reservation:{id:'new-run:1',runId:'new-run',runAttempt:1,reservedAt:'2026-09-18T12:01:00Z'}});
  const reset=createVibeContinuousQueue({
    maxConcurrentTasks:4,
    tasks:reserved.queue.tasks.map(task=>task.id==='race'?{...task,status:'queued'}:task)
  });
  const merged=applyVibeFanInResults(reset,[{
    taskId:'race',reservationId:'old-run:1',variant:'primary',outcome:'PASS',
    evidence:['old-candidate'],blocker:'candidate-awaiting-qa-and-deployment'
  }]);
  const task=merged.queue.tasks.find(t=>t.id==='race');
  assert.equal(task.status,'queued');
  assert.equal(task.reservationId,'new-run:1');
  assert.equal(task.evidence.includes('old-candidate'),false);
  assert.equal(merged.applied[0].outcome,'STALE_RESULT_SKIPPED');
  assert.equal(merged.applied[0].reason,'RESERVATION_MISMATCH');
});

test('retryable failure clears reservation identity before the next reservation', () => {
  let queue=add(createVibeContinuousQueue(),'retry-reservation','retry-reservation','web',{maxRetries:2});
  const reserved=reserveNextVibeTask(queue,{policy:{},reservation:{id:'run-a:1',runId:'run-a',runAttempt:1,reservedAt:'2026-09-18T12:00:00Z'}});
  assert.equal(reserved.task.reservationId,'run-a:1');
  const failed=settleVibeTask(reserved.queue,{taskId:'retry-reservation',outcome:'FAIL',blocker:'source-candidate-generation-failed'});
  const task=failed.queue.tasks[0];
  assert.equal(task.status,'queued');
  assert.equal(task.reservationId,null);
  assert.equal(task.reservationRunId,null);
  assert.equal(task.reservationRunAttempt,0);
  assert.equal(task.reservedAt,null);
});

test('retryable failure clears blocker and remains selectable until retry limit', () => {
  let queue=add(createVibeContinuousQueue(),'retry','retry','unity',{retryPolicy:'BOUNDED',maxRetries:1});
  let reserved=reserveNextVibeTask(queue);
  let failed=settleVibeTask(reserved.queue,{taskId:'retry',outcome:'FAIL',evidence:['fail-1'],blocker:'source-candidate-generation-failed'});
  assert.equal(failed.queue.tasks[0].status,'queued');
  reserved=reserveNextVibeTask(failed.queue);
  failed=settleVibeTask(reserved.queue,{taskId:'retry',outcome:'FAIL',evidence:['fail-2'],blocker:'source-candidate-generation-failed'});
  assert.equal(failed.queue.tasks[0].status,'failed');
});

test('completed reservation probe prioritizes oldest running reservations and covers the external 256-task boundary',()=>{
  const start=continuousWorkflow.indexOf("completed_reservation_runs=''");
  const end=continuousWorkflow.indexOf('active_worker_reservations=',start);
  assert.ok(start>=0&&end>start);
  const block=continuousWorkflow.slice(start,end);
  assert.match(block,/reservedAt:Date\.parse/);
  assert.match(block,/\.sort\(\(a,b\)=>a\.reservedAt-b\.reservedAt\|\|Number\(a\.runId\)-Number\(b\.runId\)\)/);
  assert.match(block,/if\(ids\.length>=256\)break/);
  assert.match(block,/VIBE2_RESERVE_PROBE_PARALLELISM=\$probe_parallelism/);
  assert.match(block,/probe_parallelism=16/);
  assert.match(block,/status_probe_pids/);
  assert.match(block,/artifact_probe_pids/);
  assert.doesNotMatch(block,/slice\(0,64\)/);
});

test('completed graphics asset reservations recover while live and fan-in work stay protected',()=>{
  const base={gameId:'horror-escape-room',target:'roblox',department:'graphics',type:'implementation',
    executionLane:'ASSET_DEVELOPMENT',sourceRoot:'assets/roblox/world-ghosts/motions',goal:'motion repair',
    status:'running',reservationRunId:'100',reservationId:'100:1',retries:1};
  const queue=createVibeContinuousQueue({tasks:[
    {...base,id:'ended-asset'},
    {...base,id:'live-asset',reservationRunId:'101',reservationId:'101:1'},
    {...base,id:'fan-in-asset',blocker:'slot-released-awaiting-fan-in'},
    {...base,id:'unrelated-graphics',executionLane:'SUPPORT'}
  ]});
  const result=recoverCompletedRunningReservations(queue,{completedRunIds:['100']});
  assert.equal(result.recovered,1);
  const recovered=result.queue.tasks.find(row=>row.id==='ended-asset');
  assert.equal(recovered.status,'queued');
  assert.equal(recovered.reservationRunId,null);
  assert.equal(recovered.retries,1);
  for(const id of ['live-asset','fan-in-asset','unrelated-graphics']){
    assert.equal(result.queue.tasks.find(row=>row.id===id).status,'running');
  }
  const start=continuousWorkflow.indexOf('candidate_reservation_runs="$(node');
  const end=continuousWorkflow.indexOf("process.stdout.write(ids.join(','))",start);
  const probe=continuousWorkflow.slice(start,end);
  assert.match(probe,/String\(task\.executionLane\|\|''\)\.toUpperCase\(\)==='ASSET_DEVELOPMENT'/);
  assert.match(probe,/!String\(task\.blocker\|\|''\)\.trim\(\)/);
});

test('completed workflow reservation is requeued immediately without waiting for stale TTL', () => {
  const queue=createVibeContinuousQueue({tasks:[
    {
      id:'completed-run-task',gameId:'a',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/a',goal:'asset adaptation',status:'running',retries:1,maxRetries:2,
      reservationId:'36449822049:1',reservationRunId:'36449822049',reservationRunAttempt:1,reservedAt:'2026-09-28T16:00:00Z',
      neuronExpectedVariants:1,neuronResults:[{variant:'primary'}]
    },
    {
      id:'live-run-task',gameId:'b',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/b',goal:'asset adaptation',status:'running',
      reservationId:'999:1',reservationRunId:'999',reservationRunAttempt:1,reservedAt:'2026-09-28T16:00:00Z'
    }
  ]});
  const recovered=recoverCompletedRunningReservations(queue,{completedRunIds:['36449822049']});
  assert.equal(recovered.recovered,1);
  assert.deepEqual(recovered.recoveredRunIds,['36449822049']);
  const task=recovered.queue.tasks.find(row=>row.id==='completed-run-task');
  assert.equal(task.status,'queued');
  assert.equal(task.retries,1);
  assert.equal(task.reservationId,null);
  assert.equal(task.reservationRunId,null);
  assert.equal(task.reservationRunAttempt,0);
  assert.equal(task.reservedAt,null);
  assert.equal(task.neuronExpectedVariants,0);
  assert.deepEqual(task.neuronResults,[]);
  assert.equal(task.lastOutcome,'COMPLETED_RESERVATION_RUN_RECOVERED');
  assert.ok(task.evidence.includes('recovery:completed-reservation-run-v1'));
  assert.ok(task.evidence.includes('completed-reservation-run:36449822049'));
  assert.equal(recovered.queue.tasks.find(row=>row.id==='live-run-task').status,'running');
});


test('superseded queued run recovery preserves completed artifact waits and requeues only blocker-free reservations', () => {
  const queue=createVibeContinuousQueue({tasks:[
    {
      id:'queued-old-run',gameId:'a',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/a',goal:'asset adaptation',status:'running',retries:0,
      reservationId:'123:1',reservationRunId:'123',reservationRunAttempt:1,reservedAt:'2026-10-03T04:20:00Z'
    },
    {
      id:'artifact-ready',gameId:'b',target:'web',department:'development',type:'implementation',
      sourceRoot:'web-games/b',goal:'asset adaptation',status:'running',blocker:'slot-released-awaiting-fan-in',
      reservationId:'123:1',reservationRunId:'123',reservationRunAttempt:1,reservedAt:'2026-10-03T04:20:00Z',
      evidence:['worker-artifact-slot-release:v1']
    },
    {
      id:'qa-wait',gameId:'c',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/c',goal:'runtime qa',status:'running',blocker:'candidate-awaiting-runtime-evidence',
      reservationId:'123:1',reservationRunId:'123',reservationRunAttempt:1,reservedAt:'2026-10-03T04:20:00Z'
    }
  ]});
  const recovered=recoverCompletedRunningReservations(queue,{
    completedRunIds:['123'],
    recoveryOutcome:'SUPERSEDED_QUEUED_RESERVATION_RECOVERED',
    recoveryEvidence:'recovery:superseded-queued-reservation-v1',
    evidencePrefix:'superseded-queued-reservation-run'
  });
  assert.equal(recovered.recovered,1);
  const queued=recovered.queue.tasks.find(row=>row.id==='queued-old-run');
  assert.equal(queued.status,'queued');
  assert.equal(queued.reservationRunId,null);
  assert.equal(queued.lastOutcome,'SUPERSEDED_QUEUED_RESERVATION_RECOVERED');
  assert.ok(queued.evidence.includes('recovery:superseded-queued-reservation-v1'));
  assert.ok(queued.evidence.includes('superseded-queued-reservation-run:123'));
  const artifact=recovered.queue.tasks.find(row=>row.id==='artifact-ready');
  assert.equal(artifact.status,'running');
  assert.equal(artifact.blocker,'slot-released-awaiting-fan-in');
  assert.equal(artifact.reservationRunId,'123');
  const qa=recovered.queue.tasks.find(row=>row.id==='qa-wait');
  assert.equal(qa.status,'running');
  assert.equal(qa.blocker,'candidate-awaiting-runtime-evidence');
});

test('completed workflow recovery preserves intentional awaiting QA reservations and non-development work', () => {
  const queue=createVibeContinuousQueue({tasks:[
    {
      id:'awaiting',gameId:'a',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/a',goal:'awaiting',status:'running',blocker:'candidate-awaiting-qa-and-deployment',
      reservationId:'100:1',reservationRunId:'100',reservationRunAttempt:1,reservedAt:'2026-09-28T16:00:00Z'
    },
    {
      id:'system',gameId:'system',target:'system',department:'system-architecture',type:'implementation',
      sourceRoot:'.',goal:'system work',status:'running',
      reservationId:'100:1',reservationRunId:'100',reservationRunAttempt:1,reservedAt:'2026-09-28T16:00:00Z'
    }
  ]});
  const recovered=recoverCompletedRunningReservations(queue,{completedRunIds:['100']});
  assert.equal(recovered.recovered,0);
  assert.equal(recovered.queue.tasks.find(row=>row.id==='awaiting').status,'running');
  assert.equal(recovered.queue.tasks.find(row=>row.id==='system').status,'running');
});

test('stale running development reservation is requeued without consuming retry', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'stale',gameId:'stale',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/stale',goal:'implementation',status:'running',retries:1,maxRetries:2,
    reservationId:'run-old:1',reservationRunId:'run-old',reservationRunAttempt:1,reservedAt:'2026-09-18T09:00:00Z'
  }]});
  const recovered=recoverStaleRunningReservations(queue,{nowMs:Date.parse('2026-09-18T10:00:00Z')});
  const task=recovered.queue.tasks[0];
  assert.equal(recovered.recovered,1);
  assert.equal(task.status,'queued');
  assert.equal(task.retries,1);
  assert.equal(task.lastOutcome,'STALE_RESERVATION_RECOVERED');
  assert.equal(task.reservationId,null);
  assert.ok(task.evidence.includes('recovery:stale-running-reservation-v1'));
});

test('queued GitHub worker keeps its reservation beyond 45 minutes until exact run completion', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'unity-web-delayed',gameId:'unity-web-delayed',target:'unity',department:'development',type:'implementation',
    sourceRoot:'unity-games/unity-web-delayed',goal:'implementation',status:'running',
    reservationId:'38100001234:1',reservationRunId:'38100001234',reservationRunAttempt:1,reservedAt:'2026-10-10T22:38:00Z'
  }]});
  const held=recoverStaleRunningReservations(queue,{nowMs:Date.parse('2026-10-10T23:30:00Z')});
  assert.equal(held.recovered,0);
  assert.equal(verifyVibeWorkerSynchronization(held.queue,{
    taskId:'unity-web-delayed',reservationId:'38100001234:1',reservationRunId:'38100001234',
    reservationRunAttempt:1,reservedAt:'2026-10-10T22:38:00Z'
  }).pass,true);
  const completed=recoverCompletedRunningReservations(held.queue,{completedRunIds:['38100001234']});
  assert.equal(completed.recovered,1);
  assert.equal(completed.queue.tasks[0].status,'queued');
  assert.equal(completed.queue.tasks[0].reservationId,null);
});

test('awaiting QA running reservation is not reclaimed as stale worker capacity', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'awaiting',gameId:'awaiting',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/awaiting',goal:'implementation',status:'running',blocker:'candidate-awaiting-qa-and-deployment',
    reservationId:'run-old:1',reservedAt:'2026-09-18T08:00:00Z'
  }]});
  const recovered=recoverStaleRunningReservations(queue,{nowMs:Date.parse('2026-09-18T10:00:00Z')});
  assert.equal(recovered.recovered,0);
  assert.equal(recovered.queue.tasks[0].status,'running');
  assert.equal(recovered.queue.tasks[0].reservationId,'run-old:1');
});

test('fan-in regression failure requeues matching worker-pass task and clears reservation', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'pass-worker',gameId:'a',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/a',goal:'a',status:'running',blocker:'candidate-awaiting-qa-and-deployment',
    retries:1,maxRetries:2,reservationId:'run-1:1',reservationRunId:'run-1',reservationRunAttempt:1,reservedAt:'2026-09-18T09:00:00Z'
  }]});
  const recovered=recoverFanInRegressionFailure(queue,[{taskId:'pass-worker',reservationId:'run-1:1',outcome:'PASS'}]);
  const task=recovered.queue.tasks[0];
  assert.equal(recovered.recovered,1);
  assert.equal(task.status,'queued');
  assert.equal(task.retries,1);
  assert.equal(task.lastOutcome,'RETRY_AFTER_FAN_IN_REGRESSION_FAILURE');
  assert.equal(task.reservationId,null);
  assert.ok(task.evidence.includes('failure-cause:fan-in-regression-failed'));
  assert.ok(task.evidence.includes('recovery:fan-in-regression-requeue-v1'));
});

test('fan-in regression recovery ignores stale mismatched reservation result', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'pass-worker',gameId:'a',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/a',goal:'a',status:'running',blocker:'candidate-awaiting-qa-and-deployment',
    reservationId:'new-run:1',reservedAt:'2026-09-18T09:00:00Z'
  }]});
  const recovered=recoverFanInRegressionFailure(queue,[{taskId:'pass-worker',reservationId:'old-run:1',outcome:'PASS'}]);
  assert.equal(recovered.recovered,0);
  assert.equal(recovered.queue.tasks[0].status,'running');
  assert.equal(recovered.queue.tasks[0].reservationId,'new-run:1');
});

test('output-budget repair requeues capped owner full-web rebuild failures once even after v1 transport retry', () => {
  const queue=createVibeContinuousQueue({tasks:[
    {
      id:'full-web',gameId:'web',target:'web',sourceRoot:'web-games/web',goal:'FULL_WEB_GAME_REBUILD actual game',
      ownerDirective:true,status:'failed',retries:3,maxRetries:2,blocker:'source-candidate-generation-failed',
      evidence:['old-failure','repair-retry:vibe2-full-web-stream-http-v1']
    },
    {
      id:'normal-web',gameId:'normal',target:'web',sourceRoot:'web-games/normal',goal:'normal maintenance',
      ownerDirective:true,status:'failed',retries:3,maxRetries:2,blocker:'source-candidate-generation-failed',evidence:['old-failure']
    }
  ]});
  const first=recoverFixedFullWebTransportFailures(queue);
  assert.equal(first.recovered,1);
  const repaired=first.queue.tasks.find(t=>t.id==='full-web');
  assert.equal(repaired.status,'queued');
  assert.equal(repaired.retries,0);
  assert.equal(repaired.blocker,null);
  assert.equal(repaired.lastOutcome,'RETRY_AFTER_INFRA_REPAIR');
  assert.ok(repaired.evidence.includes('repair-retry:vibe2-full-web-stream-http-v1'));
  assert.ok(repaired.evidence.includes('repair-retry:vibe2-full-web-output-budget-v2'));
  assert.equal(first.queue.tasks.find(t=>t.id==='normal-web').status,'failed');
  const second=recoverFixedFullWebTransportFailures(first.queue);
  assert.equal(second.recovered,0);
});

test('protected or paid autonomous work remains ineligible', () => {
  let queue=createVibeContinuousQueue();
  queue=add(queue,'protected','protected','unity',{protectedChange:true});
  queue=add(queue,'paid','paid','unreal',{paidResourceRequired:true});
  const next=selectVibeQueueBatch(queue);
  assert.equal(next.hasEligibleWork,false);
  assert.equal(next.blocked.length,2);
});

test('twenty independent tasks can fill all 20 slots', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[]});
  for(let i=0;i<20;i++) queue=add(queue,`t-${i}`,`g-${i%2}`,'web',{responsibleFiles:[`f-${i}.js`]});
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:20});
  assert.equal(reserved.tasks.length,20);
  assert.equal(reserved.selection.effectiveMaxConcurrentTasks,20);
});

test('Gemini quota wait releases worker capacity while preserving source lock', () => {
  const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[
    {id:'quota-wait',gameId:'game-a',target:'web',sourceRoot:'web-games/game-a',goal:'model-bound review',status:'running',blocker:'WAITING_FOR_GEMINI_QUOTA',responsibleFiles:['shared.js']},
    {id:'same-root',gameId:'game-a',target:'web',sourceRoot:'web-games/game-a',goal:'same root work',status:'queued',responsibleFiles:['shared.js']},
    {id:'independent',gameId:'game-b',target:'web',sourceRoot:'web-games/game-b',goal:'independent implementation',status:'queued',responsibleFiles:['game.js']}
  ]});
  const batch=selectVibeQueueBatch(queue,{maxConcurrentTasks:2});
  assert.equal(batch.capacityRunning.length,0);
  assert.deepEqual(batch.quotaWaiting.map(task=>task.id),['quota-wait']);
  assert.equal(batch.freeSlots,2);
  assert.equal(batch.selected.some(task=>task.id==='same-root'),false);
  assert.equal(batch.selected.some(task=>task.id==='independent'),true);
  const summary=createVibeContinuousQueue(batch.selected.length?queue:queue);
  assert.equal(summary.tasks.length,3);
});

test('awaiting QA backpressure does not consume worker slots twice', () => {
  const awaiting=Array.from({length:8},(_,i)=>({
    id:`await-${i}`,gameId:`await-${i}`,target:'web',sourceRoot:`web-games/await-${i}`,goal:'await',
    status:'running',blocker:'candidate-awaiting-qa-and-deployment'
  }));
  const queued=Array.from({length:10},(_,i)=>({
    id:`next-${i}`,gameId:`next-${i}`,target:'web',sourceRoot:`web-games/next-${i}`,goal:'next',status:'queued'
  }));
  const queue=createVibeContinuousQueue({maxConcurrentTasks:30,tasks:[...awaiting,...queued]});
  const batch=selectVibeQueueBatch(queue,{maxConcurrentTasks:30});
  assert.equal(batch.effectiveMaxConcurrentTasks,30);
  assert.equal(batch.running.length,8);
  assert.equal(batch.capacityRunning.length,0);
  assert.equal(batch.awaitingQa.length,8);
  assert.equal(batch.freeSlots,30);
  assert.equal(batch.selected.length,10);
});

test('per-run request cannot exceed persisted queue cap', () => {
  let queue=createVibeContinuousQueue({maxConcurrentTasks:6,tasks:[]});
  for(let i=0;i<10;i++) queue=add(queue,`cap-${i}`,`cap-${i}`,'web',{responsibleFiles:[`cap-${i}.js`]});
  const batch=selectVibeQueueBatch(queue,{maxConcurrentTasks:20});
  assert.equal(batch.persistentMaxConcurrentTasks,6);
  assert.equal(batch.requestedMaxConcurrentTasks,20);
  assert.equal(batch.effectiveMaxConcurrentTasks,6);
  assert.equal(batch.selected.length,6);
});

test('terminal historical failures do not permanently throttle new work', () => {
  const failed=Array.from({length:8},(_,i)=>({
    id:`failed-${i}`,gameId:`failed-${i}`,target:'web',sourceRoot:`web-games/failed-${i}`,goal:'failed',
    status:'failed',lastOutcome:'FAIL',retries:3,maxRetries:2,blocker:'retry-limit-exceeded'
  }));
  const queued=Array.from({length:20},(_,i)=>({
    id:`fresh-${i}`,gameId:`fresh-${i}`,target:'web',sourceRoot:`web-games/fresh-${i}`,goal:'fresh',status:'queued'
  }));
  const queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[...failed,...queued]});
  const batch=selectVibeQueueBatch(queue,{maxConcurrentTasks:20});
  assert.equal(batch.backpressure.retryPressureCount,0);
  assert.equal(batch.effectiveMaxConcurrentTasks,20);
  assert.equal(batch.selected.length,20);
});


test('work package metadata survives queue normalization and larger functional package wins same-tier scheduling', () => {
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {id:'tiny',gameId:'a',target:'web',goal:'tiny',sourceRoot:'web-games/a',responsibleFiles:['a.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'p-tiny',taskWorkUnits:1,packageWorkUnits:1,packageSize:1},
    {id:'feature',gameId:'b',target:'web',goal:'feature',sourceRoot:'web-games/b',responsibleFiles:['b.js'],status:'queued',priority:'normal',releaseState:'development-confirmed',packageId:'p-feature',packageGoal:'finish feature',packageRole:'implementation-owner',taskWorkUnits:3,packageWorkUnits:6,packageSize:2,packageLongWorkProtected:true,completionCriteria:['functional-scope-implemented'],packageContext:{explorationMode:'planner-precomputed-shared-context',sharedPreparation:true,sourceRoot:'web-games/b',responsibleFiles:['b.js']}}
  ]});
  const selection=selectVibeQueueBatch(queue,{maxConcurrentTasks:1});
  assert.equal(selection.selected[0].id,'feature');
  assert.equal(selection.selected[0].packageId,'p-feature');
  assert.equal(selection.selected[0].packageContext.sharedPreparation,true);
  assert.deepEqual([...selection.selected[0].completionCriteria],['functional-scope-implemented']);
});


test('practice-only PASS settles verified checkpoint without candidate QA promotion', () => {
  let queue=createVibeContinuousQueue({tasks:[{
    id:'practice',target:'web',department:'development',type:'research',goal:'[VIBE_LEARNING_PRACTICE] save',
    status:'running',priority:'low',releaseState:'other',evidence:['learning-practice-only','production-pass:NO']
  }]});
  const merged=applyVibeFanInResults(queue,[{
    taskId:'practice',variant:'primary',outcome:'PASS',blocker:'learning-practice-complete',
    evidence:['learning-practice-only','production-pass:NO','source-write:NO']
  }]);
  const task=merged.queue.tasks.find(t=>t.id==='practice');
  assert.equal(task.status,'verified');
  assert.equal(task.lastOutcome,'PASS');
  assert.ok(task.evidence.includes('production-pass:NO'));
  assert.equal(merged.applied[0].outcome,'DONE_PRACTICE');
});



test('기존 불변 큐 재정규화는 반복 복사하지 않고 외부·변경 입력은 다시 검사한다',()=>{
  const valid=createVibeContinuousQueue({maxConcurrentTasks:16,tasks:[{
    id:'verified-normalized',gameId:'sample',target:'web',department:'development',
    type:'implementation',status:'queued',goal:'기존 기능 보수',
    evidence:['first','first'],responsibleFiles:['web-games/sample/index.html']
  }]});
  assert.equal(createVibeContinuousQueue(valid),valid,
    '모듈이 방금 정규화한 불변 인스턴스만 중복 비용 없이 재사용한다');
  const cloned={...valid};
  assert.notEqual(createVibeContinuousQueue(cloned),valid,
    '스프레드 복사본은 신뢰하는 기존 인스턴스가 아니므로 다시 정규화한다');
  const forged=Object.freeze({...valid,tasks:Object.freeze([Object.freeze({
    ...valid.tasks[0],status:'untrusted-invalid-status'
  })])});
  assert.equal(createVibeContinuousQueue(forged).tasks[0].status,'queued',
    '외부 동결 객체도 정상화 검증을 우회하지 않는다');
  assert.throws(()=>createVibeContinuousQueue({
    ...valid,queueStorage:{version:1,entries:[]}
  }),/VIBE2_QUEUE_STORAGE_RESTORE_REQUIRED/,
  '분할 저장된 큐의 복원 요구를 우회하지 않는다');
  const changed=createVibeContinuousQueue({...valid,tasks:[{
    ...valid.tasks[0],status:'blocked',blocker:'EXTERNAL_LEARNING_APPROVAL_REQUIRED'
  }]});
  assert.equal(changed.tasks[0].status,'blocked');
  assert.equal(changed.tasks[0].blocker,'EXTERNAL_LEARNING_APPROVAL_REQUIRED');
  assert.equal(valid.tasks[0].status,'queued');
});

test('고정된 자산 바인딩 작업주문 크래시만 동일 큐에서 한 번 복구하고 권한 차단을 유지한다',()=>{
  const source=id=>({
    id,gameId:'game',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/game',responsibleFiles:['web-games/game/index.html'],
    status:'blocked',blocker:'work-order-not-runnable',lastOutcome:'BLOCKED',
    retries:4,ownerDirective:false,requiresOwnerDecision:false,protectedChange:false,
    paidResourceRequired:false,ownerDevelopmentHold:false,
    reservationId:'stale-reservation',reservationRunId:'123',reservationRunAttempt:1,
    reservedAt:'2026-10-26T00:00:00Z',
    evidence:['failure-cause:work-order-not-runnable','workload:changed-files:0','reservation-id:40418888039:1']
  });
  const eligible=source('asset-binding-web');
  const roblox={...source('asset-binding-roblox'),target:'roblox',gameId:'native',
    sourceRoot:'roblox-games/native',responsibleFiles:['roblox-games/native/main.luau']};
  const held={...source('owner-held'),ownerDevelopmentHold:true};
  const approval={...source('requires-owner'),requiresOwnerDecision:true};
  const protectedWork={...source('protected'),protectedChange:true};
  const paid={...source('paid'),paidResourceRequired:true};
  const noWorkerAttempt={...source('no-worker-attempt'),evidence:['failure-cause:work-order-not-runnable']};
  const unrelated={...source('qa-failure'),blocker:'incremental-qa-failed'};
  const external={...source('external-principle'),blocker:'VERIFIED_EXTERNAL_PRINCIPLE_SEMANTIC_MAPPING_REQUIRED'};
  const marked={...source('already-recovered'),evidence:[...eligible.evidence,
    'repair-retry:vibe2-asset-work-order-undefined-binding-v1']};
  const state=createVibeContinuousQueue({tasks:[
    eligible,roblox,held,approval,protectedWork,paid,noWorkerAttempt,unrelated,external,marked
  ]});
  const first=recoverFixedAssetWorkOrderFailures(state);
  assert.equal(first.recovered,2);
  for(const id of ['asset-binding-web','asset-binding-roblox']){
    const task=first.queue.tasks.find(t=>t.id===id);
    assert.equal(task.status,'queued');
    assert.equal(task.blocker,null);
    assert.equal(task.retries,4,'기존 작업 시도 횟수를 임의 초기화하지 않는다');
    assert.equal(task.reservationId,null);
    assert.equal(task.reservationRunId,null);
    assert.equal(task.lastOutcome,'RETRY_AFTER_FIXED_ASSET_WORK_ORDER_FAILURE');
    assert.ok(task.evidence.includes('repair-retry:vibe2-asset-work-order-undefined-binding-v1'));
  }
  for(const id of ['owner-held','requires-owner','protected','paid','no-worker-attempt',
    'qa-failure','external-principle','already-recovered']){
    const task=first.queue.tasks.find(t=>t.id===id);
    assert.equal(task.status,'blocked',id);
  }
  const second=recoverFixedAssetWorkOrderFailures(first.queue);
  assert.equal(second.recovered,0,'동일 인프라 복구를 반복 예약하지 않는다');
  const sameFailure=createVibeContinuousQueue({tasks:first.queue.tasks.map(t=>
    t.id==='asset-binding-web'?{...t,status:'blocked',blocker:'work-order-not-runnable'}:t)});
  assert.equal(recoverFixedAssetWorkOrderFailures(sameFailure).recovered,0,
    '수정된 작업주문이 재차 실패하면 우회나 무한 재시도를 하지 않는다');
});

test('실행 전 작업주문 크래시는 통상 차단과 분리해 기록한다',()=>{
  const workflow=fs.readFileSync(path.resolve('.github/workflows/vibe2-continuous-core.yml'),'utf8');
  assert.match(workflow,/ORDER_STEP_OUTCOME: \$\{\{ steps\.order\.outcome \}\}/);
  assert.match(workflow,/work-order-generation-step-failed/);
  assert.match(workflow,/work-order-generation-step-failed:v1/);
});


test('source generation infrastructure repair requeues exhausted web development task once', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'game-web-runtime-repair-v1',gameId:'game',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/game',goal:'[VIBE_WEB_REPAIR] exact runtime repair',status:'failed',retries:3,maxRetries:2,
    blocker:'source-candidate-generation-failed',reservationId:null
  }]});
  const first=recoverFixedSourceCandidateGenerationFailures(queue);
  assert.equal(first.recovered,1);
  assert.equal(first.queue.tasks[0].status,'queued');
  assert.equal(first.queue.tasks[0].retries,0);
  assert.equal(first.queue.tasks[0].blocker,null);
  assert.equal(first.queue.tasks[0].lastOutcome,'RETRY_AFTER_SOURCE_GENERATION_INFRA_REPAIR');
  assert.ok(first.queue.tasks[0].evidence.includes('repair-retry:vibe2-source-generation-context-v3'));

  const exhaustedAgain=createVibeContinuousQueue({tasks:[{
    ...first.queue.tasks[0],status:'failed',retries:3,blocker:'source-candidate-generation-failed'
  }]});
  const second=recoverFixedSourceCandidateGenerationFailures(exhaustedAgain);
  assert.equal(second.recovered,0);
  assert.equal(second.queue.tasks[0].status,'failed');
});

test('source generation infrastructure repair does not reopen QA failures', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'qa-failed',gameId:'game',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/game',goal:'implementation',status:'failed',retries:3,maxRetries:2,
    blocker:'web-qa-or-promotion-failed'
  }]});
  const recovered=recoverFixedSourceCandidateGenerationFailures(queue);
  assert.equal(recovered.recovered,0);
  assert.equal(recovered.queue.tasks[0].status,'failed');
});


test('generic Web source failure stays superseded instead of reopening', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'game-existing-web-assessment-v1',gameId:'game',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/game',goal:'[EXISTING_WEB_ASSESS_AND_IMPLEMENT]',status:'failed',retries:3,maxRetries:2,
    blocker:'source-candidate-generation-failed'
  }]});
  const recovered=recoverFixedSourceCandidateGenerationFailures(queue);
  assert.equal(recovered.recovered,0);
  assert.equal(recovered.queue.tasks[0].status,'failed');
});


test('exact Web base source generation failure can recover once', () => {
  const queue=createVibeContinuousQueue({tasks:[{
    id:'game-web-base-implementation-v1',gameId:'game',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/game',goal:'[WEB_BASE_IMPLEMENTATION] source bootstrap',status:'failed',retries:3,maxRetries:2,
    blocker:'source-candidate-generation-failed',reservationId:null,evidence:['source-root-bootstrap-required']
  }]});
  const recovered=recoverFixedSourceCandidateGenerationFailures(queue);
  assert.equal(recovered.recovered,1);
  assert.equal(recovered.queue.tasks[0].status,'queued');
  assert.equal(recovered.queue.tasks[0].lastOutcome,'RETRY_AFTER_SOURCE_GENERATION_INFRA_REPAIR');
});


test('continuous reserve reuses exact-sha Core QA or fail-closes on the same fan-in regression before worker start', () => {
  const workflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
  const start=workflow.indexOf('- name: Fast scheduler preflight');
  const reserveAt=workflow.indexOf('- name: Reserve conflict-free DAG batch');
  assert.ok(start>0);
  assert.ok(reserveAt>start);
  const preflightBlock=workflow.slice(start,reserveAt);
  assert.match(preflightBlock,/node --check "\/tmp\/vibe2-main\/\$file"/);
  assert.match(preflightBlock,/vibe2-handoff\.mjs --check/);
  assert.match(preflightBlock,/VIBE2_RESERVE_CORE_QA_REUSE_OBSERVATION=PASS/);
  assert.match(preflightBlock,/VIBE2_RESERVE_CORE_QA_REUSE_OBSERVATION=FAIL_LOCAL_REGRESSION/);
  assert.match(preflightBlock,/VIBE2_RESERVE_CONTRACT_REGRESSION_SOURCE=EXACT_SHA_CORE_QA_REUSE/);
  assert.match(preflightBlock,/VIBE2_RESERVE_CONTRACT_REGRESSION_SOURCE=LOCAL_ACTIVE_GAME_SOURCE_AND_RESERVATION_REGRESSION/);
  assert.match(preflightBlock,/node --test --test-concurrency=4/);
  assert.match(preflightBlock,/contract_regression_passed=true/);
  assert.match(preflightBlock,/VIBE2_RESERVE_CONTRACT_REGRESSION=PASS/);
  const runtime=JSON.parse(fs.readFileSync('vibe2-runtime.json','utf8'));
  const regression=runtime.continuous.reserveContractRegressionPreflight;
  assert.equal(regression.enabled,true);
  assert.equal(regression.exactContractShaRequired,true);
  assert.equal(regression.reuseSuccessfulCoreQaForExactSha,true);
  assert.equal(regression.fallback,'LOCAL_SAME_FAN_IN_CORE_REGRESSION');
  assert.equal(regression.blocksReservationOnFailure,true);
  assert.equal(regression.gameWorkerStartBeforePass,false);
});

test('atomic neuron variants micro-fan-in one task and release capacity without waiting for the cohort',()=>{
  let queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[
    {id:'atomic-a',gameId:'a',target:'web',department:'development',type:'implementation',goal:'repair a',status:'queued',sourceRoot:'web-games/a',responsibleFiles:['index.html'],estimatedRisk:'high',speculativeEligible:true},
    {id:'atomic-b',gameId:'b',target:'web',department:'development',type:'implementation',goal:'repair b',status:'queued',sourceRoot:'web-games/b',responsibleFiles:['index.html']}
  ]});
  const reservation={id:'atomic-run:1',runId:'atomic-run',runAttempt:1,reservedAt:'2026-09-20T10:00:00Z'};
  const reserved=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:3,lane:'game-primary',reservation});
  const matrixA=reserved.matrix.find(row=>row.taskId==='atomic-a');
  assert.equal(matrixA.speculativeVariants,2);
  queue=reserved.queue;
  const base={taskId:'atomic-a',reservationId:'atomic-run:1',evidence:['actions-run:atomic-run'],metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2}};
  const first=recordVibeNeuronResult(queue,{...base,variant:'speculative-1',outcome:'FAIL',blocker:'candidate-failed'},{expectedVariants:2});
  assert.equal(first.ready,false);
  assert.equal(first.reason,'AWAITING_VARIANTS');
  assert.equal(first.slotReleased,false);
  assert.equal(first.resultCount,1);
  assert.equal(first.queue.tasks.find(task=>task.id==='atomic-a').status,'running');
  const second=recordVibeNeuronResult(first.queue,{...base,variant:'primary',outcome:'PASS',blocker:''},{expectedVariants:2});
  assert.equal(second.ready,true);
  assert.equal(second.reason,'TASK_MICRO_FANIN_COMPLETE');
  assert.equal(second.slotReleased,true);
  const task=second.queue.tasks.find(item=>item.id==='atomic-a');
  assert.equal(task.status,'running');
  assert.match(task.blocker,/candidate-awaiting-qa-and-deployment/);
  assert.equal(task.neuronExpectedVariants,0);
  assert.deepEqual(task.neuronResults,[]);
  const selection=selectVibeQueueBatch(second.queue,{maxConcurrentTasks:3,lane:'game-primary'});
  assert.ok(selection.freeSlots>=1);
});

test('atomic neuron completion is idempotent for duplicate variant callbacks',()=>{
  const reservation={id:'atomic-idem:1',runId:'atomic-idem',runAttempt:1,reservedAt:'2026-09-20T10:00:00Z'};
  const queue=reserveVibeTaskBatch(createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[
    {id:'idem',gameId:'idem',target:'web',department:'development',type:'implementation',goal:'idem',status:'queued',sourceRoot:'web-games/idem',responsibleFiles:['index.html']}
  ]}),{policy:{},maxConcurrentTasks:1,lane:'game-primary',reservation}).queue;
  const row={taskId:'idem',variant:'primary',outcome:'PASS',reservationId:'atomic-idem:1',metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2}};
  const first=recordVibeNeuronResult(queue,row,{expectedVariants:2});
  const duplicate=recordVibeNeuronResult(first.queue,row,{expectedVariants:2});
  assert.equal(duplicate.updated,false);
  assert.equal(duplicate.reason,'DUPLICATE_VARIANT');
  assert.equal(duplicate.resultCount,1);
});

test('atomic completion sends a refill only when the same lane has runnable work',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-neuron-refill-'));
  const queueFile=path.join(dir,'queue.json');
  const controlFile=path.join(dir,'control.json');
  const inputFile=path.join(dir,'result.json');
  const running={id:'active',gameId:'active',target:'roblox',department:'development',type:'implementation',goal:'active',status:'running',sourceRoot:'roblox-games/active',responsibleFiles:['src/main.luau'],reservationId:'atomic-refill:1',reservationRunId:'atomic-refill',reservationRunAttempt:1,reservedAt:'2026-09-20T10:00:00Z',neuronExpectedVariants:1};
  const blocked={id:'blocked',gameId:'blocked',target:'roblox',department:'development',type:'implementation',goal:'blocked',status:'queued',sourceRoot:'roblox-games/blocked',responsibleFiles:['src/main.luau'],dependencies:['missing']};
  // [예약 회귀] 실제 Roblox 개발 PASS와 동일한 후보·소스 변화 증거로 리필 로직을 검사한다.
  const result={taskId:'active',variant:'primary',outcome:'PASS',reservationId:'atomic-refill:1',
    metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2,changedFileCount:1,addedLineCount:4,deletedLineCount:0},
    candidateBranch:'vibe2/candidate/active',baseMainSha:'a'.repeat(40),
    candidateIdentity:{gameId:'active',target:'roblox',sourceRoot:'roblox-games/active'},
    evidence:['candidate-sha:'+'b'.repeat(40)]};
  fs.writeFileSync(controlFile,JSON.stringify({version:3,currentMax:20,lastDecision:'HOLD'}));
  fs.writeFileSync(inputFile,JSON.stringify(result));
  fs.writeFileSync(queueFile,JSON.stringify(createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[running,blocked]})));
  const empty=runQueueCommand({command:'neuron-complete',queue:queueFile,control:controlFile,input:inputFile,lane:'game-primary',max:'20',min:'1','expected-variants':'1'});
  assert.equal(empty.reason,'TASK_MICRO_FANIN_COMPLETE');
  assert.equal(empty.refillReady,false);
  const ready={id:'ready',gameId:'ready',target:'roblox',department:'development',type:'implementation',goal:'ready',status:'queued',sourceRoot:'roblox-games/ready',responsibleFiles:['src/other.luau']};
  fs.writeFileSync(queueFile,JSON.stringify(createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[running,blocked,ready]})));
  const available=runQueueCommand({command:'neuron-complete',queue:queueFile,control:controlFile,input:inputFile,lane:'game-primary',max:'20',min:'1','expected-variants':'1'});
  assert.equal(available.reason,'TASK_MICRO_FANIN_COMPLETE');
  assert.equal(available.refillReady,true);
});

test('completed atomic neuron ignores late duplicate callbacks after micro fan-in',()=>{
  const reservation={id:'atomic-done:1',runId:'atomic-done',runAttempt:1,reservedAt:'2026-09-20T10:00:00Z'};
  const queue=reserveVibeTaskBatch(createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[
    {id:'done',gameId:'done',target:'web',department:'development',type:'implementation',goal:'done',status:'queued',sourceRoot:'web-games/done',responsibleFiles:['index.html']}
  ]}),{policy:{},maxConcurrentTasks:1,lane:'game-primary',reservation}).queue;
  const row={taskId:'done',variant:'primary',outcome:'PASS',reservationId:'atomic-done:1',metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2}};
  const completed=recordVibeNeuronResult(queue,row,{expectedVariants:1});
  assert.equal(completed.ready,true);
  const late=recordVibeNeuronResult(completed.queue,row,{expectedVariants:1});
  assert.equal(late.updated,false);
  assert.equal(late.slotReleased,true);
  assert.equal(late.reason,'TASK_ALREADY_MICRO_FANIN_COMPLETE');
  assert.equal(late.queue.tasks.find(task=>task.id==='done').neuronExpectedVariants,0);
  assert.deepEqual(late.queue.tasks.find(task=>task.id==='done').neuronResults,[]);
});

test('cohort fan-in clears atomic transition state only for accepted reservation results',()=>{
  const reservation={id:'transition:1',runId:'transition',runAttempt:1,reservedAt:'2026-09-20T10:00:00Z'};
  const reserved=reserveVibeTaskBatch(createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[
    {id:'transition-task',gameId:'transition',target:'web',department:'development',type:'implementation',goal:'transition',status:'queued',sourceRoot:'web-games/transition',responsibleFiles:['index.html'],estimatedRisk:'high',speculativeEligible:true}
  ]}),{policy:{},maxConcurrentTasks:3,lane:'game-primary',reservation});
  let queue=createVibeContinuousQueue({
    maxConcurrentTasks:reserved.queue.maxConcurrentTasks,
    tasks:reserved.queue.tasks.map(task=>task.id==='transition-task'?{
      ...task,
      neuronExpectedVariants:3,
      neuronResults:[{taskId:'transition-task',variant:'primary',reservationId:'transition:1',outcome:'PASS'}]
    }:task)
  });
  const rows=[
    {taskId:'transition-task',variant:'primary',reservationId:'transition:1',outcome:'PASS',metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2}},
    {taskId:'transition-task',variant:'speculative-1',reservationId:'transition:1',outcome:'FAIL',blocker:'candidate-failed',metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2}},
    {taskId:'transition-task',variant:'speculative-2',reservationId:'transition:1',outcome:'FAIL',blocker:'candidate-failed',metrics:{requestedMax:20,effectiveMax:20,workerStartedAt:1,workerFinishedAt:2}}
  ];
  const merged=applyVibeFanInResults(queue,rows);
  const task=merged.queue.tasks.find(item=>item.id==='transition-task');
  assert.equal(task.neuronExpectedVariants,0);
  assert.deepEqual(task.neuronResults,[]);
  assert.match(task.blocker,/candidate-awaiting-qa-and-deployment/);

  const staleQueue=createVibeContinuousQueue({
    maxConcurrentTasks:20,
    tasks:[{...task,status:'running',blocker:null,reservationId:'transition:2',reservationRunId:'transition2',reservedAt:'2026-09-20T10:05:00Z',neuronExpectedVariants:2,neuronResults:[{taskId:'transition-task',variant:'primary',reservationId:'transition:2',outcome:'PASS'}]}]
  });
  const stale=applyVibeFanInResults(staleQueue,[{taskId:'transition-task',variant:'primary',reservationId:'transition:1',outcome:'PASS'}]);
  const preserved=stale.queue.tasks.find(item=>item.id==='transition-task');
  assert.equal(stale.applied[0].outcome,'STALE_RESULT_SKIPPED');
  assert.equal(preserved.neuronExpectedVariants,2);
  assert.equal(preserved.neuronResults.length,1);
});

test('reserve-batch heals downgraded atomic queue schema even when no work is reservable',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-atomic-schema-heal-'));
  const queueFile=path.join(dir,'queue.json');
  const controlFile=path.join(dir,'control.json');
  const downgraded={
    version:5,
    mode:'hierarchical-dag-sharded-work-stealing-queue',
    maxConcurrentTasks:256,
    scheduling:{dynamicBackpressure:true},
    tasks:[{
      id:'already-done',
      gameId:'done',
      target:'web',
      department:'development',
      type:'implementation',
      goal:'done',
      status:'verified',
      sourceRoot:'web-games/done',
      responsibleFiles:['index.html']
    }]
  };
  fs.writeFileSync(queueFile,JSON.stringify(downgraded,null,2));
  fs.writeFileSync(controlFile,JSON.stringify({version:3,currentMax:20,lastDecision:'HOLD'},null,2));
  const result=runQueueCommand({command:'reserve-batch',queue:queueFile,control:controlFile,lane:'game-primary',max:'20',min:'20'});
  assert.equal(result.reserved,false);
  assert.equal(result.schemaMigrated,true);
  const healed=JSON.parse(fs.readFileSync(queueFile,'utf8'));
  assert.equal(healed.scheduling.atomicNeuronCompletion,true);
  assert.equal(healed.tasks[0].neuronExpectedVariants,0);
  assert.deepEqual(healed.tasks[0].neuronResults,[]);
});


test('continuous worker compiles work lock against the pinned contract SHA',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const start=workflow.indexOf('- name: Build reserved task work order');
  const end=workflow.indexOf('- name: Acquire shared Work Lock before source write',start);
  assert.ok(start>=0&&end>start);
  const orderStep=workflow.slice(start,end);
  assert.match(orderStep,/VIBE2_BASE_MAIN_SHA:\s*\$\{\{ needs\.reserve\.outputs\.contract_sha \}\}/);
  assert.match(workflow,/test "\$LOCK_BASE_SHA" = "\$CONTRACT_SHA"/);
});

test('continuous core fan-in replays immutable results on latest runtime head instead of rebasing stale queue commits',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const fanInStart=workflow.indexOf('\n  fan_in:');
  assert.ok(fanInStart>=0);
  const fanIn=workflow.slice(fanInStart);
  assert.match(fanIn,/VIBE2_FAN_IN_OPTIMISTIC_RETRY_UNBOUNDED=YES/);
  assert.match(fanIn,/VIBE2_FAN_IN_OPTIMISTIC_ATTEMPT=\$attempt/);
  assert.match(fanIn,/VIBE2_FAN_IN_REGRESSION_OPTIMISTIC_RETRY_UNBOUNDED=YES/);
  assert.match(fanIn,/VIBE2_FAN_IN_REGRESSION_OPTIMISTIC_ATTEMPT=\$attempt/);
  assert.match(fanIn,/git reset --hard origin\/vibe2-unreal-core/);
  assert.match(fanIn,/vibe2-queue-control\.mjs" fan-in/);
  assert.match(fanIn,/VIBE2_FAN_IN_STATE_ALREADY_APPLIED=YES/);
  assert.ok(fanIn.includes('rm -rf "$contract_root/$runtime_design_path"'));
  assert.ok(fanIn.includes('tar -x -C "$contract_root"'));
  assert.ok(!fanIn.includes('rm -rf "/tmp/vibe2-main/$runtime_design_path"'));
  assert.ok(!fanIn.includes('tar -x -C /tmp/vibe2-main'));
  assert.doesNotMatch(fanIn,/git pull --rebase origin vibe2-unreal-core/);
});

test('continuous core rebases stale main pushes, drops duplicate refill wakes, and always ingests neuron completion callbacks',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const start=workflow.indexOf('- name: Drop stale reserve wake before reserve work');
  const end=workflow.indexOf('\n      - name:',start+1);
  assert.ok(start>=0&&end>start);
  const block=workflow.slice(start,end);
  assert.match(block,/VIBE2_DISPATCH_ACTION: \$\{\{ github\.event\.action \|\| '' \}\}/);
  assert.match(block,/vibe2-fanin-refill/);
  assert.match(block,/VIBE2_FANIN_WAKE_REBASED_TO_LATEST/);
  assert.match(block,/VIBE2_FANIN_WAKE_DUPLICATE_DROPPED/);
  assert.match(block,/VIBE2_MAIN_PUSH_WAKE_REBASED_TO_LATEST/);
  assert.match(block,/VIBE2_RESERVE_WAKE_EVENT_SHA/);
  assert.match(block,/VIBE2_RESERVE_WAKE_LATEST_SHA/);
  assert.match(block,/vibe2-neuron-complete/);
  assert.match(block,/VIBE2_RESERVE_WAKE_FRESHNESS=NEURON_CALLBACK_ALWAYS_INGEST/);
  assert.doesNotMatch(block,/BYPASS_NON_MAIN_PUSH/);
  const script=block.slice(block.indexOf('run: |')+'run: |'.length).replace(/^ {10}/gm,'');
  const temp=fs.mkdtempSync(path.join(os.tmpdir(),'refill-main-drift-'));
  try{
    const gh=path.join(temp,'gh'),output=path.join(temp,'output');
    // 유틸: main SHA 조회와 리필 실행 목록을 구분하는 기존 테스트용 GitHub 응답.
    fs.writeFileSync(gh,`#!/bin/sh
case "$*" in
  *"/actions/runs/"*"/jobs?per_page=100"*) printf '%s\\n' '{"jobs":[{"name":"reserve","status":"in_progress"}]}' ;;
  *"/actions/workflows/vibe2-continuous-core.yml/runs?event=repository_dispatch&per_page=100"*) printf '%s\\n' "$TEST_RUNS_JSON" ;;
  *) printf '%s\\n' "$TEST_LATEST_MAIN" ;;
esac
`,{mode:0o755});
    for(const [event,action,eventSha,latestSha,expected,marker] of [
      ['repository_dispatch','vibe2-fanin-refill','old-owner-main','new-owner-main','true','VIBE2_FANIN_WAKE_REBASED_TO_LATEST'],
      ['push','','old-owner-main','new-owner-main','true','VIBE2_MAIN_PUSH_WAKE_REBASED_TO_LATEST'],
      ['repository_dispatch','vibe2-fanin-refill','same-main','same-main','true','VIBE2_RESERVE_WAKE_FRESH'],
      ['repository_dispatch','vibe2-neuron-complete','old-owner-main','new-owner-main','true','NEURON_CALLBACK_ALWAYS_INGEST']
    ]){
      fs.writeFileSync(output,'');
      const log=execFileSync('bash',['-euo','pipefail','-c',script],{encoding:'utf8',env:{...process.env,PATH:temp+path.delimiter+process.env.PATH,GITHUB_EVENT_NAME:event,GITHUB_REF_NAME:'main',VIBE2_DISPATCH_ACTION:action,GITHUB_SHA:eventSha,TEST_LATEST_MAIN:latestSha,GITHUB_REPOSITORY:'test/repo',GITHUB_RUN_ID:'5000',VIBE2_EXECUTION_LANE:'game-primary',TEST_RUNS_JSON:JSON.stringify({workflow_runs:[]}),GITHUB_OUTPUT:output}});
      assert.deepEqual(fs.readFileSync(output,'utf8').trim().split('\n'),['proceed='+expected,'focus_reconcile=false']);
      assert.ok(log.includes(marker));
    }
    // 메인: 먼저 도착한 같은 SHA·레인은 중복 예약을 생략하지만, 완료·다른 레인·새 요청은 보존한다.
    const base={id:4000,status:'queued',event:'repository_dispatch',head_branch:'main',head_sha:'same-main',display_title:'Vibe2 Continuous Core · vibe2-fanin-refill · game-primary'};
    for(const [overrides,expected,marker] of [
      [{},'false','VIBE2_FANIN_WAKE_DUPLICATE_DROPPED'],
      [{status:'in_progress'},'false','VIBE2_FANIN_WAKE_DUPLICATE_DROPPED'],
      [{status:'completed'},'true','VIBE2_FANIN_WAKE_ADMITTED'],
      [{head_sha:'old-main'},'true','VIBE2_FANIN_WAKE_ADMITTED'],
      [{display_title:'Vibe2 Continuous Core · vibe2-fanin-refill · asset-development'},'true','VIBE2_FANIN_WAKE_ADMITTED'],
      [{id:6000},'true','VIBE2_FANIN_WAKE_ADMITTED'],
      [{event:'workflow_dispatch'},'true','VIBE2_FANIN_WAKE_ADMITTED']
    ]){
      fs.writeFileSync(output,'');
      const log=execFileSync('bash',['-euo','pipefail','-c',script],{encoding:'utf8',env:{
        ...process.env,PATH:temp+path.delimiter+process.env.PATH,GITHUB_EVENT_NAME:'repository_dispatch',
        GITHUB_REF_NAME:'main',VIBE2_DISPATCH_ACTION:'vibe2-fanin-refill',GITHUB_SHA:'same-main',
        TEST_LATEST_MAIN:'same-main',GITHUB_REPOSITORY:'test/repo',GITHUB_RUN_ID:'5000',
        VIBE2_EXECUTION_LANE:'game-primary',TEST_RUNS_JSON:JSON.stringify({workflow_runs:[{...base,...overrides}]}),GITHUB_OUTPUT:output
      }});
      assert.deepEqual(fs.readFileSync(output,'utf8').trim().split('\n'),['proceed='+expected,'focus_reconcile=false']);
      assert.ok(log.includes(marker));
    }
    const contract=workflow.slice(workflow.indexOf('- name: Prepare latest main machine contract'),workflow.indexOf('- name: Fast scheduler preflight'));
    assert.match(contract,/if \[ "\$dispatch_type" = 'vibe2-neuron-complete' \]/);
    assert.match(contract,/git fetch --depth=1 --no-tags origin main --quiet/);
    assert.match(contract,/contract_sha="\$\(git rev-parse FETCH_HEAD\)"/);
    assert.doesNotMatch(workflow,/vibe2-refill-reserve-/);
  }finally{fs.rmSync(temp,{recursive:true,force:true});}
});

test('continuous core reclaims completed worker artifact slots without per-worker dispatch',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const reserveStart=workflow.indexOf('- name: Reserve conflict-free DAG batch');
  const fanInStart=workflow.indexOf('\n  fan_in:',reserveStart);
  assert.ok(reserveStart>=0&&fanInStart>reserveStart);
  const reserve=workflow.slice(reserveStart,fanInStart);
  assert.match(reserve,/actions\/runs\/\$\{reservation_run_id\}\/artifacts\?per_page=100/);
  assert.match(reserve,/release-completed-worker-artifacts/);
  assert.match(reserve,/VIBE2_COMPLETED_WORKER_ARTIFACT_OBSERVATION=PASS/);
  assert.match(reserve,/VIBE2_COMPLETED_WORKER_ARTIFACT_PROBE_LIMIT=16/);
  assert.match(reserve,/workerArtifactTaskKey/);
});

test('continuous core always coalesces game-primary callbacks and pressure-coalesces auxiliary callbacks',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const start=workflow.indexOf('- name: Dispatch or coalesce atomic neuron completion');
  const end=workflow.indexOf('\n  fan_in:',start);
  assert.ok(start>=0&&end>start);
  const block=workflow.slice(start,end);
  assert.match(block,/if \[ "\$VIBE2_EXECUTION_LANE" = 'game-primary' \]; then/);
  assert.match(block,/VIBE2_GAME_PRIMARY_CALLBACK_DISPATCH=COALESCED_TO_COHORT_FANIN/);
  assert.match(block,/if \[ "\$\{queue_pressure:-0\}" -gt 0 \]; then/);
  assert.match(block,/VIBE2_PRESSURE_REFILL_DISPATCH=SKIPPED_DEFER_TO_COHORT_FANIN/);
  assert.match(block,/VIBE2_ATOMIC_NEURON_COMPLETION_DISPATCH=COALESCED_TO_COHORT_FANIN/);
  assert.doesNotMatch(block,/VIBE2_ASSET_NEURON_PRESSURE_BYPASS/);
  assert.doesNotMatch(block,/VIBE2_PRESSURE_REFILL_LEADER/);
  assert.doesNotMatch(block,/runner-pressure-wave-leader-free-slot-refill/);
  assert.doesNotMatch(block,/VIBE2_GAME_MICRO_FANIN=IMMEDIATE_ONLY_WITHOUT_QUEUE_PRESSURE/);
});

test('continuous core keeps pending neuron callbacks light and blocks broken contracts before reserve',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.match(workflow,/VIBE2_ATOMIC_NEURON_MICRO_FANIN=RESULT_RECORDED_PENDING/);
  assert.match(workflow,/VIBE2_ATOMIC_NEURON_MICRO_FANIN=TASK_MICRO_FANIN_COMPLETE/);
  assert.match(workflow,/VIBE2_ATOMIC_NEURON_MICRO_FANIN=ALREADY_COMPLETE_DEDUP_NO_REFILL/);
  assert.match(workflow,/VIBE2_NEURON_REFILL_DISPATCH=SKIPPED_NO_RUNNABLE_WORK_OR_PENDING_VARIANTS/);
  assert.match(workflow,/neuron_refill_ready=.*VIBE2_NEURON_REFILL_READY/);
  assert.match(workflow,/VIBE2_NEURON_REFILL_DISPATCH=TASK_MICRO_FANIN_COMPLETE/);
  assert.match(workflow,/event_type:'vibe2-fanin-refill'/);
  assert.match(workflow,/contract_sha:String\(process\.env\.VIBE2_NEURON_CONTRACT_SHA\|\|''\)/);
  assert.match(workflow,/requested_contract_sha=.*client_payload\?\.contract_sha/);
  assert.ok(workflow.includes("fs.writeFileSync('/tmp/vibe2-batch.json',JSON.stringify(payload,null,2)+'\\n');"));
  assert.ok(!workflow.includes("fs.writeFileSync('/tmp/vibe2-batch.json',JSON.stringify(payload,null,2)+'\\\\n');"));
  assert.match(workflow,/Fast scheduler preflight\n\s+id: preflight\n\s+if: steps\.main_wake\.outputs\.proceed == 'true' && \(github\.event_name != 'repository_dispatch' \|\| github\.event\.action != 'vibe2-neuron-complete'\)/);
  assert.match(workflow,/VIBE2_RESERVE_CORE_QA_REUSE_OBSERVATION=PASS/);
  assert.match(workflow,/VIBE2_RESERVE_CORE_QA_REUSE_OBSERVATION=FAIL_LOCAL_REGRESSION/);
  assert.match(workflow,/VIBE2_RESERVE_CONTRACT_REGRESSION_SOURCE=EXACT_SHA_CORE_QA_REUSE/);
  assert.match(workflow,/VIBE2_RESERVE_CONTRACT_REGRESSION_SOURCE=LOCAL_ACTIVE_GAME_SOURCE_AND_RESERVATION_REGRESSION/);
  assert.match(workflow,/contract_regression_passed: \$\{\{ steps\.preflight\.outputs\.contract_regression_passed \}\}/);
  assert.match(workflow,/VIBE2_RESERVE_CONTRACT_REGRESSION=PASS/);
  assert.doesNotMatch(workflow,/VIBE2_NEURON_REFILL_PLANNER_SYNC=PASS/);
  assert.doesNotMatch(workflow,/\[ "\$callback_kind" = 'fanin' \] \|\| \[ "\$callback_kind" = 'neuron' \]/);
});


test('PASS exposes newly satisfied dependency nodes for immediate event-driven DAG refill',()=>{
  let queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks:[
    {id:'root-a',gameId:'a',target:'web',department:'development',type:'implementation',goal:'root a',status:'running',sourceRoot:'web-games/a',responsibleFiles:['index.html'],reservationId:'dep-run:1',reservationRunId:'dep-run',reservedAt:'2026-09-20T10:00:00Z'},
    {id:'root-b',gameId:'b',target:'web',department:'development',type:'implementation',goal:'root b',status:'verified',sourceRoot:'web-games/b',responsibleFiles:['index.html']},
    {id:'child-ready',gameId:'c',target:'web',department:'development',type:'implementation',goal:'child',status:'queued',sourceRoot:'web-games/c',responsibleFiles:['index.html'],dependencies:['root-a','root-b']},
    {id:'child-wait',gameId:'d',target:'web',department:'development',type:'implementation',goal:'child wait',status:'queued',sourceRoot:'web-games/d',responsibleFiles:['index.html'],dependencies:['root-a','missing-root']}
  ]});
  const settled=settleVibeTask(queue,{taskId:'root-a',outcome:'PASS',evidence:['qa-pass','release-pass'],retryable:false});
  assert.equal(settled.outcome,'PASS');
  assert.equal(settled.dependencyEventRequired,true);
  assert.deepEqual(settled.dependencyReadyTaskIds,['child-ready']);
  assert.ok(settled.next.selected.some(task=>task.id==='child-ready'));
  assert.ok(!settled.dependencyReadyTaskIds.includes('child-wait'));
});

test('candidate result workflows use direct repository-dispatch refill instead of 24h-runner polling',()=>{
  for(const file of [
    '.github/workflows/vibe2-candidate-release.yml',
    '.github/workflows/vibe2-unity-release-result.yml',
    '.github/workflows/vibe2-unity-candidate-result.yml',
    '.github/workflows/vibe2-roblox-candidate-result.yml'
  ]){
    const workflow=fs.readFileSync(file,'utf8');
    assert.match(workflow,/vibe2-fanin-refill/);
    assert.match(workflow,/repos\/\$\{GITHUB_REPOSITORY\}\/dispatches/);
    assert.doesNotMatch(workflow,/gh workflow run vibe2-24h-runner\.yml/);
  }
});


// 동일 main·레인 예약 중 대기 상태와 실행 중인 예약 단계만 재사용한다. 예약이 끝나면 다음 생산 웨이브를 막지 않는다.
test('24H preplan coalesces pending exact-main wakes and only running active reserves without starving independent refill',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
  for(const lane of ['game-primary','asset-development']){
  const variable=lane==='game-primary'?'queued_exact_wake':'queued_asset_wake';
  const start=workflow.indexOf('          '+variable+'="$(CURRENT_MAIN_SHA=');
  const a=workflow.indexOf("          const fs=require('fs');",start);
  const b=workflow.indexOf('\n          NODE',a);
  assert.ok(start>0&&a>start&&b>a);
  const script=workflow.slice(a,b);
  const evaluate=(workflow_runs,sha)=>{
    let output='';
    runInNewContext(script,{
      require:module=>{
        assert.equal(module,'fs');
        return {readFileSync:(file,encoding)=>{
          assert.equal(file,'/tmp/vibe2-preplan-actions-runs.json');
          assert.equal(encoding,'utf8');
          return JSON.stringify({workflow_runs});
        }};
      },
      process:{env:{CURRENT_MAIN_SHA:sha},stdout:{write:value=>{output+=value;}}}
    });
    return output;
  };
  const main='f'.repeat(40),previous='a'.repeat(40);
  const wake={id:751,path:'.github/workflows/vibe2-continuous-core.yml',
    event:'workflow_dispatch',head_sha:main,status:'queued',
    display_title:'Vibe2 Continuous Core · workflow_dispatch · '+lane};
  assert.equal(evaluate([wake],main),'751');
  assert.equal(evaluate([{...wake,status:'pending'}],main),'751');
  assert.equal(evaluate([{...wake,status:'requested'}],main),'751');
  assert.equal(evaluate([{...wake,status:'in_progress'}],main),'751:reserve-check');
  assert.equal(evaluate([{...wake,status:'completed'}],main),'');
  assert.equal(evaluate([{...wake,head_sha:previous}],main),'');
  assert.equal(evaluate([{...wake,event:'push'}],main),'');
  assert.equal(evaluate([{...wake,path:'.github/workflows/vibe2-recovery-fast.yml'}],main),'');
  assert.equal(evaluate([{...wake,display_title:'Vibe2 Continuous Core · workflow_dispatch · '+(lane==='game-primary'?'asset-development':'game-primary')}],main),'');
  assert.equal(evaluate([{...wake,head_sha:previous},wake],main),'751');
  assert.equal(evaluate([{...wake,status:'in_progress'},wake],main),'751','queued reservation must beat a running candidate');
  assert.equal(evaluate([{...wake,head_sha:previous,status:'in_progress'}],main),'');
  assert.equal(evaluate([{...wake,status:'in_progress',display_title:'Vibe2 Continuous Core · workflow_dispatch · '+(lane==='game-primary'?'asset-development':'game-primary')}],main),'');
  assert.match(workflow,/VIBE2_PREPLAN_GAME_PRIMARY_DISPATCH=COALESCED_QUEUED_EXACT_MAIN/);
  assert.match(workflow,/VIBE2_PREPLAN_GAME_PRIMARY_DISPATCH=DISPATCHED/);
  assert.match(workflow,/VIBE2_PREPLAN_ASSET_DEVELOPMENT_DISPATCH=DISPATCHED/);
  assert.match(workflow,/actions\/runs\/\$\{wake_id\}\/jobs\?per_page=100/);
  assert.match(workflow,/reserve_status.*'queued'.*reserve_status.*'in_progress'/);
  assert.match(workflow,/queued_asset_wake=''/);
  assert.match(workflow,/queued_exact_wake=''/);
  }
  assert.match(workflow,/VIBE2_PREPLAN_ASSET_DEVELOPMENT_DISPATCH=COALESCED_QUEUED_EXACT_MAIN/);
  const assetStart=workflow.indexOf('          queued_asset_wake=');
  const assetEnd=workflow.indexOf('          if [ "$game_queued"',assetStart);
  assert.equal(workflow.slice(assetStart,assetEnd).includes('exit 0'),false,'asset wake reuse must not suppress independent game dispatch');
});

test('24H plan uses optimistic writes while reserve stays lightweight and fan-in stays run-unique',()=>{
  const runner=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
  const core=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');

  assert.match(runner,/group: vibe2-24h-cycle-\$\{\{ github\.run_id \}\}/);

  const planStart=runner.indexOf('\n  plan:');
  const recoveryStart=runner.indexOf('\n  recovery_fast:',planStart);
  assert.ok(planStart>=0&&recoveryStart>planStart);
  const planBlock=runner.slice(planStart,recoveryStart);
  assert.doesNotMatch(planBlock,/group: vibe2-control-state-vibe2-unreal-core/);
  assert.match(planBlock,/VIBE2_AUTOPLAN_ATTEMPT=\$attempt/);
  assert.match(planBlock,/git reset --hard origin\/vibe2-unreal-core/);
  assert.match(planBlock,/if git push origin HEAD:vibe2-unreal-core; then/);

  const reserveStart=core.indexOf('\n  reserve:');
  const reserveSteps=core.indexOf('\n    steps:',reserveStart);
  assert.ok(reserveStart>=0&&reserveSteps>reserveStart);
  const reserveHeader=core.slice(reserveStart,reserveSteps);
  assert.doesNotMatch(reserveHeader,/vibe2-refill-reserve-/);
  assert.doesNotMatch(reserveHeader,/format\('vibe2-reserve-\{0\}', github\.run_id\)/);
  assert.doesNotMatch(reserveHeader,/\n    concurrency:/);
  assert.match(reserveHeader,/runs-on: \$\{\{ \(github\.event_name == 'repository_dispatch' && \(github\.event\.action == 'vibe2-fanin-refill' \|\| github\.event\.action == 'vibe2-neuron-complete'\) && 'ubuntu-latest' \|\| 'ubuntu-slim'\) \}\}/);
  assert.match(reserveHeader,/vibe2-neuron-complete/);
  assert.doesNotMatch(reserveHeader,/asset-development/);
  assert.match(reserveHeader,/vibe2-fanin-refill/);
  assert.match(reserveHeader,/ubuntu-latest/);
  assert.doesNotMatch(reserveHeader,/ubuntu-24\.04-arm/);
  assert.match(reserveHeader,/ubuntu-slim/);
  assert.doesNotMatch(reserveHeader,/vibe2-control-state-/);
  assert.match(runner,/runner_pressure: \$\{\{ steps\.queue_state\.outputs\.runner_pressure \}\}/);
  assert.match(runner,/needs\.plan\.outputs\.learning_idle_queued != '0'/);

  const fanInStart=core.indexOf('\n  fan_in:');
  const fanInSteps=core.indexOf('\n    steps:',fanInStart);
  assert.ok(fanInStart>=0&&fanInSteps>fanInStart);
  const fanInHeader=core.slice(fanInStart,fanInSteps);
  assert.match(fanInHeader,/group: \$\{\{ format\('vibe2-control-state-fanin-\{0\}-\{1\}', github\.run_id, github\.run_attempt\) \}\}/);
  assert.match(fanInHeader,/cancel-in-progress: false/);
  assert.doesNotMatch(fanInHeader,/group: vibe2-control-state-vibe2-unreal-core/);
});


test('verified neural root cause alone may mutate retry strategy and queue priority',()=>{
  const queue=createVibeContinuousQueue({tasks:[{
    id:'gated-retry',gameId:'g',target:'web',department:'development',type:'implementation',
    goal:'repair source generation',status:'running',priority:'normal',sourceRoot:'web-games/g',
    responsibleFiles:['index.html'],reservationId:'run:1'
  }]});
  const merged=applyVibeFanInResults(queue,[{
    taskId:'gated-retry',reservationId:'run:1',variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'EDIT_MATCH',message:'anchor mismatch'},
    neuralDiagnosis:{responsibility:{system:'SOURCE_GENERATION'},inhibitors:[],actionRecommendation:{failureStage:'SOURCE_CANDIDATE_GENERATION'}},
    evidence:[
      'causal-replay-prepatch-reproduced:YES',
      'causal-replay-executed:YES',
      'causal-replay-status:EXECUTED_PASS',
      'role-result:regression:PASS',
      'role-result:review:PASS',
      'verified-responsible-system:SOURCE_GENERATION'
    ]
  }]);
  const task=merged.queue.tasks.find(row=>row.id==='gated-retry');
  assert.equal(task.status,'queued');
  assert.equal(task.priority,'high');
  assert.ok(task.evidence.includes('neural-gated-retry-strategy:EDIT_MATCH'));
  assert.ok(task.evidence.includes('neural-gated-worker-refill-eligible'));
  assert.equal(merged.applied[0].retryStrategy,'EDIT_MATCH');
});

test('unverified failure may retry but cannot receive neural gated mutation markers',()=>{
  const queue=createVibeContinuousQueue({tasks:[{
    id:'plain-retry',gameId:'g2',target:'web',department:'development',type:'implementation',
    goal:'repair source generation',status:'running',priority:'normal',sourceRoot:'web-games/g2',
    responsibleFiles:['index.html'],reservationId:'run:2'
  }]});
  const merged=applyVibeFanInResults(queue,[{
    taskId:'plain-retry',reservationId:'run:2',variant:'primary',outcome:'FAIL',
    blocker:'source-candidate-generation-failed',
    candidateFailure:{class:'EDIT_MATCH',message:'anchor mismatch'},
    neuralDiagnosis:{responsibility:{system:'SOURCE_GENERATION'},inhibitors:[],actionRecommendation:{failureStage:'SOURCE_CANDIDATE_GENERATION'}},
    evidence:[]
  }]);
  const task=merged.queue.tasks.find(row=>row.id==='plain-retry');
  assert.equal(task.status,'queued');
  assert.equal(task.priority,'normal');
  assert.equal(task.evidence.some(value=>value.startsWith('neural-gated-retry-strategy:')),false);
  assert.equal(task.evidence.some(value=>value.startsWith('neural-gated-execution:')),false);
  assert.equal(merged.applied[0].retryStrategy,null);
});


test('verified gated root cause reprioritizes retry and changes strategy',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[{
    id:'gated-repair',gameId:'gated',target:'web',department:'development',type:'implementation',
    goal:'repair source generation',status:'running',priority:'normal',sourceRoot:'web-games/gated',
    responsibleFiles:['index.html'],retries:0,maxRetries:2,
    reservationId:'gated-run:1',reservationRunId:'gated-run'
  }]});
  const merged=applyVibeFanInResults(queue,[{
    taskId:'gated-repair',reservationId:'gated-run:1',variant:'primary',outcome:'FAIL',
    blocker:'parallel-candidate-generation-failed',
    candidateFailure:{class:'EDIT_MATCH',message:'anchor mismatch'},
    neuralDiagnosis:{
      inhibitors:[],
      responsibility:{system:'SOURCE_GENERATION',confidence:1,basis:'TEST'},
      actionRecommendation:{failureStage:'SOURCE_CANDIDATE_GENERATION'}
    },
    evidence:[
      'causal-replay-prepatch-reproduced:YES',
      'causal-replay-executed:YES',
      'causal-replay-status:EXECUTED_PASS',
      'role-result:regression:PASS',
      'role-result:review:PASS',
      'verified-responsible-system:SOURCE_GENERATION'
    ]
  }]);
  const task=merged.queue.tasks.find(row=>row.id==='gated-repair');
  assert.equal(task.status,'queued');
  assert.equal(task.priority,'high');
  assert.ok(task.evidence.includes('neural-gated-retry-strategy:EDIT_MATCH'));
  assert.ok(task.evidence.includes('retry-strategy-must-change-after:EDIT_MATCH'));
  assert.ok(task.evidence.includes('neural-gated-queue-reprioritized:HIGH'));
  assert.ok(task.evidence.includes('neural-gated-worker-refill-eligible'));
  assert.equal(merged.applied[0].gatedAction,'PREPARE_EXACT_RESPONSIBLE_SYSTEM_REPAIR');
  assert.equal(merged.applied[0].retryStrategy,'EDIT_MATCH');
});


test('blank control queue is canonically recovered before queue commands',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-blank-queue-'));
  const queueFile=path.join(dir,'queue.json');
  fs.writeFileSync(queueFile,'','utf8');
  const result=runQueueCommand({command:'summary',queue:queueFile});
  assert.equal(result.queueStateRecovered,true);
  const repaired=JSON.parse(fs.readFileSync(queueFile,'utf8'));
  assert.equal(repaired.version,5);
  assert.equal(repaired.maxConcurrentTasks,256);
  assert.deepEqual(repaired.tasks,[]);
});

test('non-empty malformed queue remains fail-closed instead of being silently reset',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-malformed-queue-'));
  const queueFile=path.join(dir,'queue.json');
  fs.writeFileSync(queueFile,'{"version":5,','utf8');
  assert.throws(()=>runQueueCommand({command:'summary',queue:queueFile}));
  assert.equal(fs.readFileSync(queueFile,'utf8'),'{"version":5,');
});


test('studio quality normalization preserves unbounded max and verified design authority',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[{
    id:'verified-design-core-v1',gameId:'verified-design',target:'roblox',sourceRoot:'roblox-games/verified-design',
    department:'development',type:'implementation',goal:'verified design core',responsibleFiles:['server/Combat.server.luau'],
    studioQualityEvolution:{
      version:2,cycle:1,phase:'BUILD_UP',focusPillar:'CORE_FUN',baselineId:'source:roblox-games/verified-design',
      designSource:'design/verified-design/2026-09-25/design-revised.json',designGrounded:true,designVerified:true,designContextAvailable:true,strictDesignScore:91,
      approvedDesignElements:{identity:'identity',coreFun:'combat',coreLoop:['read','act','advance'],signatureSystems:[{name:'combat',purpose:'counterplay',playerChoice:'attack'}],progressionDirection:'advance'},
      designIsImplementationCeiling:false,requiredConnectedImprovements:{min:3,max:null},realSourceDeltaRequired:true,
      gameplaySourceDeltaRequired:true,visibleRenderDeltaRequired:false,protectedRegressionForbidden:true,nextCycleRequired:true
    }
  }]});
  const contract=queue.tasks[0].studioQualityEvolution;
  assert.equal(contract.requiredConnectedImprovements.min,3);
  assert.equal(contract.requiredConnectedImprovements.max,null);
  assert.equal(contract.designGrounded,true);
  assert.equal(contract.designVerified,true);
  assert.equal(contract.designContextAvailable,true);
  assert.equal(contract.strictDesignScore,91);
  assert.equal(contract.designSource,'design/verified-design/2026-09-25/design-revised.json');
  assert.equal(contract.gameplaySourceDeltaRequired,true);
  assert.deepEqual(contract.approvedDesignElements.coreLoop,['read','act','advance']);
  assert.equal(contract.approvedDesignElements.signatureSystems[0].name,'combat');
});


test('recovery-fast never expands one system repair into speculative worker variants',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks:[
    {id:'sys-risk-a',gameId:'__vibe_system__',target:'system',department:'system-architecture',type:'implementation',
      goal:'high risk structural repair a',status:'queued',priority:'critical',estimatedRisk:'high',speculativeEligible:true,
      systemSteward:true,sourceRoot:'.',responsibleFiles:['tools/a.mjs']},
    {id:'sys-risk-b',gameId:'__vibe_system__',target:'system',department:'system-architecture',type:'implementation',
      goal:'high risk structural repair b',status:'queued',priority:'critical',estimatedRisk:'high',speculativeEligible:true,
      systemSteward:true,sourceRoot:'.',responsibleFiles:['tools/b.mjs']}
  ]});
  const reserved=reserveVibeTaskBatch(queue,{maxConcurrentTasks:5,lane:'recovery-fast'});
  assert.equal(reserved.tasks.length,2);
  assert.ok(reserved.tasks.every(task=>task.executionLane==='RECOVERY_FAST'));
  assert.ok(reserved.tasks.every(task=>task.neuronExpectedVariants===1));
  assert.equal(reserved.matrix.length,2);
  assert.ok(reserved.matrix.every(row=>row.speculativeVariants===1));
});


test('asset production tasks use the dedicated asset-development lane and never consume game-primary reservation',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks:[
    {
      id:'asset-visual',gameId:'asset-game',target:'roblox',department:'development',type:'implementation',
      goal:'character motion and environment asset production',status:'queued',
      sourceRoot:'roblox-games/asset-game',responsibleFiles:['client/Game.client.luau'],
      assetProductionLane:true,estimatedRisk:'high',speculativeEligible:true,
      evidence:['asset-production-parallel:v1','presentation-pass:LIVING_MOTION']
    },
    {
      id:'game-logic',gameId:'logic-game',target:'roblox',department:'development',type:'implementation',
      goal:'gameplay logic repair',status:'queued',
      sourceRoot:'roblox-games/logic-game',responsibleFiles:['server/Game.server.luau']
    }
  ]});
  const asset=queue.tasks.find(task=>task.id==='asset-visual');
  const game=queue.tasks.find(task=>task.id==='game-logic');
  assert.equal(asset.assetProductionLane,true);
  assert.equal(asset.executionLane,'ASSET_DEVELOPMENT');
  assert.equal(game.executionLane,'GAME_PRIMARY');

  const assetBatch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:64,lane:'asset-development',policy:{},reservation:{id:'asset:1',runId:'asset-run',runAttempt:1,reservedAt:'2026-09-27T08:30:00Z'}});
  assert.deepEqual(assetBatch.tasks.map(task=>task.id),['asset-visual']);
  assert.ok(assetBatch.tasks.every(task=>task.executionLane==='ASSET_DEVELOPMENT'));
  assert.ok(assetBatch.tasks.every(task=>task.neuronExpectedVariants===1));
  assert.equal(assetBatch.workerCount,1);
  assert.equal(assetBatch.matrix[0].speculativeVariants,1);

  const gameBatch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:256,lane:'game-primary',reservation:{id:'game:1',runId:'game-run',runAttempt:1,reservedAt:'2026-09-27T08:30:00Z'}});
  assert.deepEqual(gameBatch.tasks.map(task=>task.id),['game-logic']);
  assert.ok(gameBatch.tasks.every(task=>task.executionLane==='GAME_PRIMARY'));
});


test('queued asset work claims overlapping files before non-release game-primary without blocking disjoint work',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
    {
      id:'asset-visual',gameId:'same-game',target:'roblox',department:'development',type:'implementation',
      goal:'presentation asset adaptation',status:'queued',priority:'critical',
      sourceRoot:'roblox-games/same-game',responsibleFiles:['client/Game.client.luau'],
      assetProductionLane:true,evidence:['asset-production-parallel:v1']
    },
    {
      id:'game-conflict',gameId:'same-game',target:'roblox',department:'development',type:'implementation',
      goal:'gameplay client repair',status:'queued',priority:'critical',
      sourceRoot:'roblox-games/same-game',responsibleFiles:['client/Game.client.luau']
    },
    {
      id:'game-disjoint',gameId:'same-game',target:'roblox',department:'development',type:'implementation',
      goal:'server repair',status:'queued',priority:'critical',
      sourceRoot:'roblox-games/same-game',responsibleFiles:['server/Game.server.luau']
    }
  ]});
  const gameBatch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:4,lane:'game-primary',policy:{},reservation:{id:'game:1',runId:'game-run',runAttempt:1,reservedAt:'2026-10-01T09:00:00Z'}});
  assert.deepEqual(gameBatch.tasks.map(task=>task.id),['game-disjoint']);
  const deferred=gameBatch.selection.deferredConflicts.find(row=>row.task.id==='game-conflict');
  assert.ok(deferred);
  assert.equal(deferred.reason,'queued-asset-reservation-priority');
  assert.equal(deferred.conflictTaskId,'asset-visual');
  assert.equal(deferred.conflictExecutionLane,'ASSET_DEVELOPMENT');

  const assetBatch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:64,lane:'asset-development',policy:{},reservation:{id:'asset:1',runId:'asset-run',runAttempt:1,reservedAt:'2026-10-01T09:00:00Z'}});
  assert.deepEqual(assetBatch.tasks.map(task=>task.id),['asset-visual']);
});

test('owner and release-confirmed game-primary keep precedence over queued asset claims',()=>{
  for(const elevated of [
    {id:'owner-game',ownerDirective:true,releaseState:'development-confirmed'},
    {id:'release-game',ownerDirective:false,releaseState:'release-confirmed'}
  ]){
    const queue=createVibeContinuousQueue({maxConcurrentTasks:2,tasks:[
      {
        id:'asset-visual',gameId:'same-game',target:'roblox',department:'development',type:'implementation',
        goal:'presentation asset adaptation',status:'queued',priority:'critical',
        sourceRoot:'roblox-games/same-game',responsibleFiles:['client/Game.client.luau'],
        assetProductionLane:true,evidence:['asset-production-parallel:v1']
      },
      {
        ...elevated,gameId:'same-game',target:'roblox',department:'development',type:'implementation',
        goal:'elevated gameplay repair',status:'queued',priority:'critical',
        sourceRoot:'roblox-games/same-game',responsibleFiles:['client/Game.client.luau']
      }
    ]});
    const batch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:2,lane:'game-primary'});
    assert.deepEqual(batch.tasks.map(task=>task.id),[elevated.id]);
    assert.equal(batch.selection.deferredConflicts.some(row=>row.task.id===elevated.id&&row.reason==='queued-asset-reservation-priority'),false);
  }
});

test('asset-development preserves Unity floor alongside Roblox work',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:64,tasks:[
    {
      id:'unity-asset',gameId:'unity-asset',target:'unity',department:'development',type:'implementation',
      sourceRoot:'unity-games/unity-asset',goal:'presentation asset adaptation',status:'queued',
      assetProductionLane:true,estimatedRisk:'high',speculativeEligible:true,
      evidence:['asset-production-parallel:v1']
    },
    {
      id:'roblox-asset',gameId:'roblox-asset',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/roblox-asset',goal:'presentation asset adaptation',status:'queued',
      assetProductionLane:true,estimatedRisk:'high',speculativeEligible:true,
      evidence:['asset-production-parallel:v1']
    }
  ]});
  const batch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:64,lane:'asset-development',policy:{},reservation:{id:'asset-priority:1',runId:'asset-priority',runAttempt:1,reservedAt:'2026-09-29T00:00:00Z'}});
  assert.deepEqual(batch.tasks.map(task=>task.id).sort(),['roblox-asset','unity-asset']);
  assert.equal(batch.selection.robloxFirstMode,true);
  assert.deepEqual(batch.selection.robloxFirstDeferred,[]);
  assert.ok(batch.matrix.every(row=>row.speculativeVariants===1));
});

test('game-primary reserves Unity and Web floors alongside Roblox development',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:256,tasks:[
    {
      id:'unity-game',gameId:'unity-game',target:'unity',department:'development',type:'implementation',
      sourceRoot:'unity-games/unity-game',goal:'unity implementation',status:'queued'
    },
    {
      id:'web-game',gameId:'web-game',target:'web',department:'development',type:'implementation',
      sourceRoot:'web-games/web-game',goal:'web implementation',status:'queued'
    },
    {
      id:'roblox-game',gameId:'roblox-game',target:'roblox',department:'development',type:'implementation',
      sourceRoot:'roblox-games/roblox-game',goal:'roblox implementation',status:'queued'
    }
  ]});
  const batch=reserveVibeTaskBatch(queue,{policy:{},maxConcurrentTasks:256,lane:'game-primary',reservation:{id:'roblox-first:1',runId:'roblox-first',runAttempt:1,reservedAt:'2026-09-29T00:00:00Z'}});
  assert.deepEqual(batch.tasks.map(task=>task.id).sort(),['roblox-game','unity-game','web-game']);
  assert.equal(batch.selection.robloxFirstMode,true);
  assert.deepEqual(batch.selection.robloxFirstDeferred,[]);
});


test('game-primary keeps live 6:2:1 mix without verified history consuming future share',()=>{
  const verifiedRoblox=Array.from({length:30},(_,index)=>({
    id:`verified-roblox-${index}`,gameId:`verified-roblox-${index}`,target:'roblox',
    department:'development',type:'implementation',goal:'historical verified work',status:'verified',
    sourceRoot:`roblox-games/verified-roblox-${index}`
  }));
  const queued=[
    ...Array.from({length:12},(_,index)=>({
      id:`roblox-live-${index}`,gameId:`roblox-live-${index}`,target:'roblox',
      department:'development',type:'implementation',goal:'roblox live development',status:'queued',
      sourceRoot:`roblox-games/roblox-live-${index}`
    })),
    ...Array.from({length:12},(_,index)=>({
      id:`unity-live-${index}`,gameId:`unity-live-${index}`,target:'unity',
      department:'development',type:'implementation',goal:'unity live development',status:'queued',
      sourceRoot:`unity-games/unity-live-${index}`
    })),
    ...Array.from({length:12},(_,index)=>({
      id:`web-live-${index}`,gameId:`web-live-${index}`,target:'web',
      department:'development',type:'implementation',goal:'web live development',status:'queued',
      sourceRoot:`web-games/web-live-${index}`
    }))
  ];
  const queue=createVibeContinuousQueue({maxConcurrentTasks:9,tasks:[...verifiedRoblox,...queued]});
  const batch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:9,lane:'game-primary',policy:{},reservation:{id:'live-ratio:1',runId:'live-ratio',runAttempt:1,reservedAt:'2026-09-29T00:00:00Z'}});
  const counts=batch.tasks.reduce((acc,task)=>{acc[task.target]=(acc[task.target]||0)+1;return acc;},{});
  assert.equal(batch.tasks.length,9);
  assert.deepEqual(counts,{roblox:6,unity:2,web:1});
});

test('platform floors never displace higher release-stage Roblox work',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:3,tasks:[
    ...Array.from({length:3},(_,index)=>({
      id:`release-roblox-${index}`,gameId:`release-roblox-${index}`,target:'roblox',
      department:'development',type:'implementation',goal:'release repair',status:'queued',
      releaseState:'release-confirmed',sourceRoot:`roblox-games/release-roblox-${index}`
    })),
    {
      id:'development-unity',gameId:'development-unity',target:'unity',department:'development',type:'implementation',
      goal:'unity development',status:'queued',releaseState:'development-confirmed',sourceRoot:'unity-games/development-unity'
    },
    {
      id:'development-web',gameId:'development-web',target:'web',department:'development',type:'implementation',
      goal:'web development',status:'queued',releaseState:'development-confirmed',sourceRoot:'web-games/development-web'
    }
  ]});
  const batch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:3,lane:'game-primary',policy:{},reservation:{id:'release-priority:1',runId:'release-priority',runAttempt:1,reservedAt:'2026-09-29T00:00:00Z'}});
  assert.deepEqual(batch.tasks.map(task=>task.id).sort(),['release-roblox-0','release-roblox-1','release-roblox-2']);
});


test('queue CLI exposes deferred conflict task and reason telemetry',()=>{
  const source=fs.readFileSync('tools/vibe2-queue-control.mjs','utf8');
  assert.match(source,/VIBE2_QUEUE_DEFERRED_CONFLICT_COUNT=/);
  assert.match(source,/VIBE2_QUEUE_DEFERRED_CONFLICTS=/);
});

test('Roblox investment score ranks eligible games and explicit owner hold blocks new assignment',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[
    {id:'low',gameId:'low',target:'roblox',department:'development',goal:'develop',portfolioValueScore:10},
    {id:'high',gameId:'high',target:'roblox',department:'development',goal:'develop',portfolioValueScore:80},
    {id:'held',gameId:'held',target:'roblox',department:'development',goal:'develop',portfolioValueScore:100,ownerDevelopmentHold:true}
  ]});
  const selection=selectVibeQueueBatch(queue,{maxConcurrentTasks:1,lane:'game-primary'});
  assert.deepEqual(selection.selected.map(task=>task.id),['high']);
  assert.ok(selection.blocked.some(row=>row.task.id==='held'&&row.reasons.includes('owner-development-hold')));
});


test('production retains one learning worker without allowing direct dispatch to consume four',()=>{
  for(const state of [{status:'queued'},{status:'running'},{status:'queued',assetProductionLane:true},{status:'queued',department:'system-supervision',type:'inspect',executionLane:'RECOVERY_FAST'},{status:'running',blocker:'candidate-awaiting-qa-and-deployment'}]){
    const queue=createVibeContinuousQueue({tasks:[
      {id:'game',gameId:'g',target:'roblox',department:'development',type:'implementation',goal:'repair',...state},
      ...Array.from({length:4},(_,i)=>({id:`practice-${i}`,gameId:`p-${i}`,target:'web',department:'learning',type:'research',goal:'practice',status:'queued',evidence:['learning-practice-only']}))
    ]});
    const first=reserveVibeTaskBatch(queue,{policy:{},lane:'learning-idle',maxConcurrentTasks:4});
    assert.equal(first.tasks.length,1);
    const next=reserveVibeTaskBatch(first.queue,{policy:{},lane:'learning-idle',maxConcurrentTasks:4});
    assert.equal(next.tasks.length,0);
  }
});


test('queue bounds repeated unresolved diagnoses while retaining verified learning and distinct causes',()=>{
  const marker=(prefix,payload)=>prefix+':'+encodeURIComponent(JSON.stringify(payload));
  const base={version:2,verificationStage:'WORKER_RESULT',state:'UNRESOLVED',causalRepairVerified:false,independentConfirmation:false,responsibleSystemVerified:false,rootCauseVerified:false,learningEligible:false,actionFiringAllowed:false,phase2AuthorityEligible:false,predictedResponsibleSystem:'GAME_INPUT'};
  const unresolved=Array.from({length:20},(_,i)=>marker('neural-root-cause',{...base,sampleId:'sample-'+i}));
  const verified=Array.from({length:3},(_,i)=>marker('neural-root-cause',{...base,sampleId:'verified-'+i,state:'ROOT_CAUSE_VERIFIED',rootCauseVerified:true}));
  const distinct=marker('neural-root-cause',{...base,sampleId:'other',predictedResponsibleSystem:'WORLD_GEOMETRY'});
  const atomic=Array.from({length:20},(_,i)=>marker('neural-atomic-transaction',{version:1,sampleId:'sample-'+i,feedback:'UNKNOWN',critic:'UNRESOLVED',rootCause:'UNRESOLVED',route:'REQUEST_EVIDENCE'}));
  const authoritative=['learning-knowledge-ids:kept','source-revision:kept','roblox-verification-run:123','neural-root-cause:invalid'];
  const q=createVibeContinuousQueue({tasks:[{id:'bounded-diagnosis',evidence:[...unresolved,...verified,distinct,...atomic,...authoritative]}]});
  const evidence=q.tasks[0].evidence;
  assert.deepEqual(evidence.filter(x=>unresolved.includes(x)),[unresolved[0],unresolved.at(-1)]);
  assert.deepEqual(evidence.filter(x=>atomic.includes(x)),[atomic[0],atomic.at(-1)]);
  for(const item of [...verified,distinct,...authoritative])assert.ok(evidence.includes(item));
  assert.deepEqual(createVibeContinuousQueue(q).tasks[0].evidence,evidence);
});


test('runtime evidence candidate survives queue normalization and worker lease recovery',()=>{
  const pending={taskId:'probe',gameId:'demo',target:'roblox',candidateBranch:'vibe2/candidate/probe',candidateSha:'a'.repeat(40),evidenceOnly:true};
  const raw={id:'probe',gameId:'demo',target:'roblox',department:'development',type:'implementation',status:'running',blocker:'candidate-awaiting-runtime-evidence',lastOutcome:'FAN_IN_RUNTIME_EVIDENCE_REQUIRED',reservedAt:'2026-01-01T00:00:00Z',runtimeEvidenceCandidate:pending};
  const queue=createVibeContinuousQueue({tasks:[raw]});
  assert.deepEqual(queue.tasks[0].runtimeEvidenceCandidate,pending);
  const restored=createVibeContinuousQueue(JSON.parse(JSON.stringify(queue)));
  assert.deepEqual(restored.tasks[0].runtimeEvidenceCandidate,pending);
  assert.equal(recoverStaleRunningReservations(restored,{nowMs:Date.parse('2026-09-30T00:00:00Z')}).recovered,0);
  const legacy={...raw,runtimeEvidenceCandidate:undefined,evidence:['fan-in-runtime-evidence-only:REQUIRED',pending.candidateBranch,'candidate-sha:'+pending.candidateSha]};
  assert.deepEqual(createVibeContinuousQueue({tasks:[legacy]}).tasks[0].runtimeEvidenceCandidate,pending);
  legacy.evidence=['candidate-sha:'+pending.candidateSha,pending.candidateBranch];
  assert.equal(createVibeContinuousQueue({tasks:[legacy]}).tasks[0].runtimeEvidenceCandidate,null);
  assert.equal(createVibeContinuousQueue({tasks:[{...raw,runtimeEvidenceCandidate:{...pending,gameId:'wrong'}}]}).tasks[0].runtimeEvidenceCandidate,null);
  for(const passed of [true,false]){
    const result={...pending,runId:'42',validationMode:'STATIC',staticVerified:passed,verified:true,blockedReasons:passed?[]:['compile-failed']};
    const normalized=createVibeContinuousQueue({tasks:[{...raw,runtimeEvidenceCandidate:result}]}).tasks[0].runtimeEvidenceCandidate;
    assert.equal(normalized.staticVerified,passed);
    assert.equal(normalized.validationMode,'STATIC');
    assert.equal(normalized.verified,false);
    assert.deepEqual(normalized.blockedReasons,result.blockedReasons);
    const roundTrip=createVibeContinuousQueue(JSON.parse(JSON.stringify({tasks:[{...raw,runtimeEvidenceCandidate:normalized}]})));
    assert.deepEqual(roundTrip.tasks[0].runtimeEvidenceCandidate,normalized);
  }
});

test('owner direct scope protects single and batch reservations while other games continue and handoff resumes',()=>{
  const policy={ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['owner-game']}}};
  const queue={maxConcurrentTasks:1,tasks:[
    {id:'owner',gameId:'owner-game',target:'roblox',department:'development',type:'implementation',goal:'continue owner source',status:'queued',sourceRoot:'roblox-games/owner-game'},
    {id:'other',gameId:'other-game',target:'roblox',department:'development',type:'implementation',goal:'continue other source',status:'queued',sourceRoot:'roblox-games/other-game'}
  ]};
  const one=reserveNextVibeTask(queue,{maxConcurrentTasks:1,policy});
  const batch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:1,policy});
  assert.equal(one.task.id,'other');assert.deepEqual(batch.tasks.map(t=>t.id),['other']);
  assert.equal(batch.queue.tasks.find(t=>t.id==='owner').status,'queued');
  const resumed=reserveNextVibeTask({...queue,tasks:queue.tasks.slice(0,1)},{policy:{}});
  assert.equal(resumed.task.id,'owner');
  const running=synchronizeOwnerDevelopmentHolds({tasks:[{...queue.tasks[0],status:'running',reservationId:'existing'}]},policy);
  assert.equal(running.tasks[0].status,'running');assert.equal(running.tasks[0].reservationId,'existing');
});

test('reservation policy follows the main executable checkout rather than stale control cwd',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-stale-control-'));
  const previous=process.cwd();
  try{
    fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['stale-only']}}}));
    const canonical=JSON.parse(fs.readFileSync(new URL('../company-learning/platform-release-roadmap.json',import.meta.url),'utf8'));
    const held=canonical.ownerCanonicalRules?.ownerExclusiveDevelopment?.gameIds||[];
    const queue={tasks:[...held.map(gameId=>({id:gameId,gameId,target:'roblox',department:'development',type:'implementation',goal:'owner work',status:'queued'})),{id:'fresh',gameId:'stale-only',target:'roblox',department:'development',type:'implementation',goal:'continue',status:'queued'}]};
    process.chdir(root);
    assert.equal(reserveNextVibeTask(queue,{maxConcurrentTasks:1}).task.id,'fresh');
    assert.deepEqual(reserveVibeTaskBatch(queue,{maxConcurrentTasks:1}).tasks.map(t=>t.id),['fresh']);
  }finally{process.chdir(previous);fs.rmSync(root,{recursive:true,force:true});}
});

// 자산 품질 우선: 오래된 64 입력·대기열·출시 수요와 파일 충돌을 함께 검증한다.
test('quality-first asset lane fixes 63 slots and prioritizes current Roblox consumers over bulk library work',()=>{
  const policy={assetProductionParallelContract:{parallelism:{assetDevelopmentLaneMax:63,internalAssetFocus:{enabled:true,exclusive:false},qualityFirstDevelopment:{qualityBeforeVolume:true}}}};
  const tasks=Array.from({length:70},(_,i)=>({id:'bulk-'+i,gameId:'horror-escape-room',target:'roblox',type:'implementation',goal:'library',assetProductionLane:true,ownerDirective:true,priority:'critical',status:'queued',sourceRoot:'assets/roblox/world-ghosts/motions',responsibleFiles:['assets/roblox/world-ghosts/motions/'+i+'.luau'],motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY'}}));
  for(let i=0;i<65;i++)tasks.push({id:'live-'+i,gameId:'live',target:'roblox',goal:'repair current asset',assetProductionLane:true,status:'queued',priority:'normal',releaseState:'release-confirmed',sourceRoot:'roblox-games/live',responsibleFiles:['roblox-games/live/object-'+i+'.luau']});
  const batch=reserveVibeTaskBatch({tasks,maxConcurrentTasks:256},{lane:'asset-development',maxConcurrentTasks:256,policy});
  assert.equal(batch.tasks.length,63);assert.equal(batch.workerCount,63);
  assert.ok(batch.tasks.every(task=>task.id.startsWith('live-')));
  assert.equal(reserveVibeTaskBatch(batch.queue,{lane:'asset-development',maxConcurrentTasks:999,policy}).tasks.length,0);
  const drained={...batch.queue,tasks:batch.queue.tasks.map((task,i)=>task.id===batch.tasks[0].id?{...task,status:'verified'}:task)};
  // 62개가 실행 중이므로 슬롯 상한 63개 내에서 한 자리만 다시 예약한다.
  const refill=reserveVibeTaskBatch(drained,{lane:'asset-development',maxConcurrentTasks:63,policy});
  assert.equal(refill.tasks.length,1);assert.ok(refill.tasks[0].id.startsWith('live-'));
  const overfull={...batch.queue,tasks:[...batch.queue.tasks,{...tasks[0],id:'legacy-running',status:'running'}]};
  const held=reserveVibeTaskBatch(overfull,{lane:'asset-development',policy});
  assert.equal(held.tasks.length,0);assert.equal(held.queue.tasks.filter(t=>t.status==='running').length,64);
});

test('Unity Web receives sixteen distinct-game priority slots without a seventeenth-game cap; Android stays held',()=>{
  const policy={
    directNativeDualPlatformDevelopment:{ownerActiveDevelopmentScope20261009:{status:'ACTIVE',activeTargets:['ROBLOX','UNITY_WEB']}},
    developmentSpeedExecution:{webGameFlow:{enabled:true,targetConcurrentGames:16}}
  };
  const web=Array.from({length:18},(_,i)=>({
    id:'unity-web-'+i,gameId:'unity-web-'+i,target:'unity',
    evidence:['unity-web-first-stage'],sourceRoot:'unity-games/unity-web-'+i,
    responsibleFiles:['unity-games/unity-web-'+i+'/Assets/Scripts/GameCore.cs'],
    department:'development',type:'implementation',goal:'independent WebGL development',status:'queued'
  }));
  const android={id:'android-held',gameId:'android-held',target:'unity',
    sourceRoot:'unity-games/android-held',responsibleFiles:['unity-games/android-held/Assets/Scripts/GameCore.cs'],
    department:'development',type:'implementation',goal:'Android app only',status:'queued'};
  const roblox={id:'roblox-live',gameId:'roblox-live',target:'roblox',
    sourceRoot:'roblox-games/roblox-live',responsibleFiles:['roblox-games/roblox-live/server/Game.server.luau'],
    department:'development',type:'implementation',goal:'Roblox development',status:'queued'};
  const result=reserveVibeTaskBatch({maxConcurrentTasks:25,tasks:[...web,android,roblox]},{
    policy,maxConcurrentTasks:25,lane:'game-primary',
    reservation:{id:'independent-two-platforms',runId:'local',reservedAt:new Date().toISOString()}
  });
  assert.equal(new Set(result.tasks.filter(t=>t.target==='unity').map(t=>t.gameId)).size,18);
  assert.equal(result.selection.webGameFlow.target,16);
  assert.equal(result.selection.webGameFlow.shortfall,0);
  assert.equal(result.queue.tasks.find(t=>t.id==='android-held').ownerDevelopmentHold,true);
  assert.equal(result.queue.tasks.find(t=>t.id==='android-held').status,'queued');
  assert.ok(result.tasks.some(t=>t.id==='roblox-live'));
});

test('owner scope resumes general Web and Roblox while keeping Unity held',()=>{
  const canonicalPolicy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  // 플랫폼 예약 계약을 독립 검증한다. 운영 중인 게임 집중 정책은 수정하지 않는다.
  const policy=structuredClone(canonicalPolicy);
  policy.developmentLifecycleMachine.focusedDevelopmentCaretakers.enabled=false;
  const scope=policy.ownerActiveDevelopmentScope20261009;
  assert.deepEqual(scope.activeTargets,['ROBLOX','WEB']);
  assert.equal(scope.unityAndroidDevelopmentAllowed,false);
  const task=(id,target,unityWeb=false,file='Assets/Scripts/GameCore.cs')=>({
    id,gameId:id,target,goal:'repair actual gameplay source',type:'implementation',department:'development',
    releaseState:'development-confirmed',status:'queued',priority:'high',
    unityWebDevelopment:unityWeb,evidence:unityWeb?['unity-web-first-stage']:[],
    sourceRoot:target==='unity'?'unity-games/'+id:target+'-games/'+id,
    responsibleFiles:[target==='unity'?'unity-games/'+id+'/'+file:target+'-games/'+id+'/'+file]
  });
  const items=[
    task('qa-active-unity-web','unity',true),
    task('qa-active-roblox','roblox'),
    task('qa-held-unity-android','unity'),
    task('qa-held-legacy-web','web')
  ];
  // 현재 운영 정책에서는 마레 외 fixture가 실제로 예약되지 않아야 한다.
  const current=reserveVibeTaskBatch(createVibeContinuousQueue({tasks:items,maxConcurrentTasks:8}),{
    lane:'game-primary',maxConcurrentTasks:8,policy:canonicalPolicy
  });
  assert.equal(current.tasks.length,0);
  assert.ok(current.queue.tasks.every(row=>row.ownerDevelopmentHold&&row.status==='cancelled'));
  const batch=reserveVibeTaskBatch(createVibeContinuousQueue({tasks:items,maxConcurrentTasks:8}),{
    lane:'game-primary',maxConcurrentTasks:8,policy,
    reservation:{id:'qa-current:1',runId:'qa-current',runAttempt:1,reservedAt:'2026-10-11T00:00:00Z'}
  });
  assert.deepEqual(new Set(batch.tasks.map(row=>row.id)),new Set(['qa-active-roblox','qa-held-legacy-web']));
  for(const id of ['qa-active-unity-web','qa-held-unity-android']){
    const row=batch.queue.tasks.find(t=>t.id===id);
    assert.equal(row.status,'queued');
    assert.equal(row.ownerDevelopmentHold,true);
  }
  const restoredWeb=batch.queue.tasks.find(t=>t.id==='qa-held-legacy-web');
  assert.equal(restoredWeb.status,'running');
  assert.equal(restoredWeb.ownerDevelopmentHold,false);
  const unity=batch.queue.tasks.find(t=>t.id==='qa-active-roblox');
  assert.equal(unity.status,'running');
  assert.equal(unity.ownerDevelopmentHold,false);
  assert.equal(verifyVibeWorkerSynchronization(batch.queue,{
    taskId:unity.id,reservationId:'qa-current:1',reservationRunId:'qa-current',
    reservationRunAttempt:1,reservedAt:'2026-10-11T00:00:00Z'
  }).pass,true);

  const sameGame=[
    task('qa-web-code-a','roblox',false,'Assets/Scripts/GameCore.cs'),
    task('qa-web-code-b','roblox',false,'Assets/Scripts/RuntimeBootstrap.cs'),
    task('qa-web-code-overlap','roblox',false,'Assets/Scripts/GameCore.cs')
  ].map(row=>({...row,gameId:'qa-same-game',sourceRoot:'roblox-games/qa-same-game',
    responsibleFiles:['roblox-games/qa-same-game/'+row.responsibleFiles[0].split('/').slice(-2).join('/')]}));
  const distinct=reserveVibeTaskBatch(createVibeContinuousQueue({tasks:sameGame,maxConcurrentTasks:8}),{
    lane:'game-primary',maxConcurrentTasks:8,policy
  });
  assert.equal(distinct.tasks.length,2,'independent C# systems can run in parallel but exact file conflicts cannot');
  assert.equal(new Set(distinct.tasks.flatMap(row=>row.responsibleFiles)).size,2);
  assert.equal(distinct.queue.tasks.filter(row=>row.status==='queued').length,1);
});

test('owner active scope allows general Web but holds Unity Web and Android',()=>{
  const canonicalPolicy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  // 플랫폼 예약 계약을 독립 검증한다. 운영 중인 게임 집중 정책은 수정하지 않는다.
  const policy=structuredClone(canonicalPolicy);
  policy.developmentLifecycleMachine.focusedDevelopmentCaretakers.enabled=false;
  assert.equal(policy.ownerActiveDevelopmentScope20261009.status,'ACTIVE');
  const make=(gameId,target,evidence=[])=>({
    id:gameId,gameId,target,goal:'verified source development',type:'implementation',
    department:'development',status:'queued',sourceRoot:`${target}-games/${gameId}`,
    responsibleFiles:[`${gameId}.js`],evidence
  });
  const queue=createVibeContinuousQueue({maxConcurrentTasks:8,tasks:[
    make('legacy-web','web'),make('held-android','unity'),
    make('native-web','unity',['unity-web-first-stage']),make('native-roblox','roblox')
  ]});
  const result=reserveVibeTaskBatch(queue,{maxConcurrentTasks:8,policy});
  assert.deepEqual(new Set(result.tasks.map(item=>item.id)),new Set(['native-roblox','legacy-web']));
  assert.equal(result.queue.tasks.find(item=>item.id==='legacy-web').ownerDevelopmentHold,false);
  assert.equal(result.queue.tasks.find(item=>item.id==='held-android').ownerDevelopmentHold,true);
});


test('large mixed-platform queue reserves Unity Web without repeated full-candidate priority scans',()=>{
  const tasks=Array.from({length:900},(_,index)=>{
    const platform=index%3===0?'unity':index%3===1?'roblox':'web';
    const gameId='bulk-'+String(index).padStart(4,'0');
    const unityWeb=platform==='unity';
    return {
      id:gameId,gameId,target:platform,department:'development',type:'implementation',
      goal:'game-specific native source build-up',status:'queued',priority:index===600?'critical':'normal',
      releaseState:'development-confirmed',sourceRoot:(unityWeb?'unity-games':platform+'-games')+'/'+gameId,
      responsibleFiles:[(unityWeb?'unity-games':platform+'-games')+'/'+gameId+'/Assets/Scripts/GameCore.cs'],
      evidence:unityWeb?['unity-web-first-stage']:[],unityWebDevelopment:unityWeb
    };
  });
  // 대규모 예약 알고리즘 테스트: 허용된 Unity Web/Roblox 상태를 명시한 격리 fixture.
  // 실제 현행 오너 보류 정책은 변경하지 않는다.
  const policy={ownerActiveDevelopmentScope20261009:{status:'ACTIVE',activeTargets:['ROBLOX','UNITY_WEB']}};
  const first=reserveVibeTaskBatch(createVibeContinuousQueue({maxConcurrentTasks:256,tasks}),{
    maxConcurrentTasks:128,lane:'game-primary',policy
  });
  assert.equal(first.tasks.length,128);
  assert.ok(first.tasks.some(task=>task.unityWebDevelopment===true));
  assert.ok(first.tasks.some(task=>task.target==='roblox'));
  assert.equal(first.tasks.some(task=>task.target==='web'),false,'owner-held legacy Web must not preempt Unity Web');
  assert.ok(first.tasks.some(task=>task.id==='bulk-0600'),'critical Unity Web candidate must keep priority');
  const uniqueIds=new Set(first.tasks.map(task=>task.id));
  assert.equal(uniqueIds.size,first.tasks.length);
  const source=fs.readFileSync('assets/vibe-continuous-queue.js','utf8');
  assert.match(source,/const tierBuckets=new Map\(\)/);
  assert.doesNotMatch(source,/pending\.filter\(row=>assetDemandRank/);
});

test('Unity Web distinct-game floor and independent same-game file safety survive priority index optimization',()=>{
  const records=[];
  for(let i=0;i<36;i++){
    const id='unity-flow-'+i;
    records.push({
      id,gameId:id,target:'unity',department:'development',type:'implementation',
      goal:'Unity Web native 3D game',releaseState:'development-confirmed',
      status:'queued',priority:'normal',sourceRoot:'unity-games/'+id,
      responsibleFiles:['unity-games/'+id+'/Assets/Scripts/GameCore.cs'],
      evidence:['unity-web-first-stage']
    });
  }
  const result=selectVibeQueueBatch(createVibeContinuousQueue({tasks:records,maxConcurrentTasks:128}),{
    maxConcurrentTasks:18,lane:'game-primary',webGameFlowTarget:16
  });
  assert.equal(result.selected.length,18);
  assert.ok(result.webGameFlow.activeGameIds.length>=16,'all sixteen distinct Unity Web slots must be satisfied');
  assert.equal(new Set(result.selected.map(row=>row.gameId)).size,18);
  assert.equal(result.webGameFlow.shortfall,0);
});

test('Roblox-only asset production holds Unity, web, and mislabeled Unity source work in the existing asset lane',()=>{
  const canonicalPolicy=JSON.parse(fs.readFileSync(new URL('../company-learning/platform-release-roadmap.json',import.meta.url),'utf8'));
  // 플랫폼 예약 계약을 독립 검증한다. 운영 중인 게임 집중 정책은 수정하지 않는다.
  const policy=structuredClone(canonicalPolicy);
  policy.developmentLifecycleMachine.focusedDevelopmentCaretakers.enabled=false;
  assert.deepEqual(policy.assetProductionParallelContract.activeProductionTargets,['ROBLOX']);
  const task=(id,target,sourceRoot)=>({id,gameId:'asset-focus',target,sourceRoot,responsibleFiles:[sourceRoot+'/model'],assetProductionLane:true,department:'graphics',type:'implementation',goal:'repair current asset',status:'queued'});
  const tasks=[task('roblox','roblox','assets/roblox/fixture'),task('unity','unity','assets/unity/fixture'),task('web','web','assets/web/fixture'),task('mislabeled','roblox','assets/unity/fixture'),task('shared-without-consumer','shared','assets/shared/fixture')];
  const result=reserveVibeTaskBatch({tasks,maxConcurrentTasks:63},{lane:'asset-development',policy});
  assert.deepEqual(result.tasks.map(row=>row.id),['roblox']);
  assert.ok(result.queue.tasks.filter(row=>row.id!=='roblox').every(row=>row.ownerDevelopmentHold));
});

// 저장 회귀: 작업 원문·재시도·의존성·검증/학습 근거는 직렬화 경계에서 변경하지 않는다.
function queueStorageFixture(t, tasks) {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-queue-storage-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const file=path.join(root,'.vibe2/queue.json');
  fs.mkdirSync(path.dirname(file),{recursive:true});
  const queue={version:5,mode:'hierarchical-dag-sharded-work-stealing-queue',maxConcurrentTasks:4,unknownMetadata:{preserve:true},tasks};
  fs.writeFileSync(file,JSON.stringify(queue)+'\n');
  return{root,file,queue};
}

test('storage keeps every raw field and order across active/history split, replay and reopen',t=>{
  const {file,queue}=queueStorageFixture(t,[
    {id:'done',status:'verified',evidence:['independent-qa:PASS'],retries:5,unknown:{nested:[1,null,'한글']}},
    {id:'active',status:'queued',dependencies:['done'],retries:7,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,neuronResults:[{variant:2,evidence:['result']}],reservationId:'reservation:1'},
    {id:'failure',status:'failed',retries:3,evidence:['failure-evidence']},
    {id:'cancelled',status:'cancelled',evidence:['owner-reason']}
  ]);
  const result=packVibeQueueStorage(file);
  assert.equal(result.active,2);assert.equal(result.history,2);
  const stored=fs.readFileSync(file,'utf8');
  assert.deepEqual(readVibeQueueStorage(file),queue);
  assert.throws(()=>createVibeContinuousQueue(JSON.parse(stored)),/RESTORE_REQUIRED/);
  packVibeQueueStorage(file);assert.equal(fs.readFileSync(file,'utf8'),stored);
  unpackVibeQueueStorage(file);assert.deepEqual(JSON.parse(fs.readFileSync(file)),queue);
  const history=fs.readdirSync(path.join(path.dirname(file),'queue/history'));
  queue.tasks[0].status='queued';queue.tasks[0].retries++;
  fs.writeFileSync(file,JSON.stringify(queue));packVibeQueueStorage(file);
  assert.deepEqual(readVibeQueueStorage(file),queue);
  assert.deepEqual(fs.readdirSync(path.join(path.dirname(file),'queue/history')),history);
});

test('storage handles an individual task beyond 100 MiB and UTF-8 split boundaries without truncation',t=>{
  const payload='가'.repeat(Math.ceil(101*1024*1024/3));
  const {file,queue}=queueStorageFixture(t,[{id:'oversized',status:'running',evidence:[payload],retries:19,neuronResults:[{variant:1,qa:{pass:true}}]}]);
  assert.ok(fs.statSync(file).size>100*1024*1024);
  const output=execFileSync(process.execPath,[path.resolve('tools/vibe2-queue-control.mjs'),'storage-migrate','--queue='+file],{encoding:'utf8',env:{...process.env,GITHUB_REPOSITORY:'',GH_TOKEN:'',GITHUB_RUN_ID:''}});
  assert.match(output,/CANONICAL_PLANNER_IMMEDIATE_MIGRATION/);
  const result=JSON.parse(output.split('VIBE2_QUEUE_STORAGE=storage-migrate:')[1]);
  assert.ok(result.indexBytes<1024*1024);assert.ok(result.maxPartBytes<=8*1024*1024);
  assert.deepEqual(readVibeQueueStorage(file),queue);
  assert.doesNotThrow(()=>assertVibeQueueBlobSize(100*1024*1024));
  assert.throws(()=>assertVibeQueueBlobSize(100*1024*1024+1),/BLOB_LIMIT_BLOCKED/);
});

test('missing, corrupt or mutated index fails closed and cannot replace the stored queue',t=>{
  const {file}=queueStorageFixture(t,[{id:'a',status:'queued',goal:'original'}]);
  packVibeQueueStorage(file);
  const original=fs.readFileSync(file,'utf8'),index=JSON.parse(original);
  const part=path.join(path.dirname(file),'queue/active',index.queueStorage.entries[0].parts[0].sha256+'.part');
  const data=fs.readFileSync(part);fs.unlinkSync(part);
  assert.throws(()=>unpackVibeQueueStorage(file));assert.equal(fs.readFileSync(file,'utf8'),original);
  fs.writeFileSync(part,'broken');assert.throws(()=>packVibeQueueStorage(file),/CORRUPT/);
  fs.writeFileSync(part,data);
  index.tasks[0].status='verified';fs.writeFileSync(file,JSON.stringify(index));
  assert.throws(()=>unpackVibeQueueStorage(file),/SUMMARY_MUTATED/);
  fs.writeFileSync(file,original);assert.equal(readVibeQueueStorage(file).tasks[0].status,'queued');
});

test('storage rejects duplicate IDs before replacing any queue data',t=>{
  const {file}=queueStorageFixture(t,[{id:'same',status:'queued'},{id:'same',status:'verified'}]);
  const before=fs.readFileSync(file);
  assert.throws(()=>packVibeQueueStorage(file),/DUPLICATE/);
  assert.deepEqual(fs.readFileSync(file),before);
});

test('restored verified dependencies unlock the same work and exact reservation resumes',t=>{
  const tasks=[{id:'done',status:'verified'},{id:'next',status:'queued',dependencies:['done'],department:'development',target:'roblox',gameId:'g',goal:'build',responsibleFiles:['server/Main.luau'],retries:8}];
  const {file,queue}=queueStorageFixture(t,tasks);
  const reservation={id:'resume:1',runId:'1234',runAttempt:2,reservedAt:'2026-10-12T02:00:00Z'};
  const before=reserveVibeTaskBatch(queue,{maxConcurrentTasks:4,reservation});
  packVibeQueueStorage(file);
  const after=reserveVibeTaskBatch(readVibeQueueStorage(file),{maxConcurrentTasks:4,reservation});
  assert.deepEqual(after,before);assert.equal(after.tasks[0].id,'next');
  fs.writeFileSync(file,JSON.stringify(after.queue));packVibeQueueStorage(file);
  const sync=verifyVibeWorkerSynchronization(readVibeQueueStorage(file),{taskId:'next',reservationId:reservation.id,reservationRunId:reservation.runId,reservationRunAttempt:reservation.runAttempt,reservedAt:reservation.reservedAt});
  assert.equal(sync.pass,true);
});

test('normal Git push rejects stale queue, semantic retry preserves both updates and independent learning/provenance',t=>{
  const {root,file}=queueStorageFixture(t,[{id:'base',status:'verified',evidence:['qa:PASS']}]);
  const git=(cwd,...args)=>execFileSync('git',['-c','user.name=queue-test','-c','user.email=queue-test@example.invalid',...args],{cwd,encoding:'utf8',stdio:['ignore','pipe','pipe']});
  const bare=path.join(root,'remote.git'),a=path.join(root,'a'),b=path.join(root,'b');
  git(root,'init','--bare',bare);git(root,'init',a);
  fs.cpSync(path.dirname(file),path.join(a,'.vibe2'),{recursive:true});
  const af=path.join(a,'.vibe2/queue.json');packVibeQueueStorage(af);
  fs.writeFileSync(path.join(a,'.vibe2/external-ai-distilled-knowledge.json'),'[{"id":"verified-knowledge","qa":"independent"}]\n');
  git(a,'add','.vibe2');git(a,'commit','-m','baseline');git(a,'branch','-M','vibe2-unreal-core');git(a,'remote','add','origin',bare);git(a,'push','origin','HEAD:vibe2-unreal-core');
  git(root,'clone','--branch','vibe2-unreal-core',bare,b);
  const update=(cwd,id)=>{
    const qf=path.join(cwd,'.vibe2/queue.json'),q=unpackVibeQueueStorage(qf).queue;
    q.tasks.push({id,status:'queued',dependencies:['base'],retries:4,evidence:['keep:'+id]});
    fs.writeFileSync(qf,JSON.stringify(q));packVibeQueueStorage(qf);
    git(cwd,'add','-A','.vibe2/queue.json','.vibe2/queue');git(cwd,'commit','-m',id);
  };
  update(a,'a');fs.writeFileSync(path.join(a,'.vibe2/merged-pr-provenance-ledger.json'),'{"traces":[{"pr":7701}]}\n');git(a,'add','.vibe2/merged-pr-provenance-ledger.json');git(a,'commit','-m','independent-provenance');git(a,'push','origin','HEAD:vibe2-unreal-core');
  update(b,'b');assert.throws(()=>git(b,'push','origin','HEAD:vibe2-unreal-core'));
  git(b,'fetch','origin','vibe2-unreal-core');git(b,'reset','--hard','origin/vibe2-unreal-core');update(b,'b');git(b,'push','origin','HEAD:vibe2-unreal-core');
  const c=path.join(root,'resume');git(root,'clone','--branch','vibe2-unreal-core',bare,c);
  assert.deepEqual(readVibeQueueStorage(path.join(c,'.vibe2/queue.json')).tasks.map(row=>row.id),['base','a','b']);
  assert.equal(fs.readFileSync(path.join(c,'.vibe2/external-ai-distilled-knowledge.json'),'utf8'),'[{"id":"verified-knowledge","qa":"independent"}]\n');
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(c,'.vibe2/merged-pr-provenance-ledger.json'))),{traces:[{pr:7701}]});
});

test('canonical migration starts without Actions identity and supports subsequent resume and checkpoints',t=>{
  const {root,file,queue}=queueStorageFixture(t,[
    {id:'done',status:'verified',evidence:['qa:PASS'],retries:2},
    {id:'active',status:'queued',dependencies:['done'],retries:7,unknown:{preserve:true}}
  ]);
  const env={...process.env,GITHUB_REPOSITORY:'',GH_TOKEN:'',GITHUB_RUN_ID:''};
  const tool=path.resolve('tools/vibe2-queue-control.mjs');
  const run=command=>execFileSync(process.execPath,[tool,command,'--queue='+file],{cwd:root,env,encoding:'utf8'});
  assert.match(run('storage-migrate'),/CANONICAL_PLANNER_IMMEDIATE_MIGRATION/);
  assert.deepEqual(readVibeQueueStorage(file),queue);
  assert.match(run('storage-unpack'),/"restored":true/);
  assert.deepEqual(JSON.parse(fs.readFileSync(file)),queue);
  queue.tasks[1].retries++;
  fs.writeFileSync(file,JSON.stringify(queue));
  assert.doesNotMatch(run('storage-pack'),/DEFERRED/);
  assert.deepEqual(readVibeQueueStorage(file),queue);
  assert.doesNotMatch(run('storage-migrate'),/DEFERRED/);
  assert.deepEqual(readVibeQueueStorage(file),queue);
});

test('every canonical queue writer stages storage parts, restores before execution, and preserves provenance isolation',()=>{
  const root='.github/workflows';
  const writers=fs.readdirSync(root).filter(name=>name.endsWith('.yml')).map(name=>({name,source:fs.readFileSync(path.join(root,name),'utf8')})).filter(row=>/git(?: -C [^\n]+?)? add \.vibe2\/queue\.json/.test(row.source));
  assert.ok(writers.length>=10);
  for(const {name,source} of writers){
    const lines=source.split('\n');
    lines.forEach((line,index)=>{
      if(!/git(?: -C [^\n]+?)? add \.vibe2\/queue\.json/.test(line))return;
      assert.match(lines.slice(Math.max(0,index-3),index).join('\n'),/storage-pack/,name+' must serialize before staging');
      assert.match(lines[index-1],/add -A -- \.vibe2\/queue/,name+' must commit every part with the index');
      assert.match(lines.slice(index+1,index+4).join('\n'),/storage-unpack/,name+' must restore the live worktree');
    });
  }
  const runner=fs.readFileSync(root+'/vibe2-24h-runner.yml','utf8');
  assert.ok(runner.indexOf('VIBE2_VERIFIED_ADVISORY_CHECKPOINT=PUSHED')<runner.indexOf('storage-migrate'));
  const provenance=fs.readFileSync(root+'/vibe2-merged-pr-provenance.yml','utf8');
  assert.doesNotMatch(provenance,/storage-pack|\.vibe2\/queue\//);
});

test('24H lossless queue checkpoint follows accepted advisory learning and precedes auxiliary production',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
  const advisory=workflow.indexOf('VIBE2_VERIFIED_ADVISORY_CHECKPOINT=PUSHED');
  const migrate=workflow.indexOf('node /tmp/vibe2-main/tools/vibe2-queue-control.mjs storage-migrate');
  const checkpoint=workflow.indexOf('VIBE2_QUEUE_STORAGE_EARLY_CHECKPOINT=PUSHED');
  const auxiliary=workflow.indexOf('node --check /tmp/vibe2-main/tools/vibe2-web-experience-ingest.mjs');
  assert.ok(advisory>=0 && migrate>advisory && checkpoint>migrate && auxiliary>checkpoint);
  const saving=workflow.slice(migrate,auxiliary);
  assert.match(saving,/storage-pack --queue=\.vibe2\/queue\.json/);
  assert.match(saving,/git add -A -- \.vibe2\/queue\n\s*git add \.vibe2\/queue\.json\n\s*node .*storage-unpack/);
  assert.match(saving,/if git push origin HEAD:vibe2-unreal-core; then/);
  assert.match(saving,/VIBE2_QUEUE_STORAGE_EARLY_CHECKPOINT=STALE_CONTROL_REF_RETRY[\s\S]*?continue/);
  assert.match(saving,/VIBE2_QUEUE_TASKS_REMOVED=0/);
  assert.equal((workflow.match(/storage-migrate/g)||[]).length,1);
});

test('owner scoped direct coding takes precedence and resumes existing Vibe after verified F0-F9/publish handoff',()=>{
  const policy={
    ownerCanonicalRules:{ownerExclusiveDevelopment:{
      status:'ACTIVE',gameIds:['owner-game','unrelated-owner'],
      handoff:{automaticResumeAfterVerifiedOwnerWork:true,
        resumeRoute:'.github/workflows/vibe2-24h-runner.yml'}
    }},
    developmentLifecycleMachine:{verifiedF0F9PublicationLoop:{developmentGamePublicationAllowed:false}},
    ownerActiveDevelopmentScope20261009:{status:'ACTIVE',activeTargets:['ROBLOX','WEB']}
  };
  const items=['owner-game','unrelated-owner','autonomous'].map(id=>({
    id:'work-'+id,gameId:id,target:'web',goal:'continue approved source',
    status:'queued',department:'development',type:'implementation',responsibleFiles:['web-games/'+id+'/index.html']
  }));
  const original=createVibeContinuousQueue({tasks:items});
  const held=synchronizeOwnerDevelopmentHolds(original,policy);
  assert.equal(held.tasks[0].ownerDevelopmentHold,true);
  assert.equal(held.tasks[1].ownerDevelopmentHold,true);
  assert.equal(held.tasks[2].ownerDevelopmentHold,false,'other games do not pause');
  const missing=completeOwnerExclusiveGameScope({queueInput:original,policy,gameId:'owner-game'});
  assert.equal(missing.released,false);
  assert.equal(missing.status,'OWNER_WORK_EVIDENCE_OR_PUBLICATION_NOT_VERIFIED');
  assert.deepEqual(missing.policy.ownerCanonicalRules.ownerExclusiveDevelopment.gameIds,
    ['owner-game','unrelated-owner']);
  const sha='a'.repeat(40);
  const candidate={
    target:'WEB',releaseState:'development-confirmed',sourceSha:sha,f9VerifiedSourceSha:sha,
    checks:{sourceIntegrityPassed:true,f0ToF9Verified:true,policyPassed:true,securityPassed:true,
      staticQaRunId:101,buildRunId:102,f9RuntimeRunId:103,securityRunId:104},
    publication:{status:'DEVELOPMENT_PUBLICATION_SKIPPED'}
  };
  const ready=completeOwnerExclusiveGameScope({queueInput:original,policy,gameId:'owner-game',completion:candidate});
  assert.equal(ready.released,true);
  assert.equal(ready.status,'OWNER_VERIFIED_HANDOFF_READY');
  assert.deepEqual(ready.policy.ownerCanonicalRules.ownerExclusiveDevelopment.gameIds,['unrelated-owner']);
  assert.equal(ready.queue.tasks[0].ownerDevelopmentHold,false);
  assert.equal(ready.queue.tasks[1].ownerDevelopmentHold,true);
  assert.equal(ready.queue.tasks[2].ownerDevelopmentHold,false);
  assert.deepEqual(ready.newlyUnheldTaskIds,['work-owner-game']);
  assert.equal(ready.schedulerWorkflow,'.github/workflows/vibe2-24h-runner.yml');
  assert.equal(ready.handoffRequiresPersistedPolicyAndQueue,true);
  assert.equal(ready.nextEvolutionCycleRequired,true);
  assert.equal(ready.sourceOrSaveChanged,false);
  assert.equal(ready.publicationClaimed,false);
  const failed=completeOwnerExclusiveGameScope({queueInput:original,policy,gameId:'owner-game',
    completion:{...candidate,f9VerifiedSourceSha:'b'.repeat(40)}});
  assert.equal(failed.released,false,'F9 mismatch must not auto-release');
  const explicit=completeOwnerExclusiveGameScope({
    queueInput:original,policy,gameId:'owner-game',ownerExplicitRelease:true,
    completion:{target:'WEB'}
  });
  assert.equal(explicit.released,true);
  assert.equal(explicit.completionVerified,false);
  assert.equal(explicit.checkpointAction,'RESUME_CAUSAL_REPAIR_WITH_UNVERIFIED_OWNER_WORK');
  assert.equal(explicit.finalPublicationAndFanInStillAuthoritative,true);
  const stale=completeOwnerExclusiveGameScope({queueInput:original,policy,gameId:'unlisted',completion:candidate});
  assert.equal(stale.released,false);
  assert.equal(stale.status,'GAME_NOT_IN_OWNER_EXCLUSIVE_SCOPE');
  const ownerPublishPolicy={
    ...policy,
    roblox:{deploymentControl:{ownerDirectCanonicalPublishException:{
      enabled:true,gameIds:['owner-game'],
      trigger:'EXPLICIT_OWNER_DIRECT_PUBLISH_INSTRUCTION',
      f9RequiredForOwnerDirectPublish:false,canonicalPrivateTargetOnly:true
    }}},
    ownerCanonicalRules:{ownerExclusiveDevelopment:{
      ...policy.ownerCanonicalRules.ownerExclusiveDevelopment,
      implementationScope:{publicationTarget:{placeId:'98222620265768'}}
    }}
  };
  const directPublish={
    target:'ROBLOX',sourceSha:sha,mainSourceSha:sha,
    releaseState:'development-confirmed',f9VerifiedSourceSha:'',
    checks:{
      sourceIntegrityPassed:true,exactMainSourceRevision:true,
      staticSourceGuardPassed:true,buildPassed:true,securityPassed:true,
      staticQaRunId:42,buildRunId:43,securityRunId:44
    },
    publication:{status:'EXACT_REVISION_PUBLISHED',sourceSha:sha,
      runId:45,targetId:'98222620265768'}
  };
  const privateOwner=completeOwnerExclusiveGameScope({
    queueInput:original,policy:ownerPublishPolicy,gameId:'owner-game',completion:directPublish
  });
  assert.equal(privateOwner.released,true);
  assert.equal(privateOwner.status,'OWNER_DIRECT_PUBLISH_HANDOFF_READY_F0_F9_PENDING');
  assert.equal(privateOwner.checkpointAction,'RESUME_EXISTING_F0_F9_AFTER_OWNER_DIRECT_PUBLISH');
  assert.equal(privateOwner.finalPublicationAndFanInStillAuthoritative,true);
  const wrongPlace=completeOwnerExclusiveGameScope({
    queueInput:original,policy:ownerPublishPolicy,gameId:'owner-game',
    completion:{...directPublish,publication:{...directPublish.publication,targetId:'999'}}
  });
  assert.equal(wrongPlace.released,false,'private owner place identity cannot change');
  const wrongMain=completeOwnerExclusiveGameScope({
    queueInput:original,policy:ownerPublishPolicy,gameId:'owner-game',
    completion:{...directPublish,mainSourceSha:'b'.repeat(40)}
  });
  assert.equal(wrongMain.released,false,'owner direct publish must come from exact main');
  const leftoverTempArtifact=completeOwnerExclusiveGameScope({
    queueInput:original,policy:ownerPublishPolicy,gameId:'owner-game',
    completion:{...directPublish,temporaryPublishArtifactCreated:true}
  });
  assert.equal(leftoverTempArtifact.released,false,'temporary publish artifact must be cleaned');
  const releaseRequired={...candidate,releaseState:'release-confirmed'};
  assert.equal(completeOwnerExclusiveGameScope({queueInput:original,policy,gameId:'owner-game',
    completion:releaseRequired}).released,false,'released games need exact published revision');
  releaseRequired.publication={status:'EXACT_REVISION_PUBLISHED',sourceSha:sha,runId:105,targetId:106};
  assert.equal(completeOwnerExclusiveGameScope({queueInput:original,policy,gameId:'owner-game',
    completion:releaseRequired}).released,true);
});

test('canonical owner-exclusive scope policy retains assistant-only coding while enabling automatic verified return',()=>{
  const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const owner=policy.ownerCanonicalRules.ownerExclusiveDevelopment;
  assert.equal(owner.mode,'OWNER_EXCLUSIVE_DIRECT_DEVELOPMENT');
  assert.equal(owner.rules.ownerExplicitInstructionRequired,true);
  assert.equal(owner.rules.vibeGameSourceMutationForbidden,true);
  assert.equal(owner.rules.vibeQueueDevelopmentDispatchForbidden,true);
  assert.equal(owner.handoff.automaticResumeAfterVerifiedOwnerWork,true);
  assert.equal(owner.handoff.exactSourceAndGateEvidenceRequiredBeforeAutoRelease,true);
  assert.equal(owner.handoff.sourceAndSaveResetForbidden,true);
  assert.equal(owner.handoff.resumeRoute,'.github/workflows/vibe2-24h-runner.yml');
  assert.equal(policy.ownerCanonicalRules.rule1.terminalDoneStateForbidden,true);
  assert.deepEqual(owner.gameIds,[],'owner scope never activates globally by this policy change');
});

test('completed fan-in without worker artifacts requeues only exact unreviewed reservations',()=>{
  const base={gameId:'forest',target:'web',department:'development',type:'implementation',
    sourceRoot:'web-games/forest',goal:'preserve gameplay and continue development',
    status:'running',blocker:'slot-released-awaiting-fan-in',
    reservationId:'100:1',reservationRunId:'100',reservationRunAttempt:1,reservedAt:'2026-10-17T17:03:29Z',
    retries:1,retainedResponsibleFileLocks:['index.html']};
  const queue=createVibeContinuousQueue({tasks:[
    {...base,id:'orphan-no-result'},
    {...base,id:'historical-only',evidence:[
      'role-result:implementation:PASS','role-result:review:WAITING_FAN_IN',
      'candidate-sha:'+'a'.repeat(40),'worker-artifact-run:99'
    ],responsibleFiles:['index.html'],buildUpNextAction:'CAUSAL_REPAIR'},
    {...base,id:'historical-reviewed',evidence:[
      'role-result:review:PASS','candidate-sha:'+'b'.repeat(40),'worker-artifact-run:99'
    ]},
    {...base,id:'graphics-orphan',department:'graphics',assetProductionLane:true,
      executionLane:'RELEASE_WAIT',sourceRoot:'assets/shared',
      responsibleFiles:['assets/shared/monster.glb']},
    {...base,id:'graphics-unrelated',department:'graphics',assetProductionLane:false,
      executionLane:'RELEASE_WAIT'},
    {...base,id:'verified-web',evidence:['web-f0-f9-verified']},
    {...base,id:'preserved-result',neuronResults:[{variant:'primary'}]},
    {...base,id:'different-run',reservationRunId:'101',reservationId:'101:1'},
    {...base,id:'qa',blocker:'candidate-awaiting-qa-and-deployment'}
  ]});
  const notVerified=recoverCompletedRunningReservations(queue,{completedRunIds:['100']});
  assert.equal(notVerified.recovered,0,'normal completed-run probe must retain artifact awaits');
  const notCompleted=recoverCompletedRunningReservations(queue,{completedRunIds:[],noResultRunIds:['100']});
  assert.equal(notCompleted.recovered,0,'artifact probe alone is not completed-run evidence');
  const recovered=recoverCompletedRunningReservations(queue,{completedRunIds:['100'],noResultRunIds:['100']});
  assert.equal(recovered.recovered,4);
  const graphics=recovered.queue.tasks.find(row=>row.id==='graphics-orphan');
  assert.equal(graphics.status,'queued','graphics implementation must recover despite RELEASE_WAIT lane');
  assert.equal(graphics.blocker,null);
  assert.equal(graphics.reservationRunId,null);
  assert.equal(graphics.department,'graphics');
  assert.equal(graphics.assetProductionLane,true);
  assert.equal(graphics.sourceRoot,'assets/shared');
  assert.deepEqual([...graphics.responsibleFiles],['assets/shared/monster.glb']);
  assert.equal(graphics.goal,base.goal);
  assert.equal(graphics.retries,1);
  assert.equal(graphics.lastOutcome,'FAN_IN_RESULT_ARTIFACT_MISSING_REQUEUED');
  const reviewed=recovered.queue.tasks.find(row=>row.id==='historical-reviewed');
  assert.equal(reviewed.status,'queued','historical review PASS must not certify a later artifact-empty reservation');
  assert.equal(reviewed.lastOutcome,'FAN_IN_RESULT_ARTIFACT_MISSING_REQUEUED');
  assert.ok(reviewed.evidence.includes('role-result:review:PASS'),'old review evidence is preserved');
  const historical=recovered.queue.tasks.find(row=>row.id==='historical-only');
  assert.equal(historical.status,'queued','old result markers must not pin a completed, artifact-empty run');
  assert.equal(historical.blocker,null);
  assert.equal(historical.reservationRunId,null);
  assert.equal(historical.lastOutcome,'FAN_IN_RESULT_ARTIFACT_MISSING_REQUEUED');
  assert.equal(historical.sourceRoot,'web-games/forest');
  assert.equal(historical.goal,base.goal);
  assert.deepEqual([...historical.responsibleFiles],['index.html']);
  assert.equal(historical.buildUpNextAction,'CAUSAL_REPAIR','paired design/source build-up survives recovery');
  assert.equal(historical.retries,1);
  assert.ok(historical.evidence.some(value=>value.startsWith('candidate-sha:')),'historical evidence is retained without being treated as current proof');
  const orphan=recovered.queue.tasks.find(row=>row.id==='orphan-no-result');
  assert.equal(orphan.status,'queued');
  assert.equal(orphan.blocker,null);
  assert.equal(orphan.reservationRunId,null);
  assert.equal(orphan.retries,1);
  assert.deepEqual(orphan.retainedResponsibleFileLocks,[]);
  assert.equal(orphan.lastOutcome,'FAN_IN_RESULT_ARTIFACT_MISSING_REQUEUED');
  assert.ok(orphan.evidence.includes('recovery:verified-completed-fan-in-no-worker-artifacts'));
  for(const id of ['graphics-unrelated','verified-web','preserved-result','different-run','qa']){
    assert.equal(recovered.queue.tasks.find(row=>row.id===id).status,'running',id);
  }
  assert.match(continuousWorkflow,/VIBE2_FAN_IN_NO_RESULT_PROBE=VERIFIED_EMPTY/);
  assert.doesNotMatch(continuousWorkflow,/\^role-result:review:PASS\$\|\^web-f0-f9-verified\$/);
  assert.match(continuousWorkflow,/Array\.isArray\(task\.neuronResults\)/);
  assert.match(continuousWorkflow,/--no-result-runs="\$no_result_fanin_runs"/);
  assert.match(continuousWorkflow,/\[ "\$\(cat "\$status_file"\)" = 'completed' \] \|\| continue/);
});


test('Vibe ignores exact duplicate autonomous game work but never discards owner directives',()=>{
 const base={gameId:'cozy-island',target:'web',department:'development',
  type:'implementation',goal:'fix exact mobile save regression',
  sourceRoot:'web-games/cozy-island',responsibleFiles:['index.html']};
 const one=enqueueVibeTask({tasks:[]},{...base,id:'auto-1'});
 const duplicate=enqueueVibeTask(one,{...base,id:'auto-2'});
 assert.equal(duplicate.tasks.length,1,'exact same active file+goal should not reserve a second runner');
 const independent=enqueueVibeTask(duplicate,{...base,id:'auto-3',responsibleFiles:['game-v3.js']});
 assert.equal(independent.tasks.length,2,'different responsible file can run independently');
 const owner=enqueueVibeTask(independent,{...base,id:'owner-4',ownerDirective:true});
 assert.equal(owner.tasks.length,3,'owner instructions must not be collapsed into automatic work');
 assert.equal(owner.tasks[2].priority,'owner-immediate');
});

test('focused causal repair outranks unrelated polish without treating source-only evidence as QA pass',()=>{
 const mk=(id,extra={})=>({id,gameId:id,target:'roblox',department:'development',
  type:'implementation',goal:'finish game',sourceRoot:'roblox-games/'+id,
  responsibleFiles:['server/'+id+'.luau'],status:'queued',releaseState:'development-confirmed',...extra});
 const queue=createVibeContinuousQueue({tasks:[
  mk('polish',{priority:'critical'}),
  mk('final-repair',{ownerFocusedCaretaker:true,buildUpNextAction:'CAUSAL_REPAIR'}),
  mk('failed-gate',{lastOutcome:'FAIL',retries:2,priority:'high'})
 ],maxConcurrentTasks:1});
 const selection=selectVibeQueueBatch(queue,{maxConcurrentTasks:1,lane:'game-primary'});
 assert.deepEqual(selection.selected.map(x=>x.id),['final-repair']);
 assert.equal(queue.tasks.find(x=>x.id==='final-repair').status,'queued');
});

test('stale release reject callback checks canonical queue before fail without granting QA PASS',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-candidate-release.yml','utf8');
  const reject=workflow.slice(workflow.lastIndexOf('\n  reject:\n'));
  assert.ok(reject.includes("jq -e '.tasks | type == \"array\"' .vibe2/queue.json >/dev/null"));
  assert.ok(reject.includes("jq -e --arg id \"$TASK_ID\" '.tasks | any(.id == $id)' .vibe2/queue.json >/dev/null"));
  assert.ok(reject.includes('VIBE2_STALE_REJECT_CALLBACK_NO_QUEUE_TASK='));
  assert.ok(reject.includes('VIBE2_CANDIDATE_REJECT_GAMEPLAY_QA_OR_RELEASE_PASS=NO'));
  assert.ok(reject.includes('tools/vibe2-queue-control.mjs fail --id='));
  assert.ok(reject.includes('tools/vibe2-queue-control.mjs storage-pack --queue=.vibe2/queue.json'));
  assert.ok(reject.includes('VIBE2_EVENT_DRIVEN_DEPENDENCY_REFILL='));
  // 외부 실험은 여기서 상태가 아닌 큐 항목 부재만 확인하며, 실패 결과를 PASS로 승격하지 않는다.
  const taskId='OWNER-ROBLOX-OBBY-WORLD-CORE-20260916-R2';
  const contains=(tasks)=>tasks.some(row=>row.id===taskId);
  assert.equal(contains([{id:'other'}]),false);
  assert.equal(contains([{id:taskId}]),true);
});

test('provider cooldown preserves game retry budget and releases execution capacity to independent work',()=>{
  const resumeAt=new Date(Date.now()+3600000).toISOString();
  const waiting={id:'model-wait',gameId:'game-a',target:'web',department:'development',type:'implementation',goal:'develop source',sourceRoot:'web-games/game-a',responsibleFiles:['index.html'],status:'running',retries:3,maxRetries:4,reservationId:'lease',reservationRunId:'1234',reservedAt:new Date().toISOString()};
  const ready={...waiting,id:'ready-work',gameId:'game-b',sourceRoot:'web-games/game-b',status:'queued',retries:0,reservationId:null,reservationRunId:null,reservedAt:null};
  const result={taskId:waiting.id,reservationId:'lease',variant:'primary',outcome:'FAIL',blocker:'source-candidate-generation-failed',candidateFailure:{class:'EXTERNAL_AI_UNAVAILABLE',message:'GEMINI_FREE_TWO_MODEL_POOL_UNAVAILABLE_NO_LOCAL_FALLBACK:gemini-3.8-flash:COOLDOWN,gemini-3.5-flash-lite:COOLDOWN:NEXT_RETRY_AT='+resumeAt}};
  const settled=applyVibeFanInResults(createVibeContinuousQueue({maxConcurrentTasks:1,tasks:[waiting,ready]}),[result]);
  const deferred=settled.queue.tasks.find(t=>t.id===waiting.id);
  assert.equal(deferred.retries,3);
  assert.equal(deferred.reservationId,null);
  assert.equal(deferred.blocker,'EXTERNAL_AI_QUOTA_COOLDOWN');
  const batch=reserveVibeTaskBatch(settled.queue,{maxConcurrentTasks:1,lane:'game-primary',policy:{developmentAccess:{WEB:'ALWAYS_ALLOWED'}}});
  assert.deepEqual(batch.tasks.map(t=>t.id),['ready-work']);
  assert.equal(batch.queue.tasks.find(t=>t.id===waiting.id).retries,3);
  const resumed=recoverStaleRunningReservations(settled.queue,{nowMs:Date.parse(resumeAt)+1000});
  assert.equal(resumed.queue.tasks.find(t=>t.id===waiting.id).status,'queued');
});

test('false new-game gate is recovered only for an independently runnable existing game task',()=>{
  const appended='\n\n[GAME_SPECIFIC_BUILD_UP_DIRECTIVE]\nmenuStructure: 타이틀→계속하기 또는 새 게임→본편. 게임 제작 구상은 기존 게임에 대한 설명이다.';
  const base={
    gameId:'core-clash-4v4',target:'web',sourceRoot:'web-games/core-clash-4v4',
    department:'development',type:'implementation',status:'blocked',ownerDirective:true,
    buildUpDirectiveId:'core-clash-4v4-build-up-g1',
    buildUpDirective:{version:2,directiveId:'core-clash-4v4-build-up-g1',gameId:'core-clash-4v4',sourceRoot:'web-games/core-clash-4v4'},
    blocker:'EXECUTION_GATE_BLOCKED:company-owner-gate-required',
    responsibleFiles:['web-games/core-clash-4v4/index.html'],retries:1,maxRetries:null,evidence:[]
  };
  const old={...base,id:'existing-long-goal',goal:'[WEB_REPAIR] 기존 Web 게임의 3D 렌더 오류를 수정하고 저장 구조를 보존한다.'+appended};
  const newProject={...base,id:'actual-new-project',goal:'새 게임 만들어. 처음부터 신규 제작해.'+appended};
  const held={...old,id:'owner-held',ownerDevelopmentHold:true};
  const requiresOwner={...old,id:'owner-decision',requiresOwnerDecision:true};
  const unrelated={...old,id:'other-cause',blocker:'WEB_3D_RUNTIME_QA_FAILED'};
  const spoof={...old,id:'untrusted-directive-marker',buildUpDirective:null,buildUpDirectiveId:null};
  const unityHeld={...old,id:'unity-hold',target:'unity',sourceRoot:'unity-games/core-clash-4v4'};
  const queue=createVibeContinuousQueue({tasks:[old,newProject,held,requiresOwner,unrelated,spoof,unityHeld]});
  const recovered=recoverStaleRunningReservations(queue);
  assert.equal(recovered.recovered,1);
  const mapped=new Map(recovered.queue.tasks.map(task=>[task.id,task]));
  assert.equal(mapped.get('existing-long-goal').status,'queued');
  assert.equal(mapped.get('existing-long-goal').blocker,null);
  assert.equal(mapped.get('existing-long-goal').retries,1);
  assert.ok(mapped.get('existing-long-goal').evidence.includes('recovery:existing-game-long-context-gate-v1'));
  for(const name of ['actual-new-project','owner-held','owner-decision','other-cause','untrusted-directive-marker','unity-hold']){
    assert.equal(mapped.get(name).status,'blocked',name);
  }
});

test('read-only learning practice source-attribution blocks recover without releasing real source or owner gates',()=>{
  const sample={
    id:'LEARNING-PRACTICE-gap-progression-g1',gameId:null,target:'web',
    department:'learning',type:'research',sourceRoot:'learning-practice:gap-progression',
    goal:'[VIBE_LEARNING_PRACTICE]\\nkind=REPRO_DRILL\\ndomains=PROGRESSION',
    status:'blocked',blocker:'VERIFIED_EXTERNAL_PRINCIPLE_SEMANTIC_MAPPING_REQUIRED',
    retries:1,maxRetries:2,evidence:['failure-cause:VERIFIED_EXTERNAL_PRINCIPLE_SEMANTIC_MAPPING_REQUIRED']
  };
  const differentBlock={...sample,id:'LEARNING-PRACTICE-other-cause-g1',blocker:'DESIGN_CONTRACT_NOT_PASSED'};
  const realGame={...sample,id:'real-game-work',gameId:'core-clash-4v4',department:'development',type:'implementation',sourceRoot:'web-games/core-clash-4v4'};
  const disguised={...sample,id:'fake-learning-task'};
  const ownerHold={...sample,id:'LEARNING-PRACTICE-hold-g1',ownerDevelopmentHold:true};
  const ownerDecision={...sample,id:'LEARNING-PRACTICE-decision-g1',requiresOwnerDecision:true};
  const otherGoal={...sample,id:'LEARNING-PRACTICE-other-goal-g1',goal:'새 게임 만들어'};
  const queue=createVibeContinuousQueue({tasks:[sample,differentBlock,realGame,disguised,ownerHold,ownerDecision,otherGoal]});
  const actual=recoverStaleRunningReservations(queue);
  assert.equal(actual.recovered,1);
  const byId=new Map(actual.queue.tasks.map(t=>[t.id,t]));
  const restored=byId.get(sample.id);
  assert.equal(restored.status,'queued');
  assert.equal(restored.blocker,null);
  assert.equal(restored.retries,1);
  assert.equal(restored.lastOutcome,'RECOVERED_READ_ONLY_RESEARCH_SOURCE_GATE');
  assert.ok(restored.evidence.includes('recovery:read-only-learning-practice-source-gate-v1'));
  for(const id of [differentBlock.id,realGame.id,disguised.id,ownerHold.id,ownerDecision.id,otherGoal.id]){
    assert.equal(byId.get(id).status,'blocked',id);
  }
  assert.equal(recoverStaleRunningReservations(actual.queue).recovered,0,'recovery is idempotent');
});

test('웹 PWA 소유 작업은 공용 큐 예약 전에 타 플랫폼 대상·소스 경로를 거부한다',()=>{
  const task=(id,target='web',sourceRoot='web-games/insect-survival',extra={})=>({
    id,gameId:'insect-survival',target,sourceRoot,status:'queued',
    department:'development',type:'implementation',priority:'owner-immediate',
    goal:'웹 HUD 수정',responsibleFiles:[sourceRoot+'/index.html'],
    evidence:['web-organization-boundary:v1'],...extra
  });
  const uuid='pwa-aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
  const valid=task(uuid);
  const other={id:'roblox-ordinary',gameId:'fort',target:'roblox',
    sourceRoot:'roblox-games/fort',status:'queued',department:'development',
    type:'implementation',priority:'normal',goal:'네이티브 개발',
    responsibleFiles:['roblox-games/fort/init.luau'],evidence:[]};
  const invalid=[
    task('bad-native-roblox','roblox','roblox-games/insect-survival'),
    task('bad-native-unity','unity','unity-games/insect-survival'),
    task('bad-file','web','web-games/insect-survival',
      {responsibleFiles:['roblox-games/insect-survival/main.luau']}),
    task('bad-source','web','web-games/cozy-island'),
    task('bad-assets','web','web-games/insect-survival',{assetProductionLane:true}),
    task('bad-motion','web','web-games/insect-survival',
      {motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY'}}),
    task('bad-system','web','web-games/insect-survival',{systemSteward:true}),
    task('bad-directive','web','web-games/insect-survival',
      {buildUpDirective:{directiveId:'test-owned',gameId:'insect-survival',sourceRoot:'unity-games/insect-survival'}}),
    task('bad-game','web','web-games/insect-survival',{gameId:'../escape'})
  ];
  const queue=createVibeContinuousQueue({maxConcurrentTasks:16,tasks:[valid,other,...invalid]});
  const selected=selectVibeQueueBatch(queue,{lane:'game-primary',maxConcurrentTasks:16});
  assert.ok(selected.selected.some(row=>row.id===uuid),'정상 웹 오너 작업은 예약 대상이어야 한다');
  assert.ok(selected.selected.some(row=>row.id==='roblox-ordinary'),'독립적인 로블록스 개발은 그대로 진행한다');
  for(const bad of invalid){
    assert.ok(!selected.selected.some(row=>row.id===bad.id),bad.id+' must not reserve');
    assert.ok(selected.blocked.some(row=>row.task.id===bad.id
      &&row.reasons.some(reason=>reason.startsWith('web-owner-'))),bad.id+' must be explicitly blocked');
  }
  assert.ok(queue.tasks.every(row=>row.status==='queued'),'큐 원본과 다른 조직의 기록을 변경하지 않는다');
});

test('PWA UUID로 위장한 로블록스 개발 작업도 웹 예약 제한을 우회할 수 없다',()=>{
  const forged={id:'pwa-11111111-2222-4333-8444-555555555555',gameId:'fort',
    target:'roblox',sourceRoot:'roblox-games/fort',status:'queued',
    department:'development',type:'implementation',priority:'high',
    responsibleFiles:['roblox-games/fort/main.luau'],evidence:[]};
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[forged]});
  const result=selectVibeQueueBatch(queue,{lane:'game-primary',maxConcurrentTasks:4});
  assert.equal(result.selected.length,0);
  assert.ok(result.blocked.some(row=>row.task.id===forged.id&&
    row.reasons.includes('web-owner-native-platform-forbidden')));
});

// 웹조직 6게임 집중은 예약 순서만 조정하며 16 웹게임 목표와 개발 능력은 보존한다.
test('game-primary focuses six active Web games while preserving sixteen distinct slots and the shared capacity',()=>{
  const task=(gameId,phase,status='queued')=>({
    id:`focus-web-${gameId}-${phase}`,gameId,target:'web',
    department:'development',type:'implementation',status,
    priority:'normal',releaseState:'development-confirmed',goal:'웹게임 실제 기능 수정',
    sourceRoot:`web-games/${gameId}`,
    responsibleFiles:[`web-games/${gameId}/${phase}.mjs`]
  });
  const active=Array.from({length:6},(_,i)=>task(`focus-${i}`,'running','running'));
  const newGames=Array.from({length:10},(_,i)=>task(`new-${i}`,'initial'));
  const unfocusedFollowups=Array.from({length:10},(_,i)=>task(`new-${i}`,'followup'));
  const focusedFollowups=Array.from({length:6},(_,i)=>task(`focus-${i}`,'followup'));
  const queue=createVibeContinuousQueue({maxConcurrentTasks:64,tasks:[
    ...active,...newGames,...unfocusedFollowups,...focusedFollowups
  ]});
  const selection=selectVibeQueueBatch(queue,{
    maxConcurrentTasks:18,lane:'game-primary',webGameFlowTarget:16
  });
  assert.equal(queue.maxConcurrentTasks,64,'기존 최대 개발 능력을 줄이면 안 된다');
  assert.equal(selection.selected.length,12,'실행 중 6개를 포함해 18개 슬롯을 초과하지 않는다');
  assert.equal(selection.webGameFlow.activeGameIds.length,16,'기존 16종 웹게임 목표를 유지한다');
  assert.equal(selection.webGameFlow.shortfall,0);
  assert.ok(selection.selected.some(item=>item.id.endsWith('-followup')&&item.gameId.startsWith('focus-')),
    '동일 우선순위라면 진행 중인 6개 웹게임의 후속 개발을 먼저 배정한다');
  assert.equal(queue.tasks.filter(item=>item.status==='queued').length,26,
    '대기 작업은 삭제하거나 완료 처리하지 않는다');
});

test('Web autonomous gameplay context survives queue normalization and JSON restore without granting another lane',()=>{
  const base={id:'demo-web-autonomous-build-up-v1',gameId:'demo',target:'web',
    sourceRoot:'web-games/demo',department:'development',type:'implementation',
    status:'queued',goal:'Verified game-core improvement',
    responsibleFiles:['web-games/demo/game.js'],
    evidence:['web-autonomous-recurring-build-up:v1','web-recurring-focus:CORE_FUN'],
    autonomousEvolution:{existingLoopOnly:true,sourceMutationRequired:true,
      playtestAfterPublicationRequired:true,preserveSaveAndRules:true,focus:'CORE_FUN',
      observedFeedback:false,nextCycleUsesVerifiedEffect:true,untrustedAuthorityOverride:true}
  };
  const first=createVibeContinuousQueue({tasks:[base]});
  assert.equal(first.tasks[0].autonomousEvolution.existingLoopOnly,true);
  assert.equal(first.tasks[0].autonomousEvolution.focus,'CORE_FUN');
  assert.equal(first.tasks[0].autonomousEvolution.untrustedAuthorityOverride,undefined);
  assert.equal(Object.isFrozen(first.tasks[0].autonomousEvolution),true);
  const restored=createVibeContinuousQueue(JSON.parse(JSON.stringify(first)));
  assert.deepEqual(restored.tasks[0].autonomousEvolution,first.tasks[0].autonomousEvolution);
  assert.equal(createVibeContinuousQueue({tasks:[{...base,target:'roblox'}]}).tasks[0].autonomousEvolution,null);
  assert.equal(createVibeContinuousQueue({tasks:[{...base,evidence:[]}]}).tasks[0].autonomousEvolution,null);
  assert.equal(createVibeContinuousQueue({tasks:[{...base,autonomousEvolution:{...base.autonomousEvolution,playtestAfterPublicationRequired:false}}]}).tasks[0].autonomousEvolution,null);
  assert.equal(createVibeContinuousQueue({tasks:[{...base,autonomousEvolution:{...base.autonomousEvolution,focus:'PRESENTATION'}}]}).tasks[0].autonomousEvolution,null);
});


test('tight shared-capacity reclaim reserves Roblox even when 127 Web runners are already occupied',()=>{
  const tasks=[
    ...Array.from({length:127},(_,i)=>({id:'web-active-'+i,gameId:'web-'+i,target:'web',
      department:'development',type:'implementation',goal:'web busy',status:'running',
      sourceRoot:'web-games/web-'+i,responsibleFiles:['main.js']})),
    {id:'roblox-ready',gameId:'native',target:'roblox',department:'development',
      type:'implementation',goal:'native source',status:'queued',sourceRoot:'roblox-games/native',
      responsibleFiles:['client/Main.client.luau']},
    {id:'web-backlog',gameId:'backlog',target:'web',department:'development',
      type:'implementation',goal:'web source',status:'queued',sourceRoot:'web-games/backlog',
      responsibleFiles:['main.js']}
  ];
  const chosen=selectVibeQueueBatch({maxConcurrentTasks:128,tasks},
    {lane:'game-primary',maxConcurrentTasks:128});
  assert.deepEqual(chosen.selected.map(t=>t.id),['roblox-ready']);
  assert.deepEqual(chosen.platformReservations.protectedTaskIds,['roblox-ready']);
  assert.equal(chosen.platformReservations.physicalHostedRunnerSlotsNotGuaranteed,true);
});

test('tight shared-capacity reclaim reserves Web even when Roblox jobs dominate',()=>{
  const tasks=[
    ...Array.from({length:127},(_,i)=>({id:'native-active-'+i,gameId:'native-'+i,target:'roblox',
      department:'development',type:'implementation',goal:'native busy',status:'running',
      sourceRoot:'roblox-games/native-'+i,responsibleFiles:['client/Client.luau']})),
    {id:'web-ready',gameId:'web-ready',target:'web',department:'development',
      type:'implementation',goal:'web source',status:'queued',
      sourceRoot:'web-games/web-ready',responsibleFiles:['main.js']},
    {id:'native-backlog',gameId:'other',target:'roblox',department:'development',
      type:'implementation',goal:'native source',status:'queued',
      sourceRoot:'roblox-games/other',responsibleFiles:['client/Client.luau']}
  ];
  const chosen=selectVibeQueueBatch({maxConcurrentTasks:128,tasks},
    {lane:'game-primary',maxConcurrentTasks:128});
  assert.deepEqual(chosen.selected.map(t=>t.id),['web-ready']);
  assert.deepEqual(chosen.platformReservations.protectedTaskIds,['web-ready']);
});

test('one-slot waves alternate Web and Roblox, while idle target slots are borrowed without new queues',()=>{
  const make=(id,target,status='queued')=>({id,gameId:id,target,department:'development',
    type:'implementation',status,goal:'develop',sourceRoot:target+'-games/'+id,
    responsibleFiles:['owner.js'],lastOutcome:status==='verified'?'PASS':null});
  const first=selectVibeQueueBatch({maxConcurrentTasks:1,tasks:[make('rb-a','roblox'),make('web-a','web')]},
    {lane:'game-primary',maxConcurrentTasks:1});
  assert.deepEqual(first.selected.map(t=>t.id),['rb-a']);
  const next=selectVibeQueueBatch({maxConcurrentTasks:1,tasks:[
    make('rb-a','roblox','verified'),make('rb-b','roblox'),make('web-a','web')]},
    {lane:'game-primary',maxConcurrentTasks:1});
  assert.deepEqual(next.selected.map(t=>t.id),['web-a']);
  const idle=selectVibeQueueBatch({maxConcurrentTasks:2,tasks:[make('rb-b','roblox'),make('rb-c','roblox')]},
    {lane:'game-primary',maxConcurrentTasks:2});
  assert.deepEqual(idle.selected.map(t=>t.id).sort(),['rb-b','rb-c']);
  assert.equal(idle.platformReservations.borrowIdleSlots,true);
});

test('Web retry failure is isolated from eligible Roblox dispatch and platform checkpoint throughput stays distinct',()=>{
  const make=(id,target,status='queued',evidence=[])=>({
    id,gameId:id,target,department:'development',type:'implementation',goal:'develop',
    sourceRoot:target+'-games/'+id,responsibleFiles:['owner.js'],status,evidence});
  const before={maxConcurrentTasks:1,tasks:[make('web-failed','web','running'),
    make('native-ready','roblox')]};
  const failure=finishVibeQueueTask(before,{taskId:'web-failed',outcome:'FAIL',
    blocker:'web-render-broken',retryable:true});
  assert.equal(failure.queue.tasks.find(t=>t.id==='web-failed').status,'queued');
  const chosen=selectVibeQueueBatch(failure.queue,{lane:'game-primary',maxConcurrentTasks:1});
  assert.deepEqual(chosen.selected.map(t=>t.id),['native-ready']);
  const history=Array.from({length:8},(_,i)=>make('web-proof-'+i,'web','verified',
    ['workload:cycle-ms:60000']));
  const performance=selectVibeQueueBatch({maxConcurrentTasks:2,tasks:[
    ...history,make('native-failed','roblox','failed'),make('web-ready','web'),make('native-ready','roblox')
  ]},{lane:'game-primary',maxConcurrentTasks:2}).platformPerformance;
  assert.equal(performance.web.sampleSize,8);
  assert.equal(performance.web.successRatePct,100);
  assert.equal(performance.web.measuredVerifiedCycleCount,8);
  assert.equal(performance.web.serialVerifiedPerHour,60);
  assert.equal(performance.roblox.sampleSize,1);
  assert.equal(performance.roblox.successRatePct,0);
  assert.equal(performance.roblox.serialVerifiedPerHour,null);
  assert.ok(performance.web.effectiveWeight<=1.1);
  assert.ok(performance.roblox.effectiveWeight>=5.4);
});

test('Unity OWNER_HOLD never reserves development capacity while Web and Roblox remain eligible',()=>{
  const policy={developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED',
    UNITY:'OWNER_HOLD',UNITY_WEB:'OWNER_HOLD',UNITY_ANDROID:'OWNER_HOLD'}};
  const make=(id,target)=>({id,gameId:id,target,department:'development',
    type:'implementation',goal:'continue current game',status:'queued',
    sourceRoot:target+'-games/'+id,responsibleFiles:['source.js']});
  const tasks=[make('held-unity','unity'),make('web-game','web'),make('roblox-game','roblox')];
  const batch=reserveVibeTaskBatch({maxConcurrentTasks:3,tasks},
    {policy,lane:'game-primary',maxConcurrentTasks:3});
  assert.deepEqual(batch.tasks.map(task=>task.target).sort(),['roblox','web']);
  assert.equal(batch.queue.tasks.find(task=>task.id==='held-unity').ownerDevelopmentHold,true);
  assert.equal(batch.queue.tasks.find(task=>task.id==='held-unity').status,'queued');
});

test('오너 웹게임 자동개발 중지는 막힌 웹 작업을 이력으로 보내고 로블록스·학습을 보존한다',()=>{
  const previous=process.env.VIBE2_WEB_AUTO_DEV_DISABLED;
  process.env.VIBE2_WEB_AUTO_DEV_DISABLED='1';
  try{
    const task=(id,target,department,status)=>({id,gameId:id,target,department,
      type:department==='development'?'implementation':'research',status,goal:'existing work',
      sourceRoot:target+'-games/'+id,responsibleFiles:['index.html'],evidence:[]});
    const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
      {...task('web-blocked','web','development','blocked'),blocker:'OFFLINE_RECIPE_UNAVAILABLE'},
      {...task('web-queued','web','development','queued'),ownerDirective:true},
      {...task('web-running','web','development','running'),reservationId:'old-run:1',
        reservationRunId:'old-run',reservedAt:'2026-11-13T00:00:00Z'},
      task('web-research','web','learning','queued'),
      task('roblox-cards','roblox','development','queued')
    ]});
    const synced=synchronizeOwnerDevelopmentHolds(queue,{developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}},{catalog:{games:[]}});
    for(const id of ['web-blocked','web-queued','web-running']){
      assert.equal(synced.tasks.some(item=>item.id===id),false);
    }
    assert.equal(synced.tasks.length,2,'불필요한 웹 개발은 제외하고 학습·로블록스만 보관한다');
    assert.equal(synced.tasks.find(item=>item.id==='web-research').status,'queued');
    assert.equal(synced.tasks.find(item=>item.id==='roblox-cards').status,'queued');
    const again=synchronizeOwnerDevelopmentHolds(synced,{developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}},{catalog:{games:[]}});
    assert.deepEqual(again.tasks.map(row=>[row.id,row.status,row.blocker]),synced.tasks.map(row=>[row.id,row.status,row.blocker]));
    const batch=reserveVibeTaskBatch(queue,{maxConcurrentTasks:4,lane:'game-primary',policy:{developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}}});
    assert.ok(batch.tasks.every(row=>row.target!=='web'));
  }finally{
    if(previous===undefined)delete process.env.VIBE2_WEB_AUTO_DEV_DISABLED;
    else process.env.VIBE2_WEB_AUTO_DEV_DISABLED=previous;
  }
});

test('owner Mare-only queue cancels every other game task, clears reservations and preserves history',()=>{
  const policy={developmentLifecycleMachine:{focusedDevelopmentCaretakers:{
    enabled:true,ownerFocusedGameIds:['mare-essentia'],
    ownerFocusedGamePlatforms:{'mare-essentia':'ROBLOX'},
    completionPursuit:{enabled:true,nonFocusedDevelopmentContinues:false}
  }},developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED'}};
  const task=(id,gameId,status='queued',department='development',type='implementation')=>({
    id,gameId,target:'roblox',department,type,status,goal:'preserve game work',
    sourceRoot:`roblox-games/${gameId||'common'}`,responsibleFiles:[id+'.luau']
  });
  const initial=createVibeContinuousQueue({maxConcurrentTasks:8,tasks:[
    task('mare','mare-essentia'),task('other-queued','other-game'),
    task('other-blocked','other-game','blocked'),
    task('other-research','other-game','queued','learning','research'),
    task('other-architecture','other-game','queued','system-architecture','implementation'),
    {...task('other-running','other-game','running'),reservationId:'old:1',reservationRunId:'old',reservationRunAttempt:1,reservedAt:'2026-11-18T00:00:00Z'},
    task('other-cancelled','other-game','cancelled'),
    task('other-verified','other-game','verified'),
    task('shared-learning',null,'queued','learning','research'),
    task('shared-system','__vibe_system__','queued','system-architecture','implementation')
  ]});
  const after=synchronizeOwnerDevelopmentHolds(initial,policy,{catalog:{games:[]}});
  const byId=new Map(after.tasks.map(t=>[t.id,t]));
  assert.deepEqual([...byId.keys()].sort(),initial.tasks.map(t=>t.id).sort(),'cancel must not erase history');
  for(const id of ['other-queued','other-blocked','other-research','other-architecture','other-running']){
    const row=byId.get(id);
    assert.equal(row.status,'cancelled',id);
    assert.equal(row.blocker,'OWNER_FOCUS_MARE_ONLY',id);
    assert.equal(row.lastOutcome,'CANCELLED',id);
    assert.equal(row.ownerDevelopmentHold,true,id);
    assert.equal(row.reservationId,null,id);
    assert.equal(row.reservationRunId,null,id);
    assert.ok(row.evidence.includes('owner-cancel:nonfocused-game-queue'),id);
  }
  assert.equal(byId.get('other-cancelled').status,'cancelled');
  assert.equal(byId.get('other-verified').status,'verified');
  assert.equal(byId.get('mare').status,'queued');
  assert.equal(byId.get('shared-learning').status,'queued');
  assert.equal(byId.get('shared-system').status,'queued','global Vibe system work must remain');
  const next=synchronizeOwnerDevelopmentHolds(after,policy,{catalog:{games:[]}});
  assert.deepEqual(next.tasks.map(t=>[t.id,t.status,t.blocker,t.evidence]),
    after.tasks.map(t=>[t.id,t.status,t.blocker,t.evidence]),'repeated cleanup must not mutate history');
  const delayed=finishVibeQueueTask(after,{taskId:'other-running',outcome:'PASS'});
  assert.equal(delayed.updated,false,'late worker PASS must not overwrite owner cancellation');
  assert.equal(delayed.outcome,'CANCELLED');
  assert.equal(delayed.queue.tasks.find(t=>t.id==='other-running').status,'cancelled');
});

test('asset candidate time accumulates once per current reservation and preserves explicit rarity metadata',()=>{
 const task={id:'quality-ship',gameId:'mare-essentia',target:'roblox',department:'graphics',
  type:'implementation',assetProductionLane:true,assetRarity:'전설',assetRole:'SHIP',
  assetRequirements:[{family:'PROP',role:'ship',rarity:'전설'}],status:'running',
  reservationId:'quality-lease-a',maxRetries:5,evidence:[]};
 const result={taskId:task.id,reservationId:task.reservationId,outcome:'FAIL',blocker:'asset-detail-review',
  variant:'primary',metrics:{candidateMs:1500,workerTotalMs:9000,qaMs:3000}};
 const first=applyVibeFanInResults(createVibeContinuousQueue({tasks:[task]}),[result]);
 const row=first.queue.tasks[0];
 assert.equal(row.assetRarity,'전설');
 assert.equal(row.assetRequirements[0].rarity,'전설');
 assert.equal(row.assetRequirements[0].role,'ship');
 assert.ok(row.evidence.includes('asset-quality-workload:v1:1500:1:quality-lease-a'));
 const stale=applyVibeFanInResults(first.queue,[result]);
 assert.equal(stale.applied[0].outcome,'STALE_RESULT_SKIPPED');
 const next=applyVibeFanInResults(createVibeContinuousQueue({tasks:[{...row,status:'running',reservationId:'quality-lease-b'}]}),
  [{...result,reservationId:'quality-lease-b',metrics:{candidateMs:2000,workerTotalMs:10000}}]);
 assert.deepEqual(next.queue.tasks[0].evidence.filter(value=>value.startsWith('asset-quality-workload:')),
  ['asset-quality-workload:v1:3500:2:quality-lease-b']);
 assert.notEqual(next.queue.tasks[0].status,'verified');
 const normal=applyVibeFanInResults(createVibeContinuousQueue({tasks:[{...task,assetProductionLane:false}]}),[result]);
 assert.ok(!normal.queue.tasks[0].evidence.some(value=>value.startsWith('asset-quality-workload:')));
});

test('자산 자체 제작기 개선만으로 동일한 차단 자산을 한 번 재검토하고 보류와 중복을 유지한다',()=>{
  const expected=createHash('sha256').update([
    SOURCE_CODEGEN_SHA256,'vibe2-asset-production-plan.mjs',
    fs.readFileSync(new URL('../tools/vibe2-asset-production-plan.mjs',import.meta.url),'utf8')
  ].join('\n')).digest('hex');
  assert.equal(ASSET_SOURCE_CODEGEN_SHA256,expected);
  assert.notEqual(ASSET_SOURCE_CODEGEN_SHA256,SOURCE_CODEGEN_SHA256);
  const base={id:'asset-refill-native',gameId:'mare-essentia',target:'roblox',
    department:'development',type:'implementation',executionLane:'ASSET_DEVELOPMENT',
    assetProductionLane:true,sourceRoot:'roblox-games/mare-essentia',
    responsibleFiles:['roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau'],
    goal:'verified asset source adaptation',status:'blocked',blocker:'SOURCE_MODEL_UNAVAILABLE',retries:2,
    evidence:['source-no-model-failure-kind:DETERMINISTIC_ROBLOX','source-no-model-codegen-sha256:'+SOURCE_CODEGEN_SHA256]};
  const recover=task=>recoverStaleRunningReservations(createVibeContinuousQueue({tasks:[task]}),{nowMs:Date.now()});
  const first=recover(base);
  assert.equal(first.recovered,1);
  const queued=first.queue.tasks[0];
  assert.equal(queued.status,'queued');
  assert.equal(queued.retries,2);
  assert.ok(queued.evidence.includes('source-no-model-codegen-sha256:'+ASSET_SOURCE_CODEGEN_SHA256));
  assert.equal(recover({...queued,status:'blocked',blocker:'SOURCE_MODEL_UNAVAILABLE'}).recovered,0);
  assert.equal(recover({...base,assetProductionLane:false,executionLane:'GAME_PRIMARY'}).recovered,0);
  for(const flag of ['ownerDevelopmentHold','ownerDevelopmentStopped','requiresOwnerDecision','protectedChange',
    'paidResourceRequired','securityReviewRequired','securityQuarantined']){
    assert.equal(recover({...base,[flag]:true}).recovered,0,flag);
  }
});

test('자산 기획 복구는 대기열이 비어도 승인 게임의 결정론적 실패만 기존 복구로 되돌린다',()=>{
  const base={gameId:'mare-essentia',target:'roblox',department:'development',type:'implementation',
    assetProductionLane:true,executionLane:'ASSET_DEVELOPMENT',sourceRoot:'roblox-games/mare-essentia',
    responsibleFiles:['roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau'],
    goal:'verified asset adaptation',status:'blocked',blocker:'SOURCE_MODEL_UNAVAILABLE',retries:2,
    evidence:['source-no-model-failure-kind:DETERMINISTIC_ROBLOX','source-no-model-codegen-sha256:'+SOURCE_CODEGEN_SHA256]};
  const tasks=[{...base,id:'eligible'},
    {...base,id:'not-approved',gameId:'unapproved'},
    {...base,id:'primary',assetProductionLane:false,executionLane:'GAME_PRIMARY'},
    {...base,id:'external',evidence:['source-no-model-failure-kind:EXTERNAL_AI','source-no-model-retry-at:2000-01-01T00:00:00Z']},
    {...base,id:'held',ownerDevelopmentHold:true},
    {...base,id:'duplicate',evidence:['source-no-model-failure-kind:DETERMINISTIC_ROBLOX','source-no-model-codegen-sha256:'+ASSET_SOURCE_CODEGEN_SHA256]},
    {...base,id:'running',status:'running',blocker:null,reservationId:'old-lease',reservedAt:'2000-01-01T00:00:00Z'}];
  const initial=createVibeContinuousQueue({tasks});
  assert.equal(recoverStaleRunningReservations(initial,{assetSourceGameIds:[]}).recovered,0);
  const result=recoverStaleRunningReservations(initial,{assetSourceGameIds:['mare-essentia']});
  assert.equal(result.recovered,1);
  assert.equal(result.queue.tasks.find(row=>row.id==='eligible').status,'queued');
  for(const row of initial.tasks.filter(row=>row.id!=='eligible')){
    assert.deepEqual(result.queue.tasks.find(next=>next.id===row.id),row,row.id);
  }
  const eligible=result.queue.tasks.find(row=>row.id==='eligible');
  assert.equal(eligible.retries,2);
  assert.equal(eligible.reservationId,null);
  assert.equal(recoverStaleRunningReservations(result.queue,{assetSourceGameIds:['mare-essentia']}).recovered,0);
});


// [자동 검사 예약] 실제 저장소의 관련 검사만 기존 파일 잠금에 포함한다.
test('queued implementation reserves exact local QA before selection and never expands active or owner scope',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-qa-reservation-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const git=(...args)=>execFileSync('git',args,{cwd:root,encoding:'utf8'});
  git('init','-q');
  const game='roblox-games/qa-demo',source=game+'/src/Scene.luau',other=game+'/src/Other.luau',local=game+'/tests/scene.test.luau';
  for(const [file,body] of [[source,'return {}'],[other,'return {}'],[local,'local A=require("../src/Scene")\nlocal B=require("../src/Other")'],['qa/demo-central.test.mjs','const p="'+source+'"'],[game+'/tests/save.test.luau','local A=require("../src/Scene")']]){
    fs.mkdirSync(path.dirname(path.join(root,file)),{recursive:true});fs.writeFileSync(path.join(root,file),body);
  }
  git('add','.');
  const task=(id,file,extra={})=>({id,gameId:'qa-demo',target:'roblox',department:'development',type:'implementation',sourceRoot:game,responsibleFiles:[file],status:'queued',goal:'Improve scene behavior',...extra});
  const input={maxConcurrentTasks:4,tasks:[task('first',source),task('second',other),task('owner',source,{ownerDirective:true}),task('running',source,{status:'running'}),task('unknown',source,{goal:'bootstrap required'})]};
  const result=assignQueuedRegressionFiles(input,{repoRoot:root});
  assert.equal(result.assigned,2);
  const first=result.queue.tasks.find(x=>x.id==='first'),second=result.queue.tasks.find(x=>x.id==='second');
  assert.deepEqual(first.responsibleFiles,[source,local]);assert.deepEqual(second.responsibleFiles,[other,local]);
  assert.ok(first.evidence.includes('qa-auto-assigned:'+local));
  for(const id of ['owner','running','unknown'])assert.deepEqual(result.queue.tasks.find(x=>x.id===id).responsibleFiles,[source]);
  assert.equal(assignQueuedRegressionFiles(result.queue,{repoRoot:root}).changed,false);
  const queue={maxConcurrentTasks:4,tasks:[task('first',source),task('second',other)]};
  const reserved=reserveVibeTaskBatch(queue,{repoRoot:root,maxConcurrentTasks:4,policy:{},lane:'game-primary'});
  assert.equal(reserved.tasks.length,1,'existing responsible-file lock must prevent shared test concurrent edits');
  assert.ok(reserved.tasks[0].responsibleFiles.includes(local));
});
test('no matching game-local regression is recorded as unresolved, never a made-up assignment',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-qa-unresolved-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  execFileSync('git',['init','-q'],{cwd:root});
  const game='web-games/qa-demo',file=game+'/game.js';fs.mkdirSync(path.join(root,game),{recursive:true});fs.writeFileSync(path.join(root,file),'export const state=1;');
  execFileSync('git',['add','.'],{cwd:root});
  const queue={tasks:[{id:'change',gameId:'qa-demo',target:'web',department:'development',type:'implementation',sourceRoot:game,responsibleFiles:[file],status:'queued',goal:'Change behavior'}]};
  const result=assignQueuedRegressionFiles(queue,{repoRoot:root});
  assert.equal(result.assigned,0);assert.equal(result.unresolved,1);
  assert.deepEqual(result.queue.tasks[0].responsibleFiles,[file]);
  assert.ok(result.queue.tasks[0].evidence.includes('qa-auto-unresolved:'+file));
});
