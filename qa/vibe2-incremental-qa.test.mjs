// 파일명: qa/vibe2-incremental-qa.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { runIncrementalQa, incrementalQaFailureSignature } from '../tools/vibe2-incremental-qa.mjs';

function repo(){
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-iqa-'));
  execFileSync('git',['init','-q'],{cwd:root});
  execFileSync('git',['config','user.email','qa@example.com'],{cwd:root});
  execFileSync('git',['config','user.name','qa'],{cwd:root});
  fs.writeFileSync(path.join(root,'a.js'),'export const x = 1;\n','utf8');
  fs.writeFileSync(path.join(root,'b.json'),'{"ok":true}\n','utf8');
  execFileSync('git',['add','.'],{cwd:root});
  execFileSync('git',['commit','-qm','base'],{cwd:root});
  return root;
}

test('interface QA rechecks unchanged handler bindings before accepting a cached candidate',t=>{
  const root=repo();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const source='function openMenu(){return true;}';fs.writeFileSync(path.join(root,'ui.js'),source);
  const blueprint={version:1,designFingerprint:'same-plan',viewport:{width:390,height:844,safeTop:0,safeBottom:0},entryId:'play',screens:[{id:'play',role:'GAMEPLAY',modal:false,scrollable:false,controls:[{id:'action',action:'apply choice',feedback:'show selected choice',enabledWhen:'existing guard',rect:{x:0,y:0,width:48,height:48},binding:{path:'ui.js',symbol:'openMenu',sourceEvidence:source}}]}],transitions:[],playerTasks:[{id:'quick-choice',friction:'repeated selection',patternId:'ORIGINAL',adaptation:'retain existing selection',from:'play',to:'play',controlId:'action',maxNavigationSteps:0,retainedContext:['selection'],failureRecovery:'keep old state',runtimeCheck:'input and verify state'}]};
  const manifest=path.join(root,'manifest.json'),cacheFile=path.join(root,'cache.json');
  fs.writeFileSync(manifest,JSON.stringify({changedFiles:['a.js'],interfaceBlueprintContract:{required:true,designFingerprint:'same-plan',sourceFiles:['ui.js']},interfaceBlueprint:blueprint}));
  const first=runIncrementalQa({root,manifest,cacheFile});assert.equal(first.interfaceBlueprintQa.pass,true);assert.equal(first.interfaceBlueprintQa.runtimeVerified,false);
  assert.equal(runIncrementalQa({root,manifest,cacheFile}).cached,true);
  fs.writeFileSync(path.join(root,'ui.js'),'function openMenu(){return false;}');
  assert.throws(()=>runIncrementalQa({root,manifest,cacheFile}),/CONTROL_SOURCE_UNPROVEN/);
});

test('tutorial bindings outside the control handler invalidate cached interface QA when their source changes',t=>{
  const root=repo();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const ui='function openMenu(){return true;}',tutorial='function finishTutorial(){return 1;}';
  fs.writeFileSync(path.join(root,'ui.js'),ui);fs.writeFileSync(path.join(root,'tutorial.js'),tutorial);
  const blueprint={version:1,designFingerprint:'scene-plan',viewport:{width:390,height:844,safeTop:0,safeBottom:0},entryId:'play',
    screens:[{id:'play',role:'GAMEPLAY',modal:false,scrollable:false,controls:[{id:'action',action:'learn',feedback:'show progress',enabledWhen:'first play',rect:{x:0,y:0,width:48,height:48},binding:{path:'ui.js',symbol:'openMenu',sourceEvidence:ui}}]}],transitions:[],
    playerTasks:[{id:'first',friction:'first action unclear',patternId:'ORIGINAL',adaptation:'show existing objective',from:'play',to:'play',controlId:'action',maxNavigationSteps:0,retainedContext:['objective'],failureRecovery:'retry',runtimeCheck:'tap and observe'}],
    experienceScenarios:[{id:'learn',designRef:'FIRST_PLAY_AND_TUTORIAL',kind:'TUTORIAL',screenId:'play',controlId:'action',entryCondition:'new save',inputs:['tap action'],expectedState:'first progress',expectedFeedback:'hint ends',failureRecovery:'retry same objective',skipPolicy:'keep objective',interruptionRecovery:'restore input',binding:{path:'tutorial.js',symbol:'finishTutorial',sourceEvidence:tutorial},runtimeVerified:false}]};
  const manifest=path.join(root,'manifest.json'),cacheFile=path.join(root,'cache.json');
  fs.writeFileSync(manifest,JSON.stringify({changedFiles:['a.js'],interfaceBlueprintContract:{required:true,designFingerprint:'scene-plan',sourceFiles:['ui.js','tutorial.js'],experienceScenarioContract:{required:true,designRefs:['FIRST_PLAY_AND_TUTORIAL']}},interfaceBlueprint:blueprint}));
  const first=runIncrementalQa({root,manifest,cacheFile});assert.equal(first.interfaceBlueprintQa.experienceRequests.length,1);
  assert.equal(runIncrementalQa({root,manifest,cacheFile}).cached,true);
  fs.writeFileSync(path.join(root,'tutorial.js'),'function finishTutorial(){return 0;}');
  assert.throws(()=>runIncrementalQa({root,manifest,cacheFile}),/EXPERIENCE_SOURCE_UNPROVEN/);
});

test('incremental QA validates only changed scope and caches PASS by content hash',()=>{
  const root=repo();
  const cache=path.join(root,'.cache','qa.json');
  fs.writeFileSync(path.join(root,'a.js'),'export const x = 2;\n','utf8');
  const first=runIncrementalQa({root,files:['a.js'],cacheFile:cache,namespace:'web:demo'});
  assert.equal(first.outcome,'PASS');
  assert.equal(first.cached,false);
  const second=runIncrementalQa({root,files:['a.js'],cacheFile:cache,namespace:'web:demo'});
  assert.equal(second.outcome,'PASS');
  assert.equal(second.cached,true);
  assert.equal(second.contentHash,first.contentHash);
  assert.equal(second.fullRegressionStillRequired,true);
});

test('content change invalidates cache key',()=>{
  const root=repo();
  const cache=path.join(root,'.cache','qa.json');
  let one=runIncrementalQa({root,files:['a.js'],cacheFile:cache,namespace:'web:demo'});
  fs.writeFileSync(path.join(root,'a.js'),'export const x = 3;\n','utf8');
  let two=runIncrementalQa({root,files:['a.js'],cacheFile:cache,namespace:'web:demo'});
  assert.notEqual(two.contentHash,one.contentHash);
  assert.equal(two.cached,false);
});

test('HTML inline JavaScript syntax fails closed before presentation or fan-in',()=>{
  const root=repo();
  const file=path.join(root,'index.html');
  fs.writeFileSync(file,'<!doctype html><html><body><script>function loadGame(){return 1}</script><script type="application/json">{"safe":true}</script></body></html>\n','utf8');
  const pass=runIncrementalQa({root,files:['index.html'],namespace:'web:fantasy-survival'});
  assert.equal(pass.outcome,'PASS');
  assert.ok(pass.checks[0].checks.includes('inline-script-syntax'));
  fs.writeFileSync(file,'<!doctype html><html><body><script>p.loot=o.loot&&typeof o.loot==="object"?{...o.loot}:{};for(const k of NEW_LOOT_KEYS)p.loot[k]=Math.max(0,Number(p.l /no_think)\ntry{const s=JSON.parse("{}");}catch(e){}</script></body></html>\n','utf8');
  assert.throws(
    ()=>runIncrementalQa({root,files:['index.html'],namespace:'web:fantasy-survival'}),
    /SyntaxError in index\.html#script-1/
  );
});

