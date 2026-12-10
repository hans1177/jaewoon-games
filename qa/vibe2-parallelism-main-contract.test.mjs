// 파일명: qa/vibe2-parallelism-main-contract.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {execFileSync} from 'node:child_process';
import {runInNewContext} from 'node:vm';

const runner=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
const core=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
const coreQa=fs.readFileSync('.github/workflows/vibe2-core-qa.yml','utf8');
const director=fs.readFileSync('.github/workflows/director-supervisor.yml','utf8');
const recoveryFast=fs.readFileSync('.github/workflows/vibe2-recovery-fast.yml','utf8');
const runtime=JSON.parse(fs.readFileSync('vibe2-runtime.json','utf8'));
const roadmap=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
const architecture=JSON.parse(fs.readFileSync('company-learning/company-architecture-map.json','utf8'));
const queue=JSON.parse(fs.readFileSync('.vibe2/queue.json','utf8'));
const control=JSON.parse(fs.readFileSync('.vibe2/parallelism-control.json','utf8'));

test('Recovery Fast coalesces redundant control wakes without serializing game-primary development',()=>{
  assert.match(recoveryFast,/concurrency:\n  group: vibe2-recovery-fast-control\n  cancel-in-progress: false/);
  assert.match(recoveryFast,/\n  recover:\n    runs-on: ubuntu-slim/);
  assert.match(recoveryFast,/company-recovery-dispatch\.mjs --route=all/);
  assert.match(recoveryFast,/with:\n\s+ref: main/);
  assert.match(recoveryFast,/git fetch --no-tags --depth=1 origin \+refs\/heads\/main:refs\/remotes\/origin\/main \+refs\/heads\/vibe2-unreal-core:refs\/remotes\/origin\/vibe2-unreal-core --quiet/);
  assert.match(recoveryFast,/git worktree add --no-checkout --detach \/tmp\/vibe2-recovery-control origin\/vibe2-unreal-core/);
  assert.match(recoveryFast,/git -C "\$control" config extensions\.worktreeConfig true/);
  assert.match(recoveryFast,/git -C "\$control" sparse-checkout set --no-cone --stdin/);
  assert.ok(recoveryFast.includes(String.raw`printf '%s\n' '/.vibe2/queue.json' '/.vibe2/system-ai-queue.json' '/.vibe2/recovery-queue.json' '/.vibe2/queue/'`));
  assert.doesNotMatch(recoveryFast,/sparse-checkout set --cone \.vibe2/);
  assert.match(recoveryFast,/VIBE2_RECOVERY_FAST_SPARSE=CONTROL_QUEUES_ONLY/);
  assert.match(recoveryFast,/git -C "\$control" checkout HEAD/);
  assert.match(recoveryFast,/\n  recover:\n    runs-on: ubuntu-slim\n(?:    #[^\n]+\n)?    timeout-minutes: 12/);
  assert.doesNotMatch(recoveryFast,/game-primary.*concurrency|F0.*concurrency|F9.*concurrency/i);
  assert.equal(roadmap.fixedAutonomousDevelopmentOperatingContract.repeatDevelopmentConcurrency.fixedSlots,128);
});

test('Recovery Fast skips no-op control writes but persists newly created or changed queues',()=>{
  // [큐 CAS 경합] 476개 작업을 매번 재포장하고 원격 브랜치에 밀어 넣던 무변경 루프를 막는다.
  const before=recoveryFast.indexOf('state_before="$(node -e "$semantic_queue_digest_js"');
  const after=recoveryFast.indexOf('state_after="$(node -e "$semantic_queue_digest_js"');
  const guard=recoveryFast.indexOf('if [ "$newly_created_queue_files" -eq 0 ] && [ "$state_before" = "$state_after" ]');
  const pack=recoveryFast.indexOf('storage-pack --queue=.vibe2/queue.json');
  assert.ok(before>=0&&after>before&&guard>after&&pack>guard);
  assert.match(recoveryFast,/newly_created_queue_files=1/);
  assert.match(recoveryFast,/VIBE2_RECOVERY_FAST_WRITE=NO_SEMANTIC_CHANGE/);
  assert.match(recoveryFast,/if git push origin HEAD:vibe2-unreal-core/);
  const source=recoveryFast.match(/^\s+semantic_queue_digest_js='([^'\n]+)'/m)?.[1];
  assert.ok(source&&source.includes('JSON.stringify(JSON.parse('));
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-recovery-semantic-'));
  try{
    const files=['queue.json','system-ai-queue.json','recovery-queue.json'].map(name=>path.join(root,name));
    for(let i=0;i<files.length;i++)fs.writeFileSync(files[i],JSON.stringify({version:1,tasks:[{id:'task-'+i,status:'queued'}]})+'\n');
    const digest=()=>execFileSync(process.execPath,['-e',source,...files],{encoding:'utf8'}).trim();
    const original=digest();
    assert.match(original,/^[a-f0-9]{64}$/);
    for(const file of files)fs.writeFileSync(file,JSON.stringify(JSON.parse(fs.readFileSync(file,'utf8')),null,2)+'\n');
    assert.equal(digest(),original,'JSON formatting must not trigger a control write');
    const recovery=JSON.parse(fs.readFileSync(files[2],'utf8'));
    recovery.tasks[0].status='requeued';
    fs.writeFileSync(files[2],JSON.stringify(recovery));
    assert.notEqual(digest(),original,'real recovery state must still persist');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('Recovery Fast stages only changed queues and keeps legacy migration and changed game queue packing',()=>{
  const guard=recoveryFast.indexOf('if [ "$game_queue_was_packed" = "1" ] && [ "$game_state_before" = "$game_state_after" ]; then');
  const pack=recoveryFast.indexOf('storage-pack --queue=.vibe2/queue.json');
  const stageGame=recoveryFast.indexOf('git add .vibe2/queue.json',pack);
  const stageSystem=recoveryFast.indexOf('git add .vibe2/system-ai-queue.json .vibe2/recovery-queue.json',pack);
  assert.ok(guard>=0&&pack>guard&&stageGame>pack&&stageSystem>stageGame);
  assert.match(recoveryFast,/game_queue_was_packed=.*queueStorage/);
  assert.match(recoveryFast,/game_state_before=.*semantic_queue_digest_js/);
  assert.match(recoveryFast,/game_state_after=.*semantic_queue_digest_js/);
  const block=recoveryFast.slice(guard,stageSystem).split('\n').map(line=>line.trim()).join('\n');
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-recovery-pack-'));
  try{
    for(const [packed,before,after,expected] of [['1','same','same',false],['1','before','after',true],['0','same','same',true]]){
      const output=execFileSync('bash',['-c',`set -e\nnode(){ echo PACK; }\ngit(){ echo STAGE_GAME; }\n${block}`],{cwd:root,encoding:'utf8',env:{...process.env,game_queue_was_packed:packed,game_state_before:before,game_state_after:after,GITHUB_WORKSPACE:root}});
      assert.equal(output.includes('PACK\n'),expected);
      assert.equal(output.includes('STAGE_GAME'),expected);
    }
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('Recovery Fast sparse control worktree checks out only the canonical queue and can commit state',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-recovery-sparse-'));
  const repo=path.join(root,'source');
  const control=path.join(root,'control');
  const git=(cwd,...args)=>execFileSync('git',['-C',cwd,...args],{encoding:'utf8',stdio:['ignore','pipe','pipe']});
  try{
    fs.mkdirSync(path.join(repo,'.vibe2','queue','active'),{recursive:true});
    fs.mkdirSync(path.join(repo,'.vibe2','queue','history'),{recursive:true});
    fs.mkdirSync(path.join(repo,'web-games','unrelated'),{recursive:true});
    fs.writeFileSync(path.join(repo,'.vibe2','queue.json'),'{"tasks":[]}\n');
    fs.writeFileSync(path.join(repo,'.vibe2','system-ai-queue.json'),'{"tasks":[]}\n');
    fs.writeFileSync(path.join(repo,'.vibe2','recovery-queue.json'),'{"tasks":[]}\n');
    fs.writeFileSync(path.join(repo,'.vibe2','queue','active','part.json'),'{"tasks":[]}\n');
    fs.writeFileSync(path.join(repo,'.vibe2','queue','history','part.json'),'{"tasks":[]}\n');
    fs.writeFileSync(path.join(repo,'.vibe2','coding-trace-ledger.json'),'{"entries":[1]}\n');
    fs.writeFileSync(path.join(repo,'.vibe2','experience.json'),'{"entries":[1]}\n');
    fs.writeFileSync(path.join(repo,'web-games','unrelated','index.html'),'<main>unchanged</main>\n');
    git(repo,'init','-q');
    git(repo,'config','user.name','Vibe Recovery QA');
    git(repo,'config','user.email','vibe-recovery-qa@example.invalid');
    git(repo,'add','-A');
    git(repo,'commit','-m','baseline');
    git(repo,'branch','vibe2-unreal-core');
    git(repo,'worktree','add','--no-checkout','--detach',control,'vibe2-unreal-core');
    git(control,'config','extensions.worktreeConfig','true');
    const queuePatterns=['/.vibe2/queue.json','/.vibe2/system-ai-queue.json','/.vibe2/recovery-queue.json','/.vibe2/queue/'];
    execFileSync('git',['-C',control,'sparse-checkout','set','--no-cone','--stdin'],{input:queuePatterns.join('\n')+'\n',encoding:'utf8'});
    git(control,'checkout','HEAD');
    assert.ok(fs.existsSync(path.join(control,'.vibe2','queue.json')));
    assert.ok(fs.existsSync(path.join(control,'.vibe2','queue','active','part.json')));
    assert.ok(fs.existsSync(path.join(control,'.vibe2','queue','history','part.json')));
    assert.ok(fs.existsSync(path.join(control,'.vibe2','system-ai-queue.json')));
    assert.ok(fs.existsSync(path.join(control,'.vibe2','recovery-queue.json')));
    assert.equal(fs.existsSync(path.join(control,'.vibe2','coding-trace-ledger.json')),false);
    assert.equal(fs.existsSync(path.join(control,'.vibe2','experience.json')),false);
    assert.equal(fs.existsSync(path.join(control,'web-games','unrelated','index.html')),false);
    assert.ok(fs.existsSync(path.join(repo,'web-games','unrelated','index.html')));
    fs.writeFileSync(path.join(control,'.vibe2','queue.json'),'{"tasks":[{"id":"recovered"}]}\n');
    git(control,'add','.vibe2/queue.json');
    git(control,'commit','-m','recovery-checkpoint');
    assert.match(git(control,'show','HEAD:.vibe2/queue.json'),/recovered/);
    assert.equal(git(control,'diff-tree','--no-commit-id','--name-only','-r','HEAD').trim(),'.vibe2/queue.json');
  }finally{
    fs.rmSync(root,{recursive:true,force:true});
  }
});

test('early fan-in review never suppresses new runnable worker reservations',()=>{
  const start=core.indexOf('early_review_run="$(cat /tmp/vibe2-early-review-run');
  const end=core.indexOf('node /tmp/vibe2-main/tools/vibe2-handoff.mjs --check',start);
  assert.ok(start>=0&&end>start);
  const block=core.slice(start,end);
  assert.match(block,/VIBE2_RESERVE_MODE=BATCH_EARLY_FAN_IN_PARALLEL/);
  assert.match(block,/VIBE2_RESERVE_CONTINUES_DURING_EARLY_FAN_IN=YES/);
  assert.match(block,/vibe2-queue-control\.mjs reserve-batch/);
  assert.doesNotMatch(block,/BATCH_EARLY_FAN_IN_DRAIN/);
  assert.doesNotMatch(block,/matrix:\[\]/);
});

test('repeat development is fixed at 128 while physical provider capacity and conflict safety remain',()=>{
  assert.equal(roadmap.fixedAutonomousDevelopmentOperatingContract.repeatDevelopmentConcurrency.fixedSlots,128);
  assert.equal(roadmap.ownerActiveDevelopmentScope20261009.gamePrimaryLogicalWorkers,128);
  assert.equal(roadmap.ownerActiveDevelopmentScope20261009.externalExecutionBatchMax,256);
  const wave=runtime.continuous.gamePrimaryExecutionWave;
  assert.equal(wave.maxActiveWorkers,128);
  assert.equal(wave.fixedRepeatDevelopmentSlots,128);
  assert.equal(wave.externalProviderMax,256);
  assert.equal(wave.directMainGameSourceWriteForbidden,true);
  assert.equal(wave.sourceWriteOnlyOnCandidateBranch,true);
  assert.equal(wave.fixedWaveBarrier,false);
  assert.equal(runtime.continuous.maxConcurrentGameTasks,256);
  assert.equal(runtime.adaptiveBackpressure.primaryReservationLimit,'FIXED_REPEAT_DEVELOPMENT_128');
  assert.equal(runtime.adaptiveBackpressure.primaryReservationDownshiftAllowed,false);
  assert.equal(runtime.coordination.gameWideLockForbidden,true);
  assert.equal(runtime.coordination.responsibleFileExclusive,true);
  assert.equal(runtime.coordination.sameFileParallelWrite,false);
  assert.equal(runtime.safety.queueResponsibleFileConflictProtectionRequired,true);
  assert.equal(queue.scheduling.responsibleFileExclusive,true);
  assert.equal(control.currentMax,256);
  assert.match(core,/VIBE2_GAME_PRIMARY_BASELINE_TARGET: '128'/);
  assert.match(core,/VIBE2_MAX_CONCURRENT_GAME_TASKS: '256'/);
  assert.match(core,/VIBE2_RESERVE_CONTRACT_REGRESSION=PASS/);
});

test('game-primary control work uses available latest capacity while push/manual reserve remains slim',()=>{
  const pool=runtime.continuous.gamePrimaryControlRunnerPool;
  assert.equal(pool.reserve,'ubuntu-slim');
  assert.equal(pool.fanInRefillReserve,'ubuntu-latest');
  assert.equal(pool.fanIn,'ubuntu-latest');
  assert.equal(pool.worker,'ubuntu-latest');
  assert.equal(pool.modelCache,'ubuntu-latest');
  assert.equal(pool.queueReservationAndStateFanInOnly,true);
  assert.equal(pool.heavyGameExecutionUnchanged,true);
  assert.match(core,/runs-on: \$\{\{ \(github\.event_name == 'repository_dispatch'/);
  assert.match(core,/vibe2-fanin-refill/);
  assert.match(core,/ubuntu-latest/);
  assert.match(core,/ubuntu-slim/);
  assert.match(core,/VIBE2_MODEL_CACHE_WARMUP_DECISION=SKIP_ASSET_WORKER_LOCAL_DECISION/);
  assert.match(core,/VIBE2_NATIVE_DCC_AUTHORING_STATUS=/);
  assert.equal(roadmap.ownerActiveDevelopmentScope20261009.ownerHeldTargets.includes('UNITY_ANDROID'),true);
});

test('director fallback wake reuses the canonical game-primary core without creating work',()=>{
  const fallback=runtime.continuous.directorGamePrimaryFallbackWake;
  assert.equal(fallback.enabled,true);
  assert.equal(fallback.dispatchTarget,'.github/workflows/vibe2-continuous-core.yml');
  assert.equal(fallback.existingQueuedTasksOnly,true);
  assert.equal(fallback.newSchedulerCreated,false);
  assert.equal(fallback.newQueueCreated,false);
  assert.equal(fallback.canonicalReservePathPreserved,true);
  assert.equal(fallback.activeNonPushCoreSuppressesFallbackDispatch,true);
  assert.equal(runtime.continuous.mainPushGamePrimaryWake.activeWakeCancellationForbidden,true);
  assert.equal(fallback.laneMax,128);
  assert.equal(fallback.vibe2CoreCompletionWakeDisabled,true);
  assert.match(director,/DIRECTOR_GAME_PRIMARY_FALLBACK_WAKE=DISPATCHED/);
  assert.match(director,/DIRECTOR_GAME_PRIMARY_FALLBACK_WAKE=SKIPPED_ACTIVE_CORE/);
  assert.match(director,/actions\/workflows\/vibe2-continuous-core\.yml\/dispatches/);
  assert.match(director,/VIBE2_STALE_UNSTARTED_MAIN_PUSH_GAME_PRIMARY_WAKE/);
});

test('reserve batch persists control state only through the explicit Vibe2 control root',()=>{
  const start=core.indexOf('      - name: Reserve conflict-free DAG batch');
  const end=core.indexOf('\n  worker:',start);
  assert.ok(start>=0&&end>start);
  const block=core.slice(start,end);
  assert.match(block,/control_root="\$GITHUB_WORKSPACE"/);
  assert.match(block,/vibe2-unreal-core/);
  assert.match(block,/VIBE2_RESERVE_RUNTIME_SNAPSHOT=PINNED_FIRST_ATTEMPT/);
  assert.match(block,/VIBE2_RESERVE_RUNTIME_SNAPSHOT=REUSED_RETRY/);
  assert.match(block,/VIBE2_CONTROL_OPTIMISTIC_RETRY_POLICY=UNBOUNDED/);
  assert.match(block,/VIBE2_CONTROL_OPTIMISTIC_RETRY_BACKOFF_SECONDS=/);
  assert.match(block,/VIBE2_CONTROL_OPTIMISTIC_RETRY_QUEUE_AUTHORITY=LATEST_CANONICAL_VIBE_QUEUE/);
  assert.doesNotMatch(block,/for state_attempt in 1 2 3 4 5/);
  assert.equal(runtime.continuous.reserveConcurrency.sharedQueueWriteRetryPolicy,'UNBOUNDED_WITH_CAPPED_BACKOFF');
  assert.equal(runtime.continuous.reserveConcurrency.sharedQueueWriteRetryAttempts,null);
  assert.equal(runtime.coordination.stateWritesSerialized,true);
});

test('24H pre-plan priority dispatch block stays valid Bash',()=>{
  const stepStart=runner.indexOf('      - name: Dispatch queued GAME_PRIMARY and independent asset work before full planning');
  const stepEnd=runner.indexOf('\n      - name: Plan from latest main and persist control queue',stepStart);
  assert.ok(stepStart>=0&&stepEnd>stepStart);
  const step=runner.slice(stepStart,stepEnd);
  const runMarker='        run: |\n';
  const runAt=step.indexOf(runMarker);
  assert.ok(runAt>=0);
  const shell=step.slice(runAt+runMarker.length)
    .split('\n')
    .map(line=>line.startsWith('          ')?line.slice(10):line)
    .join('\n')
    .replace(/\$\{\{[^\n]*?\}\}/g,'CI_EXPR');
  assert.doesNotThrow(()=>execFileSync('bash',['-n'],{input:shell,encoding:'utf8',stdio:['pipe','pipe','pipe']}));
});

test('reserve scheduling runs same-lane reserves in parallel and learning still defers before production under runner pressure',()=>{
  const reserve=runtime.continuous.reserveConcurrency;
  assert.equal(reserve.mode,'PARALLEL_RESERVE_OPTIMISTIC_SHARED_QUEUE_WRITE');
  assert.equal(reserve.crossLaneGlobalReserveLock,false);
  assert.equal(reserve.sameLaneReserveSerialization,false);
  assert.equal(reserve.reserveJobsParallel,true);
  assert.equal(reserve.serializationScope,'ATOMIC_SHARED_STATE_WRITE_CRITICAL_SECTION_ONLY');
  assert.equal(reserve.gamePrimaryExternalBoundary,256);
  assert.equal(reserve.sharedQueueWriteRetryPolicy,'UNBOUNDED_WITH_CAPPED_BACKOFF');
  const learning=runtime.continuous.executionLanes.LEARNING_IDLE;
  assert.equal(learning.productionMayNotWaitForLearningReserve,true);
  assert.equal(learning.pressureObservationFailureDefersLearning,true);
  assert.match(core,/VIBE2_CONTROL_OPTIMISTIC_RETRY_POLICY=UNBOUNDED/);
  assert.match(core,/VIBE2_ASSET_ATOMIC_CALLBACK_PRESSURE_GUARD=ENABLED/);
  assert.doesNotMatch(core,/VIBE2_ASSET_ATOMIC_CALLBACK_PRESSURE_BYPASS=YES/);
  assert.equal(runtime.continuous.gamePrimaryExecutionWave.fixedWaveBarrier,false);
  assert.equal(runtime.coordination.sameFileParallelWrite,false);
});

test('stale main push wake rebases to latest main before expensive reserve work without cancelling active game workers',()=>{
  const wake=runtime.continuous.mainPushGamePrimaryWake;
  assert.equal(wake.enabled,true);
  assert.equal(wake.freshnessGateBeforeContractPreflight,true);
  assert.equal(wake.staleWakeMayWriteControlState,false);
  assert.equal(wake.staleWakeMayStartGameWorker,false);
  assert.equal(wake.runningOrCompletedGameWorkerCancellation,false);
  assert.equal(wake.activeWakeCancellationForbidden,true);
  assert.equal(wake.usesExistingReservePath,true);
  assert.equal(wake.duplicateWakeSignalsCoalesced,true);
  assert.equal(wake.concurrencyGroup,'vibe2-main-push-game-primary-wake');
  assert.equal(wake.concurrencyScope,'SAME_MAIN_REVISION_ONLY');
  assert.equal(wake.newMainWaitsForOlderWorkerCohort,false);
  assert.ok(core.includes("format('{0}-{1}', 'vibe2-main-push-game-primary-wake', github.sha)"));
  assert.equal(wake.staleUnstartedWakeDrain,'.github/workflows/director-supervisor.yml::VIBE2_STALE_UNSTARTED_MAIN_PUSH_GAME_PRIMARY_WAKE');
  assert.match(core,/GAME_PRIMARY_MAIN_PUSH_WAKE/);
  assert.match(core,/cancel-in-progress: false/);
  assert.match(director,/VIBE2_STALE_UNSTARTED_MAIN_PUSH_GAME_PRIMARY_WAKE/);
  assert.equal(runtime.coordination.sameFileParallelWrite,false);
});

test('24H asset planning keeps source integrity QA without serializing full product QA',()=>{
  const start=runner.indexOf('      - name: Plan from latest main and persist control queue');
  const end=runner.indexOf('      - name: Read queue continuation state',start);
  assert.ok(start>=0&&end>start);
  const plan=runner.slice(start,end);
  const scoped=plan.split('\n').find(line=>line.includes('--test-name-pattern=')&&line.includes('qa/vibe2-native-asset-production.test.mjs'));
  assert.ok(scoped,'the canonical planner must keep asset source checks');
  const pattern=scoped.match(/--test-name-pattern='([^']+)'/)?.[1];
  assert.ok(pattern,'bounded native asset source pattern required');
  const selected=new RegExp(pattern);
  const cases=[...fs.readFileSync('qa/vibe2-native-asset-production.test.mjs','utf8').matchAll(/^test\('([^']+)'/gm)].map(row=>row[1]);
  assert.ok(cases.filter(name=>selected.test(name)).length>=10,'retain real asset, rig and material checks');
  assert.ok(selected.test('licensed FBX motion enters the unified internal asset library without provider-specific routing'));
  assert.ok(selected.test('GLB production inspection measures transformed geometry and ground pivot for static props'));
  assert.equal(selected.test('fantasy-survival development-confirmed Unity can receive P0 weather work only through owner-authorized company status'),false);
  assert.doesNotMatch(plan,/\bnode --test qa\/vibe2-native-asset-production\.test\.mjs/);
  assert.match(coreQa,/node --test qa\/vibe2-native-asset-production\.test\.mjs/,'independent full native QA remains mandatory');
  assert.match(plan,/VIBE2_24H_NATIVE_ASSET_PREFLIGHT=SCOPED_SOURCE_INTEGRITY_FULL_QA_REMAINS_IN_CORE/);
  assert.match(plan,/node tools\/company-constitution-enforcer\.mjs --phase=24h-planner/);
});
test('24h runner keeps asset lane independent from generic repository runner pressure',()=>{
  assert.equal(roadmap.assetProductionParallelContract?.parallelism?.assetDevelopmentRunnerCapacityIndependentFromGamePrimary,true);
  assert.equal(roadmap.assetProductionParallelContract?.parallelism?.assetDevelopmentPhysicalRunnerPoolSeparated,true);
  assert.match(runner,/asset_development_active/);
  assert.match(runner,/asset_development_queued/);
  assert.match(runner,/asset_development_refill_ready/);
  assert.match(runner,/VIBE2_24H_ASSET_RESERVATION_PROBE=PASS/);
  assert.match(runner,/VIBE2_24H_ASSET_RECLAIMABLE_RUNS=/);
  assert.match(runner,/const reclaimableAssetRuns=new Set/);
  assert.match(runner,/const activeAssetRows=tasks\.filter/);
  assert.match(runner,/VIBE2_ASSET_DEVELOPMENT_RECLAIMABLE_RESERVATIONS=/);
  assert.match(runner,/activeAssetRows\.filter\(t=>!reclaimableAssetRuns\.has\(String\(t\.reservationRunId\|\|''\)\.trim\(\)\)\)\.length/);
  const assetStart=runner.indexOf('\n  asset_development:\n');
  const assetEnd=runner.indexOf('\n  learning_idle:',assetStart);
  assert.ok(assetStart>=0&&assetEnd>assetStart);
  const assetBlock=runner.slice(assetStart,assetEnd);
  assert.doesNotMatch(assetBlock,/runner_pressure/);
  assert.match(assetBlock,/needs\.plan\.outputs\.asset_development_refill_ready == 'YES' && \(needs\.plan\.outputs\.asset_development_queued != '0' \|\| needs\.plan\.outputs\.asset_development_active != '0'\)/);
  assert.match(assetBlock,/execution_lane: asset-development/);
  assert.match(assetBlock,/lane_max: '63'/);
  assert.equal(roadmap.assetProductionParallelContract?.parallelism?.assetDevelopmentLaneMax,63);
  const qualityFirst=roadmap.assetProductionParallelContract?.parallelism?.qualityFirstDevelopment||{};
  assert.equal(qualityFirst.concurrentSlots,63);
  assert.equal(qualityFirst.qualityBeforeVolume,true);
  assert.equal(qualityFirst.sameFileParallelForbidden,true);
  assert.equal(qualityFirst.actualRuntimeAndBeforeAfterRequiredForQualityPass,true);
  assert.doesNotMatch(core,/VIBE2_ASSET_FIXED_RUNNER_SLOTS/);
  const workerStart=core.indexOf('\n  worker:\n');
  const workerEnd=core.indexOf('\n  fan_in:',workerStart);
  assert.ok(workerStart>=0&&workerEnd>workerStart);
  const workerBlock=core.slice(workerStart,workerEnd);
  assert(workerBlock.includes("max-parallel: ${{ (inputs.execution_lane || github.event.client_payload.execution_lane || 'game-primary') == 'asset-development' && 63 || 256 }}"));
  assert(workerBlock.includes('VIBE2_ASSET_QUALITY_WORK_BUDGET_MINUTES=60'));
  assert(workerBlock.includes('VIBE2_ASSET_PARALLEL_EXECUTION_MAX=63'));
  assert(workerBlock.includes('VIBE2_ASSET_PARALLEL_EXECUTION_MODE=DISTINCT_SAFE_TASKS_UP_TO_LANE_MAX'));
  assert.match(core,/Event-driven fan-in refill fallback/);
  assert.match(core,/VIBE2_EVENT_DRIVEN_REFILL=FANIN_REPOSITORY_DISPATCH/);
});

test('Core QA skips duplicate heavy suites only for dedicated parallelism workflow-only changes',()=>{
  const scopeStart=coreQa.indexOf('\n  scope:\n');
  const scopeEnd=coreQa.indexOf('\n  test:\n',scopeStart);
  assert.ok(scopeStart>=0&&scopeEnd>scopeStart);
  const scopeBlock=coreQa.slice(scopeStart,scopeEnd);
  assert.match(scopeBlock,/Resolve impact-scoped Core QA work/);
  assert.match(scopeBlock,/VIBE2_CORE_QA_PARALLELISM_ONLY=/);
  assert.match(scopeBlock,/vibe2-\(continuous-core\|24h-runner\|parallelism-contract-qa\)/);
  assert.match(scopeBlock,/qa\/vibe2-parallelism-\(main\|20\)-contract/);
  assert.doesNotMatch(scopeBlock,/vibe2-core-qa\.yml/);
  assert.match(scopeBlock,/grep -Eq '\^0\+\$'/);
  assert.equal((coreQa.match(/\n  test:\n/g)||[]).length,1);
  assert.equal((coreQa.match(/\n  browser-smoke:\n/g)||[]).length,1);
  assert.equal((coreQa.match(/\n  practice-runtime:\n/g)||[]).length,1);
  assert.match(coreQa,/\n  test:\n    needs: scope\n    if: \$\{\{ needs\.scope\.outputs\.parallelism_only != 'YES' \}\}/);
  assert.match(coreQa,/\n  browser-smoke:\n    needs: scope\n    if: \$\{\{ needs\.scope\.outputs\.parallelism_only != 'YES' \}\}/);
  assert.match(coreQa,/\n  practice-runtime:\n    needs: scope\n    if: \$\{\{ needs\.scope\.outputs\.parallelism_only != 'YES' \}\}/);
});

test('24h runner does not treat many workflow runs as runner saturation when queued jobs are zero',()=>{
  const stateStart=runner.indexOf('      - name: Read queue continuation state');
  const stateEnd=runner.indexOf('\n      - name: Recover reviewed winners stranded before release dispatch',stateStart);
  assert.ok(stateStart>=0&&stateEnd>stateStart);
  const stateBlock=runner.slice(stateStart,stateEnd);
  assert.match(stateBlock,/if \[ "\$job_pressure_count" -eq 0 \]; then\n\s+runner_pressure='NO'/);
  assert.match(stateBlock,/VIBE2_24H_RUNNER_ZERO_JOB_PRESSURE_BYPASS=YES/);
  assert.match(stateBlock,/elif \[ "\$pressure_count" -lt "\$pressure_threshold" \] && \[ "\$job_pressure_count" -lt "\$job_pressure_threshold" \]; then/);
  assert.match(stateBlock,/VIBE2_24H_RUNNER_JOB_QUEUE_PRESSURE=/);
});

test('failed worker releases its exact lock after immutable upload while PASS holds until fan-in',()=>{
  const upload=core.indexOf('- name: Upload worker result for fan-in');
  const release=core.indexOf('- name: Release failed worker Work Lock after immutable result upload');
  const callback=core.indexOf('- name: Dispatch or coalesce atomic neuron completion');
  assert.ok(upload>=0&&release>upload&&callback>release);
  const block=core.slice(release,callback);
  assert.match(block,/steps\.worker_result_upload\.outcome == 'success'/);
  assert.match(block,/row\.workLock\?\.id/);
  assert.match(block,/result_fields\[0\].*PASS/);
  assert.match(block,/HELD_FOR_FAN_IN/);
  assert.match(block,/vibe2-remote-work-lock\.mjs" release --worker=vibe2 --id="\$lock_id"/);
  assert.match(core,/VIBE_REMOTE_WORK_LOCK_REASON=lock-not-found/);
});

test('24H pre-plan production dispatch observes runner pressure without suppressing production lanes',()=>{
  const stepStart=runner.indexOf('      - name: Dispatch queued GAME_PRIMARY and independent asset work before full planning');
  const stepEnd=runner.indexOf('\n      - name: Plan from latest main and persist control queue',stepStart);
  assert.ok(stepStart>=0&&stepEnd>stepStart);
  const step=runner.slice(stepStart,stepEnd);
  assert.doesNotMatch(step,/VIBE2_PREPLAN_PRODUCTION_PRESSURE_GATE=DEFERRED_TO_FIVE_MINUTE_SAFETY_NET/);
  assert.match(step,/VIBE2_PREPLAN_PRODUCTION_PRESSURE_OBSERVATION=QUEUE_ALLOWED/);
  assert.match(step,/VIBE2_PREPLAN_PRODUCTION_PRESSURE_OBSERVATION=BELOW_THRESHOLD/);
  assert.match(step,/VIBE2_PREPLAN_PRODUCTION_PRESSURE_OBSERVATION=UNAVAILABLE_FAIL_OPEN/);
  assert.match(step,/VIBE2_PREPLAN_ASSET_DEVELOPMENT_DISPATCH=DISPATCHED/);
  assert.match(step,/VIBE2_PREPLAN_GAME_PRIMARY_DISPATCH=DISPATCHED/);
  assert.match(step,/VIBE2_ASSET_PRIORITY_BURST_MAX/);
});


test('existing Vibe2 GAME_PRIMARY executor uses all 128 fixed repeat-development slots',()=>{
  const fixed=roadmap.fixedAutonomousDevelopmentOperatingContract.repeatDevelopmentConcurrency.fixedSlots;
  assert.equal(fixed,128);
  assert.ok(runner.includes("VIBE2_GAME_PRIMARY_FIXED_REPEAT_SLOTS: '128'"));
  assert.ok(runner.includes('VIBE2_GAME_PRIMARY_REFILL_TARGET=128'));
  assert.ok(runner.includes('"execution_lane":"game-primary","lane_max":"128"'));
  assert.match(runner,/execution_lane: game-primary\s*\n\s*lane_max: '128'/);
  assert.ok(core.includes("== 'game-primary' && '128'"));
  assert.ok(!core.includes("== 'game-primary' && '64'"));
  assert.ok(runner.includes("VIBE2_ASSET_DEVELOPMENT_MAX: '63'"));
});

test('game-primary reserve awakens the existing asset lane for canonically eligible work without a game conflict',()=>{
  const workflow=fs.readFileSync('.github/workflows/vibe2-continuous-core.yml','utf8');
  const start=workflow.indexOf('      - name: Reserve conflict-free DAG batch');
  const end=workflow.indexOf('      - name: Record asset no-model cache bypass',start);
  assert.ok(start>=0&&end>start);
  const reserve=workflow.slice(start,end);
  assert.ok(reserve.includes("jq -e '.scheduler.assetRefillReady == true'"));
  assert.ok(!reserve.includes("grep -q '=>queued-asset-reservation-priority@'"));
  assert.ok(reserve.includes("-f 'inputs[lane_max]=63'"));
  assert.ok(reserve.includes('VIBE2_ASSET_PRIORITY_WAKE=DISPATCHED_EXISTING_ASSET_LANE'));
  assert.ok(reserve.includes('actions/workflows/vibe2-continuous-core.yml/runs'));
  for(const status of ['queued','in_progress','pending','requested'])
    assert.ok(reserve.includes('gh api --paginate --slurp "$asset_wake_api?status='+status+'&per_page=100"'));
  const script=reserve.split("<<'ASSET_WAKE_CHECK'")[1].split('ASSET_WAKE_CHECK')[0].trim();
  // 다른 기존 예약 복구용 조회는 이 자산 호출 검사 범위에 포함하지 않는다.
  assert.ok(!script.includes('rows.length>=100'));
  const run=(statuses)=>{
    const files=Object.fromEntries(['queued','running','pending','requested'].map(status=>[status,JSON.stringify(statuses[status]||[{total_count:0,workflow_runs:[]}])]));
    const exit={};
    try {
      runInNewContext(script,{require:()=>({readFileSync:file=>files[file.match(/wake-(.*)\.json$/)[1]]}),console:{error:()=>{}},
        process:{exit:code=>{exit.code=code;}}});
    } catch(error){assert.fail(error);}
    return exit.code;
  };
  const make=(id,lane='game-primary')=>({id,path:'.github/workflows/vibe2-continuous-core.yml',display_title:'Vibe2 Continuous Core · workflow_dispatch · '+lane});
  const first=Array.from({length:100},(_,i)=>make(i+1));
  assert.equal(run({queued:[{total_count:101,workflow_runs:first},{total_count:101,workflow_runs:[make(101)]}]}),0);
  assert.equal(run({queued:[{total_count:101,workflow_runs:first},{total_count:101,workflow_runs:[make(101,'asset-development')]}]}),1);
  assert.equal(run({queued:[{total_count:101,workflow_runs:first}]}),2);
  assert.equal(run({pending:[{total_count:1,workflow_runs:[make(102,'asset-development')]}]}),1);
  assert.equal(run({requested:[{total_count:1,workflow_runs:[make(103,'asset-development')]}]}),1);
  assert.ok(reserve.includes("run.path==='.github/workflows/vibe2-continuous-core.yml'"));
  assert.ok(reserve.includes("-f 'inputs[execution_lane]=asset-development'"));
  assert.ok(reserve.includes('VIBE2_ASSET_PRIORITY_WAKE=DEDUPED_OR_UNKNOWN'));
  assert.ok(reserve.includes('VIBE2_ASSET_PRIORITY_WAKE=SKIPPED_STATUS_UNAVAILABLE'));
});

test('Vibe2 main push rechecks executable department learning imports after their source changes',()=>{
  const pushScope=core.slice(core.indexOf('  push:'),core.indexOf('\npermissions:'));
  assert.ok(pushScope.includes("- 'tools/department-learning-memory.mjs'"));
});

// [ARM 다운로드 회귀] 공식 Linux ARM64 바이너리가 없으므로 기존 apt 검증 경로는 유지한다.
test('Vibe2 ARM native DCC caches only apt archives while preserving signed package install',()=>{
  const start=core.indexOf('      - name: Restore ARM Blender package archives');
  const end=core.indexOf('      - name: Execute declared native DCC authoring verification',start);
  assert.ok(start>=0&&end>start,'VIBE2_ARM_NATIVE_DCC_CACHE_GATE_REQUIRED');
  const scope=core.slice(start,end);
  const cacheKey='native-blender-arm64-ubuntu2404-apt-archives-v1';
  assert.equal(scope.split('key: '+cacheKey).length-1,2);
  assert.match(scope,/id: native-dcc-arm-cache/);
  assert.match(scope,/runner\.arch == 'ARM64'/);
  assert.match(scope,/uses: actions\/cache\/restore@v4/);
  assert.match(scope,/uses: actions\/cache\/save@v4/);
  assert.match(scope,/path: \$\{\{ runner\.temp \}\}\/vibe2-blender-arm64-apt/);
  assert.match(scope,/sudo apt-get update -y/);
  assert.match(scope,/Dir::Cache::archives=\$apt_cache/);
  assert.match(scope,/APT::Keep-Downloaded-Packages=true/);
  assert.match(scope,/sudo apt-get -o "[^"]+" -o "[^"]+"\s+\\?\s*install -y --no-install-recommends blender python3-numpy libegl1 libgl1 libgl1-mesa-dri/);
  assert.match(scope,/bpy\.ops\.export_scene\.gltf\.get_rna_type\(\)/);
  assert.match(scope,/steps\.native-dcc\.outputs\.arm_packages_built == 'true'/);
  assert.match(scope,/steps\.native-dcc-arm-cache\.outputs\.cache-hit != 'true'/);
  assert.doesNotMatch(scope,/blender-4\.5\.15-linux-arm64\.tar\.xz/);
});

// [에셋 병목 회귀] 공식 Blender 고정 캐시를 재사용하고, ARM 원래 경로와 실제 DCC 검증을 보존한다.
test('Vibe2 native DCC reuses verified free Blender cache and keeps real authoring verification',()=>{
  const start=core.indexOf('      - name: Restore pinned Blender for native DCC authoring');
  const end=core.indexOf('      - name: Run isolated learning practice',start);
  assert.ok(start>=0&&end>start,'VIBE2_CANONICAL_NATIVE_DCC_STEPS_REQUIRED');
  const scope=core.slice(start,end);
  const roblox=fs.readFileSync('.github/workflows/company-development-roblox-runtime.yml','utf8');
  const cacheKey='native-blender-4.5.15-linux-x64-0d2b8bb2efe97e6c8eb57de6b7322f8800e1984e3125b60decca5f6771e4773e-v1';
  assert.ok(roblox.includes(cacheKey),'EXISTING_NATIVE_BLENDER_CACHE_KEY_REQUIRED');
  assert.equal((scope.match(/key: native-blender-4\.5\.15-linux-x64-/g)||[]).length,2);
  assert.ok(scope.includes(cacheKey));
  assert.match(scope,/uses: actions\/cache\/restore@v4/);
  assert.match(scope,/uses: actions\/cache\/save@v4/);
  assert.match(scope,/path: \$\{\{ runner\.temp \}\}\/vibe2-blender-4\.5\.15/);
  assert.match(scope,/runner\.arch == 'X64'/);
  assert.match(scope,/timeout-minutes: 12/);
  assert.match(scope,/sha256sum --check --status/);
  assert.match(scope,/BLENDER_SHA256: 0d2b8bb2efe97e6c8eb57de6b7322f8800e1984e3125b60decca5f6771e4773e/);
  assert.match(scope,/https:\/\/download\.blender\.org\/release\/Blender4\.5\/blender-4\.5\.15-linux-x64\.tar\.xz/);
  assert.match(scope,/bpy\.ops\.export_scene\.gltf\.get_rna_type\(\)/);
  assert.match(scope,/VIBE2_NATIVE_DCC_CACHE=RESTORED_VERIFIED/);
  assert.match(scope,/steps\.native-dcc\.outputs\.built == 'true'/);
  assert.match(scope,/steps\.native-dcc-cache\.outputs\.cache-hit != 'true'/);
  assert.match(scope,/install -y --no-install-recommends blender python3-numpy libegl1 libgl1 libgl1-mesa-dri/);
  assert.match(scope,/node --input-type=module/);
  assert.ok(scope.includes('executeDeclaredNativeDccAuthoringVerification({cwd:root,order})'));
  assert.ok(scope.includes('NATIVE_DCC_AUTHORING_EXECUTION_REQUIRED'));
});

// 원본 미확보는 통과가 아니다. 잠금된 후보 작업에서 실물 제작 검증을 다시 수행한다.
test('Roblox pinned gap defers only pre-download DCC verification without claiming success',()=>{
  const start=core.indexOf('          const deferPinnedSourceVerification=');
  const end=core.indexOf("          fs.writeFileSync('/tmp/vibe2-dcc-authoring-evidence.json'",start);
  assert.ok(start>=0&&end>start);
  const fragment=core.slice(start,end)+'\nresult;';
  const hash='a'.repeat(64),source='assets/external/simple-rpg/prop.obj';
  const recipe={automaticLibraryDerivative:true,librarySourceAssetId:'shared-original-'+hash.slice(0,16),sourceModel:source,librarySourceSha256:hash};
  const entry={sourceType:'SHARED_ORIGINAL_ARCHIVE',downloaded:false,acquisitionState:'PINNED_ARCHIVE_ON_DEMAND_DOWNLOAD_REQUIRED',sourceId:recipe.librarySourceAssetId,localSourcePath:source,sourceHash:hash};
  const row={action:'ACQUIRE_ADAPT',reason:'CURRENT_GAME_MISSING_ROLE_CC0_SOURCE',automaticSourceSelectionAuthorized:true,externalAcquisition:entry};
  const order={target:'roblox',compiledWorkContract:{workLock:{requiredBeforeSourceWrite:true}},assetProduction:{nativeAuthoringExecution:{dcc:{executionRecipes:[recipe]}},assetSupplySummary:{nextActions:[row]}}};
  let calls=0;
  const mod={assetDevelopmentTask:()=>true,executeDeclaredNativeDccAuthoringVerification:()=>{calls++;return {required:true,executed:true};}};
  const run=o=>runInNewContext(fragment,{order:o,mod,root:'.'});
  const deferred=run(order);
  assert.equal(deferred.status,'PENDING_LOCKED_CANDIDATE_SOURCE_HYDRATION');
  for(const key of ['executed','candidateUsable','persistedForCandidate','allRecipesPassed'])assert.equal(deferred[key],false);
  assert.equal(calls,0);
  for(const mutate of [o=>o.target='unity',o=>o.compiledWorkContract.workLock.requiredBeforeSourceWrite=false,o=>o.assetProduction.assetSupplySummary.nextActions[0].externalAcquisition.downloaded=true,o=>o.assetProduction.assetSupplySummary.nextActions[0].externalAcquisition.sourceHash='b'.repeat(64)]){
    const copy=structuredClone(order);mutate(copy);assert.equal(run(copy).executed,true);
  }
  assert.equal(calls,4);
  const worker=fs.readFileSync('tools/vibe2-source-worker.mjs','utf8');
  const download=worker.indexOf('VIBE2_SELECTED_ASSET_DOWNLOAD=');
  const execute=worker.indexOf('executeDeclaredNativeDccAuthoringVerification({cwd,order,persistCandidateOutputs:true})',download);
  assert.ok(download>=0&&execute>download);
  assert.match(worker.slice(execute,execute+700),/NATIVE_DCC_CANDIDATE_PERSISTENCE_REQUIRED/);
});

test('failed fan-in reopens only its original production lane on newer main',()=>{
  const fan=core.slice(core.indexOf('\n  fan_in:'));
  const begin=fan.indexOf('            latest_main="$(gh api "repos/${GITHUB_REPOSITORY}/commits/main"');
  const end=fan.indexOf('            exit "$regression_rc"',begin);
  assert.ok(begin>=0&&end>begin);
  const block=fan.slice(begin,end);
  assert.ok(block.includes('if [ -n "${latest_main:-}" ] && [ "$latest_main" != "$contract_sha" ]; then'));
  const title=block.split('\n').filter(line=>/^\s*refill_(?:lane|title)=/.test(line)).join('\n');
  const payload=block.split('\n').find(line=>line.includes('refill_payload="$(node -e'));
  assert.ok(title&&payload);
  assert.ok(block.includes('REFILL_TITLE="$refill_title" CURRENT_MAIN="$latest_main"'));
  assert.match(block,/DEDUPED_ACTIVE_EXACT/);
  assert.match(block,/SKIPPED_NO_NEWER_MAIN/);
  for(const lane of ['game-primary','asset-development']){
    const result=execFileSync('bash',['-c','set -eu\n'+title+'\n'+payload+'\nprintf "%s\\n%s" "$refill_title" "$refill_payload"'],{
      encoding:'utf8',env:{...process.env,VIBE2_EXECUTION_LANE:lane,GITHUB_RUN_ID:'123',GITHUB_RUN_ATTEMPT:'2'}
    }).split('\n');
    assert.equal(result[0],'Vibe2 Continuous Core · vibe2-fanin-refill · '+lane);
    assert.deepEqual(JSON.parse(result[1]),{event_type:'vibe2-fanin-refill',client_payload:{
      source_run:'123',source_attempt:'2',execution_lane:lane,reason:'fan-in-regression-failed-requeued-newer-main'}});
  }
});
