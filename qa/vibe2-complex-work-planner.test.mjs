// 파일명: qa/vibe2-complex-work-planner.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import vm from 'node:vm';
import {gunzipSync} from 'node:zlib';
import {spawnSync} from 'node:child_process';
import {compileComplexOwnerIntent,parseIntentExpression} from '../tools/vibe2-complex-intent.mjs';
import {verifyIntentCondition,renderIntentExpression} from '../tools/vibe2-offline-game-operators.mjs';
import {createVibe59OneShotVolumeCandidate} from '../tools/vibe59-one-shot-volume.mjs';
import {planComplexGameWork,createComplexGameCandidate,createVibe2ComplexCandidate,compileSourceBoundComplexRequest} from '../tools/vibe2-complex-work-planner.mjs';
import {buildGameSourceIndex,sourceDigest} from '../tools/vibe2-game-source-index.mjs';
import {createVibe59CodeCandidate,createVibe59CodeCandidates,evaluateVibe59OfflinePatchEvidence} from '../tools/vibe2-v59-autonomy.mjs';
import {applyExactEdits} from '../tools/autonomous-safe-edit.mjs';
import {runCodegenCounterexampleRepair} from '../tools/vibe2-codegen-counterexample-repair.mjs';
import {applyVibe2CandidateToSource} from '../tools/vibe2-source-worker.mjs';
const revision='a'.repeat(40);
function fixture(t,target='web'){
 const repo=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-complex-'));t.after(()=>fs.rmSync(repo,{recursive:true,force:true}));
 const root=path.join(repo,target==='web'?'web-games/rpg':'roblox-games/rpg');fs.mkdirSync(root,{recursive:true});
 fs.writeFileSync(path.join(repo,'game-catalog.json'),JSON.stringify({games:[{id:'rpg',webPath:'web-games/rpg',robloxProjectPath:'roblox-games/rpg'}]}));
 return {repo,root};
}
test('canonical Vibe2 source worker physically applies an existing production UI SVG asset edit on an isolated game branch',t=>{
 const repo=fs.mkdtempSync(path.join(os.tmpdir(),'vibe59-asset-source-'));t.after(()=>fs.rmSync(repo,{recursive:true,force:true}));
 const relative='assets/snail.svg',project='web-games/asset-test';
 const originalFile=path.resolve('assets/logo-sprite-snail.svg'),original=fs.readFileSync(originalFile,'utf8');
 const sourceRoot=path.join(repo,project),target=path.join(sourceRoot,relative);
 fs.mkdirSync(path.dirname(target),{recursive:true});fs.writeFileSync(target,original);
 const git=(...args)=>{const r=spawnSync('git',args,{cwd:repo,encoding:'utf8',timeout:15000});
  assert.equal(r.status,0,r.stderr||r.error?.message);};
 git('init','-q');git('config','user.email','vibe2-tests@example.invalid');
 git('config','user.name','Vibe2 Test');git('add','--',project);
 git('commit','-qm','original existing production SVG asset');
 git('switch','-q','-c','vibe2/candidate/existing-svg-asset');
 const old=original.match(/<g id="n"[^>]*>[\s\S]*?<\/g>/)?.[0];
 assert.ok(old&&old.includes('fill="#c78353"'));
 const edit={path:relative,find:old,replace:old.replace('fill="#c78353"','fill="#81938b"')};
 const candidate={edits:[edit],newFiles:[],replaceFiles:[]};
 const candidateRoot=path.join(repo,'.vibe2/candidates/existing-svg-asset');
 assert.throws(()=>applyVibe2CandidateToSource({cwd:repo,sourceRoot,candidateRoot,candidate:{
  ...candidate,edits:[edit,{path:relative,find:'nonexistent-svg-anchor',replace:'invalid'}]}}),
  /edit find 불일치/);
 assert.equal(fs.readFileSync(target,'utf8'),original,'atomic validation preserves original art on failure');
 const applied=applyVibe2CandidateToSource({cwd:repo,sourceRoot,candidateRoot,candidate});
 assert.equal(applied.branch,'vibe2/candidate/existing-svg-asset');
 assert.deepEqual(applied.changedFiles,[relative]);
 assert.equal(fs.readFileSync(target,'utf8'),original.replace(old,edit.replace));
 assert.equal(fs.readFileSync(originalFile,'utf8'),original,'canonical live game source is not touched by isolated regression');
 const diff=spawnSync('git',['diff','--name-only'],{cwd:repo,encoding:'utf8',timeout:15000});
 assert.equal(diff.status,0);assert.equal(diff.stdout.trim(),project+'/'+relative);
});
test('eight approved existing functions execute in exact order in one original WEB owner function',t=>{
  const {root}=fixture(t);
  const effects=['prepare','validate','draw','sound','updateHud','updateScene','notify','finish'];
  const source='const events=[];\n'+effects.map(name=>
    'function '+name+'(){events.push("'+name+'");}').join('\n')+
    '\nfunction triggerAction(){events.push("original");}\n';
  const file=path.join(root,'game.js');fs.writeFileSync(file,source);
  const ownerGoal='When function triggerAction runs, call '+effects.join(', ');
  const candidate=createVibe2ComplexCandidate({
    order:{selectedTask:{gameId:'rpg',ownerDirective:true,goal:ownerGoal}},
    sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseCommit:revision
  });
  assert.equal(candidate.edits.length,1);
  assert.equal(candidate.vibe59DesignSteps.length,8);
  assert.equal(candidate.runtimeVerified,false);
  const docs=new Map([['game.js',source]]);
  applyExactEdits(root,candidate.edits,{documents:docs});
  const executed=vm.runInNewContext(docs.get('game.js')+'triggerAction();events;');
  assert.deepEqual(Array.from(executed),['original',...effects]);
  assert.equal(fs.readFileSync(file,'utf8'),source,'original game source must stay unchanged in candidate planning');
});

test('natural owner request compiles two real source edits atomically through the existing V59 entry',t=>{
 const {repo,root}=fixture(t),source='const state={dead:false,hp:10};\nfunction hit(a){\n a.hp -= 1;\n}\nfunction reward(a){\n hit(a);\n a.hp += 1;\n}';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 hit에서 a.dead이면 중단해; 함수 reward에서 a.dead이면 중단해'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 assert.equal(candidate.vibe59CodeKind,'COMPLEX_OWNER_INTENT');assert.equal(candidate.edits.length,2);
 assert.equal(candidate.complexPlan.atomCount,2);
 assert.equal(candidate.vibe59DesignSteps[1].dependsOn[0],candidate.vibe59DesignSteps[0].id);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({hit,reward})');
 const dead={dead:true,hp:0};game.hit(dead);game.reward(dead);assert.equal(dead.hp,0);
 const alive={dead:false,hp:10};game.hit(alive);assert.equal(alive.hp,9);game.reward(alive);assert.equal(alive.hp,9);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
 assert.equal(candidate.runtimeVerified,false);
});
test('canonical complex candidates share the offline rejection and original revision audit',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const state={dead:false,hp:10};\nfunction hit(a){\n a.hp -= 1;\n}\nfunction refresh(a){a.hp;}\nfunction draw(a){a.dead;}\n';
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 hit에서 a.dead이면 중단해'};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const candidate=createVibe59CodeCandidates(options);
 const audit=candidate.vibe59OfflineAudit;
 assert.ok(audit);assert.equal(audit.editCount,1);
 assert.equal(audit.runtimeVerified,false);
 assert.throws(()=>createVibe59CodeCandidates({...options,order:{...order,
  vibe59RejectedCandidateFingerprints:[audit.fingerprint]}}),/REPEATED_FAILED_CANDIDATE/);
 fs.appendFileSync(file,'// unrelated change');
 assert.throws(()=>evaluateVibe59OfflinePatchEvidence({...options,candidate}),/STALE_SOURCE/);
 fs.writeFileSync(file,source);
 const linked=createVibe59CodeCandidates({...options,order:{baseCommit:revision,selectedTask:{
  gameId:'rpg',ownerDirective:true,goal:'When function hit runs, call refresh, draw'}}});
 assert.equal(linked.vibe59CodeKind,'SOURCE_BOUND_COMPLEX_CHAIN');
 assert.equal(linked.vibe59OfflineAudit.runtimeVerified,false);
 assert.throws(()=>createVibe59CodeCandidates({...options,order:{baseCommit:revision,
  vibe59RejectedCandidateFingerprints:[linked.vibe59OfflineAudit.fingerprint],selectedTask:{
  gameId:'rpg',ownerDirective:true,goal:'When function hit runs, call refresh, draw'}}}),/REPEATED_FAILED_CANDIDATE/);
 assert.equal(fs.readFileSync(file,'utf8'),source);
});
test('stale source, conflicting writes, cycle and ungrounded fields block unchanged originals',t=>{
 const {root}=fixture(t),source='const state={dead:false};\nfunction hit(a){\n a.hp-=1;\n}';
 const file=path.join(root,'game.js');fs.writeFileSync(file,source);
 const order={ownerApproved:true,baseRevisionSha:revision,goal:'함수 hit에서 a.dead이면 중단해'};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision};
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 fs.appendFileSync(file,'\n// new revision');assert.throws(()=>createComplexGameCandidate({plan,sourceRoot:root}),/STALE_SOURCE/);
 assert.equal(planComplexGameWork({...options,sourceIndex:plan.index}).status,'BLOCKED');
 fs.writeFileSync(file,source);
 const overlap=planComplexGameWork({...options,order:{...order,goal:'함수 hit에서 a.hp < 0이면 a.hp를 0로 설정해; 함수 hit에서 a.hp > 100이면 a.hp를 100로 설정해'}});
 assert.throws(()=>createComplexGameCandidate({plan:overlap,sourceRoot:root}),/OVERLAPPING/);
 const cycle=planComplexGameWork({...options,order:{...order,vibe59ComplexDependencies:{hit:['hit']}}});
 assert.equal(cycle.unresolved[0].code,'DEPENDENCY_CYCLE');
 assert.equal(planComplexGameWork({...options,order:{...order,goal:'함수 hit에서 a.unknown이면 중단해'}}).status,'BLOCKED');
 assert.equal(fs.readFileSync(file,'utf8'),source);
});
test('complex work decomposition preserves explicit order and rejects unresolved dependency selectors',t=>{
 const {root}=fixture(t),source='const state={dead:false};\nfunction first(a){\n a.hp-=1;\n}\nfunction second(a){\n a.hp-=1;\n}\nfunction third(a){\n a.hp-=1;\n}';
 const file=path.join(root,'game.js');fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 third에서 a.dead이면 중단해; 함수 second에서 a.dead이면 중단해; 함수 first에서 a.dead이면 중단해'};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision};
 const plan=dependencies=>planComplexGameWork({...options,order:{...order,vibe59ComplexDependencies:dependencies}});
 const ordered=plan({third:['second'],second:['first','first']});
 assert.equal(ordered.status,'BOUND');
 assert.deepEqual(ordered.nodes.map(node=>node.functionName),['first','second','third']);
 assert.deepEqual(ordered.nodes[1].dependsOn,[ordered.nodes[0].id]);
 assert.deepEqual(ordered.nodes[2].dependsOn,[ordered.nodes[1].id]);
 for(const [dependencies,code] of [
  [{ghost:['first']},'MISSING_DEPENDENCY_SELECTOR'],
  [{third:['ghost']},'MISSING_DEPENDENCY'],
  [{third:'second'},'INVALID_DEPENDENCY'],
  [['first'],'INVALID_DEPENDENCY'],
  [{third:[' second ']},'INVALID_DEPENDENCY'],
  [{third:['second'],second:['first'],first:['third']},'DEPENDENCY_CYCLE']
 ]){
  const rejected=plan(dependencies);assert.equal(rejected.status,'BLOCKED');assert.equal(rejected.unresolved[0].code,code);
 }
 assert.equal(fs.readFileSync(file,'utf8'),source);
});
test('Roblox source candidates retain server ownership and distinct multi-file source evidence',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const files=['server/Hit.server.luau','server/Award.server.luau'];
 const sources=['local defaults = { dead = false }\nlocal function hit(a)\n a.hp -= 1\nend\n',
  'local defaults = { dead = false }\nlocal function award(a)\n a.hp += 1\nend\n'];
 files.forEach((f,i)=>fs.writeFileSync(path.join(root,f),sources[i]));
 const candidate=createVibe59CodeCandidates({sourceRoot:root,responsibleFiles:files,target:'roblox',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 hit에서 a.dead이면 중단해; 함수 award에서 a.dead이면 중단해'}});
 assert.equal(candidate.edits.length,2);assert.ok(candidate.edits.every(e=>e.replace.includes('then return end')));
 assert.equal(candidate.complexPlan.atoms[0].beforeSha256,sourceDigest(sources[0]));
 assert.equal(candidate.sourceWrite,false);assert.equal(candidate.runtimeVerified,false);
});
test('counterexample repair rejects duplicate patches, stale evidence and unbounded retries',()=>{
 const original=sourceDigest('original'),mk=n=>({edits:[{path:'game.js',find:'old',replace:String(n)}]});
 const result=runCodegenCounterexampleRepair({sourceDigest:original,generate:({attempt})=>mk(attempt),
  evaluate:c=>c.edits[0].replace==='1'?{pass:true}:{pass:false,reproduced:true,failureSignature:'miss',responsibleSymbols:['hit']}});
 assert.equal(result.status,'CANDIDATE_VALIDATED');assert.equal(result.attempts.length,2);
 const duplicate=runCodegenCounterexampleRepair({sourceDigest:original,generate:()=>mk(0),
  evaluate:()=>({pass:false,reproduced:true,failureSignature:'miss',responsibleSymbols:['hit']})});
 assert.equal(duplicate.reason,'REPEATED_PATCH_FINGERPRINT');assert.equal(duplicate.attempts.length,1);
 const stale=runCodegenCounterexampleRepair({sourceDigest:original,generate:()=>mk(0),evaluate:()=>({pass:true}),failures:[{sourceDigest:'b'.repeat(64),reproduced:true,responsibleSymbols:['hit'],failureSignature:'miss'}]});
 assert.equal(stale.reason,'UNVERIFIED_COUNTEREXAMPLE');
});

// [회귀] 중복 후보로 예산을 낭비하지 않고 뒤따르는 새로운 패치만 평가한다.
test('counterexample repair skips duplicate fingerprints but tries a later grounded alternative',()=>{
 const sha=sourceDigest('original'),mk=n=>({edits:[{path:'game.js',find:'old',replace:String(n)}]});
 const evaluated=[];
 const result=runCodegenCounterexampleRepair({sourceDigest:sha,maxAttempts:3,approvedBudget:3,
  generate:({attempt,counterexamples})=>{
   if(attempt===2)assert.equal(counterexamples.length,1,'reproduced failure is retained');
   return mk(attempt===2?2:0);
  },
  evaluate:c=>{
   evaluated.push(c.edits[0].replace);
   return c.edits[0].replace==='2'?{pass:true,actualGamePlaytest:false}:
    {pass:false,reproduced:true,failureSignature:'hit-regression',responsibleSymbols:['hit']};
  }});
 assert.deepEqual(evaluated,['0','2']);
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.equal(result.attempts.length,2);
 assert.equal(result.counterexamples.length,1);
 assert.equal(result.sourceWrite,false);assert.equal(result.runtimeVerified,false);
});

test('counterexample repair skips known failed patch evidence and rejects malformed budgets',()=>{
 const sha=sourceDigest('original'),mk=n=>({edits:[{path:'game.js',find:'old',replace:String(n)}]});
 const fingerprint=sourceDigest(JSON.stringify(mk(0).edits)),evaluated=[];
 const options={sourceDigest:sha,maxAttempts:3,approvedBudget:3,
  failures:[{sourceDigest:sha,reproduced:true,failureSignature:'known-defect',
   responsibleSymbols:['hit'],patchFingerprint:fingerprint}],
  generate:({attempt})=>mk(attempt===0?0:3),
  evaluate:c=>{evaluated.push(c.edits[0].replace);return {pass:true,actualGamePlaytest:false}}
 };
 const result=runCodegenCounterexampleRepair(options);
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.deepEqual(evaluated,['3']);
 assert.equal(result.attempts.length,1);
 for(const budget of [Number.NaN,Infinity,1.5,0,-1,'3']){
  assert.throws(()=>runCodegenCounterexampleRepair({...options,maxAttempts:budget}),/VIBE2_REPAIR_CONTRACT/);
 }
});

// [반례 수정 보호 회귀] 책임 밖 파일, 경로 이탈, 숨겨진 파일 추가를 평가 전에 차단한다.
test('counterexample repair limits edits to grounded responsible files',()=>{
 const sha=sourceDigest('original'),allowedPaths=['server/Fight.server.luau'];
 const evaluate=()=>{throw Error('OUT_OF_SCOPE_EDIT_REACHED_ORACLE')};
 const check=(candidate,expected)=>runCodegenCounterexampleRepair({
  sourceDigest:sha,allowedPaths,generate:()=>candidate,evaluate
 }).reason===expected;
 const edit=(path)=>({edits:[{path,find:'old',replace:'new'}]});
 for(const path of ['client/Fight.client.luau','server/Other.server.luau',
  '../server/Fight.server.luau','server/../server/Fight.server.luau',
  '/server/Fight.server.luau','C:/server/Fight.server.luau',
  'server\\\\Fight.server.luau','server//Fight.server.luau','server/./Fight.server.luau']){
  assert.equal(check(edit(path),'OUT_OF_SCOPE_REPAIR_EDIT'),true,path);
 }
 assert.equal(check({...edit(allowedPaths[0]),newFiles:[{path:'server/Evil.server.luau',content:'new'}]},
  'UNAPPROVED_REPAIR_FILE_CHANGE'),true);
 assert.equal(check({...edit(allowedPaths[0]),replaceFiles:[{path:allowedPaths[0],content:'new'}]},
  'UNAPPROVED_REPAIR_FILE_CHANGE'),true);
 const valid=runCodegenCounterexampleRepair({sourceDigest:sha,allowedPaths,
  generate:()=>edit(allowedPaths[0]),evaluate:()=>({pass:true,actualGamePlaytest:false})});
 assert.equal(valid.status,'CANDIDATE_VALIDATED');
 assert.deepEqual(valid.attempts.map(row=>row.pass),[true]);
 assert.equal(valid.sourceWrite,false);
 assert.equal(valid.runtimeVerified,false);
});

// [실제 실행 반례] 정상 동작만 통과한 가짜 수정은 재현으로 거부하고, 수정 면적이 작은 성공안을 채택한다.
test('counterexample repair reproduces a dead-target bug and compares two real fixes',()=>{
 const original='function hit(target) {target.hp -= 10;return target.hp;}';
 const sha=sourceDigest(original);
 const failure={sourceDigest:sha,reproduced:true,failureSignature:'dead-target-damaged',
  responsibleSymbols:['hit']};
 const replacements=[
  'target.hp -= 10; /* unchanged bug */',
  'if (target.dead) { return target.hp; } target.hp -= 10;',
  'if (!target.dead) target.hp -= 10;'
 ];
 const candidate=index=>({edits:[{path:'server/Fight.server.luau',
  find:'target.hp -= 10;',replace:replacements[index]}]});
 const run=(patch,target)=>{
  const source=patch?original.replace(patch.edits[0].find,patch.edits[0].replace):original;
  return vm.runInNewContext(source+'\nhit(target);',{target});
 };
 const replayed=[],evaluated=[];
 const result=runCodegenCounterexampleRepair({
  sourceDigest:sha,failures:[failure],allowedPaths:['server/Fight.server.luau'],
  maxAttempts:3,approvedBudget:3,compareValidated:true,
  generate:({attempt})=>candidate(attempt),
  evaluate:patch=>{
   evaluated.push(patch.edits[0].replace);
   // 기존 회귀검사는 일반 전투만 통과시키므로 미수정 결함까지 검출하지 못한다.
   assert.equal(run(patch,{hp:50,dead:false}),40);
   return {pass:true,actualGamePlaytest:false};
  },
  replay:({phase,sourceDigest:boundSha,failure:row,candidate:patch,fingerprint})=>{
   assert.equal(boundSha,sha);
   assert.equal(row.failureSignature,failure.failureSignature);
   const hp=run(patch,{hp:50,dead:true});
   replayed.push({phase,hp,fingerprint});
   return {sourceDigest:sha,failureSignature:row.failureSignature,
    patchFingerprint:fingerprint,reproduced:hp===40};
  }
 });
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.equal(result.causalReplayVerified,true);
 assert.equal(result.runtimeVerified,false);
 assert.equal(result.sourceWrite,false);
 assert.equal(result.candidate.edits[0].replace,replacements[2]);
 assert.deepEqual(result.attempts.map(item=>item.pass),[false,true,true]);
 assert.deepEqual(result.attempts.map(item=>item.causalReplayVerified),[false,true,true]);
 assert.deepEqual(replayed.map(item=>item.phase),['BEFORE','AFTER','AFTER','AFTER']);
 assert.deepEqual(evaluated,replacements);
 assert.equal(result.selection.validated,2);
 assert.equal(result.selection.evaluated,3);
 assert.equal(result.selection.modifiedFiles,1);
 assert.equal(result.counterexamples.length,2);
});

// [거짓 검증 차단] 최초 오류의 재현 실패, 다른 후보 지문, 비동기 오라클을 거부한다.
// [최종 후보 재검증] 뒤 후보가 발견한 반례로 이전 성공 후보의 유효성을 다시 검사한다.
test('counterexample repair invalidates earlier winners against later discovered failures',()=>{
 const original='function hit(t){t.hp -= 10;return t.hp;}';
 const sha=sourceDigest(original);
 const candidates=['t.hp = Math.max(0,t.hp-10);','t.hp = Math.max(0,t.hp-20);',
  'if (!t.dead) t.hp = Math.max(0,t.hp-10);'].map(replace=>({
   edits:[{path:'game.js',find:'t.hp -= 10;',replace}]}));
 const initial={sourceDigest:sha,reproduced:true,failureSignature:'negative-hp',
  responsibleSymbols:['hit'],scenarioId:'zero'};
 const execute=(candidate,scenario)=>{
  const code=candidate?original.replace(candidate.edits[0].find,candidate.edits[0].replace):original;
  const t=scenario==='zero'?{hp:0,dead:false}:{hp:50,dead:true};
  return vm.runInNewContext(code+'\nhit(t);',{t});
 };
 const options={sourceDigest:sha,failures:[initial],allowedPaths:['game.js'],compareValidated:true,
  generate:({attempt})=>candidates[attempt],maxAttempts:3,approvedBudget:3,
  evaluate:(candidate,{attempt})=>{
   assert.equal(execute(candidate,'zero'),0);
   if(attempt===1){
    assert.notEqual(execute(candidate,'dead'),50);
    return {pass:false,reproduced:true,failureSignature:'dead-damage',responsibleSymbols:['hit'],scenarioId:'dead'};
   }
   return {pass:true};
  },
  replay:({failure,candidate,fingerprint})=>({
   sourceDigest:sha,failureSignature:failure.failureSignature,patchFingerprint:fingerprint,
   reproduced:failure.scenarioId==='zero'?execute(candidate,'zero')<0:execute(candidate,'dead')!==50
  })};
 const result=runCodegenCounterexampleRepair(options);
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.deepEqual(result.candidate,candidates[2]);
 assert.equal(result.selection.validated,1);
 assert.equal(result.attempts[0].pass,true,'historical initial observation remains intact');
 assert.equal(result.attempts[0].finalCounterexamplesVerified,false);
 assert.equal(result.attempts[0].finalFailureSignature,'dead-damage');
 assert.equal(result.attempts[0].causalReplayVerified,false);
 assert.equal(result.attempts[2].finalCounterexamplesVerified,true);
 assert.equal(result.causalReplayVerified,true);
 assert.equal(result.runtimeVerified,false);
 assert.equal(result.sourceWrite,false);
 const exhausted=runCodegenCounterexampleRepair({...options,maxAttempts:2,approvedBudget:2});
 assert.equal(exhausted.status,'BLOCKED');
 assert.equal(exhausted.reason,'COUNTEREXAMPLE_REPLAY_NOT_RESOLVED');
 assert.equal(exhausted.attempts[0].finalCounterexamplesVerified,false);
});

test('counterexample replay fails closed on invalid provenance and unresolved bugs',()=>{
 const sha=sourceDigest('legacy'),failure={sourceDigest:sha,reproduced:true,
  failureSignature:'dead-hit',responsibleSymbols:['attack']};
 const generate=()=>({edits:[{path:'server/Game.server.luau',find:'bad',replace:'stillBad'}]});
 const options={sourceDigest:sha,failures:[failure],generate,evaluate:()=>({pass:true}),
  allowedPaths:['server/Game.server.luau'],maxAttempts:2,approvedBudget:2};
 const baseline=runCodegenCounterexampleRepair({...options,
  replay:()=>({sourceDigest:sha,failureSignature:'unrelated',reproduced:true})});
 assert.equal(baseline.reason,'COUNTEREXAMPLE_BASELINE_NOT_REPRODUCED');
 assert.equal(baseline.attempts.length,0);
 let evaluations=0;
 const failureResult=runCodegenCounterexampleRepair({...options,
  evaluate:()=>{evaluations++;return {pass:true}},
  replay:({phase,fingerprint})=>({sourceDigest:sha,failureSignature:'dead-hit',
   patchFingerprint:phase==='AFTER'?'wrong-candidate':fingerprint,
   reproduced:phase==='BEFORE'})});
 assert.equal(failureResult.reason,'COUNTEREXAMPLE_REPLAY_NOT_RESOLVED');
 assert.equal(failureResult.status,'BLOCKED');
 assert.deepEqual(failureResult.attempts.map(item=>item.pass),[false]);
 assert.equal(evaluations,1,'duplicate failed candidates are not re-evaluated');
 assert.throws(()=>runCodegenCounterexampleRepair({...options,replay:()=>Promise.resolve({})}),
  /VIBE2_REPAIR_SYNCHRONOUS_REPLAY_REQUIRED/);
 assert.throws(()=>runCodegenCounterexampleRepair({...options,replay:()=>({}),failures:[]}),
  /VIBE2_REPAIR_CONTRACT/);
});

// [함수 범위 회귀] 생성한 전체 문자열 패치가 아닌 실제 바뀐 부분만 원본 함수와 대조한다.
test('repair checks generated semantic diff against source-indexed owned function',t=>{
 const {root}=fixture(t),filename=path.join(root,'game.js');
 const original=[
  'function hit(target){target.hp -= 10;return target.hp;}',
  'function save(){return 1;}',
  'function draw(){return 1;}'
 ].join('\n');
 fs.writeFileSync(filename,original);
 const index=buildGameSourceIndex({sourceRoot:root,responsibleFiles:['game.js'],target:'web'});
 const owner=index.symbols.find(symbol=>symbol.name==='hit');
 assert.ok(owner,'original hit symbol is present in source index');
 const evaluate=()=>({pass:true,actualGamePlaytest:false});
 const options={sourceDigest:index.digest,sourceIndex:index,allowedPaths:['game.js'],
  allowedSymbolIds:[owner.id],semanticDiffBudget:96,evaluate,maxAttempts:2,approvedBudget:2};
 const patch=(find,replace)=>({edits:[{path:'game.js',find,replace}]});
 const checked=candidate=>runCodegenCounterexampleRepair({...options,generate:()=>candidate});
 const find=original.slice(owner.start,owner.end);
 const good=find.replace('target.hp -= 10;','if (!target.dead) target.hp -= 10;');
 assert.notEqual(find,good);
 const valid=checked(patch(find,good));
 assert.equal(valid.status,'CANDIDATE_VALIDATED');
 assert.equal(valid.sourceWrite,false);
 assert.equal(valid.runtimeVerified,false);
 const outside=checked(patch('return 1;','return 2;'));
 assert.equal(outside.reason,'STALE_OR_AMBIGUOUS_REPAIR_ANCHOR');
 const unowned=checked(patch('function save(){return 1;}','function save(){return 2;}'));
 assert.equal(unowned.reason,'UNOWNED_REPAIR_SYMBOL_DELTA');
 const crossed=checked(patch('return target.hp;}\nfunction save(){return 1;',
  'return target.hp;}\nfunction save(){return 2;'));
 assert.equal(crossed.reason,'UNOWNED_REPAIR_SYMBOL_DELTA');
 const stale=checked(patch('target.hp *= 7;','target.hp -= 10;'));
 assert.equal(stale.reason,'STALE_OR_AMBIGUOUS_REPAIR_ANCHOR');
 const oversized=runCodegenCounterexampleRepair({...options,semanticDiffBudget:12,
  generate:()=>patch(find,good)});
 assert.equal(oversized.reason,'REPAIR_SEMANTIC_DIFF_BUDGET_EXCEEDED');
 const changed=JSON.parse(JSON.stringify(index));
 changed.files[0].source+='// stale';
 assert.throws(()=>runCodegenCounterexampleRepair({...options,sourceIndex:changed,
  generate:()=>patch(find,good)}),/VIBE2_REPAIR_SOURCE_INDEX_STALE/);
 assert.equal(fs.readFileSync(filename,'utf8'),original);
});

// [다중 편집] 합산 변경 예산과 명시한 책임 함수 목록을 모두 지켜야 검증한다.
test('repair counts actual semantic edits across multiple owned functions',t=>{
 const {root}=fixture(t),filename=path.join(root,'game.js');
 const original='function hit(t){t.hp -= 1;}\nfunction heal(t){t.hp += 1;}';
 fs.writeFileSync(filename,original);
 const index=buildGameSourceIndex({sourceRoot:root,responsibleFiles:['game.js'],target:'web'});
 const ids=index.symbols.filter(row=>['hit','heal'].includes(row.name)).map(row=>row.id);
 assert.equal(ids.length,2);
 const candidate={edits:[
  {path:'game.js',find:'t.hp -= 1;',replace:'if (!t.dead) t.hp -= 1;'},
  {path:'game.js',find:'t.hp += 1;',replace:'if (!t.dead) t.hp += 1;'}
 ]};
 const options={sourceDigest:index.digest,sourceIndex:index,allowedPaths:['game.js'],
  allowedSymbolIds:ids,semanticDiffBudget:96,generate:()=>candidate,
  evaluate:()=>({pass:true})};
 assert.equal(runCodegenCounterexampleRepair(options).status,'CANDIDATE_VALIDATED');
 assert.equal(runCodegenCounterexampleRepair({...options,allowedSymbolIds:[ids[0]]})
  .reason,'UNOWNED_REPAIR_SYMBOL_DELTA');
 assert.equal(runCodegenCounterexampleRepair({...options,semanticDiffBudget:16})
  .reason,'REPAIR_SEMANTIC_DIFF_BUDGET_EXCEEDED');
 assert.equal(fs.readFileSync(filename,'utf8'),original);
});

test('real line-defense source prevents dead attacks and duplicate death rewards while normal combat stays identical',()=>{
 const root='web-games/line-defense';
 const index=buildGameSourceIndex({sourceRoot:root,responsibleFiles:['index.html']});
 const actual=index.files[0].source;
 const names=['team','hit','clamp','attackPower','killReward','onEnemyKilled'];
 const definitions=names.map(name=>{const s=index.symbols.find(s=>s.name===name);return actual.slice(s.start,s.end)}).join('\n');
 const run=source=>{
  const context=vm.createContext({innerWidth:420,Math});
  vm.runInContext('let save={killRewardLv:0};let s={time:10,stage:1,money:0,maxMoney:800,strikes:[],shake:0,ally:{hp:1200},enemy:{hp:1500}};'+source+';globalThis.api={team,hit,s};',context);
  return context.api;
 };
 const make=(extra={})=>({x:100,team:'enemy',dead:false,hp:100,cd:0,flash:0,atk:10,rate:1,range:50,speed:0,size:20,...extra});
 const baseline=run(definitions.replace('  if ((a.dead || t.dead)) return;','').replace('  if (f.dead) return;',''));
 const before=make({x:98,team:'ally'});baseline.team([make({dead:true,hp:0})],[before],'enemy',.016);
 assert.equal(before.hp,90,'original game reproduces dead attacker damaging a living unit');
 const game=run(definitions),ally=make({x:98,team:'ally'});
 game.team([make({dead:true,hp:0})],[ally],'enemy',.016);assert.equal(ally.hp,100);
 const attacker=make({team:'ally'}),target=make({hp:10,reward:5});
 game.hit(attacker,target,[target]);assert.equal(target.hp,0);assert.equal(target.dead,true);assert.equal(game.s.money,5);
 attacker.cd=0;game.hit(attacker,target,[target]);assert.equal(target.hp,0);assert.equal(game.s.money,5);
 const live=make({team:'ally'}),liveTarget=make();game.hit(live,liveTarget,[liveTarget]);assert.equal(liveTarget.hp,90);
 const miss=make({x:200,team:'ally',range:1});game.team([miss],[],'ally',.016);assert.equal(game.s.enemy.hp,1500);
 assert.match(actual,/KEY='jaewoon-line-defense-v1',TEST_KEY='jaewoon-line-defense-test-v1'/);
});

test('event-state-UI and bounded existing writes synthesize executable source without new save keys',t=>{
 const {repo,root}=fixture(t);
 const source='const state={ready:true,active:false,hp:10};\nfunction give(){state.hp=state.hp+1;}\nfunction render(){state.active=true;}\nfunction collect(){\n give();\n}\nfunction update(){\n state.hp = nextHp;\n}';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 collect에서 give 호출 뒤 render를 호출해; 함수 update에서 state.hp를 0에서 100까지 제한해'};
 const c=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,c.edits,{documents:docs});
 const ctx={nextHp:120};vm.runInNewContext(docs.get('game.js')+';collect();update();globalThis.result=state;',ctx);
 assert.equal(ctx.result.active,true);assert.equal(ctx.result.hp,100);
 assert.equal(c.edits.length,2);assert.equal(c.runtimeVerified,false);
});