test('HTML script tag structure rejects a missing opening bracket before fan-in',()=>{
  const root=repo();
  const file=path.join(root,'index.html');
  fs.writeFileSync(file,'<!doctype html><html><body><script type="module" src="./render-performance.js"></script><script>function start(){return 1}</script></body></html>\n','utf8');
  const pass=runIncrementalQa({root,files:['index.html'],namespace:'web:cozy-island'});
  assert.equal(pass.outcome,'PASS');
  fs.writeFileSync(file,'<!doctype html><html><body>script type="module" src="./render-performance.js"></script><script>function start(){return 1}</script></body></html>\n','utf8');
  assert.throws(
    ()=>runIncrementalQa({root,files:['index.html'],namespace:'web:cozy-island'}),
    /markup script tag mismatch: index\.html:open=1:close=2/
  );
});

test('old v8 cached PASS cannot bypass the inline script syntax gate',()=>{
  const root=repo();
  const cache=path.join(root,'.cache','qa.json');
  const namespace='web:fantasy-survival';
  const relative='index.html';
  const broken='<!doctype html><html><body><script>function loadGame(){ const x=Number(value /no_think) try{return x}catch(e){return 0} }</script></body></html>\n';
  fs.writeFileSync(path.join(root,relative),broken,'utf8');
  const hash=crypto.createHash('sha256');
  for(const part of ['vibe2-incremental-qa-v8',namespace,'null','null','null','null',relative,Buffer.from(broken)])hash.update(part);
  const oldHash=hash.digest('hex');
  fs.mkdirSync(path.dirname(cache),{recursive:true});
  fs.writeFileSync(cache,JSON.stringify({version:6,entries:{[oldHash]:{outcome:'PASS',checks:[]}}}), 'utf8');
  assert.throws(
    ()=>runIncrementalQa({root,files:[relative],cacheFile:cache,namespace}),
    /SyntaxError in index\.html#script-1/
  );
});

test('manifest changed files resolve inside sourceRoot and causal replay stays plan-only without verified prepatch reproduction',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/demo');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'export const placed = 1;\n','utf8');
  fs.mkdirSync(path.join(sourceRoot,'qa'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'qa/placement.test.mjs'),'throw new Error("must not run without verified prepatch reproduction");\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{version:1,required:true,prePatchReproduced:false,nodeTestTargets:['qa/placement.test.mjs'],executable:false,mode:'PLAN_ONLY',status:'NO_VERIFIED_PREPATCH_REPRODUCTION'}}}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:demo'});
  assert.deepEqual(result.changedFiles,['web-games/demo/index.js']);
  assert.equal(result.causalReplay.status,'PLAN_ONLY');
  assert.equal(result.causalReplay.executed,false);
  assert.equal(result.fullRegressionStillRequired,true);
});

test('causal replay executes supported node tests only after verified prepatch reproduction',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'qa'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'export const placed = 2;\n','utf8');
  fs.writeFileSync(path.join(sourceRoot,'qa/placement.test.mjs'),[
    "import test from 'node:test';",
    "import assert from 'node:assert/strict';",
    "test('same placement scenario clears after patch',()=>assert.equal(2,2));"
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{version:1,required:true,prePatchReproduced:true,nodeTestTargets:['qa/placement.test.mjs'],executable:true,mode:'NODE_TEST_TARGETS',status:'READY_FOR_POSTPATCH_REPLAY',identicalOrEquivalentInputStateRequired:true}}}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:demo'});
  assert.equal(result.causalReplay.status,'EXECUTED_PASS');
  assert.equal(result.causalReplay.executed,true);
  assert.equal(result.causalReplay.targets[0].target,'web-games/demo/qa/placement.test.mjs');
  assert.equal(result.causalReplay.canonicalQaStillRequired,true);
});

test('static multiplayer completion needs no client harness and rechecks unchanged-list dependencies',()=>{
  const root=repo(),sourceRoot='roblox-games/demo';
  const write=(relative,text)=>{const file=path.join(root,relative);fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,text);};
  write(sourceRoot+'/game.json','{"version":1}');
  write(sourceRoot+'/server/Game.server.luau','local participants=Players:GetPlayers()\nremote:FireAllClients("MULTIPLAYER_SYNC",{ParticipantCount=#participants})');
  write(sourceRoot+'/client/Game.client.luau','remote.OnClientEvent:Connect(function(kind,payload) if kind=="MULTIPLAYER_SYNC" then local n=payload.ParticipantCount end end)');
  const manifest=path.join(root,'manifest.json'),cacheFile=path.join(root,'cache.json');
  write('manifest.json',JSON.stringify({target:'roblox',gameId:'demo',sourceRoot,changedFiles:['game.json'],
    exploration:{editContract:{gameRepair:{required:true,originalScenarioReplay:{required:false},invariants:{required:false},
      multiplayerLifecycle:{required:true,verificationScope:'STATIC_CODE_CONTRACT',testTargets:['qa/missing-two-client-runtime.test.mjs']}}}}}));
  const first=runIncrementalQa({root,manifest,cacheFile});
  assert.equal(first.gameRepairQa.multiplayerLifecycle,'PASS_STATIC_CODE_CONTRACT');
  assert.equal(first.gameRepairQa.multiplayerSourceContract.actualMultiplayerPlayVerified,false);
  assert.equal(first.gameRepairQa.multiplayerResults.length,0);
  write(sourceRoot+'/client/Game.client.luau','print("sync removed")');
  const second=runIncrementalQa({root,manifest,cacheFile});
  assert.equal(second.cached,false);
  assert.equal(second.gameRepairQa.multiplayerLifecycle,'STATIC_CODE_REPAIR_REQUIRED');
  assert.equal(second.gameRepairQa.multiplayerSourceContract.checks.clientReceive,false);
});

test('game repair QA accepts autonomous two-client harness evidence without owner participation',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'qa'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'export const repaired = true;\n','utf8');
  for(const file of ['scenario.test.mjs','invariant.test.mjs','multiplayer.test.mjs']){
    fs.writeFileSync(path.join(sourceRoot,'qa',file),[
      "import test from 'node:test';",
      "import assert from 'node:assert/strict';",
      `test('${file}',()=>assert.equal(true,true));`
    ].join('\n')+'\n','utf8');
  }
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{
      causalReplay:{version:2,required:true,prePatchReproduced:true,nodeTestTargets:['qa/scenario.test.mjs'],executable:true,mode:'NODE_TEST_TARGETS',status:'READY_FOR_POSTPATCH_REPLAY'},
      gameRepair:{
        version:1,required:true,failureStage:'WEB_RUNTIME',failureSignature:'multiplayer-sync-bug',
        prePatchReproduced:true,responsibleSystem:'NETWORK_SYNC',responsibleFiles:['index.js'],
        revisions:{lastKnownGoodRevision:'good',firstBrokenRevision:'broken',currentRevision:'current'},
        originalScenarioReplay:{required:true},
        invariants:{required:true,testTargets:['qa/invariant.test.mjs']},
        saveMigration:{required:false,testTargets:[]},
        multiplayerLifecycle:{
          required:true,minimumPlayers:2,userAssistanceRequired:false,testTargets:['qa/multiplayer.test.mjs'],
          automation:{
            required:true,minimumSyntheticOrRealClients:2,
            machineDrivenScenarios:['TWO_CLIENT_JOIN_AND_READY','ONE_CLIENT_REJOIN','LATE_JOIN_STATE_RECONCILIATION','AUTHORITATIVE_DAMAGE_REWARD_SAVE_AND_PROGRESS_SYNC'],
            actualPlatformRuntimeEvidenceRequiredBeforePlatformSpecificMultiplayerPass:true
          }
        },
        repeatCount:3,repairMode:'ROOT_CAUSE_MODE'
      }
    }}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:autonomous-multiplayer'});
  assert.equal(result.gameRepairQa.originalScenarioReplay,'PASS');
  assert.equal(result.gameRepairQa.invariants,'PASS');
  assert.equal(result.gameRepairQa.multiplayerLifecycle,'PASS_AUTOMATED_HARNESS');
  assert.equal(result.gameRepairQa.multiplayerAutomation.userAssistanceRequired,false);
  assert.equal(result.gameRepairQa.multiplayerAutomation.minimumSyntheticOrRealClients,2);
  assert.equal(result.gameRepairQa.repairMode,'ROOT_CAUSE_MODE');
  assert.equal(result.gameRepairQa.readyForFanIn,true);
});

