import assert from 'node:assert/strict';
import fs from 'node:fs';
import {
  createVibeSourceGraph,
  createVibeImpactPlan,
  rankVibeResponsibleSources,
  runVibeCandidateTournament,
  createVibeRepairLoop,
  createVibeTrajectoryRecord,
  createVibeV3ExecutionContract,
  createVibePumpModeContract,
} from '../assets/vibe-v3-engine.js';
import {
  createVibeAssetReconstructionContract,
  createVibeAssetVariantPlan,
  selectVibeAssetVariant,
  createVibeArtPipeline,
} from '../assets/vibe-art-pipeline.js';
import { createVibeDevelopmentPipeline } from '../assets/vibe-development-ai.js';

const graph=createVibeSourceGraph({files:[
  {path:'game/player.js',symbols:['attackPlayer','playerState'],imports:['game/combat.js'],tests:['qa/player.test.mjs'],tags:['player','attack']},
  {path:'game/combat.js',symbols:['resolveDamage','hitTarget'],tests:['qa/combat.test.mjs'],tags:['combat','damage']},
  {path:'game/ui.js',symbols:['renderHud'],tags:['ui','hud']},
]});
assert.equal(graph.nodes.length,3);
const ranked=rankVibeResponsibleSources({graph,request:'공격 데미지 combat damage 수정',hints:['game/combat.js']});
assert.equal(ranked.candidates[0].path,'game/combat.js');

const dependencyGraph=createVibeSourceGraph({files:[
  {path:'src/combat/damage.js',symbols:['resolveDamage'],tests:['qa/damage.test.mjs']},
  {path:'src/combat/weapon.js',imports:['./damage.js'],tests:['qa/weapon.test.mjs']},
  {path:'src/game.js',imports:['./combat/weapon'],tests:['qa/game.test.mjs']},
  {path:'src/ai.js',calls:['resolveDamage'],tests:['qa/ai.test.mjs']}
]});
// [코어 책임 추적 회귀] 기존 상대경로 import와 함수 호출을 실제 책임 파일로 연결한다.
const inferredGraph=createVibeSourceGraph({files:[
  {path:'game/combat.js',symbols:['applyHit']},
  {path:'game/client.js',imports:['./combat.js'],calls:['applyHit']},
  {path:'game/unused.js',symbols:['unrelated']},
]});
const inferred=rankVibeResponsibleSources({graph:inferredGraph,request:'',hints:['game/client.js']});
assert.equal(inferred.candidates.find(row=>row.path==='game/combat.js').score,.05);
assert(inferred.candidates.find(row=>row.path==='game/combat.js').score>inferred.candidates.find(row=>row.path==='game/unused.js').score);
const ambiguousGraph=createVibeSourceGraph({files:[
  {path:'game/combat-a.js',symbols:['applyHit']},
  {path:'game/combat-b.js',symbols:['applyHit']},
  {path:'game/client.js',calls:['applyHit']},
]});
const ambiguous=rankVibeResponsibleSources({graph:ambiguousGraph,request:'',hints:['game/client.js']});
assert.equal(ambiguous.candidates.find(row=>row.path==='game/combat-a.js').score,0);
assert.equal(ambiguous.candidates.find(row=>row.path==='game/combat-b.js').score,0);

const impacted=createVibeImpactPlan({graph:dependencyGraph,changedPaths:['src/combat/damage.js']});
assert.deepEqual(impacted.impactedSources.map(row=>row.path),['src/combat/damage.js','src/ai.js','src/combat/weapon.js','src/game.js']);
assert.deepEqual(impacted.affectedTests.map(row=>row.path),['qa/damage.test.mjs','qa/ai.test.mjs','qa/weapon.test.mjs','qa/game.test.mjs']);
assert.equal(impacted.runtimeVerified,false);
const nativeImpactGraph=createVibeSourceGraph({files:[
  {path:'shared/Combat.luau'},
  {path:'shared/Effects.luau',imports:['./Combat']},
  {path:'shared/combat.test.luau',imports:['./Effects']}
]});
const nativeImpact=createVibeImpactPlan({graph:nativeImpactGraph,changedPaths:['shared/Combat.luau']});
assert(nativeImpact.affectedTests.some(row=>row.path==='shared/combat.test.luau'));