test('ten supported source fixtures execute deterministically and thirteen steps complete in one atomic candidate',t=>{
 const {repo,root}=fixture(t);let baselineAttempts=0,attempts=0,verified=0;
 for(let fixtureId=0;fixtureId<10;fixtureId++){
  const source='const data={dead:false,hp:10};\nfunction hit(a){\n a.hp -= '+(fixtureId+1)+';\n}\nfunction award(a){\n a.hp += 1;\n}';
  fs.writeFileSync(path.join(root,'game.js'),source);
  const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
   order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 hit에서 a.dead이면 중단해; 함수 award에서 a.dead이면 중단해'}};
  if(createVibe59CodeCandidate(options))baselineAttempts++;
  const c=createVibe59CodeCandidates(options);
  if(c.edits.length)attempts++;
  const docs=new Map([['game.js',source]]);applyExactEdits(root,c.edits,{documents:docs});
  const game=vm.runInNewContext(docs.get('game.js')+';({hit,award})'),a={dead:true,hp:0};game.hit(a);game.award(a);
  assert.equal(a.hp,0);verified++;
 }
 assert.equal(baselineAttempts,0);assert.equal(attempts,10);assert.equal(verified,10);
 const source='const data={dead:false};\n'+Array.from({length:13},(_,i)=>'function f'+i+'(a){a.hp -= 1;}').join('\n');
 fs.writeFileSync(path.join(root,'game.js'),source);
 const order={ownerApproved:true,goal:Array.from({length:13},(_,i)=>'함수 f'+i+'에서 a.dead이면 중단해').join('; ')};
 const plan=planComplexGameWork({order,sourceRoot:root,responsibleFiles:['game.js'],baseRevisionSha:revision});
 const c=createComplexGameCandidate({plan,sourceRoot:root});assert.equal(c.edits.length,13);
 assert.equal(c.complexPlan.deferredWaves.length,0);assert.equal(c.complexPlan.completedWave,1);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,c.edits,{documents:docs});
 const functions=vm.runInNewContext(docs.get('game.js')+';['+Array.from({length:13},(_,i)=>'f'+i).join(',')+']');
 const alive={dead:false,hp:30},dead={dead:true,hp:30};
 for(const fn of functions){fn(alive);fn(dead)}
 assert.equal(alive.hp,17);assert.equal(dead.hp,30);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

test('historical five zero-attempt inputs replay exact owner goals without fabricating broad coding success',()=>{
 const cases=JSON.parse(gunzipSync(fs.readFileSync('qa/vibe59-history.json.gz')));
 assert.equal(cases.length,5);let zeroAttemptBaseline=0,blocked=0;
 for(const row of cases){
  assert.equal(sourceDigest(row.goal),row.goalSha256);assert.equal(row.baselineRunId,40830930094);
  zeroAttemptBaseline+=row.baselineAttempts===0?1:0;
  const intent=compileComplexOwnerIntent({order:{selectedTask:row},target:row.target,baseRevisionSha:row.sourceRevision});
  assert.ok(intent.unresolved.length,row.id);blocked++;
  if(!row.ownerDirective)assert.equal(intent.ownerDirectiveReference.verifiedFromOwnerOrder,false);
 }
 assert.equal(zeroAttemptBaseline,5);assert.equal(blocked,5);
});

test('server-local state guards follow original nil validation and cannot run before state initialization',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source='local defaults = { dead = false }\nlocal function hit(player)\n local state = profiles[player]\n if not state then return end\n state.hp -= 1\nend\n';
 fs.writeFileSync(path.join(root,'server/Game.server.luau'),source);
 const options={order:{ownerApproved:true,goal:'함수 hit에서 state.dead이면 중단해'},sourceRoot:root,responsibleFiles:['server/Game.server.luau'],target:'roblox',baseRevisionSha:revision};
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 const c=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 assert.match(c.edits[0].replace,/if not state then return end\n\n  if state\.dead then return end/);
 fs.writeFileSync(path.join(root,'server/Game.server.luau'),source.replace(' if not state then return end\n',''));
 assert.equal(planComplexGameWork(options).status,'BLOCKED');
});

test('server-local native Luau executes emitted multi-file changes with live and dead actors',{skip:!process.env.VIBE2_LUAU_BINARY},t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const files=['server/Hit.server.luau','server/Award.server.luau'];
 const source=['local defaults = {dead=false}\nlocal function hit(a)\n a.hp -= 1\nend\n',
  'local defaults = {dead=false}\nlocal function award(a)\n a.hp += 1\nend\n'];
 files.forEach((f,i)=>fs.writeFileSync(path.join(root,f),source[i]));
 const plan=planComplexGameWork({sourceRoot:root,responsibleFiles:files,target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 hit에서 a.dead이면 중단해; 함수 award에서 a.dead이면 중단해'}});
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'}),docs=new Map(files.map((f,i)=>[f,source[i]]));
 applyExactEdits(root,candidate.edits,{documents:docs});
 const code=[...docs.values()].join('\n')+'\nlocal a={dead=true,hp=0}\nhit(a)\naward(a)\nassert(a.hp==0)\na.dead=false\na.hp=10\nhit(a)\nassert(a.hp==9)\naward(a)\nassert(a.hp==10)\nprint("NATIVE_LUAU_COMPLEX=PASS; ROBLOX_PLAYTEST=UNVERIFIED")';
 const file=path.join(root,'probe.luau');fs.writeFileSync(file,code);
 const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[file],{encoding:'utf8',timeout:10000});
 assert.equal(result.status,0,result.stderr);assert.match(result.stdout,/NATIVE_LUAU_COMPLEX=PASS/);
 assert.equal(candidate.runtimeVerified,false);
});

test('ordinary owner combat language discovers actual damage, caller and iteration owners without supplied function names',t=>{
 const {repo,root}=fixture(t);
 const current=fs.readFileSync('web-games/line-defense/index.html','utf8');
 const baseline=current.replace('\n  if ((a.dead || t.dead)) return;','').replace('\n  if (f.dead) return;','');
 fs.writeFileSync(path.join(root,'index.html'),baseline);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'죽은 유닛은 공격하지 않게 해; 죽은 대상은 다시 공격하지 않게 해'};
 const c=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['index.html'],target:'web',repositoryRoot:repo});
 assert.equal(c.edits.length,2);assert.equal(c.complexPlan.requirementCount,2);
 const docs=new Map([['index.html',baseline]]);applyExactEdits(root,c.edits,{documents:docs});
 assert.equal(docs.get('index.html'),current,'the engine reproduces the exact real game repair from source evidence');
 assert.equal(c.complexPlan.atoms.flatMap(a=>a.requirementIds).length,3);
 assert.ok(c.complexPlan.atoms.some(a=>a.derivation==='CALL_ARGUMENT_TO_EXISTING_ITERATION_PARAMETER'));
});

