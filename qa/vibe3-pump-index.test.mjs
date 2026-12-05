import assert from 'node:assert/strict';
import fs from 'node:fs';
import { buildVibeVerifiedMemoryIndex, retrieveVibeVerifiedPatterns, createVibeTaskPlaybook, createVibePumpModeContract } from '../assets/vibe-v3-engine.js';
import { createVibePumpCandidatePlan } from '../assets/vibe-development-ai.js';
import { buildPumpArtifacts } from '../tools/vibe3-pump-index.mjs';

const ordinary={sampleId:'s-code',instruction:'fix inventory save bug',output:'verified patch',taskType:'bugfix',lifecycle:'active',project:'game-a',sourceRevision:'abc1234',provenance:{sourceKind:'vibe2',sourceRevision:'abc1234'},qa:{independentQa:'PASS',browserQa:'PASS',runtime:'PASS'}};
const unity={sampleId:'s-unity',instruction:'fix Android build',output:'verified unity patch',taskType:'unity',lifecycle:'active',project:'game-b',sourceRevision:'def5678',provenance:{sourceKind:'vibe2',sourceRevision:'def5678'},qa:{independentQa:'PASS',browserQa:'NOT_APPLICABLE',runtime:'PASS'}};
const roblox={sampleId:'s-roblox',instruction:'fix Roblox save and rejoin',output:'verified roblox patch',taskType:'roblox',lifecycle:'active',project:'game-r',sourceRevision:'abc9876',provenance:{sourceKind:'vibe2',sourceRevision:'abc9876'},qa:{independentQa:'PASS',browserQa:'NOT_APPLICABLE',runtime:'PASS'}};
const webPortable={sampleId:'s-web-portable',instruction:'verified webgame touch input mobile ui save load resume performance responsive regression core loop',output:'verified web companion patch',taskType:'qa',lifecycle:'active',project:'web-game',sourceRevision:'fedcba9',sourcePaths:['web-games/web-game/index.html'],tags:['webgame','touch-input','mobile-ui','save-load','performance','responsive','regression','core-loop'],provenance:{sourceKind:'vibe3-trajectory',sourceRevision:'fedcba9',portableContextMayCrossPlatforms:true,platformPassEvidenceTransferAllowed:false},qa:{independentQa:'PASS',browserQa:'PASS',runtime:'PASS'}};
const external={
  sampleId:'s-blackbox',
  instruction:'verify black box input menu motion feedback',
  output:'bounded observation with concrete reusable principles',
  distilledApplicationPrinciples:['id=menu-flow; scope=menu; lesson=keep gameplay entry distinct; apply=reduce unnecessary navigation','id=spatial-feedback; scope=feedback; lesson=anchor feedback near changed object; apply=show immediate local response'],
  distilledAvoidancePrinciples:['id=avoid-clone; scope=presentation; lesson=do not clone distinctive expression; apply=reauthor with project identity'],
  distilledLearningUseAllowed:['menu flow timing','spatial feedback','motion response'],
  taskType:'qa',lifecycle:'active',project:'block-blast',sourceRevision:'sha256:abc',
  provenance:{sourceKind:'external-black-box',sourceRevision:'sha256:abc'},
  qa:{independentQa:'BLACK_BOX_EVIDENCE_PASS',browserQa:'NOT_APPLICABLE',runtime:'PASS'}
};
const authorized={sampleId:'s-authorized',candidateId:'s-authorized',instruction:'authorized source study',input:JSON.stringify({learningDomains:['board-grid-placement','input-drag-touch'],counts:{sourceDocuments:10,assets:5}}),output:'- AUTHORIZED_SOURCE:board-grid-placement\n- AUTHORIZED_SOURCE:input-drag-touch',taskType:'coding',lifecycle:'active',project:'authorized-game',gameId:'authorized-game',sourceRevision:'sha256:auth',sourceKind:'authorized-source',provenance:{sourceKind:'authorized-source',sourceRevision:'sha256:auth',authority:'OWNER_ASSERTED_REUSE_REINTERPRETATION'},verification:{independentQa:'AUTHORIZED_SOURCE_EVIDENCE_PASS',browserQa:'NOT_APPLICABLE',runtime:'STATIC_VERIFIED',authorizedSourceEvidence:'PASS',runtimePassClaimed:false}};
const commercial={sampleId:'s-commercial',instruction:'commercial runtime reference',output:'runtime architecture lesson',taskType:'unity',lifecycle:'active',project:'commercial-game',gameId:'commercial-game',sourceRevision:'commercial-run-1',sourceKind:'commercial-runtime-reference',practiceOnly:true,runtimePromotionAllowed:false,topic:'commercial-puzzle-runtime-architecture',provenance:{sourceKind:'commercial-runtime-reference',sourceRevision:'commercial-run-1',observationKind:'BLACK_BOX_RUNTIME_ONLY',codeExtracted:false,binaryRedistributed:false},qa:{runtime:'PASS',independentQa:'NOT_APPLICABLE',browserQa:'NOT_APPLICABLE'}};
const unverified={sampleId:'bad',instruction:'guess',output:'bad',taskType:'coding',lifecycle:'active',project:'x',sourceRevision:'z',provenance:{sourceKind:'vibe2',sourceRevision:'z'},qa:{independentQa:'PASS',browserQa:'FAIL',runtime:'PASS'}};
const trajectory={trajectoryId:'traj-ok',request:'repair inventory save runtime',outcome:'VERIFIED_WINNER',metadata:{taskType:'bugfix',project:'game-a'},finalEvidence:{runtimePass:true,qaPassed:true,regressionPassed:true,exactRevision:true,protectedStatePreserved:true,sourceRevision:'fff1111'},candidates:[{id:'c1',eligible:false,failure:'runtime crash'},{id:'c2',eligible:true,score:.9}]};

