// 파일명: qa/company-recovery-learning.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { enqueueRecovery, reviewRecovery, settleRecovery, recoveryVerificationMetrics, runRecoveryQueue } from '../tools/company-recovery-queue.mjs';
import { applySystemAiResults, normalizeSystemAiQueue } from '../tools/company-system-ai-queue.mjs';
import { escalateRecoveryCandidates } from '../tools/company-recovery-escalation.mjs';
import { promoteVerifiedRecoveryLearning } from '../tools/company-recovery-learning.mjs';
import { distillRecoveryCodePatterns } from '../tools/company-recovery-code-distillation.mjs';

test('recovery wake counts unique newly dispatched queued games and preserves active reservations',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const active={id:'active',status:'running',reservationId:'run:1',reservationRunId:'run',reservedAt:'2026-09-30T00:00:00Z',retries:2};
  const gameQueueInput={tasks:[
    {id:'old',status:'queued',evidence:['recovery-queue:historical']},
    {id:'repair',status:'failed',blocker:'runtime-failure'},
    {id:'queued-repair',status:'queued'},active,{id:'done',status:'done'},{id:'cancelled',status:'cancelled'}
  ]};
  const recoveryInput={tasks:[
    {id:'r1',status:'queued',recoveryOwner:'VIBE2_VIBE3',sourceTaskId:'repair',relatedTaskIds:['queued-repair','active','done','cancelled']},
    {id:'r2',status:'queued',recoveryOwner:'VIBE2_VIBE3',sourceTaskId:'repair'},
    {id:'old-r',status:'dispatched',recoveryOwner:'VIBE2_VIBE3',sourceTaskId:'old'}
  ]};
  const first=dispatchRecovery({gameQueueInput,recoveryInput});
  assert.deepEqual(first.gameRequeuedTaskIds,['repair','queued-repair']);
  const running=first.gameQueue.tasks.find(x=>x.id==='active');
  for(const key of ['status','reservationId','reservationRunId','reservedAt','retries'])assert.equal(running[key],active[key]);
  const second=dispatchRecovery({gameQueueInput:first.gameQueue,recoveryInput:first.recovery});
  assert.deepEqual(second.gameRequeuedTaskIds,[]);
  assert.equal(second.dispatched.length,0);
  assert.deepEqual(second.gameQueue,first.gameQueue);
  const systemOnly=dispatchRecovery({gameQueueInput,recoveryInput,route:'system-ai'});
  assert.deepEqual(systemOnly.gameRequeuedTaskIds,[]);
});

test('recovery escalation keeps identical records stable and saves substantive changes',()=>{
  const source={
    sourceQueue:'vibe',sourceTaskId:'stable-game',gameId:'stable-game',
    failureStage:'WEB_RUNTIME',failureSignature:'INPUT_ERROR',
    recoveryStrategy:'REPAIR_AND_REPLAY',verificationPlan:['RERUN_EXACT_FAILED_STAGE'],
    checkpoint:'revision-a',evidence:['failure-cause:INPUT_ERROR']
  };
  const initial=enqueueRecovery({tasks:[]},source);
  const original={...initial.queue,tasks:initial.queue.tasks.map(row=>({...row,updatedAt:'2026-01-01T00:00:00.000Z'}))};
  const same=enqueueRecovery(original,source);
  assert.equal(same.added,false);
  assert.equal(same.reactivated,false);
  assert.deepEqual(same.queue,original,'repeat wake must not rewrite updatedAt without a recovery change');

  const enriched=enqueueRecovery(same.queue,{...source,evidence:[...source.evidence,'exact-stage-reproduced:YES']});
  assert.ok(enriched.queue.tasks[0].evidence.includes('exact-stage-reproduced:YES'));
  assert.notEqual(enriched.queue.tasks[0].updatedAt,original.tasks[0].updatedAt,'new evidence must be persisted');

  const checkpoint=enqueueRecovery(enriched.queue,{...source,checkpoint:'revision-b',evidence:[...source.evidence,'exact-stage-reproduced:YES']});
  assert.equal(checkpoint.queue.tasks[0].checkpoint,'revision-b');
  assert.equal(checkpoint.queue.tasks[0].sourceMutationBaseline,'revision-b');

  const dispatched={...checkpoint.queue,tasks:checkpoint.queue.tasks.map(row=>({...row,status:'dispatched',updatedAt:'2026-01-01T00:00:00.000Z'}))};
  const reactivated=enqueueRecovery(dispatched,{...source,checkpoint:'revision-b'}, {reactivateDispatched:true});
  assert.equal(reactivated.reactivated,true);
  assert.equal(reactivated.queue.tasks[0].status,'queued');
  assert.ok(reactivated.queue.tasks[0].evidence.includes('recovery-reactivated-after-source-refailure'));
  assert.notEqual(reactivated.queue.tasks[0].updatedAt,dispatched.tasks[0].updatedAt);
});

test('recovery fast escalation with the same failed source has no semantic queue change',()=>{
  const task={id:'stable-failure',gameId:'forest',target:'web',status:'failed',
    sourceRoot:'web-games/forest',responsibleFiles:['web-games/forest/index.html'],
    failureStage:'WEB_RUNTIME',failureSignature:'SAME_EXACT_FAILURE',sourceRevision:'rev-one',
    evidence:['failure-cause:SAME_EXACT_FAILURE']};
  const first=escalateRecoveryCandidates({gameQueueInput:{tasks:[task]}});
  const stable={...first.queue,tasks:first.queue.tasks.map(row=>({...row,updatedAt:'2026-01-01T00:00:00.000Z'}))};
  const repeated=escalateRecoveryCandidates({gameQueueInput:{tasks:[task]},recoveryInput:stable});
  assert.deepEqual(repeated.queue,stable);
  assert.deepEqual(repeated.added,[]);
  const changed=escalateRecoveryCandidates({gameQueueInput:{tasks:[{...task,sourceRevision:'rev-two',evidence:[...task.evidence,'new-proof:YES']}]},recoveryInput:stable});
  assert.equal(changed.queue.tasks[0].checkpoint,'rev-two');
  assert.ok(changed.queue.tasks[0].evidence.includes('new-proof:YES'));
});

test('game recovery escalation uses the latest exact failure instead of historical cause markers',()=>{
  const gameQueueInput={tasks:[
    {id:'forest-current',gameId:'forest',target:'web',status:'failed',
      sourceRoot:'web-games/forest',responsibleFiles:['web-games/forest/index.html'],
      sourceRevision:'forest-verified-checkpoint',currentStep:'WEB_SETUP',
      blocker:'historical-input-failure',failureStage:'WEB_POST_PUBLICATION_PLAYTEST',
      failureSignature:'CURRENT_TOUCH_INPUT_FAILURE',
      evidence:['recovery-exact-stage:WEB_SETUP','failure-cause:historical-input-failure']},
    {id:'desert-current',gameId:'desert',target:'web',status:'failed',
      sourceRoot:'web-games/desert',responsibleFiles:['web-games/desert/index.html'],
      currentStep:'WEB_SETUP',blocker:'historical-input-failure',
      failureStage:'WEB_RUNTIME',failureSignature:'CURRENT_TOUCH_INPUT_FAILURE',
      evidence:['recovery-exact-stage:WEB_SETUP','failure-cause:historical-input-failure']}
  ]};
  const first=escalateRecoveryCandidates({gameQueueInput});
  assert.equal(first.added.length,2);
  assert.equal(first.queue.tasks.length,2);
  const forest=first.queue.tasks.find(row=>row.gameId==='forest');
  const desert=first.queue.tasks.find(row=>row.gameId==='desert');
  assert.equal(forest.failureStage,'WEB_POST_PUBLICATION_PLAYTEST');
  assert.equal(forest.failureSignature,'CURRENT_TOUCH_INPUT_FAILURE');
  assert.equal(forest.checkpoint,'forest-verified-checkpoint');
  assert.equal(forest.blastRadius,'single-task');
  assert.equal(desert.failureStage,'WEB_RUNTIME');
  assert.equal(desert.failureSignature,'CURRENT_TOUCH_INPUT_FAILURE');
  const again=escalateRecoveryCandidates({gameQueueInput,recoveryInput:first.queue});
  assert.equal(again.added.length,0);
  assert.equal(again.queue.tasks.length,2);
  const next=escalateRecoveryCandidates({gameQueueInput:{tasks:[{
    ...gameQueueInput.tasks[0],failureStage:'WEB_RUNTIME',
    failureSignature:'NEW_ANIMATION_BLOCK',evidence:[
      ...gameQueueInput.tasks[0].evidence,
      'recovery-exact-stage:WEB_POST_PUBLICATION_PLAYTEST',
      'failure-cause:CURRENT_TOUCH_INPUT_FAILURE'
    ]
  }]},recoveryInput:first.queue});
  assert.equal(next.added.length,1);
  const latest=next.queue.tasks.find(row=>row.failureSignature==='NEW_ANIMATION_BLOCK');
  assert.equal(latest.gameId,'forest');
  assert.equal(latest.failureStage,'WEB_RUNTIME');
  assert.equal(next.queue.tasks.filter(row=>row.sourceTaskId==='forest-current').length,2);
});

test('commercial source quarantine cannot be overridden by a newer ordinary failure signature',()=>{
  const result=escalateRecoveryCandidates({gameQueueInput:{tasks:[{
    id:'quarantined',gameId:'forest',target:'web',status:'failed',
    sourceRoot:'web-games/forest',responsibleFiles:['web-games/forest/index.html'],
    failureSignature:'NEW_ORDINARY_RUNTIME_ERROR',failureStage:'WEB_RUNTIME',
    evidence:['failure-cause:RAW_COMMERCIAL_EXPRESSION_COPY_DETECTED']
  }]}});
  assert.deepEqual(result.added,[]);
  assert.deepEqual(result.queue.tasks,[]);
});

test('third actual game recovery generation enters ROOT_CAUSE_MODE with original checkpoint',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const original={id:'forest-repeat',gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    responsibleFiles:['web-games/forest/index.html'],status:'failed',
    recoveryGeneration:3,sourceRevision:'known-good-forest',
    failureStage:'WEB_RUNTIME',failureSignature:'CURRENT_GAME_COLLISION_FAILURE',evidence:[]};
  const observed=escalateRecoveryCandidates({gameQueueInput:{tasks:[original]}});
  assert.equal(observed.added.length,1);
  const rec=observed.queue.tasks[0];
  assert.equal(rec.recurrenceCount,3);
  assert.equal(rec.failureStage,'WEB_RUNTIME');
  assert.equal(rec.failureSignature,'CURRENT_GAME_COLLISION_FAILURE');
  assert.equal(rec.checkpoint,'known-good-forest');
  const resumed=dispatchRecovery({recoveryInput:observed.queue,
    gameQueueInput:{tasks:[original]}});
  assert.equal(resumed.dispatched.length,1);
  assert.equal(resumed.gameQueue.tasks[0].repairMode,'ROOT_CAUSE_MODE');
  assert.equal(resumed.gameQueue.tasks[0].gameRepairContract.mode,'ROOT_CAUSE_MODE');
  assert.equal(resumed.gameQueue.tasks[0].sourceMutationBaseline,'known-good-forest');
  assert.ok(resumed.gameQueue.tasks[0].evidence.includes('game-repair-repeat-count:3'));
  const once=escalateRecoveryCandidates({gameQueueInput:{tasks:[{
    ...original,recoveryGeneration:0,recurrenceCount:1
  }]}});
  assert.equal(once.queue.tasks[0].recurrenceCount,1);
  const focused=dispatchRecovery({recoveryInput:once.queue,
    gameQueueInput:{tasks:[{...original,recoveryGeneration:0}]}});
  assert.equal(focused.gameQueue.tasks[0].repairMode,'FOCUSED_REPAIR');
});

test('three related tasks are not three recurrences of one game failure',()=>{
  const tasks=['a','b','c'].map(id=>({
    id:'forest-'+id,gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    responsibleFiles:['web-games/forest/index.html'],status:'failed',
    recoveryGeneration:0,recurrenceCount:1,sourceRevision:'forest-checkpoint',
    failureStage:'WEB_RUNTIME',failureSignature:'SHARED_INPUT_BLOCKER',evidence:[]
  }));
  const result=escalateRecoveryCandidates({gameQueueInput:{tasks}});
  assert.equal(result.added.length,1);
  assert.equal(result.queue.tasks[0].blastRadius,'portfolio:3');
  assert.equal(result.queue.tasks[0].relatedTaskIds.length,3);
  assert.equal(result.queue.tasks[0].recurrenceCount,1);
});