// 회귀: 기존 호출 뒤 연결에서도 실제 인자와 Luau 선언 순서를 증명한다.
test('existing-call forwards exact owner parameters and executes WEB state plus display',t=>{
 const {repo,root}=fixture(t);
 const source='const state={hp:0,shown:0};\nfunction give(){state.hp+=1;}\nfunction render(actor){state.shown=state.hp+actor.offset;}\nfunction collect(actor){\n give();\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 const candidate=createVibe59CodeCandidates(options);
 assert.match(candidate.edits[0].replace,/render\(actor\);/);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const result=vm.runInNewContext(docs.get('game.js')+'collect({offset:4});collect({offset:7});state;');
 assert.equal(result.hp,2);assert.equal(result.shown,9);
 assert.equal(candidate.runtimeVerified,false);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

test('existing-call blocks guessed, default, rest and shadowed argument bindings',t=>{
 const {root}=fixture(t);
 const source='function give(){}\nfunction render(actor){}\nfunction collect(actor){\n give();\n}\n';
 const options={sourceRoot:root,responsibleFiles:['game.js'],baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 for(const changed of [source.replace('render(actor)','render(other)'),
  source.replace('render(actor)','render(actor=1)'),source.replace('render(actor)','render(...actor)'),
  source.replace('give();','let actor={};\n give();'),
  source.replace('collect(actor)','collect(render)')]){
  fs.writeFileSync(path.join(root,'game.js'),changed);
  const plan=planComplexGameWork(options);
  assert.equal(plan.status,'BLOCKED');assert.equal(plan.unresolved[0].code,'CALL_PARAMETER_BINDING_UNPROVEN');
  assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),changed);
 }
});

// 회귀: 순서가 다른 시그니처도 같은 이름의 기존 매개변수만 사용한다.
test('existing-call forwards reordered verified WEB arguments and preserves original source',t=>{
 const {repo,root}=fixture(t);
 const source='const state={hp:0,shown:0};\nfunction give(){state.hp+=1;}\nfunction render(offset,actor){state.shown=state.hp+offset+actor.bias;}\nfunction collect(actor,offset){\n give();\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 const candidate=createVibe59CodeCandidates(options);
 assert.match(candidate.edits[0].replace,/render\(offset, actor\);/);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const state=vm.runInNewContext(docs.get('game.js')+'collect({bias:2},3);collect({bias:4},5);state;');
 assert.equal(state.hp,2);assert.equal(state.shown,11);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
 const subset=source.replace('render(offset,actor){state.shown=state.hp+offset+actor.bias;}',
  'render(offset){state.shown=state.hp+offset;}');
 fs.writeFileSync(path.join(root,'game.js'),subset);
 const subsetCandidate=createVibe59CodeCandidates(options);
 assert.match(subsetCandidate.edits[0].replace,/render\(offset\);/);
 const subsetDocs=new Map([['game.js',subset]]);
 applyExactEdits(root,subsetCandidate.edits,{documents:subsetDocs});
 const subsetState=vm.runInNewContext(subsetDocs.get('game.js')+'collect({bias:9},5);state;');
 assert.equal(subsetState.hp,1);assert.equal(subsetState.shown,6);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),subset);
 fs.writeFileSync(path.join(root,'game.js'),source.replace('render(offset,actor)','render(offset,missing)'));
 const blocked=planComplexGameWork({...options,baseRevisionSha:revision});
 assert.equal(blocked.status,'BLOCKED');assert.equal(blocked.unresolved[0].code,'CALL_PARAMETER_BINDING_UNPROVEN');
});

test('server-local Luau forwards reordered typed parameter names without inventing values',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const file='server/Game.server.luau';
 const source='local score = 0\nlocal function give()\n score += 1\nend\n'+
  'local function render(offset: number, actor: any)\n actor.shown = score + offset\nend\n'+
  'local function collect(actor: any, offset: number)\n give()\nend\n';
 fs.writeFileSync(path.join(root,file),source);
 const options={sourceRoot:root,responsibleFiles:[file],target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 assert.match(candidate.edits[0].replace,/render\(offset, actor\)/);
 const docs=new Map([[file,source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 if(process.env.VIBE2_LUAU_BINARY){
  const probe=path.join(root,'probe.luau');
  fs.writeFileSync(probe,docs.get(file)+'\nlocal actor={shown=0}\ncollect(actor,3)\nassert(actor.shown==4)\ncollect(actor,5)\nassert(actor.shown==7)\nprint("REORDERED_LUAU=PASS")');
  const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);assert.match(result.stdout,/REORDERED_LUAU=PASS/);
 }
 assert.equal(fs.readFileSync(path.join(root,file),'utf8'),source);
});

// [회귀] 실제 기존 인자를 전달하는 호출 뒤에도 소스 근거를 보존하면서 기존 UI 함수를 연결한다.
test('WEB existing-call anchors existing argument-bearing calls and preserves displayed state',t=>{
 const {repo,root}=fixture(t);
 const source='const state={hp:0,shown:0};\nfunction give(actor){state.hp+=actor.gain;}\nfunction render(actor){state.shown=state.hp+actor.offset;}\nfunction collect(actor){\n give(actor);\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 const candidate=createVibe59CodeCandidates(options);
 assert.match(candidate.edits[0].replace,/give\(actor\);\s+render\(actor\);/);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const state=vm.runInNewContext(docs.get('game.js')+'collect({gain:2,offset:3});collect({gain:4,offset:5});state;');
 assert.equal(state.hp,6);assert.equal(state.shown,11);
 assert.equal(candidate.runtimeVerified,false);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});
test('WEB existing-call anchors original property arguments without inventing values',t=>{
 const {repo,root}=fixture(t);
 const source='const state={hp:0,shown:0};\nfunction give(value){state.hp+=value;}\nfunction render(actor){state.shown=state.hp+actor.bias;}\nfunction collect(actor){\n give(actor.gain);\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 const candidate=createVibe59CodeCandidates(options),docs=new Map([['game.js',source]]);
 applyExactEdits(root,candidate.edits,{documents:docs});
 assert.match(candidate.edits[0].replace,/give\(actor\.gain\);\s+render\(actor\);/);
 const state=vm.runInNewContext(docs.get('game.js')+'collect({gain:3,bias:7});state;');
 assert.equal(state.hp,3);assert.equal(state.shown,10);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});
test('complex existing calls, duplicate anchors and string literals remain fail-closed',t=>{
 const {root}=fixture(t);
 const original='function give(v){}\nfunction render(actor){}\nfunction collect(actor){\n give(actor);\n}\n';
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 for(const modified of [
  original.replace('give(actor);','give(calculate(actor));'),
  original.replace('give(actor);','give("actor");'),
  original.replace('give(actor);','give(actor);\n give(actor);')
 ]){
  fs.writeFileSync(path.join(root,'game.js'),modified);
  const plan=planComplexGameWork(options);
  if(plan.status==='BOUND')assert.throws(()=>createComplexGameCandidate({plan,sourceRoot:root}),/CALL_ANCHOR/);
  else assert.ok(plan.unresolved.some(row=>/CALL_ANCHOR|CALL_OWNERSHIP/.test(row.code)));
  assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),modified);
 }
});
test('server-local native Luau connects verified parameterized call without changing source',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const file='server/Game.server.luau';
 const source='local score=0\nlocal function give(actor: any)\n score += actor.gain\nend\n'+
  'local function render(actor: any)\n actor.shown=score\nend\n'+
  'local function collect(actor: any)\n give(actor)\nend\n';
 fs.writeFileSync(path.join(root,file),source);
 const options={sourceRoot:root,responsibleFiles:[file],target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 assert.match(candidate.edits[0].replace,/give\(actor\)\s+render\(actor\)/);
 const docs=new Map([[file,source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 if(process.env.VIBE2_LUAU_BINARY){
  const probe=path.join(root,'probe.luau');
  fs.writeFileSync(probe,docs.get(file)+'\nlocal actor={gain=2,shown=0}\ncollect(actor)\nassert(actor.shown==2)\ncollect(actor)\nassert(actor.shown==4)');
  const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);
 }
 assert.equal(fs.readFileSync(path.join(root,file),'utf8'),source);
});

test('server-local native Luau existing-call preserves typed arguments and blocks later local declarations',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const file='server/Game.server.luau';
 const give='local score = 0\nlocal function give()\n score += 1\nend\n';
 const render='local function render(actor: any)\n actor.shown = score\nend\n';
 const collect='local function collect(actor: any)\n give()\nend\n';
 const options={sourceRoot:root,responsibleFiles:[file],target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 give 호출 뒤 render를 호출해'}};
 fs.writeFileSync(path.join(root,file),give+render+collect);
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 assert.match(candidate.edits[0].replace,/give\(\)\s+render\(actor\)/);
 const docs=new Map([[file,give+render+collect]]);applyExactEdits(root,candidate.edits,{documents:docs});
 if(process.env.VIBE2_LUAU_BINARY){
  const probe=path.join(root,'probe.luau');
  fs.writeFileSync(probe,docs.get(file)+'\nlocal actor={shown=0}\ncollect(actor)\nassert(actor.shown==1)\ncollect(actor)\nassert(actor.shown==2)\nprint("EXISTING_CALL_LUAU=PASS")');
  const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);assert.match(result.stdout,/EXISTING_CALL_LUAU=PASS/);
 }
 fs.writeFileSync(path.join(root,file),give+collect+render);
 const blocked=planComplexGameWork(options);
 assert.equal(blocked.status,'BLOCKED');assert.equal(blocked.unresolved[0].code,'CALL_PARAMETER_BINDING_UNPROVEN');
});

test('WEB owner event changes state, refreshes existing UI and saves exactly once per event in one edit',t=>{
 const {repo,root}=fixture(t);
 const source='const state={hp:0};\nconst ui={textContent:""};\nconst storage={writes:0,data:null};\n'+
  'function mutate(actor){state.hp+=actor.gain;}\n'+
  'function render(actor){ui.textContent=String(state.hp+actor.bias);}\n'+
  'function save(){storage.writes++;storage.data=JSON.stringify(state);}\n'+
  'function collect(actor){\n mutate(actor);\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
   goal:'함수 collect에서 mutate 호출 뒤 render 호출하고 save를 호출해'}};
 const candidate=createVibe59CodeCandidates(options);
 assert.equal(candidate.vibe59CodeKind,'COMPLEX_OWNER_INTENT');
 assert.equal(candidate.edits.length,1);
 assert.equal(candidate.complexPlan.atomCount,1);
 assert.equal(candidate.complexPlan.atoms[0].inputSymbols.length,3);
 assert.deepEqual(candidate.complexPlan.atoms[0].effects,['CALL_EXISTING_FUNCTION:render','CALL_EXISTING_FUNCTION:save']);
 assert.match(candidate.edits[0].replace,/mutate\(actor\);\s+render\(actor\);\s+save\(\);/);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const result=vm.runInNewContext(docs.get('game.js')+
  'collect({gain:3,bias:2});collect({gain:4,bias:1});({hp:state.hp,label:ui.textContent,writes:storage.writes,data:storage.data});');
 assert.equal(result.hp,7);
 assert.equal(result.label,'8');
 assert.equal(result.writes,2);
 assert.equal(JSON.parse(result.data).hp,7);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
 assert.equal(candidate.runtimeVerified,false);
});

test('WEB chain blocks duplicate save, missing UI, mismatched arguments and stale source without writing',t=>{
 const {root}=fixture(t);
 const good='const state={hp:0};\nfunction mutate(actor){state.hp+=actor.gain;}\n'+
  'function render(actor){state.shown=state.hp;}\nfunction save(){state.saved=state.hp;}\n'+
  'function collect(actor){mutate(actor);}\n';
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 mutate 호출 뒤 render 호출하고 save를 호출해'}};
 for(const changed of [
  good.replace('function save(){state.saved=state.hp;}\n',''),
  good.replace('function render(actor)','function render(unknown)'),
  good.replace('mutate(actor);}','mutate(actor);save();}'),
  good.replace('function save(){','function save(actor=1){')
 ]){
  fs.writeFileSync(path.join(root,'game.js'),changed);
  const plan=planComplexGameWork(options);
  assert.equal(plan.status,'BLOCKED');
  assert.ok(plan.unresolved.some(row=>/CALL_(OWNERSHIP|PARAMETER_BINDING)/.test(row.code)));
  assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),changed);
 }
 fs.writeFileSync(path.join(root,'game.js'),good);
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 fs.writeFileSync(path.join(root,'game.js'),good+'// main moved\n');
 assert.throws(()=>createComplexGameCandidate({plan,sourceRoot:root}),/STALE_SOURCE/);
});

test('Roblox server Luau chain preserves owned state, display, save and source without new RemoteEvents',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const file='server/Game.server.luau';
 const source='local state={hp=0,shown=0,saved=0,writes=0}\n'+
  'local function mutate(actor: any)\n state.hp += actor.gain\nend\n'+
  'local function render(actor: any)\n state.shown = state.hp + actor.bias\nend\n'+
  'local function save()\n state.saved = state.hp\n state.writes += 1\nend\n'+
  'local function collect(actor: any)\n mutate(actor)\nend\n';
 fs.writeFileSync(path.join(root,file),source);
 const options={sourceRoot:root,responsibleFiles:[file],target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'함수 collect에서 mutate 호출 뒤 render 호출하고 save를 호출해'}};
 const plan=planComplexGameWork(options);assert.equal(plan.status,'BOUND');
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/mutate\(actor\)\s+render\(actor\)\s+save\(\)/);
 const docs=new Map([[file,source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 if(process.env.VIBE2_LUAU_BINARY){
  const probe=path.join(root,'probe.luau');fs.writeFileSync(probe,docs.get(file)+
   '\ncollect({gain=3,bias=2})\nassert(state.hp==3 and state.shown==5 and state.saved==3 and state.writes==1)\n'+
   'collect({gain=4,bias=1})\nassert(state.hp==7 and state.shown==8 and state.saved==7 and state.writes==2)\n'+
   'print("SERVER_CHAIN_LUAU=PASS; ROBLOX_PLAYTEST=UNVERIFIED")');
  const run=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(run.status,0,run.stderr);assert.match(run.stdout,/SERVER_CHAIN_LUAU=PASS/);
 }
 assert.equal(fs.readFileSync(path.join(root,file),'utf8'),source);
 fs.writeFileSync(path.join(root,file),source.replace('local function save()\n','local function save(missing: any)\n'));
 assert.equal(planComplexGameWork(options).status,'BLOCKED');
});

test('name-free WEB request locates state writer, UI reader and original save without changing save key',t=>{
 const {repo,root}=fixture(t);
 const source='const state={hp:0};\nconst hud={textContent:""};\nconst data={writes:[],values:{}};\n'+
  'const localStorage={setItem(key,value){data.writes.push(key);data.values[key]=value;}};\n'+
  'function change(actor){state.hp+=actor.gain;}\n'+
  'function paint(actor){hud.textContent=String(state.hp+actor.bias);}\n'+
  'function persist(){localStorage.setItem("keep-save-key",JSON.stringify(state));}\n'+
  'function onClick(actor){\n change(actor);\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'상태 변경 후 화면 갱신하고 저장해'}};
 const sourcePlan=planComplexGameWork({...options,baseRevisionSha:revision});
 assert.equal(sourcePlan.status,'BOUND',JSON.stringify(sourcePlan.unresolved));
 const candidate=createVibe59CodeCandidates(options);
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/change\(actor\);\s+paint\(actor\);\s+persist\(\);/);
 assert.equal(candidate.complexPlan.atoms[0].derivation,'ORIGINAL_STATE_WRITE_UI_READ_STATIC_SAVE_CALL');
 assert.equal(candidate.complexPlan.atoms[0].inputSymbols.length,3);
 const docs=new Map([['game.js',source]]);
 applyExactEdits(root,candidate.edits,{documents:docs});
 const result=vm.runInNewContext(docs.get('game.js')+
  'onClick({gain:2,bias:3});onClick({gain:4,bias:2});({hp:state.hp,text:hud.textContent,writes:data.writes,saved:JSON.parse(data.values["keep-save-key"])});');
 assert.equal(result.hp,6);
 assert.equal(result.text,'8');
 assert.deepEqual([...result.writes],['keep-save-key','keep-save-key']);
 assert.equal(result.saved.hp,6);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

test('name-free WEB discovery blocks ambiguous event owners, dynamic save keys and duplicate view functions',t=>{
 const {root}=fixture(t),base='const state={hp:0};\nconst hud={textContent:""};\n'+
  'function change(actor){state.hp+=actor.gain;}\n'+
  'function paint(){hud.textContent=String(state.hp);}\n'+
  'function persist(){localStorage.setItem("keep-key",JSON.stringify(state));}\n'+
  'function click(actor){change(actor);}\n';
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'상태가 바뀌면 화면을 갱신하고 저장해'}};
 for(const text of [
  base+'function second(actor){change(actor);}\n',
  base.replace('function persist()', 'function persist2()').replace('"keep-key"','unknownKey'),
  base+'function extra(){hud.textContent=String(state.hp);}\n',
  base.replace('function click(actor){change(actor);}','function click(actor){change(actor);paint();}')
 ]){
  fs.writeFileSync(path.join(root,'game.js'),text);
  const plan=planComplexGameWork(options);
  assert.equal(plan.status,'BLOCKED');
  assert.ok(plan.unresolved.some(row=>row.code==='SEMANTIC_STATE_UI_SAVE_OWNER_UNPROVEN'),JSON.stringify(plan.unresolved));
  assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),text);
 }
});

test('Roblox name-free instruction edits multiple server damage files atomically and ignores client code',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
 const files=['server/Hit.server.luau','server/Combat.server.luau','client/Display.client.luau'];
 const sources=[
  'local defaults={dead=false}\nlocal function damage(victim: any)\n victim.hp -= 4\nend\n',
  'local defaults={dead=false}\nlocal function strike(victim: any)\n victim.hp -= 2\nend\n',
  'local defaults={dead=false}\nlocal function damage(victim: any)\n victim.hp -= 99\nend\n'
 ];
 files.forEach((file,i)=>fs.writeFileSync(path.join(root,file),sources[i]));
 const options={sourceRoot:root,responsibleFiles:files,target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'서버의 모든 전투 함수에서 죽은 대상 공격 금지'}};
 const plan=planComplexGameWork(options);
 assert.equal(plan.status,'BOUND',JSON.stringify(plan.unresolved));
 assert.equal(plan.nodes.length,2);
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 assert.equal(candidate.edits.length,2);
 assert.deepEqual(candidate.edits.map(row=>row.path).sort(),files.slice(0,2).sort());
 assert.equal(candidate.complexPlan.atoms.every(atom=>atom.derivation==='ORIGINAL_SERVER_HP_WRITE_MULTI_FILE'),true);
 const docs=new Map(files.map((file,i)=>[file,sources[i]]));
 applyExactEdits(root,candidate.edits,{documents:docs});
 for(const file of files.slice(0,2))assert.match(docs.get(file),/if victim\.dead then return end/);
 assert.equal(docs.get(files[2]),sources[2]);
 for(let i=0;i<files.length;i++)assert.equal(fs.readFileSync(path.join(root,files[i]),'utf8'),sources[i]);
 if(process.env.VIBE2_LUAU_BINARY){
  for(let i=0;i<2;i++){
   const probe=path.join(root,'probe'+i+'.luau');
   fs.writeFileSync(probe,docs.get(files[i])+'\nlocal victim={dead=true,hp=10}\n'+
    (i===0?'damage(victim)':'strike(victim)')+'\nassert(victim.hp==10)\n'+
    'victim.dead=false\n'+(i===0?'damage(victim)':'strike(victim)')+
    '\nassert(victim.hp=='+(i===0?'6':'8')+')\n');
   const run=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
   assert.equal(run.status,0,run.stderr);
  }
 }
 fs.writeFileSync(path.join(root,files[1]),sources[1]+'-- stale source\n');
 assert.throws(()=>createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'}),/STALE_SOURCE/);
});

test('Roblox multi-file guard blocks absent death state, client-only targets and more than twelve writes',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
 const names=['server/A.server.luau','server/B.server.luau'];
 const files=[...names,'client/C.client.luau'];
 const source='local defaults={dead=false}\nlocal function hit(target: any)\n target.hp -= 1\nend\n';
 files.forEach(file=>fs.writeFileSync(path.join(root,file),source));
 const order={ownerApproved:true,goal:'모든 서버 공격 함수에서 죽은 대상을 공격하지 않게 해'};
 const options={sourceRoot:root,responsibleFiles:files,target:'roblox',baseRevisionSha:revision,order};
 assert.equal(planComplexGameWork(options).status,'BOUND');
 fs.writeFileSync(path.join(root,names[1]),source.replace('dead=false','alive=true'));
 const missing=planComplexGameWork(options);
 assert.equal(missing.status,'BLOCKED');
 assert.ok(missing.unresolved.some(row=>row.code==='SEMANTIC_DEATH_FIELD_UNPROVEN'));
 const onlyClient=planComplexGameWork({...options,responsibleFiles:[files[2]]});
 assert.equal(onlyClient.status,'BLOCKED');
 for(let i=0;i<13;i++){
  const name='server/D'+i+'.server.luau';files.push(name);
  fs.writeFileSync(path.join(root,name),source);
 }
 fs.writeFileSync(path.join(root,names[1]),source);
 const over=planComplexGameWork({...options,responsibleFiles:files});
 assert.equal(over.status,'BLOCKED');
 assert.ok(over.unresolved.some(row=>row.code==='SEMANTIC_MULTIFILE_OWNER_UNPROVEN'));
});