assert.deepEqual(createVibeImpactPlan({graph:dependencyGraph,changedPaths:['src/missing.js']}).unknownPaths,['src/missing.js']);
assert.equal(createVibeImpactPlan({graph:dependencyGraph,changedPaths:['src/combat/damage.js'],maxDepth:0}).impactedSources.length,1);
const impactRanking=rankVibeResponsibleSources({graph:dependencyGraph,request:'damage',hints:['src/combat/damage.js']});
assert(impactRanking.impact.affectedTests.some(row=>row.path==='qa/weapon.test.mjs'));



const passEvidence={syntaxPass:true,testsPass:true,runtimePass:true,regressionPass:true,protectedStatePreserved:true,exactRevision:true,responsibleSource:true,checkpoint:true,rollbackReady:true};
const tournament=runVibeCandidateTournament({candidates:[
  {id:'a',changedFiles:4,diffBytes:8000,evidence:{...passEvidence,qualityScore:.82,performanceScore:.8}},
  {id:'b',changedFiles:1,diffBytes:1500,evidence:{...passEvidence,qualityScore:.96,performanceScore:.92}},
  {id:'c',changedFiles:1,diffBytes:1200,evidence:{...passEvidence,runtimePass:false,qualityScore:1,performanceScore:1},failure:'runtime crash'},
  {id:'d',changedFiles:2,diffBytes:2000,evidence:{...passEvidence,qualityScore:.88,performanceScore:.9}},
  {id:'e',changedFiles:2,diffBytes:2200,evidence:{...passEvidence,qualityScore:.86,performanceScore:.89}},
]});
assert.equal(tournament.ready,true);
assert.equal(tournament.requiredCandidateCount,5);
assert.equal(tournament.winner.id,'b');
assert.equal(tournament.evaluations.find(item=>item.id==='c').eligible,false);

const duplicateTournament=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
  {id:'patch-one',patchFingerprint:'identical-change',evidence:passEvidence},
  {id:'patch-two',patchFingerprint:'identical-change',evidence:passEvidence},
  {id:'patch-three',patchFingerprint:'different-change',evidence:passEvidence}
]});
assert.equal(duplicateTournament.ready,false);
assert.equal(duplicateTournament.winner,null);
assert.equal(duplicateTournament.independentCandidateCount,2);
assert(duplicateTournament.blockedReasons.includes('duplicate-candidate-patch'));
// [바이브 코어 경쟁] 실패 후보와 해시 없는 동일 코드 패치를 다른 성공 후보로 위장하지 못한다.
const reportedFailure=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
  {id:'failure',failure:'runtime exception after independent qa',evidence:passEvidence},
  {id:'healthy-1',evidence:passEvidence},
  {id:'healthy-2',evidence:passEvidence}
]});
assert.equal(reportedFailure.evaluations.find(row=>row.id==='failure').eligible,false);
assert.equal(reportedFailure.evaluations.find(row=>row.id==='failure').blockedReasons.includes('reported-failure'),true);
const identicalSourceEdits=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
  {id:'candidate-a',edits:[{path:'server/Game.server.luau',find:'old()',replace:'new()'}],evidence:passEvidence},
  {id:'candidate-b',edits:[{path:'server/Game.server.luau',find:'old()',replace:'new()'}],evidence:passEvidence},
  {id:'candidate-c',edits:[{path:'server/Game.server.luau',find:'old()',replace:'safe()'}],evidence:passEvidence}
]});
assert.equal(identicalSourceEdits.ready,false);
assert.equal(identicalSourceEdits.independentCandidateCount,2);
assert.ok(identicalSourceEdits.blockedReasons.includes('duplicate-candidate-patch'));

// [후보 코드 독립성] 동일한 기준 소스 해시만으로 다른 코드를 중복 처리하지 않는다.
const sameStartingSource=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
  {id:'candidate-1',sourceHash:'shared-base',patchRef:'run-1',edits:[{path:'server/Game.luau',find:'old()',replace:'alpha()'}],evidence:passEvidence},
  {id:'candidate-2',sourceHash:'shared-base',patchRef:'run-2',edits:[{path:'server/Game.luau',find:'old()',replace:'beta()'}],evidence:passEvidence},
  {id:'candidate-3',sourceHash:'shared-base',patchRef:'run-3',edits:[{path:'server/Game.luau',find:'old()',replace:'gamma()'}],evidence:passEvidence}
]});
assert.equal(sameStartingSource.ready,true);
assert.equal(sameStartingSource.independentCandidateCount,3);
const duplicateWithDistinctRefs=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
  {id:'ref-1',patchRef:'run-1',edits:[{path:'server/Game.luau',find:'old()',replace:'alpha()'}],evidence:passEvidence},
  {id:'ref-2',patchRef:'run-2',edits:[{path:'server/Game.luau',find:'old()',replace:'alpha()'}],evidence:passEvidence},
  {id:'ref-3',patchRef:'run-3',edits:[{path:'server/Game.luau',find:'old()',replace:'beta()'}],evidence:passEvidence}
]});
assert.equal(duplicateWithDistinctRefs.ready,false);
assert.ok(duplicateWithDistinctRefs.blockedReasons.includes('duplicate-candidate-patch'));