test('Windows game-source responsibility can never be assigned to System AI source writer',()=>{
  const row={id:'sys-game',gameId:'forest',status:'failed',
    sourceRoot:'roblox-games\\forest',
    responsibleFiles:['roblox-games\\forest\\server\\Game.server.luau'],
    failureStage:'ROBLOX_RUNTIME',failureSignature:'SCRIPT_RUNTIME_FAILURE',
    retries:3,blocker:'SCRIPT_RUNTIME_FAILURE'};
  const result=escalateRecoveryCandidates({systemAiQueueInput:{tasks:[row]}});
  assert.equal(result.added.length,1);
  assert.equal(result.queue.tasks[0].recoveryOwner,'VIBE2_VIBE3');
  assert.equal(result.queue.tasks[0].gameId,'forest');
});

test('generic cross-game failures retain separate game-source checkpoint recovery',()=>{
  const gameQueueInput={tasks:['g1','g2','g3'].map(id=>({
    id,gameId:id,status:'failed',target:'web',sourceRoot:'web-games/'+id,
    responsibleFiles:['web-games/'+id+'/index.html'],currentStep:'WEB_RUNTIME',
    sourceRevision:'checkpoint-'+id,blocker:'same-failure',evidence:['failure-cause:same-failure']
  }))};
  const result=escalateRecoveryCandidates({gameQueueInput});
  assert.equal(result.added.length,3);
  assert.equal(result.queue.tasks.length,3);
  for(const rec of result.queue.tasks){
    assert.equal(rec.blastRadius,'single-task');
    assert.equal(rec.recoveryOwner,'VIBE2_VIBE3');
    assert.deepEqual(rec.responsibleFiles,['web-games/'+rec.sourceTaskId+'/index.html']);
    assert.equal(rec.checkpoint,'checkpoint-'+rec.sourceTaskId);
    assert.ok(rec.evidence.includes('primary-ai-collaboration:REQUESTED'));
  }
});
test('generic System-AI failure signature does not group unrelated responsible files',()=>{
  const result=escalateRecoveryCandidates({
    systemAiQueueInput:{tasks:[
      {id:'a',status:'failed',retries:2,blocker:'system-ai-implementation-failed',responsibleFiles:['web-games/a/index.html']},
      {id:'b',status:'failed',retries:2,blocker:'system-ai-implementation-failed',responsibleFiles:['company-learning/marketing/b/latest.json']}
    ]}
  });
  assert.equal(result.added.length,2);
  assert.equal(result.queue.tasks.length,2);
  assert.deepEqual(new Set(result.queue.tasks.map(x=>x.sourceTaskId)),new Set(['a','b']));
  assert.ok(result.queue.tasks.every(x=>x.blastRadius==='single-task'));
});

test('repeated System-AI infrastructure failure creates one repair canary and gates the cohort',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const systemAiQueueInput={tasks:[
    {id:'sys-a',status:'failed',retries:2,blocker:'system-ai-infrastructure-contract-failed',responsibleFiles:['qa/a.test.mjs'],contextFiles:['game-catalog.json'],dependencies:[]},
    {id:'sys-b',status:'failed',retries:2,blocker:'system-ai-infrastructure-contract-failed',responsibleFiles:['qa/b.test.mjs'],contextFiles:['game-catalog.json'],dependencies:[]}
  ]};
  const escalated=escalateRecoveryCandidates({systemAiQueueInput});
  assert.equal(escalated.added.length,1);
  const rec=escalated.queue.tasks[0];
  assert.equal(rec.blastRadius,'shared-worker-contract:2');
  assert.deepEqual(rec.responsibleFiles,[
    'tools/company-system-ai-worker.mjs',
    '.github/workflows/company-system-ai-workers.yml',
    'qa/company-system-ai-worker.test.mjs',
    'qa/company-system-ai-supervision-loop.test.mjs'
  ]);
  const dispatched=dispatchRecovery({recoveryInput:escalated.queue,systemAiQueueInput});
  const repairTask=dispatched.systemAi.tasks.find(x=>x.id==='recovery-'+rec.id);
  assert.ok(repairTask);
  assert.equal(repairTask.status,'queued');
  assert.equal(repairTask.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.ok(repairTask.evidence.includes('primary-ai-collaboration:REQUESTED'));
  for(const id of ['sys-a','sys-b']){
    const task=dispatched.systemAi.tasks.find(x=>x.id===id);
    assert.equal(task.status,'queued');
    assert.ok(task.dependencies.includes(repairTask.id));
    assert.match(task.blocker,/shared-signature-canary-pending/);
  }
});

test('recovery dispatch reuses exact existing System-AI repair but preserves a distinct checkpoint',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const systemAiQueueInput={tasks:[
    {id:'sys-a',status:'failed',retries:2,blocker:'system-ai-infrastructure-contract-failed',responsibleFiles:['qa/a.test.mjs'],contextFiles:['game-catalog.json'],dependencies:[]},
    {id:'sys-b',status:'failed',retries:2,blocker:'system-ai-infrastructure-contract-failed',responsibleFiles:['qa/b.test.mjs'],contextFiles:['game-catalog.json'],dependencies:[]}
  ]};
  const escalated=escalateRecoveryCandidates({systemAiQueueInput});
  const firstRec=escalated.queue.tasks[0];
  const first=dispatchRecovery({recoveryInput:escalated.queue,systemAiQueueInput});
  const canonical=first.systemAi.tasks.find(x=>x.taskType==='bottleneck-repair');
  assert.ok(canonical);

  const secondRec={...firstRec,id:firstRec.id+'-second',status:'queued',createdAt:'2026-09-23T00:01:00Z',updatedAt:'2026-09-23T00:01:00Z'};
  const second=dispatchRecovery({recoveryInput:{tasks:[secondRec]},systemAiQueueInput:first.systemAi});
  const repairs=second.systemAi.tasks.filter(x=>x.taskType==='bottleneck-repair'&&x.status!=='cancelled');
  assert.equal(repairs.length,1);
  assert.equal(repairs[0].id,canonical.id);
  assert.ok(repairs[0].evidence.includes('system-ai-producer-dedupe:REUSED_EXISTING_REPAIR'));
  assert.ok(repairs[0].evidence.includes('recovery-queue:'+secondRec.id));
  for(const id of ['sys-a','sys-b']){
    const task=second.systemAi.tasks.find(x=>x.id===id);
    assert.ok(task.dependencies.includes(canonical.id));
    assert.equal(task.blocker,'shared-signature-canary-pending:'+canonical.id);
    assert.equal(task.dependencies.includes('recovery-'+secondRec.id),false);
  }
  assert.equal(second.recovery.tasks[0].status,'dispatched');

  const checkpointRec={...secondRec,id:firstRec.id+'-checkpoint',sourceMutationBaseline:'different-baseline',checkpoint:'different-baseline'};
  const checkpoint=dispatchRecovery({recoveryInput:{tasks:[checkpointRec]},systemAiQueueInput:second.systemAi});
  const checkpointRepairs=checkpoint.systemAi.tasks.filter(x=>x.taskType==='bottleneck-repair'&&x.status!=='cancelled');
  assert.equal(checkpointRepairs.length,2);
  assert.ok(checkpointRepairs.some(x=>x.id==='recovery-'+checkpointRec.id));
});

test('shared canary wait state never recursively creates another recovery',()=>{
  const result=escalateRecoveryCandidates({
    systemAiQueueInput:{tasks:[
      {id:'blocked-a',status:'queued',retries:4,blocker:'shared-signature-canary-pending:recovery-root',responsibleFiles:['tools/a.mjs']},
      {id:'blocked-b',status:'queued',retries:7,blocker:'shared-signature-canary-pending:recovery-root',responsibleFiles:['tools/b.mjs']},
      {id:'superseded',status:'queued',retries:9,blocker:'system-ai-duplicate-repair-superseded',lastOutcome:'SUPERSEDED_DUPLICATE_WORK',responsibleFiles:['tools/c.mjs']}
    ]}
  });
  assert.equal(result.added.length,0);
  assert.equal(result.reactivated.length,0);
  assert.equal(result.queue.tasks.length,0);
});

test('cancelled or completed tasks never re-enter recovery escalation from stale failure evidence',()=>{
  const result=escalateRecoveryCandidates({
    gameQueueInput:{tasks:[
      {id:'old-design-only',status:'cancelled',target:'unity',sourceRoot:'unity-games/old',recoveryGeneration:2,blocker:'production-authority-inactive:DESIGN_ONLY',evidence:['system-steward:retry-exhausted-regenerated:generation-2']},
      {id:'already-done',status:'done',target:'web',sourceRoot:'web-games/done',recoveryGeneration:3,blocker:'source-candidate-generation-failed',evidence:['failure-cause:source-candidate-generation-failed']}
    ]},
    systemAiQueueInput:{tasks:[
      {id:'sys-done',status:'done',retries:4,blocker:'system-ai-implementation-failed'}
    ]}
  });
  assert.equal(result.added.length,0);
  assert.equal(result.queue.tasks.length,0);
});

test('legacy broad recovery keeps its first checkpoint while unrelated games get scoped recovery',()=>{
  const existing=enqueueRecovery({tasks:[]},{
    sourceQueue:'vibe2',sourceTaskId:'g1',failureStage:'SOURCE_CANDIDATE_GENERATION',
    failureSignature:'source-candidate-generation-failed',blastRadius:'portfolio:3',
    relatedTaskIds:['g1','g2','g3'],
    recoveryStrategy:'RESUME_EXACT_FAILED_GAME_STAGE_WITH_VIBE2_VIBE3_AND_PRESERVE_VERIFIED_CHECKPOINT',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE']
  }).queue;
  const result=escalateRecoveryCandidates({
    gameQueueInput:{tasks:['g1','g2','g3'].map(id=>({
      id,gameId:id,status:'queued',target:'web',sourceRoot:'web-games/'+id,
      responsibleFiles:['web-games/'+id+'/index.html'],recoveryGeneration:1,
      evidence:['system-steward:failure-signature:source-candidate-generation-failed',
        'recovery-exact-stage:SOURCE_CANDIDATE_GENERATION']
    }))},
    recoveryInput:existing
  });
  assert.equal(result.added.length,2);
  assert.equal(result.queue.tasks.length,3);
  assert.equal(result.queue.tasks.find(t=>t.sourceTaskId==='g1').id,existing.tasks[0].id);
  for(const row of result.queue.tasks){
    assert.equal(row.failureSignature,'source-candidate-generation-failed');
    assert.equal(row.failureStage,'SOURCE_CANDIDATE_GENERATION');
    if(row.sourceTaskId!=='g1')assert.equal(row.blastRadius,'single-task');
  }
});
test('source refailure follows superseded duplicate to the dispatched canonical recovery',()=>{
  let existing=enqueueRecovery({tasks:[]},{
    id:'recovery-canonical',sourceQueue:'system-ai',sourceTaskId:'sys-impl',failureStage:'SYSTEM_AI_IMPLEMENTATION',
    failureSignature:'repeated-system-ai-implementation-failed',
    recoveryStrategy:'ASSIGN_SCOPED_SYSTEM_REPAIR_TO_SUPERVISED_SYSTEM_AI_AND_RERUN_EXACT_FAILED_CHECK',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE']
  }).queue;
  existing.tasks[0].status='dispatched';
  existing=enqueueRecovery(existing,{
    id:'recovery-duplicate',sourceQueue:'system-ai',sourceTaskId:'sys-impl',failureStage:'system-ai-implementation-failed',
    failureSignature:'system-ai-implementation-failed',evidence:['superseded-by:recovery-canonical'],
    recoveryStrategy:'ASSIGN_SCOPED_SYSTEM_REPAIR_TO_SUPERVISED_SYSTEM_AI_AND_RERUN_EXACT_FAILED_CHECK',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE']
  }).queue;
  existing.tasks.find(t=>t.id==='recovery-duplicate').status='cancelled-superseded-canonical-recovery';

  const failed=escalateRecoveryCandidates({
    systemAiQueueInput:{tasks:[{id:'sys-impl',status:'failed',retries:3,blocker:'system-ai-implementation-failed'}]},
    recoveryInput:existing
  });
  assert.equal(failed.added.length,0);
  assert.deepEqual(failed.reactivated,['recovery-canonical']);
  assert.equal(failed.queue.tasks.find(t=>t.id==='recovery-canonical').status,'queued');
  assert.equal(failed.queue.tasks.find(t=>t.id==='recovery-duplicate').status,'cancelled-superseded-canonical-recovery');
  assert(failed.queue.tasks.find(t=>t.id==='recovery-canonical').evidence.includes('recovery-reactivated-after-source-refailure'));

  const runningInput=JSON.parse(JSON.stringify(existing));
  const running=escalateRecoveryCandidates({
    systemAiQueueInput:{tasks:[{id:'sys-impl',status:'running',retries:3,blocker:'system-ai-implementation-failed'}]},
    recoveryInput:runningInput
  });
  assert.equal(running.reactivated.length,0);
  assert.equal(running.queue.tasks.find(t=>t.id==='recovery-canonical').status,'dispatched');
});