test('name-free WEB semantic intent follows an actual non-state object through display and persistent storage',t=>{
 const {repo,root}=fixture(t);
 const source='const inventory={coins:0};\nconst label={textContent:""};\n'+
  'const localStorage={saved:{},writes:0,setItem(key,value){this.saved[key]=value;this.writes++;}};\n'+
  'function collect(item){inventory.coins+=item.count;}\n'+
  'function redraw(item){label.textContent=String(inventory.coins+item.bonus);}\n'+
  'function persist(){localStorage.setItem("inventory-v1",JSON.stringify(inventory));}\n'+
  'function onReward(item){\n collect(item);\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'상태 변경 후 화면 갱신하고 저장해'}};
 const plan=planComplexGameWork({...options,baseRevisionSha:revision});
 assert.equal(plan.status,'BOUND',JSON.stringify(plan.unresolved));
 const candidate=createVibe59CodeCandidates(options);
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/collect\(item\);\s+redraw\(item\);\s+persist\(\);/);
 const docs=new Map([['game.js',source]]);
 applyExactEdits(root,candidate.edits,{documents:docs});
 const result=vm.runInNewContext(docs.get('game.js')+
  'onReward({count:2,bonus:3});onReward({count:4,bonus:1});'+
  '({coins:inventory.coins,text:label.textContent,writes:localStorage.writes,saved:JSON.parse(localStorage.saved["inventory-v1"])});');
 assert.equal(result.coins,6);
 assert.equal(result.text,'7');
 assert.equal(result.writes,2);
 assert.equal(result.saved.coins,6);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

test('name-free WEB object discovery refuses shadowed, unrelated and competing original state owners',t=>{
 const {root}=fixture(t);
 const first='const inventory={coins:0};\nconst label={textContent:""};\n'+
  'function collect(item){inventory.coins+=item.count;}\n'+
  'function redraw(){label.textContent=String(inventory.coins);}\n'+
  'function persist(){localStorage.setItem("slot-v1",JSON.stringify(inventory));}\n'+
  'function onReward(item){collect(item);}\n';
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'상태 변경 후 화면 갱신하고 저장해'}};
 const second=first.replaceAll('inventory','wallet').replaceAll('coins','gold')
  .replaceAll('label','badge').replaceAll('collect','earn')
  .replaceAll('redraw','paint').replaceAll('persist','save')
  .replaceAll('onReward','onPurchase').replace('slot-v1','wallet-v1');
 for(const content of [
  first.replace('String(inventory.coins)','String(other.coins)'),
  first.replace('function redraw(){','function redraw(){const inventory={coins:300};'),
  first.replace('const inventory={coins:0};','function make(){const inventory={coins:0};}'),
  first+'\n'+second
 ]){
  fs.writeFileSync(path.join(root,'game.js'),content);
  const plan=planComplexGameWork(options);
  assert.equal(plan.status,'BLOCKED',JSON.stringify(plan.unresolved));
  assert.ok(plan.unresolved.some(row=>row.code==='SEMANTIC_STATE_UI_SAVE_OWNER_UNPROVEN'));
  assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),content);
 }
});


test('Roblox original server HP event binds one client receiver to its existing UI renderer',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
 const files=['server/Combat.server.luau','client/Hud.client.luau'];
 const server='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local HealthChanged = ReplicatedStorage:WaitForChild("HEALTH_CHANGED")\n'+
  'local function damage(player: any, state: any, amount: number)\n'+
  ' state.hp -= amount\n HealthChanged:FireClient(player, state.hp)\nend\n';
 const client='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local HealthChanged = ReplicatedStorage:WaitForChild("HEALTH_CHANGED")\n'+
  'local label={Text=""}\nlocal lastHp=0\n'+
  'local function remember(hp: number)\n lastHp = hp\nend\n'+
  'local function draw(hp: number)\n label.Text = tostring(hp)\nend\n'+
  'local function receive(hp: number)\n remember(hp)\nend\n'+
  'HealthChanged.OnClientEvent:Connect(receive)\n';
 const sources=[server,client];files.forEach((file,i)=>fs.writeFileSync(path.join(root,file),sources[i]));
 const options={sourceRoot:root,responsibleFiles:files,target:'roblox',baseRevisionSha:revision,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'로블록스 서버 체력 이벤트를 기존 클라이언트 화면에 연결해'}};
 const plan=planComplexGameWork(options);
 assert.equal(plan.status,'BOUND',JSON.stringify(plan.unresolved));
 assert.equal(plan.index.files[0].remotes[0].eventName,'HEALTH_CHANGED');
 assert.equal(plan.nodes[0].boundSymbols.length,3);
 const candidate=createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'});
 const throughCanonical=createVibe59CodeCandidates({...options,repositoryRoot:repo});
 assert.equal(throughCanonical.vibe59CodeKind,'COMPLEX_OWNER_INTENT');
 assert.deepEqual(throughCanonical.edits,candidate.edits);
 assert.equal(candidate.edits.length,1);
 assert.equal(candidate.edits[0].path,files[1]);
 assert.match(candidate.edits[0].replace,/remember\(hp\)\s+draw\(hp\)/);
 assert.equal(candidate.complexPlan.atoms[0].derivation,'EXISTING_REMOTE_SERVER_TO_CLIENT_UI');
 const docs=new Map(files.map((file,i)=>[file,sources[i]]));
 applyExactEdits(root,candidate.edits,{documents:docs});
 assert.equal(docs.get(files[0]),server);
 assert.equal((docs.get(files[1]).match(/draw\(hp\)/g)||[]).length,1);
 for(let i=0;i<2;i++)assert.equal(fs.readFileSync(path.join(root,files[i]),'utf8'),sources[i]);
 if(process.env.VIBE2_LUAU_BINARY){
  const probe=path.join(root,'remote-ui.luau');
  fs.writeFileSync(probe,'local connection=nil\nlocal event={OnClientEvent={Connect=function(self,fn) connection=fn end}}\n'+
   'local game={GetService=function(self,name) return {WaitForChild=function(self,key) return event end} end}\n'+
   docs.get(files[1])+
   '\nconnection(17)\nassert(lastHp==17 and label.Text=="17")\nconnection(5)\nassert(lastHp==5 and label.Text=="5")\n');
  const run=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(run.status,0,run.stderr);
 }
 fs.writeFileSync(path.join(root,files[0]),server+'-- a different deployed source\n');
 assert.throws(()=>createComplexGameCandidate({plan,sourceRoot:root,target:'roblox'}),/STALE_SOURCE/);
});

test('Roblox remote HUD source binding blocks wrong event, absent server evidence and duplicate UI call',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
 const files=['server/Damage.server.luau','client/HUD.client.luau'];
 const server='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local hpRemote = ReplicatedStorage:WaitForChild("HP_EVENT")\n'+
  'local function damage(player: any, state: any, amount: number)\n'+
  ' state.hp -= amount\n hpRemote:FireClient(player, state.hp)\nend\n';
 const client='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local hpRemote = ReplicatedStorage:WaitForChild("HP_EVENT")\n'+
  'local label={Text=""}\nlocal lastHp=0\n'+
  'local function remember(hp: number)\n lastHp = hp\nend\n'+
  'local function draw(hp: number)\n label.Text = tostring(hp)\nend\n'+
  'local function receive(hp: number)\n remember(hp)\nend\n'+
  'hpRemote.OnClientEvent:Connect(receive)\n';
 const options={sourceRoot:root,responsibleFiles:files,target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'기존 서버 체력 변경을 클라이언트 화면에 반영해'}};
 for(const changed of [
  [server,client.replace('WaitForChild("HP_EVENT")','WaitForChild("OTHER_EVENT")')],
  [server.replace('hpRemote:FireClient(player, state.hp)','local unused = state.hp'),client],
  [server.replace('state.hp -= amount\n hpRemote:FireClient(player, state.hp)','hpRemote:FireClient(player, state.hp)\n state.hp -= amount'),client],
  [server,client.replace(' remember(hp)\nend\nhpRemote.OnClientEvent',' remember(hp)\n draw(hp)\nend\nhpRemote.OnClientEvent')],
  [server,client.replace('hpRemote.OnClientEvent:Connect(receive)','hpRemote.OnClientEvent:Connect(function(hp) remember(hp) end)')]
 ]){
  files.forEach((file,i)=>fs.writeFileSync(path.join(root,file),changed[i]));
  const plan=planComplexGameWork(options);
  assert.equal(plan.status,'BLOCKED',JSON.stringify(plan.unresolved));
  assert.ok(plan.unresolved.some(row=>row.code==='REMOTE_UI_ORIGINAL_EVENT_BINDING_UNPROVEN'));
  for(let i=0;i<2;i++)assert.equal(fs.readFileSync(path.join(root,files[i]),'utf8'),changed[i]);
 }
});


test('anonymous original Roblox OnClientEvent handler forwards existing HP view via canonical source worker',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
 const files=['server/Combat.server.luau','client/Hud.client.luau'];
 const server='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local HpChanged = ReplicatedStorage:WaitForChild("HEALTH_CHANGED")\n'+
  'local function damage(player: any, state: any, amount: number)\n state.hp -= amount\n HpChanged:FireClient(player, state.hp)\nend\n';
 const client='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local HpChanged = ReplicatedStorage:WaitForChild("HEALTH_CHANGED")\n'+
  'local label={Text=""}\nlocal lastHp=0\n'+
  'local function remember(hp: number)\n lastHp = hp\nend\n'+
  'local function draw(hp: number)\n label.Text = tostring(hp)\nend\n'+
  'HpChanged.OnClientEvent:Connect(function(hp: number)\n remember(hp)\nend)\n';
 const sources=[server,client];for(let i=0;i<2;i++)fs.writeFileSync(path.join(root,files[i]),sources[i]);
 const options={sourceRoot:root,responsibleFiles:files,target:'roblox',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'기존 서버 체력 변경을 클라이언트 화면에 반영해'}};
 const plan=planComplexGameWork({...options,baseRevisionSha:revision});
 assert.equal(plan.status,'BOUND',JSON.stringify(plan.unresolved));
 const inline=plan.index.symbols.filter(s=>s.inlineRemoteEvent==='HEALTH_CHANGED');
 assert.equal(inline.length,1);
 assert.equal(inline[0].parameters[0],'hp');
 assert.equal(plan.nodes[0].boundSymbols.length,3);
 const candidate=createVibe59CodeCandidates(options);
 assert.equal(candidate.vibe59CodeKind,'COMPLEX_OWNER_INTENT');
 assert.equal(candidate.edits.length,1);
 assert.equal(candidate.edits[0].path,files[1]);
 assert.match(candidate.edits[0].replace,/remember\(hp\)\s+draw\(hp\)/);
 const docs=new Map(files.map((file,i)=>[file,sources[i]]));
 applyExactEdits(root,candidate.edits,{documents:docs});
 assert.equal(docs.get(files[0]),server);
 if(process.env.VIBE2_LUAU_BINARY){
  const probe=path.join(root,'anonymous-receiver.luau');
  fs.writeFileSync(probe,'local connection=nil\nlocal event={OnClientEvent={Connect=function(self,fn) connection=fn end}}\n'+
   'local game={GetService=function(self,name) return {WaitForChild=function(self,key) return event end} end}\n'+
   docs.get(files[1])+'\nconnection(23)\nassert(lastHp==23 and label.Text=="23")\nconnection(7)\nassert(lastHp==7 and label.Text=="7")\n');
  const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);
 }
 for(let i=0;i<files.length;i++)assert.equal(fs.readFileSync(path.join(root,files[i]),'utf8'),sources[i]);
});

test('ambiguous, nested and unbound anonymous Luau remote handlers fail without edits',t=>{
 const {root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));fs.mkdirSync(path.join(root,'client'));
 const files=['server/Combat.server.luau','client/Hud.client.luau'];
 const server='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local HpChanged = ReplicatedStorage:WaitForChild("HP")\n'+
  'local function damage(player: any, state: any, amount: number)\n state.hp -= amount\n HpChanged:FireClient(player,state.hp)\nend\n';
 const client='local ReplicatedStorage = game:GetService("ReplicatedStorage")\n'+
  'local HpChanged = ReplicatedStorage:WaitForChild("HP")\n'+
  'local label={Text=""}\nlocal lastHp=0\n'+
  'local function remember(hp: number)\n lastHp=hp\nend\n'+
  'local function draw(hp: number)\n label.Text=tostring(hp)\nend\n'+
  'HpChanged.OnClientEvent:Connect(function(hp: number)\n remember(hp)\nend)\n';
 const options={sourceRoot:root,responsibleFiles:files,target:'roblox',baseRevisionSha:revision,
  order:{ownerApproved:true,goal:'기존 서버 체력 변경을 클라이언트 화면에 반영해'}};
 for(const altered of [
  client.replace('HpChanged.OnClientEvent:Connect(function','Other.OnClientEvent:Connect(function'),
  client.replace(' remember(hp)\nend)',' if hp then\n remember(hp)\n end\nend)'),
  client.replace(' remember(hp)\nend)',' remember(hp)\n draw(hp)\nend)'),
  client+'HpChanged.OnClientEvent:Connect(function(hp: number)\n remember(hp)\nend)\n',
  client.replace('function(hp: number)','function(value: number)')
 ]){
  fs.writeFileSync(path.join(root,files[0]),server);
  fs.writeFileSync(path.join(root,files[1]),altered);
  const plan=planComplexGameWork(options);
  assert.equal(plan.status,'BLOCKED',JSON.stringify(plan.unresolved));
  assert.ok(plan.unresolved.some(row=>row.code==='REMOTE_UI_ORIGINAL_EVENT_BINDING_UNPROVEN'));
  assert.equal(fs.readFileSync(path.join(root,files[1]),'utf8'),altered);
 }
});

// [회귀] 같은 실패를 편집/필드 순서만 바꿔 재평가하지 않고 실제 대안으로 진행한다.
test('repair fingerprints deduplicate independent reordered edits while preserving sequential edit semantics',()=>{
 const a={path:'game.js',find:'first();',replace:'first(1);'},b={path:'game.js',find:'last();',replace:'last(1);'};
 const evaluated=[];
 const result=runCodegenCounterexampleRepair({sourceDigest:sourceDigest('original'),
  generate:({attempt})=>({edits:attempt===0?[a,b]:attempt===1?
   [{replace:b.replace,find:b.find,path:b.path},{replace:a.replace,find:a.find,path:a.path}]:
   [{...a,replace:'first(2);'},b]}),
  evaluate:c=>{evaluated.push(c);return evaluated.length===2?{pass:true}:
   {pass:false,reproduced:true,failureSignature:'ordering-regression',responsibleSymbols:['first','last']}}
 });
 assert.equal(result.status,'CANDIDATE_VALIDATED');assert.equal(evaluated.length,2);
 assert.equal(result.attempts[1].attempt,3);
 const seq=[{path:'a.js',find:'x()',replace:'y()'},{path:'a.js',find:'y()',replace:'z()'}];
 const sequential=runCodegenCounterexampleRepair({sourceDigest:sourceDigest('original'),maxAttempts:2,
  generate:({attempt})=>({edits:attempt?[...seq].reverse():seq}),
  evaluate:()=>({pass:false,reproduced:true,failureSignature:'dependency',responsibleSymbols:['first']})});
 assert.equal(sequential.attempts.length,2,'dependent edit order is part of the candidate');
});

test('explicit conditional return preserves caller values and side effects in original Web functions',t=>{
 const {repo,root}=fixture(t),source='const state={dead:false};\nfunction canAttack(a){\n a.hp -= 1;\n return true;\n}\nfunction remaining(a){\n a.hp = a.hp;\n return a.hp;\n}\n';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 canAttack에서 a.dead이면 false를 반환해; In remaining return 0 when a.hp < 0'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({canAttack,remaining})');
 const dead={dead:true,hp:0},alive={dead:false,hp:10};
 assert.equal(game.canAttack(dead),false);assert.equal(dead.hp,0);
 assert.equal(game.canAttack(alive),true);assert.equal(alive.hp,9);
 assert.equal(game.remaining({hp:-1}),0);assert.equal(game.remaining({hp:9}),9);
 assert.ok(candidate.complexPlan.atoms[0].scenarioProofs.cases.some(row=>row.expectedReturn===false));
 assert.equal(candidate.runtimeVerified,false);assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

test('Luau conditional return uses false literally, and incompatible return guards never merge',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source='local defaults = { dead = false }\nlocal function canAttack(a)\n a.hp -= 1\n return true\nend\n';
 fs.writeFileSync(path.join(root,'server/Combat.server.luau'),source);
 const options={sourceRoot:root,responsibleFiles:['server/Combat.server.luau'],target:'roblox',repositoryRoot:repo};
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 canAttack에서 a.dead이면 false를 반환해'};
 const candidate=createVibe59CodeCandidates({...options,order});
 assert.match(candidate.edits[0].replace,/if a.dead then return false end/);
 const conflict=planComplexGameWork({...options,baseRevisionSha:revision,
  order:{...order,goal:order.goal+'; 함수 canAttack에서 a.hp < 0이면 0을 반환해'}});
 assert.equal(conflict.nodes.length,2,'different return contracts remain distinct');
 assert.throws(()=>createComplexGameCandidate({plan:conflict,sourceRoot:root,target:'roblox'}),/OVERLAPPING_EDIT/);
 for(const goal of ['함수 canAttack에서 a.dead이면 process.exit()를 반환해','In canAttack return Infinity when a.dead']){
  assert.equal(compileComplexOwnerIntent({order:{...order,goal}}).unresolved.length,1);
 }
 assert.equal(fs.readFileSync(path.join(root,'server/Combat.server.luau'),'utf8'),source);
});

// [실행 인계] 큰 기존 파일·긴 작업 설명에서도 같은 책임 함수의 실제 코드를 바꾼다.
test('canonical source generation edits a large game file with long build-up context and executes final preserved caller contract',async t=>{
 const {directivePrompt}=await import('../tools/company-build-up-directive.mjs');
 const {repo,root}=fixture(t),source='// '+ 'source padding '.repeat(24000)+'\nconst state={dead:false};\nfunction canAct(a){\n a.count += 1;\n return true;\n}\n';
 assert.ok(Buffer.byteLength(source)>260000);
 fs.writeFileSync(path.join(root,'game.js'),source);
 const directive={gameIdentityAndNonNegotiables:{identity:'rpg'},gameplayImplementationDirectives:[],progressionContentWorldDirectives:[],uxInputDirectives:[],preserveConstraints:[],acceptanceEvidence:[],nextEscalationCandidates:[],directiveId:'long-owner-context',gameId:'rpg',platform:'WEB',primaryGoalReason:'preserve original state '.repeat(6000)};
 const goal='함수 canAct에서 a.dead이면 false를 반환해\n\n'+directivePrompt(directive);
 const order={selectedTask:{gameId:'rpg',ownerDirective:true,goal,buildUpDirective:directive},baseRevisionSha:revision};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';canAct');
 const dead={dead:true,count:0},alive={dead:false,count:0};
 assert.equal(game(dead),false);assert.equal(dead.count,0);assert.equal(game(alive),true);assert.equal(alive.count,1);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
 assert.equal(candidate.modelUsed,false);assert.equal(candidate.runtimeVerified,false);
 fs.writeFileSync(path.join(root,'game.js'),'// '+'x'.repeat(2*1024*1024));
 assert.throws(()=>buildGameSourceIndex({sourceRoot:root,responsibleFiles:['game.js']}),/SOURCE_SIZE/);
});

