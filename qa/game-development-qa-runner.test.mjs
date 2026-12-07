// 파일명: qa/game-development-qa-runner.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chooseGameQa,runGameQa,testRelevantToRobloxChange,planQaSourceSynchronization,applyQaSourceSynchronization,discoverAffectedQaFiles,assignCommonQaTasks} from '../tools/game-development-qa-runner.mjs';
import {execFileSync} from 'node:child_process';
import {normalizeSystemAiQueue,normalizeQaAssignmentReceipts} from '../tools/company-system-ai-queue.mjs';

const games=[
 {gameId:'alpha',sources:{WEB:'web-games/alpha',ROBLOX:'roblox-games/alpha'},
  qa:['qa/alpha-save.test.mjs','qa/alpha-combat.test.mjs']},
 {gameId:'beta',sources:{UNITY:'unity-games/beta'},qa:['qa/beta-gameplay.test.mjs']},
 {gameId:'untested',sources:{UEFN:'uefn-games/untested'},qa:[]}
];
test('only changed game is selected; global changes do not cause irrelevant game QA',()=>{
  const selected=chooseGameQa({games,changedFiles:[
    'company-directive.json','web-games/alpha/index.html','tools/company-shared-context.mjs'
  ]});
  assert.deepEqual(selected.map(r=>r.gameId),['alpha']);
  assert.deepEqual(selected[0].tests,['qa/alpha-combat.test.mjs','qa/alpha-save.test.mjs']);
  assert.equal(selected[0].previousValidationEvidenceReused,false);
});
test('native engine and external assets target only their corresponding game',()=>{
  assert.deepEqual(chooseGameQa({games,changedFiles:['unity-games/beta/Assets/Game.cs']}).map(r=>r.gameId),['beta']);
  assert.deepEqual(chooseGameQa({games,changedFiles:['assets/external/alpha/manifest.json']}).map(r=>r.gameId),['alpha']);
  assert.deepEqual(chooseGameQa({games,changedFiles:['qa/beta-gameplay.test.mjs']}).map(r=>r.gameId),['beta']);
});
test('exact game scope and all-game scope are explicit; nonexistent game is never invented',()=>{
  assert.equal(chooseGameQa({games,gameId:'untested'}).length,1);
  assert.equal(chooseGameQa({games,all:true}).length,3);
  assert.throws(()=>chooseGameQa({games,gameId:'missing'}),/GAME_NOT_FOUND/);
  assert.deepEqual(chooseGameQa({games,changedFiles:['game-catalog.json']}),[]);
});
test('Roblox-only source changes exclude only explicit web or Unity tests and preserve every native or mixed test',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-platform-qa-scope-'));
  try{
    const specs={
      'web.test.mjs':"const file='web-games/alpha/client.js';",
      'unity.test.mjs':"const file='unity-games/alpha/Assets/World.cs';",
      'native.test.mjs':"const file='roblox-games/alpha/server/Game.server.luau';",
      'mixed.test.mjs':"const x='roblox-games/alpha/client/Game.client.luau';const y='web-games/alpha/client.js';",
      'shared.test.mjs':"test('preserve shared save and security contract',()=>{})"
    };
    fs.mkdirSync(path.join(root,'qa'),{recursive:true});
    for(const [name,body] of Object.entries(specs))fs.writeFileSync(path.join(root,'qa',name),body);
    const g={gameId:'alpha',sources:{ROBLOX:'roblox-games/alpha',WEB:'web-games/alpha',UNITY:'unity-games/alpha'},qa:Object.keys(specs).map(name=>'qa/'+name)};
    const native=chooseGameQa({games:[g],changedFiles:['roblox-games/alpha/shared/GameConfig.luau'],repoRoot:root});
    assert.equal(native.length,1);
    assert.equal(native[0].nativeOnlyQaScope,true);
    assert.deepEqual(native[0].excludedOtherPlatformTests,['qa/unity.test.mjs','qa/web.test.mjs']);
    assert.deepEqual(native[0].tests,['qa/mixed.test.mjs','qa/native.test.mjs','qa/shared.test.mjs']);
    assert.equal(testRelevantToRobloxChange({gameId:'alpha',testPath:'qa/native.test.mjs',repoRoot:root}),true);
    assert.equal(testRelevantToRobloxChange({gameId:'alpha',testPath:'qa/missing.test.mjs',repoRoot:root}),true,'missing QA must fail in the actual test runner, never vanish');
    const mixed=chooseGameQa({games:[g],changedFiles:['web-games/alpha/main.js','roblox-games/alpha/server/Game.server.luau'],repoRoot:root});
    assert.equal(mixed[0].nativeOnlyQaScope,false);
    assert.equal(mixed[0].tests.length,5);
    assert.equal(chooseGameQa({games:[g],gameId:'alpha',repoRoot:root})[0].tests.length,5);
    assert.equal(chooseGameQa({games:[g],all:true,repoRoot:root})[0].tests.length,5);
    assert.deepEqual(chooseGameQa({games:[g],changedFiles:['web-games/alpha/main.js'],repoRoot:root})[0].tests.sort(),g.qa.sort());
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('Roblox source with native regression companions retains scoped native QA and runs every changed test',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-companion-qa-'));
  try{
    fs.mkdirSync(path.join(root,'qa'),{recursive:true});
    const scripts={
      'native.test.mjs':"const p='roblox-games/alpha/server/Game.server.luau';",
      'web.test.mjs':"const p='web-games/alpha/game.js';",
      'shared.test.mjs':"test('save and security always checked',()=>{});",
      'primary-three.test.mjs':"const p='roblox-games/alpha/shared/GameConfig.luau';"
    };
    for(const [name,body] of Object.entries(scripts))fs.writeFileSync(path.join(root,'qa',name),body);
    const g={gameId:'alpha',sources:{ROBLOX:'roblox-games/alpha',WEB:'web-games/alpha'},
      qa:['qa/native.test.mjs','qa/web.test.mjs','qa/shared.test.mjs']};
    const changed=['roblox-games/alpha/server/Game.server.luau','qa/native.test.mjs','qa/primary-three.test.mjs'];
    const selected=chooseGameQa({games:[g],changedFiles:changed,repoRoot:root});
    assert.equal(selected.length,1);
    assert.equal(selected[0].nativeOnlyQaScope,true);
    assert.deepEqual(selected[0].excludedOtherPlatformTests,['qa/web.test.mjs']);
    assert.deepEqual(selected[0].tests,['qa/native.test.mjs','qa/primary-three.test.mjs','qa/shared.test.mjs']);
    const withWebTest=chooseGameQa({games:[g],changedFiles:['roblox-games/alpha/server/Game.server.luau','qa/web.test.mjs'],repoRoot:root});
    assert.equal(withWebTest[0].nativeOnlyQaScope,false,'changing web-only QA alongside Roblox must retain full QA');
    assert.equal(withWebTest[0].tests.length,3);
    const withoutSource=chooseGameQa({games:[g],changedFiles:['qa/native.test.mjs'],repoRoot:root});
    assert.equal(withoutSource[0].nativeOnlyQaScope,false,'QA-only PR is never labeled Roblox-source-only');
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('game QA selection reads only necessary companion files without changing selected tests',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'game-qa-read-efficiency-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.mkdirSync(path.join(root,'qa'),{recursive:true});
  const native='qa/alpha-native.test.mjs',web='qa/alpha-web.test.mjs';
  fs.writeFileSync(path.join(root,native),"const p='roblox-games/alpha/server/Game.server.luau';");
  fs.writeFileSync(path.join(root,web),"const p='web-games/alpha/game.js';");
  const game={gameId:'alpha',sources:{ROBLOX:'roblox-games/alpha',WEB:'web-games/alpha'},qa:[native,web]};
  const reads=[];
  const original=fs.readFileSync;
  t.mock.method(fs,'readFileSync',(file,...args)=>{
    reads.push(String(file));
    return original.call(fs,file,...args);
  });
  const changed=['roblox-games/alpha/server/Game.server.luau',native];
  const scoped=chooseGameQa({games:[game],changedFiles:changed,repoRoot:root})[0];
  assert.deepEqual(scoped.tests,[native]);
  assert.deepEqual(scoped.excludedOtherPlatformTests,[web]);
  assert.equal(reads.filter(file=>file===path.join(root,native)).length,1);
  reads.length=0;
  for(const options of [{all:true},{gameId:'alpha'},{changedFiles:[...changed,'web-games/alpha/game.js']},{changedFiles:[native]}]){
    const result=chooseGameQa({games:[game],changedFiles:changed,repoRoot:root,...options})[0];
    assert.equal(result.nativeOnlyQaScope,false);
    assert.deepEqual(result.tests,[native,web]);
  }
  assert.equal(reads.length,0);
});

test('Mare development QA narrows only exact scene changes and preserves full safety for unknown or protected changes',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'mare-development-qa-scope-'));
  try{
    const list=path.join(root,'changed.txt');
    const runner=path.resolve('roblox-games/mare-essentia/tests/run.sh');
    const scene='roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau';
    const qa='qa/mare-essentia-datastore-name.test.mjs';
    const scope=files=>{
      fs.writeFileSync(list,files.join('\n')+(files.length?'\n':''));
      return execFileSync('bash',[runner,'scope',list],{encoding:'utf8'}).trim();
    };
    assert.equal(scope([scene,qa]),'scene');
    assert.equal(scope([scene,'roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau']),'scene');
    assert.equal(scope([]),'full');
    assert.equal(scope([qa]),'full');
    for(const protectedPath of [
      'roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau',
      'roblox-games/mare-essentia/src/ServerScriptService/Services/Discovery.luau',
      'roblox-games/mare-essentia/assets-registered.json',
      'roblox-games/mare-essentia/tests/run.sh',
      '.github/workflows/devloop-gates.yml','company-learning/security-immune-system.json',
      'web-games/alpha/index.html','unknown'
    ])assert.equal(scope([scene,protectedPath]),'full',protectedPath);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('missing game QA is reported missing, not passed',()=>{
  const selected=chooseGameQa({games,gameId:'untested'});
  const report=runGameQa({selected});
  assert.equal(report.pass,true);
  assert.equal(report.mergeReady,false,'missing QA must never count as merge evidence');
  assert.deepEqual(report.failureGroups,[{signature:'NO_GAME_SCOPED_QA',count:1,gameIds:['untested']}]);
  assert.equal(report.gameQaMissingCount,1);
  assert.equal(report.gameQaPassedCount,0);
  assert.equal(report.results[0].state,'NO_GAME_SCOPED_QA');
});
test('real subprocess QA failures remain game-scoped and keep exact evidence',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'game-qa-runner-'));
  try{
    const qa=path.join(root,'qa');
    fs.mkdirSync(qa,{recursive:true});
    fs.writeFileSync(path.join(qa,'alpha-pass.test.mjs'),"import test from 'node:test';test('passes',()=>{});\n");
    fs.writeFileSync(path.join(qa,'beta-fail.test.mjs'),"import test from 'node:test';test('fails',()=>{throw Error('real bug')});\n");
    const selected=[
      {gameId:'alpha',tests:['qa/alpha-pass.test.mjs']},
      {gameId:'beta',tests:['qa/beta-fail.test.mjs']},
      {gameId:'untested',tests:[]}
    ];
    // 상위 테스트 환경이 중첩되어도 실제 게임 QA를 실행해야 한다.
    const originalContext=process.env.NODE_TEST_CONTEXT;
    process.env.NODE_TEST_CONTEXT='child-v8';
    let report;
    try{report=runGameQa({selected,repoRoot:root,execute:true});}
    finally{if(originalContext===undefined)delete process.env.NODE_TEST_CONTEXT;else process.env.NODE_TEST_CONTEXT=originalContext;}
    assert.equal(report.pass,false);
    assert.equal(report.mergeReady,false);
    assert.deepEqual(report.failureGroups.map(group=>[group.signature,group.count]),[
      ['NO_GAME_SCOPED_QA',1],['QA_ASSERTION_FAILURE',1]
    ]);
    assert.equal(report.gameQaPassedCount,1);
    assert.equal(report.gameQaFailedCount,1);
    assert.ok(report.results[0].outputTail.includes('# fail 0'));
    assert.ok(report.results[1].outputTail.includes('# fail 1'));
    assert.equal(report.results[1].exitCode===0&&report.results[1].state==='GAME_QA_PASSED',false);
    assert.equal(report.gameQaMissingCount,1);
    assert.deepEqual(report.results.map(x=>x.state),
      ['GAME_QA_PASSED','GAME_QA_FAILED','NO_GAME_SCOPED_QA']);
    assert.match(report.results[1].outputTail,/real bug/);
  }finally{fs.rmSync(root,{recursive:true,force:true})}
});