const shortTournament=runVibeCandidateTournament({requiredCandidateCount:5,candidates:[{id:'only',evidence:passEvidence}]});
assert.equal(shortTournament.ready,false);
assert.equal(shortTournament.winner,null);


const repair=createVibeRepairLoop({attempts:[{candidateId:'c',state:'FAIL',failure:'runtime exception'}],maxAttempts:3});
assert.equal(repair.state,'REPAIR_REQUIRED');
assert.equal(repair.failureClass,'RUNTIME');
assert.equal(repair.attemptsRemaining,2);
// [바이브 코어] 실제 Luau 컴파일러 지역 레지스터 초과는 일반 구문 오류와 다르게 복구한다.
const luauLimit=createVibeRepairLoop({attempts:[{candidateId:'luau-blocker',state:'FAIL',
  failure:'Game.server.luau(9106,17): CompileError: Out of local registers when trying to allocate wp: exceeded limit 200'}],maxAttempts:3});
assert.equal(luauLimit.state,'REPAIR_REQUIRED');
assert.equal(luauLimit.failureClass,'LUAU_REGISTER_LIMIT');
assert.equal(luauLimit.nextAction,'reduce-active-luau-local-register-scope-in-existing-responsible-function-preserve-gameplay-and-recompile');
assert.equal(luauLimit.attemptsRemaining,2);

const trajectory=createVibeTrajectoryRecord({request:'combat fix',sourceGraph:graph,tournament,repairLoop:repair,finalEvidence:{runtime:'PASS'}});
assert.equal(trajectory.outcome,'VERIFIED_WINNER');
assert.equal(trajectory.learningUse.failedCandidatesPreserved,true);

const execution=createVibeV3ExecutionContract();
assert.equal(execution.version,3);
assert.equal(execution.candidateTournament.count,5);
assert.equal(execution.integration.parallelPipeline,false);
assert.equal(execution.verifiedContext.retrieveBeforeGeneration,true);
const pump=createVibePumpModeContract();
assert.equal(pump.enabled,true);
assert.equal(pump.candidateTournament.default,5);
assert.equal(pump.repairLoop.maxAttempts,3);
assert.equal(pump.experiencePump.benchmarkCountsAsTrainingSample,false);
assert.equal(pump.weights.localWeightsRequiredForPump,false);
const dev=createVibeDevelopmentPipeline({environment:'chatgpt',request:'기존 전투 코드 오류 수정',responsibleFiles:['game/combat.js']});
assert.equal(dev.generation,'V3-PUMP');
assert.equal(dev.v3.candidateTournament.required,true);
assert.equal(dev.candidatePlan.candidateCount,5);
assert(dev.steps.includes('v3-verified-rag'));
assert(dev.steps.includes('v3-failure-memory'));
assert(dev.steps.includes('v3-task-playbook'));
assert(dev.steps.includes('deterministic-candidate-tournament'));
assert(dev.steps.includes('persist-success-and-failure-trajectory'));

const owned=createVibeAssetReconstructionContract({asset:{id:'hero',path:'game/assets/hero.png',license:'project-original'}});
assert.equal(owned.derivativesAllowed,true);
assert.equal(owned.ownedOriginal,true);
assert.equal(owned.provenance.originalOverwriteForbidden,true);
const blocked=createVibeAssetReconstructionContract({asset:{id:'nd',path:'game/assets/nd.png',license:'CC-BY-ND-4.0'}});
assert.equal(blocked.derivativesAllowed,false);