test('multiplayer repair stays unverified when autonomous harness evidence is missing',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'qa'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'export const repaired = true;\n','utf8');
  for(const file of ['scenario.test.mjs','invariant.test.mjs']){
    fs.writeFileSync(path.join(sourceRoot,'qa',file),[
      "import test from 'node:test';",
      "import assert from 'node:assert/strict';",
      `test('${file}',()=>assert.equal(true,true));`
    ].join('\n')+'\n','utf8');
  }
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{
      causalReplay:{version:2,required:true,prePatchReproduced:true,nodeTestTargets:['qa/scenario.test.mjs'],executable:true,mode:'NODE_TEST_TARGETS'},
      gameRepair:{
        version:1,required:true,
        originalScenarioReplay:{required:true},
        invariants:{required:true,testTargets:['qa/invariant.test.mjs']},
        saveMigration:{required:false,testTargets:[]},
        multiplayerLifecycle:{
          required:true,minimumPlayers:2,userAssistanceRequired:false,testTargets:[],
          automation:{required:true,minimumSyntheticOrRealClients:2,machineDrivenScenarios:['TWO_CLIENT_JOIN_AND_READY']}
        }
      }
    }}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:multiplayer-missing-harness'});
  assert.equal(result.gameRepairQa.multiplayerLifecycle,'PENDING_AUTONOMOUS_HARNESS_EVIDENCE');
  assert.equal(result.gameRepairQa.multiplayerAutomation.userAssistanceRequired,false);
  assert.equal(result.gameRepairQa.readyForFanIn,false);
  assert.equal(result.outcome,'PASS');
});

test('declared executable causal replay fails closed when the replay target is missing',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/demo');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'export const placed = 2;\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{version:1,required:true,prePatchReproduced:true,nodeTestTargets:['qa/missing.test.mjs'],executable:true,mode:'NODE_TEST_TARGETS'}}}
  },null,2));
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:demo'}),/CAUSAL_REPLAY_TARGET_MISSING/);
});
test('architecture drift observes large responsibility growth without hard rejecting the candidate',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/drift-demo');
  fs.mkdirSync(sourceRoot,{recursive:true});
  const huge='score+=1;'.repeat(1100);
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><script>let score=0; function updateWorld(){ '+huge+' } requestAnimationFrame(updateWorld);</script></body></html>\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/drift-demo',changedFiles:['index.html'],
    exploration:{responsibleFiles:['index.html'],editContract:{architectureSnapshot:{
      version:1,nodeCount:1,edgeCount:0,maxFunctionBodyBytes:100,maxCallsPerFunction:0,maxCalledByPerFunction:0,maxStateWritesPerFunction:1,maxSystemsPerFunction:1,multiWriterStateCount:0,stateWriterLinkCount:1,multiOwnerStorageKeyCount:0,storageOwnerLinkCount:0,timerFunctionCount:0,eventBindingCount:0,largeFunctionCount:0,broadSystemFunctionCount:0
    },causalReplay:{required:false,executable:false,mode:'PLAN_ONLY'}}}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:drift-demo'});
  assert.equal(result.outcome,'PASS');
  assert.equal(result.architectureDrift.status,'ANALYZED');
  assert.ok(result.architectureDrift.signals.includes('GOD_FUNCTION_GROWTH'));
  assert.equal(result.architectureDrift.riskLevel,'MEDIUM');
  assert.equal(result.architectureDrift.focusedReviewRequired,true);
  assert.equal(result.architectureDrift.hardReject,false);
  assert.equal(result.fullRegressionStillRequired,true);
});

test('architecture drift remains low for a bounded responsibility-preserving patch and is cached with QA evidence',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/stable-demo');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><script>let score=0; function updateScore(){ score+=1; }</script></body></html>\n','utf8');
  const manifest=path.join(root,'manifest.json');
  const cache=path.join(root,'.cache','stable.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/stable-demo',changedFiles:['index.html'],
    exploration:{responsibleFiles:['index.html'],editContract:{architectureSnapshot:{
      version:1,nodeCount:1,edgeCount:0,maxFunctionBodyBytes:80,maxCallsPerFunction:0,maxCalledByPerFunction:0,maxStateWritesPerFunction:1,maxSystemsPerFunction:1,multiWriterStateCount:0,stateWriterLinkCount:1,multiOwnerStorageKeyCount:0,storageOwnerLinkCount:0,timerFunctionCount:0,eventBindingCount:0,largeFunctionCount:0,broadSystemFunctionCount:0
    },causalReplay:{required:false,executable:false,mode:'PLAN_ONLY'}}}
  },null,2));
  const first=runIncrementalQa({root,manifest,namespace:'web:stable-demo',cacheFile:cache});
  const second=runIncrementalQa({root,manifest,namespace:'web:stable-demo',cacheFile:cache});
  assert.equal(first.architectureDrift.riskLevel,'LOW');
  assert.equal(first.architectureDrift.hardReject,false);
  assert.equal(second.cached,true);
  assert.equal(second.architectureDrift.riskLevel,'LOW');
});
test('invalid JS fails fast before full regression',()=>{
  const root=repo();
  fs.writeFileSync(path.join(root,'a.js'),'export const = ;\n','utf8');
  assert.throws(()=>runIncrementalQa({root,files:['a.js'],namespace:'web:demo'}));
});

test('conflict markers fail fast',()=>{
  const root=repo();
  fs.writeFileSync(path.join(root,'a.js'),'<<<<<<< ours\nconst a=1;\n=======\nconst a=2;\n>>>>>>> theirs\n','utf8');
  assert.throws(()=>runIncrementalQa({root,files:['a.js'],namespace:'web:demo'}),/conflict marker/);
});