test('recovery learning requires deterministic pass and primary AI review',()=>{
  let q=enqueueRecovery({tasks:[]},{
    sourceQueue:'system-ai',sourceTaskId:'s1',failureStage:'MODEL_OUTPUT',
    failureSignature:'SYSTEM_AI_MODEL_JSON_MISSING',blastRadius:'single-task',
    recoveryStrategy:'FORCE_JSON_AND_RETRY',verificationPlan:['RERUN_EXACT_FAILED_STAGE']
  }).queue;
  q=settleRecovery(q,{id:q.tasks[0].id,outcome:'PASS',evidence:['exact-stage:PASS','regression:PASS']});
  const before=promoteVerifiedRecoveryLearning({recoveryInput:q,experienceInput:{version:3,records:[]}});
  assert.equal(before.added,0);
  q=reviewRecovery(q,{id:q.tasks[0].id,decision:'PASS',evidence:['primary-ai-diff-review:PASS']});
  const after=promoteVerifiedRecoveryLearning({recoveryInput:q,experienceInput:{version:3,records:[]}});
  assert.equal(after.added,1);
  assert.equal(after.experience.records[0].verified,true);
  assert.equal(after.experience.records[0].authority,'VERIFIED_RECOVERY_LEARNING');
});

test('verified recovery becomes mastery-eligible code pattern while external sources remain advisory',()=>{
  const recovery={tasks:[{
    id:'r1',status:'verified',primaryAiReview:'PASS',failureStage:'CACHE_STARTUP',
    failureSignature:'ollama cached binary path missing',recoveryStrategy:'VALIDATE_CACHE_AND_RUN_DIRECT_BINARY',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE','REGRESSION'],deterministicEvidence:['exact:PASS','regression:PASS'],
    evidence:['primary-ai-recovery-review:PASS']
  }]};
  const result=distillRecoveryCodePatterns({
    recoveryInput:recovery,
    libraryInput:{patterns:[]},
    authorizedSummary:{
      authority:'OWNER_ASSERTED_REUSE_REINTERPRETATION',gameId:'block-blast',
      packageFingerprint:'a'.repeat(64),learningDomains:['save-state-persistence'],
      reusablePatterns:['AUTHORIZED_SOURCE:save-state-persistence']
    },
    externalMemory:{positive:[{
      id:'ext',project:'reference',authority:'verified-memory-entry',
      sourceRevision:'sha256:'+'b'.repeat(64),tags:['external-black-box'],
      request:'verify launch input response process survival crash absence'
    }]}
  });
  const internal=result.patterns.filter(x=>x.authority==='VERIFIED_INTERNAL_RECOVERY_CODE_PATTERN');
  const external=result.patterns.filter(x=>x.authority!=='VERIFIED_INTERNAL_RECOVERY_CODE_PATTERN');
  assert.ok(internal.length>=2);
  assert.ok(internal.every(x=>x.independentQa==='PASS'&&x.masteryEligible===true&&x.rawCodeStored===false));
  assert.ok(external.length>=2);
  assert.ok(external.every(x=>x.masteryEligible===false&&x.rawCodeStored===false));
});

test('game-source recovery without explicit scoped files stays with Vibe',()=>{
  const result=escalateRecoveryCandidates({
    gameQueueInput:{tasks:[
      {id:'legacy-game',gameId:'legacy-game',status:'failed',target:'web',sourceRoot:'web-games/legacy-game',currentStep:'WEB_RUNTIME',blocker:'legacy-failure',evidence:['failure-cause:legacy-failure']}
    ]}
  });
  assert.equal(result.queue.tasks[0].recoveryOwner,'VIBE2_VIBE3');
});

test('requeued Vibe work carries the latest exact game failure without replacing unrelated game evidence',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const original={id:'forest-task',gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    responsibleFiles:['web-games/forest/index.html'],status:'failed',
    failureStage:'WEB_INPUT',failureSignature:'OLD_INPUT_FAILURE',
    sourceRevision:'verified-old-checkpoint',evidence:['recovery-exact-stage:WEB_INPUT']};
  const unrelated={id:'desert-task',gameId:'desert',target:'web',sourceRoot:'web-games/desert',
    responsibleFiles:['web-games/desert/index.html'],status:'queued',priority:'normal'};
  const rec={id:'forest-runtime-recovery',status:'queued',sourceQueue:'vibe2',
    sourceTaskId:original.id,relatedTaskIds:[unrelated.id],gameId:'forest',
    responsibleFiles:['web-games/forest/index.html'],recoveryOwner:'VIBE2_VIBE3',
    failureStage:'WEB_POST_PUBLICATION_PLAYTEST',failureSignature:'WEB_TOUCH_BLOCKED',
    recoveryStrategy:'RESUME_EXACT_FAILED_GAME_STAGE',evidence:[]};
  const result=dispatchRecovery({recoveryInput:{tasks:[rec]},gameQueueInput:{tasks:[original,unrelated]}});
  assert.equal(result.dispatched.length,1);
  const repaired=result.gameQueue.tasks[0];
  assert.equal(repaired.status,'queued');
  assert.equal(repaired.failureStage,'WEB_POST_PUBLICATION_PLAYTEST');
  assert.equal(repaired.failureSignature,'WEB_TOUCH_BLOCKED');
  assert.equal(repaired.sourceMutationBaseline,'verified-old-checkpoint');
  assert.ok(repaired.evidence.includes('recovery-exact-stage:WEB_POST_PUBLICATION_PLAYTEST'));
  assert.ok(repaired.evidence.includes('failure-cause:WEB_TOUCH_BLOCKED'));
  assert.deepEqual(result.gameQueue.tasks[1],unrelated);
});

test('scoped game-source recovery requeues the original Vibe task, never System AI source writing',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const original={id:'game-task',gameId:'demo',status:'failed',target:'roblox',
    sourceRoot:'roblox-games/demo',responsibleFiles:['roblox-games/demo/server/Game.server.luau'],
    contextFiles:['game-catalog.json'],goal:'repair exact failure',currentStep:'ROBLOX_RUNTIME',
    blocker:'runtime-failure',evidence:['failure-cause:runtime-failure']};
  const recovery=escalateRecoveryCandidates({gameQueueInput:{tasks:[original]}}).queue;
  const dispatched=dispatchRecovery({recoveryInput:recovery,gameQueueInput:{tasks:[original]},systemAiQueueInput:{tasks:[]}});
  assert.equal(dispatched.dispatched.length,1);
  assert.equal(dispatched.recovery.tasks[0].recoveryOwner,'VIBE2_VIBE3');
  assert.equal(dispatched.systemAi.tasks.length,0);
  const task=dispatched.gameQueue.tasks[0];
  assert.equal(task.status,'queued');
  assert.equal(task.sourceMutationRequired,true);
  assert.equal(task.gameRepairContract.prePatchReproductionRequired,true);
  assert.ok(task.evidence.some(value=>value.startsWith('recovery-queue:')));
});
test('legacy System AI game recovery migrates to Vibe root-cause mode without changing save or multiplayer rules',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const recovery={tasks:[{
    id:'r-game-root',status:'queued',sourceQueue:'vibe2',sourceTaskId:'game-task',
    gameId:'demo',responsibleFiles:['roblox-games/demo/server/Game.server.luau'],contextFiles:[],
    failureStage:'ROBLOX_RUNTIME',failureSignature:'network-sync-repeat',recoveryOwner:'SYSTEM_AI',
    recoveryStrategy:'ASSIGN_SCOPED_IMPLEMENTATION_REPAIR_TO_SUPERVISED_SYSTEM_AI_CANDIDATE_AND_RERUN_EXACT_FAILED_CHECK',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE'],recurrenceCount:3,
    evidence:['failure-cause:network-sync-repeat','multiplayer-sync','save-load']
  }]};
  const original={id:'game-task',gameId:'demo',status:'failed',responsibleFiles:['roblox-games/demo/server/Game.server.luau'],sourceRevision:'game-checkpoint'};
  const systemPass=dispatchRecovery({recoveryInput:recovery,gameQueueInput:{tasks:[original]},route:'system-ai'});
  assert.equal(systemPass.dispatched.length,0);
  const dispatched=dispatchRecovery({recoveryInput:systemPass.recovery,gameQueueInput:{tasks:[original]},route:'vibe'});
  assert.equal(dispatched.systemAi.tasks.length,0);
  assert.equal(dispatched.recovery.tasks[0].recoveryOwner,'VIBE2_VIBE3');
  const task=dispatched.gameQueue.tasks[0];
  assert.equal(task.repairMode,'ROOT_CAUSE_MODE');
  assert.equal(task.gameRepairContract.multiplayerLifecycleValidationRequired,true);
  assert.equal(task.gameRepairContract.multiplayerUserAssistanceRequired,false);
  assert.equal(task.gameRepairContract.multiplayerMinimumAutomatedClients,2);
  assert.equal(task.gameRepairContract.saveMigrationValidationRequired,true);
  assert.equal(task.sourceMutationBaseline,'game-checkpoint');
  assert.ok(task.evidence.includes('recovery-owner-routing:VIBE_GAME_SOURCE'));
});
test('Vibe-owned recovery task receives the same causal game repair contract',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const recovery={tasks:[{
    id:'r-vibe-game',status:'queued',sourceQueue:'vibe2',sourceTaskId:'game-task',
    gameId:'demo',failureStage:'WEB_RUNTIME',failureSignature:'multiplayer-repeat',recoveryOwner:'VIBE2_VIBE3',
    recoveryStrategy:'RESUME_EXACT_FAILED_GAME_STAGE_WITH_VIBE2_VIBE3_AND_PRESERVE_VERIFIED_CHECKPOINT',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE'],recurrenceCount:3,
    evidence:['failure-cause:multiplayer-repeat','multiplayer-sync']
  }]};
  const gameQueueInput={tasks:[{id:'game-task',gameId:'demo',status:'failed',responsibleFiles:['web-games/demo/index.html'],evidence:[]}]};
  const dispatched=dispatchRecovery({recoveryInput:recovery,gameQueueInput,systemAiQueueInput:{tasks:[]}});
  const task=dispatched.gameQueue.tasks.find(x=>x.id==='game-task');
  assert.equal(task.repairMode,'ROOT_CAUSE_MODE');
  assert.equal(task.userAssistanceRequired,false);
  assert.equal(task.gameRepairContract.multiplayerLifecycleValidationRequired,true);
  assert.equal(task.gameRepairContract.multiplayerUserAssistanceRequired,false);
  assert.equal(task.gameRepairContract.multiplayerMinimumAutomatedClients,2);
  assert.ok(task.evidence.includes('game-repair-user-assistance-required:NO'));
});