// [회귀] 원본 함수 하나의 중단·값 제한·기존 호출 연결을 하나의 실제 소스 변경으로 합친다.
test('same owner guard clamp and UI call synthesize one canonical executable source edit',t=>{
 const {repo,root}=fixture(t);
 const source='const state={dead:false,hp:10,views:0};\nfunction refresh(a){a.views+=1;}\nfunction trace(a){a.traces+=1;}\nfunction update(a,nextHp){\n a.hp = nextHp;\n trace(a);\n return true;\n}';
 const file=path.join(root,'game.js');fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 update에서 a.dead이면 false를 반환해; 함수 update에서 a.hp를 0에서 100까지 제한해; 함수 update에서 trace 호출 뒤 refresh를 호출해'};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const candidate=createVibe59CodeCandidates(options);
 assert.equal(candidate.edits.length,1);assert.equal(candidate.complexPlan.atomCount,3);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({update})');
 for(const [input,expected] of [[-5,0],[0,0],[50,50],[100,100],[105,100]]){
  const actor={dead:false,hp:10,views:0,traces:0};
  assert.equal(game.update(actor,input),true);assert.equal(actor.hp,expected);
  assert.equal(actor.traces,1);assert.equal(actor.views,1);
 }
 const dead={dead:true,hp:7,views:0,traces:0};assert.equal(game.update(dead,50),false);
 assert.deepEqual(dead,{dead:true,hp:7,views:0,traces:0});
 assert.equal(candidate.runtimeVerified,false);assert.equal(candidate.modelUsed,false);
 assert.equal(fs.readFileSync(file,'utf8'),source);
 // 정식 물리 적용 경로에서도 같은 수정안 한 개를 그대로 사용한다.
 const git=(...args)=>{const result=spawnSync('git',args,{cwd:repo,encoding:'utf8',timeout:15000});assert.equal(result.status,0,result.stderr)};
 git('init','-q');git('config','user.email','vibe2-tests@example.invalid');git('config','user.name','Vibe2 Test');
 git('add','.');git('commit','-qm','original game');git('switch','-q','-c','vibe2/candidate/composed-source');
 const applied=applyVibe2CandidateToSource({cwd:repo,sourceRoot:root,candidateRoot:path.join(repo,'.vibe2/candidates/composed-source'),candidate});
 assert.deepEqual(applied.changedFiles,['game.js']);assert.equal(fs.readFileSync(file,'utf8'),docs.get('game.js'));
});

test('same insertion point preserves approved condition and guard order without accepting conflicting contracts',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const state={dead:false,ready:false,active:false};\nfunction act(a){\n a.active = true;\n return true;\n}';
 fs.writeFileSync(file,source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 for(const [goal,expected] of [
  ['함수 act에서 a.dead이면 false를 반환해; 함수 act에서 a.ready이면 a.active를 false로 설정해',true],
  ['함수 act에서 a.ready이면 a.active를 false로 설정해; 함수 act에서 a.dead이면 false를 반환해',false]
 ]){
  const candidate=createVibe59CodeCandidates({...options,order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal}});
  assert.equal(candidate.edits.length,1);
  const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
  const game=vm.runInNewContext(docs.get('game.js')+';({act})'),actor={dead:true,ready:true,active:true};
  assert.equal(game.act(actor),false);assert.equal(actor.active,expected);
 }
 assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('same owner Luau source composes existing clamp and guard without changing server authority',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source='local defaults = { dead = false, hp = 10 }\nlocal function update(a,nextHp)\n a.hp = nextHp\n return true\nend\n';
 fs.writeFileSync(path.join(root,'server/Game.server.luau'),source);
 const candidate=createVibe59CodeCandidates({sourceRoot:root,responsibleFiles:['server/Game.server.luau'],target:'roblox',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 update에서 a.dead이면 false를 반환해; 함수 update에서 a.hp를 0에서 100까지 제한해'}});
 assert.equal(candidate.edits.length,1);assert.match(candidate.edits[0].replace,/if a\.dead then return false end/);
 assert.match(candidate.edits[0].replace,/math\.clamp\(nextHp, 0, 100\)/);
 assert.equal(candidate.modelUsed,false);assert.equal(candidate.runtimeVerified,false);
});

// [회귀] 중간의 상태 변경 전후 조건은 같은 반환값이어도 앞쪽 OR 조건으로 이동하지 않는다.
test('same owner guard composition never moves a predicate before an intervening state change',t=>{
 const {repo,root}=fixture(t),source='const defaults={dead:false,ready:false,active:false};\nfunction act(a){\n a.active = true;\n return true;\n}';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 act에서 a.dead이면 false를 반환해; 함수 act에서 a.ready이면 a.active를 false로 설정해; 함수 act에서 a.active이면 false를 반환해'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 assert.equal(candidate.complexPlan.atomCount,3);assert.equal(candidate.edits.length,1);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({act})');
 const changed={dead:false,ready:true,active:true};assert.equal(game.act(changed),true);assert.equal(changed.active,true);
 const unchanged={dead:false,ready:false,active:true};assert.equal(game.act(unchanged),false);
 const dead={dead:true,ready:true,active:true};assert.equal(game.act(dead),false);assert.equal(dead.active,true);
 assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

// [회귀] 겹친 호출 연결로 같은 저장·화면 함수를 두 번 실행하지 않는다.
test('same owner composition rejects duplicate call effects while retaining distinct ordered calls',t=>{
 const {repo,root}=fixture(t),source='const state={count:0};\nfunction trace(a){a.count+=1;}\nfunction refresh(a){a.count+=10;}\nfunction render(a){a.count+=100;}\nfunction act(a){\n trace(a);\n}';
 fs.writeFileSync(path.join(root,'game.js'),source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 act에서 trace 호출 뒤 refresh를 호출해; 함수 act에서 trace 호출 뒤 refresh 호출하고 render를 호출해'};
 assert.throws(()=>createVibe59CodeCandidates({...options,order}),/OVERLAPPING_EDIT:DUPLICATE_CALL/);
 const candidate=createVibe59CodeCandidates({...options,order:{...order,
  goal:'함수 act에서 trace 호출 뒤 refresh를 호출해; 함수 act에서 trace 호출 뒤 render를 호출해'}});
 assert.equal(candidate.edits.length,1);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({act})'),actor={count:0};game.act(actor);
 assert.equal(actor.count,111);assert.equal(fs.readFileSync(path.join(root,'game.js'),'utf8'),source);
});

// [전체 인계] 마지막 승인 단계까지 생성하고 마지막 단계가 실패하면 부분 후보를 반환하지 않는다.
test('canonical complex source generation completes all forty-eight steps and rejects an invalid final step atomically',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const defaults={dead:false};\n'+Array.from({length:48},(_,i)=>'function f'+i+'(a){a.hp -= 1;}').join('\n');
 fs.writeFileSync(file,source);
 const clauses=Array.from({length:48},(_,i)=>'함수 f'+i+'에서 a.dead이면 중단해');
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:clauses.join('; ')};
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const candidate=createVibe59CodeCandidates({...options,order});
 assert.equal(candidate.complexPlan.atomCount,48);assert.equal(candidate.complexPlan.requirementCount,48);
 assert.equal(candidate.complexPlan.deferredWaves.length,0);assert.equal(candidate.edits.length,48);
 assert.equal(candidate.vibe59OfflineAudit.editCount,48);
 assert.equal(candidate.vibe59OfflineAudit.status,'STATIC_ONLY_QA_RUNTIME_REQUIRED');
 assert.equal(candidate.vibe59OfflineAudit.runtimeVerified,false);
 assert.equal(candidate.vibe59OfflineAudit.sourceEvidence[0].sha256,sourceDigest(source));
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const functions=vm.runInNewContext(docs.get('game.js')+';['+Array.from({length:48},(_,i)=>'f'+i).join(',')+']');
 const alive={dead:false,hp:100},dead={dead:true,hp:100};
 for(const fn of functions){fn(alive);fn(dead)}
 assert.equal(alive.hp,52);assert.equal(dead.hp,100);
 const invalid=[...clauses];invalid[47]='함수 f47에서 a.hp를 0에서 100까지 제한해';
 assert.throws(()=>createVibe59CodeCandidates({...options,order:{...order,goal:invalid.join('; ')}}),/ASSIGNMENT_ANCHOR/);
 assert.throws(()=>createVibe59CodeCandidates({...options,order:{...order,goal:order.goal+'; 함수 missing에서 a.dead이면 중단해'}}),/REQUIREMENT_BUDGET/);
 assert.equal(fs.readFileSync(file,'utf8'),source);
 assert.equal(candidate.runtimeVerified,false);assert.equal(candidate.sourceWrite,false);
});


// [빌드업] 이미 존재하는 점수 누적 연산을 직접 강화한다. 별도 상태 쓰기나 우회 함수를 만들지 않는다.
test('model-free owner counter build-up changes existing numeric progression with original gameplay preserved',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const defaults={dead:false,coins:0};\nfunction collect(a){\n a.coins += 1;\n return true;\n}';
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 collect에서 a.dead이면 false를 반환해; 함수 collect에서 a.coins를 3 증가시켜'};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const candidate=createVibe59CodeCandidates(options);
 assert.equal(candidate.edits.length,1);assert.equal(candidate.complexPlan.atomCount,2);
 assert.equal(candidate.complexPlan.atoms.find(a=>a.operation==='adjust-existing-counter').scenarioProofs.pass,true);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const collect=vm.runInNewContext(docs.get('game.js')+';collect');
 const alive={dead:false,coins:4},dead={dead:true,coins:4};
 assert.equal(collect(alive),true);assert.equal(alive.coins,8);
 assert.equal(collect(dead),false);assert.equal(dead.coins,4);
 assert.match(docs.get('game.js'),/a\.coins \+= 4;/);
 assert.equal(candidate.runtimeVerified,false);assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('model-free counter adjustment supports a decrease but rejects missing or ambiguous numeric owners',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const source='const defaults={coins:0};\nfunction collect(a){\n a.coins += 1;\n}';
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'In collect decrease a.coins by 2'};
 const candidate=createVibe59CodeCandidates({...options,order});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 assert.match(docs.get('game.js'),/a\.coins -= 1;/);
 const collect=vm.runInNewContext(docs.get('game.js')+';collect'),actor={coins:10};
 collect(actor);assert.equal(actor.coins,9);
 for(const goal of ['함수 collect에서 a.coins를 0 증가시켜','함수 collect에서 a.coins를 1001 증가시켜']){
  assert.equal(compileComplexOwnerIntent({order:{...order,goal}}).unresolved[0].code,'AMBIGUOUS_EXPRESSION');
 }
 fs.writeFileSync(file,'const defaults={coins:0};\nfunction collect(a){\n a.coins += 1;\n a.coins += 2;\n}');
 assert.throws(()=>createVibe59CodeCandidates({...options,order}),/COUNTER_ANCHOR/);
 fs.writeFileSync(file,'const defaults={coins:0};\nfunction collect(a,next){\n a.coins = next;\n}');
 assert.throws(()=>createVibe59CodeCandidates({...options,order}),/COUNTER_ANCHOR/);
 assert.equal(candidate.runtimeVerified,false);
});

test('model-free Luau counter growth rewrites the responsible integer delta only',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source='local defaults = { coins = 0 }\nlocal function collect(a)\n a.coins -= 2\n return true\nend\n';
 fs.writeFileSync(path.join(root,'server/Collect.server.luau'),source);
 const candidate=createVibe59CodeCandidates({sourceRoot:root,responsibleFiles:['server/Collect.server.luau'],target:'roblox',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 collect에서 a.coins를 3 증가시켜'}});
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/a\.coins \+= 1/);
 assert.equal(candidate.modelUsed,false);assert.equal(candidate.runtimeVerified,false);
});


// [빌드업] 기존 게임 행동에 점수 진행을 실제로 추가하고 원본 호출·중단 순서를 보존한다.
test('model-free buildup adds new progress after an existing action without changing save structure',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source=[
  'const defaults={coins:0,dead:false,views:0};',
  'function trace(a){a.views+=1;}',
  'function collect(a){',
  ' trace(a);',
  ' return true;',
  '}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 collect에서 a.dead이면 false를 반환해; 함수 collect에서 trace 호출 뒤 a.coins를 2 증가시켜'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 assert.equal(candidate.complexPlan.atomCount,2);
 assert.equal(candidate.edits.length,1);
 assert.ok(candidate.complexPlan.atoms.some(x=>x.operation==='counter-after-existing-call'));
 const docs=new Map([['game.js',source]]);
 applyExactEdits(root,candidate.edits,{documents:docs});
 const collect=vm.runInNewContext(docs.get('game.js')+';collect');
 const alive={dead:false,coins:1,views:0},dead={dead:true,coins:1,views:0};
 assert.equal(collect(alive),true);assert.equal(alive.coins,3);assert.equal(alive.views,1);
 assert.equal(collect(dead),false);assert.equal(dead.coins,1);assert.equal(dead.views,0);
 assert.match(docs.get('game.js'),/trace\(a\);\s*a\.coins \+= 2;/);
 assert.equal(fs.readFileSync(file,'utf8'),source);
 assert.equal(candidate.runtimeVerified,false);
});

test('model-free new progress rejects ambiguous action or duplicate field reward',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const original=[
  'const defaults={coins:0};',
  'function trace(a){a.views+=1;}',
  'function collect(a){trace(a);}'
 ].join('\n');
 fs.writeFileSync(file,original);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'In collect after trace increase a.coins by 3'};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const valid=createVibe59CodeCandidates(options);
 assert.equal(valid.complexPlan.atomCount,1);
 assert.match(valid.edits[0].replace,/a\.coins \+= 3;/);
 assert.equal(valid.modelUsed,false);
 fs.writeFileSync(file,original.replace('trace(a);}', 'trace(a);a.coins+=1;}'));
 assert.throws(()=>createVibe59CodeCandidates(options),/COUNTER_EXISTING_FIELD_OR_UNIQUE_WRITE_UNPROVEN/);
 fs.writeFileSync(file,original.replace('trace(a);}', 'other(a);}') );
 assert.throws(()=>createVibe59CodeCandidates(options),/COUNTER_EVENT_CALL_UNPROVEN/);
 fs.writeFileSync(file,original.replace('coins:0','coins:false'));
 assert.throws(()=>createVibe59CodeCandidates(options),/COUNTER_EXISTING_FIELD_OR_UNIQUE_WRITE_UNPROVEN/);
 assert.equal(valid.runtimeVerified,false);
});

test('model-free Luau buildup inserts a numeric gameplay effect after a verified native call',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source=[
  'local defaults = { coins = 0, dead = false }',
  'local function trace(a)',
  ' a.views += 1',
  'end',
  'local function collect(a)',
  ' trace(a)',
  ' return true',
  'end',
  ''
 ].join('\n');
 fs.writeFileSync(path.join(root,'server/Game.server.luau'),source);
 const candidate=createVibe59CodeCandidates({sourceRoot:root,
  responsibleFiles:['server/Game.server.luau'],target:'roblox',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
   goal:'함수 collect에서 trace 호출 뒤 a.coins를 3 증가시켜'}});
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/trace\(a\)\s*a\.coins \+= 3/);
 assert.equal(candidate.modelUsed,false);assert.equal(candidate.runtimeVerified,false);
});


// [빌드업] 기존 행동으로 실제 진행도를 올리고 문턱 도달 시 기존 기능을 한 번 해금한다.
test('model-free action buildup composes progress and threshold unlock after an existing event',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source=[
  'const defaults={progress:0,unlocked:false,dead:false,views:0};',
  'function trace(a){a.views+=1;}',
  'function collect(a){',
  ' trace(a);',
  ' return true;',
  '}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 collect에서 a.dead이면 false를 반환해; 함수 collect에서 trace 호출 뒤 a.progress를 1 증가시켜; 함수 collect에서 trace 호출 뒤 a.progress >= 2이면 a.unlocked를 true로 설정해'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 assert.equal(candidate.complexPlan.atomCount,3);
 assert.equal(candidate.edits.length,1);
 assert.ok(candidate.complexPlan.atoms.some(atom=>atom.operation==='unlock-after-existing-call'));
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const collect=vm.runInNewContext(docs.get('game.js')+';collect');
 const alive={progress:0,unlocked:false,dead:false,views:0};
 assert.equal(collect(alive),true);assert.equal(alive.progress,1);assert.equal(alive.unlocked,false);
 assert.equal(collect(alive),true);assert.equal(alive.progress,2);assert.equal(alive.unlocked,true);
 assert.equal(collect(alive),true);assert.equal(alive.progress,3);assert.equal(alive.unlocked,true);
 assert.equal(alive.views,3);
 const dead={progress:1,unlocked:false,dead:true,views:0};
 assert.equal(collect(dead),false);assert.equal(dead.progress,1);
 assert.equal(dead.unlocked,false);assert.equal(dead.views,0);
 assert.match(docs.get('game.js'),/a\.progress \+= 1;[\s\S]*![(]a\.unlocked[)]/);
 assert.equal(fs.readFileSync(file,'utf8'),source);
 assert.equal(candidate.runtimeVerified,false);
});

test('model-free threshold unlock rejects invented or already-mutated game state',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const original='const defaults={progress:0,unlocked:false};\nfunction trace(a){a.views+=1;}\nfunction collect(a){trace(a);return true;}';
 fs.writeFileSync(file,original);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'In collect after trace call when a.progress >= 2 set a.unlocked to true'};
 const candidate=createVibe59CodeCandidates({...options,order});
 assert.equal(candidate.complexPlan.atomCount,1);
 assert.match(candidate.edits[0].replace,/a\.unlocked = true;/);
 assert.equal(candidate.runtimeVerified,false);
 for(const altered of [
  original.replace('unlocked:false','unlocked:0'),
  original.replace('progress:0','progress:false'),
  original.replace('trace(a);return true','trace(a);a.unlocked=true;return true')
 ]){
  fs.writeFileSync(file,altered);
  assert.throws(()=>createVibe59CodeCandidates({...options,order}),/UNLOCK_EXISTING_THRESHOLD_OR_FLAG_UNPROVEN/);
 }
 fs.writeFileSync(file,original);
 for(const bad of [
  '함수 collect에서 trace 호출 뒤 a.progress >= 0이면 a.unlocked를 true로 설정해',
  '함수 collect에서 trace 호출 뒤 a.progress < 2이면 a.unlocked를 true로 설정해',
  '함수 collect에서 trace 호출 뒤 a.progress >= 2이면 a.progress를 true로 설정해'
 ]){
  assert.throws(()=>createVibe59CodeCandidates({...options,order:{...order,goal:bad}}),/UNLOCK_EXISTING_THRESHOLD_OR_FLAG_UNPROVEN/);
 }
 assert.equal(fs.readFileSync(file,'utf8'),original);
});

test('model-free Luau action threshold unlock only changes existing server boolean',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source='local defaults = { progress = 0, unlocked = false }\nlocal function trace(a)\n a.views += 1\nend\nlocal function collect(a)\n trace(a)\n return true\nend\n';
 fs.writeFileSync(path.join(root,'server/Game.server.luau'),source);
 const candidate=createVibe59CodeCandidates({sourceRoot:root,
  responsibleFiles:['server/Game.server.luau'],target:'roblox',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
   goal:'함수 collect에서 trace 호출 뒤 a.progress >= 3이면 a.unlocked를 true로 설정해'}});
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/not \(a\.unlocked\) and \(\(?a\.progress >= 3\)\)?/);
 assert.match(candidate.edits[0].replace,/a\.unlocked = true/,'existing boolean is set only after threshold');
 assert.equal(candidate.runtimeVerified,false);assert.equal(candidate.modelUsed,false);
});


// [빌드업] 실제 퀘스트 진행도와 완료 보상을 원본 이벤트 한 번에 연결한다.
test('model-free quest buildup completes a threshold goal and pays the existing reward exactly once',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source=[
  'const defaults={progress:0,questDone:false,coins:0,dead:false,views:0};',
  'function trace(a){a.views+=1;}',
  'function collect(a){',
  ' trace(a);',
  ' return true;',
  '}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 collect에서 a.dead이면 false를 반환해; 함수 collect에서 trace 호출 뒤 a.progress를 1 증가시켜; 함수 collect에서 trace 호출 뒤 a.progress >= 2이면 a.questDone을 true로 하고 a.coins를 5 증가시켜'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 assert.equal(candidate.edits.length,1);assert.equal(candidate.complexPlan.atomCount,3);
 const quest=candidate.complexPlan.atoms.find(atom=>atom.operation==='quest-reward-after-existing-call');
 assert.deepEqual(quest.outputSymbols,['a.questDone','a.coins']);
 assert.equal(quest.scenarioProofs.pass,true);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const collect=vm.runInNewContext(docs.get('game.js')+';collect');
 const alive={progress:0,questDone:false,coins:10,dead:false,views:0};
 const expected=[[1,false,10],[2,true,15],[3,true,15],[4,true,15]];
 for(const [progress,questDone,coins] of expected){
  assert.equal(collect(alive),true);
  assert.equal(alive.progress,progress);assert.equal(alive.questDone,questDone);assert.equal(alive.coins,coins);
 }
 assert.equal(alive.views,4);
 const dead={progress:1,questDone:false,coins:0,dead:true,views:0};
 assert.equal(collect(dead),false);assert.deepEqual(dead,{progress:1,questDone:false,coins:0,dead:true,views:0});
 assert.equal(fs.readFileSync(file,'utf8'),source);assert.equal(candidate.runtimeVerified,false);
});