test('Roblox asset adaptation accepts articulated Animator motion with blend and speed sync',()=> {
  const root=repo();
  const sourceRoot=path.join(root,'roblox-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'client'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client/Visual.client.luau'),[
    'local RunService = game:GetService("RunService")',
    'local Lighting = game:GetService("Lighting")',
    'local character = Instance.new("Model")',
    'character.Name = "EnemyCharacter"',
    'local humanoid = Instance.new("Humanoid")',
    'humanoid.Parent = character',
    'local animator = Instance.new("Animator")',
    'animator.Parent = humanoid',
    'local rootPart = Instance.new("Part")',
    'rootPart.Name = "HumanoidRootPart"',
    'rootPart.Parent = character',
    'local torso = Instance.new("MeshPart")',
    'torso.Name = "UpperTorso"',
    'torso.Material = Enum.Material.SmoothPlastic',
    'torso.Color = Color3.fromRGB(80,110,145)',
    'torso.Parent = character',
    'local arm = Instance.new("MeshPart")',
    'arm.Name = "RightUpperArm"',
    'arm.Parent = character',
    'local leg = Instance.new("MeshPart")',
    'leg.Name = "RightUpperLeg"',
    'leg.Parent = character',
    'local shoulder = Instance.new("Motor6D")',
    'shoulder.Name = "RightShoulder"',
    'shoulder.Part0 = torso',
    'shoulder.Part1 = arm',
    'shoulder.Parent = torso',
    'local hip = Instance.new("Motor6D")',
    'hip.Name = "RightHip"',
    'hip.Part0 = torso',
    'hip.Part1 = leg',
    'hip.Parent = torso',
    'local animation = Instance.new("Animation")',
    'animation.AnimationId = "rbxassetid://1"',
    'local animationTrack = animator:LoadAnimation(animation)',
    'animationTrack:Play(0.15)',
    'animationTrack:AdjustWeight(1, 0.15)',
    'animationTrack:AdjustSpeed(math.max(0.5, humanoid.WalkSpeed / 16))',
    'local weaponEquipment = Instance.new("MeshPart")',
    'weaponEquipment.Name = "SwordEquipment"',
    'weaponEquipment.Material = Enum.Material.Metal',
    'weaponEquipment.Parent = character',
    'local terrainEnvironment = Instance.new("MeshPart")',
    'terrainEnvironment.Name = "TerrainRockEnvironment"',
    'terrainEnvironment.Material = Enum.Material.Slate',
    'terrainEnvironment.Color = Color3.fromRGB(54,68,82)',
    'terrainEnvironment.Parent = workspace',
    'local hud = Instance.new("ScreenGui")',
    'hud.Name = "ExtraUiDomain"',
    'local impactVfx = Instance.new("ParticleEmitter")',
    'impactVfx.Name = "ImpactVfx"',
    'impactVfx.Parent = terrainEnvironment',
    'Lighting.Brightness = 2',
    'RunService.RenderStepped:Connect(function(dt)',
    '  rootPart.CFrame = rootPart.CFrame * CFrame.new(0, 0, -dt)',
    '  shoulder.Transform = CFrame.Angles(math.sin(os.clock()*8)*0.15, 0, 0)',
    '  hip.Transform = CFrame.Angles(-math.sin(os.clock()*8)*0.12, 0, 0)',
    '  weaponEquipment.Orientation = weaponEquipment.Orientation + Vector3.new(0, dt * 8, 0)',
    'end)'
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'roblox-games/demo',
    target:'roblox',
    changedFiles:['client/Visual.client.luau'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',runtimeChecks:['golden-scene-runtime'],authorityExpanded:false}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'roblox:articulated-motion'});
  assert.equal(result.presentationQa.status,'STATIC_PASS');
  assert.equal(result.presentationQa.pass,'ASSET_ADAPTATION');
  for(const check of [
    'ROBLOX_CHARACTER_ARTICULATION','ROBLOX_CHARACTER_ANIMATOR','ROBLOX_CHARACTER_JOINT_MOTION',
    'ROBLOX_CHARACTER_BLEND','ROBLOX_CHARACTER_SPEED_SYNC','ROBLOX_NO_WELD_ONLY_ARTICULATED_BODY',
    'ROBLOX_NO_ROOT_ONLY_MANNEQUIN_MOTION'
  ])assert.equal(result.presentationQa.checks.find(row=>row.name===check)?.pass,true,check);
  assert.equal(result.presentationQa.runtimeStillRequired,true);
});

test('Roblox asset adaptation hard fails a welded root-only humanoid mannequin',()=> {
  const root=repo();
  const sourceRoot=path.join(root,'roblox-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'server'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'server/Game.server.luau'),[
    'local RunService = game:GetService("RunService")',
    'local function humanoidFigure()',
    '  local character = Instance.new("Model")',
    '  character.Name = "EnemyNPCCharacter"',
    '  local rootPart = Instance.new("Part")',
    '  rootPart.Name = "HumanoidRootPart"',
    '  rootPart.Parent = character',
    '  local torso = Instance.new("Part")',
    '  torso.Name = "Torso"',
    '  torso.Material = Enum.Material.SmoothPlastic',
    '  torso.Color = Color3.fromRGB(90,110,130)',
    '  torso.Parent = character',
    '  local arm = Instance.new("Part")',
    '  arm.Name = "RightArm"',
    '  arm.Parent = character',
    '  local leg = Instance.new("Part")',
    '  leg.Name = "RightLeg"',
    '  leg.Parent = character',
    '  local armWeld = Instance.new("WeldConstraint")',
    '  armWeld.Part0 = torso',
    '  armWeld.Part1 = arm',
    '  armWeld.Parent = arm',
    '  local legWeld = Instance.new("WeldConstraint")',
    '  legWeld.Part0 = torso',
    '  legWeld.Part1 = leg',
    '  legWeld.Parent = leg',
    '  local weaponEquipment = Instance.new("MeshPart")',
    '  weaponEquipment.Name = "SwordEquipment"',
    '  weaponEquipment.Material = Enum.Material.Metal',
    '  weaponEquipment.Parent = character',
    '  local terrainEnvironment = Instance.new("MeshPart")',
    '  terrainEnvironment.Name = "DungeonTerrainEnvironment"',
    '  terrainEnvironment.Material = Enum.Material.Slate',
    '  terrainEnvironment.Parent = workspace',
    '  RunService.Heartbeat:Connect(function(dt)',
    '    rootPart.CFrame = rootPart.CFrame * CFrame.new(0,0,-dt)',
    '  end)',
    '  return character',
    'end',
    'humanoidFigure()'
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'roblox-games/demo',target:'roblox',changedFiles:['server/Game.server.luau'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false}
  },null,2));
  assert.throws(
    ()=>runIncrementalQa({root,manifest,namespace:'roblox:mannequin-root-only'}),
    /CHARACTER_MOTION_MANNEQUIN/
  );
});

test('Roblox asset adaptation fails when a required core visual domain is missing regardless of extra domains',()=> {
  const root=repo();
  const sourceRoot=path.join(root,'roblox-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'client'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client/Visual.client.luau'),[
    'local RunService = game:GetService("RunService")',
    'local character = Instance.new("Model")',
    'local enemyBody = Instance.new("MeshPart")',
    'enemyBody.Name = "EnemyCreatureBody"',
    'enemyBody.Material = Enum.Material.SmoothPlastic',
    'enemyBody.Color = Color3.fromRGB(80,110,145)',
    'enemyBody.Parent = character',
    'local terrainEnvironment = Instance.new("MeshPart")',
    'terrainEnvironment.Name = "TerrainRockEnvironment"',
    'terrainEnvironment.Material = Enum.Material.Slate',
    'terrainEnvironment.Parent = workspace',
    'local hud = Instance.new("ScreenGui")',
    'local impactVfx = Instance.new("ParticleEmitter")',
    'impactVfx.Parent = terrainEnvironment',
    'RunService.RenderStepped:Connect(function(dt)',
    '  enemyBody.CFrame = enemyBody.CFrame * CFrame.Angles(0, dt * 0.4, 0)',
    'end)'
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'roblox-games/demo',target:'roblox',changedFiles:['client/Visual.client.luau'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false}
  },null,2));
  assert.throws(
    ()=>runIncrementalQa({root,manifest,namespace:'roblox:missing-core-domain'}),
    /ROBLOX_VISUAL_DOMAIN_WEAPON_EQUIPMENT/
  );
});