test('recovery queue uses unlimited causal repair and never terminal-fails from retry count',()=>{
  let q=enqueueRecovery({tasks:[]},{
    sourceQueue:'vibe2',sourceTaskId:'unlimited',failureStage:'TARGET_PLATFORM_RUNTIME',
    failureSignature:'runtime-repeat',recoveryStrategy:'REPAIR_AND_RERUN_EXACT_STAGE',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE'],maxRetries:0
  }).queue;
  const id=q.tasks[0].id;
  for(let i=0;i<12;i++)q=settleRecovery(q,{id,outcome:'FAIL',evidence:['attempt:'+i]});
  const row=q.tasks[0];
  assert.equal(row.status,'queued');
  assert.equal(row.retries,12);
  assert.equal(row.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(row.maxRetries,null);
});

test('legacy scoped recovery never creates unexecutable game-source System AI tasks',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const recovery={tasks:[{
    id:'r-unlimited',status:'queued',sourceQueue:'vibe2',sourceTaskId:'missing-source-task',
    gameId:'demo',responsibleFiles:['roblox-games/demo/server/Game.server.luau'],contextFiles:[],
    failureStage:'ROBLOX_RUNTIME',failureSignature:'runtime-repeat',recoveryOwner:'SYSTEM_AI',
    recoveryStrategy:'ASSIGN_SCOPED_IMPLEMENTATION_REPAIR_TO_SUPERVISED_SYSTEM_AI_CANDIDATE_AND_RERUN_EXACT_FAILED_CHECK',
    verificationPlan:['RERUN_EXACT_FAILED_STAGE'],evidence:[]
  }]};
  const missing=dispatchRecovery({recoveryInput:recovery,gameQueueInput:{tasks:[]},systemAiQueueInput:{tasks:[]}});
  assert.equal(missing.dispatched.length,0);
  assert.equal(missing.systemAi.tasks.length,0);
  assert.equal(missing.recovery.tasks[0].status,'queued');
  const original={id:'missing-source-task',gameId:'demo',status:'failed',
    sourceRevision:'exact-old-revision',responsibleFiles:['roblox-games/demo/server/Game.server.luau']};
  const resumed=dispatchRecovery({recoveryInput:missing.recovery,gameQueueInput:{tasks:[original]}});
  assert.equal(resumed.dispatched.length,1);
  assert.equal(resumed.recovery.tasks[0].recoveryOwner,'VIBE2_VIBE3');
  assert.equal(resumed.gameQueue.tasks[0].status,'queued');
  assert.equal(resumed.gameQueue.tasks[0].sourceMutationBaseline,'exact-old-revision');
});
test('System-AI normalization preserves unlimited causal repair only when explicitly requested',()=>{
  const q=normalizeSystemAiQueue({tasks:[
    {id:'recovery-task',status:'queued',retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null},
    {id:'ordinary-task',status:'queued',maxRetries:2}
  ]});
  const recovery=q.tasks.find(x=>x.id==='recovery-task');
  const ordinary=q.tasks.find(x=>x.id==='ordinary-task');
  assert.equal(recovery.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(recovery.maxRetries,null);
  assert.equal(ordinary.retryPolicy,'BOUNDED_RETRY');
  assert.equal(ordinary.maxRetries,2);
});

test('System-AI recovery failure requeues beyond ordinary retry limits',()=>{
  let q=normalizeSystemAiQueue({tasks:[{
    id:'recovery-task',status:'running',retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,retries:20
  }]});
  q=applySystemAiResults(q,[{taskId:'recovery-task',outcome:'FAIL',blocker:'same-cause',evidence:['exact-stage:FAIL']}]);
  const row=q.tasks[0];
  assert.equal(row.status,'queued');
  assert.equal(row.retries,21);
  assert.equal(row.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(row.maxRetries,null);
  assert.ok(row.evidence.includes('system-ai-retry:UNLIMITED_CAUSAL_REPAIR'));
});

test('repeated game-source recovery preserves source mutation baseline before native revalidation',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const original={id:'mutate-first',gameId:'demo',status:'failed',target:'roblox',
    sourceRoot:'roblox-games/demo',responsibleFiles:['roblox-games/demo/server/Game.server.luau'],
    sourceRevision:'baseline-sha',currentStep:'ROBLOX_RUNTIME',blocker:'same-signature',
    evidence:['failure-cause:same-signature']};
  const recovery=escalateRecoveryCandidates({gameQueueInput:{tasks:[original]}}).queue;
  const rec=recovery.tasks[0];
  assert.equal(rec.sourceMutationRequired,true);
  assert.equal(rec.sourceMutationBaseline,'baseline-sha');
  const dispatched=dispatchRecovery({recoveryInput:recovery,gameQueueInput:{tasks:[original]},systemAiQueueInput:{tasks:[]}});
  assert.equal(dispatched.systemAi.tasks.length,0);
  const task=dispatched.gameQueue.tasks[0];
  assert.equal(task.sourceMutationRequired,true);
  assert.equal(task.sourceMutationBaseline,'baseline-sha');
  assert.equal(task.gameRepairContract.impactRegressionRequired,true);
  assert.ok(task.evidence.includes('source-mutation-required:YES'));
});
test('System-AI mutation-required task rejects PASS without changed-file and source-mutation SHA evidence',()=>{
  let q=normalizeSystemAiQueue({tasks:[{
    id:'mutation-gate',status:'running',sourceMutationRequired:true,sourceMutationBaseline:'base',
    retryPolicy:'UNLIMITED_CAUSAL_REPAIR',retries:4
  }]});
  q=applySystemAiResults(q,[{taskId:'mutation-gate',outcome:'PASS',evidence:['verification:success']}]);
  const row=q.tasks[0];
  assert.equal(row.status,'queued');
  assert.equal(row.lastOutcome,'FAIL');
  assert.equal(row.blocker,'source-mutation-required-before-revalidation');
  assert.ok(row.evidence.includes('source-mutation-gate:BLOCKED_UNCHANGED_SOURCE_REVALIDATION'));
});

test('System-AI mutation-required task accepts verified candidate only with mutation evidence',()=>{
  let q=normalizeSystemAiQueue({tasks:[{
    id:'mutation-pass',status:'running',sourceMutationRequired:true,sourceMutationBaseline:'base',
    retryPolicy:'UNLIMITED_CAUSAL_REPAIR',retries:1
  }]});
  q=applySystemAiResults(q,[{
    taskId:'mutation-pass',outcome:'PASS',candidateBranch:'system-ai/candidate/x',pullRequestUrl:'https://example.invalid/pr/1',
    evidence:['changed-file:web-games/demo/index.html','source-mutation-sha:new-sha']
  }]);
  assert.equal(q.tasks[0].status,'awaiting-supervisor');
  assert.equal(q.tasks[0].lastOutcome,'PASS');
});

test('System-AI workflow disables unchanged-main shortcuts for mutation-required recovery',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-system-ai-workers.yml','utf8');
  assert.match(workflow,/SOURCE_MUTATION_REQUIRED/);
  assert.match(workflow,/SYSTEM_AI_SOURCE_MUTATION_REQUIRED_BEFORE_REVALIDATION/);
  assert.match(workflow,/source-mutation-sha:/);
  assert.match(workflow,/env\.SOURCE_MUTATION_REQUIRED != 'true'/);
});

test('verified external-learning application failure is automatically routed to exact Vibe game-source repair',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const task={id:'native-alpha',gameId:'alpha',status:'queued',target:'roblox',
    sourceRoot:'roblox-games/alpha',responsibleFiles:['roblox-games/alpha/client/Main.client.luau'],
    currentStep:'F0_SOURCE_PREFLIGHT',failureSignature:'VERIFIED_EXTERNAL_LEARNING_PARTIAL_APPLICATION',
    evidence:['failure-stage:F0_SOURCE_PREFLIGHT']};
  const escalated=escalateRecoveryCandidates({gameQueueInput:{tasks:[task]}});
  assert.equal(escalated.added.length,1);
  const recovery=escalated.queue.tasks[0];
  assert.equal(recovery.recoveryOwner,'VIBE2_VIBE3');
  assert.equal(recovery.failureSignature,'VERIFIED_EXTERNAL_LEARNING_PARTIAL_APPLICATION');
  assert.deepEqual(recovery.responsibleFiles,task.responsibleFiles);
  assert.ok(recovery.evidence.includes('system-ai-external-application-bottleneck:DETECTED'));
  const dispatched=dispatchRecovery({recoveryInput:escalated.queue,gameQueueInput:{tasks:[task]}});
  const repaired=dispatched.gameQueue.tasks[0];
  assert.equal(repaired.status,'queued');
  assert.equal(repaired.gameRepairContract.fullRegressionFanInRequired,true);
  assert.equal(dispatched.systemAi.tasks.length,0);
  assert.ok(repaired.evidence.some(x=>x.startsWith('recovery-queue:')));
  assert.ok(repaired.evidence.includes('system-ai-external-application-bottleneck:DETECTED'));
});

test('external learning failures stay game-local and system-code repair uses the supervised System AI',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const make=(id)=>({id,gameId:id,status:'failed',target:'roblox',sourceRoot:'roblox-games/'+id,
    responsibleFiles:['roblox-games/'+id+'/client/Main.client.luau'],blocker:'VERIFIED_EXTERNAL_LEARNING_MISSING'});
  const game=escalateRecoveryCandidates({gameQueueInput:{tasks:[make('alpha'),make('beta')]}});
  assert.equal(game.queue.tasks.length,2);
  assert.ok(game.queue.tasks.every(x=>x.blastRadius==='single-task'&&x.recoveryOwner==='VIBE2_VIBE3'));
  const system=escalateRecoveryCandidates({systemAiQueueInput:{tasks:[{
    id:'system-binding',status:'failed',retries:2,taskType:'bottleneck-repair',
    responsibleFiles:['tools/company-development-roblox-bootstrap.mjs'],
    failureSignature:'VERIFIED_EXTERNAL_LEARNING_NATIVE_SOURCE_STALE',
    blocker:'system-ai-implementation-failed'
  }]}});
  assert.equal(system.queue.tasks.length,1);
  const rec=system.queue.tasks[0];
  assert.equal(rec.recoveryOwner,'SYSTEM_AI');
  const dispatched=dispatchRecovery({recoveryInput:system.queue,systemAiQueueInput:{tasks:[{
    id:'system-binding',status:'failed',retries:2,taskType:'bottleneck-repair',
    responsibleFiles:['tools/company-development-roblox-bootstrap.mjs'],
    failureSignature:'VERIFIED_EXTERNAL_LEARNING_NATIVE_SOURCE_STALE'
  }]}});
  assert.equal(dispatched.systemAi.tasks.length,1);
  assert.deepEqual(dispatched.systemAi.tasks[0].responsibleFiles,['tools/company-development-roblox-bootstrap.mjs']);
});

test('unverified optional matching and commercial expression security findings cannot silently enter automatic external-learning repairs',()=>{
  const result=escalateRecoveryCandidates({gameQueueInput:{tasks:[
    {id:'optional',status:'queued',target:'unity',responsibleFiles:['unity-games/demo/Assets/Main.cs'],
      evidence:['existing-game-interface-auto-match:v1']},
    {id:'security',status:'failed',target:'unity',responsibleFiles:['unity-games/demo/Assets/Main.cs'],
      failureSignature:'RAW_COMMERCIAL_EXPRESSION_COPY_DETECTED'}
  ]}});
  assert.equal(result.queue.tasks.length,0);
});

test('fan-in package-review learning error is recovered immediately from the exact pending task',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const task={id:'fanin-alpha',gameId:'alpha',status:'queued',lastOutcome:'FAN_IN_REVIEW_BLOCKED_REQUEUE',
    target:'roblox',sourceRoot:'roblox-games/alpha',
    responsibleFiles:['roblox-games/alpha/client/Main.client.luau'],
    evidence:['role-result:review:BLOCKED','package-review-missing:VISUAL_GATE|VERIFIED_EXTERNAL_LEARNING_PARTIAL_APPLICATION']};
  const result=escalateRecoveryCandidates({gameQueueInput:{tasks:[task]}});
  assert.equal(result.added.length,1);
  assert.equal(result.queue.tasks[0].failureStage,'FAN_IN_REVIEW');
  assert.equal(result.queue.tasks[0].failureSignature,'VERIFIED_EXTERNAL_LEARNING_PARTIAL_APPLICATION');
  assert.equal(result.queue.tasks[0].recoveryOwner,'VIBE2_VIBE3');
  const dispatched=dispatchRecovery({recoveryInput:result.queue,gameQueueInput:{tasks:[task]}});
  assert.equal(dispatched.gameQueue.tasks[0].status,'queued');
  assert.ok(dispatched.gameQueue.tasks[0].evidence.some(x=>x.startsWith('recovery-queue:')));
  const stale=escalateRecoveryCandidates({gameQueueInput:{tasks:[{...task,lastOutcome:'DIFFERENT_TASK'}]}});
  assert.equal(stale.queue.tasks.length,0);
});


test('canonical deployment failures are scoped to a real game source and preserve the existing Vibe worker',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const run={
    name:'Unity Web Development Floor',path:'.github/workflows/unity-web-first-stage-build.yml',
    conclusion:'failure',id:38121720395,run_attempt:1,head_sha:'a'.repeat(40),
    head_branch:'main',display_title:'Unity Web Floor fantasy-survival',
    head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  const jobs={jobs:[{name:'build',conclusion:'failure',
    steps:[{name:'Mark Unity Web floor repair requirement',conclusion:'failure'}]}],
    failureMarkers:[
      'UNITY_WEB_REPAIR_FAILURE_STAGE=UNITY_WEB_CSHARP_COMPILE',
      'UNITY_WEB_REPAIR_FAILURE_SIGNATURE=UNITY_WEB_CSHARP_COMPILE_ERROR:Assets/Scripts/UnityWebFloorGame.cs:14:CS0246'
    ]};
  const catalog={games:[{id:'fantasy-survival',productionClass:'DEVELOPMENT_CONFIRMED'}]};
  const first=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs,catalogInput:catalog});
  assert.equal(first.added.length,1);
  assert.equal(first.owner,'VIBE2_VIBE3');
  assert.equal(first.gameId,'fantasy-survival');
  assert.deepEqual(first.queue.tasks[0].responsibleFiles,['unity-games/fantasy-survival/Assets/Scripts/UnityWebFloorGame.cs']);
  assert.equal(first.queue.tasks[0].maxRetries,null);
  assert.ok(first.queue.tasks[0].verificationPlan.includes('VERIFY_ACTUAL_DEPLOYMENT_RESULT'));
  const dispatched=dispatchRecovery({recoveryInput:first.queue,gameQueueInput:{tasks:[]},systemAiQueueInput:{tasks:[]}});
  // Unity is owner-held: diagnose the failure but do not schedule Unity builds.
  assert.equal(dispatched.gameQueue.tasks.length,0);
  assert.equal(dispatched.systemAi.tasks.length,0);
  assert.equal(dispatched.dispatched.length,0);
  assert.equal(dispatched.recovery.tasks[0].status,'queued');

});