test('model-free quest reward requires previously defined threshold flag and reward fields',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const defaults={progress:0,questDone:false,coins:0};\nfunction trace(a){a.views+=1;}\nfunction collect(a){trace(a);return true;}';
 fs.writeFileSync(file,source);
 const options={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'In collect after trace call when a.progress >= 3 complete a.questDone and reward a.coins by 7'};
 const valid=createVibe59CodeCandidates({...options,order});
 assert.equal(valid.complexPlan.atomCount,1);assert.match(valid.edits[0].replace,/a\.coins \+= 7; a\.questDone = true;/);
 for(const invalid of [
  source.replace('questDone:false','questDone:0'),
  source.replace('coins:0','coins:false'),
  source.replace('progress:0','progress:false'),
  source.replace('trace(a);return','trace(a);a.coins+=1;return')
 ]){
  fs.writeFileSync(file,invalid);
  assert.throws(()=>createVibe59CodeCandidates({...options,order}),/QUEST_REWARD_EXISTING_CONTRACT_UNPROVEN/);
 }
 fs.writeFileSync(file,source);
 for(const goal of [
  '함수 collect에서 trace 호출 뒤 a.progress >= 0이면 a.questDone을 true로 하고 a.coins를 7 증가시켜',
  '함수 collect에서 trace 호출 뒤 a.progress < 2이면 a.questDone을 true로 하고 a.coins를 7 증가시켜',
  '함수 collect에서 trace 호출 뒤 a.progress >= 2이면 a.questDone을 true로 하고 a.progress를 7 증가시켜'
 ]){
  assert.throws(()=>createVibe59CodeCandidates({...options,order:{...order,goal}}),/QUEST_REWARD_EXISTING_CONTRACT_UNPROVEN/);
 }
 assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('model-free quest reward compiles to original Roblox server Luau without changing save schema',t=>{
 const {repo,root}=fixture(t,'roblox');fs.mkdirSync(path.join(root,'server'));
 const source=[
  'local defaults = { progress = 0, questDone = false, coins = 0 }',
  'local function trace(a)',
  ' a.views += 1',
  'end',
  'local function collect(a)',
  ' trace(a)',
  ' return true',
  'end',''
 ].join('\n');
 fs.writeFileSync(path.join(root,'server/Game.server.luau'),source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 collect에서 trace 호출 뒤 a.progress >= 2이면 a.questDone을 true로 하고 a.coins를 5 증가시켜'};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['server/Game.server.luau'],target:'roblox',repositoryRoot:repo});
 assert.equal(candidate.edits.length,1);
 assert.match(candidate.edits[0].replace,/a\.coins \+= 5; a\.questDone = true end/);
 assert.equal(candidate.runtimeVerified,false);assert.equal(candidate.modelUsed,false);
});


// [실제 게임 볼륨] 여섯 콘텐츠 카테고리를 단일 기존 게임 수정으로 생성하고 실제 그리기·선택을 실행한다.
test('one-shot volume pack draws facilities, RPG maps, backgrounds, sprites, actions and motions in the existing Web loop',t=>{
 const {repo,root}=fixture(t),filename='game.js',file=path.join(root,filename);
 const source=[
  'const canvas=document.querySelector("canvas");',
  'const ctx=canvas.getContext("2d");',
  'let originalClicks=0;',
  'function render(ctx){ctx.fillRect(0,0,1,1);}',
  'function handleClick(x,y){originalClicks++;}',
  'function update(dt){return dt;}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const request={facilities:['관람차','회전목마','롤러코스터'],
  maps:['숲','사막','설원'],backgrounds:['낮','밤'],
  sprites:['나무','구름'],actions:['점프','대시'],motions:['걷기','회전']};
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:request};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:[filename],
  target:'web',repositoryRoot:repo});
 assert.equal(candidate.vibe59CodeKind,'ONE_SHOT_GAME_VOLUME');
 assert.equal(candidate.edits.length,3);
 assert.deepEqual(candidate.volumePack.contentCounts,{facilities:3,maps:3,backgrounds:2,sprites:2,actions:2,motions:2});
 assert.equal(candidate.newFiles.length,0);assert.equal(candidate.replaceFiles.length,0);
 assert.equal(candidate.modelUsed,false);assert.equal(candidate.runtimeVerified,false);
 const docs=new Map([[filename,source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const generated=docs.get(filename),runtimeName=/const (__vibeVolume_[a-f0-9]+) = /.exec(generated)?.[1];
 assert.ok(runtimeName);assert.doesNotThrow(()=>new vm.Script(generated));
 const displayed=[],canvas={width:1000,height:800};
 const ctx={canvas,save(){},restore(){},translate(){},scale(){},rotate(){},beginPath(){},arc(){},
  fill(){},stroke(){},moveTo(){},lineTo(){},fillRect(){},
  fillText(s){displayed.push(s);}};
 canvas.getContext=()=>ctx;
 const app=vm.runInNewContext(generated+';({render,handleClick,update,view:()=>'+runtimeName+',previous:()=>originalClicks})',
  {document:{querySelector:()=>canvas},Date,Math,Number});
 app.render(ctx);
 for(const name of ['관람차','회전목마','롤러코스터','숲','사막','설원','나무','구름','점프','대시'])
  assert.ok(displayed.some(text=>text.includes(name)),name);
 const click=(x,y)=>app.handleClick(560+x*420/440,32+y*720/600);
 click(200,244);click(250,347);click(154,516);click(50,570);click(310,65);
 assert.equal(app.view().mapIndex,1);
 assert.equal(app.view().selectedFacility,2);
 assert.equal(app.view().actionIndex,1);
 assert.equal(app.view().motionIndex,1);
 assert.equal(app.view().backgroundIndex,1);
 assert.equal(app.previous(),0,'game input is not also triggered behind the volume panel');
 const before=app.view().time;app.update(0.03);assert.ok(app.view().time>before);
 app.handleClick(15,15);assert.equal(app.previous(),1,'existing outside click gameplay preserved');
 displayed.length=0;app.render(ctx);assert.ok(displayed.some(text=>text.includes('RPG 지역: 사막')));
 // Mobile viewport: fully readable panel can be closed; original game input remains usable.
 canvas.width=390;canvas.height=700;displayed.length=0;app.render(ctx);
 assert.ok(displayed.some(text=>text.includes('GAME WORLD+')));
 app.handleClick(350,20);displayed.length=0;app.render(ctx);
 assert.ok(displayed.includes('WORLD+'));
 assert.ok(!displayed.some(text=>text.includes('GAME WORLD+')));
 app.handleClick(5,5);assert.equal(app.previous(),2,'closed mobile volume yields back to game controls');
 app.handleClick(350,20);displayed.length=0;app.render(ctx);
 assert.ok(displayed.some(text=>text.includes('GAME WORLD+')));
 assert.equal(fs.readFileSync(file,'utf8'),source,'candidate generation must not edit real files');
 assert.doesNotMatch(generated,/localStorage|setItem|DataStore/);
});

test('one-shot volume pack also accepts a single Korean six-system owner directive',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const canvas=document.querySelector("canvas");\nconst ctx=canvas.getContext("2d");\nfunction render(ctx){ctx.fillRect(0,0,1,1);}\nfunction handleClick(x,y){}\n';
 fs.writeFileSync(file,source);
 const goal='게임볼륨 추가: 시설 관람차, 회전목마; 지역 숲, 사막; 배경 낮, 밤; 그래픽 나무, 구름; 액션 점프, 대시; 모션 걷기, 회전';
 const candidate=createVibe59OneShotVolumeCandidate({sourceRoot:root,responsibleFiles:['game.js'],
  target:'web',repositoryRoot:repo,order:{gameId:'rpg',ownerApproved:true,goal,baseRevisionSha:revision}});
 assert.equal(candidate.vibe59CodeKind,'ONE_SHOT_GAME_VOLUME');
 assert.equal(candidate.edits.length,2);
 assert.deepEqual(candidate.volumePack.contentCounts,{facilities:2,maps:2,backgrounds:2,sprites:2,actions:2,motions:2});
 assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('one-shot volume pack rejects missing canvas ownership, unsafe names and Roblox fake renderer',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='function render(ctx){ctx.fillRect(0,0,1,1);}\nfunction handleClick(x,y){}\n';
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  vibe59VolumeRequest:{facilities:['관람차'],maps:['숲'],actions:['점프']}};
 const args={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 assert.throws(()=>createVibe59OneShotVolumeCandidate(args),/VIBE59_VOLUME_CANVAS_BINDING/);
 assert.throws(()=>createVibe59OneShotVolumeCandidate({...args,order:{...order,
  vibe59VolumeRequest:{facilities:['<script>'],maps:['숲']}}}),/VIBE59_VOLUME_UNSAFE_OR_DUPLICATE_NAME/);
 assert.throws(()=>createVibe59OneShotVolumeCandidate({...args,target:'roblox'}),/VIBE59_VOLUME_WEB_CANVAS_ONLY/);
 assert.equal(fs.readFileSync(file,'utf8'),source);
});


// [빌드업 UI 5종] 실제 렌더/클릭/키보드 원본 함수에 상태·시설·지도·목표·편의기능을 연결한다.
test('one-shot Web volume UI has working status, facility info, minimap, objectives and keyboard convenience',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source=[
  'const canvas=document.querySelector("canvas");',
  'const ctx=canvas.getContext("2d");',
  'let originalClicks=0,originalKeys=[];',
  'function render(ctx){ctx.fillRect(0,0,1,1);}',
  'function handleClick(x,y){originalClicks++;}',
  'function handleKeydown(event){originalKeys.push(event.key);}',
  'function update(dt){return dt;}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  vibe59VolumeRequest:{facilities:['관람차','회전목마'],maps:['숲','사막'],backgrounds:['낮','밤'],
   sprites:['나무'],actions:['점프','대시'],motions:['걷기','춤']}};
 const candidate=createVibe59CodeCandidates({order,sourceRoot:root,responsibleFiles:['game.js'],
  target:'web',repositoryRoot:repo});
 assert.equal(candidate.vibe59CodeKind,'ONE_SHOT_GAME_VOLUME');
 assert.equal(candidate.edits.length,4);
 assert.deepEqual(candidate.volumePack.uiPages,['월드','상태','시설','지도','목표','가방','장비','제작','퀘스트','상점']);
 assert.equal(candidate.volumePack.saveSchemaChanged,false);
 assert.equal(candidate.runtimeVerified,false);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const code=docs.get('game.js'),symbol=/const (__vibeVolume_[a-f0-9]+) = /.exec(code)?.[1];
 assert.ok(symbol);assert.doesNotThrow(()=>new vm.Script(code));
 const labels=[],canvas={width:1000,height:800};
 const ctx={canvas,save(){},restore(){},translate(){},scale(){},rotate(){},
  beginPath(){},arc(){},fill(){},stroke(){},moveTo(){},lineTo(){},fillRect(){},
  fillText(text){labels.push(text);}};
 canvas.getContext=()=>ctx;
 const app=vm.runInNewContext(code+';({render,handleClick,handleKeydown,update,view:()=>'+symbol+
  ',originalClicks:()=>originalClicks,originalKeys:()=>originalKeys})',
  {document:{querySelector:()=>canvas},Date,Math,Number});
 const click=(x,y)=>app.handleClick(560+x*420/440,32+y*720/600);
 const switchTab=n=>click(205+n*46+18,20);
 const screen=()=>{labels.length=0;app.render(ctx);return labels.join('|');};
 assert.match(screen(),/RPG 지역: 숲/);
 switchTab(1);assert.equal(app.view().tab,'상태');
 assert.match(screen(),/플레이 상태창/);
 assert.match(screen(),/움직임 줄이기: 꺼짐/);
 click(60,463);assert.equal(app.view().reduceMotion,true);
 assert.match(screen(),/움직임 줄이기: 켜짐/);
 switchTab(2);assert.match(screen(),/놀이 시설 정보창/);
 click(272,142);assert.equal(app.view().selectedFacility,1);
 assert.equal(app.view().rides,0,'selecting a ride does not count as riding');
 click(80,540);assert.equal(app.view().rides,1);assert.equal(app.view().rideCounts[1],1);
 assert.match(screen(),/이용 1회/);
 switchTab(3);assert.match(screen(),/RPG 탐험 미니맵/);
 click(265,156);assert.equal(app.view().mapIndex,1);
 assert.equal(app.view().visitedMaps[1],true);
 assert.match(screen(),/탐험한 지역: 2 \/ 2/);
 switchTab(0);click(153,519);click(153,519);
 assert.equal(app.view().actionsDone,2);
 switchTab(4);assert.match(screen(),/플레이 목표 \/ 진행도/);
 assert.match(screen(),/이 콘텐츠 묶음의 목표 3 \/ 3 완료/);
 click(70,270);assert.equal(app.view().tab,'시설','clicking a goal takes user to its action');
 app.handleKeydown({key:'1'});assert.equal(app.originalKeys().at(-1),'1',
  'ordinary game keyboard shortcuts remain usable');
 app.handleKeydown({key:'3',altKey:true});assert.equal(app.view().tab,'시설');
 app.handleKeydown({key:'5',altKey:true});assert.equal(app.view().tab,'목표');
 const keysBefore=app.originalKeys().length;
 app.handleKeydown({key:'m',altKey:true});assert.equal(app.view().reduceMotion,false);
 app.handleKeydown({key:'v',altKey:true});assert.equal(app.view().open,false);
 app.handleKeydown({key:'v',altKey:true});assert.equal(app.view().open,true);
 assert.equal(app.originalKeys().length,keysBefore,'Alt shortcuts do not double-trigger game keyboard');
 assert.equal(app.originalClicks(),0);
 app.handleClick(12,12);assert.equal(app.originalClicks(),1,'outside game area is not stolen');
 assert.equal(fs.readFileSync(file,'utf8'),source);
 assert.doesNotMatch(code,/localStorage|sessionStorage|setItem|DataStore/);
});

test('one-shot UI uses large touch menu on mobile and preserves gameplay outside panel',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const canvas=document.querySelector("canvas");\nconst ctx=canvas.getContext("2d");\nlet clicks=0;\nfunction render(ctx){ctx.fillRect(0,0,1,1);}\nfunction handleClick(x,y){clicks++;}\n';
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:{
  facilities:['관람차'],maps:['숲','사막'],actions:['점프']}};
 const cand=createVibe59OneShotVolumeCandidate({order,sourceRoot:root,responsibleFiles:['game.js'],
  target:'web',repositoryRoot:repo});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,cand.edits,{documents:docs});
 const body=docs.get('game.js'),variable=/const (__vibeVolume_[a-f0-9]+) = /.exec(body)?.[1];
 const labels=[],canvas={width:390,height:700};
 const ctx={canvas,save(){},restore(){},translate(){},scale(){},rotate(){},
  beginPath(){},arc(){},fill(){},stroke(){},moveTo(){},lineTo(){},fillRect(){},
  fillText(text){labels.push(text);}};
 canvas.getContext=()=>ctx;
 const app=vm.runInNewContext(body+';({render,handleClick,view:()=>'+variable+',clicks:()=>clicks})',
  {document:{querySelector:()=>canvas},Date,Math,Number});
 const touch=(x,y)=>app.handleClick(390*.05+x*(390*.90)/440,700*.06+y*(700*.86)/600);
 app.render(ctx);assert.ok(labels.includes('화면 메뉴'));
 touch(350,27);assert.equal(app.view().menuOpen,true);
 labels.length=0;app.render(ctx);
 assert.ok(labels.includes('시설 화면'));assert.ok(labels.includes('목표 화면'));
 touch(90,85+3*86+30);assert.equal(app.view().tab,'지도');
 assert.equal(app.view().menuOpen,false);
 labels.length=0;app.render(ctx);assert.ok(labels.includes('RPG 탐험 미니맵'));
 touch(350,27);touch(85,85+4*86+30);
 assert.equal(app.view().tab,'목표');
 touch(350,27);touch(90,85+0*86+30);
 assert.equal(app.view().tab,'월드');
 assert.equal(app.clicks(),0,'touch navigation does not leak into original game');
 app.handleClick(350,20);assert.equal(app.view().open,false,'existing close control remains available');
 app.handleClick(5,5);assert.equal(app.clicks(),1,'outside clicks still reach original game');
 app.handleClick(350,20);assert.equal(app.view().open,true);
 assert.equal(fs.readFileSync(file,'utf8'),source);
});

test('one-shot UI skips unknown keyboard sources and protects valued keyboard return contracts',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const common='const canvas=document.querySelector("canvas");\nconst ctx=canvas.getContext("2d");\nfunction render(ctx){ctx.fillRect(0,0,1,1);}\nfunction handleClick(x,y){}\n';
 fs.writeFileSync(file,common);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:{
  facilities:['관람차'],maps:['숲']}};
 const options={order,sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo};
 const noKeyboard=createVibe59OneShotVolumeCandidate(options);
 assert.equal(noKeyboard.edits.length,2);
 fs.writeFileSync(file,common+'function handleKeydown(e){return 10;}\n');
 assert.throws(()=>createVibe59OneShotVolumeCandidate(options),/VIBE59_VOLUME_KEYBOARD_RETURN_CONTRACT/);
 fs.writeFileSync(file,common);
 assert.equal(fs.readFileSync(file,'utf8'),common);
});