test('Roblox asset adaptation requires an actual transform mutation, not only a motion driver token',()=> {
  const root=repo();
  const sourceRoot=path.join(root,'roblox-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'client'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client/Visual.client.luau'),[
    'local RunService = game:GetService("RunService")',
    'local character = Instance.new("Model")',
    'local enemyBody = Instance.new("MeshPart")',
    'enemyBody.Name = "EnemyBody"',
    'local weaponEquipment = Instance.new("MeshPart")',
    'weaponEquipment.Name = "SwordEquipment"',
    'local terrainEnvironment = Instance.new("MeshPart")',
    'terrainEnvironment.Name = "TerrainEnvironment"',
    'enemyBody.Material = Enum.Material.SmoothPlastic',
    'enemyBody.Color = Color3.fromRGB(80,110,145)',
    'RunService.RenderStepped:Connect(function()',
    '  enemyBody.Color = Color3.fromRGB(82,112,148)',
    'end)'
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'roblox-games/demo',target:'roblox',changedFiles:['client/Visual.client.luau'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false}
  },null,2));
  assert.throws(
    ()=>runIncrementalQa({root,manifest,namespace:'roblox:driver-without-transform'}),
    /ROBLOX_NATIVE_TRANSFORM_MUTATION/
  );
});

test('Roblox asset adaptation rejects a single primitive even when names mimic every required core domain',()=> {
  const root=repo();
  const sourceRoot=path.join(root,'roblox-games/demo');
  fs.mkdirSync(path.join(sourceRoot,'client'),{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'client/Visual.client.luau'),[
    'local RunService = game:GetService("RunService")',
    'local characterEnemy = Instance.new("Part")',
    'characterEnemy.Name = "CharacterEnemy"',
    'local weaponEquipment = characterEnemy',
    'local terrainEnvironment = characterEnemy',
    'characterEnemy.Material = Enum.Material.Metal',
    'characterEnemy.Color = Color3.fromRGB(80,110,145)',
    'RunService.RenderStepped:Connect(function(dt)',
    '  characterEnemy.CFrame = characterEnemy.CFrame * CFrame.Angles(0, dt, 0)',
    'end)'
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'roblox-games/demo',target:'roblox',changedFiles:['client/Visual.client.luau'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',authorityExpanded:false}
  },null,2));
  assert.throws(
    ()=>runIncrementalQa({root,manifest,namespace:'roblox:single-primitive'}),
    /NO_SINGLE_PRIMITIVE_PLACEHOLDER/
  );
});

test('presentation living motion static QA requires continuous smooth motion signals',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/presentation-motion');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),[
    '<!doctype html><html><body><canvas id="game"></canvas><script>',
    'let speed=0,rotation=0,idle=0;',
    'function update(){ speed += (1-speed)*0.08; rotation += (0-rotation)*0.1; idle=Math.sin(performance.now()*0.002); requestAnimationFrame(update); }',
    'requestAnimationFrame(update);',
    '</script></body></html>'
  ].join('\n'),'utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/presentation-motion',
    changedFiles:['index.html'],
    presentationQuality:{
      required:true,pass:'LIVING_MOTION',
      runtimeChecks:['idle-walk-run-or-equivalent-runtime-continuity'],
      authorityExpanded:false
    }
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:presentation-motion'});
  assert.equal(result.presentationQa.status,'STATIC_PASS');
  assert.equal(result.presentationQa.pass,'LIVING_MOTION');
  assert.equal(result.presentationQa.runtimeStillRequired,true);
  assert.equal(result.presentationQa.gameplaySemanticsPreservationRequired,true);
});

test('presentation audio static QA fails closed when controls and unlock path are missing',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/presentation-audio');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.html'),'<!doctype html><html><body><script>const music="silent";</script></body></html>\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/presentation-audio',
    changedFiles:['index.html'],
    presentationQuality:{required:true,pass:'AUDIO_FEEL',runtimeChecks:['audio-unlock-runtime'],authorityExpanded:false}
  },null,2));
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:presentation-audio'}),/PRESENTATION_STATIC_QA_FAILED:AUDIO_FEEL/);
});


test('incremental QA failure signatures are stable without claiming root cause',()=>{
  assert.equal(incrementalQaFailureSignature(new Error('SyntaxError in index.js: bad token')),'SYNTAX_ERROR');
  assert.equal(incrementalQaFailureSignature(new Error('merge conflict marker: index.html')),'MERGE_CONFLICT_MARKER');
  assert.equal(incrementalQaFailureSignature(new Error('changed file missing: index.html')),'CHANGED_FILE_MISSING');
  assert.match(incrementalQaFailureSignature(new Error('PRESENTATION_STATIC_QA_FAILED:LIVING_MOTION:IDLE_REQUIRED')),/^PRESENTATION_STATIC_QA_FAILED/);
});


test('diagnostic causal replay passes only when the exact prepatch issue disappears and carries conservative responsibility evidence',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/diagnostic-demo');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'let timer=setInterval(()=>{},1000); clearInterval(timer);\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/diagnostic-demo',
    changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{
      version:2,required:true,prePatchReproduced:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
      status:'READY_FOR_POSTPATCH_DIAGNOSTIC_RESCAN',
      diagnosticType:'INTERVAL_CLEANUP_RISK',diagnosticFile:'index.js',
      verifiedResponsibleSystem:'GAME_RUNTIME',identicalOrEquivalentInputStateRequired:true
    }}}
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:diagnostic-demo'});
  assert.equal(result.causalReplay.status,'EXECUTED_PASS');
  assert.equal(result.causalReplay.executed,true);
  assert.equal(result.causalReplay.prePatchReproduced,true);
  assert.equal(result.causalReplay.verificationMode,'DIAGNOSTIC_EXACT_TYPE_FILE_RESCAN');
  assert.equal(result.causalReplay.verifiedResponsibleSystem,'GAME_RUNTIME');
  assert.equal(result.causalReplay.targets[0].target,'diagnostic:INTERVAL_CLEANUP_RISK:index.js');
  assert.equal(result.causalReplay.canonicalQaStillRequired,true);
});

test('diagnostic causal replay fails closed when the exact issue remains after patch',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/diagnostic-still-broken');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'index.js'),'setInterval(()=>{},1000);\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/diagnostic-still-broken',
    changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{
      version:2,required:true,prePatchReproduced:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
      status:'READY_FOR_POSTPATCH_DIAGNOSTIC_RESCAN',
      diagnosticType:'INTERVAL_CLEANUP_RISK',diagnosticFile:'index.js',
      verifiedResponsibleSystem:'GAME_RUNTIME'
    }}}
  },null,2));
  let replayError=null;
  try{runIncrementalQa({root,manifest,namespace:'web:diagnostic-still-broken'});}catch(error){replayError=error;}
  assert.ok(replayError);
  assert.match(replayError.message,/CAUSAL_REPLAY_DIAGNOSTIC_STILL_PRESENT:INTERVAL_CLEANUP_RISK:index\.js/);
  assert.equal(replayError.causalReplay.status,'EXECUTED_FAIL');
  assert.equal(replayError.causalReplay.executed,true);
  assert.equal(replayError.causalReplay.prePatchReproduced,true);
  assert.equal(replayError.causalReplay.verifiedResponsibleSystem,null);
  assert.equal(replayError.causalReplay.targets[0].outcome,'STILL_PRESENT_AFTER_PATCH');
  assert.equal(replayError.causalReplay.canonicalQaStillRequired,true);
  assert.match(
    incrementalQaFailureSignature(new Error('CAUSAL_REPLAY_DIAGNOSTIC_STILL_PRESENT:INTERVAL_CLEANUP_RISK:index.js')),
    /^CAUSAL_REPLAY_DIAGNOSTIC_STILL_PRESENT/
  );
});