test('canonical deployment failure diagnosis falls back to supervised system AI when source cannot be proven',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const run={
    name:'Company DEVELOPMENT_CONFIRMED Roblox Private Runtime Candidate Deployment',
    path:'.github/workflows/company-development-roblox-release-promotion.yml',
    id:38121720400,run_attempt:1,conclusion:'failure',head_sha:'b'.repeat(40),
    display_title:'Roblox publish · fantasy-survival · final',head_branch:'main',
    head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  const jobs={jobs:[{name:'deploy',conclusion:'failure',
    steps:[{name:'Deploy exact F0 passed Roblox artifact',conclusion:'failure'}]}]};
  const triaged=escalateDeploymentFailure({
    event:{workflow_run:run},jobsInput:jobs,catalogInput:{games:[{id:'fantasy-survival',productionClass:'DEVELOPMENT_CONFIRMED'}]}
  });
  assert.equal(triaged.owner,'SYSTEM_AI');
  assert.equal(triaged.queue.tasks.length,1);
  const rec=triaged.queue.tasks[0];
  assert.deepEqual(rec.responsibleFiles,['.github/workflows/company-development-roblox-release-promotion.yml']);
  assert.ok(rec.evidence.includes('deployment-release-gates:PRESERVED'));
  const dispatched=dispatchRecovery({recoveryInput:triaged.queue,gameQueueInput:{tasks:[]},systemAiQueueInput:{tasks:[]}});
  assert.equal(dispatched.gameQueue.tasks.length,0);
  assert.equal(dispatched.systemAi.tasks.length,1);
  assert.equal(dispatched.systemAi.tasks[0].retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(dispatched.systemAi.tasks[0].supervisorReviewRequired,true);
  assert.equal(dispatched.recovery.tasks[0].status,'dispatched');
});

test('deployment failure signals reject success, spoofed workflows and unrelated repositories',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const original={
    name:'Unity Web Development Floor',path:'.github/workflows/unity-web-first-stage-build.yml',
    conclusion:'failure',id:100,head_sha:'c'.repeat(40),display_title:'Unity Web Floor fantasy-survival',
    head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  for(const run of [
    {...original,conclusion:'success'},
    {...original,path:'.github/workflows/untrusted.yml'},
    {...original,head_repository:{full_name:'untrusted/repo'}},
    {...original,id:'$(injection)'},
    {...original,head_sha:'invalid'}
  ]){
    const result=escalateDeploymentFailure({event:{workflow_run:run}});
    assert.equal(result.queue.tasks.length,0);
    assert.equal(result.ignored,'NOT_VERIFIED_CANONICAL_DEPLOYMENT_FAILURE');
  }
  const unknown=escalateDeploymentFailure({event:{workflow_run:{
    ...original,name:'Vibe2 Candidate Release Gate',path:'.github/workflows/vibe2-candidate-release.yml',
    display_title:'Ambiguous unrelated publication'
  }},jobsInput:{jobs:[{name:'publish',conclusion:'failure',steps:[{name:'Cloudflare Pages deploy',conclusion:'failure'}]}]}});
  assert.equal(unknown.owner,'SYSTEM_AI');
  assert.equal(unknown.queue.tasks[0].gameId,null);
  assert.equal(unknown.queue.tasks[0].responsibleFiles[0],'.github/workflows/vibe2-candidate-release.yml');
});


test('ambiguous Unity Web build failures cannot mutate game source without exact failure evidence',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const run={
    name:'Unity Web Development Floor',path:'.github/workflows/unity-web-first-stage-build.yml',
    conclusion:'failure',id:38121720423,head_sha:'d'.repeat(40),
    display_title:'Unity Web Floor fantasy-survival',head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  const jobs={jobs:[{name:'build',conclusion:'failure',
    steps:[{name:'Mark Unity Web floor repair requirement',conclusion:'failure'}]}]};
  const catalogInput={games:[{id:'fantasy-survival',productionClass:'DEVELOPMENT_CONFIRMED'}]};
  const missingMarkers=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs,catalogInput});
  assert.equal(missingMarkers.owner,'SYSTEM_AI');
  assert.deepEqual(missingMarkers.queue.tasks[0].responsibleFiles,['.github/workflows/unity-web-first-stage-build.yml']);
  const publishMarker=escalateDeploymentFailure({event:{workflow_run:run},
    jobsInput:{...jobs,failureMarkers:['UNITY_WEB_REPAIR_FAILURE_STAGE=UNITY_WEB_BUILD_OR_READINESS']},catalogInput});
  assert.equal(publishMarker.owner,'SYSTEM_AI');
  const malformed=escalateDeploymentFailure({event:{workflow_run:run},
    jobsInput:{...jobs,failureMarkers:['UNITY_WEB_REPAIR_FAILURE_STAGE=$(curl evil)']},catalogInput});
  assert.equal(malformed.owner,'SYSTEM_AI');
});

test('fast recovery reuses canonical policies and listens to all three deployment surfaces',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-recovery-fast.yml',import.meta.url),'utf8');
  for(const name of ['Vibe2 Candidate Release Gate','Unity Web Development Floor',
    'Company DEVELOPMENT_CONFIRMED Roblox Private Runtime Candidate Deployment','Magic Forest Static Play']){
    assert.ok(workflow.includes('      - '+name));
  }
  assert.match(workflow,/git fetch --no-tags --depth=1 origin/);
  assert.match(workflow,/git reset --hard origin\/main/);
  assert.match(workflow,/node tools\/vibe2-queue-control\.mjs storage-unpack/);
  assert.match(workflow,/node --check tools\/company-recovery-dispatch\.mjs/);
  assert.match(workflow,/--deployment-event=\$GITHUB_EVENT_PATH/);
  assert.match(workflow,/node tools\/company-recovery-dispatch\.mjs --route=all/);
  assert.match(workflow,/unity-web.*?failure|UNITY_WEB_REPAIR_FAILURE_/s);
});

test('real Unity missing component exception targets its existing editor source, not the deployment workflow',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const run={
    name:'Unity Web Development Floor',path:'.github/workflows/unity-web-first-stage-build.yml',
    conclusion:'failure',id:38121720395,run_attempt:1,head_sha:'a'.repeat(40),
    head_branch:'main',display_title:'Unity Web Floor fantasy-survival',
    head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  const jobs={
    jobs:[{name:'build',conclusion:'failure',steps:[
      {name:'Build Unity Web',conclusion:'failure'},
      {name:'Mark Unity Web floor repair requirement',conclusion:'failure'}
    ]}],
    failureMarkers:['UNITY_WEB_REPAIR_FAILURE_STAGE=UNITY_WEB_BUILD_OR_READINESS',
      'UNITY_WEB_REPAIR_FAILURE_SIGNATURE=REPAIR_REQUIRED'],
    failureDiagnostics:{
      classification:'UNITY_MISSING_COMPONENT',
      sourceFiles:['unity-games/fantasy-survival/Assets/Editor/UnityWebFloorBuild.cs']
    }
  };
  const result=escalateDeploymentFailure({
    event:{workflow_run:run},jobsInput:jobs,
    catalogInput:{games:[{id:'fantasy-survival',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]}
  });
  assert.equal(result.owner,'VIBE2_VIBE3');
  assert.equal(result.added.length,1);
  assert.deepEqual(result.queue.tasks[0].responsibleFiles,
    ['unity-games/fantasy-survival/Assets/Editor/UnityWebFloorBuild.cs']);
  assert.ok(result.queue.tasks[0].failureSignature.includes('UNITY_MISSING_COMPONENT'));
  assert.ok(result.queue.tasks[0].evidence.includes('deployment-causal-error:UNITY_MISSING_COMPONENT'));
  const replay=escalateDeploymentFailure({
    event:{workflow_run:run},jobsInput:jobs,
    catalogInput:{games:[{id:'fantasy-survival',productionClass:'DEVELOPMENT_CONFIRMED'}]},
    recoveryInput:result.queue
  });
  assert.equal(replay.added.length,0);
  assert.equal(replay.queue.tasks.length,1);
});

test('Roblox F0 script failure scopes repair to existing game scripts, not unrelated deployments',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const run={
    name:'Company DEVELOPMENT_CONFIRMED Roblox F0 Source Preflight',
    path:'.github/workflows/company-development-roblox-headless-fast-mvp.yml',
    conclusion:'failure',id:38121720410,run_attempt:1,head_sha:'a'.repeat(40),
    display_title:'Roblox F0 · fantasy-survival',head_branch:'main',
    head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  const jobs={jobs:[{name:'verify',conclusion:'failure',
    steps:[{name:'Validate F0 source contract',conclusion:'failure'}]}]};
  const result=escalateDeploymentFailure({
    event:{workflow_run:run},jobsInput:jobs,
    catalogInput:{games:[{id:'fantasy-survival',productionClass:'DEVELOPMENT_CONFIRMED'}]}
  });
  assert.equal(result.owner,'VIBE2_VIBE3');
  assert.deepEqual(result.queue.tasks[0].responsibleFiles,[
    'roblox-games/fantasy-survival/server/Game.server.luau',
    'roblox-games/fantasy-survival/client/Game.client.luau'
  ]);
  assert.equal(result.queue.tasks[0].maxRetries,null);
});

test('single historical game-source task is handed to matching existing Vibe repair only',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const source='roblox-games/example/main.server.lua';
  const game={id:'example-roblox-repair',gameId:'example',target:'roblox',sourceRoot:'roblox-games/example',type:'implementation',status:'queued',evidence:[]};
  const legacy={id:'game-old-example',status:'queued',responsibleFiles:[source],dependencies:[]};
  const dependent={id:'sys-dependent',status:'queued',dependencies:[legacy.id]};
  const first=dispatchRecovery({route:'vibe',gameQueueInput:{tasks:[game]},systemAiQueueInput:{tasks:[legacy,dependent]}});
  assert.equal(first.systemAi.tasks[0].status,'blocked');
  assert.equal(first.systemAi.tasks[0].blocker,'vibe-game-repair-pending:'+game.id);
  assert.deepEqual(first.systemAi.tasks[1].dependencies,[legacy.id]);
  assert.ok(first.gameQueue.tasks[0].evidence.includes('legacy-recovery-source:'+source));
  assert.equal(first.gameQueue.tasks.length,1);
  const second=dispatchRecovery({route:'vibe',gameQueueInput:first.gameQueue,systemAiQueueInput:first.systemAi});
  assert.equal(second.gameQueue.tasks.length,1);
  assert.equal(second.systemAi.tasks[0].status,'blocked');
  assert.deepEqual(second.systemAi.tasks[1].dependencies,[legacy.id]);
  assert.deepEqual(second.gameQueue,first.gameQueue);
  assert.deepEqual(second.systemAi,first.systemAi);
});

test('owner approval, protected source, and paid-resource blockers cannot be bypassed by related game recovery',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const primary={id:'primary',gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    responsibleFiles:['web-games/forest/index.html'],status:'failed',priority:'normal'};
  const related={...primary,id:'related',status:'queued'};
  const rec={id:'restricted-rec',status:'queued',sourceQueue:'vibe2',
    sourceTaskId:primary.id,relatedTaskIds:[related.id],gameId:'forest',
    recoveryOwner:'VIBE2_VIBE3',responsibleFiles:['web-games/forest/index.html'],
    failureStage:'WEB_RUNTIME',failureSignature:'WEB_FAILED',recoveryStrategy:'EXACT_STAGE_REPAIR'};
  for(const field of ['requiresOwnerDecision','protectedChange','paidResourceRequired','securityReviewRequired','securityQuarantined']){
    const restrictedTask={...primary,[field]:true};
    const denied=dispatchRecovery({
      recoveryInput:{tasks:[rec]},gameQueueInput:{tasks:[restrictedTask,related]}
    });
    assert.deepEqual(denied.gameQueue.tasks,[restrictedTask,related]);
    assert.equal(denied.recovery.tasks[0].status,'queued');
    assert.deepEqual(denied.dispatched,[]);
    const restrictedRec={...rec,[field]:true};
    const deniedRec=dispatchRecovery({
      recoveryInput:{tasks:[restrictedRec]},gameQueueInput:{tasks:[primary,related]}
    });
    assert.deepEqual(deniedRec.gameQueue.tasks,[primary,related]);
    assert.equal(deniedRec.recovery.tasks[0].status,'queued');
  }
  const restrictedSibling={...related,requiresOwnerDecision:true};
  const mixed=dispatchRecovery({recoveryInput:{tasks:[rec]},
    gameQueueInput:{tasks:[primary,restrictedSibling]}});
  assert.deepEqual(mixed.gameRequeuedTaskIds,[primary.id]);
  assert.deepEqual(mixed.gameQueue.tasks[1],restrictedSibling);
});