const index=buildVibeVerifiedMemoryIndex({trainingSamples:[ordinary,unity,roblox,webPortable,external,unverified],trajectories:[trajectory]});
assert.equal(index.positive.length,6);
assert(!index.positive.some(x=>x.id==='bad'));
assert(index.positive.some(x=>x.id==='s-roblox'));
assert(index.positive.some(x=>x.id==='s-web-portable'&&x.taskType==='qa'));
assert(index.failureWarnings.some(x=>x.id==='c1'));
assert(index.failureWarnings.every(x=>x.positiveTrainingAllowed===false));
const externalMemory=index.positive.find(x=>x.id==='s-blackbox');
assert.deepEqual(externalMemory.distilledApplicationPrinciples,external.distilledApplicationPrinciples);
assert.deepEqual(externalMemory.distilledAvoidancePrinciples,external.distilledAvoidancePrinciples);
assert.deepEqual(externalMemory.distilledLearningUseAllowed,external.distilledLearningUseAllowed);
const externalRetrieval=retrieveVibeVerifiedPatterns({index,request:'menu motion spatial feedback',taskType:'qa',project:'block-blast',topKSuccess:8});
const externalPlaybook=createVibeTaskPlaybook({taskType:'qa',retrieval:externalRetrieval});
const externalReuse=externalPlaybook.reuse.find(row=>row.id==='s-blackbox');
assert.ok(externalReuse);
assert.deepEqual(externalReuse.distilledApplicationPrinciples,external.distilledApplicationPrinciples);
assert.deepEqual(externalReuse.distilledAvoidancePrinciples,external.distilledAvoidancePrinciples);
assert.deepEqual(externalReuse.distilledLearningUseAllowed,external.distilledLearningUseAllowed);
const retrieval=retrieveVibeVerifiedPatterns({index,request:'inventory save bug repair',taskType:'bugfix',project:'game-a'});
assert(retrieval.successes.length>0);
assert.equal(retrieval.successes[0].entry.taskType,'bugfix');
const playbook=createVibeTaskPlaybook({taskType:'bugfix',retrieval});
assert(playbook.checklist.includes('reproduce-or-bind-failure-evidence'));
assert(playbook.reuse.length>0);
const robloxRetrieval=retrieveVibeVerifiedPatterns({index,request:'Roblox save rejoin release webgame touch mobile responsive regression core loop',taskType:'roblox',project:'game-r'});
assert(robloxRetrieval.successes.some(item=>item.entry.id==='s-web-portable'));
const robloxPlaybook=createVibeTaskPlaybook({taskType:'roblox',retrieval:robloxRetrieval});
assert.equal(robloxPlaybook.taskType,'roblox');
assert(robloxPlaybook.checklist.includes('separate-server-client-authority'));
assert(robloxPlaybook.checklist.includes('publish-only-after-exact-revision-pass'));