test('one-shot five system panels perform real material, crafting, equipment, quest and shop state transitions',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source=[
  'const canvas=document.querySelector("canvas");',
  'const ctx=canvas.getContext("2d");',
  'let outside=0;let originalKeys=0;',
  'function render(ctx){ctx.fillRect(0,0,1,1);}',
  'function handleClick(x,y){outside++;}',
  'function handleKeydown(e){originalKeys++;}',
  'function update(dt){}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:{
  facilities:['관람차','회전목마'],maps:['숲','사막'],backgrounds:['낮'],actions:['점프','대시'],motions:['걷기']}};
 const candidate=createVibe59OneShotVolumeCandidate({order,sourceRoot:root,responsibleFiles:['game.js'],
  target:'web',repositoryRoot:repo});
 assert.equal(candidate.volumePack.gameplayBuildUp.length,5);
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const generated=docs.get('game.js'),symbol=/const (__vibeVolume_[a-f0-9]+) = /.exec(generated)?.[1];
 assert.ok(symbol);assert.doesNotThrow(()=>new vm.Script(generated));
 const labels=[],canvas={width:1000,height:800};
 const ctx={canvas,save(){},restore(){},translate(){},scale(){},rotate(){},
  beginPath(){},arc(){},fill(){},stroke(){},moveTo(){},lineTo(){},fillRect(){},
  fillText(value){labels.push(value);}};
 canvas.getContext=()=>ctx;
 const app=vm.runInNewContext(generated+';({render,handleClick,handleKeydown,view:()=>'+symbol+
   ',outside:()=>outside,originalKeys:()=>originalKeys})',{document:{querySelector:()=>canvas},Date,Math,Number});
 const click=(x,y)=>app.handleClick(560+x*420/440,32+y*720/600);
 const world=()=>click(227,21);
 const system=i=>{click(65,20);click(80,85+i*86+30);};
 const screen=()=>{labels.length=0;app.render(ctx);return labels.join('|');};
 world();click(30,238);click(30,238);assert.equal(app.view().materials[0],2);
 system(2);assert.match(screen(),/제작창/);click(50,145);
 assert.equal(app.view().materials[0],0);assert.equal(app.view().gearCounts[0],1);
 click(50,145);assert.equal(app.view().gearCounts[0],1,'craft fails without material');
 system(1);assert.match(screen(),/장비창/);click(60,145);
 assert.equal(app.view().equipped,0);
 world();click(32,520);assert.equal(app.view().coins,2,'equipped action grants pack reward');
 click(32,520);assert.equal(app.view().coins,4);
 click(235,238);assert.equal(app.view().visitedMaps[1],true);
 click(40,348);assert.equal(app.view().rides,1);
 system(3);assert.match(screen(),/퀘스트 목록/);
 const before=app.view().coins;click(45,145);
 assert.equal(app.view().coins,before+2);click(45,145);
 assert.equal(app.view().coins,before+2,'quest reward cannot be claimed twice');
 system(4);assert.match(screen(),/상점 UI/);
 const balance=app.view().coins;click(70,145);
 assert.equal(app.view().coins,balance-3);assert.equal(app.view().tickets[0],1);
 system(0);assert.match(screen(),/인벤토리창/);
 const rides=app.view().rides,coins=app.view().coins;
 click(60,117+2*65+25);
 assert.equal(app.view().tickets[0],0);assert.equal(app.view().rides,rides+1);
 assert.equal(app.view().coins,coins,'ticket redeem cannot mint coins');
 app.handleKeydown({altKey:true,key:'0'});assert.equal(app.view().tab,'상점');
 assert.equal(app.originalKeys(),0,'Alt system navigation consumed');
 app.handleKeydown({key:'z'});assert.equal(app.originalKeys(),1);
 assert.equal(app.outside(),0);
 assert.equal(fs.readFileSync(file,'utf8'),source);
 assert.doesNotMatch(generated,/localStorage|sessionStorage|setItem|DataStore/);
});
test('one-shot keyboard never shadows the original event parameter name',t=>{
 for(const eventName of ['e','event','key','v']){
  const {repo,root}=fixture(t),file=path.join(root,'game.js');
  const source=[
   'const canvas=document.querySelector("canvas");',
   'const ctx=canvas.getContext("2d");',
   'let ordinary=0;',
   'function render(ctx){ctx.fillRect(0,0,1,1);}',
   'function handleClick(x,y){}',
   'function handleKeydown('+eventName+'){ordinary++;}',
   'function update(dt){}'
  ].join('\n');
  fs.writeFileSync(file,source);
  const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:{
   facilities:['관람차'],maps:['숲'],backgrounds:['낮'],actions:['점프'],motions:['걷기']}};
  const candidate=createVibe59OneShotVolumeCandidate({order,sourceRoot:root,
   responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
  const docs=new Map([['game.js',source]]);
  applyExactEdits(root,candidate.edits,{documents:docs});
  const generated=docs.get('game.js'),symbol=/const (__vibeVolume_[a-f0-9]+) = /.exec(generated)?.[1];
  assert.ok(symbol);
  const app=vm.runInNewContext(generated+';({handleKeydown,view:()=>'+symbol+',ordinary:()=>ordinary})',{
   document:{querySelector:()=>({getContext:()=>({fillRect(){}})})},Date,Math,Number
  });
  app.handleKeydown({altKey:true,key:'6'});
  assert.equal(app.view().tab,'가방',eventName+' supports system shortcuts');
  assert.equal(app.ordinary(),0,eventName+' consumes Alt navigation');
  app.handleKeydown({key:'z'});
  assert.equal(app.ordinary(),1,eventName+' preserves ordinary key input');
  assert.equal(fs.readFileSync(file,'utf8'),source);
 }
});

test('mobile system menu switches between five legacy and five additional panels',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const canvas=document.querySelector("canvas");\nconst ctx=canvas.getContext("2d");\nfunction render(ctx){ctx.fillRect(0,0,1,1);}\nfunction handleClick(x,y){}\n';
 fs.writeFileSync(file,source);
 const candidate=createVibe59OneShotVolumeCandidate({order:{gameId:'rpg',ownerApproved:true,
   baseRevisionSha:revision,vibe59VolumeRequest:{maps:['숲','사막'],facilities:['관람차'],actions:['점프']}},
   sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const generated=docs.get('game.js'),symbol=/const (__vibeVolume_[a-f0-9]+) = /.exec(generated)?.[1];
 const labels=[],canvas={width:390,height:700};
 const ctx={canvas,save(){},restore(){},translate(){},scale(){},rotate(){},
  beginPath(){},arc(){},fill(){},stroke(){},moveTo(){},lineTo(){},fillRect(){},
  fillText(value){labels.push(value);}};
 canvas.getContext=()=>ctx;
 const app=vm.runInNewContext(generated+';({render,handleClick,view:()=>'+symbol+'})',
  {document:{querySelector:()=>canvas},Date,Math,Number});
 const touch=(x,y)=>app.handleClick(390*.05+x*(390*.90)/440,700*.06+y*(700*.86)/600);
 touch(340,25);assert.equal(app.view().menuPage,0);
 touch(80,560);assert.equal(app.view().menuPage,1);
 labels.length=0;app.render(ctx);
 assert.ok(labels.includes('가방 화면'));assert.ok(labels.includes('상점 화면'));
 touch(80,85+4*86+25);assert.equal(app.view().tab,'상점');
 labels.length=0;app.render(ctx);assert.ok(labels.includes('상점 UI'));
});


test('one-shot generator captures source input bindings before volume-local shadow declarations',t=>{
 for(const [renderParameter,clickParameters] of [
  ['v',['v','w']],['w',['h','_x']],['h',['_x','_y']],['x',['x','y']]
 ]){
  const {repo,root}=fixture(t),file=path.join(root,'game.js');
  const source=[
   'const canvas=document.querySelector("canvas");',
   'const ctx=canvas.getContext("2d");',
   'let outside=0;',
   'function render('+renderParameter+'){'+renderParameter+'.fillRect(0,0,1,1);}',
   'function handleClick('+clickParameters.join(',')+'){outside++;}'
  ].join('\n');
  fs.writeFileSync(file,source);
  const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:{
   facilities:['관람차'],maps:['숲','사막'],backgrounds:['낮'],actions:['점프'],motions:['걷기']}};
  const candidate=createVibe59OneShotVolumeCandidate({order,sourceRoot:root,
   responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
  const docs=new Map([['game.js',source]]);
  applyExactEdits(root,candidate.edits,{documents:docs});
  const generated=docs.get('game.js');
  assert.doesNotThrow(()=>new vm.Script(generated));
  const symbol=/const (__vibeVolume_[a-f0-9]+) = /.exec(generated)?.[1];
  assert.ok(symbol);
  const labels=[],canvas={width:1000,height:800};
  const context={canvas,save(){},restore(){},translate(){},scale(){},rotate(){},
   beginPath(){},arc(){},fill(){},stroke(){},moveTo(){},lineTo(){},fillRect(){},
   fillText(value){labels.push(value);}};
  canvas.getContext=()=>context;
  const app=vm.runInNewContext(generated+';({render,handleClick,view:()=>'+symbol+
   ',outside:()=>outside})',{document:{querySelector:()=>canvas},Date,Math,Number});
  assert.doesNotThrow(()=>app.render(context));
  assert.ok(labels.includes('GAME WORLD+'),'canvas owner must survive parameter '+renderParameter);
  app.handleClick(950,10);
  assert.equal(app.view().open,false,'click owner must survive '+clickParameters.join(','));
  app.handleClick(950,10);
  assert.equal(app.view().open,true);
  assert.equal(app.outside(),0,'overlay clicks remain consumed');
  assert.equal(fs.readFileSync(file,'utf8'),source);
 }
});
test('one-shot pointer event parameter named v retains offset coordinates',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source=[
  'const canvas=document.querySelector("canvas");',
  'const ctx=canvas.getContext("2d");',
  'let outside=0;',
  'function render(ctx){ctx.fillRect(0,0,1,1);}',
  'function handleClick(v){outside++;}'
 ].join('\n');
 fs.writeFileSync(file,source);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,vibe59VolumeRequest:{
  facilities:['관람차'],maps:['숲'],backgrounds:['낮'],actions:['점프'],motions:['걷기']}};
 const candidate=createVibe59OneShotVolumeCandidate({order,sourceRoot:root,
  responsibleFiles:['game.js'],target:'web',repositoryRoot:repo});
 const docs=new Map([['game.js',source]]);
 applyExactEdits(root,candidate.edits,{documents:docs});
 const generated=docs.get('game.js'),symbol=/const (__vibeVolume_[a-f0-9]+) = /.exec(generated)?.[1];
 const canvas={width:1000,height:800,getContext:()=>({fillRect(){}})};
 const app=vm.runInNewContext(generated+';({handleClick,view:()=>'+symbol+
  ',outside:()=>outside})',{document:{querySelector:()=>canvas},Date,Math,Number});
 app.handleClick({offsetX:950,offsetY:10});
 assert.equal(app.view().open,false);
 app.handleClick({offsetX:950,offsetY:10});
 assert.equal(app.view().open,true);
 assert.equal(app.outside(),0);
});

test('counterexample candidate selection measures actual edits rather than anchor context length',()=>{
 const context='function hit(target){ /* retained existing context */ return target.hp + 1; }';
 const candidates=[
  {edits:[{path:'game.js',find:'target.hp + 1',replace:'Math.max(0,target.hp + 2)'}]},
  {edits:[{path:'game.js',find:context,replace:context.replace('+ 1','+ 2')}]}
 ];
 const result=runCodegenCounterexampleRepair({sourceDigest:sourceDigest(context),
  allowedPaths:['game.js'],compareValidated:true,maxAttempts:2,approvedBudget:2,
  generate:({attempt})=>candidates[attempt],evaluate:()=>({pass:true})});
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.equal(result.selection.validated,2);
 assert.equal(result.selection.footprint,2);
 assert.deepEqual(result.candidate,candidates[1]);
 assert.equal(result.runtimeVerified,false);
 assert.equal(result.sourceWrite,false);
});

test('counterexample search preserves a verified candidate when the generator explicitly runs out of alternatives',()=>{
 const candidate={edits:[{path:'game.js',find:'old()',replace:'new()'}]};
 const options={sourceDigest:sourceDigest('old()'),allowedPaths:['game.js'],
  compareValidated:true,maxAttempts:3,approvedBudget:3,
  generate:({attempt})=>attempt===0?candidate:null,evaluate:()=>({pass:true})};
 const result=runCodegenCounterexampleRepair(options);
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.deepEqual(result.candidate,candidate);
 assert.equal(result.selection.evaluated,1);
 assert.equal(result.selection.validated,1);
 assert.equal(result.runtimeVerified,false);
 assert.equal(runCodegenCounterexampleRepair({...options,generate:()=>null}).reason,'NO_SOURCE_DELTA');
 assert.equal(runCodegenCounterexampleRepair({...options,
  generate:({attempt})=>attempt===0?candidate:{edits:[]}}).reason,'NO_SOURCE_DELTA');
 assert.equal(runCodegenCounterexampleRepair({...options,
  generate:({attempt})=>attempt===0?candidate:{edits:[{path:'other.js',find:'old()',replace:'new()'}]}}).reason,'OUT_OF_SCOPE_REPAIR_EDIT');
});

test('single existing-call rejects duplicate effects and repeated anchor calls on Web and Roblox',t=>{
 for(const target of ['web','roblox']){
  const {root}=fixture(t,target),file=target==='web'?'game.js':'server/Game.server.luau';
  fs.mkdirSync(path.dirname(path.join(root,file)),{recursive:true});
  const source=target==='web'
   ?'const state={coins:0};\nfunction grant(){state.coins+=1;}\nfunction save(){state.saved=state.coins;}\nfunction collect(){grant();}\n'
   :'local state={coins=0}\nlocal function grant()\n state.coins += 1\nend\nlocal function save()\n state.saved = state.coins\nend\nlocal function collect()\n grant()\nend\n';
  const filename=path.join(root,file);
  const opts={sourceRoot:root,responsibleFiles:[file],target,baseRevisionSha:revision};
  const plan=goal=>planComplexGameWork({...opts,order:{ownerApproved:true,goal}});
  fs.writeFileSync(filename,source);
  const valid=plan('함수 collect에서 grant 호출 뒤 save를 호출해');
  assert.equal(valid.status,'BOUND',JSON.stringify(valid.unresolved));
  assert.equal(createComplexGameCandidate({plan:valid,sourceRoot:root,target}).edits.length,1);
  const repeated=plan('함수 collect에서 grant 호출 뒤 grant를 호출해');
  assert.equal(repeated.status,'BLOCKED');
  assert.equal(repeated.unresolved[0].code,'CALL_OWNERSHIP_UNPROVEN');
  const existing=target==='web'?source.replace('collect(){grant();}','collect(){grant();save();}'):
    source.replace(' grant()\nend',' grant()\n save()\nend');
  fs.writeFileSync(filename,existing);
  const duplicate=plan('함수 collect에서 grant 호출 뒤 save를 호출해');
  assert.equal(duplicate.status,'BLOCKED');
  assert.equal(duplicate.unresolved[0].code,'CALL_PARAMETER_BINDING_UNPROVEN');
  assert.equal(fs.readFileSync(filename,'utf8'),existing);
 }
});

test('bounded complex after-call source generation executes eight existing effects in order on Web and Luau',t=>{
 const effects=['prepare','validate','animate','render','audioCue','showHud','logOutcome','settle'];
 for(const target of ['web','roblox']){
  const {root}=fixture(t,target),file=target==='web'?'game.js':'server/Game.server.luau';
  const filename=path.join(root,file);fs.mkdirSync(path.dirname(filename),{recursive:true});
  const web=target==='web';
  const source=web?'const output=[];\nfunction mutate(){output.push("mutate");}\n'+
   effects.map(name=>'function '+name+'(){output.push("'+name+'");}').join('\n')+'\nfunction collect(){mutate();}\n':
   'local output={}\nlocal function mutate()\n table.insert(output,"mutate")\nend\n'+
   effects.map(name=>'local function '+name+'()\n table.insert(output,"'+name+'")\nend').join('\n')+
   '\nlocal function collect()\n mutate()\nend\n';
  fs.writeFileSync(filename,source);
  const opts={sourceRoot:root,responsibleFiles:[file],target,baseRevisionSha:revision};
  const goal=names=>'In function collect, after mutate call '+names.join(' then ');
  const plan=names=>planComplexGameWork({...opts,order:{ownerApproved:true,goal:goal(names)}});
  const bound=plan(effects);
  assert.equal(bound.status,'BOUND',JSON.stringify(bound.unresolved));
  const candidate=createComplexGameCandidate({plan:bound,sourceRoot:root,target});
  assert.equal(candidate.edits.length,1);
  assert.equal(candidate.vibe59TestPlan.pass,true);
  assert.equal(candidate.runtimeVerified,false);
  const docs=new Map([[file,source]]);applyExactEdits(root,candidate.edits,{documents:docs});
  const expected=['mutate',...effects];
  if(web){
   const result=vm.runInNewContext(docs.get(file)+'\ncollect();output;');
   assert.deepEqual(Array.from(result),expected);
  }else if(process.env.VIBE2_LUAU_BINARY){
   const probe=path.join(root,'ordered-effects.luau');
   fs.writeFileSync(probe,docs.get(file)+'\ncollect()\nassert(table.concat(output,",") == "'+expected.join(',')+'")\nprint("EIGHT_EFFECTS_LUAU=PASS")');
   const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
   assert.equal(result.status,0,result.stderr);assert.match(result.stdout,/EIGHT_EFFECTS_LUAU=PASS/);
  }
  for(const invalid of [[...effects,'extra'],[...effects.slice(0,7),'missing'],[...effects.slice(0,7),'prepare']]){
   assert.equal(plan(invalid).status,'BLOCKED',invalid.join(','));
  }
  assert.equal(fs.readFileSync(filename,'utf8'),source);
 }
});

test('complex condition boundary coverage keeps six numeric references and mixed boolean values within the existing budget',t=>{
 const limits=[11,21,31,41,51,61],fields=['hp','energy','coins','rank','wave','score'];
 const expr=parseIntentExpression(fields.map((field,i)=>'a.'+field+' >= '+limits[i]).join(' && '));
 const proof=verifyIntentCondition(expr);
 assert.equal(proof.pass,true);assert.ok(proof.cases.length<=64);
 for(let i=0;i<fields.length;i++){
  const values=proof.cases.map(row=>row.input.a[fields[i]]);
  assert.ok(values.every(value=>typeof value==='number'));
  for(const boundary of [limits[i]-1,limits[i],limits[i]+1])assert.ok(values.includes(boundary),fields[i]+': '+boundary);
 }
 assert.ok(proof.cases.some(row=>row.expected===true));
 assert.ok(proof.cases.some(row=>row.expected===false));
 const mixed=parseIntentExpression('a.ready && a.hp >= 11 && 21 <= a.energy');
 const m=verifyIntentCondition(mixed);
 assert.ok(m.cases.every(row=>typeof row.input.a.ready==='boolean'&&typeof row.input.a.hp==='number'&&typeof row.input.a.energy==='number'));
 assert.ok(m.cases.some(row=>row.expected));assert.ok(m.cases.some(row=>!row.expected));
 assert.equal(m.actualGamePlaytest,false);assert.equal(m.independentGameQa,false);
 if(process.env.VIBE2_LUAU_BINARY){
  const {root}=fixture(t,'roblox'),probe=path.join(root,'condition-probe.luau');
  const lua=[...[[expr,proof],[mixed,m]].flatMap(([ast,checked])=>checked.cases.map(row=>{
   const state=Object.entries(row.input.a).map(([key,value])=>key+'='+String(value)).join(',');
   return 'do local a={'+state+'}; assert(('+renderIntentExpression(ast,'roblox')+') == '+String(row.expected)+') end';
  })),'print("COMPLEX_BOUNDARY_LUAU=PASS")'].join('\n');
  fs.writeFileSync(probe,lua);
  const result=spawnSync(process.env.VIBE2_LUAU_BINARY,[probe],{encoding:'utf8',timeout:10000});
  assert.equal(result.status,0,result.stderr);assert.match(result.stdout,/COMPLEX_BOUNDARY_LUAU=PASS/);
 }
});



// [자가 문제 해결] 기존 OR 조기 반환이 실패 후보로 등록되면 같은 요구의 분리 조건 대안을 합성한다.
test('deterministic complex synthesis generates a scoped guard alternative after known patch failure',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const original='const defaults={dead:false,hp:10};\nfunction hit(a){a.hp -= 1;}\n';
 fs.writeFileSync(file,original);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 hit에서 a.dead이면 중단해; 함수 hit에서 a.hp <= 0이면 중단해'};
 const opts={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,order};
 const first=compileSourceBoundComplexRequest(opts);
 assert.equal(first.status,'CANDIDATE',JSON.stringify(first.unresolved));
 const primary=first.candidate,atom=primary.complexPlan.atoms[0];
 assert.equal(atom.guardStrategy,'combined');
 assert.equal(atom.typedAst.condition.kind,'or');
 assert.equal(atom.scenarioProofs.generatedGuardReplay,true);
 const failure={sourceDigest:first.plan.index.digest,reproduced:true,
  responsibleSymbols:[atom.ownerSymbol],failureSignature:'KNOWN_GUARD_CANDIDATE_FAILURE',
  patchFingerprint:sourceDigest(JSON.stringify(primary.edits))};
 const next=compileSourceBoundComplexRequest({...opts,order:{...order,vibe59ComplexCounterexamples:[failure]}});
 assert.equal(next.status,'CANDIDATE',JSON.stringify(next.unresolved));
 const candidate=next.candidate,alternate=candidate.complexPlan.atoms[0];
 assert.equal(alternate.guardStrategy,'split-or');
 assert.equal(alternate.scenarioProofs.generatedGuardReplay,true);
 assert.deepEqual(alternate.requirementIds,atom.requirementIds);
 assert.notDeepEqual(candidate.edits,primary.edits);
 assert.deepEqual(candidate.complexRepair.attemptedGuardAlternatives,[atom.id]);
 for(const patch of [primary,candidate]){
  const code=original.replace(patch.edits[0].find,patch.edits[0].replace);
  for(const [dead,hp,expected] of [[false,10,9],[true,10,10],[false,0,0],[true,0,0],[false,-1,-1]]){
   const a={dead,hp};
   vm.runInNewContext(code+'\nhit(a);',{a});
   assert.equal(a.hp,expected);
  }
 }
 assert.equal(candidate.complexRepair.causalReplayVerified,false);
 assert.equal(candidate.runtimeVerified,false);
 assert.equal(candidate.sourceWrite,false);
 assert.equal(fs.readFileSync(file,'utf8'),original);
});