test('Windows-style game source paths use the same strict scope guard',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const task={id:'forest-windows',gameId:'forest',target:'web',
    sourceRoot:'web-games\\forest',responsibleFiles:['web-games\\forest\\index.html'],
    status:'failed',priority:'normal'};
  const rec={id:'forest-windows-recovery',status:'queued',sourceQueue:'vibe2',
    sourceTaskId:task.id,gameId:'forest',recoveryOwner:'VIBE2_VIBE3',
    failureStage:'WEB_INPUT',failureSignature:'WEB_BLOCKED',
    recoveryStrategy:'EXACT_STAGE_REPAIR',responsibleFiles:['web-games\\forest\\index.html']};
  const valid=dispatchRecovery({recoveryInput:{tasks:[rec]},gameQueueInput:{tasks:[task]}});
  assert.equal(valid.dispatched.length,1);
  assert.deepEqual(valid.gameRequeuedTaskIds,[task.id]);
  const wrongGame={...rec,id:'spoofed-windows-game',
    responsibleFiles:['web-games\\desert\\index.html']};
  const denied=dispatchRecovery({recoveryInput:{tasks:[wrongGame]},gameQueueInput:{tasks:[task]}});
  assert.deepEqual(denied.dispatched,[]);
  assert.equal(denied.recovery.tasks[0].status,'queued');
  assert.deepEqual(denied.gameQueue.tasks,[task]);
});

test('game-local recovery rejects spoofed source roots and unrelated files within the same platform',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const primary={id:'forest-primary',gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    responsibleFiles:['web-games/forest/index.html'],status:'failed',priority:'normal',evidence:[]};
  const wrongRoot={...primary,id:'forest-wrong-root',sourceRoot:'web-games/desert',
    responsibleFiles:['web-games/desert/index.html'],status:'queued'};
  const wrongFile={...primary,id:'forest-wrong-file',
    responsibleFiles:['web-games/desert/index.html'],status:'queued'};
  const unrelatedFile={...primary,id:'forest-unrelated-file',
    responsibleFiles:['web-games/forest/unrelated.js'],status:'queued'};
  const matchedFile={...primary,id:'forest-matched-file',status:'queued'};
  const recovery={id:'forest-specific-recovery',status:'queued',sourceQueue:'vibe2',
    sourceTaskId:primary.id,relatedTaskIds:[
      wrongRoot.id,wrongFile.id,unrelatedFile.id,matchedFile.id
    ],gameId:'forest',recoveryOwner:'VIBE2_VIBE3',
    responsibleFiles:['web-games/forest/index.html'],failureStage:'WEB_INPUT',
    failureSignature:'WEB_INPUT_BLOCKED',recoveryStrategy:'EXACT_STAGE_REPAIR',evidence:[]};
  const input={tasks:[primary,wrongRoot,wrongFile,unrelatedFile,matchedFile]};
  const result=dispatchRecovery({recoveryInput:{tasks:[recovery]},gameQueueInput:input,route:'vibe'});
  assert.equal(result.dispatched.length,1);
  assert.deepEqual(result.gameRequeuedTaskIds,[primary.id,matchedFile.id]);
  assert.equal(result.gameQueue.tasks[0].priority,'critical');
  assert.deepEqual(result.gameQueue.tasks[1],wrongRoot);
  assert.deepEqual(result.gameQueue.tasks[2],wrongFile);
  assert.deepEqual(result.gameQueue.tasks[3],unrelatedFile);
  assert.equal(result.gameQueue.tasks[4].priority,'critical');
  assert.equal(result.gameQueue.tasks[4].sourceMutationRequired,true);
  assert.equal(result.gameQueue.tasks[4].failureStage,'WEB_INPUT');
  const replay=dispatchRecovery({recoveryInput:result.recovery,gameQueueInput:result.gameQueue,route:'vibe'});
  assert.deepEqual(replay.gameQueue,result.gameQueue);
  assert.deepEqual(replay.dispatched,[]);
});

test('a single game repairs only the failed platform lane, not its sibling platform',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const web={id:'forest-web',gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    responsibleFiles:['web-games/forest/index.html'],status:'failed',priority:'normal',evidence:[]};
  const roblox={id:'forest-roblox',gameId:'forest',target:'roblox',sourceRoot:'roblox-games/forest',
    responsibleFiles:['roblox-games/forest/server/Game.server.luau'],status:'queued',priority:'normal',evidence:[]};
  const recovery={id:'web-recovery',status:'queued',sourceQueue:'vibe2',sourceTaskId:web.id,
    relatedTaskIds:[roblox.id],gameId:'forest',recoveryOwner:'VIBE2_VIBE3',
    responsibleFiles:['web-games/forest/index.html'],failureStage:'WEB_RUNTIME',
    failureSignature:'WEB_STALL',recoveryStrategy:'EXACT_STAGE_REPAIR',evidence:[]};
  const result=dispatchRecovery({recoveryInput:{tasks:[recovery]},gameQueueInput:{tasks:[web,roblox]}});
  assert.equal(result.dispatched.length,1);
  assert.deepEqual(result.gameRequeuedTaskIds,[web.id]);
  assert.equal(result.gameQueue.tasks[0].status,'queued');
  assert.deepEqual(result.gameQueue.tasks[1],roblox);
  const reverse={...recovery,id:'roblox-recovery',sourceTaskId:roblox.id,
    relatedTaskIds:[web.id],responsibleFiles:['roblox-games/forest/server/Game.server.luau'],
    failureStage:'ROBLOX_RUNTIME',failureSignature:'ROBLOX_STALL'};
  const other=dispatchRecovery({recoveryInput:{tasks:[reverse]},gameQueueInput:{tasks:[web,roblox]}});
  assert.equal(other.dispatched.length,1);
  assert.deepEqual(other.gameQueue.tasks[0],web);
  assert.equal(other.gameQueue.tasks[1].priority,'critical');
  assert.deepEqual(other.gameRequeuedTaskIds,[roblox.id]);
});

test('mixed game or platform responsible files cannot trigger autonomous source recovery',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const task={id:'web-task',gameId:'forest',sourceRoot:'web-games/forest',target:'web',status:'failed'};
  const base={id:'mixed',status:'queued',sourceQueue:'vibe2',sourceTaskId:task.id,
    gameId:'forest',recoveryOwner:'VIBE2_VIBE3',failureStage:'WEB_RUNTIME',
    failureSignature:'WEB_STALL',recoveryStrategy:'EXACT_STAGE_REPAIR'};
  for(const responsibleFiles of [
    ['web-games/forest/index.html','web-games/desert/index.html'],
    ['web-games/forest/index.html','roblox-games/forest/server/Game.server.luau'],
    ['web-games/forest/../desert/index.html']
  ]){
    const result=dispatchRecovery({recoveryInput:{tasks:[{...base,responsibleFiles}]},
      gameQueueInput:{tasks:[task]}});
    assert.equal(result.dispatched.length,0);
    assert.equal(result.recovery.tasks[0].status,'queued');
    assert.deepEqual(result.gameQueue.tasks,[task]);
  }
});

test('active web game recovers its own failure without touching another game or a held game',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const forest={id:'forest-repair',gameId:'forest',target:'web',sourceRoot:'web-games/forest',
    type:'implementation',status:'failed',blocker:'WEB_INPUT_STALL',priority:'normal',
    responsibleFiles:['web-games/forest/index.html'],evidence:[]};
  const sibling={id:'desert-repair',gameId:'desert',target:'web',sourceRoot:'web-games/desert',
    type:'implementation',status:'queued',priority:'normal',evidence:[]};
  const held={id:'held-repair',gameId:'held',target:'web',sourceRoot:'web-games/held',
    type:'implementation',status:'queued',ownerDevelopmentHold:true,priority:'normal',evidence:[]};
  const recovery={id:'forest-recovery',status:'queued',gameId:'forest',sourceQueue:'vibe2',
    recoveryOwner:'VIBE2_VIBE3',sourceTaskId:forest.id,relatedTaskIds:[sibling.id,held.id],
    failureStage:'WEB_RUNTIME',failureSignature:'WEB_INPUT_STALL',
    recoveryStrategy:'RESUME_EXACT_FAILED_GAME_STAGE_WITH_VIBE2_VIBE3_AND_PRESERVE_VERIFIED_CHECKPOINT',
    responsibleFiles:['web-games/forest/index.html'],evidence:[]};
  const result=dispatchRecovery({route:'vibe',recoveryInput:{tasks:[recovery]},
    gameQueueInput:{tasks:[forest,sibling,held]}});
  assert.equal(result.recovery.tasks[0].status,'dispatched');
  assert.equal(result.gameQueue.tasks[0].status,'queued');
  assert.equal(result.gameQueue.tasks[0].priority,'critical');
  assert.equal(result.gameQueue.tasks[0].sourceMutationRequired,true);
  assert.ok(result.gameQueue.tasks[0].evidence.includes('recovery-exact-stage:WEB_RUNTIME'));
  assert.deepEqual(result.gameQueue.tasks[1],sibling);
  assert.deepEqual(result.gameQueue.tasks[2],held);
  assert.deepEqual(result.gameRequeuedTaskIds,[forest.id]);
  const again=dispatchRecovery({route:'vibe',recoveryInput:result.recovery,gameQueueInput:result.gameQueue});
  assert.deepEqual(again.gameQueue,result.gameQueue);
  assert.equal(again.dispatched.length,0);
});

test('web recovery cannot write another game or revive an owner hold',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const task={id:'forest-task',gameId:'forest',target:'web',sourceRoot:'web-games/forest',status:'queued'};
  const wrong={id:'bad-scope',status:'queued',gameId:'forest',recoveryOwner:'VIBE2_VIBE3',
    sourceTaskId:task.id,responsibleFiles:['web-games/desert/index.html']};
  const blocked=dispatchRecovery({recoveryInput:{tasks:[wrong]},gameQueueInput:{tasks:[task]}});
  assert.deepEqual(blocked.gameQueue.tasks,[task]);
  assert.equal(blocked.recovery.tasks[0].status,'queued');
  const held={...task,ownerDevelopmentStopped:true};
  const scoped={...wrong,id:'held-game',responsibleFiles:['web-games/forest/index.html']};
  const heldResult=dispatchRecovery({recoveryInput:{tasks:[scoped]},gameQueueInput:{tasks:[held]}});
  assert.deepEqual(heldResult.gameQueue.tasks,[held]);
  assert.equal(heldResult.recovery.tasks[0].status,'queued');
});

test('held web game recovery remains queued instead of reactivating it',async()=>{
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const web={id:'web-repair',gameId:'legacy-web',target:'web',sourceRoot:'web-games/legacy-web',type:'implementation',status:'queued',priority:'normal',ownerDevelopmentHold:true};
  const old={id:'game-legacy-web',status:'queued',responsibleFiles:['web-games/legacy-web/index.html']};
  const rec={id:'recovery-web',status:'queued',gameId:'legacy-web',recoveryOwner:'VIBE2_VIBE3',sourceTaskId:'web-repair',responsibleFiles:['web-games/legacy-web/index.html']};
  const result=dispatchRecovery({route:'vibe',gameQueueInput:{tasks:[web]},systemAiQueueInput:{tasks:[old]},recoveryInput:{tasks:[rec]}});
  assert.deepEqual(result.gameQueue.tasks,[web]);
  assert.deepEqual(result.systemAi.tasks,[old]);
  assert.equal(result.recovery.tasks[0].status,'queued');
  assert.deepEqual(result.gameRequeuedTaskIds,[]);
});