test('slow official Studio case gets bounded runtime without extending unrelated game QA',()=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'mare-studio-timed-qa-'));
  try{
    fs.mkdirSync(path.join(root,'qa'),{recursive:true});
    const testFile="import test from 'node:test';test('slow official Studio check',async()=>{await new Promise(resolve=>setTimeout(resolve,160))});\n";
    fs.writeFileSync(path.join(root,'qa/company-development-roblox-studio-local-play.test.mjs'),testFile);
    fs.writeFileSync(path.join(root,'qa/other.test.mjs'),testFile);
    const official=runGameQa({repoRoot:root,execute:true,timeoutMs:30,
      selected:[{gameId:'mare-essentia',tests:['qa/company-development-roblox-studio-local-play.test.mjs']}]});
    assert.equal(official.mergeReady,true,'official Studio tests must actually finish and pass');
    assert.equal(official.results[0].error,null);
    const other=runGameQa({repoRoot:root,execute:true,timeoutMs:30,
      selected:[{gameId:'other',tests:['qa/other.test.mjs']}]});
    assert.equal(other.mergeReady,false,'other game timeout stays strict');
    assert.match(other.results[0].error||'',/ETIMEDOUT/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('merge readiness requires actual executed QA and never trusts pending or empty selection',()=>{
  assert.equal(runGameQa({selected:[]}).mergeReady,false);
  const pending=runGameQa({selected:[{gameId:'pending',tests:['qa/not-yet-executed.test.mjs']}]});
  assert.equal(pending.pass,true,'legacy discovery behavior is unchanged');
  assert.equal(pending.mergeReady,false);
  assert.deepEqual(pending.failureGroups,[{signature:'PENDING_EXECUTION',count:1,gameIds:['pending']}]);
});

test('PR game scope uses the true head commit, not synthetic merge containing other games',()=>{
  const workflow=fs.readFileSync('.github/workflows/game-development-sync.yml','utf8');
  assert.ok(workflow.includes('PR_HEAD: ${{ github.event.pull_request.head.sha }}'));
  assert.ok(workflow.includes('head="$PR_HEAD"'));
  assert.ok(workflow.includes('git diff --name-only "$base" "$head"'));
  assert.ok(workflow.includes('GAME_QA_PR_HEAD_REQUIRED'));
  assert.ok(!workflow.includes('gh api "repos/$GITHUB_REPOSITORY/compare/'));
  assert.ok(workflow.includes('git merge-base --all "$base" "$head"'));
  assert.ok(workflow.includes('git rev-list "$base" "$head" "^$common_base"'));
  assert.ok(workflow.includes('for depth in 0 32 128 512; do'));
  assert.ok(workflow.includes('grep -Fxf "$shallow_file"'));
  assert.ok(workflow.includes('base="$common_base"'),'base must use PR common ancestor not moving main tip');
  assert.ok(workflow.includes('GAME_QA_PR_MERGE_BASE_UNKNOWN'),'no silent QA skip on unavailable merge base');
  assert.ok(workflow.indexOf('base="$common_base"')<workflow.indexOf('git diff --name-only "$base" "$head"'));
  assert.ok(!workflow.includes('git diff --name-only "$base" HEAD > /tmp/changed-game-files.txt'));
});


test('PR common ancestor is verified from shallow Git history without REST and excludes main-only files',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'qa-merge-base-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const origin=path.join(root,'origin'), local=path.join(root,'local');
  fs.mkdirSync(origin);
  const git=(cwd,...args)=>execFileSync('git',args,{cwd,encoding:'utf8',stdio:['ignore','pipe','pipe']}).trim();
  git(origin,'init','-q','-b','main');
  git(origin,'config','user.name','QA');git(origin,'config','user.email','qa@example.invalid');
  git(origin,'config','uploadpack.allowFilter','true');
  git(origin,'config','uploadpack.allowAnySHA1InWant','true');
  fs.writeFileSync(path.join(origin,'common.txt'),'common');git(origin,'add','.');git(origin,'commit','-qm','common');
  const common=git(origin,'rev-parse','HEAD');
  git(origin,'branch','candidate');
  fs.writeFileSync(path.join(origin,'main-only.txt'),'main');git(origin,'add','.');git(origin,'commit','-qm','main');
  const base=git(origin,'rev-parse','HEAD');
  git(origin,'checkout','-q','candidate');
  fs.writeFileSync(path.join(origin,'candidate-only.txt'),'candidate');git(origin,'add','.');git(origin,'commit','-qm','candidate');
  const head=git(origin,'rev-parse','HEAD');
  git(root,'clone','-q','--depth=1','--branch=main','file://'+origin,local);
  git(local,'fetch','--no-tags','--depth=1','origin',head);
  assert.equal(git(local,'rev-parse','--is-shallow-repository'),'true');
  const workflow=fs.readFileSync('.github/workflows/game-development-sync.yml','utf8');
  const start=workflow.indexOf('              proven=false');
  const end=workflow.indexOf('              base="$common_base"',start);
  assert.ok(start>=0&&end>start);
  const block=workflow.slice(start,end).replace(/^ {14}/gm,'')
    .replaceAll('/tmp/game-qa-merge-base-frontier.txt',path.join(root,'frontier.txt'));
  const result=execFileSync('bash',['-c','set -euo pipefail\n'+block+'\nprintf "%s\\n" "$common_base"\ngit diff --name-only "$common_base" "$head"'],{
    cwd:local,env:{...process.env,base,head},encoding:'utf8',timeout:20000,stdio:['ignore','pipe','pipe']
  }).trim().split('\n');
  assert.deepEqual(result,[common,'candidate-only.txt']);
});


// [공통 QA 동기화 회귀] 실제 git diff, 독립 테스트, 실패 복구.
function qaSyncFixture(t){
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'qa-source-sync-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const git=(...args)=>execFileSync('git',args,{cwd:root,encoding:'utf8'});
  git('init','-q','-b','candidate');git('config','user.email','qa@example.invalid');git('config','user.name','QA');
  fs.mkdirSync(path.join(root,'qa'));fs.mkdirSync(path.join(root,'web-games/demo'),{recursive:true});
  const old='web-games/demo/old.js',next='web-games/demo/new.js',testPath='qa/demo-structure.test.mjs';
  fs.writeFileSync(path.join(root,old),'export const value = 3;\n');
  const testText="import test from 'node:test';import assert from 'node:assert/strict';import fs from 'node:fs';\n"+
    "const body=fs.readFileSync('"+old+"','utf8');\n"+
    "test('independent value check',()=>{assert.ok(body.includes('value = 3'));});\n";
  fs.writeFileSync(path.join(root,testPath),testText);
  git('add','.');git('commit','-qm','base');
  return {root,git,old,next,testPath,testText,base:git('rev-parse','HEAD').trim()};
}
function localSyncEnv(t){
  const previous=process.env.CI,actions=process.env.GITHUB_ACTIONS;
  delete process.env.CI;delete process.env.GITHUB_ACTIONS;
  t.after(()=>{if(previous!==undefined)process.env.CI=previous;else delete process.env.CI;
    if(actions!==undefined)process.env.GITHUB_ACTIONS=actions;else delete process.env.GITHUB_ACTIONS;});
}
test('exact identical file move updates only the source read path and reruns actual QA',t=>{
  const f=qaSyncFixture(t);localSyncEnv(t);f.git('mv',f.old,f.next);
  const plan=planQaSourceSynchronization({repoRoot:f.root,baseRef:f.base});
  assert.deepEqual(plan.patches.map(p=>p.testPath),[f.testPath]);
  assert.equal(plan.patches[0].after,f.testText.replace(f.old,f.next));
  assert.deepEqual(plan.semanticReviewRequired,[]);
  assert.equal(applyQaSourceSynchronization({repoRoot:f.root,plan}).verified,true);
  assert.equal(fs.readFileSync(path.join(f.root,f.testPath),'utf8'),f.testText.replace(f.old,f.next));
  assert.equal(planQaSourceSynchronization({repoRoot:f.root,baseRef:f.base}).patches.length,0);
});
test('changed values and new functionality request semantic review, never copy expectations',t=>{
  const f=qaSyncFixture(t);
  fs.writeFileSync(path.join(f.root,f.old),'export const value = 9;\n');
  fs.writeFileSync(path.join(f.root,'web-games/demo/fresh.js'),'export const fresh = true;\n');
  const plan=planQaSourceSynchronization({repoRoot:f.root,baseRef:f.base});
  assert.equal(plan.patches.length,0);
  assert.ok(plan.semanticReviewRequired.includes(f.old));
  assert.ok(plan.semanticReviewRequired.includes('web-games/demo/fresh.js'));
  assert.ok(plan.affected.some(r=>r.testPath===f.testPath&&r.sourceFiles.includes(f.old)));
  assert.equal(fs.readFileSync(path.join(f.root,f.testPath),'utf8'),f.testText);
});
test('failed migration rolls back and CI cannot mutate tests',t=>{
  const f=qaSyncFixture(t);localSyncEnv(t);
  fs.writeFileSync(path.join(f.root,f.testPath),f.testText.replace('value = 3','value = 999'));
  f.git('add','.');f.git('commit','-qm','independent failure');f.git('mv',f.old,f.next);
  const plan=planQaSourceSynchronization({repoRoot:f.root,baseRef:f.base});
  process.env.CI='true';
  assert.throws(()=>applyQaSourceSynchronization({repoRoot:f.root,plan}),/QA_SYNC_CI_READ_ONLY/);
  delete process.env.CI;
  const before=fs.readFileSync(path.join(f.root,f.testPath),'utf8');
  assert.throws(()=>applyQaSourceSynchronization({repoRoot:f.root,plan}),/QA_SYNC_RECHECK_FAILED/);
  assert.equal(fs.readFileSync(path.join(f.root,f.testPath),'utf8'),before);
});
test('engine source discovery and protected QA migration scope',t=>{
  const f=qaSyncFixture(t);
  fs.mkdirSync(path.join(f.root,'tools'));fs.writeFileSync(path.join(f.root,'tools/engine.mjs'),'export const engine=1;');
  fs.writeFileSync(path.join(f.root,'qa/engine.test.mjs'),"import '../tools/engine.mjs';");
  fs.writeFileSync(path.join(f.root,'qa/demo-save.test.mjs'),f.testText);
  f.git('add','.');f.git('commit','-qm','more');f.git('mv',f.old,f.next);
  const plan=planQaSourceSynchronization({repoRoot:f.root,baseRef:f.base});
  assert.ok(plan.affected.some(row=>row.testPath==='qa/demo-save.test.mjs'));
  assert.ok(!plan.patches.some(row=>row.testPath==='qa/demo-save.test.mjs'));
  assert.ok(discoverAffectedQaFiles({repoRoot:f.root,sourceFiles:['tools/engine.mjs']}).some(row=>row.testPath==='qa/engine.test.mjs'));
});


test('approved revision assigns existing common and missing QA to existing system queue',t=>{
  const f=qaSyncFixture(t);
  fs.writeFileSync(path.join(f.root,f.old),'export const value = 4;\n');
  fs.mkdirSync(path.join(f.root,'web-games/newgame'),{recursive:true});
  fs.writeFileSync(path.join(f.root,'web-games/newgame/main.js'),'export const feature = true;\n');
  f.git('add','.');f.git('commit','-qm','approved change');const head=f.git('rev-parse','HEAD').trim();
  const result=assignCommonQaTasks({repoRoot:f.root,baseRef:f.base,headRef:head});
  assert.equal(result.added.length,2);
  assert.deepEqual(result.queue.tasks.map(x=>x.responsibleFiles[0]).sort(),['qa/demo-structure.test.mjs','qa/newgame-auto-regression.test.mjs']);
  assert.ok(result.queue.tasks.every(x=>x.sourceMutationRequired&&x.supervisorReviewRequired&&x.evidence.some(e=>e.startsWith('qa-auto-source-blob:'))));
  assert.equal(assignCommonQaTasks({repoRoot:f.root,systemQueue:result.queue,baseRef:f.base,headRef:head}).added.length,0);
  assert.equal(assignCommonQaTasks({repoRoot:f.root,baseRef:f.base,headRef:head,excludedGameIds:['demo']}).added.length,1);
  fs.writeFileSync(path.join(f.root,f.old),'export const value = 5;\n');
  assert.ok(assignCommonQaTasks({repoRoot:f.root,baseRef:f.base,headRef:head}).unresolved.some(x=>x.reason==='SOURCE_REVISION_CHANGED'));
});

test('approved run receipt is preserved by the system queue and replay is idempotent even with zero new tests',t=>{
  const f=qaSyncFixture(t);
  fs.writeFileSync(path.join(f.root,f.old),'export const value = 6;\n');
  f.git('add','.');f.git('commit','-qm','approved change');const head=f.git('rev-parse','HEAD').trim();
  const assignmentRun={runId:'123456',createdAt:new Date().toISOString()};
  const args={repoRoot:f.root,baseRef:f.base,headRef:head,assignmentRun};
  const first=assignCommonQaTasks(args);
  assert.equal(first.receiptAdded,true);
  const stored=normalizeSystemAiQueue(first.queue);
  assert.equal(stored.qaAssignmentReceipts.length,1);
  assert.equal(stored.qaAssignmentReceipts[0].head,head);
  const replay=assignCommonQaTasks({...args,systemQueue:stored});
  assert.equal(replay.added.length,0);assert.equal(replay.receiptAdded,false);
  const empty=assignCommonQaTasks({...args,baseRef:head,assignmentRun:{...assignmentRun,runId:'123457'},systemQueue:stored});
  assert.equal(empty.added.length,0);assert.equal(empty.receiptAdded,true);
  assert.equal(empty.queue.qaAssignmentReceipts.length,2);
  assert.equal(normalizeQaAssignmentReceipts([{runId:'123',head,createdAt:new Date(Date.now()-8*86400000).toISOString()}]).length,0);
  assert.throws(()=>assignCommonQaTasks({...args,assignmentRun:{runId:'invalid',createdAt:assignmentRun.createdAt}}),/RUN_INVALID/);
});

test('overlapping approved QA diffs reuse only exact pending source assignments',t=>{
  const f=qaSyncFixture(t);
  const second='web-games/demo/extra.js';
  fs.writeFileSync(path.join(f.root,f.old),'export const value = 4;\n');
  f.git('add','.');f.git('commit','-qm','first source');
  const middle=f.git('rev-parse','HEAD').trim();
  fs.writeFileSync(path.join(f.root,second),'export const extra = true;\n');
  fs.appendFileSync(path.join(f.root,f.testPath),"\n// explicit source: "+second+"\n");
  f.git('add','.');f.git('commit','-qm','second source');
  const head=f.git('rev-parse','HEAD').trim();
  const first=assignCommonQaTasks({repoRoot:f.root,baseRef:middle,headRef:head});
  assert.equal(first.added.length,1);
  const overlap=assignCommonQaTasks({repoRoot:f.root,baseRef:f.base,headRef:head,systemQueue:first.queue});
  assert.equal(overlap.added.length,1);
  assert.deepEqual(overlap.queue.tasks.at(-1).contextFiles,[f.old]);
  const replay=assignCommonQaTasks({repoRoot:f.root,baseRef:f.base,headRef:head,systemQueue:overlap.queue});
  assert.equal(replay.added.length,0);
  const failed={...first.queue,tasks:first.queue.tasks.map(task=>({...task,status:'failed'}))};
  const notReused=assignCommonQaTasks({repoRoot:f.root,baseRef:f.base,headRef:head,systemQueue:failed});
  assert.deepEqual(notReused.queue.tasks.at(-1).contextFiles,[second,f.old]);
});