const plan=createVibeAssetVariantPlan({asset:{id:'hero',path:'game/assets/hero.png',license:'project-original'},variantCount:3});
assert.equal(plan.ready,true);
assert.equal(plan.variants.length,3);
assert(plan.variants.every(item=>item.outputPath.includes('/derived/')));
assert(plan.variants.every(item=>item.sourceOverwrite===false));
const results=plan.variants.map((variant,index)=>({id:variant.id,provenanceRecorded:true,referenceIntegrity:true,mobilePerformancePass:true,styleConsistency:.8+index*.05,silhouetteReadability:.82+index*.04,visualQuality:.81+index*.05,animationReadiness:.8,performanceScore:.9-index*.03}));
const selected=selectVibeAssetVariant({plan,results});
assert.equal(selected.ready,true);
assert(selected.winner);
assert.equal(selected.originalImmutable,true);
const incomplete=selectVibeAssetVariant({plan,results:results.slice(0,2)});
assert.equal(incomplete.ready,false);
assert(incomplete.blockedReasons.includes('all-variants-must-be-observed'));
const art=createVibeArtPipeline({request:'기존 캐릭터 그래픽 고퀄 개선',target:'web'});
assert.equal(art.generation,'V3');
assert.equal(art.art.selfTransformExistingAssets,true);
assert.equal(art.art.originalOverwriteForbidden,true);
assert.equal(art.art.variantTournament,true);

// 회귀: 바이브 학습 계약과 검증기가 현재 중앙정책을 서로 다른 과거 버전으로 배우지 않게 한다.
const currentRoadmap=JSON.parse(fs.readFileSync(new URL('../company-learning/platform-release-roadmap.json',import.meta.url),'utf8'));
const currentVibe3=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe3-engine-contract.json',import.meta.url),'utf8'));
const currentWorkflow=fs.readFileSync(new URL('../.github/workflows/vibe3-engine-contract.yml',import.meta.url),'utf8');
assert.equal(currentRoadmap.currentPhase,'ROBLOX_AND_GENERAL_WEB_3D_CONTINUOUS_DEVELOPMENT');
assert.equal(currentVibe3.platformRoadmap.currentPhase,currentRoadmap.currentPhase);
assert.deepEqual(currentRoadmap.ownerActiveDevelopmentScope20261009.activeTargets,['ROBLOX','WEB']);
assert.equal(currentRoadmap.developmentAccess.WEB,'ALWAYS_ALLOWED');
assert.equal(currentRoadmap.developmentAccess.UNITY_WEB,'OWNER_HOLD');
assert.deepEqual(currentRoadmap.ownerActiveDevelopmentScope20261009.ownerHeldTargets,['UNITY_WEB','UNITY_ANDROID','FORTNITE_UEFN']);
assert.equal(currentRoadmap.ownerActiveDevelopmentScope20261009.unityWebDistinctGameTarget,0);
assert.equal(currentRoadmap.ownerActiveDevelopmentScope20261009.gamePrimaryLogicalWorkers,128);
assert.equal(currentRoadmap.ownerActiveDevelopmentScope20261009.unityAndroidDevelopmentAllowed,false);
assert.equal(currentRoadmap.ownerActiveDevelopmentScope20261009.unityWeb3dOnlyRequired,true);
assert.equal(currentRoadmap.ownerUnityWeb3dOnly20261009.finalGameplayDimension,'3D');
assert.equal(currentRoadmap.finalDevelopmentLock.sequenceLock.status,'LOCKED');
assert.equal(currentVibe3.unityWebFirstStage.developmentAdmissionAuthority,currentRoadmap.unityWebFirstStage.developmentAdmissionAuthority);
assert.equal(currentVibe3.unityWebFirstStage.nativeDevelopmentMayRunWithoutWebBuild,currentRoadmap.unityWebFirstStage.nativeDevelopmentMayRunWithoutWebBuild);
assert.match(currentWorkflow,/owner Unity Web 3D\/active targets\/logical slots\/locked development contract changed/);
assert.ok(currentWorkflow.includes("dual?.upperPlatformAdmission!=='MINIMUM_DESIGN_READY'"));
assert.ok(currentWorkflow.includes("targetPlatformDevelopment?.admissionGate!=='MINIMUM_DESIGN_READY'"));

console.log('PASS Vibe3 Pump tournament, repair loop, trajectory and asset variants');
console.log('PASS verified owner Unity Web 3D, platform holds and Vibe3 policy projection');

 // [회귀] 에셋 변경의 UI/호출자 영향과 깊이 제한의 미확인 구간을 기록한다.