const pump=createVibePumpModeContract();
assert.equal(pump.enabled,true);
assert.equal(pump.candidateTournament.default,5);
assert.equal(pump.candidateTournament.min,3);
assert.equal(pump.candidateTournament.max,5);
assert.equal(pump.repairLoop.maxAttempts,3);
assert.equal(pump.experiencePump.benchmarkCountsAsTrainingSample,false);
assert.equal(pump.weights.localWeightsRequiredForPump,false);
assert.equal(pump.weights.githubHostedModelTrainingAllowed,false);

const candidatePlan=createVibePumpCandidatePlan({environment:'chatgpt',candidateCount:5,teacherCandidateMax:2,groq:{available:true},mistral:{available:true}});
assert.equal(candidatePlan.candidateCount,5);
assert.equal(candidatePlan.teachers.length,2);
assert(candidatePlan.teachers.every(x=>x.authoritative===false&&x.completionAuthority===false));
assert.equal(candidatePlan.paidFallback,false);

const artifacts=buildPumpArtifacts({trainingSamples:[ordinary,unity,roblox,webPortable,external,authorized,commercial,unverified],trajectories:[trajectory]});
assert.equal(Object.keys(artifacts.playbooks.taskTypes).length,8);
assert.equal(artifacts.playbooks.taskTypes.roblox.taskType,'roblox');
assert(artifacts.playbooks.taskTypes.roblox.reuse.some(item=>item.id==='s-web-portable'));
assert.equal(artifacts.playbooks.policy.portableWebContextForRoblox,true);
assert.equal(artifacts.playbooks.policy.platformEvidenceTransferAllowed,false);
assert(artifacts.benchmark.cases.length>0);
assert(artifacts.benchmark.cases.every(x=>x.countsAsTrainingSample===false));
assert(artifacts.benchmark.cases.every(x=>x.candidateCount===5&&x.maxRepairAttempts===3));
assert.equal(artifacts.recombination.policy.copyMode,false);
assert.equal(artifacts.recombination.policy.transformativeReinterpretation,true);
assert(artifacts.recombination.materials.some(x=>x.id==='s-authorized'&&x.capabilities.assetStructure===true));
assert(artifacts.recombination.materials.some(x=>x.id==='s-commercial'&&x.evidenceMode==='BLACK_BOX_RUNTIME'));
assert(artifacts.recombination.recipes.length>0);
assert(artifacts.recombination.recipes.every(x=>new Set(x.sourceProjects).size>=2));
assert(artifacts.recombination.recipes.every(x=>x.assetStrategy.newAssetRequired===true&&x.assetStrategy.rawPixelReuseAllowed===false));
assert(artifacts.recombination.recipes.every(x=>x.codeStrategy.newImplementationRequired===true&&x.codeStrategy.verbatimSourceReuseAllowed===false));
assert.equal(artifacts.playbooks.transformativeRecombination.enabled,true);
assert.equal(artifacts.playbooks.transformativeRecombination.rawSourceOutputAllowed,false);