test('Studio asset audit binds only the unique existing game Studio task and keeps screenshot evidence',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const run={name:'Devloop Studio Capture',path:'.github/workflows/devloop-studio.yml',
    conclusion:'failure',id:42749091900,run_attempt:1,head_sha:'a'.repeat(40),
    head_branch:'main',display_title:'Devloop Studio Capture · mare-essentia · '+'a'.repeat(40),
    head_repository:{full_name:'hans1177/jaewoon-games'}};
  const studioTask={id:'mare-essentia-studio-evolution-roblox-presentation-v1',gameId:'mare-essentia',
    target:'roblox',assetProductionLane:true,status:'queued',priority:'normal',evidence:[]};
  const unrelated={...studioTask,id:'mare-essentia-cardart-roblox'};
  const jobs=sig=>({jobs:[{name:'capture',conclusion:'failure'}],studioMarkers:[
    'STUDIO_QA_GAME_ID=mare-essentia','STUDIO_QA_FAILURE_STAGE=STUDIO_GAME_RUNTIME',
    'STUDIO_QA_FAILURE_SIGNATURE='+sig]});
  for(const sig of ['STUDIO_ASSET_AUDIT_FAILED','STUDIO_FEATURE_AUDIT_FAILED']){
    const result=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs(sig),
      gameQueueInput:{tasks:[studioTask,unrelated]},catalogInput:{games:[]}});
    assert.equal(result.owner,'VIBE2_VIBE3');
    assert.deepEqual(result.queue.tasks[0].relatedTaskIds,[studioTask.id]);
    assert.deepEqual(result.queue.tasks[0].responsibleFiles,[]);
    const dispatched=dispatchRecovery({recoveryInput:result.queue,gameQueueInput:{tasks:[studioTask,unrelated]}});
    assert.equal(dispatched.dispatched.length,1);
    assert.equal(dispatched.gameQueue.tasks[0].priority,'critical');
    assert.ok(dispatched.gameQueue.tasks[0].evidence.some(x=>x.startsWith('studio-qa-checks:')));
    assert.deepEqual(dispatched.gameQueue.tasks[1],unrelated);
    assert.deepEqual(dispatched.gameRequeuedTaskIds,[studioTask.id]);
  }
  const verified={...studioTask,status:'verified',sourceRevision:run.head_sha,evidence:['signal-state:VERIFIED_CHECKPOINT','asset-quality-workload:v1:3500:2:old-lease']};
  const fresh=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs('STUDIO_ASSET_AUDIT_FAILED'),
    gameQueueInput:{tasks:[verified,unrelated]},catalogInput:{games:[]}});
  assert.equal(fresh.owner,'VIBE2_VIBE3');
  const reopened=dispatchRecovery({recoveryInput:fresh.queue,gameQueueInput:{tasks:[verified,unrelated]}});
  assert.deepEqual(reopened.gameRequeuedTaskIds,[verified.id]);
  assert.equal(reopened.gameQueue.tasks[0].status,'queued');
  assert.equal(reopened.gameQueue.tasks[0].lastOutcome,'STUDIO_ASSET_QUALITY_REOPENED');
  assert.ok(reopened.gameQueue.tasks[0].evidence.includes('asset-quality-workload:v1:3500:2:old-lease'));
  assert.ok(!reopened.gameQueue.tasks[0].evidence.includes('signal-state:VERIFIED_CHECKPOINT'));
  const wrongRevision=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs('STUDIO_ASSET_AUDIT_FAILED'),
    gameQueueInput:{tasks:[{...verified,sourceRevision:'b'.repeat(40)}]},catalogInput:{games:[]}});
  assert.equal(wrongRevision.owner,'SYSTEM_AI');
  const alreadySeen=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs('STUDIO_ASSET_AUDIT_FAILED'),
    gameQueueInput:{tasks:[{...verified,evidence:['studio-qa-run:'+run.id]}]},catalogInput:{games:[]}});
  assert.equal(alreadySeen.owner,'SYSTEM_AI');
  const activeDependent=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs('STUDIO_ASSET_AUDIT_FAILED'),
    gameQueueInput:{tasks:[verified,{...unrelated,status:'running',dependencies:[verified.id]}]},catalogInput:{games:[]}});
  assert.equal(activeDependent.owner,'SYSTEM_AI');
  const held=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs('STUDIO_ASSET_AUDIT_FAILED'),
    gameQueueInput:{tasks:[{...studioTask,ownerDevelopmentHold:true}]},catalogInput:{games:[]}});
  assert.equal(held.owner,'SYSTEM_AI');
  const forged=escalateDeploymentFailure({event:{workflow_run:{...run,display_title:'Unknown'}},
    jobsInput:jobs('STUDIO_ASSET_AUDIT_FAILED'),gameQueueInput:{tasks:[studioTask]},catalogInput:{games:[]}});
  assert.equal(forged.owner,'SYSTEM_AI');
});

// [실제 실행기 오류] E: 용량 부족은 게임 소스 변경이 아니라 기존 Studio 실행기 복구로 보낸다.
test('Studio checkout disk exhaustion is classified as infrastructure without game source mutation',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const sha='a'.repeat(40);
  const label='Devloop Studio Capture · mare-essentia · '+sha;
  const run={name:label,display_title:label,path:'.github/workflows/devloop-studio.yml',
    conclusion:'failure',id:44879935104,run_attempt:1,head_sha:sha,head_branch:'main',
    head_repository:{full_name:'hans1177/jaewoon-games'}};
  const jobs={jobs:[{name:'capture',conclusion:'failure',steps:[
    {name:'Free runner E drive space',conclusion:'success'},
    {name:'Run actions/checkout@v4',conclusion:'failure'}
  ]}],studioMarkers:[
    'STUDIO_QA_FAILURE_STAGE=STUDIO_EXECUTION',
    'STUDIO_QA_FAILURE_SIGNATURE=STUDIO_RUNNER_DISK_EXHAUSTED'
  ]};
  const result=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs,catalogInput:{games:[]}});
  assert.equal(result.owner,'SYSTEM_AI');
  assert.equal(result.queue.tasks[0].failureStage,'STUDIO_EXECUTION');
  assert.equal(result.queue.tasks[0].failureSignature,'STUDIO_RUNNER_DISK_EXHAUSTED');
  assert.deepEqual(result.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  assert.match(result.queue.tasks[0].goal,/at least 2 GB free on E/);
  assert.deepEqual(result.queue.tasks[0].relatedTaskIds,[]);
  const unconfirmed=escalateDeploymentFailure({event:{workflow_run:run},
    jobsInput:{jobs:jobs.jobs},catalogInput:{games:[]}});
  assert.notEqual(unconfirmed.queue.tasks[0].failureSignature,'STUDIO_RUNNER_DISK_EXHAUSTED');
  const capture=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  const recovery=fs.readFileSync('.github/workflows/vibe2-recovery-fast.yml','utf8');
  assert.match(capture,/STUDIO_QA_FAILURE_SIGNATURE=STUDIO_RUNNER_DISK_EXHAUSTED/);
  assert.match(recovery,/studioCheckout/);
  assert.match(recovery,/fatal: write error: No space left on device/);
});

// [공용 모션 복구] 기존 게임 회복과 분리하고 실제 실패 회차를 동일 동작 단위로 수집한다.
test('Studio common motion failure reaches canonical recovery without game source write authority',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const sha='a'.repeat(40);
  const label='Devloop Studio Capture · common-motion · WALK';
  const run={name:label,display_title:label,path:'.github/workflows/devloop-studio.yml',
    conclusion:'failure',id:46371582194,run_attempt:1,head_sha:sha,head_branch:'main',event:'push',
    head_repository:{full_name:'hans1177/jaewoon-games'}};
  const jobsInput={jobs:[{name:'capture',conclusion:'failure',steps:[
    {name:'Launch Studio, run script, capture frames',conclusion:'failure'}
  ]}]};
  const execute=(event,other={})=>escalateDeploymentFailure({event:{workflow_run:event},jobsInput,catalogInput:{games:[]},...other});
  const result=execute(run);
  assert.equal(result.owner,'SYSTEM_AI');
  assert.equal(result.gameId,null);
  const rec=result.queue.tasks[0];
  assert.equal(rec.failureSignature,'STUDIO_MOTION_CONVERSION_FAILED');
  assert.deepEqual(rec.responsibleFiles,['.github/workflows/devloop-studio.yml']);
  assert.ok(rec.contextFiles.includes('assets/roblox/common-motion-v1/RobloxCommonMotion.luau'));
  assert.ok(rec.evidence.includes('studio-motion-atom:WALK'));
  assert.ok(rec.goal.includes('read-only context'));
  assert.equal(execute(run,{recoveryInput:result.queue}).ignored,'EXACT_WORKFLOW_ATTEMPT_ALREADY_INGESTED');
  assert.equal(execute(run,{jobsInput:{jobs:[]}}).ignored,'STUDIO_MOTION_FAILED_JOB_UNVERIFIED');
  for(const invalid of [{head_branch:'candidate'},{display_title:'forged'},{event:'schedule'},{conclusion:'success'}])
    assert.equal(execute({...run,...invalid}).ignored,'NOT_VERIFIED_CANONICAL_DEPLOYMENT_FAILURE');
  const otherLabel='Devloop Studio Capture · common-motion · RUN';
  const other=execute({...run,id:46371582195,event:'workflow_dispatch',name:otherLabel,display_title:otherLabel},{recoveryInput:result.queue});
  assert.equal(other.queue.tasks.length,2);
  const recovery=fs.readFileSync('.github/workflows/vibe2-recovery-fast.yml','utf8');
  assert.ok(recovery.includes('||motionRun(run)'));
  assert.ok(recovery.includes('if(!motionRun(run)&&fields.slice(0,3)'));
});

test('Studio MCP PlayClient unreachable cannot become a game source repair',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const run={name:'Devloop Studio Capture',path:'.github/workflows/devloop-studio.yml',
    conclusion:'failure',id:42749091901,run_attempt:1,head_sha:'b'.repeat(40),
    head_branch:'main',display_title:'Devloop Studio Capture · mare-essentia · '+'b'.repeat(40),
    head_repository:{full_name:'hans1177/jaewoon-games'}};
  const result=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
    jobsInput:{jobs:[{name:'capture',conclusion:'failure'}],studioMarkers:[
      'STUDIO_QA_GAME_ID=mare-essentia','STUDIO_QA_FAILURE_STAGE=STUDIO_EXECUTION',
      'STUDIO_QA_FAILURE_SIGNATURE=STUDIO_MCP_PLAYCLIENT_UNREACHABLE']}});
  assert.equal(result.owner,'SYSTEM_AI');
  assert.deepEqual(result.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  assert.equal(result.queue.tasks[0].failureSignature,'STUDIO_MCP_PLAYCLIENT_UNREACHABLE');
  const workflow=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  assert.match(workflow,/STUDIO_MCP_PLAYCLIENT_UNREACHABLE/);
  assert.match(workflow,/ROBLOX_STUDIO_MCP_TOOL_ERROR:execute_luau:Network action .*Target is not reachable/);
});