const assetImpactGraph=createVibeSourceGraph({files:[
 {path:'assets/card.png'},
 {path:'src/card.js',assets:['../assets/card.png'],imports:['./missing.js'],tests:['qa/card.test.mjs']},
 {path:'src/battle.js',imports:['./card.js'],calls:['unknownHandler'],tests:['qa/battle.test.mjs']},
 {path:'src/game.js',imports:['./battle.js'],tests:['qa/game.test.mjs']},
 {path:'src/unrelated.js',imports:['./unrelated-missing.js']}
]});
const assetImpact=createVibeImpactPlan({graph:assetImpactGraph,changedPaths:['assets/card.png']});
assert.deepEqual(assetImpact.impactedSources.map(x=>x.path),['assets/card.png','src/card.js','src/battle.js','src/game.js']);
assert.deepEqual(assetImpact.affectedTests.map(x=>x.path),['qa/card.test.mjs','qa/battle.test.mjs','qa/game.test.mjs']);
assert.deepEqual(assetImpact.unresolvedReferences.map(x=>x.reference),['./missing.js','unknownHandler']);
assert.equal(assetImpact.truncatedSources,false);
assert.equal(assetImpact.runtimeVerified,false);
const limitedImpact=createVibeImpactPlan({graph:assetImpactGraph,changedPaths:['assets/card.png'],maxDepth:1,maxTests:0});
assert.equal(limitedImpact.truncatedSources,true);
assert.equal(limitedImpact.truncatedTests,true);
assert.deepEqual(limitedImpact.unresolvedReferences.map(x=>x.reference),['./missing.js']);
const unrelatedImpact=createVibeImpactPlan({graph:assetImpactGraph,changedPaths:['src/unrelated.js'],maxDepth:0});
assert.equal(unrelatedImpact.truncatedSources,false);
assert.equal(unrelatedImpact.unresolvedReferences.length,1);
console.log('PASS Vibe3 asset blast radius and bounded dependency coverage');

 // [회귀] 파일 간 편집 순서만 바뀐 동일 후보는 독립 후보로 인정하지 않는다.
const editFirst={path:'game/combat.js',find:'hit()',replace:'hitSafely()'};
const editSecond={path:'game/ui.js',find:'render()',replace:'renderHud()'};
const reorderedCandidates=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
 {id:'order-a',edits:[editFirst,editSecond],evidence:passEvidence},
 {id:'order-b',edits:[editSecond,editFirst],evidence:passEvidence},
 {id:'order-c',edits:[{...editFirst,replace:'hitChecked()'},editSecond],evidence:passEvidence}
]});
assert.equal(reorderedCandidates.ready,false);
assert.equal(reorderedCandidates.independentCandidateCount,2);
assert.ok(reorderedCandidates.blockedReasons.includes('duplicate-candidate-patch'));
const chainFirst={path:'game/combat.js',find:'hit()',replace:'check()'};
const chainSecond={path:'game/combat.js',find:'check()',replace:'apply()'};
const orderedChains=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
 {id:'chain-a',edits:[chainFirst,chainSecond],evidence:passEvidence},
 {id:'chain-b',edits:[chainSecond,chainFirst],evidence:passEvidence},
 {id:'chain-c',edits:[{...chainFirst,replace:'other()'}],evidence:passEvidence}
]});
assert.equal(orderedChains.independentCandidateCount,3);
assert.ok(!orderedChains.blockedReasons.includes('duplicate-candidate-patch'));
console.log('PASS Vibe3 candidate identity ignores cross-file ordering while preserving same-file edit semantics');

const measuredCandidateTournament=runVibeCandidateTournament({requiredCandidateCount:3,candidates:[
  {id:'a-underreported',changedFiles:0,diffBytes:0,edits:[
    {path:'game/a.js',find:'old()',replace:'wide()'},{path:'game/b.js',find:'old()',replace:'wide()'},
    {path:'game/c.js',find:'old()',replace:'wide()'}],evidence:passEvidence},
  {id:'b-focused',changedFiles:0,diffBytes:0,edits:[{path:'game/a.js',find:'old()',replace:'정확()'}],evidence:passEvidence},
  {id:'c-failed',edits:[{path:'game/a.js',find:'old()',replace:'x()'}],evidence:{...passEvidence,protectedStatePreserved:false}}
]});
assert.equal(measuredCandidateTournament.winner.id,'b-focused');
const wide=measuredCandidateTournament.evaluations.find(x=>x.id==='a-underreported');
assert.equal(wide.changedFiles,3);
assert.equal(wide.contentChangedFiles,3);
assert.ok(wide.diffBytes>0);
assert.equal(measuredCandidateTournament.winner.contentEditBytes,new TextEncoder().encode('old()정확()').length);
assert.equal(measuredCandidateTournament.evaluations.find(x=>x.id==='c-failed').eligible,false);