const externalScaleSamples=Array.from({length:12},(_,index)=>({
  ...external,
  sampleId:`external-black-box-scale-run-${index+1}`,
  project:`blackbox-scale-${index+1}`,
  sourceRevision:`sha256:scale-${index+1}`,
  provenance:{...external.provenance,sourceRevision:`sha256:scale-${index+1}`}
}));
const externalScaleArtifacts=buildPumpArtifacts({trainingSamples:[ordinary,...externalScaleSamples]});
const expectedExternalScaleIds=externalScaleSamples.map(row=>row.sampleId).sort();
for(const taskType of ['coding','bugfix','qa','unity','roblox','graphics','planning','general']){
  const row=externalScaleArtifacts.playbooks.taskTypes[taskType];
  const actualIds=(row.reuse||[]).map(item=>item.id).filter(id=>id.startsWith('external-black-box-')).sort();
  assert.deepEqual(actualIds,expectedExternalScaleIds,`${taskType} must keep every verified external black-box item without topK truncation`);
  assert.equal(row.verifiedExternalBlackBoxReuseCount,externalScaleSamples.length);
  assert.equal(row.verifiedExternalBlackBoxCoveragePct,100);
}
assert.equal(externalScaleArtifacts.playbooks.policy.verifiedExternalBlackBoxAllTaskTypesRequired,true);
assert.equal(externalScaleArtifacts.playbooks.policy.verifiedExternalBlackBoxTruncationForbidden,true);

const ingestWorkflow=fs.readFileSync('.github/workflows/vibe2-distillation-ingest.yml','utf8');
const localTrainingWorkflow=fs.readFileSync('.github/workflows/vibe2-local-distillation-train.yml','utf8');
assert.match(ingestWorkflow,/VIBE2_LEARNING_RUNTIME_BRANCH:\s*vibe2-learning-runtime/);
assert.match(ingestWorkflow,/git push --force-with-lease=/);
assert(!ingestWorkflow.includes('gh pr create'));
assert((localTrainingWorkflow.match(/ref:\s*vibe2-learning-runtime/g)||[]).length>=2);
console.log('PASS Vibe3 Pump verified RAG including Web portable context without Roblox evidence transfer');

 // [회귀] 작업 분류·게임 이름만 같은 무관한 성공 사례와 실패 경고를 추천하지 않는다.
const scopedIndex=buildVibeVerifiedMemoryIndex({
 trainingSamples:[
  {...ordinary,sampleId:'unrelated-same-project',instruction:'ocean weather',output:'wind simulation'},
  {...ordinary,sampleId:'relevant-cross-project',project:'game-b',instruction:'inventory transaction atomicity',output:'checked atomic transaction'},
  {...ordinary,sampleId:'exact-responsible-path',instruction:'capacity bounds',output:'checked bounds',sourcePaths:['server/inventory.luau']}
 ],
 failures:[
  {id:'irrelevant-warning',taskType:'bugfix',project:'game-a',failure:'wind drift'},
  {id:'relevant-warning',taskType:'coding',project:'game-b',failure:'inventory transaction duplicate grant'}
 ],
 trajectories:[{...trajectory,trajectoryId:'trajectory-scoped',request:'ambient lighting',
  metadata:{taskType:'bugfix',project:'game-a',sourcePaths:['server/inventory.luau']},
  candidates:[{id:'path-warning',eligible:false,failure:'arbitrary failure'}]}]
});
const scoped=retrieveVibeVerifiedPatterns({index:scopedIndex,request:'inventory transaction',taskType:'bugfix',project:'game-a',sourcePaths:['server/inventory.luau'],topKSuccess:10,topKFailure:10});
assert(scoped.successes.some(x=>x.entry.id==='relevant-cross-project'));
assert(scoped.successes.some(x=>x.entry.id==='exact-responsible-path'));
assert(!scoped.successes.some(x=>x.entry.id==='unrelated-same-project'));
assert(scoped.failureWarnings.some(x=>x.entry.id==='relevant-warning'));
assert(scoped.failureWarnings.some(x=>x.entry.id==='path-warning'));
assert(!scoped.failureWarnings.some(x=>x.entry.id==='irrelevant-warning'));
assert(scoped.failureWarnings.every(x=>x.entry.positiveTrainingAllowed===false));
const unrelated=retrieveVibeVerifiedPatterns({index:scopedIndex,request:'volcano eruption',taskType:'bugfix',project:'game-a'});
assert.equal(unrelated.successes.length,0);
assert.equal(unrelated.failureWarnings.length,0);
assert.equal(scoped.authority,'retrieval-context-only');
console.log('PASS Vibe3 relevant learning retrieval and source-bound failure warning regression');