test('Studio QA failure uses exact source evidence and canonical source intake before Vibe repair',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const run={
    name:'Devloop Studio Capture',path:'.github/workflows/devloop-studio.yml',
    conclusion:'failure',id:42749091011,run_attempt:1,head_sha:'a'.repeat(40),
    head_branch:'main',display_title:'Devloop Studio Capture · mare-essentia · '+'a'.repeat(40),
    head_repository:{full_name:'hans1177/jaewoon-games'}
  };
  const sourceFile='roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau';
  const jobs={jobs:[{name:'capture',conclusion:'failure',
    steps:[{name:'Launch Studio, run script, capture frames',conclusion:'failure'}]}],
    studioMarkers:[
      'STUDIO_QA_GAME_ID=mare-essentia',
      'STUDIO_QA_FAILURE_STAGE=STUDIO_GAME_SOURCE',
      'STUDIO_QA_FAILURE_SIGNATURE=STUDIO_OBSERVED_SOURCE_RUNTIME_ERROR',
      'STUDIO_QA_SOURCE_FILE='+sourceFile
    ]};
  const actualGitHubName={...run,name:run.display_title};
  const a=escalateDeploymentFailure({event:{workflow_run:actualGitHubName},jobsInput:jobs,catalogInput:{games:[]}});
  assert.equal(a.gameId,'mare-essentia');
  assert.equal(a.owner,'VIBE2_VIBE3');
  assert.deepEqual(a.queue.tasks[0].responsibleFiles,[sourceFile]);
  assert.equal(a.queue.tasks[0].failureStage,'STUDIO_GAME_SOURCE');
  const forgedRunName={...actualGitHubName,name:'Devloop Studio Capture · wrong-game · '+run.head_sha};
  assert.equal(escalateDeploymentFailure({event:{workflow_run:forgedRunName},jobsInput:jobs,catalogInput:{games:[]}}).ignored,
    'NOT_VERIFIED_CANONICAL_DEPLOYMENT_FAILURE');
  const dispatched=dispatchRecovery({recoveryInput:a.queue,gameQueueInput:{tasks:[]},systemAiQueueInput:{tasks:[]}});
  assert.equal(dispatched.gameQueue.tasks.length,1);
  assert.deepEqual(dispatched.gameQueue.tasks[0].responsibleFiles,[sourceFile]);
  assert.equal(dispatched.gameQueue.tasks[0].target,'roblox');
  const duplicate=escalateDeploymentFailure({event:{workflow_run:run},jobsInput:jobs,catalogInput:{games:[]},recoveryInput:a.queue});
  assert.equal(duplicate.added.length,0);
  assert.equal(duplicate.ignored,'EXACT_WORKFLOW_ATTEMPT_ALREADY_INGESTED');

  const runtime=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
    jobsInput:{...jobs,studioMarkers:[
      'STUDIO_QA_GAME_ID=mare-essentia',
      'STUDIO_QA_FAILURE_STAGE=STUDIO_GAME_RUNTIME',
      'STUDIO_QA_FAILURE_SIGNATURE=STUDIO_OBSERVED_RUNTIME_WARNINGS'
    ]}});
  assert.equal(runtime.owner,'SYSTEM_AI');
  assert.deepEqual(runtime.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  // [전체 검증] Studio 모델·이미지·미구현 기능 실패를 기존 복구 큐로 직접 연결한다.
  for (const signature of ['STUDIO_ASSET_AUDIT_FAILED','STUDIO_FEATURE_AUDIT_FAILED']) {
    const result=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
      jobsInput:{...jobs,studioMarkers:[
        'STUDIO_QA_GAME_ID=mare-essentia',
        'STUDIO_QA_FAILURE_STAGE=STUDIO_GAME_RUNTIME',
        'STUDIO_QA_FAILURE_SIGNATURE='+signature
      ]}});
    assert.equal(result.owner,'SYSTEM_AI');
    assert.equal(result.queue.tasks[0].failureSignature,signature);
    assert.deepEqual(result.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  }

  // [스튜디오 통신 장애] MCP 타임아웃은 게임 소스 오류로 처리하지 않는다.
  const timeout=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
    jobsInput:{...jobs,studioMarkers:[
      'STUDIO_QA_GAME_ID=mare-essentia',
      'STUDIO_QA_FAILURE_STAGE=STUDIO_EXECUTION',
      'STUDIO_QA_FAILURE_SIGNATURE=STUDIO_MCP_TOOL_TIMEOUT'
    ]}});
  assert.equal(timeout.owner,'SYSTEM_AI');
  assert.equal(timeout.queue.tasks[0].failureSignature,'STUDIO_MCP_TOOL_TIMEOUT');
  assert.deepEqual(timeout.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  // [실제 Studio 0장 캡처] 검사 실패 원인을 일반 워크플로 오류로 잃어버리지 않는다.
  for(const failureSignature of ['STUDIO_SCREENSHOTS_INCOMPLETE','STUDIO_SCREENSHOT_INVALID_IMAGE','STUDIO_GRAPHICS_DEVICE_LOST']){
    const missingFrames=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
      jobsInput:{...jobs,studioMarkers:['STUDIO_QA_GAME_ID=mare-essentia',
        'STUDIO_QA_FAILURE_STAGE=STUDIO_EXECUTION',
        'STUDIO_QA_FAILURE_SIGNATURE='+failureSignature]}});
    assert.equal(missingFrames.owner,'SYSTEM_AI');
    assert.equal(missingFrames.queue.tasks[0].failureSignature,failureSignature);
    assert.deepEqual(missingFrames.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  }
  const missing=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
    jobsInput:{...jobs,studioMarkers:jobs.studioMarkers.filter(v=>!v.startsWith('STUDIO_QA_SOURCE_FILE='))}});
  assert.equal(missing.owner,'SYSTEM_AI');
  assert.deepEqual(missing.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  const forged=escalateDeploymentFailure({event:{workflow_run:{...run,display_title:'Unrelated Capture'}},
    jobsInput:jobs,catalogInput:{games:[]}});
  assert.equal(forged.owner,'SYSTEM_AI');
  assert.equal(forged.gameId,null);
});
test('Studio QA evidence feeds the existing recovery queue and preserves reports before failure',()=>{
  const studio=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  const recovery=fs.readFileSync('.github/workflows/vibe2-recovery-fast.yml','utf8');
  assert.match(studio,/^name: Devloop Studio Capture$/m);
  assert.match(studio,/^run-name: \$\{\{ [^\r\n]*inputs\.backup_only && 'MYBOX Official Originals' \|\| 'Devloop Studio Capture' \}\} · /m);
  assert.match(studio,/STUDIO_QA_FAILURE_STAGE=\$qaStage/);
  assert.match(studio,/STUDIO_QA_FAILURE_SIGNATURE=\$qaSignature/);
  assert.match(studio,/STUDIO_MCP_TOOL_TIMEOUT/);
  assert.match(studio,/STUDIO_SYSTEM_DISK_SPACE_REQUIRED/);
  assert.match(studio,/ROBLOX_STUDIO_BUILD_TEMP_DRIVE=E/);
  assert.match(studio,/ROBLOX_STUDIO_PROCESS_TEMP_DRIVE=E/);
  assert.match(studio,/ROBLOX_STUDIO_E_RUNNER_TEMP_REQUIRED/);
  assert.match(studio,/ROBLOX_STUDIO_E_DRIVE_FREE_SPACE_REQUIRED/);
  assert.equal((studio.match(/\$env:TEMP = \$jobTemp/g)||[]).length,2);
  assert.equal((studio.match(/\$env:TMP = \$jobTemp/g)||[]).length,2);
  assert.match(studio,/AvailableFreeSpace -lt 2GB/);
  assert.match(studio,/STUDIO_OLD_ROBLOX_LOGS_CLEARED/);
  assert.match(studio,/Get-ChildItem -LiteralPath \$robloxLogRoot -File/);
  assert.match(studio,/\.LastWriteTime -lt \$cutoff/);
  assert.match(studio,/\.Extension -in @\('\.log','\.txt'\)/);
  assert.doesNotMatch(studio,/Remove-Item .*Roblox\\Versions|Remove-Item .*SavedPlaces/);
  assert.match(studio,/STUDIO_MCP_TRANSPORT_RETRY=FRESH_OFFICIAL_STUDIO_SESSION_ONCE/);
  assert.match(studio,/STUDIO_GRAPHICS_RETRY=OPENGL_SAME_SCENARIO_ONCE/);
  assert.match(studio,/CreationTimeUtc -ge \$attemptStart/);
  assert.match(studio,/\$knownLogs -notcontains \$_\.FullName/);
  assert.match(studio,/STUDIO_GRAPHICS_SETTINGS_RESTORED=YES/);
  assert.match(studio,/\$qaSignature = 'STUDIO_GRAPHICS_DEVICE_LOST'/);
  assert.match(studio,/if \(-not \$rpcStalled -and -not \$graphicsRetry\) \{ break \}/);
  assert.match(studio,/for \(\$studioAttempt = 1; \$studioAttempt -le 2; \$studioAttempt\+\+\)/);
  assert.match(studio,/if \(\$videoOnly -or \$studioAttempt -ge 2\) \{ break \}/);
  assert.match(studio,/\$rpcStalled = \$attemptErrors.Count -gt 0 -and/);
  assert.match(studio,/\[string\]\$_ -notmatch 'MCP timeout: tools\/call\|MCP process exited code=\|ROBLOX_STUDIO_MCP_TOOL_ERROR:execute_luau:Network action .*Target is not reachable'/);
  assert.match(studio,/STUDIO_SCRIPT_PROCESS_EXIT=\$studioNodeExitCode/);
  assert.match(studio,/Start-Process -FilePath \$studio -ArgumentList @\(\$env:MARE_PLACE\)/);
  assert.ok(studio.indexOf('STUDIO_MCP_TRANSPORT_RETRY=')<studio.indexOf('STUDIO_QA_FAILURE_STAGE=$qaStage'));
  assert.match(studio,/MCP timeout: tools\/call/);
  assert.match(studio,/STUDIO_QA_FAILED_EVIDENCE_PUBLISHED/);
  assert.match(studio,/STUDIO_SCRIPT_PROCESS_EXIT=\$studioNodeExitCode/);
  assert.match(studio,/STUDIO_REPORT_MISSING/);
  assert.match(studio,/STUDIO_REPORT_INVALID_JSON/);
  assert.match(studio,/WORKFLOW_FAILURE_DIAGNOSTIC_ONLY_NOT_STUDIO_PLAY/);
  assert.match(studio,/if \(\$studioNodeExitCode -ne 0\)/);
  assert.ok(studio.indexOf('PUBLISHED=$LASTEXITCODE')<studio.indexOf('STUDIO_QA_FAILED_EVIDENCE_PUBLISHED'));
  assert.match(recovery,/      - Devloop Studio Capture/);
  assert.match(recovery,/studioMarkers/);
  assert.match(recovery,/workflow_path/);
  assert.match(recovery,/STUDIO_BACKFILL_PREPARED=/);
  assert.match(recovery,/studio-backfill-\*\.event\.json/);
  assert.match(recovery,/--deployment-event=\$GITHUB_EVENT_PATH/);
});

 // [자가복구 측정] 실패 재시도와 검수 성공만 측정, 진행 중인 작업은 성공으로 간주하지 않는다.
test('recovery metrics exclude pending and fabricated unreviewed PASS evidence',()=>{
  const metrics=recoveryVerificationMetrics({tasks:[
    {id:'verified',status:'verified',primaryAiReview:'PASS',retries:2,
      deterministicEvidence:['exact-stage:PASS','regression:PASS'],failureSignature:'F1',failureStage:'F0'},
    {id:'pending',status:'awaiting-primary-ai-review',retries:1,
      deterministicEvidence:['causal-replay-status:EXECUTED_PASS'],failureSignature:'F2'},
    {id:'queued',status:'queued',retries:3,
      evidence:['causal-replay-prepatch-reproduced:YES','causal-replay-executed:YES',
        'causal-replay-status:EXECUTED_PASS','role-result:regression:PASS','role-result:review:PASS']}
  ]});
  assert.equal(metrics.reviewedPasses,1);
  assert.equal(metrics.pendingReview,1);
  assert.equal(metrics.failedAttempts,6);
  assert.equal(metrics.measuredAttempts,7);
  assert.equal(metrics.reviewedAttemptPassPct,14.29);
  assert.equal(metrics.replay.replayExecuted,0);
  assert.equal(metrics.replay.reviewedReplayEvidencePct,null);
  assert.equal(metrics.runtimeSuccessRatePct,null);
  assert.equal(metrics.externalRuntimeAttested,false);
});
test('recovery metrics require complete deterministic replay markers and reviewed regression',()=>{
  const evidence=['causal-replay-prepatch-reproduced:YES','causal-replay-executed:YES',
    'causal-replay-status:EXECUTED_PASS','role-result:regression:PASS','role-result:review:PASS'];
  const metrics=recoveryVerificationMetrics({tasks:[
    {id:'complete',status:'verified',primaryAiReview:'PASS',deterministicEvidence:evidence},
    {id:'partial',status:'verified',primaryAiReview:'PASS',deterministicEvidence:
      ['causal-replay-executed:YES','causal-replay-status:EXECUTED_PASS']},
    {id:'unreviewed',status:'awaiting-primary-ai-review',deterministicEvidence:evidence}
  ]});
  assert.equal(metrics.replay.prepatchReported,2);
  assert.equal(metrics.replay.replayExecuted,3);
  assert.equal(metrics.replay.replayPassReported,2);
  assert.equal(metrics.replay.replayReviewedWithRegression,1);
  assert.equal(metrics.replay.reviewedReplayEvidencePct,33.33);
  assert.equal(metrics.runtimeSuccessRatePct,null);
});
test('recovery summary preserves legacy counts and adds read-only measured evidence',()=>{
  const cwd=fs.mkdtempSync('recovery-metrics-');
  try{
    const file=cwd+'/queue.json';
    fs.writeFileSync(file,JSON.stringify({tasks:[
      {id:'queued',status:'queued',retries:2},
      {id:'reviewed',status:'verified',primaryAiReview:'PASS',deterministicEvidence:['stage:PASS']}
    ]}));
    const before=fs.readFileSync(file,'utf8');
    const result=runRecoveryQueue({command:'summary',queue:file});
    assert.deepEqual(result.counts,{queued:1,verified:1});
    assert.equal(result.metrics.reviewedPasses,1);
    assert.equal(result.metrics.failedAttempts,2);
    assert.equal(fs.readFileSync(file,'utf8'),before);
    assert.equal(recoveryVerificationMetrics({tasks:[]}).reviewedAttemptPassPct,null);
  }finally{fs.rmSync(cwd,{recursive:true,force:true});}
});

test('Studio 런타임 원인 미확정은 작업 배치 0건을 막되 게임 파일을 추정하지 않는다',async()=>{
  const {escalateDeploymentFailure}=await import('../tools/company-recovery-escalation.mjs');
  const {dispatchRecovery}=await import('../tools/company-recovery-dispatch.mjs');
  const sha='c'.repeat(40);
  const run={name:'Devloop Studio Capture',path:'.github/workflows/devloop-studio.yml',
    conclusion:'failure',id:42749129999,run_attempt:1,head_sha:sha,head_branch:'main',
    display_title:'Devloop Studio Capture · mare-essentia · '+sha,
    head_repository:{full_name:'hans1177/jaewoon-games'}};
  const result=escalateDeploymentFailure({event:{workflow_run:run},catalogInput:{games:[]},
    jobsInput:{jobs:[{name:'capture',conclusion:'failure'}],studioMarkers:[
      'STUDIO_QA_GAME_ID=mare-essentia',
      'STUDIO_QA_FAILURE_STAGE=STUDIO_GAME_RUNTIME',
      'STUDIO_QA_FAILURE_SIGNATURE=STUDIO_OBSERVED_RUNTIME_WARNINGS']}});
  assert.equal(result.owner,'SYSTEM_AI');
  assert.deepEqual(result.queue.tasks[0].responsibleFiles,['.github/workflows/devloop-studio.yml']);
  assert.ok(result.queue.tasks[0].goal.includes('do not treat unknown game source as an infrastructure defect'));
  assert.ok(result.queue.tasks[0].evidence.some(x=>x.startsWith('studio-qa-screenshots:')));
  const dispatched=dispatchRecovery({recoveryInput:result.queue,gameQueueInput:{tasks:[]},systemAiQueueInput:{tasks:[]}});
  assert.equal(dispatched.dispatched.length,1);
  assert.equal(dispatched.systemAi.tasks.length,1);
  assert.ok(dispatched.systemAi.tasks[0].responsibleFiles.every(x=>x==='.github/workflows/devloop-studio.yml'));
  assert.ok(dispatched.systemAi.tasks[0].responsibleFiles.every(x=>!x.endsWith('.luau')));
});