test('continuous worker persists responsible-system evidence only from a verified causal replay pass',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  assert.ok(workflow.includes('VIBE2_CAUSAL_REPLAY_VERIFIED_RESPONSIBLE_SYSTEM='));
  assert.ok(workflow.includes('causal_replay_verified_responsible_system='));
  assert.ok(workflow.includes('IQA_CAUSAL_REPLAY_VERIFIED_RESPONSIBLE_SYSTEM'));
  assert.ok(workflow.includes('independent-qa-verified-responsible-system:'));
  assert.ok(workflow.includes("clean(process.env.IQA_CAUSAL_REPLAY_STATUS)==='EXECUTED_PASS'"));
  assert.ok(workflow.includes("clean(process.env.IQA_CAUSAL_REPLAY_EXECUTED).toUpperCase()==='YES'"));
  assert.ok(workflow.includes("clean(process.env.IQA_CAUSAL_REPLAY_PREPATCH_REPRODUCED).toUpperCase()==='YES'"));
});


test('specialized focused QA verifies structural evidence but never emits final learning markers',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/story-specialized');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'game.js'),[
    "const story={stage:'OPENING',state:{}};",
    "function advanceStory(event){ if(event.cause&&event.prerequisite){ story.stage='EARLY'; story.state.lastEvent=event.id; } }",
    "const questGraph={quests:[{id:'q1',objective:'find',prerequisite:'story:EARLY',complete:false,consequence:'unlock'}]};",
    "function completeQuest(q){ q.complete=true; return q.consequence; }"
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/story-specialized',
    target:'web',
    changedFiles:['game.js'],
    specializedVerificationRequest:{
      version:1,required:true,target:'web',nativeRuntimeRequired:false,focusedQaRequired:true,
      markerOnlyPassForbidden:true,requestAuthority:'VERIFICATION_REQUEST_ONLY_NOT_PASS',
      requestedMarkers:['VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS','VERIFIED_QUEST_GRAPH_PASS']
    }
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:story-specialized'});
  assert.equal(result.outcome,'PASS');
  assert.equal(result.specializedVerificationQa.status,'FOCUSED_STATIC_PASS');
  assert.equal(result.specializedVerificationQa.results.VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS.pass,true);
  assert.equal(result.specializedVerificationQa.results.VERIFIED_QUEST_GRAPH_PASS.pass,true);
  assert.deepEqual(result.specializedVerificationQa.finalVerifiedMarkers,[]);
  assert.equal(result.specializedVerificationQa.finalMarkerAuthority,'FAN_IN_ONLY');
  assert.equal(result.specializedVerificationQa.fullRegressionStillRequired,true);
});

test('missing specialized structural evidence blocks learning promotion without failing game incremental QA',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/missing-world-evidence');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'game.js'),'export const score = 1;\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/missing-world-evidence',
    target:'web',
    changedFiles:['game.js'],
    specializedVerificationRequest:{
      version:1,required:true,target:'web',nativeRuntimeRequired:false,focusedQaRequired:true,
      requestedMarkers:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS']
    }
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:missing-world-evidence'});
  assert.equal(result.outcome,'PASS');
  assert.equal(result.specializedVerificationQa.status,'FOCUSED_STATIC_NOT_VERIFIED');
  assert.deepEqual(result.specializedVerificationQa.failedMarkers,['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS']);
  assert.equal(result.specializedVerificationQa.learningPromotionBlocked,true);
  assert.equal(result.specializedVerificationQa.gameReleaseBlockedBySpecializedQa,false);
  assert.deepEqual(result.specializedVerificationQa.finalVerifiedMarkers,[]);
});


test('grounded graphics replacement survives candidate source and incremental QA',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/grounded-graphics');
  fs.mkdirSync(sourceRoot,{recursive:true});
  const source=[
    '#menuGlow { background-image:url("hero.png"); box-shadow:0 0 8px #fff; }',
    '.weapon-visual { background-image:url("sword.png"); }',
    '.sprite-atlas { background-image:url("atlas.png"); }',
    '.forest-environment { background:linear-gradient(#123,#234); }',
    '/* style lock palette player weapon background forest */'
  ].join('\n')+'\n';
  fs.writeFileSync(path.join(sourceRoot,'style.css'),source,'utf8');
  const manifest=path.join(root,'manifest.json');
  const contract={
    required:true,
    adaptiveCount:{minimumActual:1,maximumActual:60},
    surfaces:['MENU'],
    reuseModes:['ADAPT_RESTYLE_AND_RETARGET'],
    beforeAfterEvidenceRequired:true
  };
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/grounded-graphics',
    target:'web',
    changedFiles:['style.css'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',graphicsReplacement:contract},
    graphicsReplacementReport:{
      actualCount:1,
      changedSurfaces:['MENU'],
      reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],
      replacementEvidence:[{
        surface:'MENU',
        path:'style.css',
        bindingKey:'menuGlow',
        reuseMode:'ADAPT_RESTYLE_AND_RETARGET',
        sourceEvidence:'#menuGlow { background-image:url("hero.png"); box-shadow:0 0 8px #fff; }'
      }],
      before:'plain menu',
      after:'grounded menu visual'
    },
    graphicsReplacementValidation:{
      required:true,pass:true,reason:'GRAPHICS_REPLACEMENT_REPORT_VALID',groundedCount:1
    }
  },null,2));
  const result=runIncrementalQa({root,manifest,namespace:'web:grounded-graphics'});
  assert.equal(result.outcome,'PASS');
  assert.equal(result.graphicsReplacementQa.status,'GROUNDED_PASS');
  assert.equal(result.graphicsReplacementQa.actualCount,1);
  assert.equal(result.graphicsReplacementQa.groundedCount,1);
});

test('incremental QA rejects graphics count inflation after source-worker validation',()=>{
  const root=repo();
  const sourceRoot=path.join(root,'web-games/grounded-graphics-inflated');
  fs.mkdirSync(sourceRoot,{recursive:true});
  fs.writeFileSync(path.join(sourceRoot,'style.css'),[
    '#menuGlow { background-image:url("hero.png"); box-shadow:0 0 8px #fff; }',
    '.weapon-visual { background-image:url("sword.png"); }',
    '.sprite-atlas { background-image:url("atlas.png"); }',
    '.forest-environment { background:linear-gradient(#123,#234); }',
    '/* style lock palette player weapon background forest */'
  ].join('\n')+'\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:'web-games/grounded-graphics-inflated',
    target:'web',
    changedFiles:['style.css'],
    presentationQuality:{required:true,pass:'ASSET_ADAPTATION',graphicsReplacement:{
      required:true,
      adaptiveCount:{minimumActual:1,maximumActual:60},
      surfaces:['MENU'],
      reuseModes:['ADAPT_RESTYLE_AND_RETARGET'],
      beforeAfterEvidenceRequired:true
    }},
    graphicsReplacementReport:{
      actualCount:2,
      changedSurfaces:['MENU'],
      reuseModesUsed:['ADAPT_RESTYLE_AND_RETARGET'],
      replacementEvidence:[{
        surface:'MENU',
        path:'style.css',
        bindingKey:'menuGlow',
        reuseMode:'ADAPT_RESTYLE_AND_RETARGET',
        sourceEvidence:'#menuGlow { background-image:url("hero.png"); box-shadow:0 0 8px #fff; }'
      }],
      before:'plain menu',
      after:'grounded menu visual'
    },
    graphicsReplacementValidation:{
      required:true,pass:true,reason:'GRAPHICS_REPLACEMENT_REPORT_VALID',groundedCount:2
    }
  },null,2));
  assert.throws(
    ()=>runIncrementalQa({root,manifest,namespace:'web:grounded-graphics-inflated'}),
    /GRAPHICS_REPLACEMENT_GROUNDING_QA_FAILED:.*ACTUAL_COUNT_EQUALS_EVIDENCE/
  );
});