test('adaptive complex replanning preserves earlier scoped alternatives across two known failed candidates',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const original='const defaults={dead:false,hp:10};\nfunction hit(a){a.hp -= 1;}\nfunction strike(a){a.hp -= 2;}\n';
 fs.writeFileSync(file,original);
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,
  goal:'함수 hit에서 a.dead이면 중단해; 함수 hit에서 a.hp <= 0이면 중단해; 함수 strike에서 a.dead이면 중단해; 함수 strike에서 a.hp <= 0이면 중단해'};
 const opts={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,order};
 const first=compileSourceBoundComplexRequest(opts);
 assert.equal(first.status,'CANDIDATE',JSON.stringify(first.unresolved));
 const [a,b]=first.candidate.complexPlan.atoms;
 assert.equal(first.candidate.complexPlan.atoms.length,2);
 const single=createComplexGameCandidate({plan:first.plan,sourceRoot:root,target:'web',splitGuardId:a.id});
 const failure=(candidate,symbols,signature)=>({sourceDigest:first.plan.index.digest,reproduced:true,
  responsibleSymbols:symbols,failureSignature:signature,patchFingerprint:sourceDigest(JSON.stringify(candidate.edits))});
 const next=compileSourceBoundComplexRequest({...opts,order:{...order,vibe59ComplexCounterexamples:[
  failure(first.candidate,[b.ownerSymbol],'FIRST_FAILURE'),
  failure(single,[a.ownerSymbol],'SECOND_FAILURE')
 ]}});
 assert.equal(next.status,'CANDIDATE',JSON.stringify(next.unresolved));
 assert.deepEqual(next.candidate.complexRepair.attemptedGuardAlternatives,[a.id,b.id]);
 assert.ok(next.candidate.complexPlan.atoms.every(atom=>atom.guardStrategy==='split-or'));
 assert.equal(next.candidate.complexPlan.requirementCount,4);
 const docs=new Map([['game.js',original]]);
 applyExactEdits(root,next.candidate.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({hit,strike})');
 const dead={dead:true,hp:10};game.hit(dead);game.strike(dead);assert.equal(dead.hp,10);
 const alive={dead:false,hp:10};game.hit(alive);game.strike(alive);assert.equal(alive.hp,7);
 assert.equal(next.candidate.runtimeVerified,false);
 assert.equal(next.candidate.complexRepair.causalReplayVerified,false);
 assert.throws(()=>createComplexGameCandidate({plan:first.plan,sourceRoot:root,splitGuardIds:[a.id,'unapproved']}),/GUARD_ALTERNATIVE_SCOPE/);
 assert.equal(fs.readFileSync(file,'utf8'),original);
});

test('deterministic complex synthesis avoids repeated reads while rechecking the final source revision',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const source='const defaults={dead:false};\nfunction hit(a){a.hp -= 1;}\n';
 fs.writeFileSync(file,source);
 const opts={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,
  order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:'함수 hit에서 a.dead이면 중단해'}};
 const originalRead=fs.readFileSync;
 let reads=0,simulateStale=false;
 const mocked=t.mock.method(fs,'readFileSync',function(filename,...args){
  const value=originalRead.call(fs,filename,...args);
  if(String(filename)!==file)return value;
  reads++;
  return simulateStale&&reads===3?source+'// external source change':value;
 });
 const result=compileSourceBoundComplexRequest(opts);
 assert.equal(result.status,'CANDIDATE',JSON.stringify(result.unresolved));
 assert.equal(reads,3,'one source index read, one synthesis read, one final revision read');
 assert.equal(result.candidate.complexRepair.attempts.length,1);
 assert.equal(result.candidate.complexRepair.selection.validated,1);
 assert.equal(result.candidate.runtimeVerified,false);
 reads=0;simulateStale=true;
 const stale=compileSourceBoundComplexRequest(opts);
 assert.equal(stale.status,'BLOCKED');
 assert.equal(stale.unresolved[0].code,'VIBE2_COMPLEX_STALE_SOURCE');
 mocked.mock.restore();
 assert.equal(fs.readFileSync(file,'utf8'),source);
});


// [자가수정 회귀] 첫 오류를 고친 후보가 새 오류를 만들면 이후 후보도 새 반례를 재실행한다.
test('counterexample repair replays newly discovered regressions before accepting regeneration',()=>{
 const original='function hit(t){if(!t.dead){t.hp-=10;}return t.hp;}';
 const sha=sourceDigest(original);
 const failure={sourceDigest:sha,reproduced:true,failureSignature:'known-boundary',
  responsibleSymbols:['hit'],scenarioId:'zero-hp'};
 const replacement=['t.hp-=20;','t.hp-=20; if(t.hp<0)t.hp=0;','t.hp-=10; if(t.hp<0)t.hp=0;'];
 const seen=[];
 const result=runCodegenCounterexampleRepair({sourceDigest:sha,failures:[failure],allowedPaths:['game.js'],
  maxAttempts:3,approvedBudget:3,
  generate:({attempt,counterexamples})=>{
   if(attempt>0)assert(counterexamples.some(x=>x.failureSignature==='normal-hit-regression'));
   return {edits:[{path:'game.js',find:'t.hp-=10;',replace:replacement[attempt]}]};
  },
  evaluate:(candidate,{attempt})=>attempt===0?{pass:false,reproduced:true,
   failureSignature:'normal-hit-regression',responsibleSymbols:['hit'],scenarioId:'normal-hit'}:{pass:true},
  replay:({phase,failure:row,candidate,fingerprint})=>{
   const code=candidate?original.replace(candidate.edits[0].find,candidate.edits[0].replace):original;
   const t={dead:false,hp:row.scenarioId==='zero-hp'?0:50};
   const hp=vm.runInNewContext(code+'\nhit(t);',{t});
   const reproduced=row.scenarioId==='zero-hp'?hp<0:hp!==40;
   seen.push([phase,row.failureSignature,hp]);
   return {sourceDigest:sha,failureSignature:row.failureSignature,patchFingerprint:fingerprint,reproduced};
  }});
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.equal(result.candidate.edits[0].replace,replacement[2]);
 assert.equal(result.attempts.length,3);
 assert.equal(result.attempts[1].pass,false);
 assert.equal(result.attempts[2].pass,true);
 assert(seen.some(row=>row[0]==='AFTER'&&row[1]==='normal-hit-regression'&&row[2]===40));
 assert.equal(result.runtimeVerified,false);
 assert.equal(result.sourceWrite,false);
});

test('counterexample repair refuses newly reported evidence with a stale source or candidate fingerprint',()=>{
 const sha=sourceDigest('original'),candidate={edits:[{path:'game.js',find:'old',replace:'new'}]};
 for(const invalid of [{sourceDigest:'b'.repeat(64)},{patchFingerprint:'wrong'}]){
  let generated=0;
  const result=runCodegenCounterexampleRepair({sourceDigest:sha,allowedPaths:['game.js'],
   generate:()=>{generated++;return candidate},
   evaluate:()=>({pass:false,reproduced:true,failureSignature:'regression',responsibleSymbols:['hit'],...invalid})});
  assert.equal(result.status,'BLOCKED');
  assert.equal(result.reason,'UNREPRODUCED_OR_UNSCOPED_FAILURE');
  assert.equal(generated,1);
 }
});

test('counterexample repair invalidates stale winners even without a dedicated replay oracle',()=>{
 const original='function hit(t){t.hp-=10;return t.hp;}';
 const candidates=['t.hp=Math.max(0,t.hp-10);','t.hp=Math.max(0,t.hp-20);',
  'if(!t.dead)t.hp=Math.max(0,t.hp-10);'].map(replace=>({
  edits:[{path:'game.js',find:'t.hp-=10;',replace}]}));
 const execute=(candidate,input)=>vm.runInNewContext(
  original.replace(candidate.edits[0].find,candidate.edits[0].replace)+';hit(t);',{t:input});
 const options={sourceDigest:sourceDigest(original),allowedPaths:['game.js'],
  compareValidated:true,maxAttempts:3,approvedBudget:3,
  generate:({attempt})=>candidates[attempt]??null,
  evaluate:(candidate,{attempt,counterexamples})=>{
   assert.equal(execute(candidate,{hp:0,dead:false}),0);
   if(attempt===1||counterexamples.some(row=>row.scenarioId==='dead')){
    if(execute(candidate,{hp:50,dead:true})!==50)
     return {pass:false,reproduced:true,failureSignature:'dead-damage',responsibleSymbols:['hit'],scenarioId:'dead'};
   }
   return {pass:true};
  }};
 const blocked=runCodegenCounterexampleRepair({...options,maxAttempts:2});
 assert.equal(blocked.status,'BLOCKED');
 assert.equal(blocked.reason,'NEW_COUNTEREXAMPLE_REVALIDATION_REQUIRED');
 assert.equal(blocked.attempts[0].pass,true);
 assert.equal(blocked.attempts[0].finalCounterexamplesVerified,false);
 assert.equal(blocked.attempts[0].finalValidationStatus,'STALE_AFTER_NEW_COUNTEREXAMPLE');
 const exhausted=runCodegenCounterexampleRepair({...options,
  generate:({attempt})=>attempt<2?candidates[attempt]:null});
 assert.equal(exhausted.reason,'NEW_COUNTEREXAMPLE_REVALIDATION_REQUIRED');
 const repaired=runCodegenCounterexampleRepair(options);
 assert.equal(repaired.status,'CANDIDATE_VALIDATED');
 assert.deepEqual(repaired.candidate,candidates[2]);
 assert.equal(repaired.selection.validated,1);
 assert.equal(repaired.causalReplayVerified,undefined);
 assert.equal(repaired.runtimeVerified,false);
 assert.equal(repaired.sourceWrite,false);
});

 
// [적대적 회귀] 생성기와 독립 평가기가 승인 후보 또는 중첩 반례를 변경하면 합격을 차단한다.
test('counterexample repair detects mutation of candidate and nested failure evidence across callbacks',()=>{
 const sha=sourceDigest('function hit(t){t.hp-=10;}');
 const make=()=>({edits:[{path:'game.js',find:'t.hp-=10;',replace:'t.hp=Math.max(0,t.hp-10);'}]});
 const failure=()=>({sourceDigest:sha,reproduced:true,failureSignature:'negative-hp',
  responsibleSymbols:['hit'],initialState:{hp:0},args:[{hp:0}]});
 for(const stage of ['generate','evaluate-candidate','evaluate-evidence','baseline','replay-candidate','replay-evidence']){
  const original=failure(),candidate=make();
  const result=runCodegenCounterexampleRepair({sourceDigest:sha,allowedPaths:['game.js'],
   failures:[original],maxAttempts:1,approvedBudget:1,
   generate:({counterexamples})=>{
    if(stage==='generate')counterexamples[0].initialState.hp=100;
    return candidate;
   },
   evaluate:(row,{counterexamples})=>{
    if(stage==='evaluate-candidate')row.edits[0].path='../outside.js';
    if(stage==='evaluate-evidence')counterexamples[0].args[0].hp=100;
    return {pass:true};
   },
   replay:({phase,failure:row,candidate:patch,fingerprint})=>{
    if(stage==='baseline'&&phase==='BEFORE')row.initialState.hp=100;
    if(stage==='replay-candidate'&&phase==='AFTER')patch.edits[0].replace='unexpected';
    if(stage==='replay-evidence'&&phase==='AFTER')row.args[0].hp=100;
    return {sourceDigest:sha,failureSignature:row.failureSignature,patchFingerprint:fingerprint,reproduced:phase==='BEFORE'};
   }});
  assert.equal(result.status,'BLOCKED',stage);
  assert.equal(result.reason,'ORACLE_INPUT_MUTATED',stage);
  assert.equal(result.candidate,undefined);
  assert.equal(result.sourceWrite,false);
  assert.deepEqual(original,failure());
  assert.deepEqual(candidate,make());
 }
});

test('counterexample repair keeps a previously verified candidate independent of later generator aliases',()=>{
 const sha=sourceDigest('old'),first={edits:[{path:'game.js',find:'old',replace:'new'}]};
 const result=runCodegenCounterexampleRepair({sourceDigest:sha,allowedPaths:['game.js'],
  compareValidated:true,maxAttempts:2,approvedBudget:2,
  generate:({attempt})=>{
   if(attempt===0)return first;
   first.edits[0].path='../outside.js';
   return null;
  },evaluate:()=>({pass:true})});
 assert.equal(result.status,'CANDIDATE_VALIDATED');
 assert.deepEqual(result.candidate.edits,[{path:'game.js',find:'old',replace:'new'}]);
 assert.equal(result.sourceWrite,false);
 assert.equal(result.runtimeVerified,false);
});

test('counterexample repair detects mutation during final replay of an earlier winner',()=>{
 const sha=sourceDigest('old');
 const failure={sourceDigest:sha,reproduced:true,failureSignature:'baseline',responsibleSymbols:['hit']};
 const candidates=['new','other'].map(replace=>({edits:[{path:'game.js',find:'old',replace}]}));
 const result=runCodegenCounterexampleRepair({sourceDigest:sha,failures:[failure],allowedPaths:['game.js'],
  compareValidated:true,maxAttempts:2,approvedBudget:2,
  generate:({attempt})=>candidates[attempt],
  evaluate:(_, {attempt})=>attempt===0?{pass:true}:{pass:false,reproduced:true,
   failureSignature:'new-regression',responsibleSymbols:['hit'],initialState:{hp:0}},
  replay:({phase,failure:row,candidate,fingerprint})=>{
   if(phase==='AFTER'&&row.failureSignature==='new-regression')candidate.edits[0].path='../outside.js';
   return {sourceDigest:sha,failureSignature:row.failureSignature,patchFingerprint:fingerprint,reproduced:phase==='BEFORE'};
  }});
 assert.equal(result.status,'BLOCKED');
 assert.equal(result.reason,'ORACLE_INPUT_MUTATED');
 assert.equal(result.candidate,undefined);
 assert.equal(candidates[0].edits[0].path,'game.js');
});


// [복합 호출 계획] 새로 연결할 함수까지 분석해 중간 함수 의존성과 순환을 검증한다.
test('complex work links newly composed call chains and rejects recursive connections atomically',t=>{
 const {root}=fixture(t),file=path.join(root,'game.js');
 const source='const defaults={dead:false,hp:100};\nfunction trace(a){a.hp-=1;}\nfunction finish(a){a.hp-=2;}\nfunction refresh(a){finish(a);}\nfunction act(a){\n trace(a);\n}\n';
 fs.writeFileSync(file,source);
 const goal='함수 act에서 trace 호출 뒤 refresh를 호출해; 함수 finish에서 a.dead이면 중단해';
 const plan=(text=goal)=>planComplexGameWork({order:{gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal:text},
  sourceRoot:root,responsibleFiles:['game.js'],target:'web',baseRevisionSha:revision});
 const result=plan();
 assert.equal(result.status,'BOUND');
 assert.deepEqual(result.nodes.map(n=>n.functionName),['finish','act']);
 assert.deepEqual(result.nodes[1].dependsOn,[result.nodes[0].id]);
 const candidate=createComplexGameCandidate({plan:result,sourceRoot:root,target:'web'});
 const docs=new Map([['game.js',source]]);applyExactEdits(root,candidate.edits,{documents:docs});
 const act=vm.runInNewContext(docs.get('game.js')+';act');
 const live={hp:100,dead:false},dead={hp:100,dead:true};
 act(live);act(dead);assert.equal(live.hp,97);assert.equal(dead.hp,99);
 assert.equal(candidate.runtimeVerified,false);
 assert.equal(fs.readFileSync(file,'utf8'),source);
 const recursive=source.replace('function finish(a){a.hp-=2;}','function finish(a){act(a); }');
 fs.writeFileSync(file,recursive);
 assert.equal(plan('함수 act에서 trace 호출 뒤 refresh를 호출해').unresolved[0].code,'NEW_CALL_DEPENDENCY_CYCLE');
 assert.equal(fs.readFileSync(file,'utf8'),recursive);
 const mutual='function trace(a){a.hp-=1;}\nfunction first(a){\n trace(a);\n}\nfunction second(a){\n trace(a);\n}\n';
 fs.writeFileSync(file,mutual);
 const both=plan('함수 first에서 trace 호출 뒤 second를 호출해; 함수 second에서 trace 호출 뒤 first를 호출해');
 assert.equal(both.status,'BLOCKED');
 assert.equal(both.unresolved[0].code,'NEW_CALL_DEPENDENCY_CYCLE');
 assert.equal(fs.readFileSync(file,'utf8'),mutual);
});


// [부분 실패 재계획] 세 책임 함수의 재현 실패를 하나의 후보에 반영하고 정상 단계는 유지한다.
test('complex replanning batches three failed owners within the existing attempt budget',t=>{
 const {repo,root}=fixture(t),file=path.join(root,'game.js');
 const names=['hit','strike','blast','untouched'];
 const original='const defaults={dead:false,hp:10};\n'+names.map((name,i)=>
  'function '+name+'(a){a.hp -= '+(i+1)+';}').join('\n')+'\n';
 fs.writeFileSync(file,original);
 const goal=names.flatMap(name=>['함수 '+name+'에서 a.dead이면 중단해',
  '함수 '+name+'에서 a.hp <= 0이면 중단해']).join('; ');
 const order={gameId:'rpg',ownerApproved:true,baseRevisionSha:revision,goal};
 const opts={sourceRoot:root,responsibleFiles:['game.js'],target:'web',repositoryRoot:repo,order};
 const first=compileSourceBoundComplexRequest(opts);
 assert.equal(first.status,'CANDIDATE',JSON.stringify(first.unresolved));
 const atoms=first.candidate.complexPlan.atoms;
 const fingerprint=sourceDigest(JSON.stringify(first.candidate.edits));
 const failures=atoms.slice(0,3).map((atom,i)=>({sourceDigest:first.plan.index.digest,reproduced:true,
  responsibleSymbols:[atom.ownerSymbol],failureSignature:'PARTIAL_FAILURE_'+i,patchFingerprint:fingerprint}));
 const next=compileSourceBoundComplexRequest({...opts,order:{...order,vibe59ComplexCounterexamples:failures}});
 assert.equal(next.status,'CANDIDATE',JSON.stringify(next.unresolved));
 const result=next.candidate;
 assert.equal(result.complexPlan.requirementCount,8);
 assert.equal(result.complexPlan.atomCount,4);
 assert.deepEqual(result.complexRepair.selectedGuardAlternatives,atoms.slice(0,3).map(a=>a.id));
 assert.equal(result.complexRepair.attempts.length,1);
 assert.equal(result.complexPlan.atoms[3].guardStrategy,'combined');
 assert.deepEqual(result.complexPlan.atoms[3].sourcePatch,atoms[3].sourcePatch);
 const docs=new Map([['game.js',original]]);
 applyExactEdits(root,result.edits,{documents:docs});
 const game=vm.runInNewContext(docs.get('game.js')+';({hit,strike,blast,untouched})');
 const alive={dead:false,hp:100},dead={dead:true,hp:100};
 for(const name of names){game[name](alive);game[name](dead)}
 assert.equal(alive.hp,90);assert.equal(dead.hp,100);
 assert.equal(result.complexRepair.causalReplayVerified,false);
 assert.equal(result.runtimeVerified,false);assert.equal(result.sourceWrite,false);
 assert.equal(fs.readFileSync(file,'utf8'),original);
});


// [검증 성능] 승인 심벌 색인을 한 번만 만들고 생성기가 원본 인덱스를 변경해도 승인 범위는 확장되지 않는다.
test('repair indexes owned functions once and preserves original authority during candidate generation',()=>{
 const source='function hit(){return 1;}\nfunction untouched(){return 2;}';
 const sha=sourceDigest(source),digest=sourceDigest(JSON.stringify([['game.js',sha]]));
 let reads=0;
 const symbols=Array.from({length:4096},(_,i)=>({
  get id(){reads++;return 'symbol-'+i;},
  path:'game.js',start:0,end:source.indexOf('\n'),sourceSha256:sha,unsupported:[]}));
 const index={digest,files:[{path:'game.js',source,sourceSha256:sha}],symbols};
 const allowed=Array.from({length:48},(_,i)=>'symbol-'+i);
 const opts={sourceDigest:digest,sourceIndex:index,allowedPaths:['game.js'],
  allowedSymbolIds:allowed,semanticDiffBudget:100,generate:()=>({edits:[{
   path:'game.js',find:'return 1;',replace:'return 3;'}]}),evaluate:()=>({pass:true})};
 const good=runCodegenCounterexampleRepair(opts);
 assert.equal(good.status,'CANDIDATE_VALIDATED');
 assert.equal(reads,4096);
 const duplicate={...index,symbols:[...symbols,{...symbols[0],id:'symbol-0'}]};
 assert.throws(()=>runCodegenCounterexampleRepair({...opts,sourceIndex:duplicate}),/REPAIR_SYMBOL_CONTRACT/);
 const missing={...index,symbols:symbols.slice(1)};
 assert.throws(()=>runCodegenCounterexampleRepair({...opts,sourceIndex:missing}),/REPAIR_SYMBOL_CONTRACT/);
 let evaluated=0;
 const tampered=runCodegenCounterexampleRepair({...opts,
  generate:()=>{
   for(const symbol of symbols)symbol.end=source.length;
   return {edits:[{path:'game.js',find:'return 2;',replace:'return 9;'}]};
  },evaluate:()=>{evaluated++;return {pass:true};}});
 assert.equal(tampered.reason,'UNOWNED_REPAIR_SYMBOL_DELTA');
 assert.equal(evaluated,0);
 assert.equal(tampered.sourceWrite,false);
});
