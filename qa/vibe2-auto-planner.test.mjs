// 파일명: qa/vibe2-auto-planner.test.mjs

import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import { latestDevelopmentBaselineEvidence, planVibe2AutonomousTask, planVibe2AutonomousTasks, findPresentationQualityTask, findWebPresentationQualityTask, findRobloxStudioAssetBackfillTask, findDeclaredDccAuthoringTask, findStudioContinuousImprovementTask, findStudioContinuousImprovementTasks, resolveBuildUpIterationExpectation, applyBuildUpNextActionController, compileRuntimeNeuralEvent, applyRuntimeNeuralEventsToQueue, collectProjects, selectBuildUpDirectivePersistence, projectSort, adaptiveWebDevelopmentTarget, focusedCaretakerProject, restoreApprovedOwnerFocusedCancelledTasks, robloxQualityRepairFiles, webRuntimeFailureBuildUpInstruction, synchronizeQueuedBuildUpDirectives } from '../tools/vibe2-auto-planner.mjs';
import {createVibeContinuousQueue, selectVibeQueueBatch} from '../assets/vibe-continuous-queue.js';
import {findSafeTasks} from '../tools/vibe2-auto-planner.mjs';
import {findWebRecurringBuildUpTask} from '../tools/vibe2-auto-planner.mjs';
import {authorizedContinuousGameplayImprovement} from '../tools/vibe2-continuous-runner.mjs';
import {robloxPackageAssetRepairContext} from '../tools/company-development-roblox-source-reconcile.mjs';
import {buildGameFlowArchitecture} from '../tools/company-vibe2-game-flow-architect.mjs';
import {latestVerifiedDesign} from '../tools/company-all-games-design-reset.mjs';



test('existing Pages real browser QA checks legal movement in four directions and true saved XY instead of a single collision-prone axis',()=>{
  const source=fs.readFileSync('qa/vibe-browser-smoke.mjs','utf8');
  assert.match(source,/for\(const key of \['d','a','w','s'\]\)/);
  assert.match(source,/game\.keyboard\.down\(key\)/);
  assert.match(source,/game\.keyboard\.up\(key\)/);
  assert.match(source,/game\.context\(\)\.newCDPSession\(game\)/);
  assert.match(source,/Input\.dispatchTouchEvent/);
  assert.match(source,/game\.locator\('#stick'\)\.boundingBox\(\)/);
  assert.match(source,/MAGIC_FOREST_TOUCH_WORLD_MOVEMENT_FAILED/);
  assert.match(source,/real-chromium-touch/);
  assert.match(source,/Math\.hypot\(observed\.x-before\.x,observed\.y-before\.y\)/);
  assert.match(source,/MAGIC_FOREST_KEYBOARD_WORLD_MOVEMENT_FAILED/);
  assert.match(source,/startingPosition,movementAttempts,sourceSha:requiredRevision,errors:gameErrors/);
  assert.match(source,/Math\.hypot\(restoredX-Number\(lastX\),restoredY-Number\(lastY\)\)<100/);
  assert.match(source,/requireLivePublicationSha\(manifest\.sourceSha,'FOREST_PUBLIC_SOURCE_SHA'\)/);
  assert.match(source,/POST_PUBLISH_SOURCE_SUPERSEDED/);
  assert.match(source,/WEB_POST_PUBLICATION_PLAYTEST/);
});

test('existing Vibe BUILD_UP promotes only source-identified Web runtime failure to an evidence-bound repair instruction',()=>{
  const sourceRevision='a'.repeat(40);
  const project={engine:'web',queueRuntimeObserved:true,queueRuntimePassed:false,
    queueRuntimeEvidencePlatform:'WEB',queueRuntimeSourceRevision:sourceRevision,
    queueRuntimeFailureStage:'WEB_POST_PUBLICATION_PLAYTEST',
    queueRuntimeFailureSignature:'desktop: keyboard input failed to move original game state',
    queueRuntimeRootCauseVerified:false};
  const instruction=webRuntimeFailureBuildUpInstruction(project);
  assert.match(instruction,/WEB_POST_PUBLICATION_CAUSAL_REPAIR/);
  assert.ok(instruction.includes('source-revision='+sourceRevision));
  assert.match(instruction,/root-cause-verified=NO/);
  assert.match(instruction,/3D 렌더/);
  assert.match(instruction,/모바일 터치/);
  assert.match(instruction,/다음 BUILD_UP 기대치 상승을 주장하지 않는다/);
  assert.doesNotMatch(instruction,/\bRUNTIME_PASS\b|QA_BYPASS|automaticPromotionAllowed:true/);
  assert.equal(webRuntimeFailureBuildUpInstruction({...project,engine:'roblox'}),'');
  assert.equal(webRuntimeFailureBuildUpInstruction({...project,queueRuntimeEvidencePlatform:'UNITY'}),'');
  assert.equal(webRuntimeFailureBuildUpInstruction({...project,queueRuntimePassed:true}),'');
  assert.equal(webRuntimeFailureBuildUpInstruction({...project,queueRuntimeObserved:false}),'');
  assert.equal(webRuntimeFailureBuildUpInstruction({...project,queueRuntimeSourceRevision:''}),'');
  assert.equal(webRuntimeFailureBuildUpInstruction({...project,queueRuntimeFailureSignature:''}),'');
  assert.match(webRuntimeFailureBuildUpInstruction({...project,queueRuntimeRootCauseVerified:true}),/root-cause-verified=YES/);
  const planner=fs.readFileSync('tools/vibe2-auto-planner.mjs','utf8');
  assert.match(planner,/if\(project\.engine==='web'\)adaptedGoal\+=webRuntimeFailureBuildUpInstruction\(project\)/);
});

test('Vibe reuses exact queued game primary work for unverified per-game bottleneck without pretending PASS',()=>{
  const root=tempRepo(),id='game-bottleneck-a',revision='a'.repeat(40);
  const sourceRoot='web-games/'+id;
  fs.mkdirSync(path.join(root,sourceRoot),{recursive:true});
  fs.writeFileSync(path.join(root,sourceRoot,'index.html'),'<canvas id="game"></canvas>','utf8');
  const task={id:'existing-game-primary',gameId:id,target:'web',sourceRoot,
    department:'development',type:'implementation',executionLane:'GAME_PRIMARY',
    responsibleFiles:[sourceRoot+'/index.html'],evidence:['source-revision:'+revision],
    goal:'기존 게임 완성도 향상',priority:'normal',status:'queued',dependencies:[]};
  const project={gameId:id,engine:'web',projectPath:sourceRoot,
    queueRuntimeObserved:true,queueRuntimePassed:false,queueRuntimeEvidencePlatform:'WEB',
    queueRuntimeFailureStage:'WEB_POST_PUBLICATION_PLAYTEST',
    queueRuntimeFailureSignature:'WILD_SURVIVAL_3D_PLAYER_MOVEMENT_NOT_REFLECTED',
    queueRuntimeSourceRevision:revision,queueRuntimeRootCauseVerified:false};
  try{
    const original=createVibeContinuousQueue({tasks:[task],maxConcurrentTasks:5});
    const first=synchronizeQueuedBuildUpDirectives(original,[project],root);
    assert.equal(first.queue.tasks.length,1);
    const routed=first.queue.tasks[0];
    assert.equal(routed.status,'queued');
    assert.equal(routed.priority,'high');
    assert.match(routed.goal,/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/);
    assert.match(routed.goal,/근본 원인: 미검증/);
    assert.match(routed.goal,/WEB_POST_PUBLICATION_PLAYTEST/);
    assert.match(routed.goal,/WILD_SURVIVAL_3D_PLAYER_MOVEMENT_NOT_REFLECTED/);
    assert.ok(routed.goal.includes('기존 게임 완성도 향상'));
    assert.ok(routed.evidence.includes('game-bottleneck-current:'+id+'|WEB|WEB_POST_PUBLICATION_PLAYTEST|'+revision));
    const again=synchronizeQueuedBuildUpDirectives(first.queue,[project],root);
    assert.equal((again.queue.tasks[0].goal.match(/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/g)||[]).length,1);
    assert.equal(again.queue.tasks[0].evidence.filter(e=>e.startsWith('game-bottleneck-current:')).length,1);
    const cleared=synchronizeQueuedBuildUpDirectives(first.queue,
      [{...project,queueRuntimePassed:true}],root);
    assert.doesNotMatch(cleared.queue.tasks[0].goal,/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/);
    assert.ok(!cleared.queue.tasks[0].evidence.some(e=>e.startsWith('game-bottleneck-current:')));
    assert.equal(cleared.queue.tasks[0].status,'queued');
    // Unavailable offline source generation must not discard verified
    // same-game failure context or invent a successful worker recovery.
    const retryAt='2026-10-31T06:00:00Z';
    const blocked={...task,status:'blocked',blocker:'OFFLINE_RECIPE_UNAVAILABLE',
      retries:7,priority:'critical',evidence:[...task.evidence,
        'source-offline-pattern-retry-at:'+retryAt,
        'source-offline-pattern-codegen-sha256:'+'f'.repeat(64)]};
    const blockedOriginal=createVibeContinuousQueue({tasks:[blocked],maxConcurrentTasks:5});
    const blockedFirst=synchronizeQueuedBuildUpDirectives(blockedOriginal,[project],root);
    const blockedTask=blockedFirst.queue.tasks[0];
    assert.equal(blockedFirst.queue.tasks.length,1);
    assert.equal(blockedTask.status,'blocked');
    assert.equal(blockedTask.blocker,'OFFLINE_RECIPE_UNAVAILABLE');
    assert.equal(blockedTask.retries,7);
    assert.equal(blockedTask.priority,'critical');
    assert.equal(blockedTask.reservationId,null);
    assert.ok(blockedTask.evidence.includes('source-offline-pattern-retry-at:'+retryAt));
    assert.match(blockedTask.goal,/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/);
    assert.match(blockedTask.goal,/복구 조건이 충족되기 전에는 이 작업을 재예약하거나 PASS로 취급하지 않는다/);
    assert.ok(blockedTask.evidence.includes(
      'game-bottleneck-current:'+id+'|WEB|WEB_POST_PUBLICATION_PLAYTEST|'+revision));
    const blockedAgain=synchronizeQueuedBuildUpDirectives(blockedFirst.queue,[project],root);
    assert.equal(blockedAgain.queue.tasks[0].goal,blockedTask.goal);
    assert.equal(blockedAgain.queue.tasks[0].status,'blocked');
    assert.equal(blockedAgain.queue.tasks[0].evidence.filter(row=>row.startsWith('game-bottleneck-current:')).length,1);
    const blockedPassed=synchronizeQueuedBuildUpDirectives(blockedFirst.queue,
      [{...project,queueRuntimePassed:true}],root);
    assert.doesNotMatch(blockedPassed.queue.tasks[0].goal,/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/);
    assert.equal(blockedPassed.queue.tasks[0].status,'blocked',
      'even a new runtime observation must not bypass offline capability admission');
    assert.equal(blockedPassed.queue.tasks[0].blocker,'OFFLINE_RECIPE_UNAVAILABLE');
    for(const untrusted of [
      {task:{...blocked,blocker:'SECURITY_APPROVAL_PENDING'},project},
      {task:{...blocked,ownerDevelopmentHold:true},project},
      {task:blocked,project:{...project,queueRuntimeSourceRevision:'e'.repeat(40)}},
      {task:blocked,project:{...project,queueRuntimeRootCauseVerified:true}},
      {task:blocked,project:{...project,queueRuntimeEvidencePlatform:'ROBLOX'}}
    ]){
      const isolated=synchronizeQueuedBuildUpDirectives(
        createVibeContinuousQueue({tasks:[untrusted.task],maxConcurrentTasks:5}),[untrusted.project],root);
      assert.doesNotMatch(isolated.queue.tasks[0].goal,/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/);
    }
    for(const changed of [
      {project:{...project,queueRuntimeObserved:false},task},
      {project:{...project,queueRuntimePassed:true},task},
      {project:{...project,queueRuntimeSourceRevision:'b'.repeat(40)},task},
      {project:{...project,queueRuntimeEvidencePlatform:'ROBLOX'},task},
      {project:{...project,ownerDevelopmentHold:true},task},
      {project,task:{...task,status:'running',reservationId:'live'}},
      {project,task:{...task,assetProductionLane:true,executionLane:'ASSET_DEVELOPMENT'}},
      {project,task:{...task,requiresOwnerDecision:true}},
      {project,task:{...task,responsibleFiles:['web-games/another/index.html']}},
      {project,task:{...task,evidence:['source-revision:'+'b'.repeat(40)]}}
    ]){
      const result=synchronizeQueuedBuildUpDirectives(
        createVibeContinuousQueue({tasks:[changed.task],maxConcurrentTasks:5}),[changed.project],root);
      assert.doesNotMatch(result.queue.tasks[0].goal,/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]/,
        'unverified, unowned, reserved, held or mismatched work must stay untouched');
    }
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

// 소스 구조 검사 전용 3D fixture. 실행 성공이나 런타임 검증을 뜻하지 않는다.
const spatialFixture=`<script>const camera=new THREE.PerspectiveCamera();const mesh=new THREE.Mesh();const renderer=new THREE.WebGLRenderer();renderer.render(scene,camera);</script>`;

test('폐기된 웹 경로는 계획에서 제외하고 정상 웹게임은 계속 계획한다',()=>{
  const root=process.cwd();
  const games=[
    {id:'bug-defense',name:'곤충 디펜스',productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',hasWebArchive:true,webPath:'/web-games/bug-defense/',
      canonical:{sources:{web:{state:'PERMANENTLY_REMOVED_REJECTED_TEST'}}}},
    {id:'fantasy-survival',name:'마력숲',productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',hasWebArchive:true,webPath:'/web-games/fantasy-survival/',
      canonical:{sources:{web:{state:'ACTIVE'}}}}
  ];
  const items=games.map(game=>({gameId:game.id,gameName:game.name,
    status:'ACTIVE',selectedPlatform:'WEB',webSourcePath:'web-games/'+game.id}));
  const projects=collectProjects({}, {games}, root, {items});
  assert.equal(projects.some(p=>p.gameId==='bug-defense'&&p.engine==='web'),false);
  // [현재 오너 집중 범위] 대항해시대 단독 개발 중에는 다른 웹게임을 예약하지 않는다.
  const focus=JSON.parse(fs.readFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),'utf8'))
    .developmentLifecycleMachine.focusedDevelopmentCaretakers;
  const fantasyWebAllowed=focus.completionPursuit?.nonFocusedDevelopmentContinues!==false
    ||(focus.ownerFocusedGameIds?.includes('fantasy-survival')&&focus.ownerFocusedGamePlatforms?.['fantasy-survival']==='WEB');
  assert.equal(projects.some(p=>p.gameId==='fantasy-survival'&&p.engine==='web'),fantasyWebAllowed);
});

test('backlog preserves existing game-primary reservation and confines focused recovery to deferred lanes',()=>{
  const workflow=fs.readFileSync(path.join(process.cwd(),'.github/workflows/vibe2-continuous-core.yml'),'utf8');
  assert.match(workflow,/VIBE2_AUTO_MAIN_WAKE_DEFERRED=RUNNER_WORKFLOW_BACKLOG/);
  assert.match(workflow,/VIBE2_AUTO_MAIN_WAKE_BACKLOG=EXISTING_GAME_PRIMARY_RESERVE_ALLOWED/);
  const wakeGate=workflow.split('# Only cron/main-push automatic reserve wakes')[1]?.split('echo "proceed=$proceed"')[0];
  assert.ok(wakeGate);
  assert.ok(wakeGate.includes("if [[ \"\u0024{VIBE2_EXECUTION_LANE:-game-primary}\" == 'game-primary' || \"\u0024{VIBE2_EXECUTION_LANE:-game-primary}\" == 'asset-development' ]]"));
  assert.ok(wakeGate.indexOf('OWNER_PAGES_PUBLICATION_PRIORITY')<wakeGate.indexOf('EXISTING_GAME_PRIMARY_RESERVE_ALLOWED'));
  assert.match(wakeGate,/EXISTING_GAME_PRIMARY_RESERVE_ALLOWED[\s\S]*?else[\s\S]*?proceed=false/);
  assert.match(workflow,/focus_reconcile=true/);
  assert.match(workflow,/focus_reconcile=\$focus_reconcile/);
  assert.match(workflow,/name: Checkout Vibe2 control line\n\s+if: steps\.main_wake\.outputs\.proceed == 'true' \|\| steps\.main_wake\.outputs\.focus_reconcile == 'true'/);
  const ownerRepair=workflow.split('      - name: Checkpoint approved focused cancellations under backlog')[1]?.split('      - name: Download atomic neuron completion result')[0];
  assert.ok(ownerRepair,'backlog repair must remain inside the canonical existing reserve job');
  assert.match(ownerRepair,/steps\.main_wake\.outputs\.focus_reconcile == 'true' && steps\.main_wake\.outputs\.proceed != 'true'/);
  assert.match(ownerRepair,/current_main.*GITHUB_SHA/);
  assert.match(ownerRepair,/node .*vibe2-auto-planner\.mjs --restore-owner-focus/);
  assert.match(ownerRepair,/node .*vibe2-queue-control\.mjs storage-unpack/);
  assert.match(ownerRepair,/node .*vibe2-queue-control\.mjs storage-pack/);
  assert.match(ownerRepair,/VIBE2_FOCUSED_BACKLOG_FANIN=VERIFIED_EMPTY:/);
  assert.match(ownerRepair,/gh api "repos\/\$GITHUB_REPOSITORY\/actions\/runs\/\$orphan_run_id" --jq '\.status'/);
  assert.match(ownerRepair,/gh api --paginate "repos\/\$GITHUB_REPOSITORY\/actions\/runs\/\$orphan_run_id\/artifacts\?per_page=100"/);
  assert.match(ownerRepair,/\.expired == false and \(\.name \| startswith\("vibe2-result-"\)\)/);
  assert.match(ownerRepair,/task\.assetProductionLane===true/);
  assert.match(ownerRepair,/node .*vibe2-queue-control\.mjs recover-completed-reservations/);
  assert.match(ownerRepair,/--completed-runs="\$no_result_fanin_runs"/);
  assert.match(ownerRepair,/--no-result-runs="\$no_result_fanin_runs"/);
  assert.match(ownerRepair,/\[ "\$restored" -eq 0 \] && \[ "\$recovered" -eq 0 \]/);
  assert.match(ownerRepair,/VIBE2_FOCUSED_BACKLOG_FANIN=UNKNOWN_RUN/);
  assert.match(ownerRepair,/VIBE2_FOCUSED_BACKLOG_FANIN=UNKNOWN_ARTIFACTS/);
  assert.doesNotMatch(ownerRepair,/gh api [^\n]*[Pp][Oo][Ss][Tt]/);
  assert.match(ownerRepair,/git push origin HEAD:vibe2-unreal-core --quiet/);
  assert.doesNotMatch(ownerRepair,/workflow_dispatch|repository_dispatch|--mode=promote|--deploy/);
  assert.match(workflow,/name: Reserve conflict-free DAG batch[\s\S]*?if: steps\.main_wake\.outputs\.proceed == 'true'/);
});


// [중앙정책 회귀] 오너는 현재 대항해시대 한 개만 집중 개발한다. 영구 제외 게임은 복원하지 않는다.
test('current owner exact focus selects only approved Mare Essentia Roblox game',()=>{
  const repoRoot=process.cwd();
  const focus=JSON.parse(fs.readFileSync(path.join(repoRoot,'company-learning/platform-release-roadmap.json'),'utf8'))
    .developmentLifecycleMachine.focusedDevelopmentCaretakers;
  assert.equal(focus.enabled,true);
  assert.equal(focus.targetFocusedGames,1);
  assert.equal(focus.maxFocusedGames,1);
  assert.deepEqual(focus.ownerFocusedGameIds,['mare-essentia']);
  assert.deepEqual(focus.ownerFocusedGamePlatforms,{'mare-essentia':'ROBLOX'});
  assert.equal(focus.focusScope,'OWNER_EXACT_GAME_AND_PLATFORM_ONLY');
  assert.equal(focus.completionPursuit.nonFocusedDevelopmentContinues,false);
  const liveCatalog=JSON.parse(fs.readFileSync(path.join(repoRoot,'game-catalog.json'),'utf8'));
  for(const removedId of ['simple-rpg','cozy-island','horror-escape-room']){
    assert.ok(liveCatalog.permanentRemovalPolicy?.ids?.includes(removedId),'owner-deleted game may not return: '+removedId);
  }
  const mare=liveCatalog.games.find(game=>game.id==='mare-essentia');
  assert.ok(mare&&mare.lifecycleState==='ACTIVE','current owner focused Roblox game must remain active');
  assert.equal(focusedCaretakerProject({gameId:mare.id,engine:'roblox'},repoRoot),true);
  assert.equal(focusedCaretakerProject({gameId:mare.id,engine:'web'},repoRoot),false);
  assert.equal(focusedCaretakerProject({gameId:'insect-survival',engine:'web'},repoRoot),false);
  assert.equal(focusedCaretakerProject({gameId:'simple-rpg',engine:'roblox'},repoRoot),false);
  const projects=collectProjects({},liveCatalog,repoRoot,{items:[]});
  assert.ok(projects.every(project=>!liveCatalog.permanentRemovalPolicy?.ids?.includes(project.gameId)),
    'removed game cannot reappear in autonomous planning');
  assert.ok(projects.filter(project=>focusedCaretakerProject(project,repoRoot))
    .every(project=>project.gameId==='mare-essentia'&&project.engine==='roblox'));
});
test('exact focus lanes remain visible when generic backlog is full without bypassing work-package gates',()=>{
  const root=tempRepo();
  try{
    const policyPath=path.join(root,'company-learning/platform-release-roadmap.json');
    const initial=JSON.parse(fs.readFileSync(policyPath,'utf8'));
    fs.writeFileSync(policyPath,JSON.stringify({...initial,developmentLifecycleMachine:{focusedDevelopmentCaretakers:{
      enabled:true,targetFocusedGames:3,maxFocusedGames:3,
      completionPursuit:{enabled:true,nonFocusedDevelopmentContinues:true},
      focusScope:'OWNER_EXACT_GAME_AND_PLATFORM_ONLY',
      ownerFocusedGameIds:['simple-rpg','insect-survival','cozy-island'],
      ownerFocusedGamePlatforms:{'simple-rpg':'ROBLOX','insect-survival':'WEB','cozy-island':'WEB'}
    }}}));
    const projectRoot=path.join(root,'roblox-games/simple-rpg');
    fs.mkdirSync(path.join(projectRoot,'server'),{recursive:true});
    fs.writeFileSync(path.join(projectRoot,'default.project.json'),JSON.stringify({
      name:'Simple RPG',tree:{$className:'DataModel'}
    }));
    fs.writeFileSync(path.join(projectRoot,'server/Game.server.luau'),
      '-- TODO: preserve existing first-play save compatibility\nlocal SaveState={}\nreturn SaveState\n');
    for(const id of ['insect-survival','cozy-island']){
      fs.mkdirSync(path.join(root,'web-games',id),{recursive:true});
      fs.writeFileSync(path.join(root,'web-games',id,'index.html'),
        '<!doctype html><html><head><title>'+id+'</title></head><body><button id="start">Start</button><canvas></canvas><script>document.getElementById("start").onclick=()=>{};</script></body></html>');
    }
    const games=['insect-survival','cozy-island'].map(id=>({
      id,name:id,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',
      webPath:'/web-games/'+id+'/',hasWebArchive:true
    }));
    const existing=Array.from({length:60},(_,i)=>({
      id:'independent-'+i,gameId:'other-'+i,target:'web',department:'development',
      type:'implementation',status:'queued',sourceRoot:'web-games/other-'+i,
      responsibleFiles:['web-games/other-'+i+'/index.html'],goal:'preserve independent work'
    }));
    const otherGames=Array.from({length:60},(_,i)=>({
      id:'other-'+i,name:'Other '+i,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'
    }));
    const result=planVibe2AutonomousTasks({status:{projects:[]},catalog:{games:[...games,...otherGames]},
      queue:{maxConcurrentTasks:64,tasks:existing},repoRoot:root,
      maxConcurrentTasks:4,queueMaxConcurrentTasks:64,planningBacklogTarget:60});
    assert.equal(result.planningBacklog.normalCapacity,0);
    assert.deepEqual(result.planningBacklog.focusedMissingLanes,[
      'cozy-island|web','insect-survival|web','simple-rpg|roblox'
    ]);
    assert.equal(result.planningBacklog.focusedSeedCapacity,3);
    assert.equal(result.queue.maxConcurrentTasks,64);
    assert.ok(result.queue.tasks.every(task=>!task.gameId?.startsWith('other-')
      ||['queued','running'].includes(task.status)));
    if(result.planned)assert.ok(result.tasks.every(task=>task.packageId),
      'minimum work-package admission remains mandatory');
    else assert.ok(['MINIMUM_WORKLOAD_GATE','AWAITING_INDEPENDENT_CAUSAL_SIGNAL','CAUSAL_REPLAN_REQUIRED'].includes(result.reason));
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('exact focused-game platform mapping fails closed if an entry is missing',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-focused-mapping-'));
  try{
    fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),
      JSON.stringify({developmentLifecycleMachine:{focusedDevelopmentCaretakers:{
        enabled:true,focusScope:'OWNER_EXACT_GAME_AND_PLATFORM_ONLY',
        ownerFocusedGameIds:['simple-rpg','fantasy-survival','cozy-island'],
        ownerFocusedGamePlatforms:{'simple-rpg':'ROBLOX','fantasy-survival':'WEB'}
      }}}));
    assert.throws(()=>focusedCaretakerProject({gameId:'simple-rpg',engine:'roblox'},root),
      /FOCUSED_GAME_PLATFORM_MAPPING_INCOMPLETE/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('internal motion planning binds 100 registered parents to one current walk source each',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'motion-plan-'));
  try{
    fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
    const sourceRoot='assets/roblox/world-ghosts/motions';
    fs.mkdirSync(path.join(root,sourceRoot),{recursive:true});
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({assetProductionParallelContract:{parallelism:{internalAssetFocus:{enabled:true,gameId:'horror-escape-room'}}}}));
    const assets=[];
    for(let i=0;i<100;i++){
      const id='ghost-'+i;
      assets.push({id:'roblox-world-ghost-'+id,intendedConsumerGameIds:['horror-escape-room']});
      fs.mkdirSync(path.join(root,sourceRoot,id));
      fs.writeFileSync(path.join(root,sourceRoot,id,'init.luau'),'local Motion={}\nMotion.AssetId = "'+id+'"\nfunction Motion.walk(form,bones,time)\n local state="walk"\n return {}\nend\nreturn Motion\n');
    }
    fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify({assets}));
    const project={gameId:'horror-escape-room',engine:'roblox',releaseState:'development-confirmed'};
    const tasks=findSafeTasks(project,root,{tasks:[]});
    assert.equal(tasks.length,100);
    // 같은 바이브 planning cycle에서 3D/모션 자산 원장과 소스 바인딩은 게임별 1회만 생성한다.
    const cycleCache=new Map();
    const firstCycle=findSafeTasks(project,root,{tasks:[]},cycleCache);
    const boundKey=[...cycleCache.keys()].find(key=>key.startsWith('BOUND|'));
    const boundSnapshot=cycleCache.get(boundKey);
    assert.equal(firstCycle.length,100);
    assert.ok(boundSnapshot);
    assert.equal(cycleCache.size,2,'raw registry and game-bound snapshot are the only cache entries');
    const nextCycleSameSource=findSafeTasks(project,root,{tasks:[]},cycleCache);
    assert.deepEqual(nextCycleSameSource.map(row=>row.id),firstCycle.map(row=>row.id));
    assert.strictEqual(cycleCache.get(boundKey),boundSnapshot,'same cycle must reuse the exact source-bound snapshot');
    assert.equal(new Set(tasks.flatMap(task=>task.responsibleFiles)).size,100);
    for(const task of tasks){
      const unit=task.motionRepairWorkUnit;
      assert.equal(unit.objectCount,1);assert.equal(unit.motionCount,1);assert.equal(unit.estimatedModificationMinutes,60);
      assert.match(unit.sourceHash,/^[a-f0-9]{64}$/);
      assert.ok(unit.sourceWindow.startsWith(unit.clipBindingEvidence));
      assert.equal(task.responsibleFiles[0],task.sourceRoot+'/'+unit.sourcePath);
    }
    assert.equal(findSafeTasks(project,root,{tasks:tasks.slice(0,64)}).length,36);
    fs.writeFileSync(path.join(root,sourceRoot,'unregistered.luau'),'function Motion.walk()end');
    assert.equal(findSafeTasks(project,root,{tasks:[]}).length,100);
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({assetProductionParallelContract:{parallelism:{internalAssetFocus:{enabled:true,gameId:'horror-escape-room',requireCurrentGameUse:true}}}}));
    assets[0].consumerGameIds=['horror-escape-room'];
    fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify({assets}));
    const current=findSafeTasks(project,root,{tasks:[]});
    assert.equal(current.length,1);
    assert.ok(current[0].evidence.includes('asset-current-consumer:horror-escape-room'));
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

function writeDevelopmentBaseline(root, gameId='demo', overrides={}) {
  const dir=path.join(root,'design',gameId,'2026-09-11');
  fs.mkdirSync(dir,{recursive:true});
  const gate={
    policyDocument:'COMPANY_FLOW.md',
    tier:2,
    state:'DEVELOPMENT_BASELINE_READY',
    ready:true,
    blockers:[],
    evidence:{
      webGameplay:{required:true,pass:true,source:`design/${gameId}/2026-09-11/web-gameplay-validation.json`},
      unityProject:{required:true,present:true,path:`unity-games/${gameId}`},
      unityTechnical:{required:true,pass:true,source:`design/${gameId}/2026-09-11/unity-technical-validation.json`}
    },
    ...overrides
  };
  fs.writeFileSync(path.join(dir,'cycle-status.json'),JSON.stringify({status:'COMPLETE',baselineGate:gate},null,2),'utf8');
}

function tempRepo() {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-auto-plan-'));
  fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
  fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({authority:'MACHINE_EXECUTION_CONTRACT',machineSourceOfTruth:'company-learning/platform-release-roadmap.json',humanDocumentRequired:false},null,2),'utf8');
  const scripts=path.join(root,'unity-games/demo/Assets/Scripts');
  fs.mkdirSync(scripts,{recursive:true});
  fs.writeFileSync(path.join(scripts,'GameCore.cs'),'var regions = new Dictionary<string, object> { ["field-4"] = new object() };\npublic List<string> ownedWeapons;\n','utf8');
  fs.writeFileSync(path.join(scripts,'RuntimeBootstrap.cs'),'if (GUILayout.Button("FIELD 1")) MoveTo("field-1");\n','utf8');
  fs.writeFileSync(path.join(scripts,'PrototypeAnimatedVisuals.cs'),'public void PlayTravelToBattle() { StartCoroutine(TravelRoutine()); }\n','utf8');
  for (const game of ['release-web','dev-web','third-web']) {
    fs.mkdirSync(path.join(root,`web-games/${game}`),{recursive:true});
    fs.writeFileSync(path.join(root,`web-games/${game}/index.js`),'// TODO: remove duplicate click handler\nfunction start() {}\n','utf8');
  }
  writeDevelopmentBaseline(root);
  return root;
}
function writeStudioDesign(root,gameId,overrides={}){
  const dir=path.join(root,'design',gameId,'2026-09-25');
  fs.mkdirSync(dir,{recursive:true});
  const content={
    identity:`${gameId} 고유 플레이 정체성`,
    coreFun:'적의 위협을 읽고 핵심 행동을 선택해 실제 전투 상태를 바꾸는 재미',
    coreLoop:['위협과 목표를 읽고 행동을 선택한다','실제 입력으로 적·월드·자원 상태를 바꾼다','결과와 보상으로 다음 목표와 전략을 갱신한다'],
    // 검증용 게임도 실제 V5 MAIN × A × B × C + @ 설계의 최소 계약을 갖춰야 한다.
    // 플레이어 행동·상태 인과가 없는 임시 MAIN-only 설계를 PASS 증거로 오인하지 않는다.
    creativeGrammar:{
      mainIdentity:`${gameId}에서 지역 배치와 위험 대응을 함께 판단해 다음 플레이 지형과 목표를 바꾸는 게임`,
      a:{system:'지형 배치와 경로 운영',material:'지형의 층과 흔적',materialDomain:'환경과 건축의 역사',stateChange:'선택한 지역 배치가 안전 경로와 탐험 가능한 공간의 상태를 변경한다.'},
      b:{system:'위험 대응과 보상 전략',material:'생물 행동과 지역 생태',materialDomain:'자연사와 생태',stateChange:'위험을 제어한 결과가 다음 지역 배치의 자원 비용과 접근 가능성을 바꾼다.'},
      abCausality:'지역의 배치와 이동 경로가 위협의 대응 선택을 바꾸고, 대응한 결과의 위험과 보상 상태가 다시 지역 배치와 다음 진행 목표를 바꾼다.',
      abEvolution:{
        aChangesB:'배치된 통로와 은폐 지역에 따라 같은 위협에서도 회피와 대응의 유효한 선택이 바뀐다.',
        bChangesA:'실제로 해결한 위험과 사용한 자원이 다음 경로 배치와 거점 확장의 비용을 바꾼다.',
        lateGameChange:'후반에는 여러 지역의 배치와 위험 대응을 동시에 조절하여 새로운 연결 경로를 만든다.'
      },
      materialFusion:{
        contrast:'지형의 구조와 생태 행동은 서로 다른 재료지만 공간 위험을 선택하는 플레이에서 결합된다.',
        causalBridge:'생물의 이동으로 남은 흔적이 새 지역의 진입 경로와 배치 결정에 반영된다.',
        removalConsequence:'지형 배치를 없애면 위험 대응 위치 선택이 사라지고 생태 규칙을 없애면 지역 선택의 긴장과 변화가 사라진다.'
      },
      storyCausalChain:{
        cause:'지역의 통로가 변하면서 생물과 주민이 쓰던 이동 길이 막혀 새로운 문제가 생긴다.',
        characterConflict:'주민은 안전한 우회로를 원하지만 탐험가는 더 위험한 지름길의 가치를 주장한다.',
        playerChoice:'플레이어는 자원을 써서 통로를 복구하거나 다른 지역을 탐색하는 경로를 선택한다.',
        worldChange:'해결 방식에 따라 새로운 통로와 거점의 사용 가능 상태가 실제로 변경된다.',
        nextEvent:'바뀐 통로로 생물 이동과 주민의 요청이 달라져 다음 지역의 사건이 발생한다.'
      },
      cThemes:[
        {name:'환경 윤리',kind:'MATERIAL',gameplayEffect:'자연을 보존할지 개발할지 결정하면 지역 자원과 이동 조건이 달라진다.'},
        {name:'민담',kind:'MATERIAL',gameplayEffect:'지역의 전승에서 얻은 단서가 위험을 피하는 숨겨진 경로를 드러낸다.'}
      ],
      cGenres:[
        {role:'PRIMARY',name:'전략',gameplayEffect:'지역 자원과 위험을 비교해 어느 경로에 먼저 투자할지 결정한다.'},
        {role:'SECONDARY',name:'탐험',gameplayEffect:'발견한 단서로 기존 배치 계획에서 보이지 않던 선택지가 실제로 열린다.'}
      ],
      cGenreInterlock:'탐험에서 발견한 지형과 민담의 단서가 전략 장르의 배치 비용과 위험 대응 우선순위를 바꾼다.',
      cWorldAndGameplayEffect:'환경 윤리와 민담의 선택 결과가 지역 자원의 재생과 새로운 탐험 경로, 위험 대응 규칙을 함께 바꾼다.',
      delveDiscoveries:Array.from({length:4},(_,i)=>({
        clue:`이전 위험 반응과 지형 흔적을 함께 관찰하는 발견 단서 ${i+1}`,
        discovery:`위험과 통로 상태의 조합에서 새로운 숨겨진 관계를 발견한다 ${i+1}`,
        newChoice:`다음 진입과 자원 사용에서 이미 검증된 경로를 새로운 순서로 활용한다 ${i+1}`
      })),
      delveGrowthRule:'상한 없이 새로운 지역 상태와 적 반응의 조합을 발견하고 검증된 규칙 안에서 다음 대응 전략을 심화한다.',
      finalGameIdentity:`${gameId}의 전략과 탐험을 지역·생태의 인과 구조로 연결한 복합 게임`
    },
    signatureSystems:[
      {name:'combat-counterplay',purpose:'적 유형에 맞춘 실제 전투 선택',playerChoice:'공격·회피·배치 중 상황에 맞는 대응을 선택'},
      {name:'progression-loop',purpose:'전투 결과가 다음 선택을 확장',playerChoice:'보상으로 다음 목표나 성장 경로를 고른다'}
    ],
    progressionDirection:'핵심 행동의 성공 결과가 다음 목표·보상·해금·콘텐츠 선택으로 연결된다.',
    ...overrides
  };
  const file=path.join(dir,'design-revised.json');
  fs.writeFileSync(file,JSON.stringify({version:6,gameId,date:'2026-09-25',gameplaySketchVersion:5,status:'DESIGN_BASELINE_CANDIDATE',content},null,2),'utf8');
  fs.writeFileSync(path.join(dir,'cycle-status.json'),JSON.stringify({gameId,status:'COMPLETE',baselineGate:{state:'DESIGN_BASELINE_READY',ready:true,blockers:[],checkedAt:'2026-09-25T00:00:00Z'}},null,2),'utf8');
  fs.writeFileSync(path.join(dir,'strict-design-review.json'),JSON.stringify({gameId,verdict:'PASS',totalScore:90,hardFailures:[],reviewedAt:'2026-09-25T00:00:00Z'},null,2),'utf8');
  return file;
}
test('simulated verified studio design fixture satisfies the current V5 identity-and-grammar gate',()=>{
  const root=tempRepo();
  try{
    const file=writeStudioDesign(root,'v5-authoring-fixture');
    const record=JSON.parse(fs.readFileSync(file,'utf8'));
    assert.equal(record.gameplaySketchVersion,5);
    const verified=latestVerifiedDesign(root,'v5-authoring-fixture');
    assert.ok(verified,'a simulated verified design must be complete under the same gate used by the real planner');
    assert.equal(verified.record.content.creativeGrammar.cThemes.length,2);
    assert.deepEqual(verified.record.content.creativeGrammar.cGenres.map(row=>row.role),['PRIMARY','SECONDARY']);
    const broken=structuredClone(record);
    delete broken.content.creativeGrammar;
    fs.writeFileSync(file,JSON.stringify(broken,null,2),'utf8');
    assert.equal(latestVerifiedDesign(root,'v5-authoring-fixture'),null,'old MAIN-only content is not a verified design');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

const status={projects:[{gameId:'demo',ownerDecision:'PASS',target:'unity-android',projectPath:'unity-games/demo',progress:80}]};
const catalog={games:[
  {id:'demo',homepageCategory:'development-confirmed'},
  {id:'release-web',name:'Release Web',webPath:'/web-games/release-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'release-confirmed'},
  {id:'dev-web',name:'Dev Web',webPath:'/web-games/dev-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'},
  {id:'third-web',name:'Third Web',webPath:'/web-games/third-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}
]};

test('24h planner optimistic retry reuses source QA only after a verified exact-main pass',()=>{
  const source=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
  assert.match(source,/validated_main_sha=''/);
  assert.match(source,/if \[ -n "\$validated_main_sha" \] && \[ "\$validated_main_sha" = "\$main_sha" \]; then/);
  assert.match(source,/VIBE2_24H_SAME_MAIN_QA_REUSE=REVALIDATE_NEW_MAIN_SHA:/);
  assert.match(source,/VIBE2_24H_DUPLICATE_CORE_TESTS=REUSED_THIS_RUN_EXACT_MAIN_SHA:/);
  assert.match(source,/VIBE2_24H_PLANNER_DEPENDENCY_TESTS=REUSED_THIS_RUN_EXACT_MAIN_SHA:/);
  assert.match(source,/node --test qa\/vibe2-auto-planner\.test\.mjs/);
  assert.match(source,/node --test qa\/vibe-studio-asset-universe\.test\.mjs/);
  const testPosition=source.indexOf('node --test qa/vibe-studio-asset-universe.test.mjs');
  const qaAcceptedPosition=source.indexOf('validated_main_sha="$main_sha"');
  const systemStatePosition=source.indexOf('node /tmp/vibe2-main/tools/vibe2-system-steward.mjs');
  assert.ok(testPosition>=0&&qaAcceptedPosition>testPosition,'same-main mark must only follow successful source QA');
  assert.ok(systemStatePosition>qaAcceptedPosition,'control queue reconciliation and handoff remain independently mandatory');
});

test('planner reads one current central policy snapshot per cycle and refreshes after each cycle',()=>{
  const root=tempRepo();
  const policyFile=path.resolve(root,'company-learning/platform-release-roadmap.json');
  const initial=JSON.parse(fs.readFileSync(policyFile,'utf8'));
  const originalRead=fs.readFileSync;
  let policyReads=0;
  // [검증] 호출 횟수만 관찰하며 기획기/정책 접근 구현은 변경하지 않는다.
  fs.readFileSync=function(file,...args){
    if(typeof file==='string'&&path.resolve(file)===policyFile)policyReads++;
    return originalRead.call(fs,file,...args);
  };
  try{
    const args={status:{projects:[]},catalog:{games:[]},queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4};
    fs.writeFileSync(policyFile,JSON.stringify({...initial,developmentSpeedExecution:{distinctGameDevelopmentTarget:2}}),'utf8');
    const first=planVibe2AutonomousTasks(args);
    assert.equal(first.planningBacklog.distinctGameFlow.target,2);
    // 기획기 1회 + 기존 다른 책임 모듈 1회 조회는 유지하되 게임별 반복 파싱을 막는다.
    const firstReads=policyReads;
    assert.equal(firstReads,2,'same planning cycle must bound the planner and independent policy reads');
    fs.writeFileSync(policyFile,JSON.stringify({...initial,developmentSpeedExecution:{distinctGameDevelopmentTarget:5}}),'utf8');
    const second=planVibe2AutonomousTasks(args);
    assert.equal(second.planningBacklog.distinctGameFlow.target,5,'next planning cycle must see changed policy');
    assert.equal(policyReads-firstReads,firstReads,'next cycle must reload fresh policy without adding per-game policy reads');
  }finally{
    fs.readFileSync=originalRead;
    fs.rmSync(root,{recursive:true,force:true});
  }
});



test('build-up directive persistence keeps platform currents independent and compatibility current prefers autonomous contract',()=>{
  const legacyUnity={
    directiveId:'demo-build-up-g1-legacy-unity',
    gameId:'demo',
    generation:1,
    platform:'UNITY_WEB',
    generatedAt:'2026-09-26T00:00:00Z'
  };
  const currentRoblox={
    directiveId:'demo-build-up-g1-current-roblox',
    gameId:'demo',
    generation:1,
    platform:'ROBLOX',
    generatedAt:'2026-09-27T00:00:00Z',
    autonomousContentExpansion:{
      version:1,
      executionBoundary:'EXISTING_BUILD_UP_ONLY',
      autonomousDecisionOwner:'VIBE'
    }
  };
  const currentWeb={
    directiveId:'demo-build-up-g2-current-web',
    gameId:'demo',
    generation:2,
    platform:'WEB',
    generatedAt:'2026-09-27T01:00:00Z',
    autonomousContentExpansion:{
      version:1,
      executionBoundary:'EXISTING_BUILD_UP_ONLY',
      autonomousDecisionOwner:'VIBE'
    }
  };
  const rows=selectBuildUpDirectivePersistence([legacyUnity,currentRoblox,currentWeb]);
  assert.equal(rows.length,1);
  assert.equal(rows[0].gameId,'demo');
  const lanes=new Map(rows[0].laneWinners.map(row=>[row.lane,row.directive]));
  assert.equal(lanes.get('ROBLOX').directiveId,currentRoblox.directiveId);
  assert.equal(lanes.get('WEB').directiveId,currentWeb.directiveId);
  assert.equal(rows[0].compatibilityWinner.directiveId,currentWeb.directiveId);
});

test('declared DCC planner emits one existing-lane Blender task for the actual source-bound native consumer only',()=>{
  const root=tempRepo();
  try{
    fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
      authority:'MACHINE_EXECUTION_CONTRACT',
      machineSourceOfTruth:'company-learning/platform-release-roadmap.json',
      humanDocumentRequired:false,
      assetProductionParallelContract:{enabled:true}
    },null,2),'utf8');
    const gameRoot=path.join(root,'roblox-games','horror-demo');
    fs.mkdirSync(path.join(gameRoot,'client'),{recursive:true});
    fs.mkdirSync(path.join(root,'assets','roblox','world-ghosts'),{recursive:true});
    fs.writeFileSync(path.join(gameRoot,'client','Game.client.luau'),'local presentation = true\n','utf8');
    fs.writeFileSync(path.join(gameRoot,'default.project.json'),JSON.stringify({
      tree:{ReplicatedStorage:{DeclaredMotionSource:{$path:'../../assets/roblox/world-ghosts/refine-motion.py'}}}
    },null,2),'utf8');
    fs.writeFileSync(path.join(root,'assets','roblox','world-ghosts','refine-motion.py'),'# declared blender recipe fixture\n','utf8');
    fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify({
      version:1,
      assets:[{
        id:'ghost-motion-source',family:'MOTION',category:'MOTION',license:'project-original',
        status:'REPO_ASSET',productionVerified:false,verifiedCompanyReusable:false,
        intendedConsumerGameIds:['horror-demo'],
        sourceFiles:['assets/roblox/world-ghosts/refine-motion.py'],
        authoringRecipes:[{
          id:'ghost-motion-v3',executor:'BLENDER_PYTHON',types:['animation'],targetPlatforms:['ROBLOX','UNITY'],
          script:'assets/roblox/world-ghosts/refine-motion.py',
          args:['--output','assets/roblox/world-ghosts/native/motion-v3'],
          outputs:[
            'assets/roblox/world-ghosts/native/motion-v3/motion-v3.glb',
            'assets/roblox/world-ghosts/native/motion-v3/evidence.json',
            'assets/roblox/world-ghosts/native/motion-v3/preview.png'
          ],
          evidenceJson:'assets/roblox/world-ghosts/native/motion-v3/evidence.json',
          preview:'assets/roblox/world-ghosts/native/motion-v3/preview.png',
          editableSource:'assets/roblox/world-ghosts/refine-motion.py',
          runMode:'VERIFY_ONLY'
        }]
      }]
    },null,2),'utf8');
    const project={
      gameId:'horror-demo',name:'Horror Demo',engine:'roblox',releaseState:'development-confirmed',
      projectPath:'roblox-games/horror-demo',source:'game-catalog'
    };
    const planned=findDeclaredDccAuthoringTask(project,root,{tasks:[]});
    assert.ok(planned);
    // 정상 바이브 후보 탐색에서도 같은 등록 레시피가 보존되고 자산 원장 재사용이 가능해야 한다.
    const cycleCache=new Map();
    const candidates=findSafeTasks(project,root,{tasks:[]},cycleCache);
    assert.ok(candidates.some(candidate=>candidate.id===planned.id));
    assert.equal(cycleCache.size,2);
    const boundRegistry=cycleCache.get([...cycleCache.keys()].find(key=>key.startsWith('BOUND|')));
    assert.ok(boundRegistry);
    assert.equal(findDeclaredDccAuthoringTask(project,root,{tasks:[]},boundRegistry)?.id,planned.id);
    assert.equal(planned.id,'horror-demo-roblox-declared-dcc-ghost-motion-v3-v1');
    assert.equal(planned.assetProductionLane,true);
    assert.equal(planned.declaredDccAuthoring,true);
    assert.equal(planned.speculativeEligible,false);
    assert.deepEqual(planned.responsibleFiles,['roblox-games/horror-demo/client/Game.client.luau']);
    assert.equal(planned.assetAuthoring.recipes.length,1);
    assert.equal(planned.assetAuthoring.recipes[0].assetId,'ghost-motion-source');
    assert.equal(planned.assetAuthoring.recipes[0].family,'MOTION');
    assert.equal(planned.assetAuthoring.recipes[0].license,'project-original');
    assert.deepEqual(planned.assetAuthoring.recipes[0].types,['animation']);
    assert.match(planned.goal,/exact outputs를 실제 저장/);
    assert.match(planned.goal,/repository path와 artifact SHA256/);
    assert.ok(planned.evidence.includes('declared-dcc-candidate-persistence:required'));
    assert.ok(planned.evidence.includes('declared-dcc-work-lock:existing-single-lock'));
    assert.equal(findDeclaredDccAuthoringTask(project,root,{tasks:[planned]}),null);
    assert.equal(findDeclaredDccAuthoringTask({...project,engine:'web',projectPath:'web-games/horror-demo'},root,{tasks:[]}),null);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('active independent work no longer blocks autonomous planning when slots remain',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTasks({
    status,catalog,
    queue:{maxConcurrentTasks:4,tasks:[{id:'existing',gameId:'existing',sourceRoot:'web-games/existing',status:'running',goal:'existing task',target:'web'}]},
    repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  assert.ok(result.count>=1);
  assert.equal(result.queue.tasks.filter(t=>['queued','running'].includes(t.status)).length<=4,true);
});

test('active 20-worker wave does not block plan-only development backlog expansion',()=>{
  const root=tempRepo();
  const running=Array.from({length:20},(_,i)=>({
    id:`active-wave-${i}`,gameId:`active-${i}`,sourceRoot:`web-games/active-${i}`,responsibleFiles:['index.html'],
    department:'development',type:'implementation',status:'running',goal:'active game work',target:'web',reservationRunId:'run-active'
  }));
  const result=planVibe2AutonomousTasks({
    status,catalog,queue:{maxConcurrentTasks:256,tasks:running},repoRoot:root,
    maxConcurrentTasks:20,queueMaxConcurrentTasks:256,planningBacklogTarget:60,planningBacklogMinimum:40
  });
  assert.equal(result.planned,true);
  assert.equal(result.planningBacklog.current,20);
  assert.equal(result.planningBacklog.capacity,40);
  assert.equal(result.planningBacklog.executionWaveMax,20);
  assert.equal(result.planningBacklog.persistentQueueMax,256);
  assert.ok(result.tasks.length>=1);
  assert.ok(result.tasks.every(task=>task.status==='queued'));
  assert.ok(result.tasks.every(task=>task.reservationRunId==null));
  assert.equal(result.queue.maxConcurrentTasks,256);
});

test('release-wait candidates do not consume runnable development planning backlog capacity',()=>{
  const root=tempRepo();
  const waiting=Array.from({length:60},(_,i)=>({
    id:`release-wait-${i}`,gameId:'dev-web',sourceRoot:`web-games/dev-web-wait-${i}`,responsibleFiles:['index.html'],
    department:'development',type:'implementation',status:'running',goal:'await release',target:'web',
    blocker:'candidate-awaiting-qa-and-deployment'
  }));
  const result=planVibe2AutonomousTasks({
    status,catalog,queue:{maxConcurrentTasks:256,tasks:waiting},repoRoot:root,
    maxConcurrentTasks:20,queueMaxConcurrentTasks:256,planningBacklogTarget:60,planningBacklogMinimum:40
  });
  assert.equal(result.planned,true);
  assert.equal(result.planningBacklog.current,0);
  assert.equal(result.planningBacklog.releaseWaitExcluded,60);
  assert.equal(result.planningBacklog.capacity,60);
});

test('runtime-evidence wait stays outside runnable planning backlog after Studio repair routing',()=>{
  const root=tempRepo();
  const waiting=Array.from({length:60},(_,i)=>({
    id:`runtime-evidence-wait-${i}`,gameId:'dev-web',sourceRoot:`web-games/dev-web-wait-${i}`,responsibleFiles:['index.html'],
    department:'development',type:'implementation',status:'running',goal:'await runtime evidence',target:'web',
    blocker:'candidate-awaiting-runtime-evidence',buildUpNextAction:'CAUSAL_REPAIR'
  }));
  const result=planVibe2AutonomousTasks({
    status,catalog,queue:{maxConcurrentTasks:256,tasks:waiting},repoRoot:root,
    maxConcurrentTasks:20,queueMaxConcurrentTasks:256,planningBacklogTarget:60,planningBacklogMinimum:40
  });
  assert.equal(result.planned,true);
  assert.equal(result.planningBacklog.current,0);
  assert.equal(result.planningBacklog.releaseWaitExcluded,60);
  assert.equal(result.planningBacklog.capacity,60);
});

test('supervised review wait also stays outside runnable planning backlog',()=>{
  const root=tempRepo();
  const waiting=Array.from({length:60},(_,i)=>({
    id:`supervised-wait-${i}`,gameId:'dev-web',sourceRoot:`web-games/supervised-wait-${i}`,responsibleFiles:['index.html'],
    department:'development',type:'implementation',status:'running',goal:'await supervised review',target:'web',
    blocker:'candidate-awaiting-supervised-review',productionMode:'SUPERVISED_VIBE_COAUTHORING',
    supervisionContract:{required:true},supervisionApproved:false
  }));
  const result=planVibe2AutonomousTasks({
    status,catalog,queue:{maxConcurrentTasks:256,tasks:waiting},repoRoot:root,
    maxConcurrentTasks:20,queueMaxConcurrentTasks:256,planningBacklogTarget:60,planningBacklogMinimum:40
  });
  assert.equal(result.planned,true);
  assert.equal(result.planningBacklog.current,0);
  assert.equal(result.planningBacklog.releaseWaitExcluded,60);
  assert.equal(result.planningBacklog.capacity,60);
});
test('planning backlog target stops plan expansion without changing persistent queue max',()=>{
  const root=tempRepo();
  const queued=Array.from({length:60},(_,i)=>({
    id:`planned-${i}`,gameId:'dev-web',sourceRoot:`web-games/dev-web-planned-${i}`,responsibleFiles:['index.html'],
    department:'development',type:'implementation',status:'queued',goal:'planned game work',target:'web'
  }));
  const result=planVibe2AutonomousTasks({
    status,catalog,queue:{maxConcurrentTasks:256,tasks:queued},repoRoot:root,
    maxConcurrentTasks:20,queueMaxConcurrentTasks:256,planningBacklogTarget:60,planningBacklogMinimum:40
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.planningBacklog.current,60);
  assert.equal(result.queue.maxConcurrentTasks,256);
});

test('queued low-value micro diagnostics are consolidated so holistic studio build-up can enter before generic presentation polish',()=>{
  const root=tempRepo();
  const gameId='studio-web';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),`<!doctype html><html><body data-spatial-dimension="2.5d" style="perspective:900px"><canvas id="game"></canvas>${spatialFixture}<main>${'world '.repeat(180)}</main></body></html>\n`,'utf8');
  writeStudioDesign(root,gameId);
  const validationDir=path.join(root,'design',gameId,'2026-09-24');
  fs.mkdirSync(validationDir,{recursive:true});
  fs.writeFileSync(path.join(validationDir,'development-validation-status.json'),JSON.stringify({gameId,state:'PASS',webStrictScore:90,blockers:[]},null,2),'utf8');
  const assessment={
    id:`${gameId}-existing-web-assessment-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'assessment complete',
    releaseState:'development-confirmed',status:'verified',retries:0,evidence:['existing-web-assessment-required']
  };
  const micro={
    id:`${gameId}-diagnostic-bundle-touch`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'touch-action 필요 여부만 최소 수정',priority:'normal',releaseState:'development-confirmed',status:'queued',retries:0,
    evidence:['diagnostic:TOUCH_ACTION_UNSPECIFIED','diagnostic-key:TOUCH_ACTION_UNSPECIFIED:index.html']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Studio Web',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',hasWebArchive:true,homepageWebPlayable:true,webPath:`/web-games/${gameId}/`}]},
    queue:{maxConcurrentTasks:20,tasks:[assessment,micro]},repoRoot:root,maxConcurrentTasks:20
  });
  const cancelled=result.queue.tasks.find(row=>row.id===micro.id);
  assert.equal(cancelled.status,'cancelled');
  assert.equal(cancelled.blocker,'superseded-by:STUDIO_QUALITY_PACKAGE');
  assert.ok(cancelled.evidence.includes('studio-quality-micro-task-consolidation:v1'));
  assert.equal(result.planningBacklog.supersededLegacyMicroTasks,1);
  assert.ok(result.tasks.some(row=>(row.evidence||[]).includes('existing-holistic-backfill:v1')));
  assert.ok(result.tasks.some(row=>row.studioQualityEvolution?.existingHolisticBackfillRequired===true));
});

test('effective wave cap does not overwrite persistent external queue max',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTasks({
    status,catalog,
    queue:{maxConcurrentTasks:256,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:20,
    queueMaxConcurrentTasks:256
  });
  assert.equal(result.queue.maxConcurrentTasks,256);
  assert.equal(result.queue.tasks.filter(t=>['queued','running'].includes(t.status)).length<=20,true);
});

test('owner directive keeps priority while independent free slots continue refilling',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTasks({
    status,catalog,
    queue:{maxConcurrentTasks:4,tasks:[{id:'owner',gameId:'demo',sourceRoot:'unity-games/demo',status:'running',goal:'owner',target:'unity',ownerDirective:true}]},
    repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  assert.equal(result.reason,'WORK_PACKAGES_PLANNED_AROUND_OWNER_DIRECTIVES');
  assert.equal(result.ownerDirectiveActiveCount,1);
  assert.equal(result.tasks.every(task=>task.sourceRoot!=='unity-games/demo'),true);
});

test('planner fills independent development web source roots in one pass',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTasks({status,catalog,queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(result.planned,true);
  assert.ok(result.count>=2);
  assert.equal(result.tasks.every(t=>t.releaseState==='development-confirmed'&&t.target==='web'),true);
  assert.equal(result.tasks.every(t=>Boolean(t.packageId)&&t.packageWorkUnits>=3),true);
  assert.ok(result.workloadTelemetry.plannedPackageCount>=1);
  assert.equal(result.cycleTarget.quantityTargetMet,true);
});

test('development-confirmed Web enters Vibe planning before homepage publication',()=>{
  const root=tempRepo();
  const hiddenRoot=path.join(root,'web-games/hidden-dev');
  fs.mkdirSync(hiddenRoot,{recursive:true});
  fs.writeFileSync(path.join(hiddenRoot,'index.html'),'<!doctype html><html><body><main>DEVELOPMENT_CONFIRMED ·</main><button class="action">Play</button></body></html>','utf8');
  const result=planVibe2AutonomousTask({
    status:{projects:[]},
    catalog:{games:[{id:'hidden-dev',name:'Hidden Dev',webPath:'/web-games/hidden-dev/',hasWebArchive:true,homepageWebPlayable:false,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  assert.equal(result.task.gameId,'hidden-dev');
  assert.equal(result.task.target,'web');
  assert.equal(result.task.ownerDirective,true);
  assert.equal(result.task.productionMode,'SUPERVISED_VIBE_COAUTHORING');
  assert.equal(result.task.supervisionApproved,false);
  assert.equal(result.task.supervisionContract.required,true);
  assert.equal(result.task.supervisionContract.automaticPromotionAllowed,false);
  assert.ok(result.task.evidence.includes('supervised-web-build:required'));
  assert.ok(result.task.evidence.includes('automatic-promotion:blocked-until-supervised-approval'));
  assert.ok(result.task.evidence.includes('central-policy:company-learning/platform-release-roadmap.json'));
  assert.ok(result.task.evidence.includes('existing-web-assessment-required'));
  assert.match(result.task.goal,/EXISTING_WEB_ASSESS_AND_IMPLEMENT/);
  assert.doesNotMatch(result.task.goal,/FULL_WEB_GAME_REBUILD/);
});

test('recent owner Web work is prioritized only inside the Web lane until first playable deployment',()=>{
  const root=tempRepo();
  const recentId='z-recent-owner-web';
  const olderId='a-older-web';
  for(const gameId of [recentId,olderId]){
    const dir=path.join(root,'web-games',gameId);
    fs.mkdirSync(dir,{recursive:true});
    fs.writeFileSync(path.join(dir,'index.html'),'<!doctype html><html><body data-spatial-dimension="2.5d"><canvas id="game"></canvas><button>Play</button></body></html>','utf8');
    writeStudioDesign(root,gameId);
  }
  const recent={
    id:recentId,name:'Recent Owner Web',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',
    hasWebArchive:true,homepageWebPlayable:false,webPath:null,
    ownerDirectWebUpload:true,webDevelopmentResetRequired:true,ownerWebSourceRevision:'rev-recent'
  };
  const older={
    id:olderId,name:'Older Web',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',
    hasWebArchive:true,homepageWebPlayable:false,webPath:`/web-games/${olderId}/`
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},catalog:{games:[older,recent]},queue:{maxConcurrentTasks:1,tasks:[]},
    repoRoot:root,maxConcurrentTasks:1,queueMaxConcurrentTasks:1,planningBacklogTarget:1,planningBacklogMinimum:0
  });
  assert.equal(result.planned,true);
  assert.equal(result.task.gameId,recentId);
  assert.equal(result.task.target,'web');
  assert.ok(result.task.evidence.includes('web-internal-priority:recent-owner-work'));
  assert.ok(result.task.evidence.includes('web-internal-priority-scope:WEB_ONLY'));
  assert.equal(result.task.evidence.includes('focused-caretaker:yes'),false);

  const projects=collectProjects({projects:[]},{games:[older,recent]},root,{items:[]});
  const recentProject=projects.find(row=>row.gameId===recentId&&row.engine==='web');
  assert.ok(recentProject);
  assert.equal(recentProject.projectPath,`web-games/${recentId}`);
  assert.equal(recentProject.ownerRecentWebPriority,true);

  const deployedProjects=collectProjects({projects:[]},{games:[older,{...recent,homepageWebPlayable:true,webPath:`/web-games/${recentId}/`}]},root,{items:[]});
  const deployed=deployedProjects.find(row=>row.gameId===recentId&&row.engine==='web');
  assert.ok(deployed);
  assert.equal(deployed.ownerRecentWebPriority,false);
});

test('recent Web hint only reorders equivalent Web projects and never overrides existing priority tiers',()=>{
  const recent={
    gameId:'recent-web',engine:'web',releaseState:'development-confirmed',progress:10,
    ownerRecentWebPriority:true,ownerFocusedCaretaker:false
  };
  const olderEquivalent={
    gameId:'older-web',engine:'web',releaseState:'development-confirmed',progress:99,
    ownerRecentWebPriority:false,ownerFocusedCaretaker:false
  };
  assert.ok(projectSort(recent,olderEquivalent)<0);

  const higherWeb={
    gameId:'release-web',engine:'web',releaseState:'release-confirmed',progress:1,
    ownerRecentWebPriority:false,ownerFocusedCaretaker:false
  };
  assert.ok(projectSort(recent,higherWeb)>0);

  const native={
    gameId:'native',engine:'unity',releaseState:'development-confirmed',progress:40,
    ownerRecentWebPriority:false,ownerFocusedCaretaker:false
  };
  const recentOff={...recent,ownerRecentWebPriority:false};
  assert.equal(Math.sign(projectSort(recent,native)),Math.sign(projectSort(recentOff,native)));
});

test('canonical development queue bootstraps missing Web source roots instead of dropping active games',()=>{
  const root=tempRepo();
  const gameId='missing-web-base';
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,
      name:'Missing Web Base',
      productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',
      homepageWebPlayable:false,
      hasWebArchive:false
    }]},
    developmentQueue:{items:[{
      gameId,
      gameName:'Missing Web Base',
      status:'ACTIVE',
      productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',
      canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      webSourcePath:'web-games/missing-web-base',
      sourcePath:'web-games/missing-web-base',
      saveNormalizationRequired:true
    }]},
    queue:{maxConcurrentTasks:4,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.equal(task.id,'missing-web-base-web-base-implementation-v1');
  assert.equal(task.target,'web');
  assert.equal(task.sourceRoot,'web-games/missing-web-base');
  assert.equal(task.ownerDirective,true);
  assert.ok(task.evidence.includes('vibe2-auto-planner:company-development-queue'));
  assert.ok(task.evidence.includes('source-root-bootstrap-required'));
  assert.ok(task.evidence.includes('existing-web-source:MISSING'));
  assert.match(task.goal,/SOURCE_ROOT_BOOTSTRAP_ALLOWED/);
  assert.equal(fs.existsSync(path.join(root,'web-games',gameId,'index.html')),false);
});

test('company status Web rows retain exact repair state from company runtime queue',()=>{
  const root=tempRepo();
  const gameId='status-and-runtime-repair';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing</main></body></html>','utf8');
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,projectPath:`web-games/${gameId}`,selectedPlatform:'web',ownerDecision:'PASS'}]},
    catalog:{games:[{id:gameId,name:'Status Runtime Repair',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:true,hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[{gameId,gameName:'Status Runtime Repair',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`}]},
    queue:{maxConcurrentTasks:20,tasks:[]},repoRoot:root,maxConcurrentTasks:20
  });
  assert.equal(result.planned,true);
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.equal(task.id,`${gameId}-web-runtime-repair-v1`);
  assert.ok(task.evidence.includes('company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'));
  assert.ok(task.evidence.includes('recovery-exact-stage:WEB_REPAIR'));
  assert.equal(task.neuralDiagnosis.mode,'PHASE1_SHADOW_ADVISORY');
  assert.equal(task.neuralDiagnosis.actionRecommendation.failureStage,'WEB_REPAIR');
  assert.equal(task.neuralDiagnosis.waveControl.mayReorderWave,false);
  assert.equal(task.neuralDiagnosis.waveControl.mayCreateWorker,false);
});

test('cancelled exact Web base task is restored when company runtime still requires source bootstrap',()=>{
  const root=tempRepo();
  const gameId='restore-missing-web-base';
  const stale={
    id:`${gameId}-web-base-implementation-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'[WEB_BASE_IMPLEMENTATION] source bootstrap',
    releaseState:'development-confirmed',status:'cancelled',retries:0,maxRetries:2,blocker:'production-authority-inactive:DESIGN_ONLY',
    evidence:['source-root-bootstrap-required','production-authority-sync:DESIGN_ONLY']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Restore Missing Web Base',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:false}]},
    developmentQueue:{items:[{gameId,gameName:'Restore Missing Web Base',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`}]},
    queue:{maxConcurrentTasks:20,tasks:[stale]},repoRoot:root,maxConcurrentTasks:20
  });
  const restored=result.queue.tasks.find(row=>row.id===stale.id);
  assert.equal(restored.status,'queued');
  assert.equal(restored.blocker,null);
  assert.equal(restored.lastOutcome,'RESTORED_BY_CENTRAL_PRODUCTION_AUTHORITY');
  assert.ok(restored.evidence.includes('production-authority-restored:DEVELOPMENT_CONFIRMED'));
  assert.ok(restored.evidence.includes('event-driven-resume:central-production-authority-restored'));
  assert.ok(restored.evidence.includes('restored-from:production-authority-inactive:DESIGN_ONLY'));
});

test('reactivated DEVELOPMENT_CONFIRMED restores only central-authority cancellations and preserves retry history',()=>{
  const root=tempRepo();
  const gameId='authority-restore';
  const centralCancelled={
    id:'authority-restore-old-task',gameId,target:'unity',department:'development',type:'implementation',
    sourceRoot:`unity-games/${gameId}`,responsibleFiles:['Assets/Scripts/GameCore.cs'],goal:'continue approved development',
    releaseState:'development-confirmed',status:'cancelled',retries:7,maxRetries:2,
    blocker:'production-authority-inactive:DESIGN_ONLY',lastOutcome:'CANCELLED_BY_CENTRAL_PRODUCTION_AUTHORITY',
    evidence:['production-authority-sync:DESIGN_ONLY']
  };
  const superseded={
    ...centralCancelled,id:'authority-restore-superseded',status:'cancelled',retries:1,
    blocker:'superseded-by:VIBE_WEB_REPAIR',lastOutcome:'SUPERSEDED_BY_EXACT_WEB_REPAIR',
    evidence:['superseded-by:VIBE_WEB_REPAIR']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Authority Restore',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:256,tasks:[centralCancelled,superseded]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:256
  });
  const restored=result.queue.tasks.find(row=>row.id===centralCancelled.id);
  const untouched=result.queue.tasks.find(row=>row.id===superseded.id);
  assert.equal(restored.status,'queued');
  assert.equal(restored.blocker,null);
  assert.equal(restored.retries,7);
  assert.equal(restored.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(restored.maxRetries,null);
  assert.equal(restored.lastOutcome,'RESTORED_BY_CENTRAL_PRODUCTION_AUTHORITY');
  assert.ok(restored.evidence.includes('production-authority-restored:DEVELOPMENT_CONFIRMED'));
  assert.ok(restored.evidence.includes('event-driven-resume:central-production-authority-restored'));
  assert.equal(untouched.status,'cancelled');
  assert.equal(untouched.blocker,'superseded-by:VIBE_WEB_REPAIR');
});

test('verified Web repair checkpoint creates the next causal repair generation while runtime still requires repair',()=>{
  const root=tempRepo();
  const gameId='repair-generation';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing</main></body></html>','utf8');
  const verified={
    id:`${gameId}-web-runtime-repair-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'previous repair',releaseState:'development-confirmed',status:'verified',retries:0,
    evidence:['company-runtime-state:WEB_VIBE_REPAIR_REQUIRED','signal-state:VERIFIED_CHECKPOINT']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Repair Generation',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[{gameId,gameName:'Repair Generation',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_REPAIR',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`,vibeWebRequestedStage:'WEB_REPAIR',vibeWebImplementationReason:'MOBILE_TOUCH_ACTION_NOT_CONNECTED'}]},
    queue:{maxConcurrentTasks:20,tasks:[verified]},repoRoot:root,maxConcurrentTasks:20
  });
  assert.equal(result.planned,true);
  const next=result.tasks.find(row=>row.id===`${gameId}-web-runtime-repair-v2`);
  assert.ok(next);
  assert.ok(next.evidence.includes('company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'));
  assert.equal(result.queue.tasks.filter(row=>row.id.startsWith(`${gameId}-web-runtime-repair-v`)).length,2);
});

test('canonical development queue turns WEB_VIBE_REPAIR_REQUIRED existing source into one exact-stage repair task',()=>{
  const root=tempRepo();
  const gameId='repair-web-runtime';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing game</main></body></html>','utf8');
  const staleAssessment={
    id:`${gameId}-existing-web-assessment-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'stale generic assessment',
    releaseState:'development-confirmed',status:'failed',retries:3,maxRetries:2,blocker:'source-candidate-generation-failed',evidence:['existing-web-assessment-required']
  };
  const staleDiagnostic={
    id:`${gameId}-diagnostic-bundle-old-index-html`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'stale diagnostic',
    releaseState:'development-confirmed',status:'queued',retries:0,maxRetries:2,blocker:null,evidence:['diagnostic:TOUCH_ACTION_UNSPECIFIED','diagnostic-key:TOUCH_ACTION_UNSPECIFIED:index.html']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Repair Web Runtime',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[{gameId,gameName:'Repair Web Runtime',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_REPAIR',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`,vibeWebRequestedStage:'WEB_REPAIR',vibeWebImplementationReason:'MOBILE_TOUCH_ACTION_NOT_CONNECTED',routingBlockers:['vibe-web-implementation-required:WEB_REPAIR:MOBILE_TOUCH_ACTION_NOT_CONNECTED','web-gameplay-music:DISTINCT_RUNTIME_BLOCKER'],webValidationLastAttemptAt:'2026-09-19T07:40:00.000Z'}]},
    queue:{maxConcurrentTasks:4,tasks:[staleAssessment,staleDiagnostic]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.equal(task.id,`${gameId}-web-runtime-repair-v1`);
  assert.deepEqual(task.responsibleFiles,[`web-games/${gameId}/index.html`]);
  assert.ok(task.evidence.includes('company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'));
  assert.ok(task.evidence.includes('recovery-exact-stage:WEB_REPAIR'));
  assert.ok(task.evidence.includes('diagnostic:TOUCH_ACTION_UNSPECIFIED'));
  assert.ok(task.evidence.includes('diagnostic-key:TOUCH_ACTION_UNSPECIFIED:index.html'));
  assert.ok(task.evidence.includes('diagnostic-responsibility-shadow:GAME_INPUT'));
  assert.ok(task.evidence.includes('diagnostic-carryover:EXACT_WEB_REPAIR'));
  assert.match(task.goal,/\[WEB_REPAIR\]/);
  assert.match(task.goal,/\[COMPANY_RUNTIME_FAILURE_EVIDENCE\]/);
  assert.match(task.goal,/requested-stage=WEB_REPAIR/);
  assert.match(task.goal,/implementation-reason=MOBILE_TOUCH_ACTION_NOT_CONNECTED/);
  assert.doesNotMatch(task.goal,/routing-blocker=vibe-web-implementation-required:WEB_REPAIR:MOBILE_TOUCH_ACTION_NOT_CONNECTED/);
  assert.match(task.goal,/routing-blocker=web-gameplay-music:DISTINCT_RUNTIME_BLOCKER/);
  assert.match(task.goal,/\[WEB_REPAIR_IMPLEMENTATION_HINTS\]/);
  assert.match(task.goal,/모바일 touch\/pointer 입력을 실제 게임 액션 함수와 상태 변화에 직접 연결/);
  assert.match(task.goal,/no-op 수정은 금지/);
  for(const staleId of [staleAssessment.id,staleDiagnostic.id]){
    const stale=result.queue.tasks.find(row=>row.id===staleId);
    assert.equal(stale.status,'cancelled');
    assert.equal(stale.blocker,'superseded-by:VIBE_WEB_REPAIR');
    assert.equal(stale.lastOutcome,'SUPERSEDED_BY_EXACT_WEB_REPAIR');
    assert.ok(stale.evidence.includes('superseded-by:VIBE_WEB_REPAIR'));
  }
});

test('existing queued exact Web repair refreshes its goal from latest company runtime evidence',()=>{
  const root=tempRepo();
  const gameId='refresh-web-runtime';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing game</main></body></html>','utf8');
  const exact={
    id:`${gameId}-web-runtime-repair-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'old generic repair goal',releaseState:'development-confirmed',status:'queued',retries:1,maxRetries:2,blocker:null,
    evidence:['company-runtime-state:WEB_VIBE_REPAIR_REQUIRED']
  };
  const diagnostic={
    id:`${gameId}-diagnostic-bundle-dom-index-html`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'stale diagnostic',
    releaseState:'development-confirmed',status:'cancelled',retries:0,maxRetries:2,blocker:'superseded-by:VIBE_WEB_REPAIR',
    evidence:['diagnostic:DOM_NULL_EVENT_BIND','diagnostic-key:DOM_NULL_EVENT_BIND:index.html']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Refresh Web Runtime',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[{
      gameId,gameName:'Refresh Web Runtime',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_REPAIR',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`,
      vibeWebRequestedStage:'WEB_REPAIR',
      vibeWebImplementationReason:'REAL_GAME_MECHANIC_COUNT_TOO_LOW',
      routingBlockers:['vibe-web-implementation-required:WEB_REPAIR:REAL_GAME_MECHANIC_COUNT_TOO_LOW:2:5'],
      webValidationLastAttemptAt:'2026-09-19T07:50:00.000Z'
    }]},
    queue:{maxConcurrentTasks:20,tasks:[exact,diagnostic]},repoRoot:root,maxConcurrentTasks:20
  });
  const refreshed=result.queue.tasks.find(row=>row.id===exact.id);
  assert.ok(refreshed);
  assert.equal(refreshed.status,'queued');
  assert.match(refreshed.goal,/\[COMPANY_RUNTIME_FAILURE_EVIDENCE\]/);
  assert.match(refreshed.goal,/implementation-reason=REAL_GAME_MECHANIC_COUNT_TOO_LOW/);
  assert.doesNotMatch(refreshed.goal,/routing-blocker=vibe-web-implementation-required:WEB_REPAIR:REAL_GAME_MECHANIC_COUNT_TOO_LOW:2:5/);
  assert.match(refreshed.goal,/\[WEB_REPAIR_IMPLEMENTATION_HINTS\]/);
  assert.match(refreshed.goal,/누락된 승인 gameplay mechanic을 실제 입력과 상태 변화가 있는 기능으로 구현/);
  assert.match(refreshed.goal,/last-validation-at=2026-09-19T07:50:00.000Z/);
  assert.ok(refreshed.evidence.includes('company-runtime-failure-evidence:refreshed'));
  assert.ok(refreshed.evidence.includes('diagnostic:DOM_NULL_EVENT_BIND'));
  assert.ok(refreshed.evidence.includes('diagnostic-key:DOM_NULL_EVENT_BIND:index.html'));
  assert.ok(refreshed.evidence.includes('diagnostic-responsibility-shadow:GAME_INPUT'));
  assert.ok(refreshed.evidence.includes('diagnostic-carryover:EXACT_WEB_REPAIR'));
});

test('supervised exact Web repair keeps supervisor goal when runtime evidence refreshes',()=>{
  const root=tempRepo();
  const gameId='supervised-refresh-web-runtime';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing game</main></body></html>','utf8');
  const exact={
    id:`${gameId}-web-runtime-repair-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'[SUPERVISED_WEB_COAUTHORING]\n[WEB_BASE_IMPLEMENTATION]\nkeep this supervisor decomposition',
    releaseState:'development-confirmed',status:'queued',retries:0,maxRetries:2,blocker:null,
    productionMode:'SUPERVISED_VIBE_COAUTHORING',supervisionApproved:false,
    supervisionContract:{required:true,automaticPromotionAllowed:false},
    evidence:['company-runtime-state:WEB_VIBE_REPAIR_REQUIRED','supervised-web-build:required']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Supervised Refresh Web Runtime',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[{
      gameId,gameName:'Supervised Refresh Web Runtime',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_REPAIR',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`,
      vibeWebRequestedStage:'WEB_BASE_IMPLEMENTATION',
      vibeWebImplementationReason:'REAL_GAME_MECHANIC_COUNT_TOO_LOW:0:5|REAL_PLAYABLE_WEB_GAME_REQUIRED',
      webValidationLastAttemptAt:'2026-09-20T00:01:00.000Z'
    }]},
    queue:{maxConcurrentTasks:20,tasks:[exact]},repoRoot:root,maxConcurrentTasks:20
  });
  const refreshed=result.queue.tasks.find(row=>row.id===exact.id);
  assert.equal(refreshed.goal,exact.goal);
  assert.equal(refreshed.productionMode,'SUPERVISED_VIBE_COAUTHORING');
  assert.equal(refreshed.supervisionContract.required,true);
  assert.ok(refreshed.evidence.includes('company-runtime-failure-evidence:refreshed'));
  assert.ok(refreshed.evidence.includes('company-runtime-failure-evidence:supervised-goal-preserved'));
});

test('major WEB_REPAIR is supervised while a narrow micro repair remains autonomous',()=>{
  const root=tempRepo();
  for(const gameId of ['major-repair-web','micro-repair-web']){
    const sourceRoot=path.join(root,'web-games',gameId);
    fs.mkdirSync(sourceRoot,{recursive:true});
    fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing game</main></body></html>','utf8');
  }
  const catalog={games:[
    {id:'major-repair-web',name:'Major',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',hasWebArchive:true,webPath:'/web-games/major-repair-web/'},
    {id:'micro-repair-web',name:'Micro',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',hasWebArchive:true,webPath:'/web-games/micro-repair-web/'}
  ]};
  const developmentQueue={items:[
    {gameId:'major-repair-web',gameName:'Major',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_REPAIR',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:'web-games/major-repair-web',sourcePath:'web-games/major-repair-web',vibeWebRequestedStage:'WEB_REPAIR',vibeWebImplementationReason:'REAL_GAME_MECHANIC_COUNT_TOO_LOW:0:5|REAL_PLAYABLE_WEB_GAME_REQUIRED'},
    {gameId:'micro-repair-web',gameName:'Micro',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_REPAIR',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:'web-games/micro-repair-web',sourcePath:'web-games/micro-repair-web',vibeWebRequestedStage:'WEB_REPAIR',vibeWebImplementationReason:'MOBILE_TOUCH_ACTION_NOT_CONNECTED'}
  ]};
  const result=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue,queue:{maxConcurrentTasks:20,tasks:[]},repoRoot:root,maxConcurrentTasks:20});
  const major=result.queue.tasks.find(row=>row.gameId==='major-repair-web'&&row.id.endsWith('-web-runtime-repair-v1'));
  const micro=result.queue.tasks.find(row=>row.gameId==='micro-repair-web'&&row.id.endsWith('-web-runtime-repair-v1'));
  assert.equal(major.productionMode,'SUPERVISED_VIBE_COAUTHORING');
  assert.equal(major.supervisionContract.required,true);
  assert.ok(major.evidence.includes('supervised-web-build:required'));
  assert.equal(micro.productionMode,'AUTONOMOUS_VIBE');
  assert.equal(micro.supervisionContract,null);
});
test('central DESIGN_ONLY authority cancels stale production implementation without touching study work',()=>{
  const root=tempRepo();
  const stale={id:'stale-dev',gameId:'crystal-defense',target:'web',department:'development',type:'implementation',sourceRoot:'web-games/crystal-defense',goal:'old development work',releaseState:'development-confirmed',status:'running',reservationId:'run-1',reservationRunId:'run-1',reservationRunAttempt:1,reservedAt:'2026-09-18T10:00:00Z'};
  const study={id:'study-external',gameId:'external-tictactoe',target:'web',department:'learning',type:'game-study',goal:'study',status:'running'};
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:'crystal-defense',name:'Crystal Defense',webPath:'/web-games/crystal-defense/',hasWebArchive:true,homepageWebPlayable:true,productionClass:'DESIGN_ONLY',homepageCategory:'design-only',lifecycleState:'ACTIVE'}]},
    queue:{tasks:[stale,study]},repoRoot:root,maxConcurrentTasks:4
  });
  const cancelled=result.queue.tasks.find(t=>t.id==='stale-dev');
  const preserved=result.queue.tasks.find(t=>t.id==='study-external');
  assert.equal(result.planned,false);
  assert.equal(cancelled.status,'cancelled');
  assert.equal(cancelled.blocker,'production-authority-inactive:DESIGN_ONLY');
  assert.equal(cancelled.lastOutcome,'CANCELLED_BY_CENTRAL_PRODUCTION_AUTHORITY');
  assert.equal(cancelled.reservationId,null);
  assert.ok(cancelled.evidence.includes('production-authority-sync:DESIGN_ONLY'));
  assert.equal(preserved.status,'running');
  assert.equal(preserved.blocker,null);
});

test('verified internal-release focused Roblox caretaker survives stale DESIGN_ONLY catalog authority',()=>{
  const root=tempRepo();
  const task={
    id:'cozy-focus',gameId:'cozy-island',target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/cozy-island',releaseState:'release-confirmed',status:'cancelled',
    blocker:'production-authority-inactive:DESIGN_ONLY',lastOutcome:'CANCELLED_BY_CENTRAL_PRODUCTION_AUTHORITY',
    postReleaseFocused:true,priority:'critical',evidence:[
      'post-release-focused:yes','focus-release-kind:INTERNAL_PLATFORM_RELEASE','internal-release-focused:yes',
      'production-authority-sync:DESIGN_ONLY'
    ]
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:'cozy-island',productionClass:'DESIGN_ONLY',homepageCategory:'design-only',lifecycleState:'ACTIVE'}]},
    queue:{tasks:[task]},repoRoot:root,maxConcurrentTasks:4
  });
  const restored=result.queue.tasks.find(row=>row.id==='cozy-focus');
  assert.equal(restored.status,'queued');
  assert.equal(restored.blocker,null);
  assert.equal(restored.releaseState,'release-confirmed');
  assert.equal(restored.lastOutcome,'RESTORED_BY_CENTRAL_PRODUCTION_AUTHORITY');
  assert.ok(restored.evidence.includes('production-authority-restored:VERIFIED_INTERNAL_OR_PUBLIC_RELEASE'));
});

test('stale lifecycle cancellation resumes only current exact owner-focused development',()=>{
  const root=tempRepo();
  try{
    const policyPath=path.join(root,'company-learning/platform-release-roadmap.json');
    const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
    policy.developmentLifecycleMachine={focusedDevelopmentCaretakers:{
      enabled:true,targetFocusedGames:3,maxFocusedGames:3,
      focusScope:'OWNER_EXACT_GAME_AND_PLATFORM_ONLY',
      ownerFocusedGameIds:['simple-rpg','fantasy-survival','cozy-island'],
      ownerFocusedGamePlatforms:{'simple-rpg':'ROBLOX','fantasy-survival':'WEB','cozy-island':'WEB'},
      completionPursuit:{enabled:true,nonFocusedDevelopmentContinues:true}
    }};
    policy.permanentProjectRemoval={ids:['permanently-removed']};
    fs.writeFileSync(policyPath,JSON.stringify(policy));
    const task=(id,gameId,target='roblox',blocker='lifecycle-inactive:REMOVED_PERMANENTLY')=>({
      id,gameId,target,department:'development',type:'implementation',
      sourceRoot:`${target}-games/${gameId}`,responsibleFiles:[`${target}-games/${gameId}/server/Game.server.luau`],
      goal:'resume existing gameplay safely',status:'cancelled',blocker,
      lastOutcome:'CANCELLED_BY_OWNER_PERMANENT_REMOVAL',releaseState:'development-confirmed',
      reservationId:'old',reservationRunId:'old',reservationRunAttempt:1,reservedAt:'2026-10-01T00:00:00Z',
      evidence:['lifecycle-sync:REMOVED_PERMANENTLY','owner-permanent-removal:yes']
    });
    const queue={maxConcurrentTasks:20,tasks:[
      task('focused','simple-rpg'),
      task('wrong-platform','cozy-island'),
      task('removed','permanently-removed'),
      task('ordinary','ordinary'),
      task('manual-stop','simple-rpg','roblox','owner-stop-requested')
    ]};
    const catalog={permanentRemovalPolicy:{ids:['permanently-removed'],reentryAllowed:false},
      games:['simple-rpg','cozy-island','permanently-removed','ordinary'].map(id=>({
        id,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'
      }))};
    const result=planVibe2AutonomousTasks({status:{projects:[]},catalog,queue,repoRoot:root,
      maxConcurrentTasks:4,queueMaxConcurrentTasks:20,planningBacklogTarget:4});
    const byId=new Map(result.queue.tasks.map(row=>[row.id,row]));
    const resumed=byId.get('focused');
    assert.equal(resumed.status,'queued');
    assert.equal(resumed.blocker,null);
    assert.equal(resumed.reservationId,null);
    assert.equal(resumed.lastOutcome,'RESTORED_BY_CURRENT_OWNER_FOCUS');
    assert.ok(resumed.evidence.includes('restored-from:lifecycle-inactive:REMOVED_PERMANENTLY'));
    for(const id of ['wrong-platform','removed','ordinary','manual-stop'])
      assert.equal(byId.get(id).status,'cancelled',id+' must not be revived');
    assert.equal(byId.get('removed').blocker,'lifecycle-inactive:REMOVED_PERMANENTLY');
    assert.equal(byId.get('manual-stop').blocker,'owner-stop-requested');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('lane-local reserve restores only owner-approved archived focus tasks without new queue work',()=>{
  const root=tempRepo();
  try{
    const policyFile=path.join(root,'company-learning/platform-release-roadmap.json');
    const current=JSON.parse(fs.readFileSync(policyFile,'utf8'));
    current.developmentLifecycleMachine={focusedDevelopmentCaretakers:{
      enabled:true,targetFocusedGames:3,maxFocusedGames:3,
      focusScope:'OWNER_EXACT_GAME_AND_PLATFORM_ONLY',
      ownerFocusedGameIds:['simple-rpg','fantasy-survival','cozy-island'],
      ownerFocusedGamePlatforms:{'simple-rpg':'ROBLOX','fantasy-survival':'WEB','cozy-island':'WEB'},
      completionPursuit:{enabled:true,nonFocusedDevelopmentContinues:true}
    }};
    fs.writeFileSync(policyFile,JSON.stringify(current));
    const make=(id,gameId,target='roblox')=>({
      id,gameId,target,department:'development',type:'implementation',
      sourceRoot:`${target}-games/${gameId}`,
      status:'cancelled',blocker:'lifecycle-inactive:REMOVED_PERMANENTLY',
      releaseState:'development-confirmed',lastOutcome:'CANCELLED_BY_OWNER_PERMANENT_REMOVAL',
      retries:19,ownerDevelopmentHold:false,evidence:['owner-permanent-removal:yes'],
      reservationId:'old',reservationRunId:'old',reservationRunAttempt:2,reservedAt:'2026-10-01'
    });
    const queue={version:1,maxConcurrentTasks:200,tasks:[
      make('simple-1','simple-rpg'),make('simple-2','simple-rpg'),
      make('web-focused','fantasy-survival','web'),
      make('wrong-platform','cozy-island','roblox'),
      make('truly-removed','removed-game'),
      make('unfocused','ordinary'),
      {...make('queued','ordinary'),status:'queued',blocker:null}
    ]};
    const catalog={permanentRemovalPolicy:{ids:['removed-game']},
      games:['simple-rpg','fantasy-survival','cozy-island','removed-game','ordinary']
        .map(id=>({id,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}))};
    const r=restoreApprovedOwnerFocusedCancelledTasks({queue,catalog,repoRoot:root});
    assert.equal(r.restored,3);
    assert.deepEqual(r.taskIds,['simple-1','simple-2','web-focused']);
    const byId=new Map(r.queue.tasks.map(x=>[x.id,x]));
    assert.equal(byId.get('simple-1').status,'queued');
    assert.equal(byId.get('simple-1').priority,undefined);
    assert.equal(byId.get('simple-1').retries,19);
    assert.equal(byId.get('simple-1').reservationId,null);
    assert.equal(byId.get('simple-1').lastOutcome,'RESTORED_BY_CURRENT_OWNER_FOCUS');
    for(const id of ['wrong-platform','truly-removed','unfocused'])
      assert.equal(byId.get(id).status,'cancelled',id+' must stay cancelled');
    assert.equal(byId.get('queued').status,'queued');
    const again=restoreApprovedOwnerFocusedCancelledTasks({queue:r.queue,catalog,repoRoot:root});
    assert.equal(again.restored,0);
    assert.deepEqual(again.queue,r.queue);
    assert.throws(()=>restoreApprovedOwnerFocusedCancelledTasks({
      queue:{...r.queue,queueStorage:{version:1}},catalog,repoRoot:root
    }),/UNPACKED_QUEUE/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('registered historical Roblox maintenance survives catalog absence and revives stale lifecycle cancellation',()=>{
  const root=tempRepo();
  const task={
    id:'historical-maintenance',gameId:'historical-game',target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/historical-game',releaseState:'development-confirmed',status:'cancelled',
    blocker:'lifecycle-inactive:MISSING_FROM_CATALOG',postReleaseFocused:true,
    packageLongWorkProtected:true,packageRole:'implementation-owner',evidence:[
      'post-release-focused:yes','historical-deployment-recovery:yes','historical-current-release-claim:NO',
      'maintenance-registry:company-learning/roblox-sustained-maintenance.json','lifecycle-sync:MISSING_FROM_CATALOG'
    ]
  };
  const historicalRegistry={assets:[{
    gameId:'historical-game',sourceRoot:'roblox-games/historical-game',maintenanceEligible:true,currentReleaseClaim:false,
    recoveryState:'HISTORICAL_PUBLICATION_TARGET_VERIFIED'
  }]};
  const result=planVibe2AutonomousTasks({status:{projects:[]},catalog:{games:[]},queue:{tasks:[task]},historicalRegistry,repoRoot:root,maxConcurrentTasks:4});
  const revived=result.queue.tasks.find(row=>row.id==='historical-maintenance');
  assert.equal(result.planned,false);
  assert.equal(revived.status,'queued');
  assert.equal(revived.blocker,null);
  assert.equal(revived.lastOutcome,null);
  assert.equal(revived.historicalDeploymentRecovery,true);
  assert.ok(revived.evidence.includes('lifecycle-sync:HISTORICAL_REGISTRY_ACTIVE'));
  assert.ok(revived.evidence.includes('self-recovery:HISTORICAL_DEPLOYMENT_FLAG_RESTORED'));
});

test('owner permanent removal hard-cancels historical maintenance and cannot revive',()=>{
  const root=tempRepo();
  const id='removed-game';
  const task={
    id:'removed-maintenance',gameId:id,target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/removed-game',releaseState:'development-confirmed',status:'queued',
    postReleaseFocused:true,historicalDeploymentRecovery:true,packageLongWorkProtected:true,packageRole:'implementation-owner',
    evidence:['historical-deployment-recovery:yes','historical-current-release-claim:NO','maintenance-registry:company-learning/roblox-sustained-maintenance.json']
  };
  const historicalRegistry={assets:[{
    gameId:id,sourceRoot:'roblox-games/removed-game',maintenanceEligible:true,currentReleaseClaim:false,
    recoveryState:'HISTORICAL_PUBLICATION_TARGET_VERIFIED'
  }]};
  const catalog={
    permanentRemovalPolicy:{ids:[id],reentryAllowed:false,automaticRecoveryAllowed:false,automaticMaintenanceAllowed:false},
    games:[{id,homepageCategory:'development-confirmed',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]
  };
  const result=planVibe2AutonomousTasks({status:{projects:[]},catalog,queue:{tasks:[task]},historicalRegistry,repoRoot:root,maxConcurrentTasks:4});
  const cancelled=result.queue.tasks.find(row=>row.id==='removed-maintenance');
  assert.equal(cancelled.status,'cancelled');
  assert.equal(cancelled.blocker,'lifecycle-inactive:REMOVED_PERMANENTLY');
  assert.equal(cancelled.lastOutcome,'CANCELLED_BY_OWNER_PERMANENT_REMOVAL');
  assert.equal(cancelled.postReleaseFocused,false);
  assert.equal(cancelled.historicalDeploymentRecovery,false);
  assert.ok(cancelled.evidence.includes('owner-permanent-removal:yes'));
});

test('historical flags alone cannot bypass catalog authority without registry eligibility',()=>{
  const root=tempRepo();
  const task={
    id:'forged-historical',gameId:'missing-game',target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/missing-game',releaseState:'development-confirmed',status:'queued',
    postReleaseFocused:true,historicalDeploymentRecovery:true,packageLongWorkProtected:true,packageRole:'implementation-owner',
    evidence:['historical-deployment-recovery:yes','maintenance-registry:company-learning/roblox-sustained-maintenance.json']
  };
  const result=planVibe2AutonomousTasks({status:{projects:[]},catalog:{games:[]},queue:{tasks:[task]},historicalRegistry:{assets:[]},repoRoot:root,maxConcurrentTasks:4});
  const cancelled=result.queue.tasks.find(row=>row.id==='forged-historical');
  assert.equal(cancelled.status,'cancelled');
  assert.equal(cancelled.blocker,'lifecycle-inactive:MISSING_FROM_CATALOG');
});

test('historical baseline policy metadata remains reusable under current roadmap authority',()=>{
  const root=tempRepo();
  const evidence=latestDevelopmentBaselineEvidence('demo',root);
  assert.equal(evidence.ready,true);
  assert.equal(evidence.policySource,'company-learning/platform-release-roadmap.json');
  assert.equal(evidence.historicalPolicyDocument,'COMPANY_FLOW.md');
});


test('release-confirmed web archive is never an autonomous feature target',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTasks({status,catalog,queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(result.planned,true);
  assert.equal(result.tasks.some(t=>t.gameId==='release-web'),false);
});

test('release-confirmed Android remains held despite historical Development Baseline evidence',()=>{
  const root=tempRepo();
  const releaseCatalog={games:[
    {id:'demo',homepageCategory:'release-confirmed'},
    {id:'release-web',webPath:'/web-games/release-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'release-confirmed'}
  ]};
  const evidence=latestDevelopmentBaselineEvidence('demo',root);
  assert.equal(evidence.ready,true);
  const result=planVibe2AutonomousTask({status,catalog:releaseCatalog,queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(result.planned,false);
  assert.equal(result.reason,'NO_CONFIRMED_PRODUCTION_PROJECT');
  assert.equal(result.tasks.length,0,'legacy Android baseline cannot override current owner hold');
});

test('release-confirmed Unity cannot enter Tier1 without Development Baseline PASS',()=>{
  const root=tempRepo();
  fs.rmSync(path.join(root,'design','demo'),{recursive:true,force:true});
  const releaseCatalog={games:[{id:'demo',homepageCategory:'release-confirmed'}]};
  const result=planVibe2AutonomousTask({status,catalog:releaseCatalog,queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BASELINE_REQUIRED');
  assert.deepEqual(result.blockedTier1GameIds,['demo']);
});

test('partial or forged-looking Development Baseline evidence cannot unlock Tier1',()=>{
  const root=tempRepo();
  writeDevelopmentBaseline(root,'demo',{
    evidence:{
      webGameplay:{required:true,pass:true},
      unityProject:{required:true,present:true,path:'unity-games/demo'},
      unityTechnical:{required:true,pass:false}
    }
  });
  assert.equal(latestDevelopmentBaselineEvidence('demo',root).ready,false);
  const result=planVibe2AutonomousTask({status,catalog:{games:[{id:'demo',homepageCategory:'release-confirmed'}]},queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BASELINE_REQUIRED');
});

test('development-confirmed Unity is not autonomous source development before promotion',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTask({
    status,
    catalog:{games:[{id:'demo',homepageCategory:'development-confirmed'}]},
    queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'NO_CONFIRMED_PRODUCTION_PROJECT');
});

test('planner never selects Unity project without owner PASS',()=>{
  const root=tempRepo();
  const result=planVibe2AutonomousTask({
    status:{projects:[{gameId:'demo',ownerDecision:'WAIT',target:'unity-android',projectPath:'unity-games/demo'}]},
    catalog:{games:[{id:'demo',homepageCategory:'release-confirmed'}]},queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'NO_CONFIRMED_PRODUCTION_PROJECT');
});

test('active source root does not block same-game non-overlapping planning',()=>{
  const root=tempRepo();
  // 이 케이스의 개발 가능 타깃은 과거 Android 앱이 아니라 동일 Unity 원본의 WebGL이다.
  fs.mkdirSync(path.join(root,'unity-games/demo/ProjectSettings'),{recursive:true});
  fs.writeFileSync(path.join(root,'unity-games/demo/ProjectSettings/ProjectVersion.txt'),'m_EditorVersion: 6000.6.0f1\n');
  const mixedCatalog={games:[
    {id:'demo',homepageCategory:'release-confirmed'},
    {id:'dev-web',webPath:'/web-games/dev-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}
  ]};
  const result=planVibe2AutonomousTasks({
    status,catalog:mixedCatalog,
    queue:{maxConcurrentTasks:4,tasks:[{id:'demo-active',gameId:'demo',sourceRoot:'unity-games/demo',target:'unity',goal:'active',releaseState:'release-confirmed',status:'running',responsibleFiles:['unity-games/demo/Assets/Scripts/Active.cs']}]},
    repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.tasks.some(t=>t.gameId==='demo'),true);
  assert.equal(result.tasks.some(t=>t.gameId==='dev-web'),true);
  assert.equal(result.tasks.filter(t=>t.gameId==='demo').every(task=>!(task.responsibleFiles||[]).includes('unity-games/demo/Assets/Scripts/Active.cs')),true);
});

test('development web is assessed before deterministic diagnostics',()=>{
  const root=tempRepo();
  const webRoot=path.join(root,'web-games/diag-web');
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><head><title>Diag</title></head><body><button>Play</button></body></html>\n','utf8');
  const result=planVibe2AutonomousTask({
    status:{projects:[]},
    catalog:{games:[{id:'diag-web',webPath:'/web-games/diag-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}]},
    queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  assert.equal(result.task.gameId,'diag-web');
  assert.equal(result.task.id,'diag-web-existing-web-assessment-v1');
  assert.deepEqual([...result.task.responsibleFiles],['web-games/diag-web/index.html']);
  assert.equal(result.task.evidence.includes('existing-web-assessment-required'),true);
  assert.equal(result.task.evidence.includes('strategy-decision:EXPLORATION'),true);
  assert.equal(result.task.ownerDirective,true);
});

test('planner groups disjoint post-assessment candidates into one work package',()=>{
  const root=tempRepo();
  const webRoot=path.join(root,'web-games/dev-web');
  fs.writeFileSync(path.join(webRoot,'index.html'),`<!doctype html><html><head><title>Dev</title></head><body data-spatial-dimension="2.5d" style="perspective:800px">${spatialFixture}<main>${'x'.repeat(900)}</main><button>Play</button></body></html>\n`,'utf8');
  fs.writeFileSync(path.join(webRoot,'extra.js'),'// TODO: harden secondary UI path\n','utf8');
  const assessed={id:'dev-web-existing-web-assessment-v1',gameId:'dev-web',target:'web',sourceRoot:'web-games/dev-web',status:'verified',goal:'assessment complete',evidence:['existing-web-assessment-required']};
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:'dev-web',webPath:'/web-games/dev-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}]},
    queue:{tasks:[assessed]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  assert.equal(result.packages.length,1);
  assert.equal(result.packages[0].tasks.length,2);
  assert.equal(new Set(result.packages[0].tasks.map(task=>task.packageId)).size,1);
  const responsible=result.packages[0].tasks.map(task=>[...task.responsibleFiles]);
  assert.equal(responsible[0].some(file=>responsible[1].includes(file)),false);
});

test('completed diagnostic package is never recreated after assessment and completion',()=>{
  const root=tempRepo();
  const webRoot=path.join(root,'web-games/diag-web');
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),`<!doctype html><html><head><title>Diag</title></head><body data-spatial-dimension="2.5d" style="perspective:800px">${spatialFixture}<main>${'x'.repeat(900)}</main><button>Play</button></body></html>`,'utf8');
  const diagCatalog={games:[{id:'diag-web',webPath:'/web-games/diag-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}]};
  const assessed={id:'diag-web-existing-web-assessment-v1',gameId:'diag-web',target:'web',sourceRoot:'web-games/diag-web',status:'verified',goal:'assessment complete',evidence:['existing-web-assessment-required']};
  const first=planVibe2AutonomousTask({status:{projects:[]},catalog:diagCatalog,queue:{tasks:[assessed]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(first.planned,true);
  const firstKeys=first.task.evidence.filter(x=>x.startsWith('diagnostic-key:'));
  assert.equal(firstKeys.length>0,true);
  const done={...first.task,status:'verified',result:'PASS'};
  const second=planVibe2AutonomousTask({status:{projects:[]},catalog:diagCatalog,queue:{tasks:[assessed,done]},repoRoot:root,maxConcurrentTasks:4});
  if(second.planned){
    assert.notEqual(second.task.id,first.task.id);
    const secondKeys=second.task.evidence.filter(x=>x.startsWith('diagnostic-key:'));
    assert.equal(secondKeys.some(x=>firstKeys.includes(x)),false);
  }else{
    assert.equal(['CAUSAL_REPLAN_REQUIRED','AWAITING_INDEPENDENT_CAUSAL_SIGNAL'].includes(second.reason),true);
  }
});

test('completed Unity Web package is not duplicated after completion and retains explicit expansion scopes',()=>{
  const root=tempRepo();
  fs.mkdirSync(path.join(root,'unity-games/demo/ProjectSettings'),{recursive:true});
  fs.writeFileSync(path.join(root,'unity-games/demo/ProjectSettings/ProjectVersion.txt'),'m_EditorVersion: 6000.6.0f1\n');
  const unityOnlyCatalog={games:[{id:'demo',homepageCategory:'release-confirmed'}]};
  const first=planVibe2AutonomousTask({status,catalog:unityOnlyCatalog,queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4});
  assert.equal(first.planned,true);
  const autoExpanded=first.task.evidence.includes('work-package-auto-expanded');
  const parallelPackage=(first.packages?.[0]?.tasks||[]).length>1;
  const nativeUnityBootstrap=first.task.evidence.includes('unity-web-first-stage')
    &&first.task.evidence.includes('source-root-bootstrap-required');
  if(nativeUnityBootstrap){
    // Unity Web 원본 코어 부트스트랩은 병렬 자산이 없더라도 유효한 최소 작업이다.
    assert.equal(first.task.sourceRoot,'unity-games/demo');
    assert.equal(first.task.unityWebDevelopment,true);
    assert.deepEqual(first.task.responsibleFiles,[
      'unity-games/demo/Assets/Scripts/GameCore.cs',
      'unity-games/demo/Assets/Scripts/RuntimeBootstrap.cs'
    ]);
  }else if(autoExpanded){
    assert.equal(first.task.evidence.filter(value=>value.startsWith('work-package-scope:')).length>=3,true);
    assert.equal(first.task.packageWorkUnits>first.task.taskWorkUnits,true);
  }else{
    assert.equal(parallelPackage,true);
    assert.equal(first.packages[0].accepted,true);
  }
  const done={...first.task,status:'verified',result:'PASS'};
  const second=planVibe2AutonomousTask({status,catalog:unityOnlyCatalog,queue:{tasks:[done]},repoRoot:root,maxConcurrentTasks:4});
  if(second.planned){
    assert.notEqual(second.task.id,first.task.id);
  }else{
    assert.equal(['CAUSAL_REPLAN_REQUIRED','AWAITING_INDEPENDENT_CAUSAL_SIGNAL'].includes(second.reason),true);
  }
});


test('creative rebuild receives verified multi-project transformative recombination context',()=>{
  const root=tempRepo();
  const webRoot=path.join(root,'web-games','dev-web');
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><body>STATUS: 준비<button data-action="start">검증 루프</button></body></html>','utf8');
  const recombinationMemory={
    version:1,
    recipes:[{
      id:'recombine-demo',
      sourceProjects:['block-blast','commercial-game'],
      featureBlend:['board-grid-placement','short-session','touch-input'],
      transformationOperator:'change-core-goal',
      authority:'transformative-recombination-context-only',
      assetStrategy:{newAssetRequired:true,outputMustBeNewExpression:true,rawPixelReuseAllowed:false},
      codeStrategy:{newImplementationRequired:true,verbatimSourceReuseAllowed:false}
    }]
  };
  const result=planVibe2AutonomousTask({
    status:{projects:[]},
    catalog:{games:[{id:'dev-web',name:'Dev Web',webPath:'/web-games/dev-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}]},
    queue:{tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:4,
    recombinationMemory
  });
  assert.equal(result.planned,true);
  assert.equal(result.task.gameId,'dev-web');
  assert.match(result.task.goal,/TRANSFORMATIVE_RECOMBINATION_CONTEXT/);
  assert.match(result.task.goal,/new code\/asset expression|새 코드\/새 에셋 표현/i);
  assert.equal(result.task.evidence.includes('recombination-recipe:recombine-demo'),true);
  assert.equal(result.task.evidence.includes('recombination-copy-mode:NO'),true);
  assert.equal(result.task.evidence.includes('recombination-original-modifier-required:YES'),true);
});

test('creative rebuild consumes latest approved design axes and skips incompatible recombination',()=>{
  const root=tempRepo();
  try{
    fs.writeFileSync(path.join(root,'web-games','dev-web','index.html'),'<!doctype html><button data-action="start">검증 루프</button>','utf8');
    writeStudioDesign(root,'dev-web',{genre:'Puzzle',styleLock:{id:'painted'},conceptLock:{id:'forest'}});
    const recipe=(id,genre)=>({id,sourceProjects:['one','two'],sourceDesignAxes:[{genre:{id:genre},style:{id:'painted'},concept:{id:'forest'}}],featureBlend:['touch-input'],transformationOperator:'change-core-goal',authority:'transformative-recombination-context-only',assetStrategy:{newAssetRequired:true,outputMustBeNewExpression:true},codeStrategy:{newImplementationRequired:true,verbatimSourceReuseAllowed:false}});
    const args={status:{projects:[]},catalog:{games:[{id:'dev-web',name:'Dev Web',webPath:'/web-games/dev-web/',hasWebArchive:true,homepageWebPlayable:true,homepageCategory:'development-confirmed'}]},queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4};
    const selected=planVibe2AutonomousTask({...args,recombinationMemory:{recipes:[recipe('wrong','Shooter'),recipe('right','Puzzle')]}});
    assert.equal(selected.planned,true);
    assert.ok(selected.task.evidence.includes('recombination-recipe:right'));
    assert.equal(selected.task.recombinationDesignAxes.genre.id,'Puzzle');
    assert.equal(selected.task.recombinationDesignAxes.style.id,'painted');
    assert.match(selected.task.goal,/transformation=adapt-within-approved-design/);
    const skipped=planVibe2AutonomousTask({...args,recombinationMemory:{recipes:[recipe('wrong','Shooter')]}});
    assert.equal(skipped.planned,true);
    assert.equal(skipped.task.evidence.some(row=>row.startsWith('recombination-recipe:')),false);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});


test('stale runtime repair state cannot reopen source work when catalog authority is no longer development confirmed',()=>{
  const root=tempRepo();
  const gameId='stale-runtime-state';
  const stale={
    id:`${gameId}-web-base-implementation-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'[WEB_BASE_IMPLEMENTATION] old bootstrap',
    releaseState:'development-confirmed',status:'cancelled',retries:0,maxRetries:2,blocker:'production-authority-inactive:DESIGN_ONLY',
    evidence:['source-root-bootstrap-required']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Stale Runtime State',productionClass:'DESIGN_ONLY',homepageCategory:'design-only',lifecycleState:'ACTIVE'}]},
    developmentQueue:{items:[{gameId,gameName:'Stale Runtime State',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`}]},
    queue:{maxConcurrentTasks:20,tasks:[stale]},repoRoot:root,maxConcurrentTasks:20
  });
  const preserved=result.queue.tasks.find(row=>row.id===stale.id);
  assert.equal(preserved.status,'cancelled');
  assert.equal(preserved.blocker,'production-authority-inactive:DESIGN_ONLY');
});


test('preservation pilot repairs flat gameplay before asset adaptation',()=>{
  const root=tempRepo();
  const gameId='preservation-web';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Preservation Web',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:false}]},
    developmentQueue:{items:[{
      gameId,gameName:'Preservation Web',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`,
      ownerPreservationPresentationUpgrade:true,presentationFirstPass:'ASSET_ADAPTATION'
    }]},
    queue:{maxConcurrentTasks:4,tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.equal(task.id,`${gameId}-web-startup-spatial-repair-v1`);
  assert.ok(task.evidence.includes('owner-directive:real-3d-final-gameplay'));
  assert.notEqual(task.id,`${gameId}-existing-web-assessment-v1`);
  assert.notEqual(task.id,`${gameId}-existing-web-development-continuation-v1`);
});

test('preservation presentation task is restored instead of superseded by generic Web repair',()=>{
  const root=tempRepo();
  const gameId='preserve-repair-web';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const cancelled={
    id:`${gameId}-presentation-asset-adaptation-v1`,
    gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'asset adaptation',releaseState:'development-confirmed',status:'cancelled',retries:1,
    blocker:'superseded-by:VIBE_WEB_REPAIR',lastOutcome:'SUPERSEDED_BY_EXACT_WEB_REPAIR',
    evidence:['presentation-quality-pipeline:v1','presentation-pass:ASSET_ADAPTATION']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Preserve Repair Web',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[{
      gameId,gameName:'Preserve Repair Web',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      webSourcePath:`web-games/${gameId}`,sourcePath:`web-games/${gameId}`,
      ownerPreservationPresentationUpgrade:true,presentationFirstPass:'ASSET_ADAPTATION'
    }]},
    queue:{maxConcurrentTasks:4,tasks:[cancelled]},repoRoot:root,maxConcurrentTasks:4
  });
  const restored=result.queue.tasks.find(row=>row.id===cancelled.id);
  assert.equal(restored.status,'queued');
  assert.equal(restored.blocker,null);
  assert.equal(restored.lastOutcome,'RESTORED_OWNER_PRESERVATION_PRESENTATION');
  assert.ok(restored.evidence.includes('owner-preservation-presentation-preempts-generic-web-repair'));
});


test('every active game platform uses the five-play minimum even when older config asks for one source edit',()=>{
  const root=tempRepo();
  fs.writeFileSync(path.join(root,'company-learning','vibe-autonomous-content-expansion-policy.json'),
    JSON.stringify({iterationExpectationEscalation:{
      status:'ACTIVE',
      allGamesGameplayImprovementContract:{minimumPerBuildUp:1},
      growth:{connectedImprovements:{base:1,stepEveryCycles:10,max:2}}
    }}));
  for(const focusPillar of ['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY']){
    for(const phase of ['BUILD_UP','REPAIR']){
      const result=resolveBuildUpIterationExpectation({repoRoot:root,cycle:1,phase,focusPillar});
      assert.equal(result.minimumPlayableImprovements,5);
      assert.ok(result.minimumConnectedImprovements>=5);
      assert.equal(result.visualIteration.startsAt,'F0_EXISTING_SOURCE_BIND');
      assert.equal(result.visualIteration.continuesThrough,'F9_AND_VERIFIED_NEXT_BUILD_UP');
    }
  }
});

test('build-up iteration expectation rises with verified cycles without adding pipeline stages',()=>{
  const root=tempRepo();
  fs.writeFileSync(path.join(root,'company-learning','vibe-autonomous-content-expansion-policy.json'),JSON.stringify({
    iterationExpectationEscalation:{
      status:'ACTIVE',
      previousVerifiedQualityBecomesNewFloor:true,
      verifiedOnlyAdvancesExpectation:true,
      queueAmplificationForbidden:true,
      newWorkflowForbidden:true,
      newStageForbidden:true,
      growth:{
        detailDepthLevel:{base:1,stepEveryCycles:1,max:null},
        connectedImprovements:{base:5,stepEveryCycles:2,max:8},
        meaningfulDistinctAxes:{base:2,stepEveryCycles:3,max:5},
        crossSystemConnections:{base:1,stepEveryCycles:2,max:4},
        activeDetailDimensions:{base:2,stepEveryCycles:1,max:10},
        playerFacingProofs:{base:1,stepEveryCycles:3,max:4},
        connectedContentBundles:{base:0,stepEveryCycles:2,max:3},
        sourceCompositionDepthLevel:{base:1,stepEveryCycles:1,max:null},
        activeSourceCompositionDimensions:{base:2,stepEveryCycles:1,max:12}
      },
      sourceCompositionDimensions:[
        'CORE_LOOP_ORCHESTRATION','WORLD_STATE_AND_EVENT_CAUSALITY','ENCOUNTER_BEHAVIOR_AND_COUNTERPLAY','CONTENT_GRAPH_AND_PROGRESSION_NETWORK',
        'CINEMATIC_CUTSCENE_AND_EVENT_BINDING','INTRO_LOADING_AND_SESSION_CONTINUITY','MENU_HUB_AND_META_LOOP_INTEGRATION','NPC_CHARACTER_REACTIVITY',
        'QUEST_STORY_AND_DISCOVERY_CHAINING','MID_LATE_ENDGAME_AND_REPLAY_STRUCTURE','PRESENTATION_AUDIO_VFX_MOTION_TIMING','PERFORMANCE_STREAMING_SAVE_AND_NETWORK_RESILIENCE'
      ],
      assetLibrarySourceParity:{status:'ACTIVE',libraryPath:'company-asset-library.json',sourceMustKeepPaceWithApplicableAssetCapability:true,applicableOnly:true,assetOnlySwapCountsAsEvolution:false}
    }
  },null,2),'utf8');
  fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify({
    version:50,
    assets:['BUILDING','CHARACTER','CREATURE','ENVIRONMENT','MATERIAL','MOTION','PROP','SKILL','UI','VFX','WEAPON'].map((family,index)=>({id:`asset-${index}`,family}))
  },null,2),'utf8');
  const first=resolveBuildUpIterationExpectation({repoRoot:root,cycle:1,phase:'BUILD_UP',focusPillar:'CORE_FUN'});
  const third=resolveBuildUpIterationExpectation({repoRoot:root,cycle:3,phase:'BUILD_UP',focusPillar:'PROGRESSION'});
  const sixth=resolveBuildUpIterationExpectation({repoRoot:root,cycle:6,phase:'BUILD_UP',focusPillar:'PRESENTATION'});
  const repair=resolveBuildUpIterationExpectation({repoRoot:root,cycle:6,phase:'REPAIR',focusPillar:'STABILITY'});
  assert.equal(first.tier,'FOUNDATION_COMPLETENESS');
  assert.equal(first.minimumConnectedImprovements,5);
  assert.equal(first.minimumPlayableImprovements,5);
  assert.equal(repair.minimumPlayableImprovements,5);
  assert.ok(first.playableImprovementVerification.includes('EXACT_PLATFORM_PLAY_EVIDENCE'));
  assert.equal(third.tier,'COHERENT_CONTENT_EXPANSION');
  assert.ok(third.minimumConnectedImprovements>first.minimumConnectedImprovements);
  assert.ok(third.minimumCrossSystemConnections>first.minimumCrossSystemConnections);
  assert.equal(sixth.tier,'COMPOUND_DETAIL_EVOLUTION');
  assert.ok(sixth.detailDepthLevel>third.detailDepthLevel);
  assert.equal(first.visualIteration.startsAt,'F0_EXISTING_SOURCE_BIND');
  assert.equal(first.visualIteration.pixelArtOnlyIfGameStyleRequires,true);
  assert.equal(first.visualIteration.preserveGameplaySaveAuthority,true);
  assert.ok(sixth.visualIteration.activeAxes.length>first.visualIteration.activeAxes.length);
  assert.equal(sixth.visualIteration.namedAxesCompletedDoesNotStop,true);
  assert.ok(resolveBuildUpIterationExpectation({repoRoot:root,cycle:30,focusPillar:'PRESENTATION'}).visualIteration.depthLevel>sixth.visualIteration.depthLevel);
  assert.equal(sixth.midLateEndgameOrReplayDepthRequired,true);
  assert.equal(sixth.secondOrderDetailRequired,true);
  assert.ok(sixth.activeDetailDimensions.length>first.activeDetailDimensions.length);
  assert.ok(sixth.minimumPlayerFacingProofs>first.minimumPlayerFacingProofs);
  assert.ok(sixth.minimumConnectedContentBundles>first.minimumConnectedContentBundles);
  assert.ok(sixth.sourceCompositionDepthLevel>third.sourceCompositionDepthLevel);
  assert.ok(sixth.activeSourceCompositionDimensions.length>first.activeSourceCompositionDimensions.length);
  assert.equal(sixth.minimumActiveSourceCompositionDimensions,7);
  assert.ok(sixth.minimumConnectedImprovements>=sixth.minimumActiveSourceCompositionDimensions);
  assert.equal(sixth.assetLibraryPresent,true);
  assert.equal(sixth.assetLibraryVersion,50);
  assert.equal(sixth.assetLibraryFamilyCount,11);
  assert.equal(sixth.assetLibrarySourceParityRequired,true);
  assert.equal(sixth.assetOnlySwapCountsAsEvolution,false);
  assert.equal(sixth.sourceCompositionDepthUnbounded,true);
  assert.equal(sixth.qualitativeDetailDepthUnbounded,true);
  assert.equal(sixth.queueAmplificationForbidden,true);
  assert.equal(sixth.newWorkflowForbidden,true);
  assert.equal(sixth.newStageForbidden,true);
  assert.equal(sixth.studioRequired,false);
  assert.equal(sixth.internalAuditCanPassWithoutStudio,true);
  assert.equal(repair.expectationLevel,sixth.expectationLevel);
  assert.equal(repair.repairKeepsExpectation,true);
  assert.equal(repair.coherentContentExpansionRequired,false);
});

test('verified BUILD_UP cycles escalate from completeness to system depth to coherent content expansion',()=>{
  const root=tempRepo();
  const gameId='build-up-expectation-integration';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas><script>function attack(){} function quest(){} function reward(){}</script></body></html>\n','utf8');
  fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify({version:50,assets:[
    {id:'ui',family:'UI'},{id:'motion',family:'MOTION'},{id:'environment',family:'ENVIRONMENT'},{id:'vfx',family:'VFX'}
  ]},null,2),'utf8');
  writeStudioDesign(root,gameId);
  const project={gameId,name:'Build Up Expectation Integration',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const first=findStudioContinuousImprovementTask(project,root,{tasks:[]});
  assert.ok(first);
  assert.equal(first.studioQualityEvolution.qualityExpectation.tier,'FOUNDATION_COMPLETENESS');
  const firstVerified={...first,status:'verified',lastOutcome:'PASS'};
  const second=findStudioContinuousImprovementTask(project,root,{tasks:[firstVerified]});
  assert.ok(second);
  assert.equal(second.studioQualityEvolution.qualityExpectation.tier,'SYSTEM_DEPTH');
  assert.equal(second.studioQualityEvolution.qualityExpectation.comparativeBaselineRequired,true);
  const secondVerified={...second,status:'verified',lastOutcome:'PASS'};
  const third=findStudioContinuousImprovementTask(project,root,{tasks:[firstVerified,secondVerified]});
  assert.ok(third);
  assert.equal(third.studioQualityEvolution.qualityExpectation.tier,'COHERENT_CONTENT_EXPANSION');
  assert.equal(third.studioQualityEvolution.qualityExpectation.coherentContentExpansionRequired,true);
  assert.ok(third.studioQualityEvolution.requiredConnectedImprovements.min>first.studioQualityEvolution.requiredConnectedImprovements.min);
  assert.match(third.goal,/COHERENT_CONTENT_EXPANSION_REQUIRED/);
  assert.match(third.goal,/디테일 렌즈:/);
  assert.ok(third.studioQualityEvolution.qualityExpectation.activeDetailDimensions.length>=4);
  assert.equal(third.studioQualityEvolution.qualityExpectation.qualitativeDetailDepthUnbounded,true);
  assert.equal(third.studioQualityEvolution.requiredActiveDetailDimensions.min,third.studioQualityEvolution.qualityExpectation.minimumActiveDetailDimensions);
  assert.equal(third.studioQualityEvolution.requiredPlayerFacingProofs.min,third.studioQualityEvolution.qualityExpectation.minimumPlayerFacingProofs);
  assert.equal(third.studioQualityEvolution.requiredConnectedContentBundles.min,third.studioQualityEvolution.qualityExpectation.minimumConnectedContentBundles);
  assert.equal(third.studioQualityEvolution.requiredActiveSourceCompositionDimensions.min,third.studioQualityEvolution.qualityExpectation.minimumActiveSourceCompositionDimensions);
  assert.equal(third.studioQualityEvolution.assetLibrarySourceParity.required,true);
  assert.equal(third.studioQualityEvolution.assetLibrarySourceParity.libraryVersion,50);
  assert.ok(third.evidence.includes('studio-quality-asset-source-parity:REQUIRED'));
  assert.match(third.goal,/소스 구성 성장:/);
  assert.match(third.goal,/자산만 교체하고 상태·타이밍·플레이어 판단·콘텐츠 네트워크가 그대로면/);
  assert.match(third.goal,/같은 QA\/체크 재통과만 반복/);
  assert.match(third.goal,/내부 품질 감사와 기대치 상승 자체에는 Roblox Studio가 필수가 아니다/);
  assert.ok(third.evidence.includes('studio-quality-studio-required:NO'));
});

test('Roblox gameplay design focus prioritizes server and shared responsibility files',()=>{
  const root=tempRepo();
  const gameId='roblox-design-code-owner';
  const gameRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
  fs.mkdirSync(path.join(gameRoot,'shared'),{recursive:true});
  fs.mkdirSync(path.join(gameRoot,'client'),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server','Game.server.luau'),'local function attack(player) player:SetAttribute("Progress", 1) end\nreturn attack\n','utf8');
  fs.writeFileSync(path.join(gameRoot,'shared','GameConfig.luau'),'return { Damage = 10, Progression = true }\n','utf8');
  fs.writeFileSync(path.join(gameRoot,'client','Game.client.luau'),'local root = Instance.new("Frame")\nroot.Parent = game.Players.LocalPlayer.PlayerGui\n','utf8');
  writeStudioDesign(root,gameId);
  const project={gameId,name:'Roblox Design Code Owner',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`,playMode:'SINGLE',genre:'RPG',ownerFocusedCaretaker:true,focusCompletionContract:{enabled:true}};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(task);
  assert.equal(task.studioQualityEvolution.focusPillar,'CORE_FUN');
  assert.equal(task.studioQualityEvolution.gameplaySourceDeltaRequired,true);
  assert.equal(task.priority,'critical');
  assert.equal(task.focusCompletionContract.enabled,true);
  const ordinary=findStudioContinuousImprovementTask({...project,ownerFocusedCaretaker:false,focusCompletionContract:null},root,{tasks:[]},'CORE_FUN');
  assert.match(ordinary.goal,/\[DESIGN_IMPLEMENTATION_FLOW\]/);
  assert.doesNotMatch(ordinary.goal,/\[FOCUSED_BUILD_COMPLETION\]/);

  assert.match(task.goal,/\[FOCUSED_BUILD_COMPLETION\]/);
  for(const required of ['MAIN/A/B/c/@','규칙 ID','책임 함수','상태 전이','스토리 진행','그래픽·모션','재도전','F0~F9','runtimeVisualReview','픽셀 검사','연속 프레임','재촬영'])assert.ok(task.goal.includes(required),required);
  const primaryOwners=task.responsibleFiles.slice(0,2);
  assert.ok(primaryOwners.some(file=>file.endsWith('/server/Game.server.luau')));
  assert.ok(primaryOwners.some(file=>file.endsWith('/shared/GameConfig.luau')));
  assert.equal(primaryOwners.some(file=>file.endsWith('/client/Game.client.luau')),false);
  assert.ok(task.responsibleFiles.some(file=>file.endsWith('/client/Game.client.luau')));
});

test('first studio build-up cycle establishes presentation baseline even when noisy nonvisual signals exist',()=>{
  const root=tempRepo();
  const gameId='studio-first-cycle';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const project={
    gameId,name:'Studio First Cycle',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`,
    developmentValidation:{blockers:['MOBILE_TOUCH_ACTION_NOT_CONNECTED'],nextAction:'repair input later'}
  };
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]});
  assert.ok(task);
  assert.equal(task.studioQualityEvolution.phase,'BUILD_UP');
  assert.equal(task.studioQualityEvolution.focusPillar,'PRESENTATION');
  assert.equal(task.studioQualityEvolution.visibleRenderDeltaRequired,true);
  assert.equal(task.studioQualityEvolution.qualityExpectation.expectationLevel,1);
  assert.equal(task.studioQualityEvolution.requiredConnectedImprovements.min,5);
  assert.equal(task.studioQualityEvolution.requiredPlayableImprovements.min,5);
  assert.ok(task.goal.includes('매 기존 BUILD_UP 세대에서 최소 5개'));
  assert.ok(task.evidence.includes('studio-quality-min-playable-improvements:5'));
  assert.match(task.goal,/ITERATION_EXPECTATION_ESCALATION/);
  assert.ok(task.evidence.includes('studio-quality-expectation-tier:FOUNDATION_COMPLETENESS'));
  assert.ok(task.evidence.includes('graphics-evolution-before-after-comparison-required'));
});

test('legacy verified studio cycle without presentation is corrected to presentation on the next cycle',()=>{
  const root=tempRepo();
  const gameId='studio-legacy-baseline-recovery';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const project={
    gameId,name:'Studio Legacy Baseline Recovery',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`,
    developmentValidation:{blockers:['MOBILE_TOUCH_ACTION_NOT_CONNECTED']}
  };
  const legacy={
    id:`${gameId}-studio-evolution-v1`,
    gameId,target:'web',sourceRoot:`web-games/${gameId}`,status:'verified',lastOutcome:'PASS',
    evidence:['studio-quality-loop:v1'],
    studioQualityEvolution:{version:1,cycle:1,phase:'BUILD_UP',focusPillar:'STABILITY',nextCycleRequired:true}
  };
  const next=findStudioContinuousImprovementTask(project,root,{tasks:[legacy]});
  assert.ok(next);
  assert.equal(next.studioQualityEvolution.cycle,2);
  assert.equal(next.studioQualityEvolution.phase,'OPTIMIZE');
  assert.equal(next.studioQualityEvolution.focusPillar,'PRESENTATION');
  assert.equal(next.studioQualityEvolution.visibleRenderDeltaRequired,true);
  assert.ok(next.evidence.includes('graphics-evolution-before-after-comparison-required'));
});

test('verified studio quality package advances to a new large studio cycle instead of returning to micro work',()=>{
  const root=tempRepo();
  const gameId='studio-repeat-cycle';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  writeStudioDesign(root,gameId);
  const project={gameId,name:'Studio Repeat Cycle',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const first=findStudioContinuousImprovementTask(project,root,{tasks:[]});
  assert.ok(first);
  assert.equal(first.studioQualityEvolution.cycle,1);
  assert.equal(first.workUnits,7);
  const verified={...first,status:'verified',packageId:`${gameId}-wp-cycle1`,packageWorkUnits:10,lastOutcome:'PASS'};
  const second=findStudioContinuousImprovementTask(project,root,{tasks:[verified]});
  assert.ok(second);
  assert.equal(second.studioQualityEvolution.cycle,2);
  assert.equal(second.studioQualityEvolution.baselineId,first.id);
  assert.equal(second.studioQualityEvolution.nextCycleRequired,true);
  assert.equal(second.studioQualityEvolution.qualityExpectation.expectationLevel,2);
  assert.equal(second.studioQualityEvolution.qualityExpectation.tier,'SYSTEM_DEPTH');
  assert.equal(second.studioQualityEvolution.qualityExpectation.comparativeBaselineRequired,true);
  assert.equal(second.workUnits,7);
  assert.notEqual(second.id,first.id);
});

test('older studio failure does not pin later verified cycles in repair',()=>{
  const root=tempRepo();
  const gameId='studio-repair-recovery';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const project={gameId,name:'Studio Repair Recovery',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const failed={
    id:`${gameId}-studio-evolution-v1`,gameId,target:'web',sourceRoot:`web-games/${gameId}`,
    status:'failed',evidence:['studio-quality-loop:v1'],
    studioQualityEvolution:{version:1,cycle:1,phase:'BUILD_UP',focusPillar:'PRESENTATION',nextCycleRequired:true}
  };
  const verified={
    id:`${gameId}-studio-evolution-v2`,gameId,target:'web',sourceRoot:`web-games/${gameId}`,
    status:'verified',lastOutcome:'PASS',evidence:['studio-quality-loop:v1'],
    studioQualityEvolution:{version:1,cycle:2,phase:'BUILD_UP',focusPillar:'CORE_FUN',nextCycleRequired:true}
  };
  const next=findStudioContinuousImprovementTask(project,root,{tasks:[failed,verified]});
  assert.ok(next);
  assert.equal(next.id,`${gameId}-studio-evolution-v3`);
  assert.equal(next.studioQualityEvolution.cycle,2);
  assert.equal(next.studioQualityEvolution.phase,'OPTIMIZE');
  assert.equal(next.workUnits,7);
  assert.equal(next.maxRetries,null);
  assert.ok(next.evidence.includes('studio-quality-next-cycle-required:YES'));
});

test('full planner replaces low-value micro work with queued studio packages and repeats after verification',()=>{
  const root=tempRepo();
  const gameId='studio-full-queue-repeat';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'index.html'),`<!doctype html><html><body data-spatial-dimension="2.5d" style="perspective:900px"><canvas id="game"></canvas>${spatialFixture}<main>${'world '.repeat(180)}</main></body></html>\n`,'utf8');
  const validationDir=path.join(root,'design',gameId,'2026-09-24');
  fs.mkdirSync(validationDir,{recursive:true});
  fs.writeFileSync(path.join(validationDir,'development-validation-status.json'),JSON.stringify({gameId,state:'PASS',webStrictScore:90,blockers:[]},null,2),'utf8');

  // Repeated gameplay BUILD_UP must use the normal approved design gate.
  writeStudioDesign(root,gameId);
  const assessment={
    id:`${gameId}-existing-web-assessment-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],goal:'assessment complete',
    releaseState:'development-confirmed',status:'verified',retries:0,evidence:['existing-web-assessment-required']
  };
  const micro={
    id:`${gameId}-diagnostic-bundle-touch`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'touch-action 필요 여부만 최소 수정',priority:'normal',releaseState:'development-confirmed',status:'queued',retries:0,
    evidence:['diagnostic:TOUCH_ACTION_UNSPECIFIED','diagnostic-key:TOUCH_ACTION_UNSPECIFIED:index.html']
  };
  const catalogOnly={games:[{
    id:gameId,name:'Studio Full Queue Repeat',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',
    hasWebArchive:true,homepageWebPlayable:true,webPath:`/web-games/${gameId}/`
  }]};
  let working={maxConcurrentTasks:4,tasks:[assessment,micro]};
  let first=null;
  for(let i=0;i<20&&!first;i++){
    const result=planVibe2AutonomousTasks({
      status:{projects:[]},catalog:catalogOnly,queue:working,repoRoot:root,
      maxConcurrentTasks:4,queueMaxConcurrentTasks:4,planningBacklogTarget:4,planningBacklogMinimum:0
    });
    working=result.queue;
    first=working.tasks.find(row=>
      row.gameId===gameId
      &&String(row.status||'').trim().toLowerCase()==='queued'
      &&(row.evidence||[]).includes('studio-quality-loop:v1')
    )||null;
    if(first)break;
    working={...working,tasks:working.tasks.map(row=>
      row.gameId===gameId&&['queued','running'].includes(String(row.status||'').trim().toLowerCase())
        ?{...row,status:'verified',blocker:null,lastOutcome:'PASS',evidence:[...new Set([...(row.evidence||[]),'test-full-planner-prerequisite-verified'])]}
        :row
    )};
  }
  const cancelled=working.tasks.find(row=>row.id===micro.id);
  assert.equal(cancelled?.status,'cancelled');
  assert.equal(cancelled?.blocker,'superseded-by:STUDIO_QUALITY_PACKAGE');
  assert.ok(first,'full planner must eventually queue the first studio-quality package');
  assert.equal(first.taskWorkUnits,7);
  assert.equal(first.studioQualityEvolution?.cycle,1);
  assert.equal(first.studioQualityEvolution?.requiredConnectedImprovements?.min,5);
  assert.equal(first.studioQualityEvolution?.requiredConnectedImprovements?.max,null);
  assert.ok(first.evidence.includes('studio-quality-loop:v1'));

  const firstFocus=first.studioQualityEvolution?.focusPillar;
  working={...working,tasks:working.tasks.map(row=>
    row.gameId===gameId
      &&row.studioQualityEvolution?.cycle===first.studioQualityEvolution?.cycle
      &&(row.evidence||[]).includes('studio-quality-loop:v1')
      ?{...row,status:'verified',blocker:null,lastOutcome:'PASS'}
      :row
  )};
  let second=null;
  for(let i=0;i<40&&!second;i++){
    const result=planVibe2AutonomousTasks({
      status:{projects:[]},catalog:catalogOnly,queue:working,repoRoot:root,
      maxConcurrentTasks:4,queueMaxConcurrentTasks:4,planningBacklogTarget:4,planningBacklogMinimum:0
    });
    working=result.queue;
    second=working.tasks.find(row=>
      row.gameId===gameId
      &&row.id!==first.id
      &&row.studioQualityEvolution?.cycle===2
      &&String(row.status||'').trim().toLowerCase()==='queued'
      &&(row.evidence||[]).includes('studio-quality-loop:v1')
    )||null;
    if(second)break;
    working={...working,tasks:working.tasks.map(row=>
      row.gameId===gameId&&['queued','running'].includes(String(row.status||'').trim().toLowerCase())
        ?{...row,status:'verified',blocker:null,lastOutcome:'PASS',evidence:[...new Set([...(row.evidence||[]),'test-full-planner-between-cycle-verified'])]}
        :row
    )};
  }
  assert.ok(second,'verified studio package must cause the full planner to queue another large studio cycle; recent='+JSON.stringify(working.tasks.filter(row=>row.gameId===gameId).slice(-18).map(row=>({
    id:row.id,status:row.status,phase:row.studioQualityEvolution?.phase,
    cycle:row.studioQualityEvolution?.cycle,focus:row.studioQualityEvolution?.focusPillar,
    blocker:row.blocker
  }))));
  assert.notEqual(second.id,first.id);
  assert.equal(second.taskWorkUnits,7);
  assert.equal(second.studioQualityEvolution?.cycle,2);
  assert.ok(['PRESENTATION','CORE_FUN','USABILITY','PROGRESSION','STABILITY'].includes(second.studioQualityEvolution?.focusPillar));
  assert.equal(second.studioQualityEvolution?.baselineId,first.id);
  assert.equal(second.studioQualityEvolution?.nextCycleRequired,true);
  assert.ok(second.evidence.includes('studio-quality-loop:v1'));
});

test('web presentation planner discovers a real non-index game entry file',()=>{
  const root=tempRepo();
  const gameId='legacy-entry-web';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(path.join(webRoot,'legacy_entry_web-28.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const project={gameId,name:'Legacy Entry Web',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const task=findWebPresentationQualityTask(project,root,{tasks:[]});
  assert.ok(task);
  assert.equal(task.id,`${gameId}-presentation-asset-adaptation-v1`);
  assert.ok(task.responsibleFiles.includes(`web-games/${gameId}/legacy_entry_web-28.html`));
});

test('existing Web game presentation automatically selects optional UX and built-in tool candidates',()=>{
  const root=tempRepo();
  try{
    const gameId='old-survival-interface',dir=path.join(root,'web-games',gameId),file=path.join(dir,'index.html');
    fs.mkdirSync(dir,{recursive:true});
    const existing='<html><body><button onclick="openInventory()">장비</button><script>function openInventory(){inventoryPanel.hidden=false;} const craftRecipes=[];</script></body></html>';
    fs.writeFileSync(file,existing);
    const assets=path.join(root,'assets');fs.mkdirSync(assets,{recursive:true});
    for(const name of ['inventory-equipment.js','crafting-recipes.js','vibe-private-engine.js']){
      fs.writeFileSync(path.join(assets,name),'export const library = true;');
    }
    const project={gameId,engine:'web',genre:'SURVIVAL',releaseState:'development-confirmed',projectPath:'web-games/'+gameId};
    const task=findWebPresentationQualityTask(project,root,{tasks:[]});
    assert.ok(task);
    const sync=task.graphicsReplacementContract.menuDiversity.existingGameInterfaceSync;
    assert.equal(sync.status,'SOURCE_MATCH_CANDIDATES_NOT_APPLIED');
    assert.deepEqual(sync.sourceFiles,['web-games/'+gameId+'/index.html']);
    assert.ok(sync.externalAlgorithms.some(row=>row.id==='RECOGNITION_OVER_RECALL'));
    assert.ok(sync.internalToolMatches.some(row=>row.id==='INVENTORY_EQUIPMENT'));
    assert.ok(sync.internalToolMatches.some(row=>row.id==='CRAFTING'));
    assert.ok(sync.internalToolMatches.every(row=>row.optional&&!row.automaticImport&&!row.runtimeVerified));
    assert.equal(sync.firstPartyLibraryCount,2);
    assert.ok(sync.internalLibraryMatches.some(row=>row.library==='assets/inventory-equipment.js'));
    assert.ok(sync.internalLibraryMatches.some(row=>row.library==='assets/crafting-recipes.js'));
    assert.ok(!sync.internalLibraryMatches.some(row=>row.library==='assets/vibe-private-engine.js'));
    assert.ok(sync.internalLibraryMatches.every(row=>row.optional&&!row.automaticImport&&!row.runtimeVerified));
    assert.equal(sync.designMutation,false);assert.equal(sync.runtimeVerified,false);
    assert.match(task.goal,/EXISTING_GAME_INTERFACE_AUTO_MATCH/);
    assert.equal(fs.readFileSync(file,'utf8'),existing);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('existing Unity WebGL and Unity app match the same existing C# interface source',()=>{
  const root=tempRepo();
  try{
    const policyPath=path.join(root,'company-learning/platform-release-roadmap.json');
    const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
    policy.assetProductionParallelContract={enabled:true};fs.writeFileSync(policyPath,JSON.stringify(policy));
    fs.writeFileSync(path.join(root,'unity-games/demo/Assets/Scripts/UIController.cs'),'using UnityEngine.UI; public class UIController { void OpenInventory(){ inventoryPanel.SetActive(true); } }');
    const assets=path.join(root,'assets');fs.mkdirSync(assets,{recursive:true});
    fs.writeFileSync(path.join(assets,'inventory-equipment.js'),'export const library = true;');
    const project={gameId:'demo',name:'Unity Demo',engine:'unity',genre:'RPG',target:'unity',releaseState:'development-confirmed',projectPath:'unity-games/demo'};
    const web=findPresentationQualityTask({...project,firstStageUnityWeb:true},root,{tasks:[]});
    const app=findPresentationQualityTask({...project,firstStageUnityWeb:false},root,{tasks:[]});
    assert.ok(web&&app);
    const w=web.graphicsReplacementContract.menuDiversity.existingGameInterfaceSync;
    const a=app.graphicsReplacementContract.menuDiversity.existingGameInterfaceSync;
    assert.equal(w.platformBinding,'UNITY_WEBGL_SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE');
    assert.equal(a.platformBinding,'UNITY_APP_SAME_CANONICAL_UNITY_PROJECT_WITH_WEBGL');
    assert.deepEqual(w.externalAlgorithms.map(row=>row.id),a.externalAlgorithms.map(row=>row.id));
    assert.deepEqual(w.internalToolMatches.map(row=>row.id),a.internalToolMatches.map(row=>row.id));
    assert.deepEqual(w.internalLibraryMatches.map(row=>row.id),a.internalLibraryMatches.map(row=>row.id));
    assert.ok(w.internalLibraryMatches.some(row=>row.library==='assets/inventory-equipment.js'));
    assert.ok(w.internalLibraryMatches.every(row=>row.integration==='NATIVE_IMPLEMENTATION_IN_EXISTING_PROJECT'));
    assert.ok(w.sourceFiles.includes('unity-games/demo/Assets/Scripts/UIController.cs'));
    assert.ok(w.internalToolMatches.every(row=>row.integration==='NATIVE_IMPLEMENTATION_IN_EXISTING_PROJECT'));
    assert.equal(w.designMutation,false);assert.equal(w.noShadowUiPipeline,true);
    const id='no-interface-genre',dir=path.join(root,'web-games',id);
    fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(path.join(dir,'index.html'),'<html><body><canvas id="game"></canvas></body></html>');
    const noUi=findWebPresentationQualityTask({gameId:id,engine:'web',genre:'RPG',releaseState:'development-confirmed',projectPath:'web-games/'+id},root,{tasks:[]});
    assert.ok(noUi);
    assert.equal(noUi.graphicsReplacementContract.menuDiversity.existingGameInterfaceSync.status,'NO_SOURCE_MATCH');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('presentation quality passes are queued in canonical order',()=>{
  const root=tempRepo();
  const gameId='presentation-web';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const project={
    gameId,
    engine:'web',
    releaseState:'development-confirmed',
    projectPath:`web-games/${gameId}`,
    name:'Presentation Web'
  };
  const done=(id)=>({
    id,gameId,target:'web',department:'development',type:'implementation',sourceRoot:`web-games/${gameId}`,
    responsibleFiles:[`web-games/${gameId}/index.html`],goal:'done',releaseState:'development-confirmed',
    status:'verified',retries:0,maxRetries:2,evidence:[]
  });
  let queue={tasks:[]};
  const first=findWebPresentationQualityTask(project,root,queue);
  assert.equal(first.id,`${gameId}-presentation-asset-adaptation-v1`);
  assert.ok(first.evidence.includes('presentation-pass:ASSET_ADAPTATION'));
  assert.equal(first.estimatedRisk,'high');
  assert.equal(first.speculativeEligible,true);
  assert.equal(first.atomicNeuronMode,'PER_TASK_MICRO_FANIN');
  assert.equal(first.atomicCompletionRequired,true);
  assert.ok(first.evidence.includes('atomic-neuron-stream:presentation'));
  assert.ok(first.evidence.includes('atomic-neuron-micro-fanin:per-task'));
  assert.ok(first.evidence.includes('graphics-atomic-candidate-isolation-required'));
  assert.ok(first.evidence.includes('presentation-real-runtime-graphics:v2'));
  assert.ok(first.evidence.includes('presentation-marker-only-pass:forbidden'));
  assert.ok(first.evidence.includes('presentation-placeholder-primitives:forbidden'));
  queue={tasks:[done(first.id)]};
  const second=findWebPresentationQualityTask(project,root,queue);
  assert.equal(second.id,`${gameId}-presentation-living-motion-v1`);
  assert.ok(second.evidence.includes('presentation-pass:LIVING_MOTION'));
  queue={tasks:[done(first.id),done(second.id)]};
  const third=findWebPresentationQualityTask(project,root,queue);
  assert.equal(third.id,`${gameId}-presentation-animation-feel-v1`);
  assert.ok(third.evidence.includes('presentation-preserve-gameplay-semantics'));
  const stages=[first,second,third];
  for(const suffix of ['vfx','audio-feel','camera-language']){
    queue={tasks:stages.map(row=>done(row.id))};
    const next=findWebPresentationQualityTask(project,root,queue);
    assert.equal(next.id,`${gameId}-presentation-${suffix}-v1`);
    stages.push(next);
  }
  queue={tasks:stages.map(row=>done(row.id))};
  const finalPass=findWebPresentationQualityTask(project,root,queue);
  assert.equal(finalPass.id,`${gameId}-presentation-polish-mobile-v1`);
  assert.match(finalPass.goal,/data-presentation-quality-version="2"/);
  assert.equal(finalPass.estimatedRisk,'high');
  assert.equal(finalPass.speculativeEligible,true);
  assert.equal(finalPass.atomicNeuronMode,'PER_TASK_MICRO_FANIN');
});


test('web art direction and presentation are mandatory before platform handoff',()=>{
  const root=tempRepo();
  const gameId='art-direction-web-base';
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,
      name:'Art Direction Web Base',
      productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',
      homepageWebPlayable:false,
      hasWebArchive:false
    }]},
    developmentQueue:{items:[{
      gameId,
      gameName:'Art Direction Web Base',
      status:'ACTIVE',
      productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',
      canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      webSourcePath:`web-games/${gameId}`,
      sourcePath:`web-games/${gameId}`
    }]},
    queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:20
  });
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.equal(task.supervisionContract.version,3);
  assert.ok(task.supervisionContract.stages.includes('GAME_ART_DIRECTION_STYLE_LOCK'));
  assert.ok(task.supervisionContract.stages.includes('PRESENTATION_IMPLEMENTATION'));
  assert.ok(task.supervisionContract.stages.includes('REAL_RUNTIME_VISUAL_EVIDENCE_REVIEW'));
  assert.ok(task.supervisionContract.hardReject.includes('PLACEHOLDER_MONSTER_OR_CHARACTER'));
  assert.ok(task.supervisionContract.hardReject.includes('PRIMITIVE_ONLY_CHARACTER_OR_MONSTER'));
  assert.ok(task.supervisionContract.hardReject.includes('CONTEXT_MISMATCH_BACKGROUND'));
  assert.ok(task.supervisionContract.hardReject.includes('INCOMPLETE_ACTION_MOTION_SET'));
  assert.ok(task.supervisionContract.hardReject.includes('MISSING_COMBAT_DEATH_MOTION'));
  assert.ok(task.supervisionContract.hardReject.includes('MARKER_ONLY_PRESENTATION_PASS'));
  assert.match(task.goal,/게임별 아트 방향과 Style Lock/);
  assert.match(task.goal,/idle\/move\/attack\/hit\/death/);
  assert.match(task.goal,/임시 모형 몹/);
  assert.match(task.goal,/Roblox\/Unity\/UEFN 이관/);
});

test('web repair converts presentation blockers into concrete visual and motion repair hints',()=>{
  const root=tempRepo();
  const gameId='presentation-runtime-repair';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><main>existing game</main></body></html>','utf8');
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,
      name:'Presentation Runtime Repair',
      productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',
      homepageWebPlayable:false,
      hasWebArchive:true,
      webPath:`/web-games/${gameId}/`
    }]},
    developmentQueue:{items:[{
      gameId,
      gameName:'Presentation Runtime Repair',
      status:'ACTIVE',
      productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_REPAIR',
      canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      webSourcePath:`web-games/${gameId}`,
      sourcePath:`web-games/${gameId}`,
      vibeWebRequestedStage:'WEB_REPAIR',
      vibeWebImplementationReason:'PRESENTATION_RUNTIME_QUALITY_REQUIRED|ACTION_PRESENTATION_QUALITY_REQUIRED'
    }]},
    queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:20
  });
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.match(task.goal,/Style Lock/);
  assert.match(task.goal,/임시 모형 몹/);
  assert.match(task.goal,/무맥락 배경/);
  assert.match(task.goal,/idle\/move\/attack\/hit\/death/);
  assert.match(task.goal,/anticipation\/windup/);
  assert.match(task.goal,/impact 이벤트/);
});


test('presentation planner adds genre-specific UI animation and commercial readiness guidance without changing pass order',()=>{
  const root=tempRepo();
  const gameId='survival-commercial-web';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas id="game"></canvas></body></html>\n','utf8');
  const project={
    gameId,
    name:'Survival Commercial',
    genre:'survival',
    engine:'web',
    releaseState:'development-confirmed',
    projectPath:`web-games/${gameId}`
  };
  const first=findWebPresentationQualityTask(project,root,{tasks:[]});
  assert.equal(first.id,`${gameId}-presentation-asset-adaptation-v1`);
  assert.ok(first.evidence.includes('quality-contract:genrePresentationQualityContract'));
  assert.ok(first.evidence.includes('quality-contract:commercialReadinessGate'));
  assert.ok(first.evidence.includes('presentation-canonical-order-preserved'));
  assert.match(first.goal,/생존 장르/);
  assert.match(first.goal,/동일 HUD를 복사하지 않는다/);
  assert.match(first.goal,/첫 10분/);

  const done=(task)=>({...task,status:'verified'});
  const second=findWebPresentationQualityTask(project,root,{tasks:[done(first)]});
  assert.equal(second.id,`${gameId}-presentation-living-motion-v1`);
  const third=findWebPresentationQualityTask(project,root,{tasks:[done(first),done(second)]});
  assert.equal(third.id,`${gameId}-presentation-animation-feel-v1`);
  assert.match(third.goal,/idle\/move\/attack\/hit\/death/);
  assert.match(third.goal,/무기·캐릭터 체형·몬스터 공격 방식/);
});

test('final Web presentation pass requires commercial readiness marker and keeps canonical pass sequence',()=>{
  const root=tempRepo();
  const gameId='commercial-marker-web';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={gameId,name:'Commercial Marker',genre:'tycoon',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const tasks=[];
  const expected=['asset-adaptation','living-motion','animation-feel','vfx','audio-feel','camera-language'];
  for(const suffix of expected){
    const next=findWebPresentationQualityTask(project,root,{tasks});
    assert.equal(next.id,`${gameId}-presentation-${suffix}-v1`);
    tasks.push({...next,status:'verified'});
  }
  const finalPass=findWebPresentationQualityTask(project,root,{tasks});
  assert.equal(finalPass.id,`${gameId}-presentation-polish-mobile-v1`);
  assert.match(finalPass.goal,/data-presentation-quality-version="2"/);
  assert.match(finalPass.goal,/data-commercial-readiness-version="1"/);
  assert.match(finalPass.goal,/타이쿤\/시뮬레이션/);
  assert.match(finalPass.goal,/Commercial Readiness/);
});


test('owner focused games and all released games receive focused caretaker priority',()=>{
  const root=tempRepo();
  fs.mkdirSync(path.join(root,'web-games','fantasy-survival'),{recursive:true});
  fs.writeFileSync(path.join(root,'web-games','fantasy-survival','index.html'),'<!doctype html><html><body>game</body></html>');
  fs.mkdirSync(path.join(root,'web-games','released-demo'),{recursive:true});
  fs.writeFileSync(path.join(root,'web-games','released-demo','index.html'),'<!doctype html><html><body>game</body></html>');
  const roadmapPath=path.join(root,'company-learning','platform-release-roadmap.json');
  fs.mkdirSync(path.dirname(roadmapPath),{recursive:true});
  fs.writeFileSync(roadmapPath,JSON.stringify({developmentLifecycleMachine:{focusedDevelopmentCaretakers:{enabled:true,ownerFocusedGameIds:['fantasy-survival','daechung-rpg'],includeAllReleaseConfirmed:true}}}));
  const catalog={games:[
    {id:'fantasy-survival',name:'마력숲 생존기',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:true,hasWebArchive:true,webPath:'/web-games/fantasy-survival/'},
    {id:'released-demo',name:'Released Demo',productionClass:'RELEASE_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:true,hasWebArchive:true,webPath:'/web-games/released-demo/'}
  ]};
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},catalog,
    developmentQueue:{items:[{gameId:'fantasy-survival',gameName:'마력숲 생존기',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',canonicalState:'WEB_VIBE_REPAIR_REQUIRED',webSourcePath:'web-games/fantasy-survival',sourcePath:'web-games/fantasy-survival'}]},
    queue:{maxConcurrentTasks:20,tasks:[]},repoRoot:root,maxConcurrentTasks:20
  });
  const focus=result.tasks.find(row=>row.gameId==='fantasy-survival');
  assert.ok(focus);
  assert.equal(focus.priority,'critical');
  assert.equal(focus.ownerDirective,true);
  assert.equal(focus.maxRetries,null);
  assert.equal(focus.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(focus.packageLongWorkProtected,true);
  assert.equal(focus.packageRole,'implementation-owner');
  assert.equal(focus.focusedCaretaker,true);
  assert.equal(focus.caretakerStickyOwnership,true);
  assert.ok(focus.evidence.includes('focused-caretaker:yes'));
});


test('central Unity Web development floor routes new DEVELOPMENT_CONFIRMED work to canonical Unity source',()=>{
  const root=tempRepo();
  const gameId='unity-first-stage-game';
  fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
    authority:'MACHINE_EXECUTION_CONTRACT',
    machineSourceOfTruth:'company-learning/platform-release-roadmap.json',
    humanDocumentRequired:false,
    unityWebFirstStage:{
      status:'OWNER_DIRECT_LOCKED',
      scope:'UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR',
      developmentAdmissionAuthority:true,
      validationSurfaceOnly:false,
      canonicalGameSourceRoot:'unity-games/<gameId>/',
      publicWebBuildRoot:'web-games/<gameId>/'
    },
    directNativeDualPlatformDevelopment:{
      upperPlatformAdmissionMigration:{grandfatherGameIds:['cozy-island','daechung-rpg']}
    }
  },null,2),'utf8');
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Unity First Stage',
      productionClass:'DEVELOPMENT_CONFIRMED',
      homepageCategory:'development-confirmed',
      lifecycleState:'ACTIVE'
    }]},
    developmentQueue:{items:[{
      gameId,gameName:'Unity First Stage',
      status:'ACTIVE',
      productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'VIBE_WEB_BASE_IMPLEMENTATION',
      canonicalState:'WEB_VIBE_REPAIR_REQUIRED',
      selectedPlatform:'ROBLOX',
      webSourcePath:`web-games/${gameId}`
    }]},
    queue:{maxConcurrentTasks:4,tasks:[]},
    repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  const task=result.tasks.find(row=>row.gameId===gameId);
  assert.ok(task);
  assert.equal(task.target,'unity');
  assert.equal(task.sourceRoot,`unity-games/${gameId}`);
  assert.deepEqual(task.responsibleFiles,[
    `unity-games/${gameId}/Assets/Scripts/GameCore.cs`,
    `unity-games/${gameId}/Assets/Scripts/RuntimeBootstrap.cs`
  ]);
  assert.ok(task.evidence.includes('unity-web-first-stage'));
  assert.ok(task.evidence.includes('unity-web-source-root-bootstrap-required'));
  assert.equal(task.maxRetries,null,'Unity Web bootstrap must never stop because of a retry count');
  assert.equal(task.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.match(task.goal,/UNITY_PROJECT_SOURCE_ROOT_BOOTSTRAP_ALLOWED/);
  assert.match(task.goal,/1차 Web 게임 원본을 unity-games\//);
  assert.match(task.goal,/HTML\/Canvas\/PlayCanvas 신규 게임을 만들지 않는다/);
});


test('missing current upper-platform readiness requeues real Unity Web code and graphics repair',()=>{
  const root=tempRepo();
  const gameId='unity-web-readiness-repair';
  fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
    authority:'MACHINE_EXECUTION_CONTRACT',
    machineSourceOfTruth:'company-learning/platform-release-roadmap.json',
    humanDocumentRequired:false,
    unityWebFirstStage:{
      status:'OWNER_DIRECT_LOCKED',
      scope:'UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR',
      developmentAdmissionAuthority:true,
      validationSurfaceOnly:false,
      canonicalGameSourceRoot:'unity-games/<gameId>/',
      publicWebBuildRoot:'web-games/<gameId>/'
    },
    directNativeDualPlatformDevelopment:{
      upperPlatformAdmissionMigration:{grandfatherGameIds:['cozy-island','daechung-rpg']}
    }
  },null,2),'utf8');
  const unityRoot=path.join(root,'unity-games',gameId);
  fs.mkdirSync(path.join(unityRoot,'Assets','Scripts'),{recursive:true});
  fs.mkdirSync(path.join(unityRoot,'Assets','Editor'),{recursive:true});
  fs.mkdirSync(path.join(unityRoot,'Packages'),{recursive:true});
  fs.mkdirSync(path.join(unityRoot,'ProjectSettings'),{recursive:true});
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','GameCore.cs'),'public class GameCore {}\n');
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','RuntimeBootstrap.cs'),[
    'using UnityEngine;',
    'public class RuntimeBootstrap : MonoBehaviour {',
    'void Update(){ if(Application.absoluteURL.Contains("qa=1")){} }',
    'void Evidence(){ Debug.Log("JAEWOON_UNITY_WEB_QA BOOT"); Debug.Log("JAEWOON_UNITY_WEB_QA STATE"); Debug.Log("JAEWOON_UNITY_WEB_QA MOBILE_TARGET"); Debug.Log("JAEWOON_UNITY_WEB_QA MOBILE_INPUT"); Debug.Log("JAEWOON_UNITY_WEB_QA CORE_FUN"); }',
    '}'
  ].join('\n'));
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','Visuals.cs'),'public class Visuals { public void Animate(){} }\n');
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','PrototypeAnimatedVisuals.cs'),
    'using UnityEngine; public class PrototypeAnimatedVisuals { private SpriteRenderer actor; }\n');
  fs.writeFileSync(path.join(unityRoot,'Assets','Editor','Build.cs'),'public static class WebBuild { public static void BuildWeb(){} }\n');
  fs.writeFileSync(path.join(unityRoot,'Packages','manifest.json'),'{}\n');
  fs.writeFileSync(path.join(unityRoot,'ProjectSettings','ProjectVersion.txt'),'m_EditorVersion: 6000.6.0f1\n');
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Readiness Repair',productionClass:'DEVELOPMENT_CONFIRMED',homepageCategory:'development-confirmed',lifecycleState:'ACTIVE'}]},
    developmentQueue:{items:[{
      gameId,gameName:'Readiness Repair',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'TARGET_PLATFORM_SOURCE_BIND',canonicalState:'DEVELOPMENT_CONFIRMED',
      selectedPlatform:'ROBLOX',
      minimumDesignContract:{pass:true},
      platformDesignProfiles:{ROBLOX:{source:'design.json'},UNITY:{source:'design.json'}},
      concurrentTargetPlatforms:['ROBLOX','UNITY']
    }]},
    queue:{maxConcurrentTasks:4,tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  const task=result.tasks.find(row=>row.gameId===gameId&&String(row.id).includes('unity-web-repair'));
  assert.ok(task);
  assert.equal(task.target,'unity');
  assert.ok(task.evidence.includes('unity-web-development-floor:v1'));
  assert.ok(task.evidence.includes('platform-responsibility-split:unity-web-core-runtime'));
  assert.equal(task.maxRetries,null,'Unity Web 3D repair must remain indefinitely retryable');
  assert.equal(task.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.ok(task.evidence.includes('same-game-cross-platform-parallel:responsible-files-only'));
  assert.ok(task.evidence.includes('upper-platform-readiness:READINESS_EVIDENCE_MISSING'));
  assert.deepEqual(task.responsibleFiles,[
    `unity-games/${gameId}/Assets/Scripts/GameCore.cs`,
    `unity-games/${gameId}/Assets/Scripts/RuntimeBootstrap.cs`,
    `unity-games/${gameId}/Assets/Scripts/PrototypeAnimatedVisuals.cs`
  ]);
  assert.equal(task.responsibleFiles.includes(`unity-games/${gameId}/Assets/Scripts/Visuals.cs`),false);
  assert.match(task.goal,/SPATIAL_DEPTH/);
  assert.match(task.goal,/CODE\/GRAPHICS\/WEBGL_BUILD\/ACTUAL_PLAY\/QA\/PORTABILITY/);
  assert.match(task.goal,/실제 2명 이상 상태 동기화/);
});

test('existing Unity Web floor game reuses original UnityWebFloorGame source for mandatory 3D repair',()=>{
  const root=tempRepo(),gameId='unity-floor-legacy';
  const project=path.join(root,'unity-games',gameId);
  fs.mkdirSync(path.join(project,'Assets','Scripts'),{recursive:true});
  fs.mkdirSync(path.join(project,'Assets','Editor'),{recursive:true});
  fs.mkdirSync(path.join(project,'Packages'),{recursive:true});
  fs.mkdirSync(path.join(project,'ProjectSettings'),{recursive:true});
  fs.writeFileSync(path.join(project,'Assets','Scripts','UnityWebFloorGame.cs'),[
    'using UnityEngine;',
    'public class UnityWebFloorGame : MonoBehaviour {',
    'void Start(){ Debug.Log("JAEWOON_UNITY_WEB_QA BOOT"); }',
    'void Update(){ if(Application.absoluteURL.Contains("qa=1")){} }',
    '}'
  ].join('\n'));
  fs.writeFileSync(path.join(project,'Assets','Editor','UnityWebFloorBuild.cs'),'public static class UnityWebFloorBuild { public static void BuildWeb(){} }\n');
  fs.writeFileSync(path.join(project,'Packages','manifest.json'),'{}\n');
  fs.writeFileSync(path.join(project,'ProjectSettings','ProjectVersion.txt'),'m_EditorVersion: 6000.6.0f1\n');
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Legacy Floor',productionClass:'DEVELOPMENT_CONFIRMED',homepageCategory:'development-confirmed',lifecycleState:'ACTIVE'}]},
    developmentQueue:{items:[{
      gameId,gameName:'Legacy Floor',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'TARGET_PLATFORM_SOURCE_BIND',canonicalState:'DEVELOPMENT_CONFIRMED',
      selectedPlatform:'ROBLOX',webSourcePath:`web-games/${gameId}`,
      minimumDesignContract:{pass:true},
      platformDesignProfiles:{ROBLOX:{source:'design.json'},UNITY:{source:'design.json'}},
      concurrentTargetPlatforms:['ROBLOX','UNITY']
    }]},
    queue:{maxConcurrentTasks:4,tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  const task=result.tasks.find(row=>row.gameId===gameId&&String(row.id).includes('unity-web-repair'));
  assert.ok(task,'existing Unity Web gameplay source must be repaired rather than replaced with new wrapper');
  assert.deepEqual(task.responsibleFiles,[`unity-games/${gameId}/Assets/Scripts/UnityWebFloorGame.cs`]);
  assert.match(task.goal,/company-asset-library\.json/);
  assert.match(task.goal,/SPATIAL_DEPTH/);
});

test('Unity native presentation responsibility excludes gameplay core when a visual owner exists',()=>{
  const root=tempRepo();
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  policy.assetProductionParallelContract={enabled:true};
  fs.writeFileSync(policyPath,JSON.stringify(policy,null,2),'utf8');
  const project={gameId:'demo',name:'Demo',engine:'unity',target:'unity',releaseState:'development-confirmed',projectPath:'unity-games/demo'};
  const task=findPresentationQualityTask(project,root,{tasks:[]});
  assert.ok(task);
  assert.equal(task.assetProductionLane,true);
  assert.ok(task.responsibleFiles.includes('unity-games/demo/Assets/Scripts/PrototypeAnimatedVisuals.cs'));
  assert.equal(task.responsibleFiles.includes('unity-games/demo/Assets/Scripts/GameCore.cs'),false);
  assert.equal(task.responsibleFiles.includes('unity-games/demo/Assets/Scripts/RuntimeBootstrap.cs'),false);
});

test('Unity presentation finds existing embedded render ownership without requiring a new visual file',()=>{
  const root=tempRepo();
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  policy.assetProductionParallelContract={enabled:true};
  fs.writeFileSync(policyPath,JSON.stringify(policy));
  const scripts=path.join(root,'unity-games','embedded','Assets','Scripts');
  fs.mkdirSync(scripts,{recursive:true});
  fs.writeFileSync(path.join(scripts,'UnityWebFloorGame.cs'),'class UnityWebFloorGame { void Draw() { var source = Resources.Load<GameObject>("CompanyAssets/Wolf"); Instantiate(source); } }');
  fs.writeFileSync(path.join(scripts,'Save.cs'),'class Save { void Store() {} }');
  const task=findPresentationQualityTask({gameId:'embedded',engine:'unity',releaseState:'development-confirmed',projectPath:'unity-games/embedded'},root,{tasks:[]});
  assert.ok(task);
  assert.deepEqual(task.responsibleFiles,['unity-games/embedded/Assets/Scripts/UnityWebFloorGame.cs']);
});

test('current owner hold keeps daechung RPG Unity Web 3D work eligible while Android remains held',()=>{
  const root=tempRepo(),gameId='daechung-rpg';
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  policy.ownerActiveDevelopmentScope20261009={
    status:'ACTIVE',
    activeTargets:['ROBLOX','UNITY_WEB'],
    ownerHeldTargets:['UNITY_ANDROID','FORTNITE_UEFN']
  };
  policy.unityWebFirstStage={
    status:'OWNER_DIRECT_LOCKED',
    scope:'UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR',
    enabled:true,
    validationSurfaceOnly:false
  };
  fs.writeFileSync(policyPath,JSON.stringify(policy,null,2));
  const unityRoot=path.join(root,'unity-games',gameId);
  fs.mkdirSync(path.join(unityRoot,'ProjectSettings'),{recursive:true});
  fs.writeFileSync(path.join(unityRoot,'ProjectSettings','ProjectVersion.txt'),'m_EditorVersion: 6000.6.0f1\n');
  const rows=collectProjects({projects:[]},{games:[{
    id:gameId,name:'5포탈 RPG',productionClass:'DEVELOPMENT_CONFIRMED',
    lifecycleState:'ACTIVE',unityProjectPath:`unity-games/${gameId}`
  }]},root,{items:[]});
  const unityWeb=rows.find(row=>row.gameId===gameId&&row.engine==='unity');
  assert.ok(unityWeb,'Android hold must not remove the 3D Unity Web work from the project list');
  assert.equal(unityWeb.firstStageUnityWeb,true);
  assert.equal(unityWeb.firstStageEngine,'UNITY_WEB');
  assert.equal(unityWeb.projectPath,`unity-games/${gameId}`);
  assert.equal(rows.filter(row=>row.gameId===gameId&&row.engine==='unity').length,1);
  assert.ok(findSafeTasks(unityWeb,root,{tasks:[]}).length>0,'Unity Web 3D development must have a source task');
});

test('Unity Web 3D source and separate asset responsibilities are scheduled together',()=>{
  const root=tempRepo(),gameId='unity-web-asset-parallel';
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  policy.assetProductionParallelContract={enabled:true};
  policy.unityWebFirstStage={
    status:'OWNER_DIRECT_LOCKED',
    scope:'UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR',
    validationSurfaceOnly:false,
    canonicalGameSourceRoot:'unity-games/<gameId>/'
  };
  fs.writeFileSync(policyPath,JSON.stringify(policy,null,2));
  const projectDir=path.join(root,'unity-games',gameId);
  fs.mkdirSync(path.join(projectDir,'Assets','Editor'),{recursive:true});
  fs.mkdirSync(path.join(projectDir,'Packages'),{recursive:true});
  fs.mkdirSync(path.join(projectDir,'ProjectSettings'),{recursive:true});
  fs.writeFileSync(path.join(projectDir,'Assets','Editor','Build.cs'),
    'public static class UnityWebBuild { public static void BuildWeb(){} }\n');
  fs.writeFileSync(path.join(projectDir,'Packages','manifest.json'),'{}\n');
  fs.writeFileSync(path.join(projectDir,'ProjectSettings','ProjectVersion.txt'),'m_EditorVersion: 6000.6.0f1\n');
  // 기존 Unity 코어가 있어야 WebGL 수리와 원본 시각 책임을 별도 파일로 구분한다.
  const scriptsDir=path.join(projectDir,'Assets','Scripts');
  fs.mkdirSync(scriptsDir,{recursive:true});
  fs.writeFileSync(path.join(scriptsDir,'GameCore.cs'),'public sealed class GameCore {}\\n');
  fs.writeFileSync(path.join(scriptsDir,'RuntimeBootstrap.cs'),'public sealed class RuntimeBootstrap {}\\n');
  // 3D 시각 책임 파일은 존재하지만 코어 수리 대상 파일과 독립적이다.
  const visualFile=path.join(projectDir,'Assets','Scripts','PrototypeAnimatedVisuals.cs');
  fs.mkdirSync(path.dirname(visualFile),{recursive:true});
  fs.writeFileSync(visualFile,
    'using UnityEngine; public sealed class PrototypeAnimatedVisuals { private MeshRenderer actor; }\n');
  const project={
    gameId,name:'Unity Web Asset Parallel',engine:'unity',target:'unity',
    releaseState:'development-confirmed',projectPath:`unity-games/${gameId}`,
    existing:true,firstStageUnityWeb:true
  };
  const rows=findSafeTasks(project,root,{tasks:[]});
  const repair=rows.find(row=>(row.evidence||[]).includes('unity-web-first-stage'));
  const visualPath=`unity-games/${gameId}/Assets/Scripts/PrototypeAnimatedVisuals.cs`;
  const assets=rows.find(row=>row.assetProductionLane===true
    &&(row.responsibleFiles||[]).includes(visualPath));
  assert.ok(repair,'existing 3D gameplay repair must continue');
  assert.ok(assets,'independent native 3D asset work must not wait for all WebGL gates');
  assert.equal(repair.sourceRoot,assets.sourceRoot);
  assert.equal(repair.responsibleFiles.some(file=>assets.responsibleFiles.includes(file)),false);

  // 코드에서 사용하지 않는 주석은 2D 게임플레이로 오판하지 않는다.
  fs.writeFileSync(visualFile,
    'using UnityEngine; public sealed class PrototypeAnimatedVisuals { private MeshRenderer actor; } // SpriteRenderer in old notes\n');
  const commentRows=findSafeTasks(project,root,{tasks:[]});
  const commentRepair=commentRows.find(row=>(row.evidence||[]).includes('unity-web-first-stage'));
  assert.equal(commentRepair.responsibleFiles.includes(visualPath),false);
  assert.equal(commentRepair.evidence.includes('unity-web-native-2d-source-confirmed:YES'),false);
  assert.ok(commentRows.some(row=>row.assetProductionLane===true&&(row.responsibleFiles||[]).includes(visualPath)));

  // 실제 2D 컴포넌트를 사용하면 원본 시각 책임 함수만 수리 범위에 넣는다.
  fs.writeFileSync(visualFile,
    'using UnityEngine; public sealed class PrototypeAnimatedVisuals { private SpriteRenderer actor; }\n');
  const conflictRows=findSafeTasks(project,root,{tasks:[]});
  const conflictRepair=conflictRows.find(row=>(row.evidence||[]).includes('unity-web-first-stage'));
  assert.ok(conflictRepair?.responsibleFiles.includes(visualPath));
  assert.ok(conflictRepair.evidence.includes('unity-web-native-2d-source-confirmed:YES'));
  assert.ok(conflictRepair.evidence.includes('unity-web-source-failure:UNITY_WEB_2D_GAMEPLAY_FORBIDDEN_REDEVELOP_3D'));
  assert.match(conflictRepair.goal,/UNITY_WEB_2D_GAMEPLAY_FORBIDDEN_REDEVELOP_3D/);
  assert.equal(conflictRows.some(row=>row.assetProductionLane===true
    &&(row.responsibleFiles||[]).includes(visualPath)),false);
});

test('same-game Unity Web repair and Unity asset task stay parallel when responsible files are disjoint',()=>{
  const queue=createVibeContinuousQueue({maxConcurrentTasks:4,tasks:[
    {
      id:'demo-unity-web-repair-v1',gameId:'demo',target:'unity',department:'development',type:'implementation',
      goal:'repair Unity Web core runtime',sourceRoot:'unity-games/demo',
      responsibleFiles:['unity-games/demo/Assets/Scripts/GameCore.cs','unity-games/demo/Assets/Scripts/RuntimeBootstrap.cs'],
      status:'running',releaseState:'development-confirmed',executionLane:'game-primary',reservationRunId:'game-run'
    },
    {
      id:'demo-unity-presentation-asset-adaptation-v1',gameId:'demo',target:'unity',department:'development',type:'implementation',
      goal:'asset presentation',sourceRoot:'unity-games/demo',
      responsibleFiles:['unity-games/demo/Assets/Scripts/PrototypeAnimatedVisuals.cs'],
      status:'queued',releaseState:'development-confirmed',executionLane:'asset-development',assetProductionLane:true
    }
  ]});
  const batch=selectVibeQueueBatch(queue,{maxConcurrentTasks:4,lane:'asset-development'});
  assert.equal(batch.selected.some(row=>row.id==='demo-unity-presentation-asset-adaptation-v1'),true);
  assert.equal(batch.deferredConflicts.some(row=>row.task?.id==='demo-unity-presentation-asset-adaptation-v1'),false);
});

test('grandfathered Roblox progress remains independent while existing Unity Web receives 3D floor repair',()=>{
  const root=tempRepo();
  fs.mkdirSync(path.join(root,'roblox-games','cozy-island','server'),{recursive:true});
  fs.writeFileSync(path.join(root,'roblox-games','cozy-island','server','Game.server.luau'),'-- current F0 source, not a runtime pass\n');
  fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
    authority:'MACHINE_EXECUTION_CONTRACT',
    machineSourceOfTruth:'company-learning/platform-release-roadmap.json',
    humanDocumentRequired:false,
    unityWebFirstStage:{
      status:'OWNER_DIRECT_LOCKED',
      scope:'UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR',
      developmentAdmissionAuthority:true,
      validationSurfaceOnly:false,
      canonicalGameSourceRoot:'unity-games/<gameId>/',
      publicWebBuildRoot:'web-games/<gameId>/'
    },
    directNativeDualPlatformDevelopment:{
      upperPlatformAdmissionMigration:{grandfatherGameIds:['cozy-island','daechung-rpg']}
    }
  },null,2),'utf8');
  const projects=collectProjects(
    {projects:[]},
    {games:[{id:'cozy-island',name:'Cozy',productionClass:'DEVELOPMENT_CONFIRMED',homepageCategory:'development-confirmed',lifecycleState:'ACTIVE'}]},
    root,
    {items:[{
      gameId:'cozy-island',gameName:'Cozy',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      currentStep:'TARGET_PLATFORM_RUNTIME_FOUNDATION',selectedPlatform:'ROBLOX',
      minimumDesignContract:{pass:true},
      platformDesignProfiles:{ROBLOX:{source:'design.json'},UNITY:{source:'design.json'}},
      concurrentTargetPlatforms:['ROBLOX','UNITY'],
      robloxFoundationF0Passed:true,
      robloxProjectPath:'roblox-games/cozy-island'
    }]}
  );
  assert.equal(projects.some(row=>row.gameId==='cozy-island'&&row.firstStageUnityWeb===true),true);
  const roblox=projects.find(row=>row.gameId==='cozy-island'&&row.engine==='roblox');
  assert.ok(roblox,'existing Roblox F0 source must remain independently eligible');
  assert.equal(roblox.queueCurrentStep,'TARGET_PLATFORM_RUNTIME_FOUNDATION');
  assert.equal(roblox.companyDevelopmentQueueSource,true);
});


function verifiedPresentationFoundation(project,root){
  const tasks=[];
  for(let i=0;i<7;i++){
    const next=findWebPresentationQualityTask(project,root,{tasks});
    assert.ok(next,'expected presentation foundation pass '+i);
    tasks.push({...next,status:'verified'});
  }
  return tasks;
}

test('graphics evolution does not self-requeue without a new presentation signal',()=>{
  const root=tempRepo();
  const gameId='graphics-evolution-idle';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={gameId,name:'Graphics Evolution Idle',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const tasks=verifiedPresentationFoundation(project,root);
  assert.equal(findWebPresentationQualityTask(project,root,{tasks}),null);
});

test('new owner presentation signal reopens only affected stages and same signal cannot loop',()=>{
  const root=tempRepo();
  const gameId='graphics-evolution-owner';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={gameId,name:'Graphics Evolution Owner',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const foundation=verifiedPresentationFoundation(project,root);
  const ownerSignal={
    id:'owner-bear-motion-1',gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'곰 움직임과 공격 모션을 더 무겁고 부드럽게 바꿔',
    releaseState:'development-confirmed',status:'verified',ownerDirective:true,evidence:['owner-directive:graphics']
  };
  const first=findWebPresentationQualityTask(project,root,{tasks:[...foundation,ownerSignal]});
  assert.equal(first.id,`${gameId}-presentation-living-motion-v2`);
  assert.equal(first.graphicsEvolutionCycle,2);
  assert.equal(first.graphicsEvolutionTrigger.source,'OWNER_CHANGE_REQUEST');
  assert.deepEqual(first.graphicsEvolutionTrigger.affectedPasses,['LIVING_MOTION','ANIMATION_FEEL']);
  assert.ok(first.evidence.includes('graphics-evolution-unlimited-generations:yes'));

  const second=findWebPresentationQualityTask(project,root,{tasks:[...foundation,ownerSignal,{...first,status:'verified'}]});
  assert.equal(second.id,`${gameId}-presentation-animation-feel-v2`);
  const done=[...foundation,ownerSignal,{...first,status:'verified'},{...second,status:'verified'}];
  assert.equal(findWebPresentationQualityTask(project,root,{tasks:done}),null);
});

test('new presentation evidence advances to the next unlimited evolution generation',()=>{
  const root=tempRepo();
  const gameId='graphics-evolution-next';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={gameId,name:'Graphics Evolution Next',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const foundation=verifiedPresentationFoundation(project,root);
  const oldCycle={
    id:`${gameId}-presentation-vfx-v999`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'old graphics cycle',releaseState:'development-confirmed',status:'verified',
    evidence:['presentation-pass:VFX','graphics-evolution:evidence-driven','graphics-evolution-cycle:999','graphics-evolution-trigger:old-signal']
  };
  const ownerSignal={
    id:'owner-camera-1000',gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'보스 카메라 줌과 화면 연출을 더 자연스럽게 바꿔',
    releaseState:'development-confirmed',status:'verified',ownerDirective:true,evidence:['owner-directive:graphics']
  };
  const next=findWebPresentationQualityTask(project,root,{tasks:[...foundation,oldCycle,ownerSignal]});
  assert.equal(next.id,`${gameId}-presentation-camera-language-v1000`);
  assert.equal(next.graphicsEvolutionCycle,1000);
  assert.ok(next.evidence.includes('graphics-evolution-unlimited-generations:yes'));
});

test('runtime presentation problem evidence can reopen the matching graphics scope',()=>{
  const root=tempRepo();
  const gameId='graphics-evolution-runtime';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={
    gameId,name:'Graphics Evolution Runtime',engine:'web',releaseState:'development-confirmed',
    projectPath:`web-games/${gameId}`,
    developmentValidation:{blockers:['VFX_CLUTTER_RUNTIME_READABILITY_REGRESSION']}
  };
  const foundation=verifiedPresentationFoundation(project,root);
  const next=findWebPresentationQualityTask(project,root,{tasks:foundation});
  assert.equal(next.id,`${gameId}-presentation-vfx-v2`);
  assert.equal(next.graphicsEvolutionTrigger.source,'RUNTIME_CAPTURE_COMPARISON');
  assert.deepEqual(next.graphicsEvolutionTrigger.affectedPasses,['VFX','POLISH_MOBILE']);
});

test('unrelated gameplay owner change does not create a graphics evolution cycle',()=>{
  const root=tempRepo();
  const gameId='graphics-evolution-unrelated';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={gameId,name:'Graphics Evolution Unrelated',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const foundation=verifiedPresentationFoundation(project,root);
  const ownerSignal={
    id:'owner-gold-change',gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'몬스터 처치 골드를 30에서 35로 바꿔',
    releaseState:'development-confirmed',status:'verified',ownerDirective:true,evidence:['owner-directive:gameplay']
  };
  assert.equal(findWebPresentationQualityTask(project,root,{tasks:[...foundation,ownerSignal]}),null);
});


test('repeated identical owner presentation request creates a new evolution generation',()=>{
  const root=tempRepo();
  const gameId='graphics-owner-repeat';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={gameId,name:'Graphics Owner Repeat',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const foundation=verifiedPresentationFoundation(project,root);
  const owner1={
    id:'owner-repeat-1',gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'곰 공격 모션을 더 무겁게 해',releaseState:'development-confirmed',status:'verified',ownerDirective:true,
    evidence:['owner-request-instance:req-1','owner-presentation-change:곰 공격 모션을 더 무겁게 해']
  };
  const v2a=findWebPresentationQualityTask(project,root,{tasks:[...foundation,owner1]});
  assert.equal(v2a.id,`${gameId}-presentation-living-motion-v2`);
  const v2b=findWebPresentationQualityTask(project,root,{tasks:[...foundation,owner1,{...v2a,status:'verified'}]});
  assert.equal(v2b.id,`${gameId}-presentation-animation-feel-v2`);
  const owner2={...owner1,id:'owner-repeat-2',evidence:['owner-request-instance:req-2','owner-presentation-change:곰 공격 모션을 더 무겁게 해']};
  const v3=findWebPresentationQualityTask(project,root,{tasks:[...foundation,owner1,{...v2a,status:'verified'},{...v2b,status:'verified'},owner2]});
  assert.equal(v3.id,`${gameId}-presentation-living-motion-v3`);
  assert.equal(v3.graphicsEvolutionTrigger.source,'OWNER_CHANGE_REQUEST');
  assert.equal(v3.graphicsEvolutionTrigger.ownerRepeatCount,2);
  assert.ok(v3.graphicsEvolutionTrigger.score>v2a.graphicsEvolutionTrigger.score);
  assert.equal(v3.graphicsEvolutionDecision.alternativesRequired,true);
  assert.ok(v3.evidence.includes('graphics-evolution-alternatives-required:YES'));
  assert.ok(v3.evidence.includes('graphics-evolution-signal-event:req-2'));
  assert.match(v3.goal,/최소 2개 접근/);
});

test('automatic quality opportunity is scored and can reopen graphics without owner request',()=>{
  const root=tempRepo();
  const gameId='graphics-quality-gap';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={
    gameId,name:'Graphics Quality Gap',engine:'web',releaseState:'development-confirmed',
    projectPath:`web-games/${gameId}`,
    developmentValidation:{blockers:['GOLDEN_SCENE_STYLE_GAP_PLAYER_SILHOUETTE']}
  };
  const foundation=verifiedPresentationFoundation(project,root);
  const next=findWebPresentationQualityTask(project,root,{tasks:foundation});
  assert.equal(next.id,`${gameId}-presentation-asset-adaptation-v2`);
  assert.equal(next.graphicsEvolutionTrigger.source,'GOLDEN_SCENE_OR_VISUAL_TARGET_GAP');
  assert.ok(next.graphicsEvolutionTrigger.score>0);
  assert.ok(next.evidence.some(x=>x.startsWith('graphics-evolution-priority-score:')));
  assert.ok(next.evidence.includes('graphics-evolution-before-after-comparison-required'));
  assert.ok(next.evidence.includes('graphics-evolution-verified-result-return-to-learning-required'));
  assert.deepEqual(next.graphicsEvolutionDecision.loop,['OBSERVE','SCORE','CHOOSE','IMPROVE','COMPARE','LEARN','REPLAN']);
});

test('higher-value owner signal outranks automatic presentation issue',()=>{
  const root=tempRepo();
  const gameId='graphics-smart-priority';
  const sourceRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><canvas></canvas></body></html>\n','utf8');
  const project={
    gameId,name:'Graphics Smart Priority',engine:'web',releaseState:'development-confirmed',
    projectPath:`web-games/${gameId}`,
    developmentValidation:{blockers:['VFX_CLUTTER_RUNTIME_READABILITY_REGRESSION']}
  };
  const foundation=verifiedPresentationFoundation(project,root);
  const owner={
    id:'owner-smart-1',gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'플레이어 공격 모션을 더 강렬하고 부드럽게 해',releaseState:'development-confirmed',status:'verified',ownerDirective:true,
    evidence:['owner-request-instance:smart-1']
  };
  const next=findWebPresentationQualityTask(project,root,{tasks:[...foundation,owner]});
  assert.equal(next.graphicsEvolutionTrigger.source,'OWNER_CHANGE_REQUEST');
  assert.ok(next.graphicsEvolutionTrigger.score>=100);
  assert.equal(next.ownerDirective,true);
});

test('flat or unstartable Web games enter real 3D repair after canonical existing-Web assessment',()=>{
  const root=tempRepo();
  const gameId='flat-start-game';
  const dir=path.join(root,'web-games',gameId);
  fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'index.html'),`<!doctype html><html><body><button id="startBtn">게임 시작</button><script>
  const startBtn=document.getElementById('startBtn'); startBtn.onclick=()=>{document.body.dataset.state='playing'};
  </script></body></html>`,'utf8');
  const assessment={
    id:`${gameId}-existing-web-assessment-v1`,gameId,target:'web',department:'development',type:'implementation',
    sourceRoot:`web-games/${gameId}`,responsibleFiles:[`web-games/${gameId}/index.html`],
    goal:'canonical existing web assessment completed',releaseState:'development-confirmed',
    status:'verified',retries:0,maxRetries:2,blocker:null,evidence:['existing-web-assessment-required']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Flat Start Game',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',homepageWebPlayable:false,hasWebArchive:true,webPath:`/web-games/${gameId}/`}]},
    developmentQueue:{items:[]},
    queue:{maxConcurrentTasks:4,tasks:[assessment]},
    repoRoot:root,
    maxConcurrentTasks:4
  });
  assert.equal(result.planned,true);
  const task=result.tasks.find(row=>row.gameId===gameId&&/web-startup-spatial-repair-v1$/.test(row.id));
  assert.ok(task);
  assert.equal(task.productionMode,'SUPERVISED_VIBE_COAUTHORING');
  assert.equal(task.supervisionContract?.required,true);
  assert.ok(task.evidence.includes('owner-directive:all-web-games-must-start'));
  assert.ok(task.evidence.includes('owner-directive:real-3d-final-gameplay'));
  assert.ok(task.evidence.some(value=>value.includes('REAL_3D_GAMEPLAY_IMPLEMENTATION_REQUIRED')));
  assert.match(task.goal,/실제 WebGL 렌더/);
  assert.equal(task.maxRetries,null);
});


test('existing Roblox games automatically receive a Studio asset selection handoff backfill task',()=>{
  const root=tempRepo();
  fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
    authority:'MACHINE_EXECUTION_CONTRACT',machineSourceOfTruth:'company-learning/platform-release-roadmap.json',
    assetProductionParallelContract:{enabled:true}
  },null,2),'utf8');
  const gameId='legacy-rbx';
  const shared=path.join(root,'roblox-games',gameId,'shared');
  fs.mkdirSync(shared,{recursive:true});
  fs.writeFileSync(path.join(shared,'GameConfig.luau'),'return { GameName = "Legacy" }\n','utf8');
  const project={gameId,name:'Legacy Roblox',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const task=findRobloxStudioAssetBackfillTask(project,root,{tasks:[]});
  assert.ok(task);
  assert.equal(task.id,`${gameId}-roblox-studio-asset-backfill-v1`);
  assert.equal(task.target,'roblox');
  assert.equal(task.studioAssetBackfill,true);
  assert.equal(task.presentationPass,'ASSET_ADAPTATION');
  assert.match(task.goal,/플래너는 선택·전달만 하며 게임 소스를 직접 수정하지 않는다/);
  assert.match(task.goal,/Vibe2\/Vibe3가 현재 책임 Luau 소스에 실제 적용/);
  assert.match(task.goal,/정확한 Roblox target-engine atom selection match/);
  assert.ok(task.evidence.includes('roblox-studio-asset-planner-source-mutation:forbidden'));
  assert.ok(task.evidence.includes('roblox-studio-asset-vibe-application:required'));
  assert.ok(task.evidence.includes('roblox-studio-asset-runtime-promotion:blocked-until-pass'));

  fs.writeFileSync(path.join(shared,'GameConfig.luau'),'local STUDIO_ASSET_BINDING_VERSION = 1\nreturn { StudioAssets = { BindingVersion = 1 } }\n','utf8');
  assert.ok(findRobloxStudioAssetBackfillTask(project,root,{tasks:[]}), 'metadata alone must not suppress actual application');
  const client=path.join(root,'roblox-games',gameId,'client');
  fs.mkdirSync(client,{recursive:true});
  fs.writeFileSync(path.join(client,'Game.client.luau'),'local root = Instance.new("Frame")\nroot.BackgroundColor3 = studioAssetFamily("UI").Color\n');
  assert.equal(findRobloxStudioAssetBackfillTask(project,root,{tasks:[]}),null);
  fs.writeFileSync(path.join(client,'Game.client.luau'),'local root = Instance.new("Frame")\nroot.BackgroundColor3 = Color3.fromRGB(20,20,20)\n');
  const repaired=findRobloxStudioAssetBackfillTask(project,root,{tasks:[{...task,status:'verified'}]});
  assert.ok(repaired,'historical completion must not hide current source gaps');
  assert.notEqual(repaired.id,task.id);
  assert.equal(findRobloxStudioAssetBackfillTask(project,root,{tasks:[{...task,status:'verified'},repaired]}),null);
});




test('Roblox asset backfill includes recursive server and shared native owners',()=>{
  const root=tempRepo(),gameId='nested-rbx',sourceRoot=`roblox-games/${gameId}`;
  fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({
    assetProductionParallelContract:{enabled:true}
  }));
  const files={
    'shared/GameConfig.luau':'return { StudioAssets = { BindingVersion = 1 } }',
    'server/world/Scenery.luau':'local prop = Instance.new("MeshPart")\nprop.Material = Enum.Material.Wood',
    'shared/presentation/Theme.luau':'local root = Instance.new("Frame")\nroot.BackgroundColor3 = Color3.new(1,1,1)',
    'shared/Network.luau':'return { MaxRequests = 10 }'
  };
  for(const [file,text] of Object.entries(files)){
    fs.mkdirSync(path.dirname(path.join(root,sourceRoot,file)),{recursive:true});
    fs.writeFileSync(path.join(root,sourceRoot,file),text);
  }
  const task=findRobloxStudioAssetBackfillTask({gameId,engine:'roblox',releaseState:'development-confirmed',projectPath:sourceRoot},root,{tasks:[]});
  assert.ok(task);
  assert.deepEqual([...task.responsibleFiles].sort(),[
    `${sourceRoot}/shared/GameConfig.luau`,`${sourceRoot}/server/world/Scenery.luau`,`${sourceRoot}/shared/presentation/Theme.luau`
  ].sort());
});

test('runtime PASS compiles to non-firing neural RUNTIME_RESULT evidence',()=>{
  const compiled=compileRuntimeNeuralEvent({
    gameId:'runtime-pass',
    queueRobloxRuntimeObserved:true,
    queueRobloxRuntimePassed:true,
    queueRobloxSourceCommit:'a'.repeat(40),
    queueRobloxFailureStage:'INDEPENDENT_QA'
  },{inhibitors:[],actionRecommendation:{failureStage:'TARGET_PLATFORM_RUNTIME'}});
  assert.ok(compiled);
  assert.equal(compiled.event.type,'RUNTIME_RESULT');
  assert.equal(compiled.event.outcome,'PASS');
  assert.equal(compiled.route.fireAllowed,false);
  assert.equal(compiled.route.authorityMode,'SHADOW');
  assert.ok(compiled.evidence.some(value=>value.startsWith('neural-event-shadow:')));
});

test('verified runtime failure may enter gated existing-scheduler route',()=>{
  const compiled=compileRuntimeNeuralEvent({
    gameId:'runtime-fail',
    queueRobloxRuntimeObserved:true,
    queueRobloxRuntimePassed:false,
    queueRobloxFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRobloxFailureSignature:'server-boot-timeout',
    queueRobloxSourceCommit:'b'.repeat(40),
    queueRobloxRootCauseVerified:true,
    queueRobloxResponsibleSystem:'ROBLOX_RUNTIME'
  },{inhibitors:[],actionRecommendation:{failureStage:'TARGET_PLATFORM_RUNTIME'}});
  assert.ok(compiled);
  assert.equal(compiled.event.outcome,'FAIL');
  assert.equal(compiled.rootCauseVerified,true);
  assert.equal(compiled.route.fireAllowed,true);
  assert.equal(compiled.route.authorityMode,'GATED');
  assert.equal(compiled.route.policyMutationAllowed,false);
  assert.ok(compiled.evidence.some(value=>value.startsWith('neural-event-gated:')));
});

test('cross-platform runtime evidence stays platform-scoped and cannot gate a different target task',()=>{
  const compiled=compileRuntimeNeuralEvent({
    gameId:'runtime-cross-platform',
    engine:'roblox',
    queueRuntimeObserved:true,
    queueRuntimeEvidencePlatform:'UNITY',
    queueRuntimePassed:false,
    queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'unity-player-runtime-failure',
    queueRuntimeSourceRevision:'c'.repeat(40),
    queueRuntimeRootCauseVerified:true,
    queueRuntimeResponsibleSystem:'UNITY_RUNTIME'
  },{inhibitors:[],actionRecommendation:{failureStage:'TARGET_PLATFORM_RUNTIME'}});
  assert.ok(compiled);
  assert.equal(compiled.event.type,'RUNTIME_RESULT');
  assert.equal(compiled.event.platform,'UNITY');
  assert.match(compiled.event.id,/\|RUNTIME_RESULT\|UNITY\|/);
  assert.equal(compiled.platformMatchesProject,false);
  assert.equal(compiled.route.fireAllowed,false);
  assert.equal(compiled.route.authorityMode,'SHADOW');
  assert.ok(compiled.evidence.includes('runtime-neural-event-platform:UNITY'));
  assert.ok(compiled.evidence.includes('runtime-neural-event-platform-match:NO'));
  const marker=compiled.evidence.find(value=>value.startsWith('neural-event-shadow:'));
  assert.ok(marker);
  const payload=JSON.parse(decodeURIComponent(marker.slice('neural-event-shadow:'.length)));
  assert.equal(payload.eventPlatform,'UNITY');
});

test('verified same-platform runtime failure requeues only the unambiguous existing task',()=>{
  const compiled=compileRuntimeNeuralEvent({
    gameId:'runtime-gated-requeue',
    engine:'roblox',
    queueRuntimeObserved:true,
    queueRuntimeEvidencePlatform:'ROBLOX',
    queueRuntimePassed:false,
    queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'server-boot-timeout',
    queueRuntimeSourceRevision:'a'.repeat(40),
    queueRuntimeRootCauseVerified:true,
    queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME'
  });
  assert.ok(compiled);
  assert.equal(compiled.route.authorityMode,'GATED');
  assert.equal(compiled.route.fireAllowed,true);
  assert.equal(compiled.route.queueMutationAllowed,true);

  const result=applyRuntimeNeuralEventsToQueue({
    maxConcurrentTasks:20,
    tasks:[
      {
        id:'roblox-runtime-repair',
        gameId:'runtime-gated-requeue',
        target:'roblox',
        department:'development',
        type:'implementation',
        goal:'repair runtime',
        responsibleFiles:['roblox-games/runtime-gated-requeue/server/Game.server.luau'],
        priority:'normal',
        releaseState:'development-confirmed',
        status:'blocked',
        blocker:'runtime-failure',
        sourceRoot:'roblox-games/runtime-gated-requeue'
      },
      {
        id:'unity-unrelated',
        gameId:'runtime-gated-requeue',
        target:'unity',
        department:'development',
        type:'implementation',
        goal:'unity work',
        responsibleFiles:['unity-games/runtime-gated-requeue/Assets/Scripts/GameCore.cs'],
        priority:'normal',
        releaseState:'development-confirmed',
        status:'blocked',
        blocker:'unity-blocker',
        sourceRoot:'unity-games/runtime-gated-requeue'
      }
    ]
  },[compiled]);

  assert.equal(result.mutationCount,1);
  assert.equal(result.applied[0].taskId,'roblox-runtime-repair');
  assert.equal(result.applied[0].action,'REQUEUE_REPRIORITIZE_EXISTING_TASK');
  const repaired=result.queue.tasks.find(row=>row.id==='roblox-runtime-repair');
  assert.equal(repaired.status,'queued');
  assert.equal(repaired.priority,'high');
  assert.equal(repaired.blocker,null);
  assert.equal(repaired.lastOutcome,'RUNTIME_RESULT_GATED_REQUEUE');
  assert.ok(repaired.evidence.includes('runtime-neural-ingress:gated-existing-task-requeue'));
  assert.ok(repaired.evidence.includes('neural-gated-queue-mutation:REQUEUE_REPRIORITIZE'));
  const unrelated=result.queue.tasks.find(row=>row.id==='unity-unrelated');
  assert.equal(unrelated.status,'blocked');
  assert.equal(unrelated.blocker,'unity-blocker');
});

test('runtime neural ingress refuses ambiguous existing task mutation',()=>{
  const compiled=compileRuntimeNeuralEvent({
    gameId:'runtime-ambiguous',
    engine:'roblox',
    queueRuntimeObserved:true,
    queueRuntimeEvidencePlatform:'ROBLOX',
    queueRuntimePassed:false,
    queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'same-runtime-failure',
    queueRuntimeSourceRevision:'b'.repeat(40),
    queueRuntimeRootCauseVerified:true,
    queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME'
  });
  const task=id=>({
    id,
    gameId:'runtime-ambiguous',
    target:'roblox',
    department:'development',
    type:'implementation',
    goal:'repair runtime',
    responsibleFiles:[`roblox-games/runtime-ambiguous/${id}.luau`],
    priority:'normal',
    releaseState:'development-confirmed',
    status:'blocked',
    blocker:'runtime-failure',
    sourceRoot:'roblox-games/runtime-ambiguous'
  });
  const result=applyRuntimeNeuralEventsToQueue({maxConcurrentTasks:20,tasks:[task('a'),task('b')]},[compiled]);
  assert.equal(result.mutationCount,0);
  assert.equal(result.applied[0].reason,'AMBIGUOUS_EXISTING_TASK');
  assert.deepEqual(result.queue.tasks.map(row=>row.status),['blocked','blocked']);
});

// [게임별 병목] 동일 소스 버전의 검증된 실패만 재예약하고 다른 게임과 이전 빌드는 보존한다.
test('verified game-specific bottleneck selects exact reserved source among multiple same-game tasks',()=>{
  const gameId='multi-system-game',revision='e'.repeat(40);
  const makeEvent=file=>compileRuntimeNeuralEvent({
    gameId,engine:'roblox',queueRuntimeObserved:true,queueRuntimeEvidencePlatform:'ROBLOX',
    queueRuntimePassed:false,queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'same-runtime-stage-blocker',queueRuntimeSourceRevision:revision,
    queueRuntimeRootCauseVerified:true,queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME',
    queueRuntimeResponsibleFile:file
  });
  const serverFile=`roblox-games/${gameId}/server/Game.server.luau`;
  const clientFile=`roblox-games/${gameId}/client/Game.client.luau`;
  const tasks=[['server-repair',serverFile],['client-repair',clientFile]].map(([id,file])=>({
    id,gameId,target:'roblox',department:'development',type:'implementation',
    goal:'repair existing game function',sourceRoot:`roblox-games/${gameId}`,
    releaseState:'development-confirmed',responsibleFiles:[file],
    status:'blocked',blocker:'runtime-error',priority:'normal',
    evidence:['source-revision:'+revision]
  }));
  const server=makeEvent(serverFile),client=makeEvent(clientFile);
  assert.equal(server.route.queueMutationAllowed,true);
  assert.equal(server.event.verifiedResponsibleFile,serverFile);
  assert.notEqual(server.event.id,client.event.id,'the same signature in independent systems is distinct');
  const result=applyRuntimeNeuralEventsToQueue({maxConcurrentTasks:20,tasks},[server,client]);
  assert.equal(result.mutationCount,2);
  assert.deepEqual(result.applied.filter(x=>x.mutated).map(x=>x.taskId),['server-repair','client-repair']);
  for(const [id,file] of [['server-repair',serverFile],['client-repair',clientFile]]){
    const repaired=result.queue.tasks.find(x=>x.id===id);
    assert.equal(repaired.status,'queued');
    assert.deepEqual(repaired.responsibleFiles,[file]);
    assert.ok(repaired.evidence.includes('runtime-neural-ingress-responsible-file:'+file));
    assert.ok(repaired.goal.includes('검증된 책임 파일: '+file));
    assert.ok(repaired.goal.endsWith('repair existing game function'));
  }
  const repeated=applyRuntimeNeuralEventsToQueue({
    maxConcurrentTasks:20,
    tasks:result.queue.tasks.map(x=>({...x,status:'blocked'}))
  },[server,client]);
  assert.equal(repeated.mutationCount,0);
  assert.ok(repeated.applied.every(x=>x.reason==='SAME_GAME_FAILURE_ALREADY_ROUTED'));
});

test('verified source bottleneck fails closed when file is unreserved or forged outside game root',()=>{
  const gameId='file-scope-game',revision='f'.repeat(40);
  const serverFile=`roblox-games/${gameId}/server/Game.server.luau`;
  const clientFile=`roblox-games/${gameId}/client/Game.client.luau`;
  const incident=file=>compileRuntimeNeuralEvent({
    gameId,engine:'roblox',queueRuntimeObserved:true,queueRuntimeEvidencePlatform:'ROBLOX',
    queueRuntimePassed:false,queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'file-owner-proven',queueRuntimeSourceRevision:revision,
    queueRuntimeRootCauseVerified:true,queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME',
    queueRuntimeResponsibleFile:file
  });
  const task={id:'server-only',gameId,target:'roblox',department:'development',
    type:'implementation',goal:'do not widen scope',sourceRoot:`roblox-games/${gameId}`,
    responsibleFiles:[serverFile],releaseState:'development-confirmed',
    status:'blocked',blocker:'runtime-failure',evidence:['source-revision:'+revision]};
  const denied=applyRuntimeNeuralEventsToQueue({tasks:[task]},[incident(clientFile)]);
  assert.equal(denied.mutationCount,0);
  assert.equal(denied.applied[0].reason,'VERIFIED_RESPONSIBLE_FILE_NOT_RESERVED');
  assert.equal(denied.queue.tasks[0].goal,task.goal);
  const forged=incident(`roblox-games/${gameId}/../other-game/secret.luau`);
  assert.equal(forged.event.verifiedResponsibleFile,null);
  const crossGame=incident('roblox-games/another-game/server/Game.server.luau');
  assert.equal(crossGame.event.verifiedResponsibleFile,null);
  const unverified=compileRuntimeNeuralEvent({
    gameId,engine:'roblox',queueRuntimeObserved:true,queueRuntimeEvidencePlatform:'ROBLOX',
    queueRuntimePassed:false,queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'file-owner-proven',queueRuntimeSourceRevision:revision,
    queueRuntimeRootCauseVerified:false,queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME',
    queueRuntimeResponsibleFile:serverFile
  });
  assert.equal(unverified.event.verifiedResponsibleFile,null);
  assert.equal(applyRuntimeNeuralEventsToQueue({tasks:[task]},[unverified]).mutationCount,0);
});

test('per-game autonomous runtime bottleneck repair isolates source revisions and dedupes repeated failure',()=>{
  const sourceRevision='b'.repeat(40);
  const incident=signature=>compileRuntimeNeuralEvent({
    gameId:'repair-game',engine:'roblox',
    queueRuntimeObserved:true,queueRuntimeEvidencePlatform:'ROBLOX',
    queueRuntimePassed:false,queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:signature,queueRuntimeSourceRevision:sourceRevision,
    queueRuntimeRootCauseVerified:true,queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME'
  });
  const firstEvent=incident('server-boot-timeout');
  assert.equal(firstEvent.route.queueMutationAllowed,true);
  const entry=(id,gameId,revision)=>({
    id,gameId,target:'roblox',department:'development',type:'implementation',
    goal:'repair exact runtime',responsibleFiles:[`roblox-games/${gameId}/server/Game.server.luau`],
    releaseState:'development-confirmed',sourceRoot:`roblox-games/${gameId}`,
    evidence:[`source-revision:${revision}`],status:'blocked',blocker:'runtime-failure',priority:'normal'
  });
  const initial={maxConcurrentTasks:20,tasks:[
    entry('same-game-stale','repair-game','a'.repeat(40)),
    entry('same-game-current','repair-game',sourceRevision),
    entry('other-game-current','other-game',sourceRevision)
  ]};
  const result=applyRuntimeNeuralEventsToQueue(initial,[firstEvent]);
  assert.equal(result.mutationCount,1);
  assert.equal(result.applied[0].taskId,'same-game-current');
  assert.equal(result.queue.tasks.find(x=>x.id==='same-game-stale').status,'blocked');
  assert.equal(result.queue.tasks.find(x=>x.id==='other-game-current').status,'blocked');
  const repaired=result.queue.tasks.find(x=>x.id==='same-game-current');
  assert.ok(repaired.evidence.includes('runtime-neural-ingress-failed-stage:TARGET_PLATFORM_RUNTIME'));
  assert.ok(repaired.evidence.includes('runtime-neural-ingress-failure-signature:server-boot-timeout'));
  assert.ok(repaired.evidence.includes('runtime-neural-ingress-source-revision:'+sourceRevision));
  assert.ok(repaired.evidence.includes('runtime-neural-ingress-responsible-system:ROBLOX_RUNTIME'));
  assert.match(repaired.goal,/\[VERIFIED_GAME_RUNTIME_BOTTLENECK\]/);
  assert.match(repaired.goal,/검증된 책임 시스템: ROBLOX_RUNTIME/);
  assert.match(repaired.goal,/실패 단계: TARGET_PLATFORM_RUNTIME/);
  assert.match(repaired.goal,/실패 식별자: server-boot-timeout/);
  assert.ok(repaired.goal.endsWith('repair exact runtime'));
  const retryQueue={...result.queue,tasks:result.queue.tasks.map(x=>
    x.id==='same-game-current'?{...x,status:'blocked'}:x)};
  const repeated=applyRuntimeNeuralEventsToQueue(retryQueue,[firstEvent]);
  assert.equal(repeated.mutationCount,0);
  assert.equal(repeated.applied[0].reason,'SAME_GAME_FAILURE_ALREADY_ROUTED');
  const newFailure=incident('server-boot-new-cause');
  assert.notEqual(newFailure.event.id,firstEvent.event.id);
  const next=applyRuntimeNeuralEventsToQueue(retryQueue,[newFailure]);
  assert.equal(next.mutationCount,1);
  assert.ok(next.queue.tasks.find(x=>x.id==='same-game-current').evidence
    .includes('runtime-neural-ingress-failure-signature:server-boot-new-cause'));
  const nextGoal=next.queue.tasks.find(x=>x.id==='same-game-current').goal;
  assert.match(nextGoal,/실패 식별자: server-boot-new-cause/);
  assert.doesNotMatch(nextGoal,/실패 식별자: server-boot-timeout/);
  assert.equal((nextGoal.match(/\[VERIFIED_GAME_RUNTIME_BOTTLENECK\]/g)||[]).length,1);
});

test('per-game runtime recovery does not reinterpret a stale build as the current source',()=>{
  const revision='c'.repeat(40);
  const compiled=compileRuntimeNeuralEvent({
    gameId:'only-old-source',engine:'roblox',queueRuntimeObserved:true,
    queueRuntimeEvidencePlatform:'ROBLOX',queueRuntimePassed:false,
    queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'verified-failed-runtime',queueRuntimeSourceRevision:revision,
    queueRuntimeRootCauseVerified:true,queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME'
  });
  const result=applyRuntimeNeuralEventsToQueue({maxConcurrentTasks:20,tasks:[{
    id:'old-task',gameId:'only-old-source',target:'roblox',
    department:'development',type:'implementation',goal:'old source',
    responsibleFiles:['roblox-games/only-old-source/server/Game.server.luau'],
    sourceRoot:'roblox-games/only-old-source',releaseState:'development-confirmed',
    evidence:['source-revision:'+'a'.repeat(40)],status:'blocked',blocker:'old-build'
  }]},[compiled]);
  assert.equal(result.mutationCount,0);
  assert.equal(result.applied[0].reason,'SOURCE_REVISION_MISMATCH');
  assert.equal(result.queue.tasks[0].status,'blocked');
});

// [게임별 병목] 중단 권한·소스 충돌 시 기존 작업을 변경하지 않는다.
test('per-game verified bottleneck never requeues owner-held work or a conflicting source identity',()=>{
  const version='d'.repeat(40);
  const project={gameId:'held-game',engine:'roblox',queueRuntimeObserved:true,
    queueRuntimeEvidencePlatform:'ROBLOX',queueRuntimePassed:false,
    queueRuntimeFailureStage:'TARGET_PLATFORM_RUNTIME',
    queueRuntimeFailureSignature:'verified-client-failure',queueRuntimeSourceRevision:version,
    queueRuntimeRootCauseVerified:true,queueRuntimeResponsibleSystem:'ROBLOX_CLIENT'};
  assert.equal(compileRuntimeNeuralEvent({...project,ownerDevelopmentHold:true}),null);
  assert.equal(compileRuntimeNeuralEvent({...project,ownerDevelopmentStopped:true}),null);
  const compiled=compileRuntimeNeuralEvent(project);
  const original={id:'held-work',gameId:'held-game',target:'roblox',
    department:'development',type:'implementation',goal:'original goal',
    responsibleFiles:['roblox-games/held-game/client/Game.client.luau'],
    sourceRoot:'roblox-games/held-game',releaseState:'development-confirmed',
    status:'blocked',blocker:'owner-hold',ownerDevelopmentHold:true};
  const held=applyRuntimeNeuralEventsToQueue({tasks:[original]},[compiled]);
  assert.equal(held.mutationCount,0);
  assert.equal(held.queue.tasks[0].status,'blocked');
  assert.equal(held.queue.tasks[0].goal,'original goal');
  const conflicting=applyRuntimeNeuralEventsToQueue({tasks:[{...original,
    ownerDevelopmentHold:false,evidence:['source-revision:'+version,
      'build-source-revision:'+'a'.repeat(40)]}]},[compiled]);
  assert.equal(conflicting.mutationCount,0);
  assert.equal(conflicting.applied[0].reason,'SOURCE_REVISION_MISMATCH');
  assert.equal(conflicting.queue.tasks[0].goal,'original goal');
});

test('game-local autonomous repair keeps every verified F0-F9 failure in existing scheduler',()=>{
  const gameId='floor-local-repair',revision='a'.repeat(40);
  const ownedFile=`roblox-games/${gameId}/server/Game.server.luau`;
  const originalTask={id:'floor-local-repair-task',gameId,target:'roblox',
    department:'development',type:'implementation',goal:'repair existing source',
    responsibleFiles:[ownedFile],sourceRoot:`roblox-games/${gameId}`,
    releaseState:'development-confirmed',status:'blocked',blocker:'floor-failure',
    evidence:['source-revision:'+revision]};
  for(const stage of [
    'F0_SOURCE_PREFLIGHT','F1_SERVER_BOOT','F2_WORLD_FOUNDATION',
    'F3_CHARACTER_FOUNDATION','F4_PHYSICS_AND_MOVEMENT','F5_GAMEPLAY',
    'F6_PROGRESS_AND_REWARDS','F7_INDEPENDENT_QA','F8_REGRESSION',
    'F9_RELEASE_REGRESSION','INDEPENDENT_QA','TARGET_PLATFORM_RELEASE_REGRESSION'
  ]){
    const project={gameId,engine:'roblox',queueRuntimeObserved:true,
      queueRuntimeEvidencePlatform:'ROBLOX',queueRuntimePassed:false,
      queueRuntimeFailureStage:stage,queueRuntimeFailureSignature:'floor-error-'+stage,
      queueRuntimeSourceRevision:revision,queueRuntimeRootCauseVerified:true,
      queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME',queueRuntimeResponsibleFile:ownedFile};
    const compiled=compileRuntimeNeuralEvent(project);
    assert.ok(compiled,'expected verified floor failure event for '+stage);
    assert.equal(compiled.event.stage,stage);
    assert.equal(compiled.route.queueMutationAllowed,true);
    const routed=applyRuntimeNeuralEventsToQueue({maxConcurrentTasks:20,tasks:[originalTask]},[compiled]);
    assert.equal(routed.mutationCount,1,'exact failed stage must select existing task: '+stage);
    assert.ok(routed.queue.tasks[0].goal.includes('실패 단계: '+stage));
    assert.deepEqual(routed.queue.tasks[0].responsibleFiles,[ownedFile]);
    const unverified=compileRuntimeNeuralEvent({...project,queueRuntimeRootCauseVerified:false});
    assert.ok(unverified);
    assert.equal(applyRuntimeNeuralEventsToQueue({tasks:[originalTask]},[unverified]).mutationCount,0);
  }
  for(const stage of ['F12_UNKNOWN','FAKE_F2_WORLD','UNRELATED_VALIDATION']){
    assert.equal(compileRuntimeNeuralEvent({
      gameId,engine:'roblox',queueRuntimeObserved:true,
      queueRuntimeEvidencePlatform:'ROBLOX',queueRuntimePassed:false,
      queueRuntimeFailureStage:stage,queueRuntimeFailureSignature:stage,
      queueRuntimeSourceRevision:revision,queueRuntimeRootCauseVerified:true,
      queueRuntimeResponsibleSystem:'ROBLOX_RUNTIME'
    }),null,stage);
  }
});

test('unobserved runtime state does not invent a runtime neural event',()=>{
  assert.equal(compileRuntimeNeuralEvent({
    gameId:'runtime-pending',
    queueRobloxRuntimeObserved:false,
    queueRobloxRuntimePassed:false,
    queueRobloxFailureStage:'INDEPENDENT_QA'
  }),null);
});

test('verified company-runtime failure mutates an existing task even when planner capacity is full',()=>{
  const root=tempRepo();
  const gameId='runtime-gated-capacity';
  const existingTask={
    id:'runtime-gated-existing-task',
    gameId,
    target:'roblox',
    department:'development',
    type:'implementation',
    goal:'existing runtime repair',
    responsibleFiles:[`roblox-games/${gameId}/server/Game.server.luau`],
    dependencies:[],
    priority:'normal',
    releaseState:'development-confirmed',
    status:'blocked',
    blocker:'prior-runtime-failure',
    sourceRoot:`roblox-games/${gameId}`
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Runtime Gated Capacity',
      productionClass:'DEVELOPMENT_CONFIRMED',
      homepageCategory:'development-confirmed',
      lifecycleState:'ACTIVE',
      robloxProjectPath:`roblox-games/${gameId}`
    }]},
    developmentQueue:{items:[{
      gameId,gameName:'Runtime Gated Capacity',
      status:'ACTIVE',
      canonicalState:'TARGET_PLATFORM_REPAIR_REQUIRED',
      currentStep:'TARGET_PLATFORM_RUNTIME',
      selectedPlatform:'ROBLOX',
      robloxProjectPath:`roblox-games/${gameId}`,
      executionEvidence:{
        platform:'ROBLOX',
        sourceRevision:'c'.repeat(40),
        runtimePassed:false,
        rootCauseVerified:true,
        responsibleSystem:'ROBLOX_RUNTIME',
        failureStage:'TARGET_PLATFORM_RUNTIME',
        failureSignature:'roblox:runtime-failure'
      }
    }]},
    queue:{maxConcurrentTasks:20,tasks:[existingTask]},
    repoRoot:root,
    maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,
    planningBacklogTarget:1,
    planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.runtimeNeuralEvents.length,1);
  assert.equal(result.runtimeNeuralMutations.filter(row=>row.mutated).length,1);
  const repaired=result.queue.tasks.find(row=>row.id===existingTask.id);
  assert.equal(repaired.status,'queued');
  assert.equal(repaired.priority,'high');
  assert.equal(repaired.blocker,null);
  assert.ok(repaired.evidence.includes('runtime-neural-ingress:gated-existing-task-requeue'));
  assert.ok(repaired.evidence.some(value=>value.startsWith('neural-event-gated:')));
});

test('company-runtime runtime result ingress is observed even when planner creates no task',()=>{
  const root=tempRepo();
  const gameId='runtime-observe-without-plan';
  const existingTask={
    id:'runtime-observe-existing-work',
    gameId,
    target:'roblox',
    department:'development',
    type:'implementation',
    goal:'existing queued work',
    responsibleFiles:[`roblox-games/${gameId}/shared/GameConfig.luau`],
    dependencies:[],
    priority:'normal',
    releaseState:'development-confirmed',
    status:'queued',
    sourceRoot:`roblox-games/${gameId}`
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Runtime Observe Without Plan',
      productionClass:'DEVELOPMENT_CONFIRMED',
      homepageCategory:'development-confirmed',
      lifecycleState:'ACTIVE',
      robloxProjectPath:`roblox-games/${gameId}`
    }]},
    developmentQueue:{items:[{
      gameId,gameName:'Runtime Observe Without Plan',
      status:'ACTIVE',
      canonicalState:'TARGET_PLATFORM_REPAIR_REQUIRED',
      currentStep:'TARGET_PLATFORM_SOURCE_BIND',
      selectedPlatform:'ROBLOX',
      robloxProjectPath:`roblox-games/${gameId}`,
      executionEvidence:{
        platform:'UNITY',
        sourceRevision:'f'.repeat(40),
        runtimePassed:true,
        independentQaPassed:false,
        regressionPassed:false,
        failureStage:'INDEPENDENT_QA',
        failureSignature:'unity:independent-qa-pending'
      }
    }]},
    queue:{maxConcurrentTasks:20,tasks:[existingTask]},
    repoRoot:root,
    maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,
    planningBacklogTarget:1,
    planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.tasks.length,0);
  assert.equal(result.queue.tasks.length,1);
  assert.equal(result.queue.tasks[0].id,existingTask.id);
  assert.equal(result.queue.tasks[0].evidence.some(value=>value.startsWith('runtime-neural-event:')),false);
  assert.equal(result.runtimeNeuralEvents.length,1);
  const compiled=result.runtimeNeuralEvents[0];
  assert.equal(compiled.event.type,'RUNTIME_RESULT');
  assert.equal(compiled.event.platform,'UNITY');
  assert.equal(compiled.event.outcome,'PASS');
  assert.equal(compiled.platformMatchesProject,false);
  assert.equal(compiled.route.authorityMode,'SHADOW');
  assert.equal(compiled.route.fireAllowed,false);
  assert.ok(compiled.evidence.includes('runtime-neural-event:compiled'));
});

test('company-runtime UNITY execution evidence does not become Roblox runtime evidence during planner projection',()=>{
  const root=tempRepo();
  const gameId='runtime-platform-bridge';
  const sourceRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(sourceRoot,'client'),{recursive:true});
  fs.mkdirSync(path.join(sourceRoot,'server'),{recursive:true});
  fs.mkdirSync(path.join(sourceRoot,'shared'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client','Game.client.luau'),'local function render() return true end\nreturn render\n','utf8');
  fs.writeFileSync(path.join(sourceRoot,'server','Game.server.luau'),'local function run() return true end\nreturn run\n','utf8');
  fs.writeFileSync(path.join(sourceRoot,'shared','GameConfig.luau'),'return { version = 1 }\n','utf8');
  const sha='e'.repeat(40);
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Runtime Platform Bridge',
      productionClass:'DEVELOPMENT_CONFIRMED',
      homepageCategory:'development-confirmed',
      lifecycleState:'ACTIVE',
      robloxProjectPath:`roblox-games/${gameId}`
    }]},
    developmentQueue:{items:[{
      gameId,gameName:'Runtime Platform Bridge',
      status:'ACTIVE',
      canonicalState:'TARGET_PLATFORM_REPAIR_REQUIRED',
      currentStep:'TARGET_PLATFORM_SOURCE_BIND',
      selectedPlatform:'ROBLOX',
      robloxProjectPath:`roblox-games/${gameId}`,
      executionEvidence:{
        platform:'UNITY',
        sourceRevision:sha,
        runtimePassed:true,
        independentQaPassed:false,
        regressionPassed:false,
        failureStage:'INDEPENDENT_QA',
        failureSignature:'unity:qa-pending'
      }
    }]},
    queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:20,
    planningBacklogTarget:20,
    planningBacklogMinimum:0
  });
  assert.equal(result.planned,true);
  const bridged=result.tasks.find(row=>row.gameId===gameId&&(row.evidence||[]).includes('runtime-neural-event:compiled'));
  assert.ok(bridged,'expected runtime evidence to reach a planned atomic task');
  assert.ok(bridged.evidence.includes('runtime-neural-event-platform:UNITY'));
  assert.ok(bridged.evidence.includes('runtime-neural-event-platform-match:NO'));
  assert.equal(bridged.evidence.some(value=>value.startsWith('neural-event-gated:')),false);
  const marker=bridged.evidence.find(value=>value.startsWith('neural-event-shadow:'));
  assert.ok(marker);
  const payload=JSON.parse(decodeURIComponent(marker.slice('neural-event-shadow:'.length)));
  assert.equal(payload.eventPlatform,'UNITY');
});

test('company-runtime nested Roblox execution evidence survives planner projection into repair context',()=>{
  const root=tempRepo();
  const gameId='runtime-evidence-bridge';
  const sourceRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(sourceRoot,'client'),{recursive:true});
  fs.mkdirSync(path.join(sourceRoot,'server'),{recursive:true});
  fs.mkdirSync(path.join(sourceRoot,'shared'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client','Game.client.luau'),'local function render() return true end\nreturn render\n','utf8');
  fs.writeFileSync(path.join(sourceRoot,'server','Game.server.luau'),'local function run() return true end\nreturn run\n','utf8');
  fs.writeFileSync(path.join(sourceRoot,'shared','GameConfig.luau'),'return { version = 1 }\n','utf8');
  const sha='d'.repeat(40);
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Runtime Evidence Bridge',
      productionClass:'DEVELOPMENT_CONFIRMED',
      homepageCategory:'development-confirmed',
      lifecycleState:'ACTIVE',
      robloxProjectPath:`roblox-games/${gameId}`
    }]},
    developmentQueue:{items:[{
      gameId,gameName:'Runtime Evidence Bridge',
      status:'ACTIVE',
      canonicalState:'TARGET_PLATFORM_REPAIR_REQUIRED',
      currentStep:'TARGET_PLATFORM_SOURCE_BIND',
      selectedPlatform:'ROBLOX',
      robloxProjectPath:`roblox-games/${gameId}`,
      executionEvidence:{
        sourceRevision:sha,
        runtimePassed:true,
        independentQaPassed:false,
        regressionPassed:false,
        failureStage:'INDEPENDENT_QA',
        failureSignature:'qa:input-sync-mismatch'
      }
    }]},
    queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:20,
    planningBacklogTarget:20,
    planningBacklogMinimum:0
  });
  assert.equal(result.planned,true);
  const studio=result.tasks.find(row=>row.gameId===gameId&&(row.evidence||[]).includes('studio-quality-loop:v1'));
  assert.ok(studio,'expected studio repair/evolution task');
  assert.match(studio.goal,/INDEPENDENT_QA/);
  assert.equal(studio.studioQualityEvolution.explicitGap,'INDEPENDENT_QA');
  assert.ok(studio.evidence.includes('runtime-neural-event:compiled'));
  assert.ok(studio.evidence.includes('runtime-neural-event-outcome:PASS'));
  assert.ok(studio.evidence.includes('runtime-neural-event-authority:SHADOW'));
  assert.ok(studio.evidence.some(value=>value.startsWith('neural-event-shadow:')));
});


test('catalog discovers existing Unity project as an independent Unity Web holistic backfill surface',()=>{
  const root=tempRepo();
  const gameId='legacy-unity-web';
  const unityRoot=path.join(root,'unity-games',gameId);
  fs.mkdirSync(path.join(unityRoot,'ProjectSettings'),{recursive:true});
  fs.mkdirSync(path.join(unityRoot,'Assets','Scripts'),{recursive:true});
  fs.writeFileSync(path.join(unityRoot,'ProjectSettings','ProjectVersion.txt'),'m_EditorVersion: 6000.0.0f1\n','utf8');
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','GameCore.cs'),'public class GameCore {}\n','utf8');
  const catalog={games:[{id:gameId,name:'Legacy Unity Web',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'REBUILD'}]};
  const projects=collectProjects({projects:[]},catalog,root,{items:[]});
  const webgl=projects.find(row=>row.gameId===gameId&&row.engine==='unity'&&row.firstStageUnityWeb===true);
  assert.ok(webgl);
  assert.equal(webgl.projectPath,`unity-games/${gameId}`);
  assert.equal(webgl.source,'game-catalog-existing-unity-web-backfill');
  assert.equal(webgl.existingHolisticBackfillCatalog,true);
  assert.equal(webgl.firstStageEngine,'UNITY_WEB');
});

test('existing holistic backfill is independent for Roblox Unity Web and Unity Native lanes',()=>{
  const root=tempRepo();
  const gameId='multi-lane-existing';
  const robloxRoot=path.join(root,'roblox-games',gameId);
  const unityRoot=path.join(root,'unity-games',gameId);
  fs.mkdirSync(path.join(robloxRoot,'client'),{recursive:true});
  fs.mkdirSync(path.join(robloxRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(robloxRoot,'client','Game.client.luau'),'local ui = {}\n','utf8');
  fs.writeFileSync(path.join(robloxRoot,'server','Game.server.luau'),'local combat = {}\n','utf8');
  fs.mkdirSync(path.join(unityRoot,'Assets','Scripts'),{recursive:true});
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','GameCore.cs'),'public class GameCore {}\n','utf8');
  fs.writeFileSync(path.join(unityRoot,'Assets','Scripts','RuntimeBootstrap.cs'),'public class RuntimeBootstrap {}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'탐험과 전투 선택을 연결한다',progressionDirection:'지역과 장비 해금으로 선택을 확장한다.'});

  const roblox={gameId,name:'Multi Lane',engine:'roblox',target:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`,existing:true,lifecycleState:'ACTIVE'};
  const unityWeb={gameId,name:'Multi Lane',engine:'unity',target:'unity',releaseState:'development-confirmed',projectPath:`unity-games/${gameId}`,existing:true,lifecycleState:'ACTIVE',firstStageUnityWeb:true,firstStageEngine:'UNITY_WEB'};
  const unityNative={gameId,name:'Multi Lane',engine:'unity',target:'unity',releaseState:'development-confirmed',projectPath:`unity-games/${gameId}`,existing:true,lifecycleState:'ACTIVE'};

  const robloxTasks=findStudioContinuousImprovementTasks(roblox,root,{tasks:[]});
  assert.equal(robloxTasks.length,5);
  assert.ok(robloxTasks.every(row=>row.studioQualityEvolution.platformLane==='roblox'));
  const robloxVerified=robloxTasks.map(row=>({...row,status:'verified'}));

  const unityWebTasks=findStudioContinuousImprovementTasks(unityWeb,root,{tasks:robloxVerified});
  assert.equal(unityWebTasks.length,5);
  assert.ok(unityWebTasks.every(row=>row.studioQualityEvolution.platformLane==='unity-web'));
  assert.ok(unityWebTasks.every(row=>row.studioQualityEvolution.existingHolisticBackfillRequired===true));
  assert.ok(unityWebTasks.every(row=>/Unity Web 백필/.test(row.goal)));
  assert.ok(unityWebTasks.every(row=>row.id.includes('-unity-web-')));

  const unityWebVerified=unityWebTasks.map(row=>({...row,status:'verified'}));
  const unityNativeTasks=findStudioContinuousImprovementTasks(unityNative,root,{tasks:[...robloxVerified,...unityWebVerified]});
  assert.equal(unityNativeTasks.length,5);
  assert.ok(unityNativeTasks.every(row=>row.studioQualityEvolution.platformLane==='unity-native'));
  assert.ok(unityNativeTasks.every(row=>row.studioQualityEvolution.existingHolisticBackfillRequired===true));
  assert.ok(unityNativeTasks.every(row=>row.id.includes('-unity-native-')));

  const nextUnityWeb=findStudioContinuousImprovementTask(unityWeb,root,{tasks:[...robloxVerified,...unityWebVerified]},'CORE_FUN');
  assert.ok(nextUnityWeb);
  assert.equal(nextUnityWeb.studioQualityEvolution.existingHolisticBaselineVerified,true);
  assert.equal(nextUnityWeb.studioQualityEvolution.siblingPlatformPassCannotSubstitute,true);
});

test('existing game holistic backfill is planned before generic Roblox presentation polish',()=>{
  const root=tempRepo();
  const gameId='existing-holistic-priority';
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  policy.assetProductionParallelContract={enabled:true,firstAdoption:{gameId:'other'}};
  fs.writeFileSync(policyPath,JSON.stringify(policy,null,2),'utf8');

  const clientDir=path.join(root,'roblox-games',gameId,'client');
  const serverDir=path.join(root,'roblox-games',gameId,'server');
  const sharedDir=path.join(root,'roblox-games',gameId,'shared');
  fs.mkdirSync(clientDir,{recursive:true});
  fs.mkdirSync(serverDir,{recursive:true});
  fs.mkdirSync(sharedDir,{recursive:true});
  fs.writeFileSync(path.join(clientDir,'Game.client.luau'),'local camera = workspace.CurrentCamera\nlocal input = game:GetService("UserInputService")\n','utf8');
  fs.writeFileSync(path.join(serverDir,'Combat.server.luau'),'local Combat = {}\nfunction Combat.resolveAttack(player, enemy) return player ~= nil and enemy ~= nil end\nreturn Combat\n','utf8');
  fs.writeFileSync(path.join(sharedDir,'Save.luau'),'local Save = {}\nreturn Save\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'전투와 지역 선택을 연결하는 재미',progressionDirection:'보상과 장비로 새 지역 선택을 확장한다.'});

  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Existing Holistic Priority',productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',robloxProjectPath:`roblox-games/${gameId}`
    }]},
    queue:{maxConcurrentTasks:256,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:1,
    queueMaxConcurrentTasks:256,
    planningBacklogTarget:1,
    planningBacklogMinimum:0,
    workPackagePolicy:{minWorkUnitsPerPackage:8,substantialSingleTaskWorkUnits:8,minRelatedImprovementsPerPackage:3}
  });

  assert.equal(result.planned,true);
  assert.equal(result.tasks.length,1);
  const first=result.tasks[0];
  assert.ok((first.evidence||[]).includes('existing-holistic-backfill:v1'));
  assert.equal(first.studioQualityEvolution?.existingHolisticBackfillRequired,true);
  assert.ok(first.packageWorkUnits>=8);
  assert.notEqual(first.id,`${gameId}-roblox-studio-asset-backfill-v1`);
  assert.doesNotMatch(first.id,/presentation-asset-adaptation-v1$/);
});

test('queued generic presentation yields to eligible holistic backfill without deletion',()=>{
  const root=tempRepo();
  const gameId='holistic-yields-generic-polish';
  const clientDir=path.join(root,'roblox-games',gameId,'client');
  const serverDir=path.join(root,'roblox-games',gameId,'server');
  const sharedDir=path.join(root,'roblox-games',gameId,'shared');
  fs.mkdirSync(clientDir,{recursive:true});
  fs.mkdirSync(serverDir,{recursive:true});
  fs.mkdirSync(sharedDir,{recursive:true});
  fs.writeFileSync(path.join(clientDir,'Game.client.luau'),'local camera = workspace.CurrentCamera\nlocal input = game:GetService("UserInputService")\n','utf8');
  fs.writeFileSync(path.join(serverDir,'Game.server.luau'),'local combat = {}\n','utf8');
  fs.writeFileSync(path.join(sharedDir,'GameConfig.luau'),'local config = {}\nreturn config\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'전투와 탐험 선택을 연결하는 재미',progressionDirection:'지역과 장비 해금으로 다음 선택을 확장한다.'});

  const generic={
    id:`${gameId}-roblox-presentation-asset-adaptation-v1`,
    gameId,target:'roblox',department:'development',type:'implementation',
    sourceRoot:`roblox-games/${gameId}`,
    responsibleFiles:[
      `roblox-games/${gameId}/client/Game.client.luau`,
      `roblox-games/${gameId}/server/Game.server.luau`,
      `roblox-games/${gameId}/shared/GameConfig.luau`
    ],
    goal:'generic presentation asset adaptation',
    releaseState:'development-confirmed',status:'queued',priority:'critical',
    ownerDirective:false,packageLongWorkProtected:true,packageRole:'implementation-owner',packageWorkUnits:7,
    evidence:['presentation-quality-pipeline:v1','presentation-pass:ASSET_ADAPTATION']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Holistic Yield',productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',robloxProjectPath:`roblox-games/${gameId}`
    }]},
    queue:{maxConcurrentTasks:256,tasks:[generic]},
    repoRoot:root,
    maxConcurrentTasks:10,
    queueMaxConcurrentTasks:256,
    planningBacklogTarget:10,
    planningBacklogMinimum:0
  });

  assert.equal(result.planned,true);
  assert.equal(result.holisticPriorityDeferralCount,1);
  const deferred=result.queue.tasks.find(row=>row.id===generic.id);
  assert.ok(deferred);
  assert.equal(deferred.status,'queued');
  assert.equal(deferred.priority,'low');
  assert.ok(deferred.evidence.includes('deferred-behind:EXISTING_GAME_HOLISTIC_BACKFILL'));
  const holistic=result.tasks.find(row=>(row.evidence||[]).includes('existing-holistic-backfill:v1'));
  assert.ok(holistic);
  const batch=selectVibeQueueBatch(result.queue,{maxConcurrentTasks:1,lane:'game-primary'});
  assert.equal(batch.selected.length,1);
  assert.equal(batch.selected[0].id,holistic.id);
  assert.notEqual(batch.selected[0].id,generic.id);
});

test('running generic presentation is preserved and still conflicts with holistic work',()=>{
  const root=tempRepo();
  const gameId='holistic-preserves-running-polish';
  const clientDir=path.join(root,'roblox-games',gameId,'client');
  const serverDir=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(clientDir,{recursive:true});
  fs.mkdirSync(serverDir,{recursive:true});
  fs.writeFileSync(path.join(clientDir,'Game.client.luau'),'local camera = workspace.CurrentCamera\n','utf8');
  fs.writeFileSync(path.join(serverDir,'Game.server.luau'),'local combat = {}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'전투 선택이 상태를 바꾸는 재미',progressionDirection:'보상으로 새 선택을 연다.'});

  const running={
    id:`${gameId}-roblox-presentation-asset-adaptation-v1`,
    gameId,target:'roblox',department:'development',type:'implementation',
    sourceRoot:`roblox-games/${gameId}`,
    responsibleFiles:[
      `roblox-games/${gameId}/client/Game.client.luau`,
      `roblox-games/${gameId}/server/Game.server.luau`
    ],
    goal:'generic presentation asset adaptation',
    releaseState:'development-confirmed',status:'running',priority:'critical',
    ownerDirective:false,reservationId:'r1',reservationRunId:'1',reservationRunAttempt:1,reservedAt:'2026-09-26T00:00:00Z',
    evidence:['presentation-quality-pipeline:v1','presentation-pass:ASSET_ADAPTATION']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{
      id:gameId,name:'Holistic Running Preserve',productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',robloxProjectPath:`roblox-games/${gameId}`
    }]},
    queue:{maxConcurrentTasks:256,tasks:[running]},
    repoRoot:root,
    maxConcurrentTasks:10,
    queueMaxConcurrentTasks:256,
    planningBacklogTarget:10,
    planningBacklogMinimum:0
  });

  assert.equal(result.holisticPriorityDeferralCount,0);
  const preserved=result.queue.tasks.find(row=>row.id===running.id);
  assert.equal(preserved.status,'running');
  assert.equal(preserved.priority,'critical');
  assert.ok(!(preserved.evidence||[]).includes('deferred-behind:EXISTING_GAME_HOLISTIC_BACKFILL'));
});

test('existing games receive holistic backfill on all five quality pillars without grandfather exemption',()=>{
  const root=tempRepo();
  const gameId='existing-holistic';
  const source=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(source,'client'),{recursive:true});
  fs.mkdirSync(path.join(source,'server'),{recursive:true});
  fs.mkdirSync(path.join(source,'shared'),{recursive:true});
  fs.writeFileSync(path.join(source,'client','Visual.client.luau'),'local camera = workspace.CurrentCamera\n','utf8');
  fs.writeFileSync(path.join(source,'client','Input.client.luau'),'local input = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Combat.server.luau'),'local combat = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Progression.server.luau'),'local progression = {}\n','utf8');
  fs.writeFileSync(path.join(source,'shared','Save.luau'),'local save = {}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'탐험과 전투 선택을 연결하는 재미',progressionDirection:'장비와 새 지역 해금으로 선택을 확장한다.'});
  const project={
    gameId,name:'Existing Holistic',engine:'roblox',releaseState:'development-confirmed',
    projectPath:`roblox-games/${gameId}`,existing:true,lifecycleState:'ACTIVE'
  };
  const tasks=findStudioContinuousImprovementTasks(project,root,{tasks:[]});
  assert.equal(tasks.length,5);
  assert.ok(tasks.every(row=>(row.evidence||[]).includes('existing-holistic-backfill:v1')));
  assert.ok(tasks.every(row=>(row.evidence||[]).includes('existing-game-grandfather-exemption:NO')));
  assert.ok(tasks.every(row=>row.studioQualityEvolution.existingHolisticBackfillRequired===true));
  assert.deepEqual(new Set(tasks.map(row=>row.studioQualityEvolution.existingHolisticBackfillFocus)),new Set(['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY']));
  assert.ok(tasks.every(row=>/기존 게임 품질 백필 세대/.test(row.goal)));

  const verified=tasks.map(row=>({...row,status:'verified'}));
  for(const focus of ['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY']){
    const next=findStudioContinuousImprovementTask(project,root,{tasks:verified},focus);
    assert.ok(next);
    assert.equal(next.studioQualityEvolution.existingHolisticBackfillRequired,false);
    assert.equal(next.studioQualityEvolution.existingHolisticBaselineVerified,true);
    assert.deepEqual(next.studioQualityEvolution.existingHolisticBackfillMissingFocuses,[]);
    assert.ok(!(next.evidence||[]).includes('existing-holistic-backfill:v1'));
    assert.ok((next.evidence||[]).includes('EXISTING_GAME_HOLISTIC_BASELINE_VERIFIED'));
  }
});

test('studio evolution emits all five quality pillars for one game',()=>{
  const root=tempRepo();
  const gameId='parallel-studio';
  const source=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(source,'client'),{recursive:true});
  fs.mkdirSync(path.join(source,'server'),{recursive:true});
  fs.mkdirSync(path.join(source,'shared'),{recursive:true});
  fs.writeFileSync(path.join(source,'client','Visual.client.luau'),'local camera = workspace.CurrentCamera\n','utf8');
  fs.writeFileSync(path.join(source,'client','Input.client.luau'),'local input = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Combat.server.luau'),'local combat = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Progression.server.luau'),'local progression = {}\n','utf8');
  fs.writeFileSync(path.join(source,'shared','Save.luau'),'local save = {}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 웨이브를 읽고 전투 행동을 선택해 방어 상태를 바꾸는 재미',progressionDirection:'웨이브 보상으로 다음 방어 선택과 해금을 확장한다.'});
  const project={gameId,name:'Parallel Studio',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const tasks=findStudioContinuousImprovementTasks(project,root,{tasks:[]});
  assert.equal(tasks.length,5);
  assert.deepEqual(new Set(tasks.map(row=>row.studioQualityEvolution.focusPillar)),new Set(['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY']));
  assert.ok(tasks.every(row=>row.responsibleFiles.length===5));
  assert.equal(new Set(tasks.map(row=>row.buildUpDirectiveId)).size,1);
  assert.equal(new Set(tasks.map(row=>row.buildUpDirective?.directiveFingerprint)).size,1);
  assert.equal(new Set(tasks.map(row=>JSON.stringify(row.buildUpDirective))).size,1);
  assert.ok(tasks.every(row=>(row.evidence||[]).includes('build-up-shared-generation-exact-object:YES')));
  for(const row of tasks){
    assert.match(row.goal,/APPROVED_DESIGN=/,row.studioQualityEvolution.focusPillar);
    assert.match(row.goal,/적 웨이브를 읽고 전투 행동을 선택해 방어 상태를 바꾸는 재미/,row.studioQualityEvolution.focusPillar);
    assert.match(row.goal,/웨이브 보상으로 다음 방어 선택과 해금을 확장한다/,row.studioQualityEvolution.focusPillar);
  }

  const core=tasks.find(row=>row.studioQualityEvolution.focusPillar==='CORE_FUN');
  const progression=tasks.find(row=>row.studioQualityEvolution.focusPillar==='PROGRESSION');
  assert.equal(core.studioQualityEvolution.designGrounded,true);
  assert.equal(core.studioQualityEvolution.designVerified,true);
  assert.equal(core.studioQualityEvolution.strictDesignScore,90);
  assert.equal(progression.studioQualityEvolution.designGrounded,true);
  assert.ok(core.studioQualityEvolution.designSource.endsWith('/design-revised.json'));
  assert.match(core.goal,/적 웨이브를 읽고 전투 행동을 선택/);
  assert.match(progression.goal,/웨이브 보상으로 다음 방어 선택과 해금을 확장/);
  assert.ok(core.evidence.some(value=>value.startsWith('studio-quality-design-source:')));
  assert.equal(core.studioQualityEvolution.requiredConnectedImprovements.max,null);
  assert.ok(core.assetRequirements.length>=3);
  assert.ok(core.assetRequirements.every(row=>row.resolution==='LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME'));
  assert.ok(core.assetRequirements.every(row=>row.assetIdPinned===false&&row.gameplayAuthority===false));
  const queuedCore=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[core]}).tasks[0];
  assert.equal(queuedCore.assetRequirements.length,core.assetRequirements.length);
  assert.deepEqual(
    queuedCore.assetRequirements.map(row=>[row.family,row.subfamily,row.resolution]),
    core.assetRequirements.map(row=>[row.family,row.subfamily,row.resolution])
  );
  assert.ok(queuedCore.assetRequirements.every(row=>row.assetIdPinned===false&&row.gameplayAuthority===false));
  assert.ok(core.evidence.includes('flow-asset-requirements:v1'));
  assert.equal(core.studioQualityEvolution.flowAssetRequirementCount,core.assetRequirements.length);
  assert.equal(core.studioQualityEvolution.flowAssetResolutionMode,'LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME');
  assert.match(core.goal,/FLOW_ASSET_REQUIREMENTS=/);
  assert.match(core.goal,/특정 내부 자산 ID를 고정하지 말고/);
});


test('BUILD_UP depth advances only when the entire shared directive generation verifies',()=>{
  const root=tempRepo();
  const gameId='shared-directive-outcome';
  const source=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(source,'client'),{recursive:true});
  fs.mkdirSync(path.join(source,'server'),{recursive:true});
  fs.mkdirSync(path.join(source,'shared'),{recursive:true});
  fs.writeFileSync(path.join(source,'client','Visual.client.luau'),'local camera = workspace.CurrentCamera\n','utf8');
  fs.writeFileSync(path.join(source,'client','Input.client.luau'),'local input = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Combat.server.luau'),'local combat = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Progression.server.luau'),'local progression = {}\n','utf8');
  fs.writeFileSync(path.join(source,'shared','Save.luau'),'local save = {}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 역할을 읽고 전투 선택을 바꾸는 재미',progressionDirection:'보상으로 다음 전투 선택과 해금을 확장한다.'});
  const project={gameId,name:'Shared Directive Outcome',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const first=findStudioContinuousImprovementTasks(project,root,{tasks:[]});
  assert.equal(first.length,5);
  assert.equal(new Set(first.map(row=>row.buildUpDirectiveId)).size,1);
  fs.writeFileSync(path.join(source,'server','Combat.server.luau'),'local combat = { improved = true }\n','utf8');

  const mixed=first.map((row,index)=>({...row,status:index===0?'failed':'verified'}));
  const afterMixed=findStudioContinuousImprovementTasks(project,root,{tasks:mixed});
  assert.equal(afterMixed.length,5);
  assert.equal(afterMixed[0].buildUpDirective.developmentDepth,1);
  assert.equal(afterMixed[0].buildUpDirective.escalationMode,'DEEPER_CAUSAL_REPAIR');
  assert.equal(afterMixed[0].buildUpDirective.nextActionDecision.action,'CAUSAL_REPAIR');
  assert.equal(afterMixed[0].studioQualityEvolution.phase,'REPAIR');
  assert.equal(afterMixed[0].priority,'critical');
  assert.match(afterMixed[0].goal,/\[BUILD_UP_NEXT_ACTION=CAUSAL_REPAIR\]/);
  assert.ok(afterMixed.every(row=>row.evidence.includes('build-up-next-action-controller:APPLIED')));
  assert.equal(new Set(afterMixed.map(row=>row.buildUpDirectiveId)).size,1);

  const verified=first.map(row=>({...row,status:'verified'}));
  const pendingFocus=first[0].studioQualityEvolution.focusPillar;
  const pendingSingle=findStudioContinuousImprovementTask(project,root,{tasks:verified},pendingFocus);
  assert.ok(pendingSingle);
  assert.equal(pendingSingle.buildUpDirective.developmentDepth,1);
  assert.equal(pendingSingle.buildUpDirective.escalationMode,'VERIFIED_SOURCE_DELTA_AWAITING_EFFECT');
  assert.equal(pendingSingle.buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'PARTIAL_EFFECT');
  assert.equal(pendingSingle.buildUpDirective.nextActionDecision.action,'CONTINUE_BUILD_UP_CURRENT_SYSTEM');

  const unknownProject={...project,queueRuntimeObserved:true,queueRuntimePassed:false};
  const unknownSingle=findStudioContinuousImprovementTask(unknownProject,root,{tasks:verified},pendingFocus);
  assert.ok(unknownSingle);
  assert.equal(unknownSingle.buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'PARTIAL_EFFECT');

  const cancelledHistory=first.map(row=>({...row,status:'cancelled'}));
  const runtimeObservationCandidate=findStudioContinuousImprovementTask(project,root,{tasks:cancelledHistory},pendingFocus);
  assert.ok(runtimeObservationCandidate);
  assert.equal(runtimeObservationCandidate.buildUpDirective.nextActionDecision.action,'REQUEST_REQUIRED_RUNTIME_OBSERVATION');
  const effectPending=findStudioContinuousImprovementTasks(project,root,{tasks:cancelledHistory});
  assert.equal(effectPending.length,0);

  // 다른 플랫폼의 성공/실패로 로블록스 구현 효과를 승격하거나 회귀 판정하지 않는다.
  for(const passed of [true,false]){
    const crossPlatform=findStudioContinuousImprovementTask({
      ...project,queueRuntimeEvidencePlatform:'UNITY',queueRuntimeObserved:true,
      queueRuntimePassed:passed,queueRuntimeFailureStage:passed?'':'UNITY_RUNTIME',
      queueRuntimeFailureSignature:passed?'':'unity-only-failure'
    },root,{tasks:verified},pendingFocus);
    assert.equal(crossPlatform.buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'PARTIAL_EFFECT');
    assert.equal(crossPlatform.buildUpDirective.developmentDepth,1);
    assert.equal(crossPlatform.buildUpDirective.playtestRuntimeFindings.runtimeObserved,false);
  }
  const ownRuntime=findStudioContinuousImprovementTask({
    ...project,queueRuntimeEvidencePlatform:'UNITY',queueRuntimeObserved:true,queueRuntimePassed:false,
    queueRobloxRuntimeObserved:true,queueRobloxRuntimePassed:true
  },root,{tasks:verified},pendingFocus);
  assert.equal(ownRuntime.buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'EFFECT_CONFIRMED');

  const latestFailure=findStudioContinuousImprovementTask({
    ...project,queueRuntimeEvidencePlatform:'ROBLOX',queueRuntimeObserved:true,queueRuntimePassed:false,
    queueRuntimeFailureSignature:'current-failure',queueRobloxRuntimeObserved:true,queueRobloxRuntimePassed:true
  },root,{tasks:verified},pendingFocus);
  assert.equal(latestFailure.buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'REGRESSION');

  const projectWithConfirmedEffect={...project,queueRuntimeObserved:true,queueRuntimePassed:true};
  const afterVerified=findStudioContinuousImprovementTasks(projectWithConfirmedEffect,root,{tasks:verified});
  assert.equal(afterVerified.length,5);
  assert.equal(afterVerified[0].buildUpDirective.developmentDepth,2);
  assert.equal(afterVerified[0].buildUpDirective.escalationMode,'ESCALATE_AFTER_VERIFIED_GAME_SOURCE_DELTA');
  assert.equal(afterVerified[0].buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'EFFECT_CONFIRMED');
  assert.equal(afterVerified[0].buildUpDirective.nextActionDecision.action,'MOVE_TO_NEXT_HIGHER_VALUE_GAP');
  assert.ok(afterVerified.every(row=>row.evidence.includes('build-up-next-action-controller:APPLIED')));
  assert.equal(new Set(afterVerified.map(row=>JSON.stringify(row.buildUpDirective))).size,1);
});

test('BUILD_UP next action controller preserves parallel-safe non-build-up work while waiting for runtime evidence',()=>{
  const directive={
    directiveId:'demo-g2',gameId:'demo',primaryFocus:'CORE_FUN',
    nextActionDecision:{action:'MAINTAIN_VERIFIED_BASELINE_WHILE_WAITING_FOR_REQUIRED_EXTERNAL_EVIDENCE',reason:'external runtime evidence pending'}
  };
  const buildUp={
    id:'demo-build-up',gameId:'demo',status:'queued',goal:'source change',
    buildUpDirective:directive,
    studioQualityEvolution:{focusPillar:'CORE_FUN',phase:'BUILD_UP'},
    evidence:['studio-quality-loop:v1']
  };
  const diagnostic={id:'demo-diagnostic',gameId:'demo',status:'queued',goal:'independent diagnostic',evidence:['diagnostic:STATIC_ONLY']};
  const controlled=applyBuildUpNextActionController([buildUp,diagnostic]);
  assert.deepEqual(controlled.map(row=>row.id),['demo-diagnostic']);
});

test('studio source discovery has no artificial 30-file ceiling',()=>{
  const root=tempRepo();
  const gameId='studio-wide-source-scan';
  const source=path.join(root,'roblox-games',gameId);
  const targetDir=path.join(source,'a-target');
  fs.mkdirSync(targetDir,{recursive:true});
  fs.writeFileSync(path.join(targetDir,'PlayerController.luau'),'local player = {}\n','utf8');
  for(let i=0;i<40;i++){
    const dir=path.join(source,`z-${String(i).padStart(2,'0')}`);
    fs.mkdirSync(dir,{recursive:true});
    fs.writeFileSync(path.join(dir,'misc.luau'),'local misc = {}\n','utf8');
  }
  writeStudioDesign(root,gameId);
  const project={gameId,name:'Studio Wide Source Scan',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(task);
  assert.ok(task.responsibleFiles.includes(`roblox-games/${gameId}/a-target/PlayerController.luau`));
});

test('failed studio pillar creates a repair generation without globally blocking the game',()=>{
  const root=tempRepo();
  const gameId='repair-parallel';
  const source=path.join(root,'web-games',gameId);
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'index.html'),'<!doctype html><canvas id="game"></canvas>','utf8');
  writeStudioDesign(root,gameId);
  const project={gameId,name:'Repair Parallel',engine:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const first=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  const next=findStudioContinuousImprovementTask(project,root,{tasks:[{...first,status:'failed',blocker:'test-failure'}]},'CORE_FUN');
  assert.ok(next);
  assert.match(next.id,/-v2$/);
  assert.equal(next.studioQualityEvolution.phase,'REPAIR');
});


test('missing design suppresses generic CORE_FUN and PROGRESSION guesses while safe lanes remain eligible',()=>{
  const root=tempRepo();
  const gameId='missing-design-game';
  const source=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(source,'client'),{recursive:true});
  fs.mkdirSync(path.join(source,'server'),{recursive:true});
  fs.writeFileSync(path.join(source,'client','Visual.client.luau'),'local visual = {}\n','utf8');
  fs.writeFileSync(path.join(source,'client','Input.client.luau'),'local input = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Game.server.luau'),'local game = {}\n','utf8');
  const project={gameId,name:'Missing Design',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  assert.equal(findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN'),null);
  assert.equal(findStudioContinuousImprovementTask(project,root,{tasks:[]},'PROGRESSION'),null);
  const tasks=findStudioContinuousImprovementTasks(project,root,{tasks:[]});
  assert.deepEqual(new Set(tasks.map(row=>row.studioQualityEvolution.focusPillar)),new Set(['PRESENTATION','USABILITY','STABILITY']));
  assert.ok(tasks.every(row=>row.studioQualityEvolution.designContextAvailable===false));
});


test('usable but unverified design cannot authorize CORE_FUN or PROGRESSION evolution',()=>{
  // Bind real current policy for the implementation evaluator; do not bypass its fail-closed guard.
  const priorPolicy=process.env.COMPANY_VERIFIED_POLICY_PATH;
  process.env.COMPANY_VERIFIED_POLICY_PATH=path.resolve('company-learning/platform-release-roadmap.json');
  try{
  const root=tempRepo();
  const gameId='unverified-design-game';
  const source=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(source,'server'),{recursive:true});
  fs.mkdirSync(path.join(source,'client'),{recursive:true});
  fs.writeFileSync(path.join(source,'server','Combat.server.luau'),'local combat = {}\n','utf8');
  fs.writeFileSync(path.join(source,'client','Visual.client.luau'),'local visual = {}\n','utf8');
  const dir=path.join(root,'design',gameId,'2026-09-25');
  fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'design-revised.json'),JSON.stringify({
    gameId,content:{identity:'구체적인 설계 후보 정체성',coreFun:'실제 전투 선택이 상태를 바꾸는 재미',coreLoop:['위협 읽기','전투 행동','결과로 다음 선택'],signatureSystems:[],progressionDirection:'성장'}
  },null,2),'utf8');
  fs.writeFileSync(path.join(dir,'cycle-status.json'),JSON.stringify({gameId,baselineGate:{state:'DESIGN_BASELINE_READY',ready:true}},null,2),'utf8');
  fs.writeFileSync(path.join(dir,'strict-design-review.json'),JSON.stringify({gameId,verdict:'REVISE',totalScore:91,hardFailures:['CORE_FUN_WEAK'],reviewedAt:'2026-09-25T00:00:00Z'},null,2),'utf8');
  const project={gameId,name:'Unverified Design',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  assert.equal(findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN'),null);
  assert.equal(findStudioContinuousImprovementTask(project,root,{tasks:[]},'PROGRESSION'),null);
  assert.ok(findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION'));
  }finally{
    if(priorPolicy===undefined)delete process.env.COMPANY_VERIFIED_POLICY_PATH;
    else process.env.COMPANY_VERIFIED_POLICY_PATH=priorPolicy;
  }
});


test('Roblox public-only real-server observation does not stop independent Studio development work',()=>{
  const root=tempRepo();
  const gameId='roblox-public-server-observation';
  fs.mkdirSync(path.join(root,'roblox-games',gameId),{recursive:true});
  fs.writeFileSync(path.join(root,'roblox-games',gameId,'Game.server.luau'),'print("runtime")\n','utf8');
  writeStudioDesign(root,gameId);
  const project={
    gameId,
    name:'Roblox Public Server Observation',
    engine:'roblox',
    target:'roblox',
    releaseState:'development-confirmed',
    projectPath:`roblox-games/${gameId}`,
    queueRobloxPublicReleaseRuntimeObservationPending:true,
    queueRobloxPublicReleaseFailureSignature:'ROBLOX_PUBLIC_RELEASE_AWAITING_REAL_SERVER_BOOT',
    queueRobloxFailureStage:'',
    queueRobloxFailureSignature:'',
    queueRoutingBlockers:[]
  };
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
  assert.ok(task);
  assert.equal(task.gameId,gameId);
  assert.ok(task.evidence.includes('studio-quality-loop:v1'));
  assert.doesNotMatch(task.goal,/repair.*server boot|real.server.*source.code defect/i);
});

test('Roblox queue projection uses Roblox design genre instead of generic catalog or Web genre',()=>{
  const root=tempRepo();
  const gameId='roblox-genre-source';
  fs.mkdirSync(path.join(root,'roblox-games',gameId),{recursive:true});
  writeStudioDesign(root,gameId,{
    failureRetryRisk:{failureStates:['defeat','timeout'],retryFlow:'restart the current session with preserved progression',riskPressure:'enemy pressure rises by wave',recoveryRules:'persistent unlocks remain'},
    multiplayerMode:'SINGLE',
    technicalAssumptions:['server authoritative state remains separate from presentation','save schema meaning remains stable across native implementations'],
    robloxBuildProfile:{
      version:2,targetPlatform:'ROBLOX',taxonomy:'DIRECT_NATIVE_DESIGN_PROFILE',
      declaredGameCategory:'PUZZLE',genre:'Strategy',subgenre:'Tower Defense',playMode:'SINGLE',
      multiplayerRequired:false,coopImplementationRequired:false,competitiveImplementationRequired:false,
      networkingRequired:false,multiplayerQaRequired:false,minimumParticipantsForRequiredQa:1,
      displayLabelKo:'전략 · 타워 디펜스'
    },
    platformProfiles:{
      ROBLOX:{
        platform:'ROBLOX',inputModel:'Roblox mobile touch keyboard and gamepad controls',sessionModel:'short Roblox defense sessions with rapid restart',multiplayerRuntime:'server authoritative Roblox state even in solo sessions',performanceBudget:'bounded Roblox mobile enemy and effect budget',uiUx:'Roblox touch safe defense HUD and placement controls',saveAndNetwork:'DataStore backed progression with server validation',platformContentAdaptation:'Roblox tower defense placement lanes and avatar scale',internalReleaseTarget:'Private Roblox owner playtest experience',validationEvidence:'exact Roblox source artifact runtime QA and regression evidence'
      },
      UNITY:{
        platform:'UNITY',inputModel:'Unity mobile touch and gamepad controls',sessionModel:'mobile app defense sessions with suspend resume',multiplayerRuntime:'local authoritative solo runtime for the initial mobile build',performanceBudget:'Android thermal memory and GPU budget',uiUx:'Unity safe area defense HUD and touch placement',saveAndNetwork:'versioned local save with validated migration',platformContentAdaptation:'Unity mobile scene and prefab tower defense adaptation',internalReleaseTarget:'Internal Android test build',validationEvidence:'installed Android runtime QA and regression evidence'
      }
    }
  });
  const projects=collectProjects(
    {projects:[]},
    {games:[{
      id:gameId,name:'Roblox Genre Source',productionClass:'DEVELOPMENT_CONFIRMED',
      lifecycleState:'ACTIVE',genre:['Puzzle'],gameCategory:'PUZZLE',
      robloxProjectPath:`roblox-games/${gameId}`
    }]},
    root,
    {items:[{
      gameId,gameName:'Roblox Genre Source',status:'ACTIVE',
      selectedPlatform:'ROBLOX',robloxProjectPath:`roblox-games/${gameId}`
    }]}
  );
  const project=projects.find(row=>row.gameId===gameId&&row.engine==='roblox');
  assert.ok(project);
  assert.equal(project.genre,'Strategy');
  assert.equal(project.subgenre,'Tower Defense');
  assert.equal(project.playMode,'SINGLE');
  assert.match(project.robloxDesignProfileSource,/design\/roblox-genre-source\/2026-09-25\/design-revised\.json$/);
});


test('backlog gate binds queued existing game work to platform-lane-specific BUILD_UP directives',()=>{
  const root=tempRepo();
  const gameId='backlog-build-up';
  fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
  fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify({
    developmentLifecycleMachine:{focusedDevelopmentCaretakers:{enabled:true,targetFocusedGames:3,maxFocusedGames:3,
      ownerFocusedGameIds:[gameId,'focus-two','focus-three'],completionPursuit:{enabled:true}}}
  }));
  for(const [dir,file,body] of [
    [`roblox-games/${gameId}/client`,'Visual.client.luau','local camera = workspace.CurrentCamera\n'],
    [`roblox-games/${gameId}/server`,'Combat.server.luau','local Combat = {}\nfunction Combat.resolveAttack(player, enemy) return player ~= nil and enemy ~= nil end\nreturn Combat\n'],
    [`roblox-games/${gameId}/shared`,'Save.luau','local save = {}\n'],
    [`unity-games/${gameId}/Assets/Scripts`,'RuntimeBootstrap.cs','public class RuntimeBootstrap {}\n']
  ]){
    const folder=path.join(root,dir);
    fs.mkdirSync(folder,{recursive:true});
    fs.writeFileSync(path.join(folder,file),body,'utf8');
  }
  writeStudioDesign(root,gameId);
  const queued=[
    {
      id:`${gameId}-roblox-existing-v1`,gameId,target:'roblox',department:'development',type:'implementation',
      sourceRoot:`roblox-games/${gameId}`,responsibleFiles:[`roblox-games/${gameId}/server/Combat.server.luau`],
      goal:'existing Roblox implementation work',releaseState:'development-confirmed',status:'queued'
    },
    {
      id:`${gameId}-unity-existing-v1`,gameId,target:'unity',department:'development',type:'implementation',
      sourceRoot:`unity-games/${gameId}`,responsibleFiles:[`unity-games/${gameId}/Assets/Scripts/RuntimeBootstrap.cs`],
      goal:'existing Unity implementation work',releaseState:'development-confirmed',status:'queued'
    }
  ];
  const result=planVibe2AutonomousTasks({
    status:{projects:[
      {gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80},
      {gameId,ownerDecision:'PASS',target:'unity',projectPath:`unity-games/${gameId}`,progress:80}
    ]},
    catalog:{games:[{id:gameId,name:'Backlog Build Up',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:queued},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.buildUpDirectiveBackfillCount,2);
  const rows=result.queue.tasks.filter(row=>row.gameId===gameId);
  assert.equal(rows.length,2);
  assert.equal(new Set(rows.map(row=>row.buildUpDirectiveId)).size,2);
  assert.equal(rows[0].buildUpGeneration,1);
  assert.equal(rows[1].buildUpGeneration,1);
  assert.notDeepEqual(rows[0].buildUpDirective,rows[1].buildUpDirective);
  assert.deepEqual(new Set(rows.map(row=>row.buildUpDirective.platform)),new Set(['ROBLOX','UNITY']));
  assert.deepEqual(new Set(rows.map(row=>row.buildUpDirective.sourceRoot)),new Set([`roblox-games/${gameId}`,`unity-games/${gameId}`]));
  assert.ok(rows.every(row=>row.goal.includes('[GAME_SPECIFIC_BUILD_UP_DIRECTIVE]')));
  assert.ok(rows.every(row=>row.buildUpDirective.version===2));
  assert.ok(rows.every(row=>row.buildUpStatus==='DIRECTIVE_BOUND'));
  assert.ok(rows.every(row=>row.developmentDepth===1));
  assert.ok(rows.every(row=>row.escalationStage==='FOUNDATION_COMPLETENESS'));
  assert.ok(rows.every(row=>(row.evidence||[]).includes('build-up-directive-backfill:queued-existing-work')));
  assert.ok(rows.every(row=>(row.evidence||[]).includes('build-up-pre-reserve-binding:CHECKED')));
  assert.ok(rows.every(row=>(row.evidence||[]).includes('game-specific-build-up-directive:v2')));
  assert.ok(rows[0].buildUpDirective.responsibleSystemsAndFiles.sourceAnchors.some(row=>row.symbol==='Combat.resolveAttack'));
  assert.equal(rows[0].focusedCaretaker,true);
  assert.equal(rows[0].priority,'critical');
  assert.equal(rows[0].focusCompletionContract.enabled,true);
  assert.match(rows[0].goal,/runtimeVisualReview/);
  assert.equal((rows[0].goal.match(/\[FOCUSED_BUILD_COMPLETION\]/g)||[]).length,1);
  assert.equal(rows[1].focusCompletionContract,null);
  assert.doesNotMatch(rows[1].goal,/\[FOCUSED_BUILD_COMPLETION\]/);
  assert.match(rows[0].goal,/\[DESIGN_IMPLEMENTATION_FLOW\]/);
  assert.doesNotMatch(rows[1].goal,/\[DESIGN_IMPLEMENTATION_FLOW\]/);

});


test('queue normalization preserves BUILD_UP directive payload and aliases for workers',()=>{
  const directive={
    directiveId:'build-up-demo-g1',
    gameId:'demo',
    generation:1,
    thisLoopPrimaryGoal:'실제 전투 피드백을 강화한다',
    sourceTreeFingerprint:'sha256:demo',
    developmentDepth:1,
    escalationStage:'FOUNDATION_COMPLETENESS',
    previousVersionDelta:{previousGoal:'이전 전투 피드백 개선'},
    nextActionDecision:{action:'CONTINUE_BUILD_UP_CURRENT_SYSTEM',reason:'same system needs another verified effect pass'},
    allDomainImplementationDirectives:[{domain:'CORE_FUN',instruction:'전투 선택 결과를 실제 상태 변화로 연결'}]
  };
  const normalized=createVibeContinuousQueue({maxConcurrentTasks:20,tasks:[{
    id:'demo-build-up',gameId:'demo',target:'roblox',department:'development',type:'implementation',
    sourceRoot:'roblox-games/demo',responsibleFiles:['roblox-games/demo/server/Combat.server.luau'],
    goal:'build up',status:'queued',buildUpDirective:directive,buildUpDirectiveId:directive.directiveId,
    buildUpGeneration:1,buildUpGoal:directive.thisLoopPrimaryGoal,buildUpSourceTree:directive.sourceTreeFingerprint,
    buildUpStatus:'DIRECTIVE_BOUND',previousGoal:'이전 전투 피드백 개선',lastAchievedGoal:'이전 전투 피드백 개선',
    developmentDepth:1,escalationStage:'FOUNDATION_COMPLETENESS',
    buildUpNextAction:'CONTINUE_BUILD_UP_CURRENT_SYSTEM',buildUpNextActionReason:'same system needs another verified effect pass',
    nextEscalationRequired:true
  }]});
  const task=normalized.tasks[0];
  assert.deepEqual(task.buildUpDirective,directive);
  assert.equal(task.buildUpDirectiveId,directive.directiveId);
  assert.equal(task.buildUpGeneration,1);
  assert.equal(task.buildUpGoal,directive.thisLoopPrimaryGoal);
  assert.equal(task.buildUpSourceTree,directive.sourceTreeFingerprint);
  assert.equal(task.buildUpStatus,'DIRECTIVE_BOUND');
  assert.equal(task.previousGoal,'이전 전투 피드백 개선');
  assert.equal(task.lastAchievedGoal,'이전 전투 피드백 개선');
  assert.equal(task.developmentDepth,1);
  assert.equal(task.escalationStage,'FOUNDATION_COMPLETENESS');
  assert.equal(task.buildUpNextAction,'CONTINUE_BUILD_UP_CURRENT_SYSTEM');
  assert.equal(task.buildUpNextActionReason,'same system needs another verified effect pass');
  assert.equal(task.nextEscalationRequired,true);
});

test('queued game work without verified design stays DESIGN_PENDING and cannot claim BUILD_UP',()=>{
  const root=tempRepo();
  const gameId='pending-design-build-up';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  const queued={
    id:`${gameId}-queued-v1`,gameId,target:'roblox',department:'development',type:'implementation',
    sourceRoot:`roblox-games/${gameId}`,responsibleFiles:[`roblox-games/${gameId}/server/Combat.server.luau`],
    goal:'existing queued work',releaseState:'development-confirmed',status:'queued'
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:'Pending Design Build Up',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[queued]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.buildUpDirectiveBackfillCount,0);
  const row=result.queue.tasks[0];
  assert.equal(row.buildUpDirectiveId,null);
  assert.equal(row.buildUpStatus,'DESIGN_PENDING');
  assert.ok(row.evidence.includes('build-up-directive:DESIGN_PENDING'));
  assert.ok(row.evidence.includes('build-up-pre-reserve-binding:CHECKED'));
  assert.ok(row.evidence.includes('build-up-directive-freshness:DESIGN_PENDING'));
});


test('queued legacy BUILD_UP directive is migrated in place to autonomous content expansion before reserve',()=>{
  const root=tempRepo();
  const gameId='legacy-autonomous-expansion-backfill';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
  const project={gameId,name:'Legacy Expansion Backfill',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const generated=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(generated?.buildUpDirective?.autonomousContentExpansion);
  const legacyDirective={...generated.buildUpDirective};
  delete legacyDirective.autonomousContentExpansion;
  const legacy={
    ...generated,
    id:`${gameId}-legacy-g1`,
    status:'queued',
    goal:'legacy queued goal\n\n[GAME_SPECIFIC_BUILD_UP_DIRECTIVE]\nlegacy contract prompt',
    buildUpDirective:legacyDirective,
    buildUpDirectiveId:legacyDirective.directiveId,
    buildUpGeneration:legacyDirective.generation,
    evidence:(generated.evidence||[]).filter(value=>!String(value).startsWith('autonomous-content-expansion-'))
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[legacy]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.buildUpDirectiveBackfillCount,1);
  const migrated=result.queue.tasks.find(row=>row.id===legacy.id);
  assert.ok(migrated);
  assert.equal(migrated.status,'queued');
  assert.equal(migrated.buildUpGeneration,legacy.buildUpGeneration);
  assert.notEqual(migrated.buildUpDirectiveId,legacy.buildUpDirectiveId);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.version,2);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.executionBoundary,'EXISTING_BUILD_UP_ONLY');
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.autonomousDecisionOwner,'VIBE');
  assert.deepEqual([...migrated.buildUpDirective.autonomousContentExpansion.platformScope],['WEB','ROBLOX','UNITY']);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.antiCloneContract.nameColorOrStatOnlyCloneForbidden,true);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.continuityAndCausality.required,true);
  assert.ok(migrated.evidence.includes('build-up-directive-contract-migration:AUTONOMOUS_CONTENT_EXPANSION_V2'));
  assert.ok(migrated.evidence.includes('build-up-directive-contract-migration-generation:PRESERVED'));
  assert.ok(migrated.evidence.includes('build-up-directive-freshness:MIGRATED_LEGACY_DIRECTIVE_TO_AUTONOMOUS_CONTENT_EXPANSION_SAME_GENERATION'));
  assert.equal((migrated.goal.match(/\[GAME_SPECIFIC_BUILD_UP_DIRECTIVE\]/g)||[]).length,1);
});


test('queued autonomous expansion v1 without breadth ledger upgrades to v2 without consuming a new generation',()=>{
  const root=tempRepo();
  const gameId='autonomous-expansion-v1-ledger-backfill';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
  const project={gameId,name:'Expansion V1 Ledger Backfill',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const generated=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.equal(generated.buildUpDirective.autonomousContentExpansion.version,2);
  const oldExpansion={...generated.buildUpDirective.autonomousContentExpansion,version:1};
  delete oldExpansion.themeCoverageLedger;
  const v1Directive={...generated.buildUpDirective,autonomousContentExpansion:oldExpansion};
  const queued={
    ...generated,
    id:`${gameId}-queued-v1-contract`,
    status:'queued',
    buildUpDirective:v1Directive,
    buildUpDirectiveId:v1Directive.directiveId,
    buildUpGeneration:v1Directive.generation,
    evidence:(generated.evidence||[]).filter(value=>!String(value).startsWith('autonomous-content-expansion-'))
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[queued]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.buildUpDirectiveBackfillCount,1);
  const migrated=result.queue.tasks.find(row=>row.id===queued.id);
  assert.equal(migrated.buildUpGeneration,queued.buildUpGeneration);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.version,2);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.themeCoverageLedger.version,1);
  assert.equal(migrated.buildUpDirective.autonomousContentExpansion.themeCoverageLedger.totalThemes,7);
  assert.ok(migrated.buildUpDirective.autonomousContentExpansion.themeCoverageLedger.requiredThemes.length>=7);
  assert.ok(migrated.evidence.includes('build-up-directive-contract-migration:AUTONOMOUS_CONTENT_EXPANSION_V2'));
  assert.ok(migrated.evidence.includes('build-up-directive-contract-migration-generation:PRESERVED'));
  assert.ok(migrated.evidence.includes('build-up-directive-freshness:MIGRATED_LEGACY_DIRECTIVE_TO_AUTONOMOUS_CONTENT_EXPANSION_SAME_GENERATION'));
});

test('owner-held Unity and active general Web preserve queued BUILD_UP without unauthorized platform plans',()=>{
  const previousPolicyPath=process.env.COMPANY_VERIFIED_POLICY_PATH;
  process.env.COMPANY_VERIFIED_POLICY_PATH='company-learning/platform-release-roadmap.json';
  try{
  for(const [engine,gameId,target] of [['unity','demo','unity-android'],['web','dev-web','web']]){
    const root=tempRepo();
    const ownerPolicy={
      robloxStudioProductionFlowContract:{status:'ACTIVE_EXECUTABLE_CONTRACT',platforms:['ROBLOX','UNITY','WEB']},
      developmentAccess:{ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED',UNITY:'OWNER_HOLD',UNITY_WEB:'OWNER_HOLD',UNITY_ANDROID:'OWNER_HOLD'},
      ownerActiveDevelopmentScope20261009:{status:'ACTIVE',authority:'OWNER_DIRECTIVE_2026-10-17_ROBLOX_AND_GENERAL_WEB',activeTargets:['ROBLOX','WEB'],ownerHeldTargets:['UNITY','UNITY_WEB','UNITY_ANDROID','FORTNITE_UEFN']}
    };
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify(ownerPolicy));
    writeStudioDesign(root,gameId);
    const project={gameId,name:gameId,engine,releaseState:'development-confirmed',projectPath:`${engine}-games/${gameId}`};
    const generated=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
    assert.ok(generated?.buildUpDirective);
    assert.equal(generated.buildUpDirective.productionPlan?.platform||null,engine==='web'?'WEB':null);
    const running={...generated,id:gameId+'-running',status:'running',reservationRunId:'existing-run'};
    const queued={...generated,id:gameId+'-queued',status:'queued'};
    const result=planVibe2AutonomousTasks({
      status:{projects:[{gameId,ownerDecision:'PASS',target,projectPath:project.projectPath,progress:80}]},
      catalog:{games:[{id:gameId,name:gameId,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',...(engine==='web'?{webPath:`/${project.projectPath}/`,hasWebArchive:true,homepageWebPlayable:true}:{})}]},
      queue:{maxConcurrentTasks:20,tasks:[running,queued]},repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
    });
    const updated=result.queue.tasks.find(row=>row.id===queued.id);
    const untouched=result.queue.tasks.find(row=>row.id===running.id);
    assert.equal(updated.buildUpGeneration,queued.buildUpGeneration);
    assert.equal(updated.buildUpDirective.productionPlan?.platform||null,engine==='web'?'WEB':null);
    assert.equal(updated.status,'queued');
    assert.deepEqual(untouched.buildUpDirective,running.buildUpDirective);
  }
  }finally{
    if(previousPolicyPath===undefined)delete process.env.COMPANY_VERIFIED_POLICY_PATH;
    else process.env.COMPANY_VERIFIED_POLICY_PATH=previousPolicyPath;
  }
});

test('stale queued directive rebinds to the active shared generation before reserve',()=>{
  const root=tempRepo();
  const gameId='stale-build-up-rebind';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
  const project={gameId,name:'Stale Build Up Rebind',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const generated=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(generated?.buildUpDirective);
  const active={...generated,id:`${gameId}-active`,status:'running',reservationRunId:'run-active'};
  const staleDirective={...generated.buildUpDirective,directiveId:`${gameId}-old-directive`,generation:0};
  const stale={
    ...generated,id:`${gameId}-stale`,status:'queued',goal:'stale queued goal',
    buildUpDirective:staleDirective,buildUpDirectiveId:staleDirective.directiveId,buildUpGeneration:0
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[active,stale]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.buildUpDirectiveBackfillCount,1);
  const activeAfter=result.queue.tasks.find(row=>row.id===active.id);
  const staleAfter=result.queue.tasks.find(row=>row.id===stale.id);
  assert.equal(activeAfter.buildUpDirectiveId,active.buildUpDirectiveId);
  assert.equal(activeAfter.goal,active.goal);
  assert.equal(staleAfter.buildUpDirectiveId,active.buildUpDirectiveId);
  assert.equal(staleAfter.buildUpGeneration,active.buildUpGeneration);
  assert.ok(staleAfter.evidence.includes('build-up-directive-freshness:RECONCILED_TO_ACTIVE_GENERATION'));
});

test('current source change regenerates queued BUILD_UP while the stale prior generation is still running',()=>{
  const root=tempRepo();
  const gameId='source-changed-build-up-refresh';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  const combatFile=path.join(source,'Combat.server.luau');
  fs.writeFileSync(combatFile,'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
  const project={gameId,name:'Source Changed Build Up Refresh',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const first=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(first?.buildUpDirective);
  assert.equal(first.buildUpGeneration,1);
  const oldFingerprint=first.buildUpDirective.sourceTreeFingerprint;
  const running={...first,id:`${gameId}-running-g1`,status:'running',reservationRunId:'old-source-run'};

  fs.writeFileSync(combatFile,'function resolveAttack(enemy) return enemy ~= nil and enemy.Health > 0 end\n','utf8');
  const queued={
    ...first,
    id:`${gameId}-queued-next-cycle`,
    status:'queued',
    reservationRunId:null,
    reservationRunAttempt:0,
    reservedAt:null,
    goal:'current source post-F9 next evolution'
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[running,queued]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  const runningAfter=result.queue.tasks.find(row=>row.id===running.id);
  const queuedAfter=result.queue.tasks.find(row=>row.id===queued.id);
  assert.equal(runningAfter.buildUpGeneration,1);
  assert.equal(runningAfter.buildUpDirective.sourceTreeFingerprint,oldFingerprint);
  assert.equal(queuedAfter.buildUpGeneration,2);
  assert.notEqual(queuedAfter.buildUpDirectiveId,queued.buildUpDirectiveId);
  assert.notEqual(queuedAfter.buildUpDirective.sourceTreeFingerprint,oldFingerprint);
  assert.ok(queuedAfter.evidence.includes('build-up-directive-source-refresh:CURRENT_SOURCE_TREE'));
  assert.ok(queuedAfter.evidence.includes('build-up-directive-freshness:REGENERATED_AFTER_SOURCE_TREE_CHANGE'));
});

test('approved design revision rebinds queued Roblox BUILD_UP even when source tree is unchanged',()=>{
  const root=tempRepo(),gameId='design-revised-queued-build-up';
  try{
    const server=path.join(root,'roblox-games',gameId,'server');
    fs.mkdirSync(server,{recursive:true});
    fs.writeFileSync(path.join(server,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
    writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
    const project={gameId,name:'Design Rebind Game',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
    const first=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
    assert.ok(first?.buildUpDirective?.designFingerprint);
    const original=first.buildUpDirective;
    const running={...first,id:gameId+'-old-running',status:'running',reservationRunId:'active-run'};
    const waiting={...first,id:gameId+'-queued',status:'queued',goal:'old approved gameplay build up'};
    // Only the approved same-game design changes. There is no new code or source SHA.
    writeStudioDesign(root,gameId,{
      coreFun:'적의 전투 동작 결과가 장비 선택과 다음 지역 경로까지 실제로 연결되어 플레이어가 새로운 결정을 하도록 확장하는 전투 중심 재미'
    });
    const args={
      status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
      catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
      queue:{maxConcurrentTasks:20,tasks:[running,waiting]},
      repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
    };
    const revised=planVibe2AutonomousTasks(args);
    const live=revised.queue.tasks.find(row=>row.id===running.id);
    const queued=revised.queue.tasks.find(row=>row.id===waiting.id);
    assert.equal(live.buildUpDirective.designFingerprint,original.designFingerprint,'in-progress work must not be mutated');
    assert.equal(live.status,'running');
    assert.equal(queued.status,'queued');
    assert.equal(queued.buildUpDirective.sourceTreeFingerprint,original.sourceTreeFingerprint);
    assert.notEqual(queued.buildUpDirective.designFingerprint,original.designFingerprint);
    assert.notEqual(queued.buildUpDirectiveId,original.directiveId);
    assert.ok(queued.evidence.includes('build-up-directive-design-refresh:CURRENT_APPROVED_REVISION'));
    assert.ok(queued.evidence.includes('build-up-directive-freshness:REGENERATED_AFTER_APPROVED_DESIGN_REVISION'));
    assert.match(queued.goal,/장비 선택과 다음 지역 경로/);
    const repeated=planVibe2AutonomousTasks({...args,queue:revised.queue});
    const stable=repeated.queue.tasks.find(row=>row.id===waiting.id);
    assert.equal(stable.buildUpDirectiveId,queued.buildUpDirectiveId,'unchanged approved design must not create a third generation');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('failed and blocked resume candidates share one reconciled directive without changing task status',()=>{
  const root=tempRepo();
  const gameId='resume-build-up-siblings';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
  const base={
    gameId,target:'roblox',department:'development',type:'implementation',
    sourceRoot:`roblox-games/${gameId}`,responsibleFiles:[`roblox-games/${gameId}/server/Combat.server.luau`],
    releaseState:'development-confirmed'
  };
  const failed={...base,id:`${gameId}-failed`,goal:'resume failed implementation',status:'failed'};
  const blocked={...base,id:`${gameId}-blocked`,goal:'resume blocked implementation',status:'blocked'};
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:'Resume Build Up Siblings',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[failed,blocked]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
  });
  const rows=result.queue.tasks.filter(row=>row.gameId===gameId&&[failed.id,blocked.id].includes(row.id));
  assert.equal(rows.length,2);
  assert.equal(new Set(rows.map(row=>row.buildUpDirectiveId)).size,1);
  assert.ok(rows[0].buildUpDirectiveId);
  assert.equal(rows.find(row=>row.id===failed.id).status,'failed');
  assert.equal(rows.find(row=>row.id===blocked.id).status,'blocked');
  assert.ok(rows.every(row=>(row.evidence||[]).includes('build-up-pre-reserve-binding:CHECKED')));
});

test('queued directive older than a newer terminal generation is regenerated before reserve',()=>{
  const root=tempRepo();
  const gameId='terminal-stale-build-up';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil end\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'적 상태를 읽고 공격 타이밍을 선택하는 재미'});
  const project={gameId,name:'Terminal Stale Build Up',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const first=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.equal(first.buildUpGeneration,1);
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'function resolveAttack(enemy) return enemy ~= nil and enemy.Health > 0 end\n','utf8');
  const second=findStudioContinuousImprovementTask(
    {...project,queueRuntimeObserved:true,queueRuntimePassed:true},
    root,
    {tasks:[{...first,status:'verified'}]},
    'CORE_FUN'
  );
  assert.equal(second.buildUpGeneration,2);
  const terminal={...second,id:`${gameId}-terminal-g2`,status:'verified'};
  const stale={...first,id:`${gameId}-stale-g1`,status:'queued',goal:'historical base goal\n\n'+first.goal.split('\n\n').slice(-1)[0]};
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[terminal,stale]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:2,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.buildUpDirectiveBackfillCount,1);
  const refreshed=result.queue.tasks.find(row=>row.id===stale.id);
  assert.equal(refreshed.buildUpGeneration,3);
  assert.notEqual(refreshed.buildUpDirectiveId,stale.buildUpDirectiveId);
  assert.ok(refreshed.evidence.includes('build-up-directive-stale-refresh:queued-existing-work'));
  assert.ok(refreshed.evidence.includes('build-up-directive-freshness:REGENERATED_AFTER_NEWER_TERMINAL_GENERATION'));
  assert.equal((refreshed.goal.match(/\[GAME_SPECIFIC_BUILD_UP_DIRECTIVE\]/g)||[]).length,1);
});

test('BUILD_UP backlog synchronization never rewrites already running work',()=>{
  const root=tempRepo();
  const gameId='running-build-up';
  const source=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'Combat.server.luau'),'local combat = {}\n','utf8');
  writeStudioDesign(root,gameId);
  const running={
    id:`${gameId}-running-v1`,gameId,target:'roblox',department:'development',type:'implementation',
    sourceRoot:`roblox-games/${gameId}`,responsibleFiles:[`roblox-games/${gameId}/server/Combat.server.luau`],
    goal:'already reserved work',releaseState:'development-confirmed',status:'running',reservationRunId:'run-1'
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:'Running Build Up',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    queue:{maxConcurrentTasks:20,tasks:[running]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0
  });
  assert.equal(result.planned,false);
  assert.equal(result.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
  assert.equal(result.buildUpDirectiveBackfillCount,0);
  assert.equal(result.queue.tasks[0].buildUpDirectiveId,null);
  assert.equal(result.queue.tasks[0].buildUpDirective,null);
  assert.equal(result.queue.tasks[0].goal,'already reserved work');
});

test('Roblox product-quality failure auto-routes to canonical causal buildup before internal playtest retry',()=>{
  const root=tempRepo();
  const gameId='quality-first-roblox';
  const gameRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
  fs.mkdirSync(path.join(gameRoot,'client'),{recursive:true});
  fs.mkdirSync(path.join(gameRoot,'shared'),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server','Game.server.luau'),'local state = {}\nfunction resolvePrimaryAction(player) state.last=player end\n','utf8');
  fs.writeFileSync(path.join(gameRoot,'client','Game.client.luau'),'local input = {}\nfunction dispatchPrimaryAction() return true end\n','utf8');
  fs.writeFileSync(path.join(gameRoot,'shared','GameConfig.luau'),'return {RoundSeconds=90}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'추격 중 타이밍을 읽고 주 행동으로 상대 상태를 바꾸는 재미'});
  const source='d'.repeat(40);
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Quality First Roblox',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',robloxProjectPath:`roblox-games/${gameId}`}]},
    developmentQueue:{items:[{
      gameId,gameName:'Quality First Roblox',productionClass:'DEVELOPMENT_CONFIRMED',status:'ACTIVE',
      selectedPlatform:'ROBLOX',targetPlatform:'ROBLOX',robloxProjectPath:`roblox-games/${gameId}`,
      currentStep:'REPAIR_REQUIRED',canonicalState:'REPAIR_REQUIRED',
      robloxSourceCommit:source,robloxBuildArtifactIdentity:'sha256:'+'e'.repeat(64),
      robloxFailureStage:'VIBE_INTERNAL_PLAY',robloxFailureSignature:'ROBLOX_STUDIO_MCP_SCENARIO_CONTRACT_FAILED',
      robloxQualityBuildUpRequired:true,robloxQualityFailureClass:'PRODUCT',robloxQualityBuildUpSourceRevision:source,
      robloxQualityBuildUpEvidence:{
        sourceRevision:source,artifactIdentity:'sha256:'+'e'.repeat(64),
        authority:'roblox-official-studio-mcp-product-quality-failure',workflowRunId:123,
        qualityFailureKinds:['primary-action-effect'],failureStage:'VIBE_INTERNAL_PLAY',failureSignature:'ROBLOX_STUDIO_MCP_SCENARIO_CONTRACT_FAILED',
        repairSurfaces:['WORLD_GEOMETRY'],qualityFailureDetails:[{id:'adaptive-world-safety',repairSurface:'WORLD_GEOMETRY',priority:'CRITICAL',observed:{floorHits:0,floorSamples:9}}]
      },
      robloxInternalReleaseReady:true,
      robloxInternalReleaseEvidence:{sourceRevision:source,artifactIdentity:'sha256:'+'e'.repeat(64),versionNumber:24}
    }]},
    queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0
  });
  const gameTasks=result.tasks.filter(row=>row.gameId===gameId);
  assert.ok(gameTasks.length>0);
  assert.equal(gameTasks.some(row=>(row.evidence||[]).includes('internal-playtest-co-development:yes')),false);
  assert.ok(gameTasks.some(row=>row.studioQualityEvolution?.phase==='REPAIR'));
  assert.ok(gameTasks.some(row=>row.buildUpNextAction==='CAUSAL_REPAIR'));
  assert.ok(gameTasks.some(row=>row.goal.includes('STUDIO_OBSERVED_FAILURES:')&&row.goal.includes('floorHits')&&row.goal.includes('WORLD_GEOMETRY')));
  assert.ok(gameTasks.some(row=>row.buildUpDirective?.playtestRuntimeFindings?.studioQualityFailure?.sourceRevision===source));
  assert.ok(gameTasks.some(row=>String(row.goal||'').includes('BUILD_UP_NEXT_ACTION=CAUSAL_REPAIR')));
  assert.ok(gameTasks.some(row=>(row.evidence||[]).some(value=>String(value).includes('primary-action-effect'))||String(row.goal||'').includes('primary-action-effect')));
});

test('stale quality failure from an older Roblox source does not block the new source lane',()=>{
  const root=tempRepo();
  const gameId='quality-source-advanced';
  const gameRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server','Game.server.luau'),'function currentSourceAction() return true end\n','utf8');
  writeStudioDesign(root,gameId);
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:{games:[{id:gameId,name:'Advanced Source',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',robloxProjectPath:`roblox-games/${gameId}`}]},
    developmentQueue:{items:[{
      gameId,productionClass:'DEVELOPMENT_CONFIRMED',status:'ACTIVE',selectedPlatform:'ROBLOX',robloxProjectPath:`roblox-games/${gameId}`,
      currentStep:'INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG',canonicalState:'INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG',
      robloxSourceCommit:'f'.repeat(40),robloxBuildArtifactIdentity:'sha256:'+'1'.repeat(64),
      robloxQualityBuildUpRequired:true,robloxQualityFailureClass:'PRODUCT',robloxQualityBuildUpSourceRevision:'a'.repeat(40),
      robloxInternalReleaseReady:true,
      robloxInternalReleaseEvidence:{sourceRevision:'f'.repeat(40),artifactIdentity:'sha256:'+'1'.repeat(64),versionNumber:25}
    }]},
    queue:{maxConcurrentTasks:20,tasks:[]},repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0
  });
  const tasks=result.tasks.filter(row=>row.gameId===gameId);
  assert.ok(tasks.some(row=>(row.evidence||[]).includes('internal-playtest-co-development:yes')));
});


test('Roblox verified product-quality failure auto-routes to source buildup before another internal playtest task',()=>{
  const root=tempRepo();
  const gameId='quality-first-roblox';
  const sourceRevision='1'.repeat(40);
  const gameRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
  fs.mkdirSync(path.join(gameRoot,'client'),{recursive:true});
  fs.mkdirSync(path.join(gameRoot,'shared'),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server','Game.server.luau'),'local function resolvePrimaryAction(player) return player ~= nil end\n','utf8');
  fs.writeFileSync(path.join(gameRoot,'client','Game.client.luau'),'local function submitPrimaryAction() return true end\n','utf8');
  fs.writeFileSync(path.join(gameRoot,'shared','GameConfig.luau'),'return {RoundSeconds=120}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'추격 중 역할 선택과 주행 행동의 즉시 피드백으로 살아남는 재미'});

  const developmentQueue={items:[{
    gameId,
    gameName:'Quality First Roblox',
    status:'ACTIVE',
    selectedPlatform:'ROBLOX',
    targetPlatform:'ROBLOX',
    robloxProjectPath:`roblox-games/${gameId}`,
    currentStep:'REPAIR_REQUIRED',
    canonicalState:'REPAIR_REQUIRED',
    robloxSourceCommit:sourceRevision,
    robloxBuildArtifactIdentity:'sha256:'+'2'.repeat(64),
    robloxFailureStage:'VIBE_INTERNAL_PLAY',
    robloxFailureSignature:'ROBLOX_STUDIO_MCP_SCENARIO_CONTRACT_FAILED',
    robloxQualityBuildUpRequired:true,
    robloxQualityFailureClass:'PRODUCT',
    robloxQualityBuildUpSourceRevision:sourceRevision,
    robloxQualityBuildUpEvidence:{
      sourceRevision,
      failureStage:'VIBE_INTERNAL_PLAY',
      failureSignature:'ROBLOX_STUDIO_MCP_SCENARIO_CONTRACT_FAILED',
      qualityFailureKinds:['primary-action-effect']
    },
    robloxInternalReleaseReady:true,
    robloxInternalReleaseEvidence:{
      sourceRevision,
      artifactIdentity:'sha256:'+'2'.repeat(64),
      versionNumber:24
    },
    routingBlockers:['roblox-studio-mcp-play-repair-required']
  }]};
  const catalog={games:[{
    id:gameId,
    name:'Quality First Roblox',
    productionClass:'DEVELOPMENT_CONFIRMED',
    lifecycleState:'ACTIVE',
    robloxProjectPath:`roblox-games/${gameId}`
  }]};

  const projects=collectProjects({},catalog,root,developmentQueue);
  const project=projects.find(row=>row.gameId===gameId&&row.engine==='roblox');
  assert.ok(project);
  assert.equal(project.queueRobloxQualityBuildUpRequired,true);
  assert.deepEqual(project.queueRobloxQualityFailureKinds,['primary-action-effect']);

  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(task);
  assert.equal(task.studioQualityEvolution?.phase,'REPAIR');
  assert.equal(task.maxRetries,null);
  assert.equal(task.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');

  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog,
    developmentQueue,
    queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,
    maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,
    planningBacklogTarget:5,
    planningBacklogMinimum:0
  });
  assert.ok(result.tasks.some(row=>row.gameId===gameId&&row.studioQualityEvolution?.phase==='REPAIR'));
  assert.equal(result.tasks.some(row=>row.gameId===gameId&&(row.evidence||[]).includes('internal-playtest-co-development:yes')),false);
  const pending={...task,status:'queued',buildUpDirective:{...task.buildUpDirective,
    nextActionDecision:{action:'REQUEST_REQUIRED_RUNTIME_OBSERVATION',reason:'old unobserved state'},
    effectivenessMeasurement:{...task.buildUpDirective.effectivenessMeasurement,previousGeneration:{classification:'UNKNOWN_RUNTIME_EFFECT'}}}};
  const refreshed=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue,
    queue:{maxConcurrentTasks:20,tasks:[pending]},repoRoot:root,maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0});
  const repaired=refreshed.queue.tasks.find(row=>row.id===pending.id);
  assert.equal(repaired.buildUpDirective.directiveId,pending.buildUpDirective.directiveId);
  assert.equal(repaired.buildUpDirective.generation,pending.buildUpDirective.generation);
  assert.equal(repaired.buildUpNextAction,'CAUSAL_REPAIR');
  assert.equal(repaired.buildUpDirective.playtestRuntimeFindings.runtimePassed,false);
  assert.equal(repaired.buildUpDirective.effectivenessMeasurement.previousGeneration.classification,'REGRESSION');

});

test('stale quality-failure source does not force rebuilt source back through the old repair',()=>{
  const root=tempRepo();
  const gameId='quality-source-advanced';
  const gameRoot=path.join(root,'roblox-games',gameId,'server');
  fs.mkdirSync(gameRoot,{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'Game.server.luau'),'return true\n','utf8');
  writeStudioDesign(root,gameId);
  const currentSource='3'.repeat(40);
  const failedSource='4'.repeat(40);
  const projects=collectProjects({},{
    games:[{id:gameId,name:'Quality Source Advanced',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]
  },root,{items:[{
    gameId,status:'ACTIVE',selectedPlatform:'ROBLOX',targetPlatform:'ROBLOX',
    robloxProjectPath:`roblox-games/${gameId}`,
    robloxSourceCommit:currentSource,
    robloxQualityBuildUpRequired:true,
    robloxQualityBuildUpSourceRevision:failedSource,
    robloxQualityFailureClass:'PRODUCT',
    robloxQualityBuildUpEvidence:{qualityFailureKinds:['primary-action-effect']}
  }]});
  const project=projects.find(row=>row.gameId===gameId&&row.engine==='roblox');
  assert.ok(project);
  assert.equal(project.queueRobloxQualityBuildUpRequired,false);
});


test('exact Roblox F0 preflight failure schedules causal source repair before generic polish',()=>{
  const root=tempRepo(),gameId='f0-game-local-causal';
  const gameRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server/Game.server.luau'),'return true\n');
  writeStudioDesign(root,gameId);
  const source='a'.repeat(40);
  const project={gameId,engine:'roblox',projectPath:'roblox-games/'+gameId,
    releaseState:'development-confirmed',
    queueRobloxSourceCommit:source,queueCanonicalState:'F0_SOURCE_PREFLIGHT_REPAIR_REQUIRED',
    queueCurrentStep:'ROBLOX_F0_SOURCE_PREFLIGHT',queueRobloxFailureStage:'F0_SOURCE_INTEGRITY',
    queueRobloxFailureSignature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
    queueRoutingBlockers:['roblox-f0-source-preflight-failed']};
  try{
    const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
    assert.ok(task);
    assert.equal(task.studioQualityEvolution.phase,'REPAIR');
    assert.equal(task.buildUpNextAction,'CAUSAL_REPAIR');
    assert.equal(task.buildUpDirective.playtestRuntimeFindings.runtimeObserved,false);
    assert.equal(task.buildUpDirective.playtestRuntimeFindings.f0SourcePreflightFailure.sourceRevision,source);
    assert.equal(task.buildUpDirective.playtestRuntimeFindings.f0SourcePreflightFailure.stage,'F0_SOURCE_INTEGRITY');
    assert.match(task.goal,/F0_SOURCE_INTEGRITY/);
    assert.match(task.goal,/ROBLOX_F0_SOURCE_PREFLIGHT_FAILED/);
    assert.ok(task.responsibleFiles.every(file=>file.startsWith('roblox-games/'+gameId+'/')));
    for(const patch of [
      {queueCanonicalState:'F0_SOURCE_PREFLIGHT_PASSED'},
      {queueCurrentStep:'VIBE_INTERNAL_PLAY'},
      {queueRobloxFailureStage:'VIBE_INTERNAL_PLAY'},
      {queueRobloxFailureSignature:'UNKNOWN_FAILURE'},
      {queueRobloxSourceCommit:'non-sha'},
      {queueRoutingBlockers:[]},
      {ownerDevelopmentHold:true},
      {ownerDevelopmentStopped:true}
    ]){
      const unproven=findStudioContinuousImprovementTask({...project,...patch},root,{tasks:[]},'PRESENTATION');
      assert.ok(unproven);
      assert.equal(unproven.buildUpDirective?.playtestRuntimeFindings?.f0SourcePreflightFailure,undefined);
      assert.notEqual(unproven.buildUpDirective?.nextActionDecision?.reason?.includes('exact same-game F0_SOURCE_INTEGRITY'),true);
    }
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('existing queued game F0 build-up receives latest exact causal repair without duplicate task',()=>{
  const root=tempRepo(),gameId='f0-existing-work',source='b'.repeat(40);
  const sourceRoot='roblox-games/'+gameId;
  fs.mkdirSync(path.join(root,sourceRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(root,sourceRoot,'server/Game.server.luau'),'return true\n');
  writeStudioDesign(root,gameId);
  const catalog={games:[{id:gameId,name:'Exact Existing F0',productionClass:'DEVELOPMENT_CONFIRMED',
    lifecycleState:'ACTIVE',robloxProjectPath:sourceRoot}]};
  const base={gameId,engine:'roblox',projectPath:sourceRoot,releaseState:'development-confirmed'};
  try{
    const existing=findStudioContinuousImprovementTask(base,root,{tasks:[]},'PRESENTATION');
    assert.ok(existing?.buildUpDirective);
    const queue={maxConcurrentTasks:20,tasks:[{...existing,status:'queued'}]};
    const failure={items:[{gameId,gameName:'Exact Existing F0',status:'ACTIVE',
      selectedPlatform:'ROBLOX',targetPlatform:'ROBLOX',robloxProjectPath:sourceRoot,
      currentStep:'ROBLOX_F0_SOURCE_PREFLIGHT',canonicalState:'F0_SOURCE_PREFLIGHT_REPAIR_REQUIRED',
      robloxSourceCommit:source,robloxFailureStage:'F0_SOURCE_INTEGRITY',
      robloxFailureSignature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
      routingBlockers:['roblox-f0-source-preflight-failed']}]};
    const result=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue:failure,
      queue,repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,
      planningBacklogTarget:1,planningBacklogMinimum:0});
    const repaired=result.queue.tasks.find(task=>task.id===existing.id);
    assert.ok(repaired,'same original Vibe task must remain the repair carrier');
    assert.equal(repaired.buildUpNextAction,'CAUSAL_REPAIR');
    assert.match(repaired.goal,/^\[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]/);
    assert.ok(repaired.goal.includes('실패한 소스 버전: '+source));
    assert.ok(repaired.evidence.includes('roblox-f0-preflight-causal-repair:EXACT_GAME_STAGE'));
    assert.equal(result.queue.tasks.filter(task=>task.gameId===gameId&&task.id===existing.id).length,1);
    assert.equal(repaired.buildUpDirective.playtestRuntimeFindings.f0SourcePreflightFailure.runtimeObserved,false);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});


test('existing asset-lane Roblox F0 failure is routed into same game primary source task then restored',()=>{
  const root=tempRepo(),gameId='f0-real-execution-lane',source='d'.repeat(40);
  const sourceRoot='roblox-games/'+gameId,server=sourceRoot+'/server/Game.server.luau';
  fs.mkdirSync(path.join(root,sourceRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(root,server),'return true\n');
  writeStudioDesign(root,gameId);
  const catalog={games:[{id:gameId,name:'F0 Primary Repair',productionClass:'DEVELOPMENT_CONFIRMED',
    lifecycleState:'ACTIVE',robloxProjectPath:sourceRoot}]};
  const baseProject={gameId,engine:'roblox',projectPath:sourceRoot,
    releaseState:'development-confirmed'};
  const original=findStudioContinuousImprovementTask(baseProject,root,{tasks:[]},'PRESENTATION');
  assert.ok(original);
  const existing={...original,status:'queued',sourceRoot,
    executionLane:'ASSET_DEVELOPMENT',assetProductionLane:true,
    buildUpDirective:null,buildUpDirectiveId:null,
    evidence:[...new Set([...(original.evidence||[]),'asset-production-parallel:v1'])]};
  const failure={items:[{
    gameId,gameName:'F0 Primary Repair',status:'ACTIVE',
    selectedPlatform:'ROBLOX',targetPlatform:'ROBLOX',robloxProjectPath:sourceRoot,
    currentStep:'ROBLOX_F0_SOURCE_PREFLIGHT',canonicalState:'F0_SOURCE_PREFLIGHT_REPAIR_REQUIRED',
    robloxSourceCommit:source,robloxFailureStage:'F0_SOURCE_INTEGRITY',
    robloxFailureSignature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
    routingBlockers:['roblox-f0-source-preflight-failed']
  }]};
  const plan=(queue,developmentQueue)=>planVibe2AutonomousTasks({
    status:{projects:[]},catalog,developmentQueue,
    queue,repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,
    planningBacklogTarget:1,planningBacklogMinimum:0
  });
  try{
    assert.ok(existing.responsibleFiles.includes(server));
    const repaired=plan({maxConcurrentTasks:20,tasks:[existing]},failure).queue.tasks.find(x=>x.id===existing.id);
    assert.ok(repaired,'must reuse existing game task id');
    assert.equal(repaired.status,'queued');
    assert.equal(repaired.executionLane,'GAME_PRIMARY');
    assert.equal(repaired.assetProductionLane,false);
    assert.ok(!repaired.evidence.includes('asset-production-parallel:v1'));
    assert.ok(repaired.evidence.includes('roblox-f0-preflight-original-asset-lane:YES'));
    assert.match(repaired.goal,/\[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]/);
    assert.ok(repaired.responsibleFiles.includes(server));
    const again=plan({maxConcurrentTasks:20,tasks:[repaired]},failure).queue.tasks.find(x=>x.id===existing.id);
    assert.ok(again);
    assert.equal(again.executionLane,'GAME_PRIMARY');
    assert.equal((again.goal.match(/\[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]/g)||[]).length,1);
    assert.deepEqual(again.responsibleFiles,repaired.responsibleFiles);
    const resolved={items:failure.items.map(item=>({
      ...item,currentStep:'VIBE_INTERNAL_PLAY',canonicalState:'F0_SOURCE_PREFLIGHT_PASSED',
      robloxFailureStage:'',robloxFailureSignature:'',routingBlockers:[]
    }))};
    const restored=plan({maxConcurrentTasks:20,tasks:[again]},resolved).queue.tasks.find(x=>x.id===existing.id);
    assert.ok(restored);
    assert.equal(restored.executionLane,'ASSET_DEVELOPMENT');
    assert.equal(restored.assetProductionLane,true);
    assert.ok(restored.evidence.includes('asset-production-parallel:v1'));
    assert.doesNotMatch(restored.goal,/\[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('F0 lane routing refuses foreign or unowned source and never changes an in-flight task',()=>{
  const root=tempRepo(),gameId='f0-lane-safety',source='f'.repeat(40);
  const sourceRoot='roblox-games/'+gameId;
  fs.mkdirSync(path.join(root,sourceRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(root,sourceRoot,'server/Game.server.luau'),'return true\n');
  writeStudioDesign(root,gameId);
  const catalog={games:[{id:gameId,name:'F0 Safety',productionClass:'DEVELOPMENT_CONFIRMED',
    lifecycleState:'ACTIVE',robloxProjectPath:sourceRoot}]};
  const base=findStudioContinuousImprovementTask({gameId,engine:'roblox',projectPath:sourceRoot,
    releaseState:'development-confirmed'},root,{tasks:[]},'PRESENTATION');
  const invalidSources=[
    ['web-games/other/index.html'],
    ['roblox-games/other/server/Game.server.luau'],
    ['roblox-games/'+gameId+'/server/../other.luau']
  ];
  const developmentQueue={items:[{gameId,status:'ACTIVE',gameName:'F0 Safety',
    selectedPlatform:'ROBLOX',targetPlatform:'ROBLOX',robloxProjectPath:sourceRoot,
    currentStep:'ROBLOX_F0_SOURCE_PREFLIGHT',canonicalState:'F0_SOURCE_PREFLIGHT_REPAIR_REQUIRED',
    robloxSourceCommit:source,robloxFailureStage:'F0_SOURCE_INTEGRITY',
    robloxFailureSignature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
    routingBlockers:['roblox-f0-source-preflight-failed']}]};
  try{
    for(const paths of invalidSources){
      const task={...base,status:'queued',sourceRoot,responsibleFiles:paths,
        buildUpDirective:null,buildUpDirectiveId:null,assetProductionLane:true,
        evidence:['studio-quality-loop:v1','asset-production-parallel:v1']};
      const result=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue,
        queue:{maxConcurrentTasks:20,tasks:[task]},repoRoot:root,maxConcurrentTasks:20,
        queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0});
      const after=result.queue.tasks.find(x=>x.id===task.id);
      assert.ok(after);
      assert.notEqual(after.executionLane,'GAME_PRIMARY');
      assert.doesNotMatch(after.goal,/\[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]/);
    }
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('Roblox product-quality failure is projected into canonical planner buildup instead of internal-play replay',()=>{
  const planner=fs.readFileSync(path.join(process.cwd(),'tools','vibe2-auto-planner.mjs'),'utf8');
  assert.match(planner,/queueRobloxQualityBuildUpRequired/);
  assert.match(planner,/queueRobloxQualityBuildUpSourceRevision/);
  assert.match(planner,/if\(project\.queueRobloxQualityBuildUpRequired===true\)return null;/);
  assert.match(planner,/const qualityBuildUpRequired=project\?\.queueRobloxQualityBuildUpRequired===true;/);
  assert.match(planner,/const f0RepairRequired=exactRobloxF0PreflightFailure\(project\)/);
  assert.match(planner,/const phase=qualityBuildUpRequired\|\|f0RepairRequired\|\|latestFailed\?'REPAIR'/);
  assert.match(planner,/if\(project\.queueRobloxQualityBuildUpRequired===true\)return uniqueTaskCandidates/);
});


test('collectProjects keeps Fortnite UEFN inside the existing planner instead of falling back to Web',()=>{
  const root=tempRepo();
  fs.mkdirSync(path.join(root,'uefn-games','uefn-demo'),{recursive:true});
  fs.writeFileSync(path.join(root,'uefn-games','uefn-demo','Game.verse'),'OnBegin<override>()<suspends>:void=\n    return\n','utf8');
  const localCatalog={games:[{id:'uefn-demo',name:'UEFN Demo',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]};
  const rows=collectProjects(
    {projects:[]},
    localCatalog,
    root,
    {items:[{
      gameId:'uefn-demo',
      gameName:'UEFN Demo',
      status:'ACTIVE',
      selectedPlatform:'FORTNITE_UEFN',
      targetSourcePath:'uefn-games/uefn-demo',
      currentStep:'BUILD_UP',
      canonicalState:'DEVELOPMENT_CONFIRMED'
    }]}
  );
  const project=rows.find(row=>row.gameId==='uefn-demo');
  assert.ok(project);
  assert.equal(project.engine,'unreal');
  assert.equal(project.target,'fortnite-uefn');
  assert.equal(project.projectPath,'uefn-games/uefn-demo');
  assert.notEqual(project.engine,'web');
});

test('collectProjects recognizes status-side Fortnite UEFN projects as the Unreal native implementation lane',()=>{
  const root=tempRepo();
  fs.mkdirSync(path.join(root,'uefn-games','status-uefn'),{recursive:true});
  fs.writeFileSync(path.join(root,'uefn-games','status-uefn','Island.verse'),'OnBegin<override>()<suspends>:void=\n    return\n','utf8');
  const rows=collectProjects(
    {projects:[{gameId:'status-uefn',ownerDecision:'PASS',target:'FORTNITE_UEFN',projectPath:'uefn-games/status-uefn',progress:10}]},
    {games:[{id:'status-uefn',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    root,
    {}
  );
  const project=rows.find(row=>row.gameId==='status-uefn');
  assert.ok(project);
  assert.equal(project.engine,'unreal');
  assert.equal(project.projectPath,'uefn-games/status-uefn');
});


test('Fortnite UEFN queue without an explicit source path defaults to canonical uefn-games root',()=>{
  const root=tempRepo();
  const rows=collectProjects(
    {projects:[]},
    {games:[{id:'canonical-default-uefn',name:'Canonical Default UEFN',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    root,
    {items:[{
      gameId:'canonical-default-uefn',
      gameName:'Canonical Default UEFN',
      status:'ACTIVE',
      selectedPlatform:'FORTNITE_UEFN',
      currentStep:'BUILD_UP',
      canonicalState:'DEVELOPMENT_CONFIRMED'
    }]}
  );
  const project=rows.find(row=>row.gameId==='canonical-default-uefn');
  assert.ok(project);
  assert.equal(project.engine,'unreal');
  assert.equal(project.target,'fortnite-uefn');
  assert.equal(project.projectPath,'uefn-games/canonical-default-uefn');
  assert.equal(project.existing,false);
});

test('collectProjects still reads a legacy unreal-games UEFN source without making it the canonical default',()=>{
  const root=tempRepo();
  fs.mkdirSync(path.join(root,'unreal-games','legacy-uefn'),{recursive:true});
  fs.writeFileSync(path.join(root,'unreal-games','legacy-uefn','Legacy.verse'),'OnBegin<override>()<suspends>:void=\n    return\n','utf8');
  const rows=collectProjects(
    {projects:[{gameId:'legacy-uefn',ownerDecision:'PASS',target:'FORTNITE_UEFN',projectPath:'unreal-games/legacy-uefn',progress:10}]},
    {games:[{id:'legacy-uefn',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},
    root,
    {}
  );
  const project=rows.find(row=>row.gameId==='legacy-uefn');
  assert.ok(project);
  assert.equal(project.engine,'unreal');
  assert.equal(project.projectPath,'unreal-games/legacy-uefn');
});



test('presentation BUILD_UP uses unlimited grounded replacement across models VFX motion menus and UI without fixed quota',()=>{
  const root=tempRepo();
  const gameId='adaptive-graphics-web';
  const dir=path.join(root,'web-games',gameId);
  fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'index.html'),'<!doctype html><canvas id="game"></canvas><div id="menu"></div>\n','utf8');
  const project={gameId,name:'Adaptive Graphics Web',genre:'survival',engine:'web',target:'web',releaseState:'development-confirmed',projectPath:`web-games/${gameId}`};
  const task=findWebPresentationQualityTask(project,root,{tasks:[]});
  assert.ok(task);
  const contract=task.graphicsReplacementContract;
  assert.ok(contract);
  assert.equal(contract.adaptiveCount.minimumActual,1);
  assert.equal(contract.adaptiveCount.maximumActual,null);
  assert.equal(contract.adaptiveCount.fixedQuotaForbidden,true);
  assert.deepEqual(contract.adaptiveCount.bands.micro,[1,10]);
  assert.deepEqual(contract.adaptiveCount.bands.normal,[10,30]);
  assert.deepEqual(contract.adaptiveCount.bands.major,[30,60]);
  for(const surface of ['BACKGROUND','MONSTER','VFX','MOTION','MENU','MAIN_MENU','HUD','INVENTORY_UI','SHOP_UI','CRAFT_UI','QUEST_UI','SETTINGS_UI','RESULT_UI','ICON','CAMERA_PRESENTATION']){
    assert.ok(contract.surfaces.includes(surface),surface);
  }
  assert.deepEqual([...contract.reuseModes],[
    'DIRECT_REUSE_WHEN_ALREADY_CONCEPT_MATCHED',
    'ADAPT_RESTYLE_AND_RETARGET',
    'TRANSFORMATIVE_RECOMBINATION_FROM_MULTIPLE_COMPATIBLE_REFERENCES',
    'NEW_PROJECT_SPECIFIC_EXPRESSION_WHEN_REUSE_WOULD_BE_WEAKER'
  ]);
  assert.deepEqual([...contract.menuDiversity.surfaces],['MAIN_MENU','LOBBY_OR_HUB','LOADING_TRANSITION','FIRST_PLAY_GUIDANCE','INVENTORY_UI','SHOP_UI','CRAFT_UI','QUEST_UI','SETTINGS_UI','RESULT_UI']);
  assert.equal(contract.menuDiversity.executionBoundary,'EXISTING_GAME_UI_AND_MISSING_ENTRY_FLOW_BUILD_UP');
  assert.ok(contract.menuDiversity.patternFamilies.LOBBY_OR_HUB.includes('SESSION_READY_ROOM'));
  assert.ok(contract.menuDiversity.patternFamilies.LOADING_TRANSITION.includes('ASSET_READINESS_PROGRESS'));
  assert.ok(contract.menuDiversity.patternFamilies.FIRST_PLAY_GUIDANCE.includes('ACTION_FIRST_TUTORIAL'));
  assert.equal(contract.menuDiversity.genericOneTemplateForAllGamesForbidden,true);
  assert.equal(contract.menuDiversity.colorOrBackgroundOnlyVariationDoesNotCount,true);
  assert.equal(contract.menuDiversity.projectSpecificPatternAllowed,true);
  assert.equal(contract.menuDiversity.unityWebIsUnityBuildTargetNotIndependentPlatform,true);
  assert.equal(contract.menuDiversity.activePlatformBindingProfile,'GENERIC_WEB_OR_LEGACY_VALIDATION_UI_RUNTIME');
  assert.deepEqual([...contract.menuDiversity.activePlatforms],['WEB','ROBLOX','UNITY']);
  assert.deepEqual([...contract.menuDiversity.pausedPlatforms],['FORTNITE_UEFN']);
  assert.equal(contract.menuDiversity.platformBinding.ROBLOX,'SEPARATE_ROBLOX_NATIVE_UI_RUNTIME');
  assert.equal(contract.menuDiversity.platformBinding.UNITY_APP_AND_WEBGL,'SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE');
  assert.equal(contract.menuDiversity.platformBinding.UNITY_CANONICAL_SOURCE_ROOT,'unity-games/<gameId>/');
  assert.equal(contract.menuDiversity.platformBinding.UNITY_WEBGL_SEPARATE_HTML_CSS_JS_GAMEPLAY_UI,'FORBIDDEN');
  assert.equal(contract.menuDiversity.platformBinding.GENERIC_WEB_OR_LEGACY_VALIDATION,'EXISTING_WEB_UI_ONLY_NOT_A_UNITY_WEBGL_SUBSTITUTE');
  assert.equal(contract.menuDiversity.mobileFirst.touchTargetMinimumPx,44);
  assert.ok(contract.menuDiversity.patternFamilies.MAIN_MENU.includes('WORLD_INTEGRATED_HUB'));
  assert.ok(contract.menuDiversity.patternFamilies.RESULT_UI.includes('NEXT_OBJECTIVE'));
  assert.match(contract.menuDiversity.genreGuidance,/생존 장르는/);
  assert.equal(contract.implementation.zeroActualReplacementCannotPass,true);
  assert.equal(contract.implementation.actualReplacementCountMustBeRecorded,true);
  assert.equal(contract.implementation.perReplacementSourceEvidenceRequired,true);
  assert.equal(contract.implementation.actualReplacementCountMustEqualGroundedEvidenceCount,true);
  assert.equal(contract.implementation.replacementEvidenceMustReferenceTouchedSourcePath,true);
  assert.equal(contract.implementation.replacementEvidenceSnippetMustExistInChangedSource,true);
  assert.equal(contract.implementation.duplicateReplacementEvidenceCannotInflateCount,true);
  assert.equal(contract.implementation.selfReportedCountWithoutGroundedSourceEvidenceCannotPass,true);
  assert.ok(task.completionCriteria.includes('GRAPHICS_ZERO_REPLACEMENT_PASS_FORBIDDEN'));
  assert.ok(task.completionCriteria.includes('GRAPHICS_REPLACEMENT_PER_ITEM_SOURCE_GROUNDING_REQUIRED'));
  assert.ok(task.completionCriteria.includes('GRAPHICS_REPLACEMENT_ACTUAL_COUNT_EQUALS_GROUNDED_EVIDENCE_COUNT'));
  assert.ok(task.evidence.includes('adaptive-graphics-replacement-range:1-unlimited'));
  assert.ok(task.evidence.includes('adaptive-graphics-replacement-grounded-evidence:REQUIRED'));
  assert.ok(task.evidence.includes('adaptive-graphics-replacement-count-equals-grounded-evidence:REQUIRED'));
  assert.ok(task.evidence.includes('menu-experience-diversity:v1'));
  assert.ok(task.completionCriteria.includes('MENU_UI_CHANGE_IF_SELECTED_MUST_BE_GAME_GENRE_SPECIFIC'));
  assert.ok(task.completionCriteria.includes('UNITY_WEB_MENU_SAME_CANONICAL_UNITY_SOURCE_IF_APPLICABLE'));
  assert.ok(task.completionCriteria.includes('UNITY_WEB_SEPARATE_HTML_CSS_JS_GAMEPLAY_UI_FORBIDDEN'));
  assert.ok(task.evidence.includes('menu-platform-binding:v1'));
  assert.ok(task.evidence.includes('unity-web-menu-source:SAME_CANONICAL_UNITY_PROJECT'));
  assert.match(task.goal,/같은 canonical Unity 프로젝트와 같은 UI 소스/);
  assert.match(task.goal,/Unity Web 전용 HTML\/CSS\/JS gameplay UI/);
  assert.match(task.goal,/실제 적용·교체 개수에는 상한이 없다/);
  assert.match(task.goal,/응용·재조합/);
  assert.match(task.goal,/메인메뉴·로비\/허브·로딩 전환·첫 플레이 안내·인벤토리·상점·제작·퀘스트·설정·결과창/);
  assert.match(task.goal,/같은 카드\/그리드\/탭 템플릿/);
});

test('Roblox presentation ownership includes gameplay client before QA camera and palette modules',()=>{
  const root=tempRepo();
  const gameId='presentation-client-owner';
  const dir=path.join(root,'roblox-games',gameId);
  for(const [file,body] of [
    ['client/Game.client.luau','local gui=Instance.new("ScreenGui")\\n'],
    ['shared/QACamera.luau','return {}\\n'],
    ['shared/VisualStyle.luau','return {}\\n']
  ]){
    const full=path.join(dir,file);
    fs.mkdirSync(path.dirname(full),{recursive:true});
    fs.writeFileSync(full,body,'utf8');
  }
  const project={gameId,name:'Presentation Client Owner',engine:'roblox',target:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
  assert.ok(task);
  assert.ok(task.responsibleFiles.includes(`roblox-games/${gameId}/client/Game.client.luau`));
});

test('queued Roblox presentation task repairs stale QA-only ownership before reserve',()=>{
  const root=tempRepo();
  const gameId='queued-presentation-owner';
  const dir=path.join(root,'roblox-games',gameId);
  for(const file of ['client/Game.client.luau','shared/QACamera.luau','shared/VisualStyle.luau']){
    const full=path.join(dir,file);
    fs.mkdirSync(path.dirname(full),{recursive:true});
    fs.writeFileSync(full,'return {}\\n','utf8');
  }
  const project={gameId,name:'Queued Presentation Owner',engine:'roblox',target:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const generated=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
  const queued={...generated,status:'queued',responsibleFiles:[
    `roblox-games/${gameId}/shared/QACamera.luau`,
    `roblox-games/${gameId}/shared/VisualStyle.luau`
  ]};
  const result=planVibe2AutonomousTasks({
    status:{projects:[{gameId,ownerDecision:'PASS',target:'roblox',projectPath:`roblox-games/${gameId}`,progress:80}]},
    catalog:{games:[{id:gameId,name:project.name,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'}]},queue:{maxConcurrentTasks:20,tasks:[queued]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0
  });
  const repaired=result.queue.tasks.find(row=>row.id===queued.id);
  assert.equal(repaired.status,'queued');
  assert.ok(repaired.responsibleFiles.includes(`roblox-games/${gameId}/client/Game.client.luau`));
  assert.ok(repaired.evidence.includes('studio-presentation-client-responsibility:REPAIRED'));
});

test('studio PRESENTATION focus receives the same adaptive replacement contract inside existing BUILD_UP',()=>{
  const root=tempRepo();
  const gameId='adaptive-studio-presentation';
  const dir=path.join(root,'roblox-games',gameId,'client');
  fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'Game.client.luau'),'local ui = {}\nlocal effects = {}\n','utf8');
  const project={gameId,name:'Adaptive Studio Presentation',engine:'roblox',target:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`,existing:true};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
  assert.ok(task);
  assert.equal(task.studioQualityEvolution.focusPillar,'PRESENTATION');
  assert.equal(task.graphicsReplacementContract.executionBoundary,'EXISTING_PRESENTATION_OR_BUILD_UP_ONLY');
  assert.equal(task.graphicsReplacementContract.decisionOwner,'VIBE');
  assert.equal(task.graphicsReplacementContract.menuDiversity.activePlatformBindingProfile,'ROBLOX_NATIVE_UI_RUNTIME');
  assert.ok(task.evidence.includes('menu-active-platform-binding:ROBLOX_NATIVE_UI_RUNTIME'));
  assert.deepEqual([...task.graphicsReplacementContract.platforms],['WEB','ROBLOX','UNITY']);
  assert.deepEqual([...task.graphicsReplacementContract.pausedPlatforms],['FORTNITE_UEFN']);
  assert.ok(task.evidence.includes('adaptive-graphics-replacement:v1'));
  assert.match(task.goal,/ADAPTIVE_GRAPHICS_REPLACEMENT_CONTRACT/);
});

test('Unity Web presentation uses canonical Unity WebGL menu binding instead of generic Web',()=>{
  const root=tempRepo();
  const gameId='adaptive-unity-web';
  const dir=path.join(root,'unity-games',gameId,'Assets','Scripts');
  fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'RuntimeBootstrap.cs'),'public class RuntimeBootstrap {}\n','utf8');
  fs.writeFileSync(path.join(dir,'GameCore.cs'),'public class GameCore {}\n','utf8');
  writeStudioDesign(root,gameId,{coreFun:'탐험과 전투 선택을 연결한다'});
  const project={gameId,name:'Adaptive Unity Web',engine:'unity',target:'unity',releaseState:'development-confirmed',projectPath:`unity-games/${gameId}`,existing:true,firstStageUnityWeb:true,firstStageEngine:'UNITY_WEB'};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
  assert.ok(task);
  assert.equal(task.studioQualityEvolution.platformLane,'unity-web');
  assert.equal(task.graphicsReplacementContract.platform,'WEB');
  assert.equal(task.graphicsReplacementContract.menuDiversity.activePlatformBindingProfile,'UNITY_WEBGL_SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE');
  assert.ok(task.evidence.includes('menu-active-platform-binding:UNITY_WEBGL_SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE'));
  assert.match(task.goal,/Unity Web 작업이 WEB 토큰을 쓰더라도/);
});

test('Fortnite UEFN presentation stays paused and does not enter adaptive graphics BUILD_UP',()=>{
  const root=tempRepo();
  const gameId='adaptive-uefn-paused';
  const verseDir=path.join(root,'uefn-games',gameId,'Content','Verse');
  fs.mkdirSync(verseDir,{recursive:true});
  fs.writeFileSync(path.join(verseDir,'Presentation.verse'),'AdaptivePresentation := class():\n    Apply():void = {}\n','utf8');
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  policy.developmentAccess={...(policy.developmentAccess||{}),FORTNITE_UEFN:'OWNER_HOLD'};
  policy.fortniteUefn={...(policy.fortniteUefn||{}),developmentStatus:'DEVELOPMENT_PAUSED',developmentStatusLabel:'개발보류',developmentExecutionAllowed:false};
  fs.writeFileSync(policyPath,JSON.stringify(policy,null,2)+'\n','utf8');
  assert.equal(policy.developmentAccess.FORTNITE_UEFN,'OWNER_HOLD');
  assert.equal(policy.fortniteUefn.developmentStatus,'DEVELOPMENT_PAUSED');
  assert.equal(policy.fortniteUefn.developmentStatusLabel,'개발보류');
  assert.equal(policy.fortniteUefn.developmentExecutionAllowed,false);
  const project={gameId,name:'Adaptive UEFN Paused',engine:'unreal',target:'fortnite-uefn',releaseState:'development-confirmed',projectPath:`uefn-games/${gameId}`};
  assert.equal(findPresentationQualityTask(project,root,{tasks:[]}),null);
});


test('Studio repair diagnostics reject stale source and artifact and bound repeated detail payloads',()=>{
  const source='a'.repeat(40),artifact='sha256:'+'b'.repeat(64);
  const item={gameId:'diagnostic-binding',status:'ACTIVE',selectedPlatform:'ROBLOX',robloxProjectPath:'roblox-games/diagnostic-binding',robloxSourceCommit:source,robloxBuildArtifactIdentity:artifact,robloxQualityBuildUpRequired:true,robloxQualityBuildUpSourceRevision:source};
  const evidence={sourceRevision:source,artifactIdentity:artifact,authority:'roblox-official-studio-mcp-product-quality-failure',qualityFailureDetails:[{id:'world',observed:{floorHits:0,payload:'x'.repeat(9000)}}]};
  for(const [patch,accepted] of [[{},true],[{sourceRevision:'c'.repeat(40)},false],[{artifactIdentity:'sha256:'+'d'.repeat(64)},false],[{authority:'unknown'},false]]){
    const root=tempRepo();
    fs.mkdirSync(path.join(root,item.robloxProjectPath,'server'),{recursive:true});
    const projects=collectProjects({projects:[]},{games:[{id:item.gameId,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',robloxProjectPath:item.robloxProjectPath}]},root,{items:[{...item,productionClass:'DEVELOPMENT_CONFIRMED',robloxQualityBuildUpEvidence:{...evidence,...patch}}]});
    const project=projects.find(row=>row.gameId===item.gameId&&row.engine==='roblox');
    assert.ok(project);
    assert.equal(Boolean(project.queueRobloxQualityBuildUpEvidence),accepted);
    if(accepted){
      assert.ok(project.queueRobloxQualityBuildUpEvidence.qualityFailureDetails[0].observed.includes('floorHits'));
      assert.ok(project.queueRobloxQualityBuildUpEvidence.qualityFailureDetails[0].observed.length<=4000);
    }
  }
});

test('Unity development floor preserves existing Roblox repair observations without admitting an unbuilt target',()=>{
  const root=tempRepo(),gameId='parallel-native-repair';
  fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
    unityWebFirstStage:{status:'OWNER_DIRECT_LOCKED',scope:'UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR',developmentAdmissionAuthority:true,validationSurfaceOnly:false}
  }));
  const source='a'.repeat(40),artifact='sha256:'+'b'.repeat(64);
  const game={id:gameId,productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE'};
  const item={gameId,status:'ACTIVE',selectedPlatform:'UNITY',robloxProjectPath:'roblox-games/'+gameId,
    robloxSourceCommit:source,robloxBuildArtifactIdentity:artifact,robloxQualityBuildUpRequired:true,robloxQualityBuildUpSourceRevision:source,
    robloxQualityBuildUpEvidence:{sourceRevision:source,artifactIdentity:artifact,authority:'roblox-official-studio-mcp-product-quality-failure',qualityFailureDetails:[{id:'floor',observed:{floorHits:0}}]}};
  for(const built of [false,true]){
    const projects=collectProjects({projects:[]},{games:[game]},root,{items:[{...item,robloxBuildOrPackagePassed:built}]});
    assert.equal(projects.filter(p=>p.engine==='unity').length,1);
    const roblox=projects.find(p=>p.engine==='roblox');
    assert.equal(Boolean(roblox),built);
    if(built)assert.equal(roblox.queueRobloxQualityBuildUpEvidence.qualityFailureDetails[0].observed,'{"floorHits":0}');
  }
});

test('WEB adaptive development slots follow verified completion and measured runner pressure',()=>{
  const make=(n)=>Array.from({length:n},(_,i)=>({
    gameId:'web-'+i,engine:'web',releaseState:'development-confirmed',
    developmentValidation:{state:'MISSING',score:null,blockers:[]}
  }));
  const unfinished=make(27);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished}),8);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:2,projects:unfinished}),2);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished.slice(0,2)}),2);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:2,projects:unfinished.slice(0,1)}),2,
    'owner floor remains two, so one missing game is reported as shortfall');
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished.slice(0,1)}),2);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:[]}),0);
  const finishing=unfinished.map((x,i)=>i<23?{
    ...x,developmentValidation:{state:'PASS',score:92,blockers:[]}
  }:x);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:finishing}),4);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished,
    runnerPressure:{lastTelemetry:{pressureLevel:'SEVERE',failureRatePct:100}}}),4);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished,
    runnerPressure:{lastTelemetry:{pressureLevel:'HIGH',failureRatePct:40}}}),6);
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished,
    runnerPressure:{lastUpdatedAt:'2020-01-01T00:00:00Z',lastTelemetry:{pressureLevel:'SEVERE',failureRatePct:100}}}),8,
  'stale worker pressure must not permanently throttle future development');
  assert.equal(adaptiveWebDevelopmentTarget({maxTarget:16,projects:unfinished.map(x=>({
    ...x,developmentValidation:{state:'PASS',score:null,blockers:[]}
  }))}),8,'missing score cannot be treated as completed');
});
test('WEB adaptive planner receives the actual state branch control file instead of stale main checkout',()=>{
  const code=fs.readFileSync('tools/vibe2-auto-planner.mjs','utf8');
  assert.match(code,/runnerPressure:readJson\(resolvedControlFile,\{\}\)/);
  assert.match(code,/runnerPressure:runnerPressure\|\|readJson\(path\.join\(repoRoot,'\.vibe2\/parallelism-control\.json'\),\{\}\)/);
});
test('web two-game planning floor fills a native backlog without duplicating games or exceeding persistent capacity',()=>{
  const root=tempRepo();
  try{
    const policyPath=path.join(root,'company-learning/platform-release-roadmap.json');
    const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
    policy.developmentSpeedExecution={webGameFlow:{enabled:true,targetConcurrentGames:2}};
    fs.writeFileSync(policyPath,JSON.stringify(policy));
    for(const id of ['dev-web','third-web'])writeStudioDesign(root,id);
    const native={id:'native-occupied',gameId:'demo',target:'unity',department:'development',type:'implementation',goal:'existing native work',status:'running',sourceRoot:'unity-games/demo',responsibleFiles:['unity-games/demo/Assets/Scripts/GameCore.cs']};
    const args={repoRoot:root,status,catalog,queue:{tasks:[native]},maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0};
    const first=planVibe2AutonomousTasks(args);
    assert.equal(new Set(first.tasks.filter(t=>t.target==='web').map(t=>t.gameId)).size,2,JSON.stringify({reason:first.reason,backlog:first.planningBacklog,tasks:first.tasks.map(t=>({id:t.id,target:t.target,lane:t.executionLane}))}));
    assert.equal(first.queue.tasks.find(t=>t.id===native.id).status,'running');
    assert.equal(first.planningBacklog.webGameFlow.shortfall,0);
    const again=planVibe2AutonomousTasks({...args,queue:first.queue});
    assert.equal(again.count,0,'already queued web games satisfy the planning floor');
    const web=first.queue.tasks.find(t=>t.gameId==='dev-web');
    const sameGame=planVibe2AutonomousTasks({...args,queue:{tasks:[native,web,{...web,id:web.id+'-sibling'}]}});
    assert.deepEqual([...new Set(sameGame.tasks.filter(t=>t.target==='web').map(t=>t.gameId))],['third-web']);
    const bounded=planVibe2AutonomousTasks({...args,queueMaxConcurrentTasks:2});
    assert.equal(bounded.tasks.length,1);
    assert.equal(bounded.planningBacklog.webGameFlow.shortfall,1);
    policy.ownerCanonicalRules={ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['third-web']}};
    fs.writeFileSync(policyPath,JSON.stringify(policy));
    const held=planVibe2AutonomousTasks(args);
    assert.equal(held.tasks.some(t=>t.gameId==='third-web'),false);
    assert.equal(held.planningBacklog.webGameFlow.shortfall,1);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('owner-active general Web 3D fills browser-native slots without starting held Unity',()=>{
  const root=tempRepo();
  try{
    const policyPath=path.join(root,'company-learning/platform-release-roadmap.json');
    const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
    policy.developmentAccess={ROBLOX:'ALWAYS_ALLOWED',WEB:'ALWAYS_ALLOWED',UNITY:'OWNER_HOLD',UNITY_WEB:'OWNER_HOLD',UNITY_ANDROID:'OWNER_HOLD'};
    policy.ownerActiveDevelopmentScope20261009={status:'ACTIVE',authority:'OWNER_DIRECTIVE_2026-10-17_ROBLOX_AND_GENERAL_WEB',activeTargets:['ROBLOX','WEB'],ownerHeldTargets:['UNITY_WEB','UNITY_ANDROID','FORTNITE_UEFN']};
    policy.developmentSpeedExecution={webGameFlow:{enabled:true,targetConcurrentGames:2,scope:'GENERAL_WEB_HTML_JS_TRUE_3D'}};
    fs.writeFileSync(policyPath,JSON.stringify(policy));
    for(const id of ['dev-web','third-web'])writeStudioDesign(root,id);
    const native={id:'held-unity',gameId:'demo',target:'unity',department:'development',type:'implementation',goal:'preserve held work',status:'running',sourceRoot:'unity-games/demo',responsibleFiles:['unity-games/demo/Assets/Scripts/GameCore.cs']};
    const args={repoRoot:root,status,catalog,queue:{tasks:[native]},maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:1,planningBacklogMinimum:0};
    const first=planVibe2AutonomousTasks(args);
    const webGames=[...new Set(first.tasks.filter(row=>row.target==='web').map(row=>row.gameId))].sort();
    assert.deepEqual(webGames,['dev-web','third-web'],'ordinary Web source must satisfy the Web floor under active owner scope');
    assert.equal(first.planningBacklog.webGameFlow.shortfall,0);
    assert.ok(first.tasks.every(row=>!String(row.sourceRoot||'').startsWith('unity-games/')),'held Unity is not new production');
    const again=planVibe2AutonomousTasks({...args,queue:first.queue});
    assert.equal(again.planningBacklog.webGameFlow.shortfall,0,'already-reserved ordinary Web games count toward the floor');
    assert.equal(again.tasks.filter(row=>row.target==='web').length,0,'do not queue the same Web games twice');
    policy.developmentAccess.WEB='OWNER_HOLD';
    policy.ownerActiveDevelopmentScope20261009.activeTargets=['ROBLOX'];
    policy.ownerActiveDevelopmentScope20261009.ownerHeldTargets.push('WEB');
    fs.writeFileSync(policyPath,JSON.stringify(policy));
    const held=planVibe2AutonomousTasks(args);
    assert.equal(held.planningBacklog.webGameFlow.target,0,'owner-held Web must not reserve phantom slots');
    assert.equal(held.tasks.some(row=>row.target==='web'),false);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('unfinished source joins planning without design PASS and owner hold does not fill the backlog',()=>{
  const root=tempRepo();
  try{
    const source=path.join(root,'roblox-games/new-rpg');
    fs.mkdirSync(path.join(source,'server'),{recursive:true});fs.mkdirSync(path.join(source,'client'),{recursive:true});
    fs.writeFileSync(path.join(source,'default.project.json'),JSON.stringify({name:'새 모험 RPG',tree:{$className:'DataModel'}}));
    fs.writeFileSync(path.join(source,'server/Game.server.luau'),'local world=workspace\n');
    fs.writeFileSync(path.join(source,'client/Game.client.luau'),'local player=game.Players.LocalPlayer\n');
    const machine={authority:'MACHINE_EXECUTION_CONTRACT',ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['owner-game']}}};
    fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify(machine));
    const result=planVibe2AutonomousTasks({repoRoot:root,catalog:{games:[]},queue:{tasks:[{id:'owner',gameId:'owner-game',target:'roblox',department:'development',type:'implementation',goal:'owner',status:'queued'}]},maxConcurrentTasks:2});
    assert.ok(result.tasks.some(task=>task.gameId==='new-rpg'));
    const lobby=result.tasks.find(task=>task.evidence.includes('world-lobby-first:v1'));
    assert.ok(lobby);assert.match(lobby.goal,/모험가 거점/);assert.match(lobby.goal,/F2 월드 로비/);
    assert.ok(lobby.responsibleFiles.includes('roblox-games/new-rpg/server/Game.server.luau'));
    assert.ok(lobby.responsibleFiles.includes('roblox-games/new-rpg/client/Game.client.luau'));
    assert.equal(lobby.studioQualityEvolution?.designContextAvailable,false);
    assert.equal(result.tasks.some(task=>task.gameId==='owner-game'),false);
    assert.equal(fs.readFileSync(path.join(source,'server/Game.server.luau'),'utf8'),'local world=workspace\n');
    assert.equal(collectProjects({}, {games:[{id:'new-rpg',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'PAUSED'}]}, root).length,0);
    assert.equal(collectProjects({}, {games:[],permanentRemovalPolicy:{ids:['new-rpg']}}, root).length,0);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('owner game is excluded until explicit scope handoff then existing source returns',()=>{
  const root=tempRepo();
  try{
    fs.mkdirSync(path.join(root,'roblox-games/owner-game'),{recursive:true});
    const catalog={games:[{id:'owner-game',productionClass:'DEVELOPMENT_CONFIRMED'}]};
    const policy=path.join(root,'company-learning/platform-release-roadmap.json');
    fs.writeFileSync(policy,JSON.stringify({ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:['owner-game']}}}));
    assert.equal(collectProjects({},catalog,root).length,0);
    fs.writeFileSync(policy,JSON.stringify({ownerCanonicalRules:{ownerExclusiveDevelopment:{status:'ACTIVE',gameIds:[]}}}));
    assert.equal(collectProjects({},catalog,root)[0].projectPath,'roblox-games/owner-game');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('queued rebuild and released caretaker receive lobby binding before backlog-cap early return',()=>{
  const root=tempRepo();
  try{
    const gameId='new-rpg';
    for(const rel of ['server/Game.server.luau','client/Game.client.luau']){
      const file=path.join(root,'roblox-games',gameId,rel);fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,'local gameState={}\n');
    }
    const catalog={games:[{id:gameId,name:'새 RPG',productionClass:'DEVELOPMENT_CONFIRMED'}]};
    const tasks=['second-platform-gate-rebuild:required','post-release-focused:yes','internal-playtest-co-development:yes'].map((e,i)=>({id:'task-'+i,gameId,target:'roblox',department:'development',type:'implementation',goal:'existing work',status:'queued',responsibleFiles:['roblox-games/new-rpg/server/Game.server.luau'],evidence:[e]}));
    const first=planVibe2AutonomousTasks({repoRoot:root,catalog,queue:{tasks},maxConcurrentTasks:1,planningBacklogTarget:1});
    assert.equal(first.reason,'DEVELOPMENT_BACKLOG_TARGET_REACHED');
    for(const id of ['task-0','task-1']){
      const task=first.queue.tasks.find(t=>t.id===id);
      assert.match(task.goal,/WORLD_LOBBY_FIRST/);assert.match(task.goal,/모험가 거점/);
      assert.equal(task.sourceRoot,'roblox-games/new-rpg');
      assert.ok(task.responsibleFiles.includes('roblox-games/new-rpg/client/Game.client.luau'));
    }
    assert.doesNotMatch(first.queue.tasks.find(t=>t.id==='task-2').goal,/WORLD_LOBBY_FIRST/);
    const again=planVibe2AutonomousTasks({repoRoot:root,catalog,queue:first.queue,maxConcurrentTasks:1,planningBacklogTarget:1});
    assert.equal(again.queue.tasks.find(t=>t.id==='task-0').goal,first.queue.tasks.find(t=>t.id==='task-0').goal);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});
test('real fantasy-survival Web source produces code BUILD_UP and graphics replacement work',()=>{
  const repoRoot=path.resolve(process.cwd());
  const sourceRoot='web-games/fantasy-survival';
  assert.equal(fs.existsSync(path.join(repoRoot,sourceRoot,'index.html')),true);
  assert.equal(fs.existsSync(path.join(repoRoot,sourceRoot,'world3d.mjs')),true);

  const project={
    gameId:'fantasy-survival',
    name:'포근섬: 작은 왕국 키우기',
    engine:'web',
    target:'web',
    projectPath:sourceRoot,
    lifecycleState:'ACTIVE',
    releaseState:'development-confirmed',
    existing:true,
    ownerResumableBuildUp:true,
    source:'real-main-game-regression'
  };
  const queue=createVibeContinuousQueue({tasks:[],maxConcurrentTasks:256});

  const codeBuildUp=findStudioContinuousImprovementTask(project,repoRoot,queue,'USABILITY');
  assert.ok(codeBuildUp);
  assert.equal(codeBuildUp.target,'web');
  assert.equal(codeBuildUp.sourceRoot,sourceRoot);
  assert.ok(codeBuildUp.responsibleFiles.length>0);
  assert.ok(codeBuildUp.responsibleFiles.every(file=>file.startsWith(sourceRoot+'/')));
  assert.equal(codeBuildUp.studioQualityEvolution?.nextCycleRequired,true);
  assert.equal(codeBuildUp.maxRetries,null);
  assert.equal(codeBuildUp.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.ok(codeBuildUp.evidence.includes('studio-quality-next-cycle-required:YES'));

  const graphicsBuildUp=findStudioContinuousImprovementTask(project,repoRoot,queue,'PRESENTATION');
  assert.ok(graphicsBuildUp);
  assert.equal(graphicsBuildUp.target,'web');
  assert.equal(graphicsBuildUp.sourceRoot,sourceRoot);
  assert.equal(graphicsBuildUp.assetProductionLane,true);
  assert.equal(graphicsBuildUp.studioQualityEvolution?.nextCycleRequired,true);
  assert.ok(graphicsBuildUp.graphicsReplacementContract);
  assert.equal(graphicsBuildUp.graphicsReplacementContract.implementation.actualSourceOrBindingDeltaRequired,true);
  assert.equal(graphicsBuildUp.graphicsReplacementContract.implementation.zeroActualReplacementCannotPass,true);
  assert.ok(graphicsBuildUp.completionCriteria.includes('GRAPHICS_REPLACEMENT_REAL_SOURCE_OR_BINDING_DELTA'));
  assert.ok(graphicsBuildUp.evidence.includes('adaptive-graphics-replacement:v1'));
  assert.ok(graphicsBuildUp.evidence.includes('studio-quality-next-cycle-required:YES'));
  assert.ok(graphicsBuildUp.responsibleFiles.length>0);
  assert.ok(graphicsBuildUp.responsibleFiles.every(file=>file.startsWith(sourceRoot+'/')));
  assert.ok(graphicsBuildUp.responsibleFiles.some(file=>/\.(?:html?|css|js|mjs)$/i.test(file)));
});

test('owner-direct unfinished games bypass a full normal backlog and keep generating BUILD_UP generations',()=>{
  // Bind real current policy for the implementation evaluator; do not bypass its fail-closed guard.
  const priorPolicy=process.env.COMPANY_VERIFIED_POLICY_PATH;
  process.env.COMPANY_VERIFIED_POLICY_PATH=path.resolve('company-learning/platform-release-roadmap.json');
  try{
  const repoRoot=path.resolve(process.cwd());
  const catalog=JSON.parse(fs.readFileSync(path.join(repoRoot,'game-catalog.json'),'utf8'));
  const plannerCatalog={...catalog,games:[...(catalog.games||[]),{
    id:'generic-game',
    name:'백로그 점유 테스트 게임',
    productionClass:'DEVELOPMENT_CONFIRMED',
    lifecycleState:'ACTIVE'
  }]};
  const sourceRevision='e3ff6bb1a0ccd6eb8398da4431d413c28974267d';
  const artifactIdentity='sha256:'+'1'.repeat(64);
  const developmentQueue={items:[{
    gameId:'fantasy-survival',
    gameName:'심야 대탈출',
    status:'ACTIVE',
    productionClass:'DEVELOPMENT_CONFIRMED',
    selectedPlatform:'ROBLOX',
    targetPlatform:'ROBLOX',
    concurrentTargetPlatforms:['ROBLOX'],
    robloxProjectPath:'roblox-games/fantasy-survival',
    targetSourcePaths:{ROBLOX:'roblox-games/fantasy-survival'},
    robloxBuildOrPackagePassed:true,
    robloxSourceCommit:sourceRevision,
    robloxBuildArtifactIdentity:artifactIdentity,
    robloxQualityBuildUpRequired:true,
    robloxQualityBuildUpSourceRevision:sourceRevision,
    robloxQualityBuildUpEvidence:{
      sourceRevision,
      artifactIdentity,
      authority:'roblox-official-studio-mcp-product-quality-failure',
      qualityFailureKinds:['observed-runtime-quality-gap'],
      repairSurfaces:['PRESENTATION'],
      qualityFailureDetails:[]
    },
    currentStep:'VIBE_INTERNAL_PLAY',
    canonicalState:'F0_SOURCE_PREFLIGHT_PASSED',
    routingBlockers:['roblox-studio-internal-validation-pending']
  }]};
  const projects=collectProjects({},catalog,repoRoot,developmentQueue);
  const robloxProject=projects.find(project=>project.gameId==='fantasy-survival'&&project.engine==='roblox');
  const currentFocus=JSON.parse(fs.readFileSync(path.join(repoRoot,'company-learning/platform-release-roadmap.json'),'utf8'))
    .developmentLifecycleMachine.focusedDevelopmentCaretakers;
  if(currentFocus.completionPursuit?.nonFocusedDevelopmentContinues===false
    &&!currentFocus.ownerFocusedGameIds?.includes('fantasy-survival')){
    // [격리 회귀] 소유자 집중 대상 밖의 게임은 백로그가 가득해도 자동 복구·재예약하지 않는다.
    assert.equal(robloxProject,undefined);
    return;
  }
  assert.ok(robloxProject);
  assert.equal(robloxProject.ownerResumableBuildUp,true);

  const emptyQueue=createVibeContinuousQueue({tasks:[],maxConcurrentTasks:256});
  const first=findStudioContinuousImprovementTask(robloxProject,repoRoot,emptyQueue,'PRESENTATION');
  assert.ok(first);
  assert.equal(first.maxRetries,null);
  assert.equal(first.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.equal(first.studioQualityEvolution?.nextCycleRequired,true);
  assert.ok(first.evidence.includes('owner-resumable-build-up:YES'));
  assert.ok(first.evidence.includes('owner-resumable-build-up-perpetual:YES'));

  const verifiedQueue=createVibeContinuousQueue({tasks:[{...first,status:'verified'}],maxConcurrentTasks:256});
  const next=findStudioContinuousImprovementTask(robloxProject,repoRoot,verifiedQueue,'PRESENTATION');
  assert.ok(next);
  assert.notEqual(next.id,first.id);
  assert.ok(next.id.endsWith('-v2'));
  assert.equal(next.studioQualityEvolution?.nextCycleRequired,true);

  const occupied={
    id:'generic-backlog-slot-v1',
    gameId:'generic-game',
    target:'roblox',
    department:'development',
    type:'implementation',
    goal:'generic queued work',
    responsibleFiles:['roblox-games/generic-game/server/Game.server.luau'],
    dependencies:[],
    priority:'normal',
    releaseState:'development-confirmed',
    status:'queued',
    retries:0,
    maxRetries:null,
    retryPolicy:'UNLIMITED_CAUSAL_REPAIR',
    ownerDirective:false,
    requiresOwnerDecision:false,
    protectedChange:false,
    paidResourceRequired:false,
    sourceRoot:'roblox-games/generic-game',
    estimatedRisk:'low',
    speculativeEligible:false,
    evidence:['central-policy:company-learning/platform-release-roadmap.json']
  };
  const result=planVibe2AutonomousTasks({
    status:{projects:[]},
    catalog:plannerCatalog,
    developmentQueue,
    // Internal library repairs have their own lane; exercise game BUILD_UP after those tasks are queued.
    queue:createVibeContinuousQueue({tasks:[occupied,...findSafeTasks(robloxProject,repoRoot,emptyQueue).filter(task=>task.motionRepairWorkUnit?.scope==='INTERNAL_ASSET_LIBRARY')],maxConcurrentTasks:256}),
    repoRoot,
    maxConcurrentTasks:20,
    queueMaxConcurrentTasks:256,
    planningBacklogTarget:1,
    planningBacklogMinimum:1,
    workPackagePolicy:{
      minWorkUnitsPerPackage:1,
      substantialSingleTaskWorkUnits:1,
      minRelatedImprovementsPerPackage:1,
      targetFeaturePackagesPerCycle:1,
      targetWorkUnitsPerCycle:1
    }
  });
  assert.equal(result.planned,true);
  assert.equal(result.planningBacklog.ownerResumableTargetBypass,true);
  const resumed=result.tasks.find(task=>task.gameId==='fantasy-survival');
  assert.ok(resumed);
  assert.equal(resumed.maxRetries,null);
  assert.equal(resumed.retryPolicy,'UNLIMITED_CAUSAL_REPAIR');
  assert.ok(resumed.evidence.includes('owner-resumable-build-up:YES'));
  }finally{
    if(priorPolicy===undefined)delete process.env.COMPANY_VERIFIED_POLICY_PATH;
    else process.env.COMPANY_VERIFIED_POLICY_PATH=priorPolicy;
  }
});

test('actual fantasy-survival resumes Web and Roblox while preserving owner-held Unity sources',()=>{
  const root=path.resolve(process.cwd());
  const oldWeb=path.join(root,'web-games','fantasy-survival','index.html');
  const unitySource=path.join(root,'unity-games','fantasy-survival','Assets','Scripts','UnityWebFloorGame.cs');
  assert.ok(fs.statSync(oldWeb).size>100000,'existing playable version is preserved');
  assert.ok(fs.existsSync(unitySource),'held Unity gameplay source is preserved');
  const catalogData=JSON.parse(fs.readFileSync(path.join(root,'game-catalog.json'),'utf8'));
  const game=(catalogData.games||[]).find(row=>row.id==='fantasy-survival');
  assert.ok(game);
  const projects=collectProjects({projects:[]},{games:[game]},root,{items:[]});
  assert.equal(projects.some(row=>row.engine==='unity'),false,'Unity remains owner-held');
  const focused=JSON.parse(fs.readFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),'utf8'))
    .developmentLifecycleMachine.focusedDevelopmentCaretakers;
  const fantasyAllowed=focused.completionPursuit?.nonFocusedDevelopmentContinues!==false
    ||focused.ownerFocusedGameIds?.includes('fantasy-survival');
  assert.equal(projects.some(row=>row.engine==='web'),fantasyAllowed&&(
    focused.completionPursuit?.nonFocusedDevelopmentContinues!==false
    ||focused.ownerFocusedGamePlatforms?.['fantasy-survival']==='WEB'),'non-focused Web remains held by owner focus');
  assert.equal(projects.some(row=>row.gameId==='fantasy-survival'&&row.engine==='roblox'),
    fantasyAllowed&&(focused.completionPursuit?.nonFocusedDevelopmentContinues!==false
    ||focused.ownerFocusedGamePlatforms?.['fantasy-survival']==='ROBLOX'),
    'non-focused Roblox also remains held');
});

test('queued Web assessment with PRESENTATION generation is repaired into graphics BUILD_UP',()=>{
  const root=tempRepo();
  const gameId='web-presentation-carrier';
  const webRoot=path.join(root,'web-games',gameId);
  fs.mkdirSync(webRoot,{recursive:true});
  fs.writeFileSync(
    path.join(webRoot,'index.html'),
    '<!doctype html><html><body data-spatial-dimension="2.5d"><canvas id="game"></canvas><button data-gameplay-action="gather">채집</button><script>const canvas=document.querySelector("#game");const ctx=canvas.getContext("2d");function render(){ctx.fillRect(0,0,32,32);requestAnimationFrame(render)}render();</script></body></html>',
    'utf8'
  );
  writeStudioDesign(root,gameId,{identity:'실제 Web 표현을 가진 생존 액션 게임'});
  const catalog={games:[{
    id:gameId,name:'Web Presentation Carrier',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',
    hasWebArchive:true,homepageWebPlayable:false,webPath:`/web-games/${gameId}/`
  }]};

  const first=planVibe2AutonomousTask({
    status:{projects:[]},catalog,queue:{tasks:[]},repoRoot:root,maxConcurrentTasks:4
  });
  assert.equal(first.planned,true);
  assert.equal(first.task.id,`${gameId}-existing-web-assessment-v1`);
  assert.ok(first.task.buildUpDirective?.directiveId,'assessment must bind the BUILD_UP generation immediately');

  fs.rmSync(path.join(root,'design',gameId),{recursive:true,force:true});
  const legacyDirectiveId=`${gameId}-build-up-g1-legacy-presentation`;
  const stale={
    ...first.task,
    status:'queued',
    assetProductionLane:false,
    presentationPass:null,
    graphicsReplacementContract:null,
    buildUpDirectiveId:legacyDirectiveId,
    buildUpGeneration:1,
    buildUpDirective:{
      directiveId:legacyDirectiveId,
      gameId,
      generation:1,
      primaryFocus:'PRESENTATION',
      autonomousContentExpansion:{version:1}
    },
    evidence:(first.task.evidence||[]).filter(value=>
      value!=='presentation-pass:ASSET_ADAPTATION'
      &&value!=='presentation-quality-pipeline:v1'
      &&value!=='adaptive-graphics-replacement:v1'
    )
  };
  const second=planVibe2AutonomousTasks({
    status:{projects:[]},catalog,
    queue:{maxConcurrentTasks:4,tasks:[stale]},
    repoRoot:root,maxConcurrentTasks:4,queueMaxConcurrentTasks:4,
    planningBacklogTarget:1,planningBacklogMinimum:0
  });
  const repaired=second.queue.tasks.find(row=>row.id===stale.id);
  assert.ok(repaired);
  assert.equal(repaired.buildUpDirective?.primaryFocus,'PRESENTATION');
  assert.equal(repaired.assetProductionLane,true);
  assert.equal(repaired.presentationPass,'ASSET_ADAPTATION');
  assert.equal(repaired.graphicsReplacementContract?.executionBoundary,'EXISTING_PRESENTATION_OR_BUILD_UP_ONLY');
  assert.equal(repaired.graphicsReplacementContract?.implementation?.actualSourceOrBindingDeltaRequired,true);
  assert.equal(repaired.graphicsReplacementContract?.implementation?.zeroActualReplacementCannotPass,true);
  assert.ok(repaired.evidence.includes('presentation-quality-pipeline:v1'));
  assert.ok(repaired.evidence.includes('presentation-pass:ASSET_ADAPTATION'));
  assert.ok(repaired.evidence.includes('adaptive-graphics-replacement:v1'));
  assert.ok(repaired.evidence.includes('asset-production-parallel:v1'));
  assert.ok(repaired.evidence.includes('build-up-pre-reserve-binding:CHECKED'));
  assert.match(repaired.goal,/ADAPTIVE_GRAPHICS_REPLACEMENT_CONTRACT/);

  const laneOnlyStale={
    ...repaired,
    assetProductionLane:false,
    evidence:(repaired.evidence||[]).filter(value=>value!=='asset-production-parallel:v1')
  };
  const third=planVibe2AutonomousTasks({
    status:{projects:[]},catalog,
    queue:{maxConcurrentTasks:4,tasks:[laneOnlyStale]},
    repoRoot:root,maxConcurrentTasks:4,queueMaxConcurrentTasks:4,
    planningBacklogTarget:1,planningBacklogMinimum:0
  });
  const laneRecovered=third.queue.tasks.find(row=>row.id===stale.id);
  assert.ok(laneRecovered);
  assert.equal(laneRecovered.assetProductionLane,true);
  assert.ok(laneRecovered.evidence.includes('asset-production-parallel:v1'));
});


test('Roblox build-up directive preserves competitive multiplayer platform semantics',()=>{
  const root=tempRepo();
  try{
    const gameId='roblox-competitive-directive';
    const serverDir=path.join(root,'roblox-games',gameId,'server');
    const clientDir=path.join(root,'roblox-games',gameId,'client');
    fs.mkdirSync(serverDir,{recursive:true});
    fs.mkdirSync(clientDir,{recursive:true});
    fs.writeFileSync(path.join(serverDir,'Game.server.luau'),[
      'local Players=game:GetService("Players")',
      'local ReplicatedStorage=game:GetService("ReplicatedStorage")',
      'local remote=Instance.new("RemoteEvent")',
      'local function infectPlayer(player) player:SetAttribute("Role","MONSTER") end',
      'local function endRound() remote:FireAllClients("MULTIPLAYER_SYNC") end',
      'for _,player in ipairs(Players:GetPlayers()) do player:SetAttribute("ParticipantCount",#Players:GetPlayers()) end',
    ].join('\n')+'\n','utf8');
    fs.writeFileSync(path.join(clientDir,'Game.client.luau'),[
      'local remote=Instance.new("RemoteEvent")',
      'remote.OnClientEvent:Connect(function(kind) if kind=="MULTIPLAYER_SYNC" then return end end)',
    ].join('\n')+'\n','utf8');
    writeStudioDesign(root,gameId,{
      identity:'8명 4대4 감염 추격전',
      coreFun:'인간과 몬스터가 실시간으로 역할을 바꾸는 추격전',
      coreLoop:['4대4로 시작한다','몬스터가 인간을 감염한다','한 진영이 0명이 되면 라운드가 끝난다'],
      multiplayerMode:'SINGLE'
    });
    const project={
      gameId,name:'Competitive Infection',engine:'roblox',target:'roblox',
      releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`,
      genre:'Survival',subgenre:'Infection Chase',playMode:'COMPETITIVE'
    };
    const planned=findStudioContinuousImprovementTask(project,root,{tasks:[]},'STABILITY');
    assert.ok(planned);
    assert.equal(planned.buildUpDirective.platform,'ROBLOX');
    assert.equal(planned.buildUpDirective.sourceRoot,`roblox-games/${gameId}`);
    assert.equal(planned.buildUpDirective.gameIdentityAndNonNegotiables.multiplayerMode,'COMPETITIVE');
    const multiplayer=planned.buildUpDirective.qualityGapMap.find(row=>row.domain==='MULTIPLAYER_AND_SYNC');
    assert.ok(multiplayer);
    assert.notEqual(multiplayer.state,'NOT_APPLICABLE');
    assert.ok((planned.evidence||[]).includes('build-up-roblox-design-profile-grounded:YES'));
  }finally{
    fs.rmSync(root,{recursive:true,force:true});
  }
});


test('exact Roblox F9 settles only runtime waiter and forces a fresh BUILD_UP generation',()=>{
  const root=tempRepo();
  try{
    const gameId='post-f9-fresh-generation';
    const serverDir=path.join(root,'roblox-games',gameId,'server');
    const clientDir=path.join(root,'roblox-games',gameId,'client');
    fs.mkdirSync(serverDir,{recursive:true});
    fs.mkdirSync(clientDir,{recursive:true});
    fs.writeFileSync(path.join(serverDir,'Game.server.luau'),[
      'local Players=game:GetService("Players")',
      'local function attackEnemy(enemy) return enemy ~= nil end',
      'local function startRound() return true end',
      'local function endRound() return true end',
      'Players.PlayerAdded:Connect(function() end)'
    ].join('\n')+'\n','utf8');
    fs.writeFileSync(path.join(clientDir,'Game.client.luau'),'local input=true\n','utf8');
    writeStudioDesign(root,gameId,{
      identity:'F9 이후에도 계속 성장하는 Roblox 전투 게임',
      coreFun:'적 상태를 읽고 공격 타이밍을 고르는 재미',
      coreLoop:['라운드를 시작한다','적을 공격한다','결과를 보고 다음 선택을 한다'],
      multiplayerMode:'SINGLE'
    });
    const sourceRevision='a'.repeat(40);
    const baseProject={
      gameId,name:'Post F9 Fresh Generation',engine:'roblox',target:'roblox',
      releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`,
      existing:true,genre:'Action',subgenre:'Combat',playMode:'SINGLE',
      queueRobloxSourceCommit:sourceRevision
    };
    const first=findStudioContinuousImprovementTask(baseProject,root,{tasks:[]},'CORE_FUN');
    assert.ok(first?.buildUpDirective);
    assert.equal(first.buildUpDirective.generation,1);

    const waiter={
      ...first,
      status:'running',
      blocker:'candidate-awaiting-runtime-evidence',
      reservationId:'runtime-waiter',
      evidence:[...(first.evidence||[]),'candidate-awaiting-runtime-evidence']
    };
    const postF9Project={
      ...baseProject,
      queueRobloxPostF9ContinuousEvolution:true,
      queueRobloxFinalReviewPassed:true,
      queueRobloxF9SourceRevision:sourceRevision
    };
    const next=findStudioContinuousImprovementTask(postF9Project,root,{tasks:[waiter]},'CORE_FUN');
    assert.ok(next,'exact F9 must release the runtime waiter for the next BUILD_UP generation');
    assert.equal(next.buildUpDirective.generation,2);
    assert.notEqual(next.buildUpDirectiveId,first.buildUpDirectiveId);
    assert.ok((next.evidence||[]).includes('post-f9-continuous-evolution:EXACT_F9_VERIFIED'));
    assert.ok((next.evidence||[]).includes('post-f9-source-revision:'+sourceRevision));
    assert.ok((next.evidence||[]).includes('post-f9-runtime-waiter-settlement:ALLOWED_FOR_NEXT_GENERATION'));

    const unrelatedActive={...waiter,id:waiter.id+'-real-work',blocker:null};
    const blocked=findStudioContinuousImprovementTask(postF9Project,root,{tasks:[unrelatedActive]},'CORE_FUN');
    assert.equal(blocked,null,'F9 may not bypass real queued/running source work');
  }finally{
    fs.rmSync(root,{recursive:true,force:true});
  }
});


test('company runtime projects project exact post-F9 Roblox continuation and prioritize it',()=>{
  const root=tempRepo();
  try{
    const gameId='post-f9-projection';
    const gameRoot=path.join(root,'roblox-games',gameId);
    fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
    fs.writeFileSync(path.join(gameRoot,'server','Game.server.luau'),'local function attackEnemy() return true end\n','utf8');
    writeStudioDesign(root,gameId,{
      identity:'post F9 Roblox action game',
      coreFun:'attack timing',
      coreLoop:['start','attack','reward'],
      multiplayerMode:'SINGLE'
    });
    const sourceRevision='b'.repeat(40);
    const projects=collectProjects(
      {projects:[]},
      {games:[
        {id:gameId,name:'Post F9 Projection',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',robloxProjectPath:`roblox-games/${gameId}`},
        {id:'other-post-f9-peer',name:'Peer',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',robloxProjectPath:'roblox-games/other-post-f9-peer'}
      ]},
      root,
      {items:[{
        gameId,gameName:'Post F9 Projection',status:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
        selectedPlatform:'ROBLOX',robloxProjectPath:`roblox-games/${gameId}`,
        robloxSourceCommit:sourceRevision,
        currentStep:'POST_F9_CONTINUOUS_EVOLUTION',
        canonicalState:'F9_VERIFIED_DEVELOPMENT_CONTINUOUS_EVOLUTION',
        robloxFinalReviewPassed:true,
        robloxFinalReviewPassedAt:'2026-10-03T00:00:00Z',
        robloxF9ReleaseRegressionEvidence:{
          sourceRevision,
          artifactIdentity:'sha256:'+'c'.repeat(64)
        }
      }]}
    );
    const project=projects.find(row=>row.gameId===gameId&&row.engine==='roblox');
    assert.ok(project);
    assert.equal(project.queueRobloxFinalReviewPassed,true);
    assert.equal(project.queueRobloxF9SourceRevision,sourceRevision);
    assert.equal(project.queueRobloxPostF9ContinuousEvolution,true);

    const peer={gameId:'peer',engine:'roblox',releaseState:'development-confirmed',progress:100};
    assert.ok(projectSort(project,peer)<0,'exact post-F9 Roblox continuation must outrank ordinary backlog');
  }finally{
    fs.rmSync(root,{recursive:true,force:true});
  }
});

test('existing game flow keeps its inventory-seeded decisions while file discovery stays outside gameplay identity',()=>{
  const baseline={content:{identity:'탐험 생존',coreLoop:['채집','제작','탐험']}};
  const query={gameId:'library-flow-seed-regression',genre:'ACTION_SURVIVAL_ROGUELITE',baseline};
  const reference=buildGameFlowArchitecture({...query,inventory:[]});
  const pick=row=>JSON.stringify({returnMode:row.returnStructure.selectedMode,failure:row.failureModel.modes,victory:row.victoryModel.modes});
  const variants=Array.from({length:24},(_,i)=>buildGameFlowArchitecture({
    ...query,inventory:[{path:'roblox-games/library-flow-seed-regression/client/Scene'+i+'.luau',label:'Scene'+i}]
  }));
  assert.ok(variants.some(row=>pick(row)!==pick(reference)),'explicit inventory contract must retain its previous deterministic routing');
  assert.deepEqual(buildGameFlowArchitecture({...query,inventory:[]}).returnStructure,reference.returnStructure);
});

test('studio build-up task carries concept-matched survival systems and reusable library hints',()=>{
  const root=tempRepo();
  const gameId='survival-flow-systems';
  const source=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(source,'client'),{recursive:true});
  fs.mkdirSync(path.join(source,'server'),{recursive:true});
  fs.mkdirSync(path.join(source,'shared'),{recursive:true});
  fs.writeFileSync(path.join(source,'client','Game.client.luau'),'local ui = {}\n','utf8');
  fs.writeFileSync(path.join(source,'server','Game.server.luau'),'local world = {}\n','utf8');
  fs.writeFileSync(path.join(source,'shared','GameConfig.luau'),'return {}\n','utf8');
  fs.mkdirSync(path.join(root,'assets'),{recursive:true});
  fs.writeFileSync(path.join(root,'assets','inventory-equipment.js'),'export const inventory = {};\n','utf8');
  fs.writeFileSync(path.join(root,'assets','crafting-recipes.js'),'export const recipes = {};\n','utf8');
  writeStudioDesign(root,gameId,{
    identity:'야생에서 채집하고 제작해 거점을 세우는 생존 게임',
    coreFun:'자원과 위험을 읽고 제작과 하우징으로 다음 탐험 선택을 확장한다.',
    coreLoop:['자원과 위험 지역을 고른다','채집한 재료로 도구를 제작한다','하우징과 거점을 확장한다','더 위험한 지역을 탐험한다'],
    progressionDirection:'새 제작법과 거점 기능이 새로운 생존 전략과 지역을 연다.'
  });
  const project={gameId,name:'Survival Flow Systems',genre:'ACTION_SURVIVAL_ROGUELITE',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(task);
  const ids=new Set(task.systemRequirements.filter(row=>row.stage==='REQUIRED').map(row=>row.id));
  for(const id of ['GATHERING_RESOURCE','INVENTORY_EQUIPMENT','CRAFTING','HOUSING_BUILDING','THREAT_ECOLOGY'])assert.ok(ids.has(id),id);
  assert.ok(task.systemRequirements.some(row=>(row.reusableLibraryHints||[]).includes('assets/crafting-recipes.js')));
  assert.ok(task.systemRequirements.some(row=>(row.reusableLibraryHints||[]).includes('assets/inventory-equipment.js')));
  assert.ok(task.systemInterconnectionChains.includes('GATHERING_RESOURCE->CRAFTING->HOUSING_BUILDING'));
  assert.match(task.goal,/FLOW_SYSTEM_BLUEPRINT=/);
  assert.match(task.goal,/CURRENT_GAME_SOURCE_INVENTORY=/);
  assert.match(task.goal,/Game\.client\.luau/);
  assert.match(task.goal,/Game\.server\.luau/);
  assert.match(task.goal,/LIBRARY_PATH_CHECK=/);
  assert.match(task.goal,/"responsibleSourceFingerprints":\[\{"path":"roblox-games\/survival-flow-systems\//);
  assert.match(task.goal,/"path":"assets\/inventory-equipment\.js","bytes":\d+,"sha256":"[0-9a-f]{64}"/);
  assert.match(task.goal,/"path":"assets\/crafting-recipes\.js","bytes":\d+,"sha256":"[0-9a-f]{64}"/);
  assert.match(task.goal,/"found":\[[^\]]*"assets\/inventory-equipment\.js"/);
  assert.match(task.goal,/"found":\[[^\]]*"assets\/crafting-recipes\.js"/);
  assert.match(task.goal,/"missing":\[/);
  assert.doesNotMatch(task.goal,/동일 이름이어도 자동으로 덮어쓴다/);
  assert.match(task.goal,/생존은 채집→제작→하우징\/장비→탐험\/위험/);
  assert.ok(task.evidence.includes('flow-system-blueprint:v1'));
  assert.equal(task.studioQualityEvolution.flowSystemProfile,'ACTION_SURVIVAL_ROGUELITE');
  assert.ok(task.studioQualityEvolution.flowRequiredSystemCount>=8);
  assert.equal(task.studioQualityEvolution.flowSystemExistingLibraryFirst,true);
  assert.equal(task.studioQualityEvolution.flowSystemShadowAuthorityForbidden,true);
  // 다른 디렉터리에 연결된 소스와 라이브러리 링크는 내부 재사용 증거로 채택하지 않는다.
  const externalSource=path.join(root,'untrusted-client.luau');
  const externalLibrary=path.join(root,'untrusted-library.js');
  fs.writeFileSync(externalSource,'local privateState = true\n','utf8');
  fs.writeFileSync(externalLibrary,'export const privateKey = true;\n','utf8');
  fs.symlinkSync(externalSource,path.join(source,'client','Untrusted.client.luau'));
  fs.unlinkSync(path.join(root,'assets','crafting-recipes.js'));
  fs.symlinkSync(externalLibrary,path.join(root,'assets','crafting-recipes.js'));
  const guarded=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(guarded);
  assert.doesNotMatch(guarded.goal,/Untrusted\.client\.luau/);
  const match=guarded.goal.match(/LIBRARY_PATH_CHECK=(\{.+?\})\. 실제 소스/s);
  assert.ok(match,'expected existing library evidence in normal build-up goal');
  const evidence=JSON.parse(match[1]);
  assert.ok(evidence.missing.includes('assets/crafting-recipes.js'));
  assert.ok(evidence.found.includes('assets/inventory-equipment.js'));
  assert.ok(evidence.sourceFingerprints.every(row=>row.path!=='assets/crafting-recipes.js'));
  assert.equal(guarded.studioQualityEvolution.flowSystemProfile,task.studioQualityEvolution.flowSystemProfile);
});


test('package asset failure reaches the existing Roblox buildup with asset-preservation instructions and rejects stale or unverified evidence',()=>{
  const root=tempRepo(),gameId='package-asset-repair',source='a'.repeat(40);
  const gameRoot=path.join(root,'roblox-games',gameId);
  for(const dir of ['server','client','shared'])fs.mkdirSync(path.join(gameRoot,dir),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server','Game.server.luau'),'local state = {}\nfunction resolvePrimaryAction(player) state.last=player end\n');
  fs.writeFileSync(path.join(gameRoot,'client','Game.client.luau'),'function dispatchPrimaryAction() return true end\n');
  fs.writeFileSync(path.join(gameRoot,'shared','GameConfig.luau'),'return {RoundSeconds=90}\n');
  const designFile=writeStudioDesign(root,gameId);
  const baseline=JSON.parse(fs.readFileSync(designFile,'utf8'));
  const assetLibrary={version:1,assets:[]};
  fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify(assetLibrary,null,2)+'\n');
  execFileSync('git',['init'],{cwd:root,stdio:'ignore'});
  execFileSync('git',['config','user.email','test@example.com'],{cwd:root});
  execFileSync('git',['config','user.name','test'],{cwd:root});
  execFileSync('git',['add','.'],{cwd:root});
  execFileSync('git',['commit','-m','package repair fixture'],{cwd:root,stdio:'ignore'});
  const sourceTreeSha=execFileSync('git',['rev-parse',`HEAD:roblox-games/${gameId}`],{cwd:root,encoding:'utf8'}).trim();
  const assetRepairContext=robloxPackageAssetRepairContext({assetLibrary,baseline});
  const catalog={games:[{id:gameId,name:'Package Asset Repair',productionClass:'DEVELOPMENT_CONFIRMED',lifecycleState:'ACTIVE',robloxProjectPath:'roblox-games/'+gameId}]};
  const hint='Repair game-side bindings only; preserve the internal asset library and all asset files.';
  const fallback={mode:'GAME_SOURCE_BINDINGS_ONLY',preserveInternalAssetLibrary:true,preserveAssetFiles:true,allowAssetLibraryWrites:false,requireActualNativeConsumption:true};
  const evidence={
    gameId,sourceRevision:source,artifactIdentity:null,authority:'roblox-package-asset-binding-failure',
    assetThreshold:{pass:false,blockers:['ROBLOX_PACKAGE_ASSET_FAMILY_NOT_ACTUALLY_BOUND:MATERIAL'],runtimeVerified:false,productionVerified:false,
      familyResults:[{family:'MATERIAL',responsibleFiles:['server/Game.server.luau','client/Game.client.luau','../other-game/server/Game.server.luau','shared/../../assets/library.luau','assets/library.luau']}]},
    sourceTreeSha,assetRepairContext,
    assetRepairPolicy:fallback,repairSurfaces:['INTERNAL_ASSET_SOURCE_BINDING'],
    qualityFailureKinds:['ROBLOX_INTERNAL_ASSET_SOURCE_BINDING_TRACE_REQUIRED'],
    qualityFailureDetails:[{id:'ROBLOX_INTERNAL_ASSET_SOURCE_BINDING_TRACE_REQUIRED',repairSurface:'INTERNAL_ASSET_SOURCE_BINDING',priority:'P0',hint}]
  };
  const item={
    gameId,productionClass:'DEVELOPMENT_CONFIRMED',status:'ACTIVE',selectedPlatform:'ROBLOX',targetPlatform:'ROBLOX',robloxProjectPath:'roblox-games/'+gameId,
    currentStep:'TARGET_PLATFORM_TECHNICAL_VALIDATION',canonicalState:'TARGET_PLATFORM_REPAIR_REQUIRED',
    robloxSourceCommit:source,robloxBuildArtifactIdentity:'sha256:'+'b'.repeat(64),robloxBuildOrPackagePassed:false,
    robloxQualityBuildUpRequired:true,robloxQualityBuildUpSourceRevision:source,robloxQualityFailureClass:'INTERNAL_ASSET_SOURCE_BINDING',
    robloxQualityBuildUpEvidence:evidence
  };
  for(const patch of [{sourceRevision:'c'.repeat(40)},{gameId:'another-game'},{authority:'unknown'},
    {artifactIdentity:'sha256:'+'b'.repeat(64)},{assetThreshold:{pass:true,blockers:['missing']}},
    {assetThreshold:{pass:false,blockers:[]}},{assetThreshold:{pass:false,blockers:[' ']}}]){
    const project=collectProjects({projects:[]},catalog,root,{items:[{...item,robloxQualityBuildUpEvidence:{...evidence,...patch}}]}).find(row=>row.gameId===gameId&&row.engine==='roblox');
    assert.equal(project.queueRobloxQualityBuildUpEvidence,null);
  }
  const stale=collectProjects({projects:[]},catalog,root,{items:[{...item,robloxSourceCommit:'d'.repeat(40)}]}).find(row=>row.gameId===gameId&&row.engine==='roblox');
  assert.equal(stale.queueRobloxQualityBuildUpRequired,false);
  assert.equal(stale.queueRobloxQualityBuildUpEvidence,null);

  fs.writeFileSync(path.join(root,'UNRELATED.md'),'unrelated main advance\n');
  execFileSync('git',['add','UNRELATED.md'],{cwd:root});
  execFileSync('git',['commit','-m','unrelated main advance'],{cwd:root,stdio:'ignore'});
  const unrelated=collectProjects({projects:[]},catalog,root,{items:[item]}).find(row=>row.gameId===gameId&&row.engine==='roblox');
  assert.equal(unrelated.queueRobloxQualityBuildUpRequired,true,'unrelated main movement must not clear an exact game-tree repair');
  assert.equal(unrelated.queueRobloxQualityBuildUpEvidence?.authority,evidence.authority);

  const result=planVibe2AutonomousTasks({
    status:{projects:[]},catalog,developmentQueue:{items:[item]},queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0
  });
  const task=result.tasks.find(row=>row.gameId===gameId&&row.buildUpDirective?.playtestRuntimeFindings?.studioQualityFailure?.authority===evidence.authority);
  assert.ok(task,'package failure must reach an actual existing BUILD_UP task');
  const failure=task.buildUpDirective.playtestRuntimeFindings.studioQualityFailure;
  assert.equal(failure.sourceRevision,source);
  assert.equal(failure.artifactIdentity,null,'a prior package artifact must not be attributed to a pre-package failure');
  assert.deepEqual(failure.assetRepairPolicy,fallback);
  assert.equal(failure.assetThreshold.pass,false);
  assert.equal(failure.runtimeVerified,false);
  assert.equal(failure.productionVerified,false);
  assert.equal(task.buildUpDirective.playtestRuntimeFindings.runtimePassed,false);
  assert.equal(task.buildUpDirective.playtestRuntimeFindings.runtimeObserved,false);
  assert.equal(task.buildUpDirective.effectivenessMeasurement.previousGeneration.runtimeObserved,false);
  assert.equal(task.buildUpDirective.autonomousContentExpansion.executionMode,'CAUSAL_REPAIR_FIRST_KEEP_EXPANSION_CONTEXT');
  assert.equal(task.buildUpNextAction,'CAUSAL_REPAIR');
  assert.ok(task.goal.includes(hint));
  assert.ok(task.goal.includes(fallback.mode));
  assert.ok(task.responsibleFiles.includes(`roblox-games/${gameId}/server/Game.server.luau`));
  assert.ok(task.responsibleFiles.includes(`roblox-games/${gameId}/client/Game.client.luau`));
  assert.ok(task.responsibleFiles.every(file=>!file.includes('..')&&!file.includes('assets/library.luau')));

  // 이미 대기 중인 작업에도 새 실패의 실제 책임 파일을 전달해야 한다.
  // 지시문만 수리로 바꾸고 쓰기 범위를 옛 공용 설정에 묶으면 수리가 불가능하다.
  const queuedRepair={...task,id:gameId+'-queued-repair',status:'queued',
    responsibleFiles:[`roblox-games/${gameId}/shared/GameConfig.luau`],
    studioQualityEvolution:{...task.studioQualityEvolution,focusPillar:'STABILITY'},
    buildUpDirective:{...task.buildUpDirective,primaryFocus:'STABILITY',
      responsibleSystemsAndFiles:{...task.buildUpDirective.responsibleSystemsAndFiles,
        files:[`roblox-games/${gameId}/shared/GameConfig.luau`]},
      playtestRuntimeFindings:{...task.buildUpDirective.playtestRuntimeFindings,studioQualityFailure:null}}};
  const refreshedPlan=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue:{items:[item]},
    queue:{maxConcurrentTasks:20,tasks:[queuedRepair]},repoRoot:root,maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0});
  const refreshedTask=refreshedPlan.queue.tasks.find(row=>row.id===queuedRepair.id);
  assert.ok(refreshedTask);
  for(const file of [`roblox-games/${gameId}/server/Game.server.luau`,`roblox-games/${gameId}/client/Game.client.luau`]){
    assert.ok(refreshedTask.responsibleFiles.includes(file),'queued repair must be allowed to edit its diagnosed owner: '+file);
    assert.ok(refreshedTask.buildUpDirective.responsibleSystemsAndFiles.files.includes(file));
  }
  assert.ok(refreshedTask.responsibleFiles.every(file=>!file.includes('..')&&!file.includes('assets/library.luau')));
  // [재사용 지시 갱신] 같은 소스의 새 실패는 이전 P1 품질 아이디어를 그대로 실행시키면 안 된다.
  const refreshedQuality=refreshedTask.buildUpDirective.robloxHolisticQualityPlan;
  assert.equal(refreshedQuality.autonomousWorkUnit.mode,'REPAIR_CURRENT_CAUSAL_FAILURE_FIRST');
  assert.equal(refreshedQuality.autonomousWorkUnit.priority,'P0');
  assert.equal(refreshedQuality.autonomousWorkUnit.verifiedRuntime,false);
  assert.equal(refreshedQuality.autonomousWorkUnit.workScope.writableScopeExpanded,false);
  for(const file of [`roblox-games/${gameId}/server/Game.server.luau`,`roblox-games/${gameId}/client/Game.client.luau`])
    assert.ok(refreshedQuality.autonomousWorkUnit.sourceFiles.includes(file),'new failure must select real game owner: '+file);
  const repeatedPlan=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue:{items:[item]},
    queue:refreshedPlan.queue,repoRoot:root,maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0});
  const repeatedTask=repeatedPlan.queue.tasks.find(row=>row.id===queuedRepair.id);
  assert.deepEqual(repeatedTask.responsibleFiles,refreshedTask.responsibleFiles,'replanning must not duplicate repair owners');
  const runningPlan=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue:{items:[item]},
    queue:{maxConcurrentTasks:20,tasks:[{...queuedRepair,status:'running'}]},repoRoot:root,
    maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0});
  assert.deepEqual(runningPlan.queue.tasks.find(row=>row.id===queuedRepair.id).responsibleFiles,
    queuedRepair.responsibleFiles,'a running worker must retain its reserved file scope');

  const outsideFile=path.join(root,'outside.luau');
  fs.writeFileSync(outsideFile,'return {}\n');
  fs.symlinkSync(outsideFile,path.join(gameRoot,'shared','Outside.luau'));
  const linkedEvidence={...evidence,assetThreshold:{...evidence.assetThreshold,
    familyResults:[{family:'MATERIAL',responsibleFiles:['shared/Outside.luau','server/Game.server.luau']}]}};
  const linkedPlan=planVibe2AutonomousTasks({status:{projects:[]},catalog,
    developmentQueue:{items:[{...item,robloxQualityBuildUpEvidence:linkedEvidence}]},
    queue:{maxConcurrentTasks:20,tasks:[queuedRepair]},repoRoot:root,maxConcurrentTasks:20,
    queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0});
  assert.ok(!linkedPlan.queue.tasks.find(row=>row.id===queuedRepair.id).responsibleFiles.includes(
    `roblox-games/${gameId}/shared/Outside.luau`),'repair evidence cannot widen writes through an external symlink');
  fs.unlinkSync(path.join(gameRoot,'shared','Outside.luau'));

  const contractEvidence={...evidence,authority:'roblox-source-static-contract-failure',assetThreshold:undefined,
    staticContract:{pass:false,blockers:['CONFIG_PLAY_MODE_PROFILE_REQUIRED','SERVER_COOP_SHARED_OBJECTIVE_REQUIRED']},
    qualityFailureKinds:['CONFIG_PLAY_MODE_PROFILE_REQUIRED','SERVER_COOP_SHARED_OBJECTIVE_REQUIRED']};
  const contractItem={...item,robloxQualityFailureClass:'SOURCE_CONTRACT',robloxQualityBuildUpEvidence:contractEvidence};
  const contractResult=planVibe2AutonomousTasks({status:{projects:[]},catalog,developmentQueue:{items:[contractItem]},
    queue:{maxConcurrentTasks:20,tasks:[]},repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0});
  const contractTask=contractResult.tasks.find(row=>row.gameId===gameId&&row.buildUpDirective?.playtestRuntimeFindings?.studioQualityFailure?.authority===contractEvidence.authority);
  assert.ok(contractTask,'static contract failure must reach actual existing Vibe source repair');
  assert.deepEqual(contractTask.buildUpDirective.playtestRuntimeFindings.studioQualityFailure.staticContract,contractEvidence.staticContract,
    'the source worker must receive the exact failed static contract and blockers');
  assert.equal(contractTask.buildUpDirective.playtestRuntimeFindings.runtimeObserved,false);
  assert.equal(contractTask.buildUpNextAction,'CAUSAL_REPAIR');
  for(const owner of ['server','client','shared'])assert.ok(contractTask.responsibleFiles.includes(`roblox-games/${gameId}/${owner}/${owner==='shared'?'GameConfig':'Game.'+owner}.luau`));

  fs.appendFileSync(path.join(gameRoot,'server','Game.server.luau'),'\n-- completed repair changed the exact game source tree\n');
  execFileSync('git',['add',`roblox-games/${gameId}/server/Game.server.luau`],{cwd:root});
  execFileSync('git',['commit','-m','complete exact package repair'],{cwd:root,stdio:'ignore'});
  const repaired=collectProjects({projects:[]},catalog,root,{items:[item]}).find(row=>row.gameId===gameId&&row.engine==='roblox');
  assert.equal(repaired.queueRobloxQualityBuildUpRequired,false,'old package repair identity must expire after the exact game source tree changes');
  assert.equal(repaired.queueRobloxQualityBuildUpEvidence,null);
  const repairedPlan=planVibe2AutonomousTasks({
    status:{projects:[]},catalog,developmentQueue:{items:[item]},queue:{maxConcurrentTasks:20,tasks:[]},
    repoRoot:root,maxConcurrentTasks:20,queueMaxConcurrentTasks:20,planningBacklogTarget:5,planningBacklogMinimum:0
  });
  assert.equal(
    repairedPlan.tasks.some(row=>row.gameId===gameId&&row.buildUpDirective?.playtestRuntimeFindings?.studioQualityFailure?.authority===evidence.authority),
    false,
    'a completed exact package repair must not be scheduled a second time from stale runtime evidence'
  );
});



test('current-use internal motion planning accepts dynamically source-bound consumers',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'motion-source-consumer-'));
  try{
    fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
    fs.mkdirSync(path.join(root,'roblox-games','horror-escape-room','client'),{recursive:true});
    fs.mkdirSync(path.join(root,'assets','roblox','world-ghosts','motions','yurei'),{recursive:true});
    fs.mkdirSync(path.join(root,'assets','roblox','world-ghosts'),{recursive:true});
    fs.writeFileSync(path.join(root,'company-learning','platform-release-roadmap.json'),JSON.stringify({
      assetProductionParallelContract:{parallelism:{internalAssetFocus:{enabled:true,gameId:'horror-escape-room',requireCurrentGameUse:true}}}
    }));
    fs.writeFileSync(path.join(root,'game-catalog.json'),JSON.stringify({games:[{
      id:'horror-escape-room',lifecycleState:'ACTIVE',productionClass:'DEVELOPMENT_CONFIRMED',
      robloxProjectPath:'roblox-games/horror-escape-room'
    }]}));
    fs.writeFileSync(path.join(root,'assets','roblox','world-ghosts','GhostSkinFactory.luau'),'return {}');
    fs.writeFileSync(path.join(root,'roblox-games','horror-escape-room','default.project.json'),JSON.stringify({
      tree:{ReplicatedStorage:{WorldGhostSkins:{GhostSkinFactory:{$path:'../../assets/roblox/world-ghosts/GhostSkinFactory.luau'}}}}
    }));
    const clientSource=path.join(root,'roblox-games','horror-escape-room','client','Game.client.luau');
    // 실제 호출이 없는 문자열 선언은 바인딩 증거가 아니다.
    fs.writeFileSync(clientSource,'local map={YUREI="yurei"}');
    fs.writeFileSync(path.join(root,'assets','roblox','world-ghosts','motions','yurei','init.luau'),
      'local Motion={}\nMotion.AssetId = "yurei"\nfunction Motion.walk(form,bones,time)\n local state="walk"\n return {}\nend\nreturn Motion\n');
    fs.writeFileSync(path.join(root,'company-asset-library.json'),JSON.stringify({assets:[
      {id:'roblox-world-ghost-skins-v1',packId:'roblox-world-ghost-skins-v1',family:'CREATURE',sourceFiles:['assets/roblox/world-ghosts/GhostSkinFactory.luau'],license:'project-original'},
      {id:'roblox-world-ghost-yurei',packId:'roblox-world-ghost-skins-v1',family:'CREATURE',skinId:'yurei',sourceFiles:['assets/roblox/world-ghosts/GhostSkinFactory.luau'],intendedConsumerGameIds:['horror-escape-room'],license:'project-original'}
    ]}));
    const project={gameId:'horror-escape-room',engine:'roblox',releaseState:'development-confirmed'};
    assert.equal(findSafeTasks(project,root,{tasks:[]}).length,0,'unconsumed identity literal must not count as current library use');
    fs.writeFileSync(clientSource,"local StudioAssets={Families={CREATURE={\"yurei\"}}}\nlocal function hasStudioAssetAtom(family,atom)\n return table.find(StudioAssets.Families[family] or {},atom)~=nil\nend\nlocal currentGhost=hasStudioAssetAtom(\"CREATURE\",\"yurei\")\n");
    const tasks=findSafeTasks(project,root,{tasks:[]});
    assert.equal(tasks.length,1);
    assert.equal(tasks[0].id,'internal-motion-yurei-walk-v1');
    assert.ok(tasks[0].evidence.includes('asset-current-consumer:horror-escape-room'));
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});


test('F0 source gameplay gaps request causal source repair without claiming runtime observation',()=>{
  const root=tempRepo(),gameId='f0-gameplay-repair';
  const source=path.join(root,'roblox-games',gameId);
  for(const dir of ['server','client','shared'])fs.mkdirSync(path.join(source,dir),{recursive:true});
  fs.writeFileSync(path.join(source,'server','Game.server.luau'),'local state = {}\nfunction resolvePrimaryAction(player) state.last=player end\n');
  fs.writeFileSync(path.join(source,'client','Game.client.luau'),'local input = {}\nfunction dispatchPrimaryAction() return true end\n');
  fs.writeFileSync(path.join(source,'shared','GameConfig.luau'),'return {RoundSeconds=90}\n');
  writeStudioDesign(root,gameId,{coreFun:'추격 중 타이밍을 읽고 주 행동으로 상대 상태를 바꾸는 재미'});
  const project={gameId,name:'F0 Gameplay Repair',engine:'roblox',releaseState:'development-confirmed',projectPath:`roblox-games/${gameId}`,
    queueRobloxQualityBuildUpRequired:true,queueRobloxQualityBuildUpSourceRevision:'a'.repeat(40),
    queueRobloxQualityBuildUpEvidence:{authority:'roblox-f0-gameplay-product-readiness-failure',sourceRevision:'a'.repeat(40),
      qualityFailureKinds:['MISSING_GAMEPLAY_CAPABILITY:WORLD'],repairSurfaces:['WORLD_MAP'],
      qualityFailureDetails:[{id:'MISSING_GAMEPLAY_CAPABILITY:WORLD',repairSurface:'WORLD_MAP',observed:{implemented:false}}]}};
  const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(task);
  assert.equal(task.buildUpNextAction,'CAUSAL_REPAIR');
  assert.equal(task.studioQualityEvolution.phase,'REPAIR');
  assert.equal(task.buildUpDirective.playtestRuntimeFindings.runtimeObserved,false);
  assert.equal(task.buildUpDirective.playtestRuntimeFindings.runtimePassed,false);
  assert.equal(task.buildUpDirective.effectivenessMeasurement.previousGeneration.runtimeObserved,false);
  assert.match(task.buildUpDirective.nextActionDecision.reason,/F0 design-bound gameplay gaps/);
});

// CC0 액션 교체: 개발 중 웹 전체가 기존 작업으로 생성되고 보류·폐기·중복은 제외된다.
test('owner CC0 action replacement covers active Web games through the existing planner without fabricated completion',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'web-cc0-motion-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
 policy.ownerCanonicalRules.rule5.enabled=false; // 이전 웹 전용 지시의 호환 경로도 유지한다.
 fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
 fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify(policy));
 const games=['first','second','retired'].map(id=>({id,lifecycleState:'ACTIVE',canonical:{sources:{web:{state:id==='retired'?'PERMANENTLY_REMOVED_REJECTED_TEST':'ACTIVE'}}}}));
 fs.writeFileSync(path.join(root,'game-catalog.json'),JSON.stringify({games}));
 for(const game of games){
  const dir=path.join(root,'web-games',game.id);fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'index.html'),'<canvas id="world"></canvas><script type="module" src="world3d.mjs"></script>');
  fs.writeFileSync(path.join(dir,'world3d.mjs'),'export function render(state){ return state; }');
 }
 for(const id of ['first','second']){
  const project={gameId:id,engine:'web',projectPath:'web-games/'+id,releaseState:'development-confirmed'};
  const motion=findWebPresentationQualityTask(project,root,{tasks:[]});
  assert.equal(motion.id,id+'-web-cc0-action-motion-v1');
  assert.equal(motion.ownerDirective,true);assert.equal(motion.speculativeEligible,false);
  assert.ok(motion.responsibleFiles.includes('web-games/'+id+'/world3d.mjs'));
  assert.match(motion.goal,/CC0 라이선스·원본 SHA256/);assert.match(motion.goal,/모바일/);
  assert.ok(!motion.evidence.includes('runtime-pass'));
  const duplicate=findWebPresentationQualityTask(project,root,{tasks:[{...motion,status:'queued'}]});
  assert.notEqual(duplicate?.id,motion.id);
  const first=findSafeTasks(project,root,{tasks:[]})[0];assert.equal(first.id,id+'-existing-web-assessment-v1');
  const afterAssessment=findSafeTasks(project,root,{tasks:[{...first,status:'verified'}]})[0];
  assert.equal(afterAssessment.id,id+'-web-startup-spatial-repair-v1');
  assert.ok(afterAssessment.responsibleFiles.includes('web-games/'+id+'/world3d.mjs'));
 }
 const retired=findWebPresentationQualityTask({gameId:'retired',engine:'web',projectPath:'web-games/retired',releaseState:'development-confirmed'},root,{tasks:[]});
 assert.notEqual(retired?.id,'retired-web-cc0-action-motion-v1');
 assert.equal(findWebPresentationQualityTask({gameId:'first',engine:'roblox',projectPath:'roblox-games/first',releaseState:'development-confirmed'},root,{tasks:[]}),null);
});

test('all-platform library CC0 replacement uses registered responsible sources and keeps held targets pending',t=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'all-cc0-plan-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
 const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
 const focus=policy.developmentLifecycleMachine?.focusedDevelopmentCaretakers;
 const nonFocusedHold=focus?.enabled===true&&focus.completionPursuit?.nonFocusedDevelopmentContinues===false
   &&!focus.ownerFocusedGameIds?.includes('demo');
 fs.mkdirSync(path.join(root,'company-learning'),{recursive:true});
 fs.writeFileSync(path.join(root,'company-learning/platform-release-roadmap.json'),JSON.stringify(policy));
 fs.writeFileSync(path.join(root,'game-catalog.json'),JSON.stringify({games:[{id:'demo',lifecycleState:'ACTIVE'}]}));
 for(const [engine,file] of [['web','web-games/demo/index.html'],['roblox','roblox-games/demo/client/Game.client.luau'],['unity','unity-games/demo/Assets/Scripts/RuntimeBootstrap.cs']]){
  fs.mkdirSync(path.dirname(path.join(root,file)),{recursive:true});fs.writeFileSync(path.join(root,file),'original presentation source');
  const project={gameId:'demo',engine,projectPath:engine==='unity'?'unity-games/demo':engine==='roblox'?'roblox-games/demo':'web-games/demo',releaseState:'development-confirmed'};
  const next=findPresentationQualityTask(project,root,{tasks:[]});
  if(engine==='unity'||nonFocusedHold){
   // [집중 개발 격리] 승인되지 않은 demo 게임에는 CC0 에셋 작업 권한도 주지 않는다.
   assert.ok(!next?.evidence?.includes('owner-library-cc0-replacement:v1'),'held target must not be resumed');
   if(nonFocusedHold)assert.notEqual(next?.id,'demo-'+engine+'-library-cc0-replacement-v1');
  }else{
   assert.equal(next.id,'demo-'+engine+'-library-cc0-replacement-v1');
   assert.equal(next.ownerDirective,true);assert.ok(next.responsibleFiles.includes(file));
   assert.match(next.goal,/CC0 라이선스·원본 SHA256/);assert.match(next.goal,/같은 빌드/);
   assert.match(next.goal,/부족한 자산은 기존 공급 요구/);
   const duplicate=findPresentationQualityTask(project,root,{tasks:[{...next,status:'verified'}]});
   assert.notEqual(duplicate?.id,next.id);
  }
  assert.equal(fs.readFileSync(path.join(root,file),'utf8'),'original presentation source');
 }
});

// The 2D → WebGL 3D path is design-gated and never misrouted through Unity Web.
test('registered general web games stay in HTML JavaScript WebGL lane after design QA',()=>{
  const planner=fs.readFileSync('tools/vibe2-auto-planner.mjs','utf8');
  assert.match(planner,/game\.ownerWebIntakeEngine==='HTML_CSS_JAVASCRIPT'/);
  assert.match(planner,/game\.web3dRedevelopmentRequired===true/);
  assert.match(planner,/verifiedGeneralWebDesign=generalWebSourceIntake&&Boolean\(latestVerifiedDesign\(repoRoot,id\)\)/);
  assert.match(planner,/targetWebEngine:generalWebSourceIntake\?'HTML_CSS_JAVASCRIPT_WEBGL'/);
  const workflow=fs.readFileSync('.github/workflows/company-seed-design-runtime.yml','utf8');
  assert.match(workflow,/- 'web-games\/\*\*'/);
  assert.match(workflow,/Discover normal web engine games before design auto-enrollment/);
});


// [자동 웹게임 반복] 실제 원본 개발 세대가 생성·중복 억제·인과 수리 후 계속되는지 검증한다.
test('active web games repeat verified source development; failed generations repair first',()=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'web-autonomous-loop-'));
 try{
  const id='cozy-loop',base=path.join(root,'web-games',id);
  fs.mkdirSync(base,{recursive:true});
  fs.writeFileSync(path.join(base,'index.html'),'<canvas id="game"></canvas><script type="module" src="./game-v3.js"></script>');
  fs.writeFileSync(path.join(base,'game-v3.js'),'export const state={};\n');
  const project={gameId:id,name:'Cozy Loop',engine:'web',target:'web',
    releaseState:'development-confirmed',projectPath:'web-games/'+id,source:'catalog'};
  const item=(id,status)=>({id,gameId:project.gameId,target:'web',department:'development',
    type:'implementation',status,sourceRoot:project.projectPath,responsibleFiles:[project.projectPath+'/game-v3.js'],
    blocker:status==='failed'?'MOBILE_SAVE_REGRESSION':null});
  const legacyFailure=findWebRecurringBuildUpTask(project,root,{tasks:[{
    id:'cozy-loop-existing-web-assessment-v1',gameId:id,target:'web',
    department:'development',type:'implementation',status:'failed',
    blocker:'INITIAL_WEB_RUNTIME_FAILURE',sourceRoot:project.projectPath
  }]});
  assert.match(legacyFailure.goal,/WEB_CAUSAL_REPAIR/);
  assert.match(legacyFailure.goal,/INITIAL_WEB_RUNTIME_FAILURE/);
  const first=findWebRecurringBuildUpTask(project,root,{tasks:[]});
  assert.equal(first.id,id+'-web-autonomous-build-up-v1');
  assert.deepEqual(first.responsibleFiles,[project.projectPath+'/game-v3.js']);
  assert.match(first.goal,/WEB_AUTONOMOUS_BUILD_UP/);
  assert.ok(first.evidence.includes('web-autonomous-recurring-build-up:v1'));
  assert.equal(findWebRecurringBuildUpTask(project,root,{tasks:[item(first.id,'queued')]}),null,
    'must not create the next generation while its predecessor is running');
  const second=findWebRecurringBuildUpTask(project,root,{tasks:[item(first.id,'verified')]});
  assert.equal(second.id,id+'-web-autonomous-build-up-v2');
  assert.match(second.goal,/PROGRESSION/);
  const repaired=findWebRecurringBuildUpTask(project,root,{tasks:[
    item(first.id,'verified'),item(second.id,'failed')
  ]});
  assert.equal(repaired.id,id+'-web-autonomous-build-up-v3');
  assert.match(repaired.goal,/WEB_CAUSAL_REPAIR/);
  assert.match(repaired.goal,/MOBILE_SAVE_REGRESSION/);
  assert.equal(repaired.priority,'high');
  const afterRepair=findWebRecurringBuildUpTask(project,root,{tasks:[
    item(first.id,'verified'),item(second.id,'failed'),{...item(repaired.id,'verified'),goal:repaired.goal}
  ]});
  assert.equal(afterRepair.id,id+'-web-autonomous-build-up-v4');
  assert.match(afterRepair.goal,/PROGRESSION/);
  assert.equal(findWebRecurringBuildUpTask({...project,engine:'roblox'},root,{tasks:[]}),null);
  assert.equal(findWebRecurringBuildUpTask({...project,releaseState:'reviewing'},root,{tasks:[]}),null);
  assert.equal(findWebRecurringBuildUpTask({...project,projectPath:'web-games/../evil'},root,{tasks:[]}),null);
 }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('catalog existing web sources continue even when legacy archive flag is false; stopped games are isolated',()=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'web-active-loop-'));
 try{
  for(const id of ['live-a','live-b','stopped-c']){
   const dir=path.join(root,'web-games',id);
   fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(path.join(dir,'index.html'),'<canvas></canvas>');
  }
  const games=[
   {id:'live-a',productionClass:'DEVELOPMENT_CONFIRMED',webPath:'/web-games/live-a/',
    hasWebArchive:false,lifecycleState:'ACTIVE'},
   {id:'live-b',productionClass:'RELEASE_CONFIRMED',webPath:'/web-games/live-b/',
    hasWebArchive:true,homepageWebPlayable:true,lifecycleState:'ACTIVE'},
   {id:'stopped-c',productionClass:'DEVELOPMENT_CONFIRMED',webPath:'/web-games/stopped-c/',
    hasWebArchive:true,lifecycleState:'OWNER_STOPPED',ownerDevelopmentStopped:true},
   {id:'paused-d',productionClass:'DEVELOPMENT_CONFIRMED',webPath:'/web-games/paused-d/',
    hasWebArchive:true,lifecycleState:'PAUSED'}
  ];
  const rows=collectProjects({projects:[]},{games},root,{items:[]});
  assert.ok(rows.some(p=>p.gameId==='live-a'&&p.engine==='web'));
  assert.ok(rows.some(p=>p.gameId==='live-b'&&p.engine==='web'));
  assert.ok(!rows.some(p=>p.gameId==='stopped-c'||p.gameId==='paused-d'));
  assert.equal(findWebRecurringBuildUpTask(rows.find(p=>p.gameId==='live-b'&&p.engine==='web'),root,{tasks:[]}),null,
    'released web archive is not an ordinary development target');
 }finally{fs.rmSync(root,{recursive:true,force:true});}
});

// 집중 작업은 같은 게임의 실제 파일 범위를 2개로 자르지 않는다.
test('focused Roblox build-up keeps every eligible responsibility file while ordinary work stays scoped',()=>{
  const root=tempRepo(),gameId='focused-unbounded';
  try{
    const folder=path.join(root,'roblox-games',gameId,'client');
    fs.mkdirSync(folder,{recursive:true});
    const files=Array.from({length:12},(_,index)=>'Feature'+index+'.client.luau');
    for(const file of files)fs.writeFileSync(path.join(folder,file),'local camera = workspace.CurrentCamera\nlocal view = Instance.new("Frame")\nview.Visible = true\n');
    const project={gameId,name:'집중 작업',engine:'roblox',target:'roblox',projectPath:'roblox-games/'+gameId,releaseState:'development-confirmed',existing:true};
    const focused=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
    assert.ok(focused);
    assert.equal(focused.responsibleFiles.length,files.length);
    assert.ok(files.every(file=>focused.responsibleFiles.includes('client/'+file)||focused.responsibleFiles.includes('roblox-games/'+gameId+'/client/'+file)));
    const normal=findStudioContinuousImprovementTask(project,root,{tasks:[]});
    assert.ok(normal);
    assert.ok(normal.responsibleFiles.length<=6);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

// 회귀: 웹만 기존 플레이테스트 결과와 실제 렌더 소스를 다음 자동 코딩에 전달한다.
test('web recurring evolution repairs unchanged source and owns renderer after real playtest',()=>{
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'web-real-growth-'));
 try{
  const id='web-growth',dir=path.join(root,'web-games',id);fs.mkdirSync(dir,{recursive:true});
  fs.writeFileSync(path.join(dir,'index.html'),'<script src="game.js"></script>');
  fs.writeFileSync(path.join(dir,'game.js'),'function tick(){return 1;}');
  fs.writeFileSync(path.join(dir,'world3d.mjs'),'export function render(){return 1;}');
  const project={gameId:id,engine:'web',releaseState:'development-confirmed',projectPath:'web-games/'+id};
  const first=findWebRecurringBuildUpTask(project,root,{tasks:[]});
  assert.ok(first.recurringSourceTreeFingerprint);
  assert.equal(first.autonomousEvolution.sourceMutationRequired,true);
  const unchanged=findWebRecurringBuildUpTask(project,root,{tasks:[{...first,status:'verified'}]});
  assert.match(unchanged.goal,/NO_GAME_SOURCE_DELTA_AFTER_VERIFIED_CYCLE/);
  assert.match(unchanged.goal,/WEB_CAUSAL_REPAIR/);
  const history=Array.from({length:3},(_,i)=>({id:id+'-web-autonomous-build-up-v'+(i+1),
    gameId:id,target:'web',department:'development',type:'implementation',status:'verified',goal:'implemented and tested'}));
  const graphics=findWebRecurringBuildUpTask(project,root,{tasks:history});
  assert.ok(graphics.responsibleFiles.includes('web-games/'+id+'/world3d.mjs'));
  assert.equal(graphics.autonomousEvolution.focus,'GRAPHICS_AUDIO');
  const observed={...project,queueRuntimeObserved:true,queueRuntimeEvidencePlatform:'WEB',
    queueRuntimePassed:false,queueRuntimeFailureSignature:'REAL_TOUCH_NOT_MOVING',
    queueRuntimePlaytestFinding:'joystick input produces no player movement',queueRuntimeResponsibleSource:'web-games/'+id+'/game.js'};
  assert.match(findWebRecurringBuildUpTask(observed,root,{tasks:[]}).goal,/REAL_TOUCH_NOT_MOVING/);
  const foreign=findWebRecurringBuildUpTask({...observed,queueRuntimeEvidencePlatform:'ROBLOX'},root,{tasks:[]});
  assert.doesNotMatch(foreign.goal,/REAL_TOUCH_NOT_MOVING/);
  assert.equal(foreign.autonomousEvolution.observedFeedback,false);
  assert.equal(findWebRecurringBuildUpTask({...project,ownerDevelopmentHold:true},root,{tasks:[]}),null);
  assert.equal(findWebRecurringBuildUpTask({...project,engine:'roblox'},root,{tasks:[]}),null);
 }finally{fs.rmSync(root,{recursive:true,force:true});}
});


test('tactical AI deepening stays inside verified game design and preserves balance authority',()=>{
  const root=tempRepo(),gameId='tactical-ai-only';
  const source=path.join(root,'web-games',gameId);
  fs.mkdirSync(source,{recursive:true});
  fs.writeFileSync(path.join(source,'game.js'),'function updateEnemyAI() {}','utf8');
  writeStudioDesign(root,gameId);
  const project={gameId,name:'Tactical AI Only',engine:'web',releaseState:'development-confirmed',projectPath:'web-games/'+gameId};
  const core=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
  assert.ok(core);
  assert.match(core.goal,/APPROVED_TACTICAL_AI_DEEPENING/);
  assert.match(core.goal,/집단 협동/);
  assert.match(core.goal,/체력·공격력·쿨다운·드롭·보상·밸런스 수치/);
  const progression=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PROGRESSION');
  assert.ok(progression);
  assert.doesNotMatch(progression.goal,/APPROVED_TACTICAL_AI_DEEPENING/);
  const sourceText=fs.readFileSync(new URL('../tools/vibe2-auto-planner.mjs',import.meta.url),'utf8');
  assert.match(sourceText,/추격·회피·측면 이동·협동·공격 시점의 실패/);
  assert.match(sourceText,/체력·공격력·드롭·보상·밸런스 수치·엔진 판정·저장은 변경하지 않는다/);
});

test('exact Studio MCP HUD overlap makes Vibe own the actual client and shared UI sources, not a test bypass',()=>{
  const root=tempRepo(),gameId='studio-hud-causal-repair';
  const sourceRoot=path.join(root,'roblox-games',gameId);
  for(const dir of ['client','server','shared'])fs.mkdirSync(path.join(sourceRoot,dir),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client','Game.client.luau'),'local function mountHud() return true end\n');
  fs.writeFileSync(path.join(sourceRoot,'shared','RobloxCommonUI.luau'),'local UI={}\nfunction UI.AdaptActionMenu() return true end\nreturn UI\n');
  fs.writeFileSync(path.join(sourceRoot,'server','Game.server.luau'),'return true\n');
  writeStudioDesign(root,gameId,{coreFun:'실제 플레이 중 행동 입력과 상태 읽기'});
  try{
    const source='9'.repeat(40),artifact='sha256:'+'a'.repeat(64);
    const failure={authority:'roblox-official-studio-mcp-product-quality-failure',
      sourceRevision:source,artifactIdentity:artifact,workflowRunId:40901857206,
      qualityFailureKinds:['adaptive-ui-commercial-quality'],repairSurfaces:['MOBILE_UI'],
      qualityFailureDetails:[{id:'adaptive-ui-commercial-quality',repairSurface:'MOBILE_UI',
        observed:{overlapPairs:8,largeBlockingOverlayCount:0}}]};
    const project={gameId,engine:'roblox',releaseState:'development-confirmed',projectPath:'roblox-games/'+gameId,
      queueRobloxSourceCommit:source,queueRobloxArtifactIdentity:artifact,
      queueRobloxQualityBuildUpRequired:true,queueRobloxQualityBuildUpSourceRevision:source,
      queueRobloxQualityBuildUpEvidence:failure,queueRobloxQualityFailureKinds:failure.qualityFailureKinds};
    const task=findStudioContinuousImprovementTask(project,root,{tasks:[]},'USABILITY');
    assert.ok(task);
    assert.equal(task.buildUpNextAction,'CAUSAL_REPAIR');
    assert.equal(task.studioQualityEvolution.phase,'REPAIR');
    assert.ok(task.responsibleFiles.includes('roblox-games/'+gameId+'/client/Game.client.luau'));
    assert.ok(task.responsibleFiles.includes('roblox-games/'+gameId+'/shared/RobloxCommonUI.luau'));
    assert.equal(task.buildUpDirective.playtestRuntimeFindings.studioQualityFailure.qualityFailureDetails[0].observed.overlapPairs,8);
    assert.equal(task.buildUpDirective.playtestRuntimeFindings.runtimePassed,false);
    assert.ok(!task.responsibleFiles.some(file=>file.startsWith('web-games/')));
    const repairPaths=robloxQualityRepairFiles(project,root);
    assert.deepEqual(repairPaths.sort(),[
      'roblox-games/'+gameId+'/client/Game.client.luau',
      'roblox-games/'+gameId+'/shared/RobloxCommonUI.luau'
    ]);
    assert.deepEqual(robloxQualityRepairFiles({...project,queueRobloxSourceCommit:'b'.repeat(40)},root),[],
      'old Studio evidence must never force ownership on a newer source');
    assert.deepEqual(robloxQualityRepairFiles({...project,queueRobloxArtifactIdentity:'sha256:'+'b'.repeat(64)},root),[],
      'different native build artifacts must not authorize a repair');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('exact Studio game-specific bottlenecks route each observed surface to existing game source files',()=>{
  const root=tempRepo(),gameId='studio-causal-routing';
  const gameRoot=path.join(root,'roblox-games',gameId);
  for(const dir of ['client','server','shared'])fs.mkdirSync(path.join(gameRoot,dir),{recursive:true});
  for(const file of ['client/Game.client.luau','server/Game.server.luau',
    'shared/GameConfig.luau','shared/RobloxCommonUI.luau']){
    fs.writeFileSync(path.join(gameRoot,file),'return true\n','utf8');
  }
  const source='b'.repeat(40),artifact='sha256:'+'c'.repeat(64);
  const base={gameId,queueRobloxQualityBuildUpRequired:true,
    queueRobloxSourceCommit:source,queueRobloxArtifactIdentity:artifact};
  const failure=surface=>({
    authority:'roblox-official-studio-mcp-product-quality-failure',
    sourceRevision:source,artifactIdentity:artifact,workflowRunId:1301,
    repairSurfaces:[surface],
    qualityFailureDetails:[{id:'observed-'+surface,repairSurface:surface,observed:{pass:false}}]
  });
  const cases=[
    ['GAME_START',['client/Game.client.luau','server/Game.server.luau']],
    ['MAP_ROUTEABILITY',['server/Game.server.luau','shared/GameConfig.luau']],
    ['WORLD_GEOMETRY',['server/Game.server.luau','shared/GameConfig.luau']],
    ['SAVE_REJOIN',['server/Game.server.luau','shared/GameConfig.luau']],
    ['PERFORMANCE',['client/Game.client.luau','server/Game.server.luau']],
    ['ACTION_IMPLEMENTATION',['client/Game.client.luau','server/Game.server.luau']],
    ['ROBLOX_OBSERVED_INTERACTION',['client/Game.client.luau','server/Game.server.luau']],
    ['VFX_FEEDBACK',['client/Game.client.luau','shared/RobloxCommonUI.luau']],
    ['VISUAL_ASSET_LOADING',['client/Game.client.luau','server/Game.server.luau']],
    ['MOBILE_UI',['client/Game.client.luau','shared/RobloxCommonUI.luau']]
  ];
  try{
    for(const [surface,expected] of cases){
      const actual=robloxQualityRepairFiles({...base,queueRobloxQualityBuildUpEvidence:failure(surface)},root);
      assert.deepEqual(actual.sort(),expected.map(file=>'roblox-games/'+gameId+'/'+file).sort(),surface);
      assert.ok(actual.every(file=>file.startsWith('roblox-games/'+gameId+'/')));
    }
    const multi=robloxQualityRepairFiles({...base,queueRobloxQualityBuildUpEvidence:{
      ...failure('SAVE_REJOIN'),repairSurfaces:['SAVE_REJOIN','PERFORMANCE','VISUAL_ASSET_LOADING']
    }},root);
    assert.deepEqual(multi.sort(),[
      'roblox-games/'+gameId+'/server/Game.server.luau',
      'roblox-games/'+gameId+'/shared/GameConfig.luau',
      'roblox-games/'+gameId+'/client/Game.client.luau'
    ].sort());
    const unknown=robloxQualityRepairFiles({...base,queueRobloxQualityBuildUpEvidence:failure('UNVERIFIED_UNKNOWN')},root);
    assert.deepEqual(unknown,[],'unknown surface cannot invent a source owner');
    fs.rmSync(path.join(gameRoot,'shared/GameConfig.luau'));
    const withoutMissing=robloxQualityRepairFiles({...base,queueRobloxQualityBuildUpEvidence:failure('SAVE_REJOIN')},root);
    assert.deepEqual(withoutMissing,['roblox-games/'+gameId+'/server/Game.server.luau']);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('Studio stage-to-file triage fails closed for stale builds, owner holds and unsupported provenance',()=>{
  const root=tempRepo(),gameId='studio-safety-routing',gameRoot=path.join(root,'roblox-games',gameId);
  fs.mkdirSync(path.join(gameRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(gameRoot,'server/Game.server.luau'),'return true\n');
  const source='d'.repeat(40),artifact='sha256:'+'e'.repeat(64);
  const failure={authority:'roblox-official-studio-mcp-product-quality-failure',
    sourceRevision:source,artifactIdentity:artifact,
    repairSurfaces:['SAVE_REJOIN'],qualityFailureKinds:['adaptive-save-rejoin-persistence']};
  const project={gameId,queueRobloxQualityBuildUpRequired:true,
    queueRobloxSourceCommit:source,queueRobloxArtifactIdentity:artifact,
    queueRobloxQualityBuildUpEvidence:failure};
  try{
    assert.deepEqual(robloxQualityRepairFiles(project,root),['roblox-games/'+gameId+'/server/Game.server.luau']);
    for(const patch of [
      {queueRobloxSourceCommit:'f'.repeat(40)},
      {queueRobloxArtifactIdentity:'sha256:'+'f'.repeat(64)},
      {ownerDevelopmentHold:true},
      {ownerDevelopmentStopped:true},
      {queueRobloxQualityBuildUpEvidence:{...failure,sourceRevision:'not-a-sha'}},
      {queueRobloxQualityBuildUpEvidence:{...failure,artifactIdentity:'not-an-artifact'}},
      {queueRobloxQualityBuildUpEvidence:{...failure,authority:'UNVERIFIED_STUDIO_HINT'}},
      {queueRobloxQualityBuildUpRequired:false}
    ]){
      assert.deepEqual(robloxQualityRepairFiles({...project,...patch},root),[],JSON.stringify(patch));
    }
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('owner directive allows verified gameplay tuning on every active WEB and ROBLOX game, not visual or held targets',()=>{
  const root=tempRepo(),policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  Object.assign(policy,{
    status:'OWNER_DIRECT_LOCKED',
    developmentAccess:{WEB:'ALWAYS_ALLOWED',ROBLOX:'ALWAYS_ALLOWED',UNITY:'OWNER_HOLD'},
    ownerActiveDevelopmentScope20261009:{activeTargets:['ROBLOX','WEB']},
    fixedAutonomousDevelopmentOperatingContract:{ownerRequestedVibeOneShotPatch:{preservation:{
      existingGameBalanceOrContentMayChangeOnlyByOwnerDirection:true
    }}},
    ownerCanonicalRules:{ownerExclusiveDevelopment:{rules:{
      existingGameplaySaveProgressionBalanceAndMultiplayerSemanticsMustBePreservedUnlessOwnerExplicitlyChangesThem:true
    }}}
  });
  fs.writeFileSync(policyPath,JSON.stringify(policy),'utf8');
  for(const engine of ['web','roblox']){
    const gameId='owner-full-game-'+engine;
    const projectPath=engine+'-games/'+gameId;
    fs.mkdirSync(path.join(root,projectPath),{recursive:true});
    if(engine==='roblox'){
      fs.mkdirSync(path.join(root,projectPath,'server'),{recursive:true});
      fs.writeFileSync(path.join(root,projectPath,'server','Game.server.luau'),'local function updateEnemy() end','utf8');
    }else fs.writeFileSync(path.join(root,projectPath,'game.js'),'function updateEnemy() {}','utf8');
    writeStudioDesign(root,gameId);
    const project={gameId,engine,releaseState:'development-confirmed',projectPath,name:gameId};
    for(const focus of ['CORE_FUN','PROGRESSION']){
      const generated=findStudioContinuousImprovementTask(project,root,{tasks:[]},focus);
      assert.ok(generated,engine+focus);
      assert.match(generated.goal,/OWNER_APPROVED_CONTINUOUS_GAMEPLAY_IMPROVEMENT_20261030/);
      assert.ok(generated.evidence.some(value=>value.startsWith('owner-continuous-gameplay-design:')));
      assert.equal(authorizedContinuousGameplayImprovement({task:generated,centralPolicy:{valid:true,document:policy},repoRoot:root}),true);
      assert.equal(authorizedContinuousGameplayImprovement({task:generated,centralPolicy:{valid:false,document:policy},repoRoot:root}),false);
      assert.equal(authorizedContinuousGameplayImprovement({task:{...generated,sourceRoot:'web-games/other'},centralPolicy:{valid:true,document:policy},repoRoot:root}),false);
      assert.equal(authorizedContinuousGameplayImprovement({task:{...generated,evidence:['studio-quality-loop:v1']},centralPolicy:{valid:true,document:policy},repoRoot:root}),false);
      assert.equal(authorizedContinuousGameplayImprovement({task:{...generated,protectedChange:true},centralPolicy:{valid:true,document:policy},repoRoot:root}),false);
    }
    const presentation=findStudioContinuousImprovementTask(project,root,{tasks:[]},'PRESENTATION');
    assert.ok(presentation);
    assert.equal(authorizedContinuousGameplayImprovement({task:presentation,centralPolicy:{valid:true,document:policy},repoRoot:root}),false);
    const held={...policy,developmentAccess:{...policy.developmentAccess,[engine.toUpperCase()]:'OWNER_HOLD'}};
    const protectedTask=findStudioContinuousImprovementTask(project,root,{tasks:[]},'CORE_FUN');
    assert.equal(authorizedContinuousGameplayImprovement({task:protectedTask,centralPolicy:{valid:true,document:held},repoRoot:root}),false);
  }
});

test('standing owner tuning instructions are not added to Web recurring work without verified design',()=>{
  const root=tempRepo(),gameId='web-tuning-designless';
  const projectPath='web-games/'+gameId;
  fs.mkdirSync(path.join(root,projectPath),{recursive:true});
  fs.writeFileSync(path.join(root,projectPath,'index.html'),'<!doctype html><canvas id="game"></canvas>','utf8');
  const project={gameId,engine:'web',releaseState:'development-confirmed',projectPath};
  const task=findWebRecurringBuildUpTask(project,root,{tasks:[]});
  assert.ok(task);
  assert.equal(task.evidence.some(value=>value.startsWith('owner-continuous-gameplay-improvement:')),false);
  assert.equal(authorizedContinuousGameplayImprovement({task,centralPolicy:{valid:true,document:{}},repoRoot:root}),false);
});

test('existing Web recurring CORE_FUN and PROGRESSION may tune balance after owner permission and verified design',()=>{
  const root=tempRepo(),gameId='owner-recurring-full-game',pathRoot='web-games/'+gameId;
  fs.mkdirSync(path.join(root,pathRoot),{recursive:true});
  fs.writeFileSync(path.join(root,pathRoot,'index.html'),'<!doctype html><canvas id="game"></canvas>','utf8');
  writeStudioDesign(root,gameId);
  const policyPath=path.join(root,'company-learning','platform-release-roadmap.json');
  const policy=JSON.parse(fs.readFileSync(policyPath,'utf8'));
  Object.assign(policy,{status:'OWNER_DIRECT_LOCKED',developmentAccess:{WEB:'ALWAYS_ALLOWED',ROBLOX:'ALWAYS_ALLOWED'},
    ownerActiveDevelopmentScope20261009:{activeTargets:['ROBLOX','WEB']},
    fixedAutonomousDevelopmentOperatingContract:{ownerRequestedVibeOneShotPatch:{preservation:{existingGameBalanceOrContentMayChangeOnlyByOwnerDirection:true}}},
    ownerCanonicalRules:{ownerExclusiveDevelopment:{rules:{existingGameplaySaveProgressionBalanceAndMultiplayerSemanticsMustBePreservedUnlessOwnerExplicitlyChangesThem:true}}}
  });
  fs.writeFileSync(policyPath,JSON.stringify(policy),'utf8');
  const project={gameId,engine:'web',releaseState:'development-confirmed',projectPath:pathRoot};
  const first=findWebRecurringBuildUpTask(project,root,{tasks:[]});
  assert.ok(first);
  assert.match(first.goal,/OWNER_APPROVED_CONTINUOUS_GAMEPLAY_IMPROVEMENT_20261030/);
  assert.equal(authorizedContinuousGameplayImprovement({task:first,centralPolicy:{valid:true,document:policy},repoRoot:root}),true);
  const normalized=createVibeContinuousQueue({tasks:[first]}).tasks[0];
  assert.equal(authorizedContinuousGameplayImprovement({task:normalized,centralPolicy:{valid:true,document:policy},repoRoot:root}),true);
  const reloaded=createVibeContinuousQueue(JSON.parse(JSON.stringify({tasks:[normalized]}))).tasks[0];
  assert.equal(authorizedContinuousGameplayImprovement({task:reloaded,centralPolicy:{valid:true,document:policy},repoRoot:root}),true);
  assert.equal(authorizedContinuousGameplayImprovement({task:{...reloaded,autonomousEvolution:{...reloaded.autonomousEvolution,focus:'GRAPHICS_AUDIO'}},centralPolicy:{valid:true,document:policy},repoRoot:root}),false);
  // A verified cycle must have a real source delta before the next regular cycle is eligible.
  fs.appendFileSync(path.join(root,pathRoot,'index.html'),'\n<script>window.__gameplayCycle=1</script>','utf8');
  const next=findWebRecurringBuildUpTask(project,root,{tasks:[{...first,status:'verified'}]});
  assert.ok(next);
  assert.equal(next.autonomousEvolution.focus,'PROGRESSION');
  assert.equal(authorizedContinuousGameplayImprovement({task:next,centralPolicy:{valid:true,document:policy},repoRoot:root}),true);
  const isolated={...first,evidence:[...first.evidence,'web-recurring-focus:GRAPHICS_AUDIO'],autonomousEvolution:{...first.autonomousEvolution,focus:'GRAPHICS_AUDIO'}};
  assert.equal(authorizedContinuousGameplayImprovement({task:{...isolated,evidence:isolated.evidence.filter(v=>v!=='web-recurring-focus:CORE_FUN')},centralPolicy:{valid:true,document:policy},repoRoot:root}),false);
});

test('자산 기획은 기존 생명주기와 소유자 보류 확인 후 예약 전 복구를 호출한다',()=>{
  const source=fs.readFileSync(new URL('../tools/vibe2-auto-planner.mjs',import.meta.url),'utf8');
  const plan=source.slice(source.indexOf('export function planVibe2AutonomousTasks('));
  const hold=plan.indexOf('queue=synchronizeOwnerDevelopmentHolds(');
  const scope=plan.indexOf('const assetSourceGameIds=');
  const recover=plan.indexOf('queue=recoverStaleRunningReservations(queue,{assetSourceGameIds}).queue;');
  const capacity=plan.indexOf('const developmentPool=developmentPlanningPool(queue)');
  assert.ok(hold>=0&&scope>hold&&recover>scope&&capacity>recover);
  assert.ok(plan.slice(scope,recover).includes('lifecycleAllowsDevelopment(game)'));
  assert.ok(plan.slice(scope,recover).includes("['release-confirmed','development-confirmed'].includes(stateFromCatalog(game))"));
});