test('continuous worker and fan-in preserve grounded graphics proof instead of metadata-only PASS',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/vibe2-continuous-core.yml',import.meta.url),'utf8');
  const fanIn=fs.readFileSync(new URL('../tools/vibe2-fan-in-review.mjs',import.meta.url),'utf8');
  const sourceWorker=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.match(sourceWorker,/graphicsReplacementValidation:semanticDiffEnforcement\?\.graphicsReplacementReport/);
  assert.match(workflow,/graphicsReplacementReport/);
  assert.match(workflow,/graphicsReplacementValidation/);
  assert.match(workflow,/graphicsReplacementQa/);
  assert.match(workflow,/graphics-replacement-grounding:PASS:/);
  assert.match(fanIn,/graphicsReplacementGroundingFailures/);
  assert.match(fanIn,/graphics-replacement-source-worker-validation/);
  assert.match(fanIn,/graphics-replacement-incremental-qa/);
  assert.match(fanIn,/graphics-replacement-fan-in-gate:PASS/);
});


for(const scenario of ['missing','scan-limit','byte-limit','issue-limit','cached-target','cached-reference']){
  test(`diagnostic causal replay rejects incomplete or stale evidence: ${scenario}`,()=>{
    const root=repo();
    const sourceRoot='web-games/replay-integrity';
    const dir=path.join(root,sourceRoot);
    fs.mkdirSync(dir,{recursive:true});
    fs.writeFileSync(path.join(dir,'changed.js'),'export const changed=true;\n');
    const target=scenario==='cached-reference'?'index.html':'target.js';
    const targetPath=path.join(dir,target);
    fs.writeFileSync(targetPath,'const safe=true;\n');
    let diagnosticType='INTERVAL_CLEANUP_RISK';
    let expected=/CAUSAL_REPLAY_DIAGNOSTIC_NOT_FULLY_SCANNED/;
    if(scenario==='missing')fs.unlinkSync(targetPath);
    if(scenario==='scan-limit')for(let i=0;i<80;i++)fs.writeFileSync(path.join(dir,`a${String(i).padStart(3,'0')}.js`),'const safe=true;\n');
    if(scenario==='byte-limit')fs.writeFileSync(targetPath,' '.repeat(1_600_001)+'setInterval(()=>{},1000);\n');
    if(scenario==='issue-limit'){
      fs.writeFileSync(path.join(dir,'a.html'),Array.from({length:205},(_,i)=>`<script src="missing${i}.js"></script>`).join('\n'));
      fs.writeFileSync(targetPath,'setInterval(()=>{},1000);\n');
      expected=/CAUSAL_REPLAY_DIAGNOSTIC_STILL_PRESENT/;
    }
    if(scenario==='cached-reference'){
      diagnosticType='BROKEN_LOCAL_PATH';
      fs.writeFileSync(targetPath,'<script src="dependency.js"></script>\n');
      fs.writeFileSync(path.join(dir,'dependency.js'),'const safe=true;\n');
    }
    const manifest=path.join(root,'manifest.json');
    fs.writeFileSync(manifest,JSON.stringify({sourceRoot,changedFiles:['changed.js'],exploration:{editContract:{causalReplay:{
      required:true,prePatchReproduced:true,executable:true,mode:'DIAGNOSTIC_RESCAN',diagnosticType,diagnosticFile:target
    }}}}));
    const options={root,manifest,cacheFile:path.join(root,'cache.json')};
    if(scenario.startsWith('cached-')){
      assert.equal(runIncrementalQa(options).causalReplay.status,'EXECUTED_PASS');
      if(scenario==='cached-target')fs.writeFileSync(targetPath,'setInterval(()=>{},1000);\n');
      else fs.unlinkSync(path.join(dir,'dependency.js'));
      expected=/CAUSAL_REPLAY_DIAGNOSTIC_STILL_PRESENT/;
    }
    assert.throws(()=>runIncrementalQa(options),expected);
  });
}

// 변경 목록 밖 자산 소스 변동으로 오래된 성공 캐시가 재사용되면 안 된다.
test('asset source hashes are revalidated before cached incremental QA success',()=>{
  const root=repo();
  try{
    fs.mkdirSync(path.join(root,'assets'),{recursive:true});
    const relative='assets/presentation.js',content='export const style = 1;\n';
    fs.writeFileSync(path.join(root,relative),content);
    const manifest=path.join(root,'candidate.json'),cacheFile=path.join(root,'cache.json');
    const data={internalAssetSourceUsage:{selectedSourcePaths:[relative],selectedSourceHashes:[{path:relative,sha256:crypto.createHash('sha256').update(content).digest('hex')}],synchronization:{selectedSourceContentHashesRequired:true}}};
    fs.writeFileSync(manifest,JSON.stringify(data));
    const args={root,files:['a.js'],manifest,cacheFile};
    assert.equal(runIncrementalQa(args).outcome,'PASS');
    assert.equal(runIncrementalQa(args).cached,true);
    fs.writeFileSync(path.join(root,relative),'export const style = 2;\n');
    assert.throws(()=>runIncrementalQa(args),/INTERNAL_ASSET_SOURCE_HASH_MISMATCH/);
    data.internalAssetSourceUsage.selectedSourceHashes=[];
    fs.writeFileSync(manifest,JSON.stringify(data));
    assert.throws(()=>runIncrementalQa(args),/INTERNAL_ASSET_SOURCE_HASH_COVERAGE_MISMATCH/);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});



test('causal replay rejects a symlinked test that escapes its reserved game source',t=>{
  const root=repo();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const source=path.join(root,'web-games/demo'),other=path.join(root,'web-games/other/qa');
  fs.mkdirSync(path.join(source,'qa'),{recursive:true});fs.mkdirSync(other,{recursive:true});
  fs.writeFileSync(path.join(source,'index.js'),'export const placed=2;\n');
  const external=path.join(other,'outside.test.mjs');
  fs.writeFileSync(external,"import test from 'node:test'; test('wrong game',()=>{});\n");
  const link=path.join(source,'qa/escaped.test.mjs');
  fs.symlinkSync(path.relative(path.dirname(link),external),link);
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{required:true,prePatchReproduced:true,
      executable:true,mode:'NODE_TEST_TARGETS',nodeTestTargets:['qa/escaped.test.mjs']}}}}));
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:symlink-escape'}),
    /CAUSAL_REPLAY_TARGET_ESCAPED_SOURCE_ROOT/);
});

test('causal replay rejects a symlinked game source rooted outside the repository',t=>{
  const root=repo(),outside=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-replay-outside-'));
  t.after(()=>{fs.rmSync(root,{recursive:true,force:true});fs.rmSync(outside,{recursive:true,force:true});});
  fs.mkdirSync(path.join(root,'web-games'),{recursive:true});
  fs.mkdirSync(path.join(outside,'qa'),{recursive:true});
  fs.writeFileSync(path.join(outside,'index.js'),'export const placed=2;\n');
  fs.writeFileSync(path.join(outside,'qa/scenario.test.mjs'),"import test from 'node:test'; test('scenario',()=>{});\n");
  fs.symlinkSync(outside,path.join(root,'web-games/demo'),'dir');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({sourceRoot:'web-games/demo',changedFiles:['index.js'],
    exploration:{editContract:{causalReplay:{required:true,prePatchReproduced:true,
      executable:true,mode:'NODE_TEST_TARGETS',nodeTestTargets:['qa/scenario.test.mjs']}}}}));
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:source-escape'}),
    /CAUSAL_REPLAY_SOURCE_ROOT_ESCAPED_REPOSITORY/);
});

test('DOM diagnostic replay rejects silent optional chaining and callback substitution',()=>{
  const root=repo(),sourceRoot=path.join(root,'web-games/causal-button');
  const html='<html><body><button id="play" data-gameplay-action="startGame">Play</button><script src="app.js"></script></body></html>';
  fs.mkdirSync(sourceRoot,{recursive:true});fs.writeFileSync(path.join(sourceRoot,'index.html'),html);
  const script=path.join(sourceRoot,'app.js'),manifest=path.join(root,'manifest.json');
  const replay={required:true,prePatchReproduced:true,executable:true,mode:'DIAGNOSTIC_RESCAN',
    diagnosticType:'DOM_EVENT_TARGET_MISMATCH',diagnosticFile:'app.js',
    diagnosticDomTarget:{pageFile:'index.html',expectedId:'play',callback:'startGame',lookupKind:'getElementById'}};
  fs.writeFileSync(manifest,JSON.stringify({sourceRoot:'web-games/causal-button',changedFiles:['app.js'],
    exploration:{editContract:{causalReplay:replay}}}));
  fs.writeFileSync(script,"document.getElementById('missing')?.addEventListener('click',startGame);\nfunction startGame(){}\n");
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:dom-silent'}),/CAUSAL_REPLAY_DOM_CALLBACK_NOT_CONNECTED/);
  fs.writeFileSync(script,"document.getElementById('play')?.addEventListener('click',otherGame);\nfunction startGame(){}\nfunction otherGame(){}\n");
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:dom-swapped'}),/CAUSAL_REPLAY_DOM_CALLBACK_NOT_CONNECTED/);
  fs.writeFileSync(script,"document.getElementById('play').addEventListener('click',startGame);\nfunction startGame(){}\n");
  const pass=runIncrementalQa({root,manifest,namespace:'web:dom-restored'});
  assert.equal(pass.causalReplay.status,'EXECUTED_PASS');
  assert.equal(pass.causalReplay.canonicalQaStillRequired,true);
  fs.writeFileSync(script,"document.getElementById('play').addEventListener('click',startGame);\nfunction startGame(){}\n");
  replay.diagnosticDomTarget=null;
  fs.writeFileSync(manifest,JSON.stringify({sourceRoot:'web-games/causal-button',changedFiles:['app.js'],
    exploration:{editContract:{causalReplay:replay}}}));
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:dom-missing-evidence'}),/CAUSAL_REPLAY_DOM_BINDING_EVIDENCE_MISSING/);
});

test('canonical incremental QA derives hotspot and focused targets from the current repair manifest',t=>{
  const root=repo();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const project='web-games/demo',base=path.join(root,project);
  fs.mkdirSync(path.join(base,'qa'),{recursive:true});
  fs.writeFileSync(path.join(base,'save.js'),'export const save = true;\n','utf8');
  fs.writeFileSync(path.join(base,'qa','invariant.test.mjs'),
    'import test from "node:test"; test("state invariant",()=>{});\n','utf8');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({sourceRoot:project,changedFiles:['save.js'],
    exploration:{editContract:{gameRepair:{required:true,prePatchReproduced:true,
      failureSignature:'repeat-save-failure',repeatCount:3,responsibleFiles:['save.js'],
      originalScenarioReplay:{required:false},
      invariants:{required:true,testTargets:['qa/invariant.test.mjs']}}}}}));
  const cacheFile=path.join(root,'qa-cache.json');
  const report=runIncrementalQa({root,manifest,cacheFile,namespace:'web:demo'});
  assert.equal(report.outcome,'PASS');
  assert.equal(report.impactPlan.riskPrediction.level,'HIGH');
  assert.deepEqual(report.impactPlan.focusedTargets,
    [{target:'qa/invariant.test.mjs',category:'invariants'}]);
  assert.equal(report.impactPlan.focusedTargetsExecuted,false);
  assert.equal(report.gameRepairQa.invariants,'PASS','the original invariant runner performs actual test execution');
  assert.equal(report.impactPlan.fullRegressionStillRequired,true);
  const cached=runIncrementalQa({root,manifest,cacheFile,namespace:'web:demo'});
  assert.equal(cached.cached,false,'mandatory invariant checks must rerun even on identical source');
  assert.equal(cached.contentHash,report.contentHash);
  assert.deepEqual(cached.impactPlan.focusedTargets,report.impactPlan.focusedTargets);
  assert.equal(cached.impactPlan.riskPrediction.runtimeProbabilityKnown,false);
  // 불변성 테스트만 고쳐도 이전 통과 캐시는 폐기하고 실제 실패를 검출해야 한다.
  fs.writeFileSync(path.join(base,'qa','invariant.test.mjs'),
    'import test from "node:test"; test("broken invariant",()=>{throw new Error("broken")});\n','utf8');
  // 실패용 원본 테스트가 실제로 실패하는지도 독립 실행으로 먼저 입증한다.
  const nativeEnv={...process.env};delete nativeEnv.NODE_TEST_CONTEXT;
  assert.throws(()=>execFileSync(process.execPath,
    ['--test',path.join(base,'qa','invariant.test.mjs')],{
      cwd:root,stdio:'pipe',env:nativeEnv}));
  let after=null,regressionError=null;
  try{after=runIncrementalQa({root,manifest,cacheFile,namespace:'web:demo'});}
  catch(error){regressionError=error;}
  assert.ok(regressionError,'modified invariant test must fail rather than reuse a cached PASS: '+
    JSON.stringify({cached:after?.cached,hashChanged:after?.contentHash!==report.contentHash,
      repair:after?.gameRepairQa?.invariants}));
  assert.match(String(regressionError.message),/GAME_REPAIR_INVARIANT_FAILED/);
});

test('causal replay executes nested Node regression tests instead of skipping a broken test',t=>{
  const root=repo();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const project='web-games/replay-proof',source=path.join(root,project);
  fs.mkdirSync(path.join(source,'qa'),{recursive:true});
  fs.writeFileSync(path.join(source,'game.js'),'export const ready=true;\n');
  fs.writeFileSync(path.join(source,'qa','broken.test.mjs'),
    'import test from "node:test";test("must fail",()=>{throw new Error("causal-error")});\n');
  const manifest=path.join(root,'manifest.json');
  fs.writeFileSync(manifest,JSON.stringify({
    sourceRoot:project,changedFiles:['game.js'],
    exploration:{editContract:{causalReplay:{required:true,prePatchReproduced:true,
      executable:true,mode:'NODE_TEST_TARGETS',nodeTestTargets:['qa/broken.test.mjs']}}}
  }));
  assert.throws(()=>runIncrementalQa({root,manifest,namespace:'web:replay-proof'}),
    /Command failed/);
});

test('incremental cache reuses identical evidence but invalidates on central policy changes',t=>{
  const root=repo();t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const dir=path.join(root,'company-learning');
  fs.mkdirSync(dir,{recursive:true});
  const policy=path.join(dir,'platform-release-roadmap.json');
  fs.writeFileSync(policy,'{"version":1}');
  const opts={root,files:['a.js'],cacheFile:path.join(root,'.cache','qa.json'),namespace:'web:demo'};
  const first=runIncrementalQa(opts);
  assert.equal(runIncrementalQa(opts).cached,true);
  fs.writeFileSync(policy,'{"version":2}');
  const next=runIncrementalQa(opts);
  assert.equal(next.cached,false);
  assert.notEqual(first.contentHash,next.contentHash);
  assert.equal(runIncrementalQa(opts).cached,true);
  fs.writeFileSync(path.join(root,'b.json'),'{"ok":true}  \n');
  assert.throws(()=>runIncrementalQa(opts),/git diff --check/);
});
