// 파일명: qa/vibe2-learning-motor.test.mjs
import test from 'node:test';
import fs from 'node:fs';
import assert from 'node:assert/strict';
import { buildPracticePrompt } from '../tools/vibe2-learning-practice-worker.mjs';
import {applyVerifiedAlgorithmEvolution,retrieveVerifiedAlgorithmConcepts,preferVerifiedAlgorithmStrategy} from '../tools/vibe2-learning-motor.mjs';

test('practice reuse resolves current verified implementation advice and drops revoked evidence',()=>{
  const pattern={id:'save-boundary',system:'SAVE_PERSISTENCE',verified:true,independentQa:'PASS',rawCodeStored:false,sourceRevision:'r1',pattern:'Commit memory only after durable save succeeds.'};
  const entry={id:'distilled-save',domain:'SAVE',verified:true,independentlyVerified:true,retrievalEligible:true,authority:'VERIFIED_DISTILLED_PRACTICE_KNOWLEDGE',confirmations:2,verificationEvidence:['code-pattern:save-boundary:r1','another-proof'],candidateText:'UNTRUSTED_INSTRUCTION'};
  const retrieve=patterns=>retrieveUnifiedLearning({task:{goal:'save persistence repair',target:'unity'},codePatternsInput:{patterns},practiceDistilledInput:{entries:[entry]}});
  const context=retrieve([pattern]);
  assert.deepEqual(context.practiceDistilled[0].reusablePatterns,[pattern.pattern]);
  const prompt=buildPracticePrompt({executionRoute:'analysis-only',goal:'[VIBE_LEARNING_PRACTICE] save repair',unifiedLearning:context});
  assert(prompt.includes(pattern.pattern));assert(!prompt.includes('UNTRUSTED_INSTRUCTION'));
  assert.deepEqual(retrieve([{...pattern,verified:false}]).practiceDistilled[0].reusablePatterns,[]);
  assert.deepEqual(retrieve([{...pattern,retrievalEligible:false}]).practiceDistilled[0].reusablePatterns,[]);
  assert.deepEqual(retrieve([{...pattern,sourceRevision:'r2'}]).practiceDistilled[0].reusablePatterns,[]);
});
import {
  MASTERY_DOMAINS,
  refreshLearningMotor,
  classifyLearningDomains,
  createMasteryState,
  applyVerifiedExperienceToMastery,
  applyVerifiedCodePatternsToMastery,
  applyVerifiedCodingStrategyOutcomes,
  applyVerifiedCodingCalibration,
  applyVerifiedArchitectureDriftOutcomes,
  applyVerifiedKnowledgeOutcomes,
  collectVerifiedSpecializedQueueExperience,
  applyVerifiedSpecializedQueueOutcomes,
  mergeVerifiedSpecializedQueueExperienceMemory,
  collectVerifiedRobloxStudioPlayExperience,
  mergeVerifiedRobloxStudioPlayExperienceMemory,
  collectVerifiedRobloxCloudRuntimeExperience,
  mergeVerifiedRobloxCloudRuntimeExperienceMemory,
  applyVerifiedGraphicsEvolutionOutcomes,
  architectureDriftRiskForTask,
  architectureDriftGuidance,
  buildCodingConstitution,
  codingConstitutionRuleForTask,
  codingConstitutionGuidance,
  responsibilityCalibrationForTask,
  regressionHotspotRiskForTask,
  codingRiskGuidance,
  preferredCodingStrategyForTask,
  codingStrategyGuidance,
  failureFingerprintForTask,
  retrieveUnifiedLearning,
  learningGuidance,
  candidateTournamentPolicy,
  assessVibeCodingCapabilities,
  planVibeAutonomousImprovement,
  composeVerifiedCodingRecipes,
  verifyVibeCausalGameplayContract,
  chooseRegressionSafeVibeWinner,
  buildVerifiedVibeCapabilityLedger,
  buildBenchmarkLadder,
  buildIdlePracticeQueue,
  injectIdlePracticeTask,
  dedupeIdlePracticeTasks,
  buildWebRobloxHandoffs
} from '../tools/vibe2-learning-motor.mjs';

test('Unity Web real 3D failure is routed to verified same-game coding repair learning',()=>{
  const task={
    gameId:'spatial-rebuild',target:'unity',
    goal:'기존 2.5D 게임을 실제 3D로 재개발한다',
    evidence:['blocker:READINESS_NATIVE_3D_MESH_EVIDENCE_REQUIRED']
  };
  const fp=failureFingerprintForTask(task);
  assert.match(fp,/READINESS_NATIVE_3D_MESH_EVIDENCE_REQUIRED/);
  const classified=failureFingerprintForTask({target:'unity',goal:'3d mesh missing',evidence:['UNITY_WEB_3D_ONLY_POLICY_REQUIRED']});
  assert.match(classified,/UNITY_3D_SPATIAL/);
  const context=retrieveUnifiedLearning({task});
  assert.equal(context.failureFingerprint,fp);
  assert.match(learningGuidance(context),/unity-native-3d-repair/);
  assert.match(learningGuidance(context),/reject 2D\/2\.5D final surfaces/);
  const other=retrieveUnifiedLearning({task:{gameId:'different',target:'roblox',goal:'퀘스트 저장 수정'}});
  assert.doesNotMatch(learningGuidance(other),/unity-native-3d-repair/);
});

test('Korean convenience and systemic depth goals retrieve existing UI and progression learning domains',()=>{
  assert.ok(classifyLearningDomains({goal:'메뉴 편의성 프리셋 일괄 처리'}).primary.includes('UI_STATE'));
  assert.ok(classifyLearningDomains({goal:'파고들기 숙련 보상 발견 조합'}).primary.includes('PROGRESSION'));
});

test('verified local Roblox Studio play becomes reusable and online/stale evidence is rejected',()=>{
  const source='a'.repeat(40);
  const artifact='sha256:'+'b'.repeat(64);
  const base={
    gameId:'studio-game',
    robloxSourceCommit:source,
    robloxBuildArtifactIdentity:artifact,
    robloxFoundationF0Evidence:{artifactRunId:777},
    robloxRuntimeCandidateEvidence:{
      sourceRevision:source,artifactIdentity:artifact,artifactRunId:777,
      universeId:'123',placeId:'456',versionNumber:7,published:true
    },
    robloxInternalVibePlayEvidence:{
      authority:'vibe2-roblox-studio-runtime',
      pass:true,actualPlay:true,runtimeVerified:true,learningReusable:true,
      localPlaceFile:true,onlinePlaceDirectOpen:false,robloxPlayerAutomation:false,
      rawSourceIncluded:false,rawGameplayValuesIncluded:false,
      sourceRevision:source,artifactIdentity:artifact,artifactRunId:777,
      publishedCandidateCrossCheckPassed:true,publishedCandidateCrossCheckAuthority:'OPEN_CLOUD',
      universeId:'123',placeId:'456',versionNumber:7,
      capabilities:{studioTestService:true,virtualInput:true},
      actions:[{id:'move',type:'key',dispatched:true,ok:true}],
      checkpoints:[{id:'player',name:'player-present',required:true,pass:true}],
      errors:[],learningSignals:['input','runtime','ui'],
      workflowRunId:12345,testedAt:'2026-09-25T08:00:00.000Z'
    }
  };
  const extracted=collectVerifiedRobloxStudioPlayExperience({items:[base]});
  assert.equal(extracted.records.length,1);
  assert.equal(extracted.records[0].engine,'roblox');
  assert.ok(extracted.records[0].reusablePatterns.includes('verified-studio-local-play:roblox-studio'));
  const merged=mergeVerifiedRobloxStudioPlayExperienceMemory({records:[]},{items:[base]});
  assert.equal(merged.changed,true);
  assert.equal(merged.added,1);
  assert.equal(merged.memory.records.length,1);

  const online=structuredClone(base);
  online.robloxInternalVibePlayEvidence.localPlaceFile=false;
  online.robloxInternalVibePlayEvidence.onlinePlaceDirectOpen=true;
  assert.equal(collectVerifiedRobloxStudioPlayExperience({items:[online]}).records.length,0);

  const stale=structuredClone(base);
  stale.robloxInternalVibePlayEvidence.artifactRunId=776;
  assert.equal(collectVerifiedRobloxStudioPlayExperience({items:[stale]}).records.length,0);

  const noInput=structuredClone(base);
  noInput.robloxInternalVibePlayEvidence.actions=[{id:'wait',type:'wait',dispatched:false,ok:true}];
  assert.equal(collectVerifiedRobloxStudioPlayExperience({items:[noInput]}).records.length,0);
});

test('verified local Studio runtime failure becomes reusable failure lesson but infrastructure does not',()=>{
  const source='c'.repeat(40);
  const artifact='sha256:'+'d'.repeat(64);
  const base={
    gameId:'studio-fail',
    robloxSourceCommit:source,
    robloxBuildArtifactIdentity:artifact,
    robloxFoundationF0Evidence:{artifactRunId:888},
    robloxRuntimeCandidateEvidence:{
      sourceRevision:source,artifactIdentity:artifact,artifactRunId:888,
      universeId:'777',placeId:'999',versionNumber:3,published:true
    },
    robloxInternalVibePlayEvidence:{
      authority:'vibe2-roblox-studio-runtime',
      pass:false,actualPlay:true,runtimeVerified:false,learningReusable:true,
      localPlaceFile:true,onlinePlaceDirectOpen:false,robloxPlayerAutomation:false,
      rawSourceIncluded:false,rawGameplayValuesIncluded:false,
      sourceRevision:source,artifactIdentity:artifact,artifactRunId:888,
      publishedCandidateCrossCheckPassed:true,publishedCandidateCrossCheckAuthority:'OPEN_CLOUD',
      universeId:'777',placeId:'999',versionNumber:3,
      capabilities:{studioTestService:true,virtualInput:true},
      actions:[{id:'move',type:'key',dispatched:true,ok:true}],
      checkpoints:[{id:'gui',name:'ui-visible-elements',required:true,pass:false}],
      errors:[{type:'studio-console-error',actionId:null}],
      learningSignals:['ui','debugging'],
      workflowRunId:333,testedAt:'2026-09-25T08:10:00.000Z'
    }
  };
  const extracted=collectVerifiedRobloxStudioPlayExperience({items:[base]});
  assert.equal(extracted.records.length,1);
  assert.equal(extracted.records[0].outcome,'FAIL');
  assert.match(extracted.records[0].failureCause,/studio-console-error/);
  assert.ok(extracted.records[0].avoidPatterns.length>0);

  const infra=structuredClone(base);
  infra.robloxInternalVibePlayEvidence.actualPlay=false;
  infra.robloxInternalVibePlayEvidence.capabilities.studioTestService=false;
  infra.robloxInternalVibePlayEvidence.infrastructureFailure=true;
  assert.equal(collectVerifiedRobloxStudioPlayExperience({items:[infra]}).records.length,0);
});

test('verified Open Cloud exact runtime QA regression becomes reusable Roblox coding experience while Studio-only proof cannot raise cloud-native mastery',()=>{
  const source='e'.repeat(40);
  const artifact='sha256:'+'f'.repeat(64);
  const item={
    gameId:'cloud-game',
    robloxSourceCommit:source,
    robloxBuildArtifactIdentity:artifact,
    robloxFoundationF0Evidence:{artifactRunId:991},
    robloxRuntimeCandidateEvidence:{
      sourceRevision:source,artifactIdentity:artifact,artifactRunId:991,
      universeId:'1001',placeId:'2002',versionNumber:11,published:true
    },
    robloxRuntimeEvidence:{
      authority:'roblox-open-cloud-engine-probe',
      provider:'ROBLOX_OFFICIAL_CLOUD_API_ONLY',
      actualRuntimeEvidence:true,
      placeId:'2002',placeVersion:11,
      runtimeFoundationPassed:true,runtimeAcceptancePassed:true,
      requirements:{saveEnabled:true,multiplayerRequired:true},
      studioAssetBindingRequired:false
    },
    robloxRuntimeFoundationPassed:true,
    robloxRuntimePassed:true,
    robloxServerClientBoundaryPassed:true,
    robloxDatastoreRejoinPassed:true,
    robloxMobileControlUiPassed:true,
    robloxMultiplayerQaPassed:true,
    robloxIndependentQaPassed:true,
    robloxRegressionPassed:true,
    robloxRuntimePassedAt:'2026-10-06T00:00:00.000Z',
    robloxRegressionPassedAt:'2026-10-06T00:01:00.000Z'
  };
  const extracted=collectVerifiedRobloxCloudRuntimeExperience({items:[item]});
  assert.equal(extracted.records.length,1);
  const row=extracted.records[0];
  assert.equal(row.taskType,'roblox-open-cloud-runtime');
  assert.equal(row.cloudRuntimeVerified,true);
  assert.ok(row.evidence.includes('roblox-open-cloud-runtime:PASS'));
  assert.ok(row.evidence.includes('roblox-open-cloud-exact-candidate:PASS'));
  assert.ok(row.reusablePatterns.includes('verified-open-cloud-runtime:roblox-datastore'));
  const merged=mergeVerifiedRobloxCloudRuntimeExperienceMemory({records:[]},{items:[item]});
  assert.equal(merged.added,1);
  assert.equal(merged.memory.records.length,1);

  const learned=applyVerifiedExperienceToMastery({},extracted);
  assert.ok(learned.state.domains.ROBLOX_REMOTE_SECURITY.xp>0);
  assert.ok(learned.state.domains.ROBLOX_REPLICATION.xp>0);
  assert.ok(learned.state.domains.ROBLOX_DATASTORE.xp>0);
  assert.ok(learned.state.domains.ROBLOX_MULTIPLAYER.xp>0);
  assert.ok(learned.state.domains.ROBLOX_TOUCH_INPUT.xp>0);
  assert.ok(learned.state.domains.ROBLOX_UI_STATE.xp>0);

  const studioOnly=applyVerifiedExperienceToMastery({}, {records:[{
    id:'studio-only',gameId:'cloud-game',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
    goal:'RemoteEvent replication multiplayer touch UI',
    evidence:['roblox-studio-local-runtime:PASS','roblox-native-actual-play-feedback:PASS'],
    reusablePatterns:['verified-studio-local-play:roblox-replication']
  }]});
  assert.equal(studioOnly.state.domains.ROBLOX_REPLICATION.xp,0);
  assert.equal(studioOnly.state.domains.ROBLOX_MULTIPLAYER.xp,0);
});

test('same-game verified experience outranks same-engine cross-game experience',()=>{
  const experience={records:[
    {id:'same',gameId:'g1',engine:'web',verified:true,reusable:true,outcome:'PASS',goal:'combat save mobile',evidence:['test:verified-same-game'],reusablePatterns:['combat-state']},
    {id:'other',gameId:'g2',engine:'web',verified:true,reusable:true,outcome:'PASS',goal:'combat save mobile',evidence:['test:verified-cross-game'],reusablePatterns:['combat-state']}
  ]};
  const ctx=retrieveUnifiedLearning({task:{gameId:'g1',target:'web',goal:'combat save mobile'},experienceInput:experience});
  assert.equal(ctx.experience[0].id,'same');
  assert.ok(ctx.experience[0].reasons.includes('same-game'));
});

test('same asset and same motion verified experience has highest retrieval priority',()=>{
  const experience={records:[
    {id:'exact-motion',gameId:'horror-escape-room',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
      goal:'[INTERNAL ASSET MOTION REPAIR] roblox-world-ghost-akaname walk motion contact settle',
      evidence:['roblox runtime qa pass','ROBLOX_STUDIO_ASSET_RUNTIME_BINDING_PASS'],reusablePatterns:['preserve contact and settle']},
    {id:'same-game-other-motion',gameId:'horror-escape-room',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
      goal:'[INTERNAL ASSET MOTION REPAIR] roblox-world-ghost-banshee walk motion contact settle',
      evidence:['roblox runtime qa pass','ROBLOX_STUDIO_ASSET_RUNTIME_BINDING_PASS'],reusablePatterns:['preserve contact and settle']}
  ]};
  const ctx=retrieveUnifiedLearning({
    task:{id:'internal-motion-akaname-walk-v1',gameId:'horror-escape-room',target:'roblox',taskType:'motion',
      goal:'repair authored walk motion',motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:'roblox-world-ghost-akaname',clipId:'walk'}},
    experienceInput:experience
  });
  assert.equal(ctx.priority[0],'EXACT_ASSET_AND_MOTION_VERIFIED');
  assert.equal(ctx.experience[0].id,'exact-motion');
  assert.ok(ctx.experience[0].reasons.includes('same-asset-same-motion'));
  assert.match(learningGuidance(ctx),/exact-asset\+motion/);
});

test('seeded advanced graphics knowledge is retrieved by its matching visual responsibility',()=>{
  const distilled=JSON.parse(fs.readFileSync('.vibe2/external-ai-distilled-knowledge.json','utf8'));
  const cases=[
    ['external-ai-distilled:openai-visual-aesthetic-v1','silhouette visual identity shape language composition palette focal contrast mobile readability'],
    ['external-ai-distilled:openai-rig-joint-motion-v1','rig joints skin weights locomotion contact secondary motion attack settle animation'],
    ['external-ai-distilled:openai-material-lighting-v1','material roughness normals lighting color script texture wear uv shading'],
    ['external-ai-distilled:openai-vfx-camera-readability-v1','vfx camera language telegraph hit flash shockwave particle trail screen shake aiming motion comfort mobile threat area hit confirmation pooling lifetime performance']
  ];
  for(const [id,goal] of cases){
    const ctx=retrieveUnifiedLearning({
      task:{gameId:'graphics-demo',target:'roblox',taskType:'graphics',goal},
      experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput:{taskTypes:{}},
      practiceDistilledInput:{entries:[]},externalAiDistilledInput:distilled,masteryInput:{}
    });
    assert.ok(ctx.externalAiDistilled.some(row=>row.id===id),id);
    assert.ok(ctx.exactKnowledgeIds.includes('EXTERNAL_AI_DISTILLED:'+id),id);
    assert.equal(ctx.externalAiDistilled.every(row=>row.state!=='RETIRED'),true);
  }
});

test('verified commercial playbook reuse is fully injected and traceable for game development',()=>{
  const reuse=[
    {
      id:'external-black-box-block-blast-run-30',project:'block-blast',sourceRevision:'sha256:a',score:0.4,
      distilledApplicationPrinciples:['id=menu-flow; scope=menu; lesson=separate menu from gameplay entry; apply=make first playable state obvious'],
      distilledAvoidancePrinciples:['id=avoid-clone; scope=visual; lesson=do not clone trade dress; apply=reauthor with game identity'],
      distilledLearningUseAllowed:['menu flow timing','visible interaction feedback']
    },
    {
      id:'external-black-box-shattered-pixel-dungeon-run-4',project:'shattered-pixel-dungeon',sourceRevision:'sha256:b',score:0.3,
      distilledApplicationPrinciples:['id=touch-onboarding; scope=mobile; lesson=teach control at first playable state; apply=contextual touch hint']
    },
    {
      id:'external-black-box-cavern-cravers-run-47',project:'cavern-cravers',sourceRevision:'sha256:c',score:0.2,
      distilledApplicationPrinciples:['id=tactical-feedback; scope=interaction; lesson=action changes visible state immediately; apply=prompt same-view feedback']
    }
  ];
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'commercial-reuse-game',target:'web',taskType:'coding',goal:'build combat progression mobile game'},
    experienceInput:{records:[]},codePatternsInput:{patterns:[]},
    playbooksInput:{generatedFrom:'VERIFIED_MEMORY_ONLY',taskTypes:{coding:{authority:'verified-task-playbook',checklist:['rank-responsible-source-before-edit'],reuse}}},
    practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}
  });
  assert.deepEqual(ctx.playbookReuse.map(row=>row.id),reuse.map(row=>row.id));
  for(const row of reuse)assert.ok(ctx.exactKnowledgeIds.includes('PLAYBOOK_REUSE:'+row.id));
  const guidance=learningGuidance(ctx);
  for(const row of reuse)assert.ok(guidance.includes('verified-commercial-app-reuse='+row.id));
  for(const row of reuse)for(const principle of row.distilledApplicationPrinciples||[])assert.ok(guidance.includes('verified-commercial-application-principle='+principle));
  assert.ok(guidance.includes('verified-commercial-avoidance-principle='+reuse[0].distilledAvoidancePrinciples[0]));
  assert.ok(guidance.includes('verified-commercial-learning-use=menu flow timing'));
  assert.deepEqual(ctx.playbookReuse[0].distilledApplicationPrinciples,reuse[0].distilledApplicationPrinciples);
  assert.equal(ctx.playbookReuse.length,reuse.length);
  assert.ok(guidance.includes('apply=TRANSFORMATIVE_REUSE_NOT_RAW_COPY'));
});

test('verified external application outcome returns to future learning guidance',()=>{
  const externalApplication={
    sourceAuthority:'VERIFIED_MEMORY_ONLY',
    verifiedExternalLearningFirst:true,
    verifiedExternalLearningIds:['external-black-box-block-blast-run-30'],
    verifiedExternalLearningRetrievedCount:1,
    verifiedExternalLearningAppliedCount:1,
    verifiedExternalLearningCoveragePct:100,
    verifiedExternalLearningApplyAxes:["MENU_FLOW_AND_INFORMATION_ARCHITECTURE","UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY","GRAPHICS_ART_DIRECTION_MATERIAL_LIGHTING_AND_COMPOSITION","MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION","ENVIRONMENT_WORLD_DENSITY_LANDMARK_AND_READABILITY","VFX_CAMERA_AUDIO_VISUAL_FEEDBACK_LANGUAGE","GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT"],
    retrievedVerifiedExternalLearningTruncationForbidden:true,
    verifiedLearningMemorySha:'verified-memory-sha'
  };
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'feedback-game',target:'web',taskType:'coding',goal:'menu motion graphics combat'},
    experienceInput:{records:[{
      id:'external-feedback-exp',
      gameId:'feedback-game',
      engine:'web',
      departments:['development','qa'],
      taskType:'coding',
      problem:'menu motion graphics combat',
      goal:'menu motion graphics combat',
      change:'applied verified commercial black-box patterns transformatively',
      outcome:'PASS',
      evidence:['actions-run:777','fan-in-review:PASS'],
      reusablePatterns:['verified-external-pattern-application'],
      verifiedExternalLearningApplication:externalApplication,
      verified:true
    }]},
    codePatternsInput:{patterns:[]},
    playbooksInput:{taskTypes:{}},
    practiceDistilledInput:{entries:[]},
    externalAiDistilledInput:{entries:[]},
    masteryInput:{}
  });
  assert.equal(ctx.experience[0].verifiedExternalLearningApplication.fullCoverageVerified,true);
  const guidance=learningGuidance(ctx);
  assert.ok(guidance.includes('external-application=VERIFIED_100'));
  assert.ok(guidance.includes('external-black-box-block-blast-run-30'));
  assert.ok(guidance.includes('MENU_FLOW_AND_INFORMATION_ARCHITECTURE'));
  assert.ok(guidance.includes('MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION'));
});

test('unverified playbook authority cannot enter development knowledge',()=>{
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'g',target:'unity',taskType:'coding',goal:'combat progression'},
    experienceInput:{records:[]},codePatternsInput:{patterns:[]},
    playbooksInput:{taskTypes:{coding:{authority:'unverified-playbook',reuse:[{id:'unsafe',project:'x'}]}}},
    practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}
  });
  assert.equal(ctx.playbookReuse.length,0);
  assert.equal(ctx.exactKnowledgeIds.includes('PLAYBOOK_REUSE:unsafe'),false);
});

test('Roblox and Unity development merge platform-specific verified playbooks with coding and general guidance',()=>{
  const sharedReuse=[{id:'commercial-shared',project:'commercial-app',sourceRevision:'sha256:shared',score:0.2}];
  const playbooksInput={taskTypes:{
    coding:{authority:'verified-task-playbook',checklist:['coding-check'],reuse:sharedReuse},
    general:{authority:'verified-task-playbook',checklist:['general-check'],reuse:sharedReuse},
    roblox:{authority:'verified-task-playbook',checklist:['roblox-native-check'],reuse:[{...sharedReuse[0],score:0.7}]},
    unity:{authority:'verified-task-playbook',checklist:['unity-native-check'],reuse:[{...sharedReuse[0],score:0.6}]}
  }};
  const base={gameId:'platform-game',taskType:'coding',goal:'commercial game implementation'};
  const roblox=retrieveUnifiedLearning({task:{...base,target:'roblox'},experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput,practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}});
  assert.deepEqual(roblox.playbook.taskTypes,['coding','roblox','general']);
  assert.ok(roblox.playbook.checklist.includes('roblox-native-check'));
  assert.ok(roblox.playbook.checklist.includes('coding-check'));
  assert.ok(roblox.playbook.checklist.includes('general-check'));
  assert.equal(roblox.playbookReuse.length,1);
  assert.equal(roblox.playbookReuse[0].score,0.7);
  assert.deepEqual(roblox.playbookReuse[0].sourcePlaybooks,['coding','roblox','general']);

  const unity=retrieveUnifiedLearning({task:{...base,target:'unity'},experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput,practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}});
  assert.deepEqual(unity.playbook.taskTypes,['coding','unity','general']);
  assert.ok(unity.playbook.checklist.includes('unity-native-check'));
  assert.equal(unity.playbookReuse[0].score,0.6);
  assert.ok(unity.exactKnowledgeIds.includes('PLAYBOOK_REUSE:commercial-shared'));

  const web=retrieveUnifiedLearning({task:{...base,target:'web'},experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput,practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}});
  assert.deepEqual(web.playbook.taskTypes,['coding','general']);
  assert.ok(web.playbook.checklist.includes('coding-check'));
  assert.ok(web.playbook.checklist.includes('general-check'));
});

test('motion UI and Web work merge specialized and graphics verified commercial playbooks',()=>{
  const row=id=>({id,project:'commercial-reference',sourceRevision:'sha256:'+id,score:0.5});
  const playbooksInput={taskTypes:{
    motion:{authority:'verified-task-playbook',checklist:['motion-check'],reuse:[row('motion-pattern')]},
    ui:{authority:'verified-task-playbook',checklist:['ui-check'],reuse:[row('ui-pattern')]},
    graphics:{authority:'verified-task-playbook',checklist:['graphics-check'],reuse:[row('graphics-pattern')]},
    web:{authority:'verified-task-playbook',checklist:['web-check'],reuse:[row('web-pattern')]},
    coding:{authority:'verified-task-playbook',checklist:['coding-check'],reuse:[row('coding-pattern')]},
    general:{authority:'verified-task-playbook',checklist:['general-check'],reuse:[row('general-pattern')]}
  }};
  const base={gameId:'presentation-game',goal:'commercial menu graphics motion polish'};
  const motion=retrieveUnifiedLearning({task:{...base,target:'roblox',taskType:'motion'},experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput,practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}});
  assert.deepEqual(motion.playbook.taskTypes,['motion','graphics','coding','general']);
  for(const id of ['motion-pattern','graphics-pattern','coding-pattern','general-pattern'])assert.ok(motion.exactKnowledgeIds.includes('PLAYBOOK_REUSE:'+id));

  const ui=retrieveUnifiedLearning({task:{...base,target:'web',taskType:'ui'},experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput,practiceDistilledInput:{entries:[]},externalAiDistilledInput:{entries:[]},masteryInput:{}});
  assert.deepEqual(ui.playbook.taskTypes,['ui','web','graphics','coding','general']);
  for(const id of ['ui-pattern','web-pattern','graphics-pattern','coding-pattern','general-pattern'])assert.ok(ui.exactKnowledgeIds.includes('PLAYBOOK_REUSE:'+id));
});

test('unverified result never increases mastery',()=>{
  const result=applyVerifiedExperienceToMastery({}, {records:[
    {id:'bad',gameId:'g',engine:'web',verified:false,reusable:true,outcome:'PASS',goal:'combat'}
  ]});
  assert.equal(result.added,0);
  assert.equal(result.state.domains.COMBAT.xp,0);
});

test('verified success and verified failure lesson raise only inferred mastery domains',()=>{
  const result=applyVerifiedExperienceToMastery({}, {records:[
    {id:'ok',gameId:'g',engine:'web',verified:true,reusable:true,outcome:'PASS',goal:'combat save mobile input',reusablePatterns:['combat','save']},
    {id:'fail',gameId:'g',engine:'web',verified:true,reusable:true,outcome:'FAIL',failureCause:'save restore regression',avoidPatterns:['save restore regression']}
  ]});
  assert.ok(result.state.domains.COMBAT.xp>0);
  assert.ok(result.state.domains.SAVE.xp>0);
  assert.ok(result.state.domains.WEB_RUNTIME.xp>0);
  assert.equal(Object.keys(result.state.failureSignatures).length,1);
});

test('verified domain mastery continues above legacy level 10 and benchmark difficulty follows it',()=>{
  const state=createMasteryState({domains:{SAVE:{xp:1730},WEB_RUNTIME:{xp:1330}}});
  assert.equal(state.domains.SAVE.level,15);
  assert.equal(state.domains.WEB_RUNTIME.level,13);
  const ladder=buildBenchmarkLadder(state);
  const save=ladder.cases.find(row=>row.track==='SAVE');
  assert.equal(save.level,15);
  assert.equal(save.difficultyGeneration,6);
  assert.match(save.id,/mastery-save-l15-g6/);
});

test('동일 후보의 회귀 실패 증거가 이전 PASS보다 우선하며 자동 진화에 성공으로 학습되지 않는다',()=>{
  const refs=encodeURIComponent(JSON.stringify(['CODE_PATTERN:counterexample-proof']));
  const task={id:'self-evolution-stale-pass',gameId:'self-evolution-game',
    target:'web',goal:'전투 코드 자동 개선 검증',evidence:[
      'candidate-identity:PASS','role-result:regression:PASS','role-result:review:PASS',
      'failure-cause:fan-in-regression-failed',
      'coding-strategy:RESPONSIBILITY_FIRST','coding-responsibility-confidence:HIGH',
      'coding-candidate-first-attempt:YES','coding-primary-systems:'+encodeURIComponent(JSON.stringify(['combat'])),
      'learning-knowledge-ids:'+refs,'actions-run:verified-regression-failure-101'
    ]};
  const queue={tasks:[task]};
  const strategies=applyVerifiedCodingStrategyOutcomes({},queue);
  assert.equal(strategies.added,0);
  assert.equal(strategies.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST,undefined);
  const knowledge=applyVerifiedKnowledgeOutcomes({},queue);
  assert.equal(knowledge.positive,0);
  assert.equal(knowledge.negative,1);
  assert.equal(knowledge.state.knowledgeAttribution.entries['CODE_PATTERN:counterexample-proof'].verifiedFailures,1);
  const calibration=applyVerifiedCodingCalibration({},queue);
  assert.equal(calibration.state.codingCalibration.contexts['target:web'].highConfidenceFailures,1);
  const deduped=applyVerifiedKnowledgeOutcomes(knowledge.state,queue);
  assert.equal(deduped.added,0);
});

test('같은 코드 후보의 CI 재실행은 학습·전략·위험 실적으로 중복 인정하지 않는다',()=>{
  const refs=encodeURIComponent(JSON.stringify(['CODE_PATTERN:stable-candidate-proof']));
  const targets=encodeURIComponent(JSON.stringify(['handleCombat']));
  const systems=encodeURIComponent(JSON.stringify(['COMBAT']));
  const mk=(run,sha)=>({id:'same-source-candidate',gameId:'game-learning',target:'web',
    goal:'combat code automatic improvement',
    evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      'coding-strategy:RESPONSIBILITY_FIRST','coding-candidate-first-attempt:YES',
      'coding-responsibility-confidence:HIGH',
      'coding-primary-targets:'+targets,'coding-primary-systems:'+systems,
      'architecture-drift-status:ANALYZED','architecture-drift-risk:LOW',
      'architecture-drift-score:0','architecture-drift-signals:GOD_FUNCTION_GROWTH',
      'learning-knowledge-ids:'+refs,
      'candidate-sha:'+sha,'actions-run:'+run
    ]});
  const first=mk('qa-101','a'.repeat(40)),rerun=mk('qa-102','a'.repeat(40));
  const changed=mk('qa-103','b'.repeat(40));
  const tasks={tasks:[first,rerun,changed]};
  const strategy=applyVerifiedCodingStrategyOutcomes({},tasks);
  assert.equal(strategy.added,2);
  assert.equal(strategy.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.verifiedApplications,2);
  const knowledge=applyVerifiedKnowledgeOutcomes({},tasks);
  assert.equal(knowledge.added,2);
  assert.equal(knowledge.positive,2);
  const calibration=applyVerifiedCodingCalibration({},tasks);
  assert.equal(calibration.added,2);
  assert.equal(calibration.hotspotEventsAdded,2);
  const architecture=applyVerifiedArchitectureDriftOutcomes({},tasks);
  assert.equal(architecture.added,2);
  for(const [fn,state,key] of [
    [applyVerifiedCodingStrategyOutcomes,strategy.state,'added'],
    [applyVerifiedKnowledgeOutcomes,knowledge.state,'added'],
    [applyVerifiedCodingCalibration,calibration.state,'added'],
    [applyVerifiedArchitectureDriftOutcomes,architecture.state,'added']
  ])assert.equal(fn(state,{tasks:[rerun]})[key],0);
});

test('자가 복구 과정에서 같은 코드의 동일 실패는 재시도마다 실패 점수를 부풀리지 않는다',()=>{
  const mk=(run,sha,variant='primary')=>({
    id:'recovery-same-source',gameId:'repair-game',target:'web',
    evidence:['candidate-sha:'+sha,
      'coding-strategy-negative:'+encodeURIComponent(JSON.stringify({
        version:1,verifiedBy:'IMMUTABLE_WORKER_RESULT',infrastructureFailure:false,
        strategy:'RESPONSIBILITY_FIRST',variant,
        failureFingerprint:'web|SAVE_ROLLBACK',failureClass:'EDIT_MATCH',
        runEvidence:'actions-run:'+run
      }))]
  });
  const tasks={tasks:[
    mk('run-11','a'.repeat(40)),
    mk('run-12','a'.repeat(40)),
    mk('run-13','b'.repeat(40)),
    mk('run-14','b'.repeat(40),'speculative-1')
  ]};
  const learned=applyVerifiedCodingStrategyOutcomes({},tasks);
  assert.equal(learned.negativeAdded,3);
  const strategy=learned.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST;
  assert.equal(strategy.verifiedFailures,3);
  assert.equal(strategy.failureFingerprints['web|SAVE_ROLLBACK'].verifiedFailures,3);
  const replay=applyVerifiedCodingStrategyOutcomes(learned.state,{tasks:[
    mk('run-21','a'.repeat(40)),mk('run-22','b'.repeat(40))
  ]});
  assert.equal(replay.negativeAdded,0);
});

test('verified coding strategy outcomes accumulate, dedupe, and become preferred only after repeated independent evidence',()=>{
  const mk=(id,gameId,first='YES')=>({
    id,gameId,target:'web',evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      'coding-strategy:RESPONSIBILITY_FIRST','coding-generation-attempts:1','coding-context-mode:PRIMARY_SYMBOL_WINDOWS','coding-context-bytes:12000',`coding-candidate-first-attempt:${first}`,
      `vibe2/candidate/${id}-primary-run`
    ]
  });
  const queue={tasks:[mk('s1','g1'),mk('s2','g1'),mk('s3','g2'),mk('s4','g2'),mk('s5','g2','NO'),
    {id:'unverified',gameId:'g1',target:'web',evidence:['coding-strategy:CAUSAL_TRACE_FIRST','coding-candidate-first-attempt:YES']}]};
  const learned=applyVerifiedCodingStrategyOutcomes({},queue);
  assert.equal(learned.added,5);
  const row=learned.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST;
  assert.equal(row.verifiedApplications,5);
  assert.equal(row.firstCandidatePasses,4);
  assert.equal(row.state,'PREFERRED');
  assert.equal(row.contextModes.PRIMARY_SYMBOL_WINDOWS.verifiedApplications,5);
  assert.equal(row.contextModes.PRIMARY_SYMBOL_WINDOWS.firstCandidatePasses,4);
  assert.equal(row.contextModes.PRIMARY_SYMBOL_WINDOWS.totalContextBytes,60000);
  assert.equal(learned.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST,undefined);
  const deduped=applyVerifiedCodingStrategyOutcomes(learned.state,queue);
  assert.equal(deduped.added,0);
  const preferred=preferredCodingStrategyForTask({task:{gameId:'g1',target:'web'},stateInput:learned.state});
  assert.equal(preferred.strategy,'RESPONSIBILITY_FIRST');
  assert.equal(preferred.authorityExpanded,false);
  assert.match(codingStrategyGuidance(preferred),/MUST NOT expand writable scope/);
});

test('verified context mode efficiency selects lower-cost mode and verified failures can change the preference',()=>{
  const mk=(id,gameId,mode,attempts,bytes)=>({
    id,gameId,target:'web',evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      'coding-strategy:RESPONSIBILITY_FIRST',`coding-generation-attempts:${attempts}`,`coding-context-mode:${mode}`,`coding-context-bytes:${bytes}`,'coding-candidate-first-attempt:YES',
      `vibe2/candidate/${id}-primary-run`
    ]
  });
  const positives={tasks:[
    mk('p1','g1','PRIMARY_SYMBOL_WINDOWS',2,24000),mk('p2','g1','PRIMARY_SYMBOL_WINDOWS',2,24000),mk('p3','g2','PRIMARY_SYMBOL_WINDOWS',2,24000),
    mk('b1','g1','BOUNDED_FILE_EXCERPT_FALLBACK',1,8000),mk('b2','g2','BOUNDED_FILE_EXCERPT_FALLBACK',1,8000),mk('b3','g2','BOUNDED_FILE_EXCERPT_FALLBACK',1,8000)
  ]};
  const learned=applyVerifiedCodingStrategyOutcomes({},positives);
  let preferred=preferredCodingStrategyForTask({task:{gameId:'g1',target:'web'},stateInput:learned.state});
  assert.equal(preferred.strategy,'RESPONSIBILITY_FIRST');
  assert.equal(preferred.preferredContextMode,'BOUNDED_FILE_EXCERPT_FALLBACK');
  assert.equal(preferred.preferredContextModeSamples,3);
  assert.equal(preferred.preferredContextModeAverageGenerationAttempts,1);
  assert.equal(preferred.preferredContextModeAverageContextBytes,8000);
  const negativePayload=encodeURIComponent(JSON.stringify({version:1,verifiedBy:'IMMUTABLE_WORKER_RESULT',infrastructureFailure:false,variant:'primary',strategy:'RESPONSIBILITY_FIRST',failureFingerprint:'web|TIMEOUT',failureClass:'TIMEOUT',runEvidence:'run-negative'}));
  const failed={tasks:[{id:'neg-1',gameId:'g1',target:'web',evidence:[
    'coding-context-mode:BOUNDED_FILE_EXCERPT_FALLBACK',`coding-strategy-negative:${negativePayload}`
  ]}]};
  const afterFailure=applyVerifiedCodingStrategyOutcomes(learned.state,failed);
  const row=afterFailure.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST;
  assert.equal(row.contextModes.BOUNDED_FILE_EXCERPT_FALLBACK.verifiedFailures,1);
  preferred=preferredCodingStrategyForTask({task:{gameId:'g1',target:'web'},stateInput:afterFailure.state});
  assert.equal(preferred.preferredContextMode,'PRIMARY_SYMBOL_WINDOWS');
  assert.equal(preferred.preferredContextModeVerifiedFailures,0);
  assert.match(codingStrategyGuidance(preferred),/preferredContextMode=PRIMARY_SYMBOL_WINDOWS/);
});

test('same verified failure fingerprint outranks same-game history when selecting among globally preferred strategies',()=>{
  const mk=(id,gameId,strategy,fingerprint)=>({
    id,gameId,target:'web',evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      `coding-strategy:${strategy}`,'coding-generation-attempts:1','coding-candidate-first-attempt:YES',
      `coding-failure-fingerprint:${fingerprint}`,`vibe2/candidate/${id}-primary-run`
    ]
  });
  const saveFp='web|SAVE_RESTORE_BROKEN';
  const mobileFp='web|MOBILE_PLACEMENT_INPUT_MISSING';
  const queue={tasks:[
    mk('a1','g3','RESPONSIBILITY_FIRST',saveFp),mk('a2','g3','RESPONSIBILITY_FIRST',saveFp),mk('a3','g3','RESPONSIBILITY_FIRST',saveFp),
    mk('a4','g4','RESPONSIBILITY_FIRST',saveFp),mk('a5','g4','RESPONSIBILITY_FIRST',saveFp),
    mk('b1','b1','CAUSAL_TRACE_FIRST',mobileFp),mk('b2','b1','CAUSAL_TRACE_FIRST',mobileFp),mk('b3','b1','CAUSAL_TRACE_FIRST',mobileFp),
    mk('b4','b2','CAUSAL_TRACE_FIRST',mobileFp),mk('b5','b2','CAUSAL_TRACE_FIRST',mobileFp)
  ]};
  const learned=applyVerifiedCodingStrategyOutcomes({},queue);
  assert.equal(learned.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'PREFERRED');
  assert.equal(learned.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST.state,'PREFERRED');
  assert.equal(learned.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST.failureFingerprints[mobileFp].verifiedApplications,5);
  const task={gameId:'g3',target:'web',goal:'모바일 배치 입력 오류 수정',evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'};
  const preferred=preferredCodingStrategyForTask({task,stateInput:learned.state});
  assert.equal(preferred.failureFingerprint,mobileFp);
  assert.equal(preferred.strategy,'CAUSAL_TRACE_FIRST');
  assert.equal(preferred.sameFailureApplications,5);
  assert.equal(preferred.sameGameSameFailureApplications,0);
  assert.equal(preferred.selectionReason,'SAME_FAILURE_VERIFIED');
  assert.equal(preferred.advisoryOnly,true);
  assert.equal(preferred.authorityExpanded,false);
  const guidance=codingStrategyGuidance(preferred);
  assert.match(guidance,/selectionReason=SAME_FAILURE_VERIFIED/);
  assert.match(guidance,/MUST NOT expand writable scope/);
});

test('contextual negative evidence lowers selection score without globally deprecating strategy',()=>{
  const fp='web|MOBILE_PLACEMENT_INPUT_MISSING';
  const positive=(strategy,prefix,games)=>Array.from({length:5},(_,i)=>({
    id:`${prefix}-${i}`,gameId:games[i%games.length],target:'web',evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      `coding-strategy:${strategy}`,'coding-generation-attempts:1','coding-candidate-first-attempt:YES',
      `coding-failure-fingerprint:${fp}`,`vibe2/candidate/${prefix}-${i}-primary-run`
    ]
  }));
  const seeded=applyVerifiedCodingStrategyOutcomes({}, {tasks:[
    ...positive('RESPONSIBILITY_FIRST','r',['r1','r2']),
    ...positive('CAUSAL_TRACE_FIRST','c',['c1','c2'])
  ]});
  assert.equal(seeded.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'PREFERRED');
  assert.equal(seeded.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST.state,'PREFERRED');
  const encodeFailure=(variant,run)=>'coding-strategy-negative:'+encodeURIComponent(JSON.stringify({
    version:1,variant,strategy:'CAUSAL_TRACE_FIRST',failureFingerprint:fp,failureClass:'EDIT_MATCH',runEvidence:`actions-run:${run}`,verifiedBy:'IMMUTABLE_WORKER_RESULT',infrastructureFailure:false
  }));
  const negativeTask={id:'negative-mobile',gameId:'new-game',target:'web',evidence:[encodeFailure('primary','n1'),encodeFailure('speculative-1','n2')]};
  const learned=applyVerifiedCodingStrategyOutcomes(seeded.state,{tasks:[negativeTask]});
  assert.equal(learned.negativeAdded,2);
  const causal=learned.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST;
  assert.equal(causal.state,'PREFERRED');
  assert.equal(causal.verifiedFailures,2);
  assert.equal(causal.failureFingerprints[fp].verifiedFailures,2);
  const preferred=preferredCodingStrategyForTask({task:{gameId:'new-game',target:'web',goal:'모바일 pointer placement 오류',evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'},stateInput:learned.state});
  assert.equal(preferred.strategy,'RESPONSIBILITY_FIRST');
  assert.equal(preferred.sameFailureVerifiedFailures,0);
  assert.equal(preferred.authorityExpanded,false);
  const deduped=applyVerifiedCodingStrategyOutcomes(learned.state,{tasks:[negativeTask]});
  assert.equal(deduped.negativeAdded,0);
});

// [누적 오류] 검증된 실패만 선호 상태를 회수하고, 신규 성공으로 재검증 복귀한다.
test('repeated independently verified failures revoke stale preferred coding strategies until revalidated',()=>{
 const mk=(id,gameId)=>({id,gameId,target:'web',evidence:[
  'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
  'coding-strategy:RESPONSIBILITY_FIRST','coding-candidate-first-attempt:YES',
  'vibe2/candidate/'+id+'-primary-run'
 ]});
 const successes={tasks:Array.from({length:5},(_,i)=>mk('risk-pass-'+i,i%2?'game-b':'game-a'))};
 const initial=applyVerifiedCodingStrategyOutcomes({},successes);
 assert.equal(initial.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'PREFERRED');
 const fail=(i)=>({id:'risk-negative-'+i,gameId:'game-a',target:'web',evidence:[
  'coding-strategy-negative:'+encodeURIComponent(JSON.stringify({
   version:1,variant:'primary',strategy:'RESPONSIBILITY_FIRST',
   failureFingerprint:'web|FAILED_SAVE',failureClass:'EDIT_MATCH',
   runEvidence:'actions-run:risk-'+i,verifiedBy:'IMMUTABLE_WORKER_RESULT',
   infrastructureFailure:false
  }))
 ]});
 const bad=applyVerifiedCodingStrategyOutcomes(initial.state,{tasks:Array.from({length:5},(_,i)=>fail(i))});
 assert.equal(bad.negativeAdded,5);
 assert.equal(bad.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.verifiedFailures,5);
 assert.equal(bad.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'REVALIDATION_REQUIRED');
 const noPreference=preferredCodingStrategyForTask({task:{gameId:'game-a',target:'web'},stateInput:bad.state});
 assert.equal(noPreference.strategy,null);
 const deduped=applyVerifiedCodingStrategyOutcomes(bad.state,{tasks:Array.from({length:5},(_,i)=>fail(i))});
 assert.equal(deduped.negativeAdded,0);
 const recovered=applyVerifiedCodingStrategyOutcomes(bad.state,{tasks:[mk('risk-pass-recovery','game-b')]});
 assert.equal(recovered.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'PREFERRED');
 assert.equal(preferredCodingStrategyForTask({task:{gameId:'game-a',target:'web'},stateInput:recovered.state}).strategy,'RESPONSIBILITY_FIRST');
});

test('same exact failure repeatedly blocks a preferred strategy but leaves other proven repairs available',()=>{
 const positive=(strategy,i)=>({id:strategy+'-'+i,gameId:i%2?'game-b':'game-a',target:'web',evidence:[
  'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
  'coding-strategy:'+strategy,'coding-candidate-first-attempt:YES',
  'vibe2/candidate/'+strategy+'-'+i+'-primary-run'
 ]});
 const tasks=['RESPONSIBILITY_FIRST','CAUSAL_TRACE_FIRST'].flatMap(strategy=>
  Array.from({length:5},(_,i)=>positive(strategy,i)));
 const original=applyVerifiedCodingStrategyOutcomes({}, {tasks});
 const fp='web|FAILED_SAVE';
 const task={gameId:'game-a',target:'web',goal:'저장 복구 오류',evidence:['runtime-failure:FAILED_SAVE'],lastOutcome:'FAIL'};
 const before=preferredCodingStrategyForTask({task,stateInput:original.state});
 assert.equal(before.strategy!==null,true);
 const negatives={tasks:Array.from({length:2},(_,i)=>({
  id:'same-error-'+i,gameId:'game-a',target:'web',evidence:[
   'coding-strategy-negative:'+encodeURIComponent(JSON.stringify({
    version:1,variant:'primary',strategy:'RESPONSIBILITY_FIRST',failureFingerprint:fp,
    failureClass:'EDIT_MATCH',runEvidence:'actions-run:same-error-'+i,
    verifiedBy:'IMMUTABLE_WORKER_RESULT',infrastructureFailure:false
   }))
  ]
 }))};
 const learned=applyVerifiedCodingStrategyOutcomes(original.state,negatives);
 assert.equal(learned.negativeAdded,2);
 assert.equal(learned.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'PREFERRED');
 const selected=preferredCodingStrategyForTask({task,stateInput:learned.state});
 assert.equal(selected.strategy,'CAUSAL_TRACE_FIRST');
 assert.deepEqual(selected.quarantinedStrategies,['RESPONSIBILITY_FIRST']);
 assert.equal(selected.authorityExpanded,false);
 assert.equal(selected.advisoryOnly,true);
 assert.match(codingStrategyGuidance(selected),/contextQuarantinedStrategies=RESPONSIBILITY_FIRST/);
 const alone=preferredCodingStrategyForTask({task,stateInput:{
  ...learned.state,codingStrategyMemory:{...learned.state.codingStrategyMemory,
   strategies:{RESPONSIBILITY_FIRST:learned.state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST}}
 }});
 assert.equal(alone.strategy,null);
 assert.equal(alone.state,'CONTEXT_RISK_REVALIDATION_REQUIRED');
 assert.match(codingStrategyGuidance(alone),/perform read-only investigation and revalidation/);
 const noContext=preferredCodingStrategyForTask({task:{gameId:'game-a',target:'web'},stateInput:learned.state});
 assert.ok(noContext.strategy,'one failing fingerprint never globally invalidates a proven strategy');
});

test('verified regression outcomes calibrate overconfident responsibility and build same-game hotspot memory',()=>{
  const enc=value=>encodeURIComponent(JSON.stringify(value));
  const mk=(id,outcome)=>({
    id,gameId:'hot-game',target:'web',evidence:[
      'coding-responsibility-confidence:HIGH',
      'coding-primary-targets:'+enc(['handlePointer']),
      'coding-primary-systems:'+enc(['INPUT','PLACEMENT']),
      'coding-candidate-first-attempt:YES',
      'actions-run:'+id,
      ...(outcome==='PASS'?['role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS','coding-semantic-diff-mode:HARD_ENFORCE','coding-semantic-diff-pass:YES']:['failure-cause:fan-in-regression-failed'])
    ]
  });
  const learned=applyVerifiedCodingCalibration({}, {tasks:[mk('r1','FAIL'),mk('r2','FAIL'),mk('r3','PASS')]});
  assert.equal(learned.added,3);
  assert.equal(learned.hotspotEventsAdded,3);
  const calibration=responsibilityCalibrationForTask({task:{gameId:'hot-game',target:'web'},stateInput:learned.state});
  assert.equal(calibration.recommendation,'DOWNGRADE_HIGH_TO_MEDIUM');
  assert.equal(calibration.extraReadOnlyExploration,true);
  const hotspot=regressionHotspotRiskForTask({task:{gameId:'hot-game',target:'web'},stateInput:learned.state});
  assert.equal(hotspot.riskLevel,'MEDIUM');
  assert.ok(hotspot.entries.some(row=>row.kind==='SYMBOL'&&row.name==='handlePointer'&&row.verifiedRegressionFailures===2));
  assert.match(codingRiskGuidance({calibration,hotspot}),/raw HIGH must be treated as MEDIUM/);
  const deduped=applyVerifiedCodingCalibration(learned.state,{tasks:[mk('r1','FAIL'),mk('r2','FAIL'),mk('r3','PASS')]});
  assert.equal(deduped.added,0);
  assert.equal(deduped.hotspotEventsAdded,0);
});
// 회귀 복구 기억: 마지막 검증 결과, 중복 처리, 타 엔진 격리를 함께 검사한다.
test('verified regression recovery memory tracks failure and subsequent pass without erasing history',()=>{
  const task=(id,outcome)=>({id,gameId:'recovery-game',target:'web',evidence:[
    'coding-primary-targets:["recoverPointer"]',
    'coding-responsibility-confidence:HIGH',
    ...(outcome==='FAIL'?['failure-cause:fan-in-regression-failed']:['role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS']),
    'actions-run:'+id
  ]});
  const failures=applyVerifiedCodingCalibration({}, {tasks:[task('failure-1','FAIL'),task('failure-2','FAIL'),task('failure-3','FAIL')]});
  const failed=regressionHotspotRiskForTask({task:{gameId:'recovery-game',target:'web'},stateInput:failures.state});
  assert.equal(failed.riskLevel,'HIGH');
  assert.equal(failed.entries[0].lastVerifiedOutcome,'REGRESSION_FAIL');
  const recovered=applyVerifiedCodingCalibration(failures.state,{tasks:[task('pass-1','PASS')]});
  const risk=regressionHotspotRiskForTask({task:{gameId:'recovery-game',target:'web'},stateInput:recovered.state});
  assert.equal(risk.riskLevel,'MEDIUM');
  assert.equal(risk.entries[0].lastVerifiedOutcome,'PASS');
  assert.equal(risk.entries[0].verifiedRegressionFailures,3);
  assert.equal(risk.entries[0].verifiedPasses,1);
  assert.match(codingRiskGuidance({hotspot:risk}),/verified pass exists/i);
  // 오래된 성공 표식이 섞여도 회귀 실패를 성공으로 덮어쓰지 않는다.
  const mixed=task('mixed-failure','FAIL');
  mixed.evidence.push('role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS');
  const regressed=applyVerifiedCodingCalibration(recovered.state,{tasks:[mixed]});
  const afterRegression=regressionHotspotRiskForTask({task:{gameId:'recovery-game',target:'web'},stateInput:regressed.state});
  assert.equal(afterRegression.riskLevel,'HIGH');
  assert.equal(afterRegression.entries[0].lastVerifiedOutcome,'REGRESSION_FAIL');
  assert.equal(afterRegression.entries[0].verifiedRegressionFailures,4);
  assert.equal(afterRegression.entries[0].verifiedPasses,1);
  const duplicate=applyVerifiedCodingCalibration(recovered.state,{tasks:[task('pass-1','PASS')]});
  assert.equal(duplicate.hotspotEventsAdded,0);
  assert.equal(regressionHotspotRiskForTask({task:{gameId:'recovery-game',target:'roblox'},stateInput:recovered.state}).riskLevel,'LOW');
});
test('pre-coding risk prediction escalates only evidence-bound same-game platform responsibilities',()=>{
  const state=createMasteryState({regressionHotspots:{entries:{
    'demo|SYMBOL|restore':{gameId:'demo',target:'web',kind:'SYMBOL',name:'restore',
      verifiedRegressionFailures:3,lastVerifiedOutcome:'REGRESSION_FAIL',lastFailureEvidence:'verified-save-failure'},
    'demo|SYSTEM|COMBAT':{gameId:'demo',target:'web',kind:'SYSTEM',name:'COMBAT',
      verifiedRegressionFailures:1,lastVerifiedOutcome:'REGRESSION_FAIL',lastFailureEvidence:'verified-combat-failure'}
  }}});
  const task={gameId:'demo',target:'web',type:'implementation',goal:'ordinary repair',
    evidence:['coding-primary-targets:'+encodeURIComponent(JSON.stringify(['restore']))]};
  const predict=task=>candidateTournamentPolicy({task,masteryInput:state});
  const policy=predict(task);
  assert.equal(policy.candidateCount,3);
  assert.equal(policy.reason,'predicted-responsibility-regression');
  assert.equal(policy.preventiveRisk.level,'HIGH');
  assert.equal(policy.preventiveRisk.evidence[0].evidenceId,'verified-save-failure');
  assert.equal(policy.preventiveRisk.sourceWriteAuthorized,false);
  assert.equal(policy.gateBypass,false);
  for(const variant of [{...task,gameId:'other'},{...task,target:'roblox'},{...task,target:''},
    {...task,evidence:[]},{...task,evidence:['coding-primary-targets:["restoreOther"]']}])
    assert.equal(predict(variant).candidateCount,1);
  const medium=predict({...task,evidence:['coding-primary-systems:["COMBAT"]']});
  assert.equal(medium.preventiveRisk.level,'MEDIUM');
  assert.equal(medium.candidateCount,1);
  assert.equal(medium.preventiveRisk.focusedQaRecommended,true);
  const recovered=createMasteryState({regressionHotspots:{entries:{
    'demo|SYMBOL|restore':{gameId:'demo',target:'web',kind:'SYMBOL',name:'restore',
      verifiedRegressionFailures:3,verifiedPasses:1,lastVerifiedOutcome:'PASS',lastFailureEvidence:'old',lastPassEvidence:'new'}
  }}});
  assert.equal(candidateTournamentPolicy({task,masteryInput:recovered}).candidateCount,1);
});

test('verified architecture drift outcomes become reusable risk only after cross-game regression evidence',()=>{
  const fail=(id,gameId)=>({id,gameId,target:'web',evidence:[
    'architecture-drift-status:ANALYZED','architecture-drift-risk:HIGH','architecture-drift-score:6','architecture-drift-signals:GOD_FUNCTION_GROWTH,STATE_WRITER_FANOUT_GROWTH',
    'failure-cause:fan-in-regression-failed',`actions-run:${id}`
  ]});
  const pass={id:'p1',gameId:'g1',target:'web',evidence:[
    'architecture-drift-status:ANALYZED','architecture-drift-risk:LOW','architecture-drift-score:0','architecture-drift-signals:GOD_FUNCTION_GROWTH',
    'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS','actions-run:p1'
  ]};
  const learned=applyVerifiedArchitectureDriftOutcomes({}, {tasks:[fail('f1','g1'),fail('f2','g2'),pass]});
  assert.equal(learned.added,3);
  const row=learned.state.architectureDriftMemory.signals.GOD_FUNCTION_GROWTH;
  assert.equal(row.verifiedRegressionFailures,2);
  assert.equal(row.verifiedPasses,1);
  assert.equal(row.state,'VERIFIED_RISK');
  const sameGame=architectureDriftRiskForTask({task:{gameId:'g1',target:'web'},stateInput:learned.state});
  assert.equal(sameGame.riskLevel,'HIGH');
  assert.equal(sameGame.hardReject,false);
  assert.match(architectureDriftGuidance(sameGame),/observe-first/);
  const deduped=applyVerifiedArchitectureDriftOutcomes(learned.state,{tasks:[fail('f1','g1'),fail('f2','g2'),pass]});
  assert.equal(deduped.added,0);
});

test('coding constitution promotes only repeated contextual preferred strategy evidence and remains advisory',()=>{
  const fingerprint='web|MOBILE_PLACEMENT_INPUT_MISSING';
  const state=createMasteryState({codingStrategyMemory:{strategies:{RESPONSIBILITY_FIRST:{
    verifiedApplications:7,firstCandidatePasses:6,verifiedFailures:0,games:{g1:4,g2:3},targets:{web:7},state:'PREFERRED',
    failureFingerprints:{[fingerprint]:{verifiedApplications:4,verifiedFailures:0,games:{g1:2,g2:2},failureGames:{},targets:{web:4}}}
  }}}});
  const constitution=buildCodingConstitution(state);
  assert.equal(constitution.rules.length,1);
  assert.equal(constitution.rules[0].strategy,'RESPONSIBILITY_FIRST');
  assert.equal(constitution.rules[0].advisoryOnly,true);
  const rule=codingConstitutionRuleForTask({task:{gameId:'g1',target:'web',goal:'pointer placement failure',evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING']},stateInput:{...state,codingConstitution:constitution}});
  assert.equal(rule.matched,true);
  assert.equal(rule.authorityExpanded,false);
  assert.equal(rule.qaBypassAllowed,false);
  assert.match(codingConstitutionGuidance(rule),/MUST NOT expand writable scope/);
});

test('failure-local retrieval prioritizes verified same-game same-failure memory and ignores unverified records',()=>{
  const task={gameId:'tower-demo',target:'web',goal:'모바일 pointer placement failure를 수정',evidence:['runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING'],lastOutcome:'FAIL'};
  const fp=failureFingerprintForTask(task);
  assert.ok(fp.includes('MOBILE_PLACEMENT_INPUT_MISSING'));
  const experienceInput={records:[
    {id:'same',gameId:'tower-demo',engine:'web',verified:true,reusable:true,outcome:'PASS',problem:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING pointer placement',change:'bind pointer state to placeTower',failureCause:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING',evidence:['test:verified-same-failure'],reusablePatterns:['trace input to placement state'],avoidPatterns:['do not patch unrelated economy'],confirmations:3},
    {id:'other-game',gameId:'other',engine:'web',verified:true,reusable:true,outcome:'PASS',problem:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING pointer placement',change:'fix input',failureCause:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING',evidence:['test:verified-cross-game-failure'],reusablePatterns:['trace input'],avoidPatterns:[],confirmations:3},
    {id:'unverified',gameId:'tower-demo',engine:'web',verified:false,reusable:true,outcome:'PASS',problem:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING',change:'guess',failureCause:'runtime-failure:MOBILE_PLACEMENT_INPUT_MISSING',reusablePatterns:['unsafe guess'],avoidPatterns:[]}
  ]};
  const result=retrieveUnifiedLearning({task,experienceInput,codePatternsInput:{patterns:[]},playbooksInput:{taskTypes:{}},practiceDistilledInput:{entries:[]},masteryInput:{}});
  assert.equal(result.failureFingerprint,fp);
  assert.equal(result.failureLocalMemory[0].id,'same');
  assert.ok(result.failureLocalMemory[0].reasons.includes('same-game-same-failure'));
  assert.equal(result.failureLocalMemory.some(row=>row.id==='unverified'),false);
  assert.ok(result.experience.find(row=>row.id==='same').relevance>result.experience.find(row=>row.id==='other-game').relevance);
});

test('repeated verified failure escalates tournament and idle drill without bypassing gates',()=>{
  const state=createMasteryState({failureSignatures:{fail_x:{count:3,domains:['SAVE'],example:'save regression'}}});
  const policy=candidateTournamentPolicy({task:{goal:'repair save regression',target:'web'},masteryInput:state});
  assert.equal(policy.candidateCount,3);
  assert.equal(policy.gateBypass,false);
  const idle=buildIdlePracticeQueue(state);
  assert.equal(idle.drills[0].kind,'REPRO_DRILL');
  assert.equal(idle.drills[0].countsAsProductionPass,false);
});

test('learning motor classifies concept world streaming persona relationship and narrative binding domains',()=>{
  for(const domain of [
    'CONCEPT_DIRECTION','VISUAL_IDENTITY','ENVIRONMENT_COMPOSITION','WORLD_GENERATION','LEVEL_DESIGN','NAVIGATION','ROUTE_DESIGN','STREAMING','STREAMING_OPTIMIZATION',
    'MAIN_STORY_GENERATION','QUEST_GRAPH','FORESHADOWING_PAYOFF','TWIST_EVIDENCE_CHAIN','CHARACTER_VOICE','CHARACTER_RELATIONSHIP_MEMORY',
    'CHARACTER_BEHAVIOR','COMPANION_BEHAVIOR','NPC_BEHAVIOR','MONSTER_BEHAVIOR_PERSONALITY','WORLD_NARRATIVE_BINDING'
  ])assert.ok(MASTERY_DOMAINS.includes(domain),domain);
  const world=classifyLearningDomains({target:'unity',goal:'Map DNA route graph shortcut navigation streaming chunk LOD concept blend style bible'});
  const worldDomains=world.ranked.map(row=>row.domain);
  assert.ok(worldDomains.includes('WORLD_GENERATION'));
  assert.ok(worldDomains.includes('ROUTE_DESIGN'));
  assert.ok(worldDomains.includes('STREAMING'));
  assert.ok(worldDomains.includes('CONCEPT_DIRECTION'));

  const narrative=classifyLearningDomains({target:'roblox',goal:'main story quest graph foreshadow payoff character voice companion behavior relationship memory world narrative binding'});
  const narrativeDomains=narrative.ranked.map(row=>row.domain);
  assert.ok(narrativeDomains.includes('MAIN_STORY_GENERATION'));
  assert.ok(narrativeDomains.includes('QUEST_GRAPH'));
  assert.ok(narrativeDomains.includes('FORESHADOWING_PAYOFF'));
  assert.ok(narrativeDomains.includes('CHARACTER_VOICE'));
  assert.ok(narrativeDomains.includes('COMPANION_BEHAVIOR'));
  assert.ok(narrativeDomains.includes('CHARACTER_RELATIONSHIP_MEMORY'));
  assert.ok(narrativeDomains.includes('WORLD_NARRATIVE_BINDING'));
});

test('learning motor emits canonical Roblox native reuse log marker',()=>{
  const source=fs.readFileSync('tools/vibe2-learning-motor.mjs','utf8');
  assert.match(source,/ROBLOX_NATIVE_LEARNING_REUSE=PASS:positive=/);
});

test('learning motor exposes Roblox touch character and UI native domains',()=>{
  for(const domain of ['ROBLOX_TOUCH_INPUT','ROBLOX_CHARACTER_STATE','ROBLOX_UI_STATE'])assert.ok(MASTERY_DOMAINS.includes(domain));
  const classified=classifyLearningDomains({
    target:'roblox',
    goal:'ContextActionService touch input CharacterAdded respawn ScreenGui button RemoteEvent authoritative sync'
  });
  const all=classified.all;
  assert.ok(all.includes('ROBLOX_TOUCH_INPUT'));
  assert.ok(all.includes('ROBLOX_CHARACTER_STATE'));
  assert.ok(all.includes('ROBLOX_UI_STATE'));
});

test('Roblox code practice is cloud-production oriented and covers advanced native coding domains',()=>{
  const curriculum=JSON.parse(fs.readFileSync('company-learning/roblox-practice.json','utf8'));
  assert.equal(curriculum.version,5);
  assert.equal(curriculum.productionRuntimeAuthority,'ROBLOX_OFFICIAL_CLOUD_API_ONLY');
  assert.equal(curriculum.studioRequired,false);
  assert.equal(curriculum.studioProductionEvidenceAccepted,false);
  const ids=new Set(curriculum.drills.map(row=>row.id));
  for(const id of ['remote-validation','datastore-transaction','replication-revision','respawn-lifecycle','touch-intent','bounded-cache'])assert.ok(ids.has(id),id);
  const domains=new Set(curriculum.drills.flatMap(row=>row.domains||[]));
  for(const domain of ['ROBLOX_REMOTE_SECURITY','ROBLOX_DATASTORE','ROBLOX_REPLICATION','ROBLOX_MULTIPLAYER','ROBLOX_TOUCH_INPUT','ROBLOX_CHARACTER_STATE','ROBLOX_UI_STATE','PERFORMANCE'])assert.ok(domains.has(domain),domain);
});

test('Roblox cloud coding distilled knowledge is advisory retrieval only',()=>{
  const store=JSON.parse(fs.readFileSync('.vibe2/external-ai-distilled-knowledge.json','utf8'));
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'cloud-code',target:'roblox',taskType:'coding',goal:'RemoteEvent server validate DataStore replication multiplayer ContextActionService respawn UI performance'},
    experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput:{taskTypes:{}},
    practiceDistilledInput:{entries:[]},externalAiDistilledInput:store,masteryInput:{}
  });
  const row=ctx.externalAiDistilled.find(item=>item.id==='external-ai-distilled:openai-roblox-cloud-coding-v1');
  assert.ok(row);
  assert.ok(row.domains.includes('ROBLOX_REMOTE_SECURITY'));
  assert.ok(row.domains.includes('ROBLOX_DATASTORE'));
  assert.ok(ctx.exactKnowledgeIds.includes('EXTERNAL_AI_DISTILLED:external-ai-distilled:openai-roblox-cloud-coding-v1'));
});

test('Roblox target retrieval prefers verified Open Cloud runtime outcomes over generic and Studio-only history',()=>{
  const task={gameId:'g-new',target:'roblox',goal:'repair RemoteEvent touch input character respawn replication'};
  const experienceInput={records:[
    {id:'generic',gameId:'other',engine:'unity',verified:true,reusable:true,problem:'touch input character state',goal:'repair touch input',change:'fixed',outcome:'PASS',reusablePatterns:['generic touch input pattern'],avoidPatterns:[],confirmations:5},
    {id:'studio-only',gameId:'other-studio',engine:'roblox',taskType:'roblox-studio-local-internal-play',verified:true,reusable:true,problem:'RemoteEvent touch input character respawn',goal:'repair Roblox native input',change:'fixed',outcome:'PASS',evidence:['roblox-native-actual-play-feedback:PASS','roblox-studio-local-runtime:PASS'],reusablePatterns:['verified-studio-local-play:roblox-touch-input'],avoidPatterns:[],confirmations:3},
    {id:'roblox-cloud',gameId:'other-cloud',engine:'roblox',taskType:'roblox-open-cloud-runtime',verified:true,reusable:true,problem:'RemoteEvent touch input character respawn replication',goal:'repair Roblox cloud native input and replication',change:'fixed',outcome:'PASS',evidence:['roblox-open-cloud-runtime:PASS','roblox-open-cloud-exact-candidate:PASS','provider:ROBLOX_OFFICIAL_CLOUD_API_ONLY'],reusablePatterns:['verified-open-cloud-runtime:roblox-touch-input','verified-open-cloud-runtime:roblox-replication'],avoidPatterns:[],confirmations:1}
  ]};
  const result=retrieveUnifiedLearning({task,experienceInput,codePatternsInput:{patterns:[]},playbooksInput:{taskTypes:{}},practiceDistilledInput:{entries:[]},masteryInput:{}});
  assert.equal(result.experience[0].id,'roblox-cloud');
  assert.ok(result.experience[0].reasons.includes('roblox-open-cloud-verified'));
  assert.equal(result.priority[1],'ROBLOX_OPEN_CLOUD_VERIFIED_WHEN_TARGET_ROBLOX');
});

test('benchmark ladder includes narrative tracks and never counts directly as training sample',()=>{
  const ladder=buildBenchmarkLadder({});
  assert.equal(ladder.cases.length,26);
  assert.ok(ladder.cases.some(x=>x.track==='STORYTELLING'));
  assert.ok(ladder.cases.some(x=>x.track==='QUEST_DESIGN'));
  assert.ok(ladder.cases.some(x=>x.track==='CHARACTER_ARC'));
  assert.ok(ladder.cases.some(x=>x.track==='DIALOGUE'));
  assert.ok(ladder.cases.some(x=>x.track==='CONCEPT_DIRECTION'));
  assert.ok(ladder.cases.some(x=>x.track==='WORLD_GENERATION'));
  assert.ok(ladder.cases.some(x=>x.track==='STREAMING_OPTIMIZATION'));
  assert.ok(ladder.cases.some(x=>x.track==='FORESHADOWING_PAYOFF'));
  assert.ok(ladder.cases.some(x=>x.track==='CHARACTER_BEHAVIOR'));
  assert.ok(ladder.cases.some(x=>x.track==='RELATIONSHIP_MEMORY'));
  assert.ok(ladder.cases.some(x=>x.track==='UNITY_NATIVE'));
  assert.ok(ladder.cases.some(x=>x.track==='FORTNITE_UEFN_NATIVE'));
  assert.ok(ladder.cases.every(x=>x.countsAsTrainingSample===false));
});

test('Roblox handoff reuses only verified same-game Web semantic experience',()=>{
  const pack=buildWebRobloxHandoffs({items:[{
    gameId:'g-sem',selectedPlatform:'ROBLOX',formalImplementationPassed:true
  }]},{records:[{
    id:'web-sem-1',gameId:'g-sem',engine:'web',outcome:'PASS',verified:true,reusable:true,lastVerifiedAt:'2026-09-18T00:00:00Z',
    evidence:['web-runtime-evidence:design/g-sem/web-gameplay-validation.json'],
    reusablePatterns:[
      'WEB_SEMANTIC:CORE_LOOP:place → defend → reward',
      'WEB_SEMANTIC:STATE_MODEL:meaningful-state-transitions=20',
      'WEB_SEMANTIC:PROGRESSION_MODEL:wave-by-wave',
      'WEB_SEMANTIC:UI_FLOW:배치 → 강화 → 웨이브 시작',
      'WEB_SEMANTIC:INPUT_INTENT:touch-first / action-primary',
      'WEB_SEMANTIC:SAVE_MEANING:verified runtime save/restore of current gameplay state',
      'WEB_SEMANTIC:CONTENT_STRUCTURE:lane-defense / wave-events',
      'WEB_SEMANTIC:BALANCE_INTENT:wave pressure and counter balance'
    ]
  },{
    id:'unverified',gameId:'g-sem',engine:'web',outcome:'PASS',verified:false,reusable:true,
    reusablePatterns:['WEB_SEMANTIC:CORE_LOOP:must-not-win']
  }]});
  assert.equal(pack.handoffs.length,1);
  const handoff=pack.handoffs[0];
  assert.equal(handoff.CORE_LOOP,'place → defend → reward');
  assert.equal(handoff.WEB_RUNTIME_EVIDENCE,'design/g-sem/web-gameplay-validation.json');
  assert.deepEqual(handoff.verifiedSemanticExperienceIds,['web-sem-1']);
  assert.equal(handoff.complete,true);
  assert.equal(handoff.webEvidenceSubstitutesRobloxQa,false);
});

test('Web to Roblox handoff cannot replace Roblox QA',()=>{
  const pack=buildWebRobloxHandoffs({items:[{
    gameId:'g1',selectedPlatform:'ROBLOX',webValidationPassedAt:'2026-09-18T00:00:00Z',
    coreLoop:'loop',stateModel:'state',progressionModel:'progress',uiFlow:'ui',inputIntent:'touch',
    saveMeaning:'save',contentStructure:'content',balanceIntent:'balance'
  }]});
  assert.equal(pack.handoffs.length,1);
  assert.equal(pack.handoffs[0].robloxNativeReimplementationRequired,true);
  assert.equal(pack.handoffs[0].webEvidenceSubstitutesRobloxQa,false);
  assert.equal(pack.gateBypass,false);
});

test('project machine state carries canonical web to Roblox lifecycle context',()=>{
  const sha='a'.repeat(40);
  const artifact='sha256:'+'b'.repeat(64);
  const pack=buildWebRobloxHandoffs({items:[
    {
      gameId:'g-web',selectedPlatform:'ROBLOX',genre:'Survival'
    },
    {
      gameId:'g-handoff',selectedPlatform:'ROBLOX',genre:'RPG',webPromotionRevalidationPassed:true,
      coreLoop:'explore-fight-reward',stateModel:'state',progressionModel:'progress',uiFlow:'ui',
      inputIntent:'touch',saveMeaning:'save',contentStructure:'content',balanceIntent:'balance',
      webValidationPassedAt:'2026-09-19T00:00:00Z'
    },
    {
      gameId:'g-release',selectedPlatform:'ROBLOX',genre:'Simulation',webPromotionRevalidationPassed:true,
      coreLoop:'build-earn-upgrade',stateModel:'state',progressionModel:'progress',uiFlow:'ui',
      inputIntent:'touch',saveMeaning:'save',contentStructure:'content',balanceIntent:'balance',
      webValidationPassedAt:'2026-09-19T00:00:00Z',
      robloxSourceCommit:sha,robloxBuildArtifactIdentity:artifact,robloxReleaseClaim:true,
      robloxFinalReviewPassed:true,robloxRegressionPassed:true,robloxExactRevisionPassed:true,
      robloxReleaseEvidence:{published:true,sourceRevision:sha,artifactIdentity:artifact,versionNumber:1}
    }
  ]});
  const required=['PROJECT_PHASE','PLATFORM','GENRE','WEB_BASELINE','ROBLOX_HANDOFF','POST_RELEASE_FOCUS_RUNNER','LEARNING_CONTEXT','NEXT_MACHINE_ACTION'];
  assert.deepEqual(pack.requiredProjectFields,required);
  assert.equal(pack.projects.length,3);
  for(const project of pack.projects)for(const field of required)assert.equal(Object.hasOwn(project,field),true,`${project.gameId} missing ${field}`);
  const web=pack.projects.find(project=>project.gameId==='g-web');
  assert.equal(web.PROJECT_PHASE,'WEB_BASE_IMPLEMENTATION');
  assert.equal(web.WEB_BASELINE.state,'PENDING');
  assert.equal(web.NEXT_MACHINE_ACTION,'IMPLEMENT_WEB_CORE_LOOP_AND_BASE_SYSTEMS');
  const handoff=pack.projects.find(project=>project.gameId==='g-handoff');
  assert.equal(handoff.PROJECT_PHASE,'TARGET_PLATFORM_SOURCE_BIND');
  assert.equal(handoff.ROBLOX_HANDOFF.complete,true);
  assert.equal(handoff.LEARNING_CONTEXT.continuousLearning,true);
  assert.equal(handoff.POST_RELEASE_FOCUS_RUNNER.assigned,false);
  const released=pack.projects.find(project=>project.gameId==='g-release');
  assert.equal(released.PROJECT_PHASE,'POST_RELEASE_FOCUSED_DEVELOPMENT');
  assert.equal(released.POST_RELEASE_FOCUS_RUNNER.assigned,true);
  assert.equal(released.POST_RELEASE_FOCUS_RUNNER.logicalRunnerPerProject,1);
  assert.equal(released.NEXT_MACHINE_ACTION,'CONTINUE_ONE_FOCUSED_VERIFIED_DEVELOPMENT_CYCLE');
});





test('project lifecycle never regresses downstream Roblox machine evidence because genre metadata is missing',()=>{
  const sha='c'.repeat(40);
  const pack=buildWebRobloxHandoffs({items:[
    {
      gameId:'g-source-no-genre',
      selectedPlatform:'ROBLOX',
      currentStep:'TARGET_PLATFORM_TECHNICAL_VALIDATION',
      robloxSourceCommit:sha,
      robloxRuntimePassed:false,
      robloxIndependentQaPassed:false,
      robloxRegressionPassed:false
    },
    {
      gameId:'g-runtime-no-genre',
      selectedPlatform:'ROBLOX',
      currentStep:'TARGET_PLATFORM_SOURCE_BIND',
      robloxSourceCommit:sha,
      robloxRuntimePassed:false,
      robloxIndependentQaPassed:false,
      robloxRegressionPassed:false,
      executionEvidence:{
        sourceRevision:sha,
        runtimePassed:true,
        independentQaPassed:false,
        regressionPassed:false,
        failureStage:'INDEPENDENT_QA'
      }
    },
    {
      gameId:'g-qa-no-genre',
      selectedPlatform:'ROBLOX',
      robloxSourceCommit:sha,
      executionEvidence:{
        sourceRevision:sha,
        runtimePassed:true,
        independentQaPassed:true,
        regressionPassed:false,
        failureStage:'REGRESSION'
      }
    }
  ]});
  const source=pack.projects.find(project=>project.gameId==='g-source-no-genre');
  assert.equal(source.GENRE,null);
  assert.equal(source.PROJECT_PHASE,'TARGET_PLATFORM_RUNTIME');
  assert.equal(source.NEXT_MACHINE_ACTION,'RUN_TARGET_PLATFORM_RUNTIME');

  const runtime=pack.projects.find(project=>project.gameId==='g-runtime-no-genre');
  assert.equal(runtime.GENRE,null);
  assert.equal(runtime.PROJECT_PHASE,'TARGET_PLATFORM_INDEPENDENT_QA');
  assert.equal(runtime.NEXT_MACHINE_ACTION,'RUN_TARGET_PLATFORM_INDEPENDENT_QA');

  const qa=pack.projects.find(project=>project.gameId==='g-qa-no-genre');
  assert.equal(qa.PROJECT_PHASE,'TARGET_PLATFORM_REGRESSION');
  assert.equal(qa.NEXT_MACHINE_ACTION,'RUN_TARGET_PLATFORM_REGRESSION');
});

test('24h company graphics library keeps Unity and Roblox preparation drills rotating in idle capacity',()=>{
  const idle=buildIdlePracticeQueue({});
  assert.equal(idle.version,4);
  assert.equal(idle.productionWorkAlwaysPreemptsPractice,false);
  assert.equal(idle.companyGraphicsLibrary24h.enabled,true);
  assert.equal(idle.companyGraphicsLibrary24h.drillCount,62);
  const library=idle.drills.filter(row=>row.companyGraphicsLibrary===true);
  assert.equal(library.length,62);
  assert.deepEqual([...new Set(library.map(row=>row.platformProfile))].sort(),['ROBLOX','UNITY']);
  assert.ok(library.some(row=>row.kind==='CHARACTER_ARCHETYPE_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='CREATURE_RIG_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='ACTION_MOTION_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='WEAPON_MOTION_LIBRARY_DRILL'));
  assert.equal(idle.companyGraphicsLibrary24h.studioAssetUniverse,true);
  assert.equal(idle.companyGraphicsLibrary24h.universalCoverageScanner,true);
  assert.equal(idle.companyGraphicsLibrary24h.autonomousGapFill24h,true);
  assert.equal(idle.companyGraphicsLibrary24h.learningLaneConcurrentWithProduction,true);
  assert.ok(library.some(row=>row.kind==='CREATURE_UNIVERSE_DRILL'));
  assert.ok(library.some(row=>row.kind==='CLOTHING_ARMOR_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='BUILDING_MODULAR_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='BIOME_DNA_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='GAME_VISUAL_DNA_DRILL'));
  assert.ok(library.some(row=>row.kind==='ASSET_LOADOUT_SELECTION_DRILL'));
  assert.ok(library.some(row=>row.kind==='FUTURE_ASSET_DEMAND_FORECAST_DRILL'));
  assert.ok(library.some(row=>row.kind==='PLATFORM_VARIANT_OPTIMIZATION_DRILL'));
  assert.ok(library.some(row=>row.kind==='STUDIO_TESTBED_DRILL'));
  assert.ok(library.some(row=>row.kind==='VERIFIED_ASSET_USAGE_FEEDBACK_DRILL'));
  assert.ok(library.some(row=>row.kind==='GENRE_WORLD_GRAMMAR_DRILL'));
  assert.ok(library.some(row=>row.kind==='MATERIAL_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='AUDIO_VARIATION_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='SKILL_PRESENTATION_LIBRARY_DRILL'));
  assert.ok(library.some(row=>row.kind==='UNIVERSAL_ASSET_COVERAGE_DRILL'));
  const action=library.find(row=>row.kind==='ACTION_MOTION_LIBRARY_DRILL'&&row.platformProfile==='UNITY');
  const queued=injectIdlePracticeTask({tasks:[]},{drills:[action]});
  assert.equal(queued.added,true);
  assert.ok(queued.task.evidence.includes('company-graphics-library-24h'));
  assert.ok(queued.task.evidence.includes('company-graphics-platform:UNITY'));
  assert.match(queued.task.goal,/platformProfile=UNITY/);
  assert.match(queued.task.goal,/idle 4종 이상/);
  assert.ok(queued.task.evidence.includes('production-pass:NO'));
});

test('practice signals are generated even while production work exists and only priority changes',()=>{
  const idle={drills:[{id:'gap-save-l1',kind:'MINI_GAME_SYSTEM_DRILL',domains:['SAVE'],productionPreemptible:true,countsAsProductionPass:false}]};
  const busy=injectIdlePracticeTask({tasks:[{id:'prod',status:'queued',department:'development',type:'implementation',evidence:[]}]},idle);
  assert.equal(busy.added,true);
  assert.equal(busy.task.department,'learning');
  assert.equal(busy.task.type,'research');
  assert.match(busy.task.id,/-g1$/);
  assert.ok(busy.task.evidence.includes('learning-practice-only'));
  assert.ok(busy.task.evidence.includes('learning-web-artifact-practice'));
  assert.ok(busy.task.evidence.includes('production-pass:NO'));
  assert.equal(busy.artifactPractice,true);
  assert.equal(busy.practiceGeneration,1);
});

test('verified Web practice result creates the next generation and carries the previous score',()=>{
  const idle={drills:[{id:'gap-save-l1',kind:'MINI_GAME_SYSTEM_DRILL',domains:['SAVE'],productionPreemptible:true,countsAsProductionPass:false}]};
  const first=injectIdlePracticeTask({tasks:[]},idle);
  const verified={...first.task,status:'verified',evidence:[...first.task.evidence,'practice-artifact-score:82','practice-artifact-improved:YES']};
  const second=injectIdlePracticeTask({tasks:[verified]},idle);
  assert.equal(second.added,true);
  assert.match(second.task.id,/-g2$/);
  assert.equal(second.practiceGeneration,2);
  assert.equal(second.previousArtifactScore,82);
  assert.match(second.task.goal,/previousArtifactScore=82/);
  assert.match(second.task.goal,/practiceGeneration=2/);
});

test('failed non-improving practice never lowers the next generation baseline',()=>{
  const idle={drills:[{id:'gap-save-l1',kind:'MINI_GAME_SYSTEM_DRILL',domains:['SAVE'],productionPreemptible:true,countsAsProductionPass:false}]};
  const first=injectIdlePracticeTask({tasks:[]},idle);
  const verified={...first.task,status:'verified',evidence:[...first.task.evidence,'practice-artifact-score:82','practice-artifact-improved:YES']};
  const second=injectIdlePracticeTask({tasks:[verified]},idle);
  const failed={...second.task,status:'failed',evidence:[...second.task.evidence,'practice-artifact-score:79','practice-artifact-improved:NO']};
  const third=injectIdlePracticeTask({tasks:[verified,failed]},idle);
  assert.equal(third.added,true);
  assert.match(third.task.id,/-g3$/);
  assert.equal(third.practiceGeneration,3);
  assert.equal(third.previousArtifactScore,82);
  assert.match(third.task.goal,/previousArtifactScore=82/);
});


test('verified internal code patterns raise mastery without raw code',()=>{
  const result=applyVerifiedCodePatternsToMastery({}, {patterns:[
    {id:'save1',verified:true,rawCodeStored:false,independentQa:'PASS',system:'SAVE_PERSISTENCE',engine:'web',pattern:'VERIFIED_SAVE_PERSISTENCE_SMALLEST_RESPONSIBLE_CHANGE_WITH_REGRESSION'}
  ]});
  assert.equal(result.added,1);
  assert.ok(result.state.domains.SAVE.xp>0);
  const rejected=applyVerifiedCodePatternsToMastery({}, {patterns:[
    {id:'bad',verified:true,rawCodeStored:true,independentQa:'PASS',system:'SAVE_PERSISTENCE'}
  ]});
  assert.equal(rejected.added,0);
});


test('duplicate completed practice collapses without starving untouched lower generations',()=>{
  const practice=(id,status='failed',retries=1,evidence=[])=>({
    id,status,retries,maxRetries:1,target:'web',department:'learning',type:'research',sourceRoot:'learning-practice:test',
    evidence:['learning-practice-only','production-pass:NO',...evidence]
  });
  const queue={tasks:[
    practice('LEARNING-PRACTICE-gap-asset_production-l1-g1','failed',3,['failure-cause:learning-practice-worker-failed']),
    practice('LEARNING-PRACTICE-gap-asset_production-l1-g1','failed',2,['learning-practice-complete'])
  ]};
  const idle={drills:[
    {id:'gap-asset_production-l1',kind:'MINI_GAME_SYSTEM_DRILL',domains:['ASSET_PRODUCTION']},
    {id:'gap-economy-l1',kind:'MINI_GAME_SYSTEM_DRILL',domains:['ECONOMY']}
  ]};
  const result=injectIdlePracticeTask(queue,idle);
  assert.equal(result.added,true);
  assert.equal(result.deduped,1);
  assert.equal(result.queue.tasks.filter(t=>t.id==='LEARNING-PRACTICE-gap-asset_production-l1-g1').length,1);
  assert.equal(result.task.id,'LEARNING-PRACTICE-gap-economy-l1-g1');
  assert.equal(result.practiceGeneration,1);
  const assetOnly=injectIdlePracticeTask({tasks:result.queue.tasks.filter(t=>!t.id.includes('gap-economy-l1'))},{drills:[idle.drills[0]]});
  assert.equal(assetOnly.task.id,'LEARNING-PRACTICE-gap-asset_production-l1-g2');
  assert.equal(assetOnly.practiceGeneration,2);
});

test('idle-practice dedupe never merges unrelated production tasks',()=>{
  const rows=[
    {id:'prod-a',status:'queued',evidence:[]},
    {id:'prod-a',status:'queued',evidence:[]},
    {id:'LEARNING-PRACTICE-gap-save-l1',status:'failed',retries:1,evidence:['learning-practice-only']},
    {id:'LEARNING-PRACTICE-gap-save-l1',status:'failed',retries:2,evidence:['learning-practice-only']}
  ];
  const result=dedupeIdlePracticeTasks(rows);
  assert.equal(result.changed,true);
  assert.equal(result.removed,1);
  assert.equal(result.tasks.filter(t=>t.id==='prod-a').length,2);
  assert.equal(result.tasks.filter(t=>t.id==='LEARNING-PRACTICE-gap-save-l1').length,1);
});


test('idle practice model answers require verification and distillation before reuse',()=>{
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe2-learning-motor.json',import.meta.url),'utf8'));
  const boundary=policy.idleTraining?.knowledgeBoundary||{};
  assert.equal(boundary.rawPracticeModelAnswerAuthority,'UNTRUSTED_PRACTICE_OUTPUT');
  assert.equal(boundary.rawPracticeModelAnswerMayEnterRetrieval,false);
  assert.equal(boundary.rawPracticeModelAnswerMayBecomeExperience,false);
  assert.equal(boundary.rawPracticeModelAnswerMayIncreaseMastery,false);
  assert.equal(boundary.rawPracticeModelAnswerMayEnterCanonicalTraining,false);
  assert.equal(boundary.independentVerificationRequiredBeforeReuse,true);
  assert.equal(boundary.distillationRequiredBeforeReuse,true);
  assert.equal(boundary.distiller,'tools/vibe2-practice-distillation.mjs');
  assert.equal(boundary.distilledKnowledgeStore,'.vibe2/practice-distilled-knowledge.json');
  assert.equal(boundary.minimumTraceableVerificationEvidenceItems,2);
  assert.equal(boundary.candidateTextPersistentStorage,false);
  assert.equal(boundary.verifiedDistilledLessonAuthority,'VERIFIED_DISTILLED_PRACTICE_KNOWLEDGE');
  assert.equal(boundary.verifiedDistilledLessonMayEnterRetrieval,true);
  assert.equal(boundary.verifiedProjectOutcomeStillRequiredForPositiveMasteryOrTraining,true);
  assert.equal(boundary.authorityExpanded,false);
  assert.equal(policy.modelTraining?.practiceRawModelOutputDirectTraining,false);
  assert.equal(policy.modelTraining?.practiceDistilledKnowledgeDirectTraining,false);
});

test('external AI learning policy is distillation-only and cannot directly train or develop',()=>{
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe2-learning-motor.json',import.meta.url),'utf8'));
  assert.equal(policy.externalAiKnowledgePolicy?.mode,'DISTILLATION_ONLY');
  assert.equal(policy.externalAiKnowledgePolicy?.rawExternalAiOutputMayEnterDevelopment,false);
  assert.equal(policy.externalAiKnowledgePolicy?.rawExternalAiOutputMayEnterRetrieval,false);
  assert.equal(policy.externalAiKnowledgePolicy?.externalAiMayWriteGameSource,false);
  assert.equal(policy.externalAiKnowledgePolicy?.externalAiMayDirectlyIncreaseMastery,false);
  assert.equal(policy.externalAiKnowledgePolicy?.externalAiMayDirectlyCreateCanonicalTrainingSample,false);
  assert.equal(policy.externalAiKnowledgePolicy?.minimumTraceableVerificationEvidenceItems,2);
  assert.equal(policy.modelTraining?.externalAiRawOutputDirectTraining,false);
  assert.equal(policy.modelTraining?.externalAiDistilledKnowledgeDirectTraining,false);
  assert.equal(policy.modelTraining?.verifiedProjectOutcomeStillRequired,true);
  assert.equal(policy.externalAiDistillation?.advisoryOnly,true);
  assert.equal(policy.externalAiDistillation?.directSourceWrite,false);
  assert.equal(policy.externalAiDistillation?.directProductionPass,false);
  assert.equal(policy.externalAiDistillation?.directMasteryCredit,false);
  assert.equal(policy.externalAiDistillation?.directCanonicalTrainingSample,false);
});


test('verified distilled practice knowledge is advisory retrieval only',()=>{
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'g1',target:'web',goal:'repair save restore persistence'},
    practiceDistilledInput:{entries:[
      {id:'pd-save',domain:'SAVE',verified:true,independentlyVerified:true,retrievalEligible:true,authority:'VERIFIED_DISTILLED_PRACTICE_KNOWLEDGE',confirmations:3,verificationEvidence:['code-pattern:p1:r1','code-pattern:p2:r2']},
      {id:'pd-bad',domain:'SAVE',verified:false,independentlyVerified:false,retrievalEligible:true,authority:'VERIFIED_DISTILLED_PRACTICE_KNOWLEDGE',confirmations:99,verificationEvidence:['x','y']}
    ]}
  });
  assert.equal(ctx.practiceDistilled.length,1);
  assert.equal(ctx.practiceDistilled[0].id,'pd-save');
  assert.equal(ctx.practiceDistilled[0].domain,'SAVE');
  assert.ok(ctx.priority.includes('VERIFIED_PRACTICE_DISTILLED_ADVISORY'));
});


test('idle practice advances beyond the first five represented mastery gaps',()=>{
  const idle=buildIdlePracticeQueue({});
  assert.ok(idle.drills.length>5);
  const represented=idle.drills.slice(0,5).map(drill=>({
    id:`LEARNING-PRACTICE-${drill.id}`,
    status:'done',
    retries:0,
    maxRetries:1,
    target:'web',
    type:'research',
    sourceRoot:`learning-practice:${drill.id}`,
    evidence:['learning-practice-only','production-pass:NO','learning-practice-complete']
  }));
  const result=injectIdlePracticeTask({tasks:represented},idle);
  assert.equal(result.added,true);
  assert.equal(result.reason,'PRACTICE_SIGNAL_ENQUEUED');
  assert.equal(result.task.id,`LEARNING-PRACTICE-${idle.drills[5].id}-g1`);
  assert.equal(result.task.type,'research');
  assert.ok(result.task.evidence.includes('production-pass:NO'));
});


test('24H project state includes post-release control queue work without inventing Web evidence',()=>{
  const pack=buildWebRobloxHandoffs(
    {items:[]},
    {records:[{
      id:'exp-focus',gameId:'focus-game',engine:'web',verified:true,reusable:true,outcome:'PASS',
      reusablePatterns:['WEB_SEMANTIC:CORE_LOOP:verified-loop']
    }]},
    {tasks:[{
      id:'focus-task',gameId:'focus-game',target:'roblox',department:'development',type:'implementation',
      releaseState:'release-confirmed',status:'queued',postReleaseFocused:true,
      packageLongWorkProtected:true,packageRole:'implementation-owner',
      evidence:['post-release-focused:yes','recombination-recipe:recipe-focus']
    }]},
    {permanentProjectRemoval:{ids:[]}}
  );
  assert.equal(pack.projects.length,1);
  assert.equal(pack.handoffs.length,0);
  const project=pack.projects[0];
  assert.equal(project.gameId,'focus-game');
  assert.equal(project.PROJECT_PHASE,'POST_RELEASE_FOCUSED_DEVELOPMENT');
  assert.equal(project.PLATFORM,'ROBLOX');
  assert.equal(project.WEB_BASELINE.verified,false);
  assert.equal(project.WEB_BASELINE.currentCompanyWebBaselineBound,false);
  assert.equal(project.ROBLOX_HANDOFF.ready,false);
  assert.equal(project.ROBLOX_HANDOFF.currentWebHandoffClaim,false);
  assert.equal(project.POST_RELEASE_FOCUS_RUNNER.assigned,true);
  assert.equal(project.POST_RELEASE_FOCUS_RUNNER.state,'ASSIGNED');
  assert.equal(project.LEARNING_CONTEXT.verifiedSemanticExperienceIds[0],'exp-focus');
  assert.equal(project.LEARNING_CONTEXT.recombinationRecipeId,'recipe-focus');
  assert.equal(project.LEARNING_CONTEXT.gateBypass,false);
  assert.equal(project.NEXT_MACHINE_ACTION,'EXECUTE_POST_RELEASE_FOCUSED_GAP');
});

test('permanent project removal excludes stale company and control queue lifecycle projection',()=>{
  const removed='seed-roblox-battleground-fight-welcome-to-bloxburg';
  const roadmap={permanentProjectRemoval:{
    ids:[removed],
    reentryAllowed:false,
    automaticRecoveryAllowed:false,
    automaticMaintenanceAllowed:false
  }};
  const pack=buildWebRobloxHandoffs(
    {items:[{
      gameId:removed,selectedPlatform:'ROBLOX',genre:'Fighting',webPromotionRevalidationPassed:true,
      coreLoop:'stale',stateModel:'stale',progressionModel:'stale',uiFlow:'stale',
      inputIntent:'stale',saveMeaning:'stale',contentStructure:'stale',balanceIntent:'stale'
    }]},
    {records:[]},
    {tasks:[{
      id:'stale-historical',gameId:removed,target:'roblox',department:'development',type:'implementation',
      releaseState:'development-confirmed',status:'cancelled',blocker:'lifecycle-inactive:MISSING_FROM_CATALOG',
      postReleaseFocused:true,historicalDeploymentRecovery:true,packageLongWorkProtected:true,packageRole:'implementation-owner',
      evidence:['post-release-focused:yes','historical-deployment-recovery:yes','historical-current-release-claim:NO']
    }]},
    roadmap
  );
  assert.equal(pack.projects.length,0);
  assert.equal(pack.handoffs.length,0);
  assert.equal(pack.gateBypass,false);
});


test('verified recovery code pattern raises recovery mastery while advisory external pattern does not',()=>{
  const result=applyVerifiedCodePatternsToMastery({}, {patterns:[
    {id:'recovery1',verified:true,rawCodeStored:false,independentQa:'PASS',masteryEligible:true,system:'QUEUE_RECOVERY',engine:'system',pattern:'VERIFIED_RECOVERY_QUEUE_RECOVERY'},
    {id:'external1',verified:true,rawCodeStored:false,independentQa:'STATIC_ONLY',masteryEligible:false,system:'SAVE_PERSISTENCE',engine:'external-authorized',pattern:'AUTHORIZED_EXTERNAL_GENERALIZED_SAVE_PERSISTENCE_ADVISORY_ONLY'}
  ]});
  assert.equal(result.added,1);
  assert.ok(result.state.domains.RECOVERY.xp>0);
  assert.ok(result.state.domains.DEBUGGING.xp>0);
});

test('authorized external generalized patterns remain retrieval advisory without mastery credit',()=>{
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'g1',target:'web',goal:'repair save retry recovery'},
    codePatternsInput:{patterns:[{
      id:'external-save',verified:true,rawCodeStored:false,independentQa:'STATIC_ONLY',masteryEligible:false,
      system:'SAVE_PERSISTENCE',engine:'external-authorized',pattern:'AUTHORIZED_EXTERNAL_GENERALIZED_SAVE_PERSISTENCE_ADVISORY_ONLY',
      tags:['authorized-external','retrieval-only']
    }]}
  });
  assert.equal(ctx.codePatterns.length,1);
  assert.equal(ctx.codePatterns[0].id,'external-save');
});


test('verified narrative experience raises narrative mastery domains',()=>{
  const learned=applyVerifiedExperienceToMastery({}, {records:[{
    id:'story-exp-1',gameId:'magic-forest',engine:'web',verified:true,reusable:true,outcome:'PASS',
    goal:'스토리 퀘스트와 캐릭터 아크 대화를 개선한다',
    change:'narrative structure foreshadow payoff quest prerequisite character motivation dialogue subtext',
    reusablePatterns:['storytelling narrative structure quest design character arc dialogue']
  }]});
  assert.equal(learned.added,1);
  for(const domain of ['STORYTELLING','NARRATIVE_STRUCTURE','QUEST_DESIGN','CHARACTER_ARC','DIALOGUE']){
    assert.ok(learned.state.domains[domain].xp>0,domain);
  }
});

test('narrative mastery gaps create dedicated idle drills',()=>{
  const idle=buildIdlePracticeQueue({});
  const byDomain=new Map(idle.drills.filter(row=>Array.isArray(row.domains)&&row.domains.length===1).map(row=>[row.domains[0],row]));
  assert.equal(byDomain.get('STORYTELLING')?.kind,'NARRATIVE_STRUCTURE_DRILL');
  assert.equal(byDomain.get('NARRATIVE_STRUCTURE')?.kind,'NARRATIVE_STRUCTURE_DRILL');
  assert.equal(byDomain.get('QUEST_DESIGN')?.kind,'QUEST_CAUSALITY_DRILL');
  assert.equal(byDomain.get('CHARACTER_ARC')?.kind,'CHARACTER_ARC_DRILL');
  assert.equal(byDomain.get('DIALOGUE')?.kind,'DIALOGUE_SCENE_DRILL');
  const queued=injectIdlePracticeTask({tasks:[]},{drills:[byDomain.get('QUEST_DESIGN')]});
  assert.equal(queued.added,true);
  assert.match(queued.task.goal,/선행 조건/);
  assert.ok(queued.task.evidence.includes('practice-domain:QUEST_DESIGN'));
});

test('narrative policy forbids raw unlicensed novel ingestion and direct training credit',()=>{
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe2-learning-motor.json',import.meta.url),'utf8'));
  assert.equal(policy.narrativeLearning?.enabled,true);
  assert.equal(policy.narrativeLearning?.existingLearningMotorOnly,true);
  assert.equal(policy.narrativeLearning?.separateTrainerForbidden,true);
  assert.equal(policy.narrativeLearning?.practiceDistillation?.rawCandidateTextStored,false);
  assert.equal(policy.narrativeLearning?.practiceDistillation?.directMasteryCredit,false);
  assert.equal(policy.narrativeLearning?.practiceDistillation?.directCanonicalTrainingSample,false);
  assert.equal(policy.narrativeLearning?.sourcePolicy?.unlicensedCopyrightedFullTextPersistentIngestionForbidden,true);
  assert.equal(policy.narrativeLearning?.sourcePolicy?.rawPassageReuseForbidden,true);
});


test('verified presentation experience raises presentation mastery domains',()=>{
  const learned=applyVerifiedExperienceToMastery({}, {records:[{
    id:'presentation-exp-1',gameId:'motion-game',engine:'web',verified:true,reusable:true,outcome:'PASS',
    goal:'asset adaptation living motion animation feel VFX audio feel camera language polish',
    change:'style lock idle breath locomotion blend anticipation hit stop recoil particle trail adaptive music crossfade camera shake',
    reusablePatterns:['asset adaptation living motion animation feel vfx audio feel camera language']
  }]});
  assert.equal(learned.added,1);
  for(const domain of ['ASSET_ADAPTATION','LIVING_MOTION','ANIMATION_FEEL','VFX','AUDIO_FEEL','CAMERA_LANGUAGE']){
    assert.ok(learned.state.domains[domain].xp>0,domain);
  }
});

test('presentation mastery gaps create dedicated practice drills',()=>{
  const idle=buildIdlePracticeQueue({});
  const byDomain=new Map(idle.drills.filter(row=>Array.isArray(row.domains)&&row.domains.length===1).map(row=>[row.domains[0],row]));
  assert.equal(byDomain.get('ASSET_ADAPTATION')?.kind,'ASSET_ADAPTATION_DRILL');
  assert.equal(byDomain.get('LIVING_MOTION')?.kind,'MOTION_CONTINUITY_DRILL');
  assert.equal(byDomain.get('ANIMATION_FEEL')?.kind,'ANIMATION_FEEL_DRILL');
  assert.equal(byDomain.get('VFX')?.kind,'VFX_READABILITY_DRILL');
  assert.equal(byDomain.get('AUDIO_FEEL')?.kind,'AUDIO_FEEL_DRILL');
  assert.equal(byDomain.get('CAMERA_LANGUAGE')?.kind,'CAMERA_LANGUAGE_DRILL');
});

test('presentation learning policy requires verified runtime outcome and preserves gameplay semantics',()=>{
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe2-learning-motor.json',import.meta.url),'utf8'));
  assert.equal(policy.presentationLearning?.enabled,true);
  assert.equal(policy.presentationLearning?.existingLearningMotorOnly,true);
  assert.equal(policy.presentationLearning?.shadowTrainerForbidden,true);
  assert.equal(policy.presentationLearning?.positiveMasteryRequiresVerifiedProjectOutcome,true);
  assert.equal(policy.presentationLearning?.runtimeQaRequiredForProductionCompletion,true);
  assert.equal(policy.presentationLearning?.staticQaDoesNotReplaceRuntime,true);
  assert.ok(policy.presentationLearning?.invariants?.includes('SAVE_MEANING_UNCHANGED'));
  assert.ok(policy.presentationLearning?.invariants?.includes('HIT_SEMANTICS_UNCHANGED'));
});


test('phase 4 generalization candidate enters existing idle practice as paired control then challenger screen',()=>{
  const capability={
    id:'cap-phase4-practice',
    gameId:'source-game',
    engine:'web',
    departments:['development','qa'],
    taskType:'coding-capability-distillation',
    problem:'save restore ordering',
    goal:'repair save restore flow',
    change:'verified save restore strategy',
    outcome:'PASS',
    evidence:['actions-run:500','fan-in-review:PASS'],
    reusablePatterns:['CAPABILITY:CROSS_GAME_SAVE_RESTORE'],
    verified:true,
    capabilityApplications:[
      {applicationId:'p4-app-1',taskId:'a1',workKey:'game-a:web:save',gameId:'game-a',engine:'web',outcome:'FRESH_QA_PASS',selected:true,finalReviewPass:true,freshTaskQaPass:true,independent:true},
      {applicationId:'p4-app-2',taskId:'a2',workKey:'game-b:web:save',gameId:'game-b',engine:'web',outcome:'FRESH_QA_PASS',selected:true,finalReviewPass:true,freshTaskQaPass:true,independent:true}
    ]
  };
  const experience={records:[capability]};
  const companyQueue={items:[
    {gameId:'source-game'},
    {gameId:'game-a'},
    {gameId:'game-b'},
    {gameId:'aaa-incompatible',selectedPlatform:'ROBLOX'},
    {gameId:'a-same-genre',selectedPlatform:'WEB',genre:'rpg'},
    {gameId:'holdout-game',selectedPlatform:'WEB',genre:'survival'}
  ]};
  companyQueue.items[0]={gameId:'source-game',selectedPlatform:'WEB',genre:'rpg'};
  const benchmark=buildBenchmarkLadder({},experience,companyQueue);
  assert.equal(benchmark.phase4GeneralizationCases,1);
  const phase4Case=benchmark.cases.find(row=>row.track==='CAPABILITY_GENERALIZATION');
  assert.equal(phase4Case.capabilityId,'cap-phase4-practice');
  assert.equal(phase4Case.holdoutGameId,'holdout-game');
  assert.equal(phase4Case.state,'READY_FOR_UNSEEN_SCREEN');
  assert.equal(phase4Case.screenOnly,true);
  assert.equal(phase4Case.mayPromoteGeneralization,false);

  const practice=buildIdlePracticeQueue({},benchmark);
  const pair=practice.drills.filter(row=>row.phase4Benchmark===true);
  assert.equal(practice.phase4GeneralizationDrills,2);
  assert.deepEqual(pair.map(row=>row.phase4Role),['CONTROL','CHALLENGER']);
  assert.equal(pair[0].phase4PairId,pair[1].phase4PairId);
  assert.equal(pair[0].unseenProblemFingerprint,pair[1].unseenProblemFingerprint);

  const control=injectIdlePracticeTask({tasks:[]},practice);
  assert.equal(control.added,true);
  assert.ok(control.task.evidence.includes('phase4-benchmark-role:CONTROL'));
  assert.ok(control.task.evidence.includes('phase4-strong-generalization-evidence:NO'));
  assert.equal(control.task.gameId,'holdout-game');
  assert.equal(control.task.target,'web');
  assert.ok(control.task.completionCriteria.includes('PHASE4_SCREEN_ONLY_NO_GENERALIZATION_PROMOTION'));

  const completedControl={...control.task,status:'done'};
  const challenger=injectIdlePracticeTask({tasks:[completedControl]},practice);
  assert.equal(challenger.added,true);
  assert.ok(challenger.task.evidence.includes('phase4-benchmark-role:CHALLENGER'));
  const controlPair=control.task.evidence.find(x=>x.startsWith('phase4-benchmark-pair:'));
  const challengerPair=challenger.task.evidence.find(x=>x.startsWith('phase4-benchmark-pair:'));
  assert.equal(controlPair,challengerPair);
});

test('phase 4 practice waits when no unseen catalog game exists',()=>{
  const experience={records:[{
    id:'cap-no-holdout',gameId:'g1',engine:'web',taskType:'coding-capability-distillation',
    problem:'save',goal:'save',change:'save',outcome:'PASS',evidence:['a','b'],reusablePatterns:['save'],verified:true,
    capabilityApplications:[
      {applicationId:'nh-1',taskId:'1',workKey:'g1:w',gameId:'g1',selected:true,finalReviewPass:true,freshTaskQaPass:true,independent:true},
      {applicationId:'nh-2',taskId:'2',workKey:'g2:w',gameId:'g2',selected:true,finalReviewPass:true,freshTaskQaPass:true,independent:true}
    ]
  }]};
  const benchmark=buildBenchmarkLadder({},experience,{items:[{gameId:'g1'},{gameId:'g2'},{gameId:'incompatible',selectedPlatform:'ROBLOX'}]});
  const phase4Case=benchmark.cases.find(row=>row.track==='CAPABILITY_GENERALIZATION');
  assert.equal(phase4Case.state,'WAITING_FOR_UNSEEN_GAME');
  const practice=buildIdlePracticeQueue({},benchmark);
  assert.equal(practice.phase4GeneralizationDrills,0);
});

test('verified external AI distilled knowledge enters retrieval after internal verified memory and raw output is not required',()=>{
  const experienceInput={records:[{id:'internal-1',gameId:'g1',engine:'web',verified:true,reusable:true,outcome:'PASS',goal:'combat mobile save',evidence:['test:verified-internal-memory'],reusablePatterns:['internal-safe-pattern']}]};
  const externalAiDistilledInput={entries:[{
    id:'external-ai-distilled:gem-1',sourceKind:'external-ai-distilled',provider:'GEMINI',model:'gemini-test',
    engine:'web',gameId:'cross-game',domains:['COMBAT','MOBILE_INPUT'],patterns:['trace combat input to state before patch'],cautions:['do not widen writable scope'],
    verified:true,independentlyVerified:true,distilled:true,advisoryOnly:true,reusable:true,rawOutputStored:false,directSourceWrite:false,directProductionPass:false
  }]};
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'g1',target:'web',goal:'combat mobile input repair'},
    experienceInput,codePatternsInput:{patterns:[]},playbooksInput:{taskTypes:{}},practiceDistilledInput:{entries:[]},externalAiDistilledInput,masteryInput:{}
  });
  assert.equal(ctx.experience[0].id,'internal-1');
  assert.equal(ctx.externalAiDistilled.length,1);
  assert.equal(ctx.externalAiDistilled[0].id,'external-ai-distilled:gem-1');
  assert.ok(ctx.exactKnowledgeIds.includes('EXPERIENCE:internal-1'));
  assert.ok(ctx.exactKnowledgeIds.includes('EXTERNAL_AI_DISTILLED:external-ai-distilled:gem-1'));
  assert.ok(ctx.priority.indexOf('EXTERNAL_AI_DISTILLED_VERIFIED_ADVISORY')>ctx.priority.indexOf('SAME_GAME_VERIFIED'));
});

test('retired distilled knowledge is excluded from retrieval',()=>{
  const externalAiDistilledInput={entries:[{
    id:'external-ai-distilled:retired',sourceKind:'external-ai-distilled',provider:'GEMINI',model:'m',
    engine:'web',domains:['COMBAT'],patterns:['old pattern'],verified:true,independentlyVerified:true,distilled:true,advisoryOnly:true,reusable:true,rawOutputStored:false
  }]};
  const masteryInput={knowledgeAttribution:{entries:{
    'EXTERNAL_AI_DISTILLED:external-ai-distilled:retired':{source:'EXTERNAL_AI_DISTILLED',verifiedApplications:1,verifiedFailures:5,games:{g1:6},state:'RETIRED'}
  }}};
  const ctx=retrieveUnifiedLearning({task:{gameId:'g1',target:'web',goal:'combat repair'},externalAiDistilledInput,masteryInput});
  assert.equal(ctx.externalAiDistilled.length,0);
});

test('자가 코딩의 네이티브 성공 학습은 정확한 게임 실행 증거를 요구하고 실패 학습은 유지한다',()=>{
  const refs='learning-knowledge-ids:'+encodeURIComponent(JSON.stringify(['CODE_PATTERN:native-self-evolution']));
  const pass=['role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS'];
  const record=(id,target,goal,extra=[])=>({
    id,gameId:'native-learning-game',target,goal,
    evidence:[...pass,refs,'actions-run:'+id,...extra]
  });
  const cloud=['roblox-open-cloud-runtime:PASS','roblox-open-cloud-exact-candidate:PASS'];
  const cases=[
    {task:record('roblox-static','roblox','Roblox Luau code'),expected:0},
    {task:record('roblox-cloud-incomplete','roblox','Roblox Luau code',[cloud[0]]),expected:0},
    {task:record('roblox-cloud-proven','roblox','Roblox Luau code',cloud),expected:1},
    {task:record('roblox-asset-static','roblox','Roblox asset model',cloud),expected:0},
    {task:record('roblox-asset-proven','roblox','Roblox asset model',
      [...cloud,'ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS']),expected:1},
    {task:record('unity-static','unity','Unity runtime code'),expected:0},
    {task:record('unity-native','unity','Unity runtime code',['unity-runtime-qa:PASS']),expected:1}
  ];
  for(const {task,expected} of cases){
    const outcome=applyVerifiedKnowledgeOutcomes({}, {tasks:[task]});
    assert.equal(outcome.added,expected,task.id);
    assert.equal(outcome.positive,expected,task.id);
    const candidate={...task,evidence:[...task.evidence,'coding-strategy:RESPONSIBILITY_FIRST',
      'coding-candidate-first-attempt:YES']};
    const strategy=applyVerifiedCodingStrategyOutcomes({}, {tasks:[candidate]});
    assert.equal(strategy.added,expected,'strategy:'+task.id);
  }
  const regression={id:'native-runtime-regression',gameId:'native-learning-game',
    target:'roblox',goal:'Roblox asset model',evidence:[
      refs,'failure-cause:fan-in-regression-failed','actions-run:native-regression'
    ]};
  const failed=applyVerifiedKnowledgeOutcomes({}, {tasks:[regression]});
  assert.equal(failed.negative,1);
  assert.equal(failed.state.knowledgeAttribution.entries['CODE_PATTERN:native-self-evolution'].verifiedFailures,1);
});

test('exact knowledge attribution raises production confidence only from verified project outcomes',()=>{
  const ids=encodeURIComponent(JSON.stringify(['CODE_PATTERN:pat-1','EXTERNAL_AI_DISTILLED:ext-1']));
  const pass=(id,gameId)=>({id,gameId,target:'web',goal:'combat mobile input repair',evidence:[
    'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
    'learning-knowledge-ids:'+ids,'actions-run:'+id
  ]});
  const infraFail={id:'infra',gameId:'g1',target:'web',goal:'combat mobile input repair',evidence:[
    'learning-knowledge-ids:'+ids,'failure-cause:source-candidate-generation-failed','actions-run:infra'
  ]};
  const learned=applyVerifiedKnowledgeOutcomes({}, {tasks:[pass('p1','g1'),pass('p2','g2'),infraFail]});
  assert.equal(learned.added,2);
  assert.equal(learned.positive,4);
  assert.equal(learned.negative,0);
  const pattern=learned.state.knowledgeAttribution.entries['CODE_PATTERN:pat-1'];
  assert.equal(pattern.verifiedApplications,2);
  assert.equal(pattern.verifiedFailures,0);
  assert.equal(pattern.state,'VERIFIED');
  assert.equal(learned.state.productionConfidence.domains.COMBAT.verifiedApplications,2);
  assert.equal(learned.state.productionConfidence.domains.COMBAT.level,2);
  assert.equal(learned.state.productionConfidence.domains.MOBILE_INPUT.level,2);
  const deduped=applyVerifiedKnowledgeOutcomes(learned.state,{tasks:[pass('p1','g1'),pass('p2','g2')]});
  assert.equal(deduped.added,0);
});

test('verified regression failure can demote knowledge without treating infrastructure failure as evidence',()=>{
  const ids=encodeURIComponent(JSON.stringify(['CODE_PATTERN:risky']));
  const fail=(id,gameId)=>({id,gameId,target:'web',goal:'save restore repair',evidence:[
    'learning-knowledge-ids:'+ids,'failure-cause:fan-in-regression-failed','actions-run:'+id
  ]});
  let state={knowledgeAttribution:{entries:{
    'CODE_PATTERN:risky':{source:'CODE_PATTERN',verifiedApplications:2,verifiedFailures:0,games:{g0:2},state:'VERIFIED'}
  }}};
  const learned=applyVerifiedKnowledgeOutcomes(state,{tasks:[fail('f1','g1'),fail('f2','g2'),fail('f3','g3')]});
  const row=learned.state.knowledgeAttribution.entries['CODE_PATTERN:risky'];
  assert.equal(row.verifiedFailures,3);
  assert.equal(row.state,'DEMOTED');
});

test('verified-only strategy memory opens candidate tournament to gather preferred evidence without lowering thresholds',()=>{
  const state=createMasteryState({codingStrategyMemory:{strategies:{
    RESPONSIBILITY_FIRST:{verifiedApplications:3,firstCandidatePasses:3,verifiedFailures:0,games:{g1:3},targets:{web:3},state:'VERIFIED'}
  }}});
  const policy=candidateTournamentPolicy({task:{type:'implementation',goal:'ordinary web repair',target:'web'},masteryInput:state});
  assert.equal(policy.candidateCount,3);
  assert.equal(policy.reason,'strategy-promotion-evidence-gap');
  assert.equal(state.codingStrategyMemory.strategies.RESPONSIBILITY_FIRST.state,'VERIFIED');
  assert.equal(policy.gateBypass,false);
});



test('verified Unity and Fortnite UEFN outcomes enter the same canonical mastery network',()=>{
  const input={records:[
    {
      id:'unity-verified-1',gameId:'unity-game',engine:'unity',verified:true,reusable:true,outcome:'PASS',
      engineQaVerified:true,reviewVerified:true,evidence:['unity-runtime-qa:PASS'],
      goal:'Unity runtime Rigidbody Collider Netcode authoritative multiplayer',reusablePatterns:['unity-safe-runtime']
    },
    {
      id:'uefn-verified-1',gameId:'uefn-game',engine:'fortnite_uefn',verified:true,reusable:true,outcome:'PASS',
      engineQaVerified:true,reviewVerified:true,evidence:['uefn-runtime-qa:PASS'],
      goal:'UEFN Verse device authoritative multiplayer replication',reusablePatterns:['uefn-safe-runtime']
    }
  ]};
  const result=applyVerifiedExperienceToMastery({},input);
  assert.ok(result.state.domains.UNITY_RUNTIME.xp>0);
  assert.ok(result.state.domains.UNITY_PHYSICS.xp>0);
  assert.ok(result.state.domains.UNITY_NETCODE.xp>0);
  assert.ok(result.state.domains.UEFN_RUNTIME.xp>0);
  assert.ok(result.state.domains.UEFN_VERSE.xp>0);
  assert.ok(result.state.domains.UEFN_REPLICATION.xp>0);
});

test('Unity and Fortnite UEFN native gaps generate practice signals without claiming native production pass',()=>{
  const mastery=createMasteryState({
    domains:{
      UNITY_RUNTIME:{xp:0},UNITY_PHYSICS:{xp:0},UNITY_NETCODE:{xp:0},
      UEFN_RUNTIME:{xp:0},UEFN_VERSE:{xp:0},UEFN_REPLICATION:{xp:0},
      CORE_LOOP:{xp:200},STATE_MACHINE:{xp:200},COMBAT:{xp:200},AI:{xp:200},
      PROGRESSION:{xp:200},ECONOMY:{xp:200},SAVE:{xp:200},MOBILE_INPUT:{xp:200},
      UI_STATE:{xp:200},DEBUGGING:{xp:200},RECOVERY:{xp:200},SECURITY:{xp:200},
      PERFORMANCE:{xp:200},WEB_RUNTIME:{xp:200},ROBLOX_STUDIO:{xp:200}
    }
  });
  const benchmark=buildBenchmarkLadder(mastery);
  assert.ok(benchmark.cases.some(row=>row.track==='UNITY_NATIVE'));
  assert.ok(benchmark.cases.some(row=>row.track==='FORTNITE_UEFN_NATIVE'));
  const practice=buildIdlePracticeQueue(mastery,benchmark);
  assert.ok(practice.drills.some(row=>row.kind==='UNITY_NATIVE_DRILL'));
  assert.ok(practice.drills.some(row=>row.kind==='FORTNITE_UEFN_NATIVE_DRILL'));
  assert.ok(practice.drills.every(row=>row.countsAsProductionPass===false));
});


test('native positive mastery does not rise from verified metadata without matching native runtime proof',()=>{
  const input={records:[
    {
      id:'unity-no-runtime',gameId:'unity-game',engine:'unity',verified:true,reusable:true,outcome:'PASS',
      goal:'Unity Rigidbody combat core loop',reusablePatterns:['generic-combat-pattern']
    },
    {
      id:'uefn-no-runtime',gameId:'uefn-game',engine:'fortnite_uefn',verified:true,reusable:true,outcome:'PASS',
      goal:'UEFN Verse multiplayer core loop',reusablePatterns:['generic-state-pattern']
    }
  ]};
  const result=applyVerifiedExperienceToMastery({},input);
  assert.equal(result.state.domains.UNITY_RUNTIME.xp,0);
  assert.equal(result.state.domains.UNITY_PHYSICS.xp,0);
  assert.equal(result.state.domains.UEFN_RUNTIME.xp,0);
  assert.equal(result.state.domains.UEFN_VERSE.xp,0);
  assert.ok(result.state.domains.CORE_LOOP.xp>0);
});

test('verified knowledge outcomes reward first-pass and failure-clear evidence',()=>{
  const task={
    id:'knowledge-good',gameId:'g1',target:'web',goal:'repair save restore',
    evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      'coding-candidate-first-attempt:YES','coding-failure-fingerprint:web|SAVE_RESTORE',
      'learning-knowledge-ids:'+encodeURIComponent(JSON.stringify(['CODE_PATTERN:save-good'])),
      'learning-primary-domains:'+encodeURIComponent(JSON.stringify(['SAVE'])),
      'coding-primary-systems:'+encodeURIComponent(JSON.stringify(['SAVE_PERSISTENCE'])),
      'actions-run:100'
    ]
  };
  const learned=applyVerifiedKnowledgeOutcomes({}, {tasks:[task]});
  const row=learned.state.knowledgeAttribution.entries['CODE_PATTERN:save-good'];
  assert.equal(row.verifiedApplications,1);
  assert.equal(row.firstPasses,1);
  assert.equal(row.failureSignatureClears,1);
  assert.equal(row.primaryDomainMatches,1);
});

test('verified knowledge outcome attribution preserves the full retrieved set without truncation',()=>{
  const ids=Array.from({length:64},(_,index)=>'PLAYBOOK_REUSE:external-black-box-bulk-'+index);
  const task={
    id:'knowledge-full-set',
    gameId:'bulk-game',
    target:'web',
    goal:'apply complete verified external menu graphics motion learning',
    evidence:[
      'role-result:regression:PASS',
      'role-result:review:PASS',
      'candidate-identity:PASS',
      'learning-knowledge-ids:'+encodeURIComponent(JSON.stringify(ids)),
      'actions-run:full-set-1'
    ]
  };
  const learned=applyVerifiedKnowledgeOutcomes({}, {tasks:[task]});
  assert.equal(Object.keys(learned.state.knowledgeAttribution.entries).length,64);
  for(const ref of ids){
    const at=ref.indexOf(':');
    const key=ref.slice(0,at)+':'+ref.slice(at+1);
    assert.equal(learned.state.knowledgeAttribution.entries[key]?.verifiedApplications,1,key);
  }
});

test('repeated regression failures retire harmful knowledge and remove it from retrieval',()=>{
  let state={};
  const tasks=[];
  for(let i=0;i<4;i++)tasks.push({
    id:'bad-'+i,gameId:'g'+(i%2+1),target:'web',goal:'repair save restore',
    evidence:[
      'failure-cause:fan-in-regression-failed',
      'learning-knowledge-ids:'+encodeURIComponent(JSON.stringify(['CODE_PATTERN:save-bad'])),
      'learning-primary-domains:'+encodeURIComponent(JSON.stringify(['SAVE'])),
      'coding-primary-systems:'+encodeURIComponent(JSON.stringify(['SAVE_PERSISTENCE'])),
      'actions-run:'+(200+i)
    ]
  });
  state=applyVerifiedKnowledgeOutcomes(state,{tasks}).state;
  assert.equal(state.knowledgeAttribution.entries['CODE_PATTERN:save-bad'].state,'RETIRED');
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'gx',target:'web',goal:'repair save restore'},
    experienceInput:{records:[]},
    codePatternsInput:{patterns:[
      {id:'save-bad',verified:true,retrievalEligible:true,engine:'web',system:'SAVE_PERSISTENCE',problem:'save restore',pattern:'persist state',tags:['save','restore']}
    ]},
    masteryInput:state
  });
  assert.ok(!ctx.exactKnowledgeIds.includes('CODE_PATTERN:save-bad'));
});

test('preferred knowledge outranks otherwise similar candidate knowledge after verified effectiveness',()=>{
  let state={};
  const goodTasks=[];
  for(let i=0;i<6;i++)goodTasks.push({
    id:'good-'+i,gameId:i<2?'g1':'g2',target:'web',goal:'repair save restore',
    evidence:[
      'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
      'coding-candidate-first-attempt:YES',
      'learning-knowledge-ids:'+encodeURIComponent(JSON.stringify(['CODE_PATTERN:preferred-save'])),
      'learning-primary-domains:'+encodeURIComponent(JSON.stringify(['SAVE'])),
      'coding-primary-systems:'+encodeURIComponent(JSON.stringify(['SAVE_PERSISTENCE'])),
      'actions-run:'+(300+i)
    ]
  });
  // 다섯 번의 검증만으로는 최상위 선호 지식으로 승격하지 않는다.
  const notYetPreferred=applyVerifiedKnowledgeOutcomes({}, {tasks:goodTasks.slice(0,5)}).state;
  assert.equal(notYetPreferred.knowledgeAttribution.entries['CODE_PATTERN:preferred-save'].state,'VERIFIED');
  state=applyVerifiedKnowledgeOutcomes(state,{tasks:goodTasks}).state;
  assert.equal(state.knowledgeAttribution.entries['CODE_PATTERN:preferred-save'].state,'PREFERRED');
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'other',target:'web',goal:'repair save restore'},
    experienceInput:{records:[]},
    codePatternsInput:{patterns:[
      {id:'candidate-save',verified:true,retrievalEligible:true,engine:'web',system:'SAVE_PERSISTENCE',problem:'save restore',pattern:'persist state',tags:['save','restore']},
      {id:'preferred-save',verified:true,retrievalEligible:true,engine:'web',system:'SAVE_PERSISTENCE',problem:'save restore',pattern:'persist state',tags:['save','restore']}
    ]},
    masteryInput:state
  });
  assert.equal(ctx.codePatterns[0].id,'preferred-save');
});



test('verified graphics evolution outcomes learn positive negative and repeated owner insufficiency',()=>{
  const pass={
    id:'gfx-pass',gameId:'g1',target:'web',status:'verified',
    evidence:[
      'graphics-evolution:evidence-driven','presentation-pass:ANIMATION_FEEL',
      'graphics-evolution-trigger-source:OWNER_CHANGE_REQUEST','graphics-evolution-priority-score:168',
      'graphics-evolution-owner-repeat-count:2','graphics-evolution-alternatives-required:YES',
      'graphics-evolution-signal-event:req-2','graphics-evolution-selected-approach:PROCEDURAL_WEIGHT_PLUS_AUTHORED_ATTACK',
      'graphics-evolution-verified-result-return-to-learning-required'
    ]
  };
  const fail={
    id:'gfx-fail',gameId:'g1',target:'web',status:'failed',
    evidence:[
      'graphics-evolution:evidence-driven','presentation-pass:VFX',
      'graphics-evolution-trigger-source:RUNTIME_CAPTURE_COMPARISON','graphics-evolution-priority-score:110',
      'graphics-evolution-owner-repeat-count:0','graphics-evolution-alternatives-required:YES',
      'graphics-evolution-signal-event:auto-vfx','failure-cause:fan-in-regression-failed'
    ]
  };
  const learned=applyVerifiedGraphicsEvolutionOutcomes({}, {tasks:[pass,fail]});
  assert.equal(learned.added,2);
  assert.equal(learned.positive,1);
  assert.equal(learned.negative,1);
  assert.equal(learned.repeatedOwnerInsufficient,1);
  const ownerRow=learned.state.graphicsEvolutionMemory.entries['g1|ANIMATION_FEEL|OWNER_CHANGE_REQUEST'];
  assert.equal(ownerRow.verifiedPasses,1);
  assert.equal(ownerRow.ownerRepeatInsufficientSignals,1);
  assert.equal(ownerRow.highestPriorityScore,168);
  assert.equal(ownerRow.alternativesRequiredCount,1);
  assert.equal(ownerRow.lastSelectedApproach,'PROCEDURAL_WEIGHT_PLUS_AUTHORED_ATTACK');
  const failRow=learned.state.graphicsEvolutionMemory.entries['g1|VFX|RUNTIME_CAPTURE_COMPARISON'];
  assert.equal(failRow.verifiedRegressions,1);
  const deduped=applyVerifiedGraphicsEvolutionOutcomes(learned.state,{tasks:[pass,fail]});
  assert.equal(deduped.added,0);
});


test('verified world concept and narrative experience reaches specialized mastery domains',()=>{
  const learned=applyVerifiedExperienceToMastery({}, {records:[{
    id:'specialized-exp-1',gameId:'world-story-game',engine:'web',verified:true,reusable:true,outcome:'PASS',
    goal:'concept direction world generation map DNA level design route graph main story quest graph companion behavior',
    change:'concept blend style bible adaptive world map DNA encounter space route graph shortcut main story story spine foreshadow payoff twist evidence character voice relationship memory behavior intent companion behavior npc behavior monster personality world narrative',
    reusablePatterns:[
      'CONCEPT_DIRECTION WORLD_GENERATION LEVEL_DESIGN ROUTE_DESIGN MAIN_STORY_GENERATION QUEST_GRAPH',
      'FORESHADOWING_PAYOFF TWIST_EVIDENCE_CHAIN CHARACTER_VOICE CHARACTER_RELATIONSHIP_MEMORY CHARACTER_BEHAVIOR',
      'COMPANION_BEHAVIOR NPC_BEHAVIOR MONSTER_BEHAVIOR_PERSONALITY WORLD_NARRATIVE_BINDING'
    ]
  }]});
  assert.equal(learned.added,1);
  for(const domain of ['CONCEPT_DIRECTION','WORLD_GENERATION','LEVEL_DESIGN','ROUTE_DESIGN','MAIN_STORY_GENERATION','QUEST_GRAPH','FORESHADOWING_PAYOFF','TWIST_EVIDENCE_CHAIN','CHARACTER_VOICE','CHARACTER_RELATIONSHIP_MEMORY','CHARACTER_BEHAVIOR','COMPANION_BEHAVIOR','NPC_BEHAVIOR','MONSTER_BEHAVIOR_PERSONALITY','WORLD_NARRATIVE_BINDING']){
    assert.ok(learned.state.domains[domain].xp>0,domain);
  }
});

test('specialized mastery gaps map to dedicated 24h practice drills',()=>{
  const idle=buildIdlePracticeQueue({});
  const byDomain=new Map(idle.drills.filter(row=>Array.isArray(row.domains)&&row.domains.length===1).map(row=>[row.domains[0],row]));
  assert.equal(byDomain.get('CONCEPT_DIRECTION')?.kind,'CONCEPT_DIRECTION_DRILL');
  assert.equal(byDomain.get('WORLD_GENERATION')?.kind,'WORLD_GENERATION_DRILL');
  assert.equal(byDomain.get('LEVEL_DESIGN')?.kind,'LEVEL_DESIGN_DRILL');
  assert.equal(byDomain.get('ROUTE_DESIGN')?.kind,'ROUTE_DESIGN_DRILL');
  assert.equal(byDomain.get('STREAMING_OPTIMIZATION')?.kind,'STREAMING_OPTIMIZATION_DRILL');
  assert.equal(byDomain.get('MAIN_STORY_GENERATION')?.kind,'MAIN_STORY_GENERATION_DRILL');
  assert.equal(byDomain.get('FORESHADOWING_PAYOFF')?.kind,'FORESHADOWING_PAYOFF_DRILL');
  assert.equal(byDomain.get('TWIST_EVIDENCE_CHAIN')?.kind,'TWIST_EVIDENCE_CHAIN_DRILL');
  assert.equal(byDomain.get('CHARACTER_VOICE')?.kind,'CHARACTER_VOICE_DRILL');
  assert.equal(byDomain.get('CHARACTER_RELATIONSHIP_MEMORY')?.kind,'RELATIONSHIP_MEMORY_DRILL');
  assert.equal(byDomain.get('CHARACTER_BEHAVIOR')?.kind,'CHARACTER_BEHAVIOR_DRILL');
  assert.equal(byDomain.get('WORLD_NARRATIVE_BINDING')?.kind,'WORLD_NARRATIVE_BINDING_DRILL');
});

test('specialized benchmark ladder includes world concept narrative tracks',()=>{
  const ladder=buildBenchmarkLadder({});
  for(const track of ['CONCEPT_DIRECTION','WORLD_GENERATION','STREAMING_OPTIMIZATION','FORESHADOWING_PAYOFF','CHARACTER_BEHAVIOR','RELATIONSHIP_MEMORY']){
    assert.ok(ladder.cases.some(row=>row.track===track),track);
  }
});


test('verified faction relationship and story transition experience routes into existing narrative mastery domains',()=>{
  const learned=applyVerifiedExperienceToMastery({}, {records:[{
    id:'faction-story-exp-1',
    gameId:'sect-war',
    engine:'web',
    verified:true,
    reusable:true,
    outcome:'PASS',
    goal:'story transition and faction relationship state',
    change:'causal story transition source event faction relationship trust debt faction state world state',
    reusablePatterns:['story transition causality','faction relationship source event idempotency','faction state world narrative binding']
  }]});
  assert.equal(learned.added,1);
  for(const domain of ['NARRATIVE_STRUCTURE','MAIN_STORY_GENERATION','CHARACTER_RELATIONSHIP_MEMORY','RELATIONSHIP_MEMORY','WORLD_NARRATIVE_BINDING']){
    assert.ok(learned.state.domains[domain].xp>0,domain);
  }
});

test('narrative learning policy knows faction relationship and story transition failure signals',()=>{
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe2-learning-motor.json',import.meta.url),'utf8'));
  assert.ok(policy.narrativeLearning.verifiedFailurePatterns.includes('FACTION_RELATIONSHIP_INCONSISTENCY'));
  assert.ok(policy.narrativeLearning.verifiedFailurePatterns.includes('STORY_TRANSITION_CAUSALITY_FAILURE'));
  assert.ok(policy.narrativeLearning.verifiedSignals.includes('FACTION_RELATIONSHIP_CAUSALITY'));
  assert.deepEqual(policy.narrativeLearning.domainRouting.storyTransitionCausality,['NARRATIVE_STRUCTURE','MAIN_STORY_GENERATION']);
  assert.ok(policy.narrativeLearning.domainRouting.factionRelationshipCausality.includes('WORLD_NARRATIVE_BINDING'));
});


test('verified specialized queue evidence enters canonical mastery once and ignores infrastructure failures',()=>{
  const queue={tasks:[
    {
      id:'world-pass',gameId:'world-g1',target:'web',status:'verified',
      goal:'월드 길과 스트리밍 검증',
      evidence:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS','VERIFIED_STREAMING_MOBILE_BUDGET_PASS','specialized-final-verification:PASS','specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION','actions-run:7001','raw-telemetry:player-path=12,44,98','blocker-stack:very-long-runtime-log']
    },
    {
      id:'narrative-pass',gameId:'story-g1',target:'web',status:'done',
      goal:'스토리와 퀘스트 검증',
      evidence:['VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS','VERIFIED_QUEST_GRAPH_PASS','VERIFIED_WORLD_NARRATIVE_STATE_PASS','specialized-final-verification:PASS','specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION','actions-run:7002']
    },
    {
      id:'world-fail',gameId:'world-g2',target:'web',status:'failed',
      goal:'월드 도달성과 스트리밍 실패',
      evidence:['VERIFIED_NAVIGATION_REACHABILITY_FAILURE','VERIFIED_STREAMING_HITCH','specialized-negative-verification:FAIL','specialized-negative-authority:RUNTIME_QA','actions-run:7003']
    },
    {
      id:'infra-fail',gameId:'world-g3',target:'web',status:'failed',
      goal:'러너 장애',
      evidence:['VERIFIED_STREAMING_HITCH','specialized-negative-verification:FAIL','specialized-negative-authority:RUNTIME_QA','infrastructure-failure:YES','actions-run:7004']
    },
    {
      id:'not-terminal',gameId:'story-g2',target:'web',status:'queued',
      goal:'아직 실행 전',
      evidence:['VERIFIED_QUEST_GRAPH_PASS','actions-run:7005']
    }
  ]};
  const extracted=collectVerifiedSpecializedQueueExperience(queue);
  assert.equal(extracted.records.length,3);
  assert.equal(extracted.positive,2);
  assert.equal(extracted.negative,1);
  const worldRecord=extracted.records.find(row=>row.sourceTaskId==='world-pass');
  assert.equal(worldRecord.outcome,'PASS');
  assert.equal(worldRecord.verifiedEvidenceMarkers.length,2);
  assert.ok(worldRecord.evidence.includes('source-run:actions-run:7001'));
  assert.ok(worldRecord.evidence.includes('verified-marker:VERIFIED_WORLD_ROUTE_NAVIGATION_PASS'));
  assert.equal(worldRecord.evidence.some(value=>value.startsWith('raw-telemetry:')),false);
  assert.equal(worldRecord.evidence.some(value=>value.startsWith('blocker-stack:')),false);
  assert.equal(extracted.records.some(row=>row.sourceTaskId==='infra-fail'),false);
  assert.equal(extracted.records.some(row=>row.sourceTaskId==='not-terminal'),false);

  const learned=applyVerifiedSpecializedQueueOutcomes({},queue);
  assert.equal(learned.added,3);
  assert.equal(learned.positive,2);
  assert.equal(learned.negative,1);
  assert.ok(learned.state.domains.WORLD_GENERATION.xp>0);
  assert.ok(learned.state.domains.ROUTE_DESIGN.xp>0);
  assert.ok(learned.state.domains.STREAMING_OPTIMIZATION.xp>0);
  assert.ok(learned.state.domains.NARRATIVE_STRUCTURE.xp>0);
  assert.ok(learned.state.domains.QUEST_GRAPH.xp>0);
  assert.ok(learned.state.domains.WORLD_NARRATIVE_BINDING.xp>0);
  assert.ok(Object.keys(learned.state.failureSignatures).length>=1);

  const deduped=applyVerifiedSpecializedQueueOutcomes(learned.state,queue);
  assert.equal(deduped.added,0);
  assert.equal(deduped.positive,0);
  assert.equal(deduped.negative,0);
});

test('specialized queue ingress policy accepts only verified markers and reuses existing learning motor',()=>{
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/vibe2-learning-motor.json',import.meta.url),'utf8'));
  const ingress=policy.verifiedSpecializedQueueEvidenceIngress;
  assert.equal(ingress.enabled,true);
  assert.deepEqual(ingress.positiveStatuses,['VERIFIED','DONE']);
  assert.ok(ingress.positiveMarkers.includes('VERIFIED_WORLD_ROUTE_NAVIGATION_PASS'));
  assert.ok(ingress.positiveMarkers.includes('VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS'));
  assert.ok(ingress.negativeMarkers.includes('VERIFIED_FACTION_RELATIONSHIP_INCONSISTENCY'));
  assert.equal(ingress.onePositiveAndOneNegativeMaxPerTask,true);
  assert.equal(ingress.infrastructureFailureNegativeLearningForbidden,true);
  assert.equal(ingress.existingSeenExperienceDedupeRequired,true);
  assert.equal(ingress.rawTelemetryDirectTraining,false);
  assert.equal(ingress.finalMarkerMustBeExactEvidenceToken,true);
  assert.equal(ingress.prefixedFocusedQaTokenCannotMatchFinalMarker,true);
  assert.equal(ingress.positiveFanInProvenanceRequired,true);
});


test('specialized verified outcomes persist once and become same-game retrieval memory',()=>{
  const queue={tasks:[{
    id:'persistent-world-pass',
    gameId:'persistent-g1',
    target:'web',
    status:'verified',
    goal:'world generation route navigation',
    evidence:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS','specialized-final-verification:PASS','specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION','actions-run:8101']
  }]};
  const first=mergeVerifiedSpecializedQueueExperienceMemory({records:[]},queue);
  assert.equal(first.changed,true);
  assert.equal(first.added,1);
  assert.equal(first.positive,1);
  assert.equal(first.memory.records.length,1);
  const record=first.memory.records[0];
  assert.equal(record.gameId,'persistent-g1');
  assert.equal(record.verified,true);
  assert.equal(record.reusable,true);
  assert.ok(record.evidence.some(value=>value.startsWith('specialized-outcome-id:')));
  assert.ok(record.evidence.includes('verified-marker:VERIFIED_WORLD_ROUTE_NAVIGATION_PASS'));

  const retrieval=retrieveUnifiedLearning({
    task:{gameId:'persistent-g1',target:'web',goal:'world generation route navigation'},
    experienceInput:first.memory
  });
  assert.equal(retrieval.experience[0].id,record.id);
  assert.ok(retrieval.experience[0].reasons.includes('same-game'));

  const second=mergeVerifiedSpecializedQueueExperienceMemory(first.memory,queue);
  assert.equal(second.changed,false);
  assert.equal(second.added,0);
  assert.equal(second.memory.records.length,1);
  assert.equal(second.memory.records[0].confirmations,1);
});

test('distinct verified runs may reinforce one reusable specialized experience exactly once per outcome id',()=>{
  const baseTask={
    id:'repeat-world-pass',
    gameId:'repeat-g1',
    target:'web',
    status:'verified',
    goal:'world generation route navigation'
  };
  const first=mergeVerifiedSpecializedQueueExperienceMemory({records:[]},{tasks:[{...baseTask,evidence:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS','specialized-final-verification:PASS','specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION','actions-run:8201']}]});
  const second=mergeVerifiedSpecializedQueueExperienceMemory(first.memory,{tasks:[{...baseTask,evidence:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS','specialized-final-verification:PASS','specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION','actions-run:8202']}]});
  assert.equal(second.changed,true);
  assert.equal(second.added,1);
  assert.equal(second.memory.records.length,1);
  assert.equal(second.memory.records[0].confirmations,2);
  assert.ok(second.memory.records[0].evidence.includes('source-run:actions-run:8201'));
  assert.ok(second.memory.records[0].evidence.includes('source-run:actions-run:8202'));

  const duplicate=mergeVerifiedSpecializedQueueExperienceMemory(second.memory,{tasks:[{...baseTask,evidence:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS','specialized-final-verification:PASS','specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION','actions-run:8202']}]});
  assert.equal(duplicate.changed,false);
  assert.equal(duplicate.added,0);
  assert.equal(duplicate.memory.records[0].confirmations,2);
});


test('focused-QA trace tokens and unproven exact markers cannot self-promote into positive mastery',()=>{
  const focusedOnly={tasks:[{
    id:'focused-only',
    gameId:'g-focused',
    target:'web',
    status:'verified',
    goal:'world route',
    evidence:[
      'specialized-focused-qa-pass:VERIFIED_WORLD_ROUTE_NAVIGATION_PASS',
      'actions-run:8301'
    ]
  }]};
  const focusedExtracted=collectVerifiedSpecializedQueueExperience(focusedOnly);
  assert.equal(focusedExtracted.positive,0);
  assert.equal(focusedExtracted.records.length,0);

  const exactWithoutProvenance={tasks:[{
    id:'exact-without-provenance',
    gameId:'g-exact',
    target:'web',
    status:'verified',
    goal:'world route',
    evidence:['VERIFIED_WORLD_ROUTE_NAVIGATION_PASS','actions-run:8302']
  }]};
  const unproven=collectVerifiedSpecializedQueueExperience(exactWithoutProvenance);
  assert.equal(unproven.positive,0);
  assert.equal(unproven.records.length,0);

  const proven={tasks:[{
    id:'exact-proven',
    gameId:'g-proven',
    target:'web',
    status:'verified',
    goal:'world route',
    evidence:[
      'VERIFIED_WORLD_ROUTE_NAVIGATION_PASS',
      'specialized-final-verification:PASS',
      'specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION',
      'actions-run:8303'
    ]
  }]};
  const accepted=collectVerifiedSpecializedQueueExperience(proven);
  assert.equal(accepted.positive,1);
  assert.equal(accepted.records.length,1);
});


test('Roblox asset mastery requires asset-binding runtime PASS in addition to generic runtime QA',()=>{
  const missing=applyVerifiedExperienceToMastery({}, {records:[{
    id:'rbx-asset-generic-runtime-only',gameId:'g-rbx',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
    goal:'asset adaptation material style',reusablePatterns:['asset adaptation material'],
    evidence:['roblox runtime qa pass']
  }]});
  assert.equal(missing.state.domains.ASSET_ADAPTATION.xp,0);

  const passed=applyVerifiedExperienceToMastery({}, {records:[{
    id:'rbx-asset-runtime-bound',gameId:'g-rbx',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
    goal:'asset adaptation material style',reusablePatterns:['asset adaptation material'],
    evidence:['roblox-open-cloud-runtime:PASS','roblox-open-cloud-exact-candidate:PASS','ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS']
  }]});
  assert.ok(passed.state.domains.ASSET_ADAPTATION.xp>0);

  const web=applyVerifiedExperienceToMastery({}, {records:[{
    id:'web-asset-pass',gameId:'g-web',engine:'web',verified:true,reusable:true,outcome:'PASS',
    goal:'asset adaptation material style',reusablePatterns:['asset adaptation material']
  }]});
  assert.ok(web.state.domains.ASSET_ADAPTATION.xp>0);
});

test('native specialized positive ingress requires matching authoritative target-engine QA proof',()=>{
  const baseEvidence=[
    'VERIFIED_WORLD_ROUTE_NAVIGATION_PASS',
    'specialized-final-verification:PASS',
    'specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION',
    'actions-run:9101'
  ];
  const robloxMissing=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'native-roblox-missing',gameId:'native-rbx',target:'roblox',status:'verified',goal:'world generation route',
    evidence:[...baseEvidence,'roblox qa pass']
  }]});
  assert.equal(robloxMissing.positive,0);

  const robloxPass=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'native-roblox-pass',gameId:'native-rbx',target:'roblox',status:'verified',goal:'world generation route',
    evidence:[...baseEvidence,'roblox-verification-run:99101']
  }]});
  assert.equal(robloxPass.positive,1);
  assert.ok(robloxPass.records[0].evidence.includes('roblox-verification-run:99101'));
  assert.ok(robloxPass.records[0].evidence.includes('target-engine-qa-ref:roblox-verification-run:99101'));

  const unityMissing=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'native-unity-missing',gameId:'native-unity',target:'unity',status:'done',goal:'world generation route',
    evidence:[...baseEvidence,'unity runtime qa pass']
  }]});
  assert.equal(unityMissing.positive,0);

  const unityPass=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'native-unity-pass',gameId:'native-unity',target:'unity',status:'done',goal:'world generation route',
    evidence:[...baseEvidence,'unity-verification-run:99201']
  }]});
  assert.equal(unityPass.positive,1);
  assert.ok(unityPass.records[0].evidence.includes('target-engine-qa-ref:unity-verification-run:99201'));
});

test('UEFN specialized positive ingress stays blocked until authoritative executor evidence contract exists',()=>{
  const extracted=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'native-uefn-blocked',gameId:'native-uefn',target:'fortnite_uefn',status:'verified',goal:'world generation route',
    evidence:[
      'VERIFIED_WORLD_ROUTE_NAVIGATION_PASS',
      'specialized-final-verification:PASS',
      'specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION',
      'uefn-verification-run:99301',
      'actions-run:9102'
    ]
  }]});
  assert.equal(extracted.positive,0);
  assert.equal(extracted.records.length,0);
});

test('web specialized positive ingress remains independent from native engine QA',()=>{
  const extracted=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'web-specialized-pass',gameId:'web-game',target:'web',status:'verified',goal:'quest graph narrative',
    evidence:[
      'VERIFIED_QUEST_GRAPH_PASS',
      'specialized-final-verification:PASS',
      'specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION',
      'actions-run:9103'
    ]
  }]});
  assert.equal(extracted.positive,1);
});


test('non-game system target cannot enter specialized game mastery even with final-marker-shaped evidence',()=>{
  const extracted=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'system-forged-specialized',
    gameId:'company-system',
    target:'system',
    status:'verified',
    goal:'narrative world generation architecture',
    evidence:[
      'VERIFIED_WORLD_ROUTE_NAVIGATION_PASS',
      'VERIFIED_NARRATIVE_GAMEPLAY_CAUSALITY_PASS',
      'specialized-final-verification:PASS',
      'specialized-final-authority:FAN_IN_AFTER_FULL_REGRESSION',
      'actions-run:9104'
    ]
  }]});
  assert.equal(extracted.positive,0);
  assert.equal(extracted.records.length,0);
});


test('specialized negative markers require explicit verified failure provenance and game target',()=>{
  const markerOnly=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'negative-marker-only',gameId:'g-neg',target:'web',status:'failed',goal:'navigation failure',
    evidence:['VERIFIED_NAVIGATION_REACHABILITY_FAILURE','actions-run:9201']
  }]});
  assert.equal(markerOnly.negative,0);
  assert.equal(markerOnly.records.length,0);

  const wrongAuthority=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'negative-wrong-authority',gameId:'g-neg',target:'web',status:'failed',goal:'navigation failure',
    evidence:['VERIFIED_NAVIGATION_REACHABILITY_FAILURE','specialized-negative-verification:FAIL','specialized-negative-authority:UNKNOWN','actions-run:9202']
  }]});
  assert.equal(wrongAuthority.negative,0);

  const valid=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'negative-valid',gameId:'g-neg',target:'web',status:'failed',goal:'navigation failure',
    evidence:['VERIFIED_NAVIGATION_REACHABILITY_FAILURE','specialized-negative-verification:FAIL','specialized-negative-authority:FOCUSED_QA','actions-run:9203']
  }]});
  assert.equal(valid.negative,1);
  assert.equal(valid.records.length,1);
  assert.ok(valid.records[0].evidence.includes('specialized-negative-verification:FAIL'));
  assert.ok(valid.records[0].evidence.includes('specialized-negative-authority:FOCUSED_QA'));

  const nonGame=collectVerifiedSpecializedQueueExperience({tasks:[{
    id:'negative-system',gameId:'system',target:'system',status:'failed',goal:'world route system test',
    evidence:['VERIFIED_NAVIGATION_REACHABILITY_FAILURE','specialized-negative-verification:FAIL','specialized-negative-authority:RUNTIME_QA','actions-run:9204']
  }]});
  assert.equal(nonGame.negative,0);
  assert.equal(nonGame.records.length,0);
});


test('platform fault cards enter existing practice queue with executable route contracts',()=>{
  const idle=buildIdlePracticeQueue({});
  const cards=idle.drills.filter(row=>row.kind==='PLATFORM_CODE_REPAIR');
  assert.deepEqual([...new Set(cards.map(row=>row.platformProfile))].sort(),['unity','web']);
  const curriculum=JSON.parse(fs.readFileSync('company-learning/roblox-practice.json','utf8'));
  assert.deepEqual(cards.filter(row=>row.platformProfile==='unity').map(row=>row.id).sort(),curriculum.platformDrills.filter(row=>row.platform==='unity').map(row=>row.id).sort());
  for(const card of cards){
    const injected=injectIdlePracticeTask({tasks:[]},{drills:[card]});
    assert.equal(injected.added,true);
    assert.equal(injected.task.codingPracticeDrill,card.id);
    assert.equal(injected.task.target,card.platformProfile);
    assert(injected.task.goal.includes('codingPracticeDrill='+card.id));
    assert(injected.task.evidence.includes(card.platformProfile==='web'?'learning-web-artifact-practice':'learning-analysis-practice'));
    assert.equal(injected.task.responsibleFiles.length,0);
  }
  assert(idle.drills.some(row=>row.robloxPracticeDrill==='late-join'));
});


test('24시간 학습 모터가 로블록스 공개소스 기반 문제를 기존 루아우 연습 큐에 넣는다',()=>{
  const curriculum=JSON.parse(fs.readFileSync('company-learning/roblox-practice.json','utf8'));
  const idle=buildIdlePracticeQueue({});
  for(const id of ['oss-profile-lease','oss-trove-cleanup','oss-typed-remote-sequence']){
    const source=curriculum.drills.find(row=>row.id===id);
    assert.ok(source?.licensedSource);
    const card=idle.drills.find(row=>row.robloxPracticeDrill===id);
    assert.equal(card.kind,'ROBLOX_CODE_REPAIR');
    const queued=injectIdlePracticeTask({tasks:[]},{drills:[card]});
    assert.equal(queued.added,true);
    assert.equal(queued.task.target,'roblox');
    assert.equal(queued.task.robloxPracticeDrill,id);
    assert.equal(queued.task.responsibleFiles.length,0);
    assert.ok(queued.task.goal.includes('practiceMode=ROBLOX_CODE'));
    assert.ok(queued.task.completionCriteria.includes('PRACTICE_LUAU_VARIANTS_EXECUTED'));
    assert.ok(queued.task.evidence.includes('production-pass:NO'));
  }
});

test('animal and insect visual knowledge is retrieved by matching graphics tasks',()=>{
  const distilled=JSON.parse(fs.readFileSync('.vibe2/external-ai-distilled-knowledge.json','utf8'));
  const cases=[
    ['external-ai-distilled:openai-insect-morphology-surface-v1','insect exoskeleton chitin sclerites segmented legs antenna mandible setae wing membrane texture locomotion'],
    ['external-ai-distilled:openai-mammal-fur-anatomy-v1','mammal fur guard hair underfur muscle shoulder pelvis paws skin texture locomotion'],
    ['external-ai-distilled:openai-reptile-amphibian-surface-v1','reptile scales amphibian wet skin folds joints roughness texture locomotion'],
    ['external-ai-distilled:openai-bird-feather-wing-v1','bird feather wing flight feathers contour feathers rachis barb barbule beak claws animation'],
    ['external-ai-distilled:openai-aquatic-animal-surface-motion-v1','fish scales mucus fins shark denticles aquatic skin texture swimming animation']
  ];
  for(const [id,goal] of cases){
    const ctx=retrieveUnifiedLearning({
      task:{gameId:'bio-graphics-demo',target:'roblox',taskType:'graphics',goal},
      experienceInput:{records:[]},codePatternsInput:{patterns:[]},playbooksInput:{taskTypes:{}},
      practiceDistilledInput:{entries:[]},externalAiDistilledInput:distilled,masteryInput:{}
    });
    assert.ok(ctx.externalAiDistilled.some(row=>row.id===id),id);
    assert.ok(ctx.exactKnowledgeIds.includes('EXTERNAL_AI_DISTILLED:'+id),id);
  }
});


test('official platform coding knowledge is scoped to Roblox, Unity Web and native Android',()=>{
  const roblox=retrieveUnifiedLearning({task:{
    target:'roblox',gameId:'demo',goal:'RemoteEvent purchase and DataStore save',
    responsibleFiles:['roblox-games/demo/server/Main.server.luau']
  }});
  const robloxIds=roblox.officialGameCodingReferences.map(row=>row.id);
  assert.ok(robloxIds.includes('roblox-luau-types'));
  assert.ok(robloxIds.includes('roblox-remote-boundary'));
  assert.ok(robloxIds.includes('roblox-datastore-lifecycle'));
  assert.ok(!robloxIds.includes('roblox-profile-before-optimization'));
  assert.ok(roblox.officialGameCodingReferences.every(row=>row.platform==='ROBLOX'));

  const web=retrieveUnifiedLearning({task:{
    target:'unity',gameId:'demo',goal:'Unity WebGL mobile browser loading and memory repair',
    unityWebDevelopment:true
  }});
  const webIds=web.officialGameCodingReferences.map(row=>row.id);
  assert.ok(webIds.includes('unity-web-mobile-delivery'));
  assert.ok(webIds.includes('unity-web-memory'));
  assert.ok(!webIds.some(id=>id.startsWith('unity-android-')));

  const android=retrieveUnifiedLearning({task:{
    target:'unity',gameId:'demo',goal:'Unity Android APK frame pacing thermal performance'
  }});
  const androidIds=android.officialGameCodingReferences.map(row=>row.id);
  assert.ok(androidIds.includes('unity-android-device-performance'));
  assert.ok(androidIds.includes('unity-android-thermal-frame-pacing'));
  assert.ok(!androidIds.some(id=>id.startsWith('unity-web-')));

  const browserOnAndroid=retrieveUnifiedLearning({task:{
    target:'unity',goal:'Unity Android WebGL mobile browser memory repair'
  }});
  assert.ok(browserOnAndroid.officialGameCodingReferences.some(row=>row.platform==='UNITY_WEB'));
  assert.ok(!browserOnAndroid.officialGameCodingReferences.some(row=>row.platform==='UNITY_ANDROID'));

  const legacyWeb=retrieveUnifiedLearning({task:{target:'web',goal:'HTML Canvas touch button'}});
  assert.deepEqual(legacyWeb.officialGameCodingReferences,[]);
});

test('official source advice stays advisory and cannot become verified learning or native QA evidence',()=>{
  const context=retrieveUnifiedLearning({task:{target:'roblox',goal:'save restore inventory and remote validation'}});
  assert.ok(context.officialGameCodingReferences.length>=2);
  assert.deepEqual(context.exactKnowledgeIds,[]);
  assert.ok(context.officialGameCodingReferences.every(row=>
    row.advisoryOnly===true&&row.verifiedForProject===false
    &&row.trainingSample===false&&row.productionPass===false
    &&row.sourceWriteAuthorized===false&&row.authority==='OFFICIAL_PLATFORM_DOCUMENTATION_ADVISORY'
    &&row.source.startsWith('https://create.roblox.com/')
  ));
  const guidance=learningGuidance(context);
  assert.match(guidance,/official-coding-guidance=ADVISORY_ONLY_NOT_A_VERIFIED_SAMPLE/);
  assert.match(guidance,/official-coding-reference=roblox-datastore-lifecycle/);
  const runner=fs.readFileSync(new URL('../tools/vibe2-continuous-runner.mjs',import.meta.url),'utf8');
  assert.match(runner,/const unifiedLearningGuidance = buildMotorGuidance\(unifiedLearning\)/);
});

test('official-source Unity Web and Android coding drills reuse the existing practice lane',()=>{
  const curriculum=JSON.parse(fs.readFileSync('company-learning/roblox-practice.json','utf8'));
  const targets=['unity-web-startup-budget','unity-android-thermal-quality'];
  assert.equal(curriculum.synthetic,true);
  assert.equal(curriculum.authority,'PRACTICE_ONLY');
  assert.equal(curriculum.runtimePromotionAllowed,false);
  const idle=buildIdlePracticeQueue({});
  for(const id of targets){
    const source=curriculum.platformDrills.find(row=>row.id===id);
    assert.ok(source);
    assert.equal(source.platform,'unity');
    assert.equal(source.sourceAuthority,'OFFICIAL_DOCUMENTATION_INSPIRED_PRACTICE_ONLY');
    assert.match(source.source,/^https:\/\/(docs\.unity\.com|developer\.android\.com)\//);
    assert.ok(source.reference.startsWith('public static class Practice'));
    assert.ok(source.broken.startsWith('public static class Practice'));
    assert.ok(source.feedbackTests.length>=1&&source.tests.length>=2);
    const drill=idle.drills.find(row=>row.id===id);
    assert.equal(drill.kind,'PLATFORM_CODE_REPAIR');
    const injected=injectIdlePracticeTask({tasks:[]},{drills:[drill]});
    assert.equal(injected.added,true);
    assert.equal(injected.task.target,'unity');
    assert.deepEqual(injected.task.responsibleFiles,[]);
    assert.ok(injected.task.evidence.includes('production-pass:NO'));
    assert.ok(injected.task.completionCriteria.includes('PRODUCTION_PASS_NO'));
  }
});

test('internal graphics preparation works without an external development policy',()=>{
  const idle=buildIdlePracticeQueue();
  const library=idle.drills.filter(row=>row.companyGraphicsLibrary);
  assert.ok(library.length>0);
  assert.ok(library.every(row=>Boolean(row.platformProfile)));
  assert.deepEqual(idle.companyGraphicsLibrary24h.platformProfiles,[...new Set(library.map(row=>row.platformProfile))]);
  const refreshed=refreshLearningMotor({});
  assert.ok(refreshed.idlePractice.drills.some(row=>row.companyGraphicsLibrary));
});


test('verified source-bound causal recipes reach the worker only for their proven engine',()=>{
  const recipe={source:'existing game input and gameplay owners',proof:['REAL_TOUCH_INPUT','AUTHORITATIVE_STATE_CHANGED','VISIBLE_ACTION_FEEDBACK']};
  const base={verified:true,system:'INPUT_ACTION_CAUSAL_CHAIN',problem:'touch input gameplay state attack',pattern:'VERIFY_INPUT_ACTION_CAUSAL_CHAIN',tags:['input','attack','state']};
  const ctx=retrieveUnifiedLearning({
    task:{gameId:'forest',target:'web',goal:'touch input gameplay state attack'},
    codePatternsInput:{patterns:[
      {...base,id:'same-web',gameId:'forest',engine:'web',sourceRevision:'a'.repeat(40),implementationRecipe:recipe,observedReplay:{
        scenarioId:'combat-input-to-resolution',horizon:'NEXT_STATE_TRANSITION',sourceRevision:'a'.repeat(40),
        actualPlatformRuntime:true,independentQaPass:true,gameplaySemanticsPreserved:true}},
      {...base,id:'wrong-roblox',gameId:'forest',engine:'roblox',implementationRecipe:recipe},
      {...base,id:'transferable-principle',gameId:'other',engine:'roblox',pattern:'Check input state feedback without native code'}
    ]}
  });
  assert.ok(ctx.codePatterns.some(row=>row.id==='same-web'));
  assert.ok(!ctx.codePatterns.some(row=>row.id==='wrong-roblox'));
  assert.ok(ctx.codePatterns.some(row=>row.id==='transferable-principle'));
  const guidance=learningGuidance(ctx);
  assert.match(guidance,/verified-source-bound-recipe=same-web/);
  assert.match(guidance,/required-fresh-runtime-checks=REAL_TOUCH_INPUT\|AUTHORITATIVE_STATE_CHANGED\|VISIBLE_ACTION_FEEDBACK/);
  assert.match(guidance,/source-guidance-not-a-pass/);
  assert.match(guidance,/verified-gameplay-replay=same-web/);
  assert.match(guidance,/scenario=combat-input-to-resolution/);
  assert.match(guidance,/past-runtime-pass-does-not-transfer/);
  assert.doesNotMatch(guidance,/verified-source-bound-recipe=wrong-roblox/);
});


test('C01-C08 verified coding contracts support real evidence and reject synthetic pass labels',()=>{
  const sha='a'.repeat(40),proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const shown=id=>({sourceRevision:sha,evidenceId:id,proof});
  const recipe=(id,scope,dependencies=[])=>({...shown(id),id,verified:true,engine:'web',genre:'rpg',
    preconditions:['existing-source-match'],permittedEditScope:[scope],rollbackFingerprint:'fingerprint-'+id,
    declarativeTransformation:{kind:'CONNECT_EXISTING_ACTION'},dependencies});
  const recipes=[recipe('move','input'),recipe('attack','combat',['move'])];
  const attempts=[{...shown('benchmark-1'),domain:'COMBAT',genre:'rpg',platform:'WEB',benchmarkVersion:'fixed-v1',
    independentQaRecorded:true,regressionRecorded:true,result:'PASS',modelCalls:0,holdout:true}];
  const trace={...shown('trace-1'),gameId:'demo',authoritativeStateChanged:true,saveAndBalancePreserved:true,
    events:['INPUT','STATE_TRANSITION','PHYSICS_OR_ANIMATION','COLLISION_OR_HIT','FEEDBACK_OR_REWARD'].map(kind=>({kind}))};
  const input={recipes,attempts,engine:'web',genre:'rpg',sourceRevision:sha,
    failures:[{...shown('failure-1'),failureSignature:'FOOT_SLIDING',reproductionId:'red-1',
      preventiveTest:'foot-contact-regression',reproduced:true,regressionTestRed:true,regressionTestGreen:true,
      gameId:'demo',responsibleScope:'motion/contact',
      beforeRepair:{sourceRevision:'b'.repeat(40),evidenceId:'foot-red',gameId:'demo',failureSignature:'FOOT_SLIDING',testId:'foot-contact-regression',reproductionId:'red-1',result:'FAIL',independentQaRecorded:true},
      afterRepair:{...shown('foot-green'),gameId:'demo',failureSignature:'FOOT_SLIDING',testId:'foot-contact-regression',reproductionId:'red-1',result:'PASS',protectedStatePreserved:true}}],
    causalContract:{sourceRevision:sha,gameId:'demo'},causalTrace:trace,
    optimizationBenchmark:{benchmarkKey:'fixed-scenario',deviceClass:'phone',modelFingerprint:'model@fixed-build',baselineId:'loser'},
    candidates:[{...shown('candidate-1'),id:'winner',regressionCount:0,runtimeMs:4,peakMemoryMb:40,modelCalls:1,sameTaskBudget:true,saveAndBalancePreserved:true,benchmarkKey:'fixed-scenario',deviceClass:'phone',modelFingerprint:'model@fixed-build'},
      {...shown('candidate-2'),id:'loser',regressionCount:1,runtimeMs:5,peakMemoryMb:42,modelCalls:2,sameTaskBudget:true,saveAndBalancePreserved:true,benchmarkKey:'fixed-scenario',deviceClass:'phone',modelFingerprint:'model@fixed-build'}],
    transfers:[{id:'genre-transfer',sourceGenre:'survival',targetGenre:'rpg',
      sourceProof:{...shown('source-qa'),gameId:'source-game',genre:'survival',engine:'web'},
      targetProof:{...shown('target-qa'),gameId:'target-game',genre:'rpg',engine:'web'},preconditionsMatch:true,protectedStatePreserved:true}],
    holdouts:[{...shown('holdout-1'),blind:true,fixedTasks:true,modelCalls:0,
      unseenFingerprint:true,result:'PASS'}]};
  const report=assessVibeCodingCapabilities(input);
  assert.equal(report.allVerified,true);
  assert.deepEqual(Object.keys(report.requirements),['C01','C02','C03','C04','C05','C06','C07','C08']);
  assert.deepEqual(report.requirements.C02.order,['move','attack']);
  assert.equal(report.requirements.C03.ledger[0].verifiedPassRate,1);
  assert.equal(report.requirements.C05.verified,true);
  assert.equal(report.requirements.C06.winnerId,'winner');
  assert.equal(report.requirements.C08.passRate,1);
  assert.equal(report.sourceMutationAuthorized,false);
  assert.equal(candidateTournamentPolicy({task:{capabilityEvidence:input}}).capabilities.allVerified,true);
  assert.equal(composeVerifiedCodingRecipes([recipe('a','same'),recipe('b','same')],{
    engine:'web',genre:'rpg',sourceRevision:sha}).verified,false);
  assert.equal(composeVerifiedCodingRecipes([recipe('a','x',['b']),recipe('b','y',['a'])],{
    engine:'web',genre:'rpg',sourceRevision:sha}).verified,false);
  assert.equal(verifyVibeCausalGameplayContract(input.causalContract,{...trace,
    events:trace.events.filter(e=>e.kind!=='COLLISION_OR_HIT')}).verified,false);
  assert.equal(buildVerifiedVibeCapabilityLedger([{...attempts[0],sourceRevision:'stale'}]).length,0);
  assert.equal(assessVibeCodingCapabilities({...input,recipes:[],holdouts:[],candidates:[]}).allVerified,false);
  assert.equal(assessVibeCodingCapabilities({...input,causalTrace:{...trace,proof:{...proof,runtime:'FAIL'}}})
    .requirements.C05.verified,false);
});


test('cross-game transfer requires independent game-bound fresh evidence and native adaptation when needed',()=>{
  const sha='a'.repeat(40),proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const source={sourceRevision:'b'.repeat(40),evidenceId:'source-proof',gameId:'source-game',genre:'rpg',engine:'web',proof};
  const target={sourceRevision:sha,evidenceId:'target-proof',gameId:'target-game',genre:'survival',engine:'web',proof};
  const transfer={id:'transfer',sourceGenre:'rpg',targetGenre:'survival',sourceProof:source,targetProof:target,preconditionsMatch:true,protectedStatePreserved:true};
  const assess=transfers=>assessVibeCodingCapabilities({sourceRevision:sha,transfers}).requirements.C07;
  assert.equal(assess([transfer]).verified,true);
  assert.deepEqual(assess([transfer,{...transfer,id:'duplicate'}]).eligibleTransfers,['transfer']);
  for(const bad of [
    {...target,gameId:source.gameId},{...target,evidenceId:source.evidenceId},
    {...target,sourceRevision:source.sourceRevision},{...target,genre:'rpg'},
    {...target,gameId:''},{...target,engine:'roblox'},
    {...target,proof:{...proof,runtime:'FAIL'}},{...target,proof:{...proof,stale:true}}
  ])assert.equal(assess([{...transfer,targetProof:bad}]).verified,false);
  assert.equal(assess([{...transfer,protectedStatePreserved:false}]).verified,false);
  assert.equal(assess([{...transfer,targetProof:{...target,engine:'roblox'},nativeAdaptationVerified:true}]).verified,true);
  assert.equal(assess([transfer]).countsAsReleasePass,false);
});

test('C04 causal repair rejects unmatched, duplicated and unverified before-after evidence',()=>{
  const sourceRevision='a'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const context={gameId:'demo',failureSignature:'SAVE_RESTORE',testId:'save-replay',reproductionId:'repro-1'};
  const beforeRepair={...context,sourceRevision:'b'.repeat(40),evidenceId:'red-1',result:'FAIL',independentQaRecorded:true};
  const afterRepair={...context,sourceRevision,evidenceId:'green-1',result:'PASS',proof,protectedStatePreserved:true};
  const failure={...context,sourceRevision,evidenceId:'repair-1',proof,responsibleScope:'save/restore',
    preventiveTest:context.testId,reproduced:true,regressionTestRed:true,regressionTestGreen:true,beforeRepair,afterRepair};
  const assess=failures=>assessVibeCodingCapabilities({sourceRevision,failures}).requirements.C04;
  assert.equal(assess([failure]).verified,true);
  assert.equal(assess([failure,failure]).preventions.length,1);
  assert.equal(assess([failure]).automaticRepairAuthorized,false);
  for(const red of [{...beforeRepair,gameId:'other'},{...beforeRepair,result:'PASS'},
    {...beforeRepair,sourceRevision},{...beforeRepair,evidenceId:afterRepair.evidenceId},
    {...beforeRepair,independentQaRecorded:false}])
    assert.equal(assess([{...failure,beforeRepair:red}]).verified,false);
  for(const green of [{...afterRepair,testId:'different'},{...afterRepair,protectedStatePreserved:false},
    {...afterRepair,proof:{...proof,runtime:'FAIL'}},{...afterRepair,sourceRevision:'c'.repeat(40)}])
    assert.equal(assess([{...failure,afterRepair:green}]).verified,false);
  assert.equal(assess([{...failure,beforeRepair:undefined}]).verified,false);
});

test('autonomous learning selects only measured failure hotspots in existing preemptible practice lane',()=>{
  const state=createMasteryState({
    failureSignatures:{
      f_repeat:{count:4,domains:['COMBAT'],example:'combat hit does not resolve'},
      f_minor:{count:1,domains:['SAVE'],example:'isolated uncertain symptom'}
    },
    regressionHotspots:{entries:{
      'arena|SYSTEM|SAVE':{gameId:'arena',target:'web',kind:'SYSTEM',name:'SAVE',
        verifiedRegressionFailures:3,verifiedPasses:0,lastFailureEvidence:'run-save-12'},
      'arena|SYSTEM|UI_STATE':{gameId:'arena',target:'web',kind:'SYSTEM',name:'UI_STATE',
        verifiedRegressionFailures:1,verifiedPasses:0,lastFailureEvidence:'run-ui-1'}
    }}
  });
  const proposals=planVibeAutonomousImprovement({stateInput:state,maxProposals:2});
  assert.equal(proposals.proposals.length,2);
  assert.equal(proposals.observedCandidates,2);
  assert.equal(proposals.sourceMutationAuthorized,false);
  assert.ok(proposals.proposals.every(p=>p.independentQaRequired&&p.automaticPromotion===false));
  assert.ok(proposals.proposals.some(p=>p.reason==='REPEATED_VERIFIED_FAILURE'));
  assert.ok(proposals.proposals.some(p=>p.reason==='VERIFIED_GAME_REGRESSION_HOTSPOT'));
  const idle=buildIdlePracticeQueue(state);
  assert.equal(idle.adaptiveImprovementDrills,2);
  const selected=idle.drills.filter(drill=>drill.improvementOnly);
  assert.equal(selected.length,2);
  assert.ok(selected.every(drill=>drill.productionPreemptible&&drill.countsAsProductionPass===false));
  const withoutEvidence=planVibeAutonomousImprovement({stateInput:createMasteryState()});
  assert.equal(withoutEvidence.eligible,false);
  assert.deepEqual(withoutEvidence.proposals,[]);
});

test('autonomous benchmark response requires independent runtime proof and stays resource bounded',()=>{
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const evidence=(n,result)=>({evidenceId:'bench-'+n,sourceRevision:'a'.repeat(40),proof,
    domain:'COMBAT',genre:'action',platform:'WEB',benchmarkVersion:'fixed-v1',
    independentQaRecorded:true,regressionRecorded:true,result,modelCalls:0,holdout:true});
  const state=createMasteryState();
  const measured=planVibeAutonomousImprovement({stateInput:state,capabilityEvidence:{
    attempts:[evidence(1,'PASS'),evidence(2,'PASS'),evidence(3,'PASS')]
  }});
  assert.equal(measured.proposals.length,0);
  const limited=planVibeAutonomousImprovement({stateInput:state,capabilityEvidence:{
    attempts:[evidence(1,'PASS'),evidence(2,'FAIL'),evidence(3,'FAIL')]
  },maxProposals:60});
  assert.equal(limited.proposals.length,1);
  assert.equal(limited.proposals[0].reason,'MEASURED_UNDERPERFORMING_CAPABILITY');
  assert.equal(limited.proposals[0].automaticSourceWrite,false);
  const stale=planVibeAutonomousImprovement({stateInput:state,capabilityEvidence:{
    attempts:[{...evidence(1,'PASS'),proof:{...proof,runtime:'FAIL'}}]
  }});
  assert.equal(stale.eligible,false);
});


test('measured weakness routes into existing same-platform coding curriculum without duplicate tasks',()=>{
 const revision='a'.repeat(40);
 const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
 const attempt=(n,result,extra={})=>({evidenceId:'weak-'+n,sourceRevision:revision,proof,
  domain:'SAVE',genre:'rpg',platform:'ROBLOX',benchmarkVersion:'fixed-v1',
  independentQaRecorded:true,regressionRecorded:true,result,modelCalls:0,
  regressionDetected:result==='FAIL',...extra});
 const evidence={attempts:[attempt(1,'PASS'),attempt(2,'FAIL'),attempt(3,'FAIL')]};
 const result=refreshLearningMotor({queueInput:{tasks:[],capabilityEvidence:evidence}});
 const idle=result.idlePractice;
 assert.equal(idle.targetedCodingPracticeDrills,1);
 const focused=idle.drills.find(row=>row.improvementOnly&&row.robloxCodePractice);
 assert.ok(focused);
 assert.equal(focused.platformProfile,'roblox');
 assert.equal(focused.measurement.focus,'REGRESSION');
 assert.equal(focused.measurement.samples,3);
 assert.equal(idle.drills.filter(row=>row.id===focused.id).length,1);
 const task=injectIdlePracticeTask({tasks:[]},idle).task;
 assert.equal(task.target,'roblox');
 assert.equal(task.robloxPracticeDrill,focused.robloxPracticeDrill);
 assert.match(task.goal,/measuredPracticeFocus=REGRESSION/);
 assert.ok(task.evidence.includes('production-pass:NO'));
 assert.equal(task.paidResourceRequired,false);
 assert.deepEqual(task.responsibleFiles,[]);
 const weak=buildIdlePracticeQueue(createMasteryState(),{capabilityEvidence:{attempts:evidence.attempts.slice(0,2)}});
 assert.equal(weak.targetedCodingPracticeDrills,0);
 const healthy=buildIdlePracticeQueue(createMasteryState(),{capabilityEvidence:{attempts:[attempt(4,'PASS'),attempt(5,'PASS'),attempt(6,'PASS')]}});
 assert.equal(healthy.targetedCodingPracticeDrills,0);
});

test('two consecutive unimproved failures pause identical practice generations without blocking other drills',()=>{
  const idle={drills:[{id:'adaptive-combat',kind:'REPRO_DRILL',domains:['COMBAT']},
    {id:'gap-save',kind:'MINI_GAME_SYSTEM_DRILL',domains:['SAVE']}]};
  const first=injectIdlePracticeTask({tasks:[]},idle).task;
  const failedOne={...first,status:'failed',evidence:[...first.evidence,'practice-artifact-improved:NO']};
  // 현 canonical 큐는 다음 세대보다 아직 한 번도 시도하지 않은 신규 과제를 먼저 선택한다.
  const diversified=injectIdlePracticeTask({tasks:[failedOne]},idle);
  assert.match(diversified.task.id,/gap-save-g1$/);
  const second=injectIdlePracticeTask({tasks:[failedOne]},{drills:[idle.drills[0]]}).task;
  assert.match(second.id,/-g2$/);
  const failedTwo={...second,status:'failed',evidence:[...second.evidence,'practice-artifact-improved:NO']};
  const resumed=injectIdlePracticeTask({tasks:[failedOne,failedTwo]},idle);
  assert.equal(resumed.added,true);
  assert.match(resumed.task.id,/gap-save-g1$/);
  assert.equal(resumed.task.sourceRoot,'learning-practice:gap-save');
  const oneOnly=injectIdlePracticeTask({tasks:[failedOne,failedTwo]},{drills:[idle.drills[0]]});
  assert.equal(oneOnly.added,false);
  assert.equal(oneOnly.reason,'ALL_PRACTICE_GENERATIONS_ACTIVE');
});


test('C05 strict causal replay verifies actual target HP change, ordered evidence and visible feedback',()=>{
  const sha='b'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const contract={sourceRevision:sha,gameId:'arena',causalReplayRequired:true,
    actionId:'tap-attack-1',targetId:'boar-1',maxLatencyMs:160};
  const kinds=['INPUT','STATE_TRANSITION','PHYSICS_OR_ANIMATION','COLLISION_OR_HIT','FEEDBACK_OR_REWARD'];
  const events=kinds.map((kind,i)=>({
    kind,actionId:contract.actionId,eventId:'event-'+i,causedBy:i===0?null:'event-'+(i-1),timestampMs:100+i*20,
    ...(i===3?{targetId:'boar-1',collisionVerified:true,authority:'SERVER',beforeHp:80,afterHp:67}:{}),
    ...(i===4?{targetId:'boar-1',reportedHp:67}:{})
  }));
  const trace={sourceRevision:sha,evidenceId:'actual-replay-1',proof,gameId:'arena',
    multiplayer:true,serverAuthorityVerified:true,authoritativeStateChanged:true,
    saveAndBalancePreserved:true,events};
  assert.equal(verifyVibeCausalGameplayContract(contract,trace).verified,true);
  const bad=(index,delta)=>({...trace,events:events.map((e,i)=>i===index?{...e,...delta}:e)});
  for(const altered of [
    bad(3,{afterHp:80}),
    bad(3,{collisionVerified:false}),
    bad(3,{authority:'CLIENT'}),
    bad(4,{reportedHp:80}),
    bad(2,{causedBy:'wrong-parent'}),
    bad(2,{eventId:'event-1'}),
    bad(1,{eventId:123}),
    bad(0,{timestampMs:-1}),
    bad(4,{timestampMs:300}),
    {...trace,events:[events[0],...events]}
  ])assert.equal(verifyVibeCausalGameplayContract(contract,altered).verified,false);
  assert.equal(verifyVibeCausalGameplayContract({...contract,targetId:''},trace).verified,false);
});

test('C06 winner requires independent same-device matched proof and strict no-regression Pareto gain',()=>{
  const sourceRevision='c'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const base={id:'baseline',sourceRevision,evidenceId:'qa-base',proof,
    benchmarkKey:'fixed-combat-s1',deviceClass:'android-mid',modelFingerprint:'same-model@build-1',
    saveAndBalancePreserved:true,
    sameTaskBudget:true,regressionCount:0,runtimeMs:16,peakMemoryMb:80,modelCalls:2};
  const better={...base,id:'candidate',evidenceId:'qa-new',runtimeMs:12,peakMemoryMb:76,modelCalls:1};
  const spec={sourceRevision,benchmarkKey:base.benchmarkKey,deviceClass:base.deviceClass,
    modelFingerprint:base.modelFingerprint,baselineId:base.id};
  const winner=chooseRegressionSafeVibeWinner([base,better],spec);
  assert.equal(winner.verified,true);
  assert.equal(winner.winnerId,'candidate');
  assert.equal(winner.runtimeSpeedup,16/12);
  assert.equal(winner.memorySavedMb,4);
  assert.equal(winner.modelCallsSaved,1);
  assert.equal(winner.automaticCodePromotion,false);
  assert.equal(winner.externalMeasurementVerified,false);
  assert.equal(winner.modelFingerprint,base.modelFingerprint);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,regressionCount:1}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,peakMemoryMb:82}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,deviceClass:'desktop'}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,modelFingerprint:'other-model@build-1'}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,evidenceId:'qa-base'}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,runtimeMs:0}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,peakMemoryMb:0}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,better],{...spec,modelFingerprint:''}).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,proof:{...proof,runtime:'FAIL'}}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,{...better,id:'baseline'}],spec).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,better],{...spec,baselineId:'unrecorded'}).verified,false);
  assert.equal(chooseRegressionSafeVibeWinner([base,better],{...spec,sourceRevision:''}).verified,false);
  const report=assessVibeCodingCapabilities({sourceRevision,candidates:[base,better],optimizationBenchmark:spec});
  assert.equal(report.requirements.C06.winnerId,'candidate');
  assert.equal(report.requirements.C06.verified,true);
});

test('C02 deeply nested source-bound recipes use stack-safe dependency traversal',()=>{
  const sourceRevision='d'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  // Reverse enumeration maximizes DFS depth: recursion overflows on the old engine.
  const count=12000;
  const recipes=Array.from({length:count},(_,i)=>({
    id:'step-'+i,sourceRevision,evidenceId:'recipe-proof-'+i,proof,verified:true,
    engine:'web',genre:'survival',rollbackFingerprint:'rollback-'+i,
    permittedEditScope:['file/owner-'+i],preconditions:['source-contract-present'],
    declarativeTransformation:{kind:'CONNECT_EXISTING_ACTION'},
    dependencies:i?['step-'+(i-1)]:[]
  })).reverse();
  const result=composeVerifiedCodingRecipes(recipes,{engine:'web',genre:'survival',sourceRevision});
  assert.equal(result.verified,true);
  assert.equal(result.order.length,count);
  assert.equal(result.order[0],'step-0');
  assert.equal(result.order[count-1],'step-'+(count-1));
  assert.equal(result.manualExecutionRequired,true);
  const cyclic=recipes.slice(0,2).map(x=>({...x}));
  cyclic[1].dependencies=[cyclic[0].id];
  cyclic[0].dependencies=[cyclic[1].id];
  assert.equal(composeVerifiedCodingRecipes(cyclic,{engine:'web',genre:'survival',sourceRevision}).verified,false);
});

test('C02 composite plans reject nested scope conflicts and invalid recipes without claiming integrated runtime',()=>{
  const sourceRevision='e'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const recipe=(id,scope,dependencies=[])=>({id,sourceRevision,evidenceId:'proof-'+id,proof,verified:true,
    engine:'web',genre:'rpg',rollbackFingerprint:'rollback-'+id,permittedEditScope:[scope],
    preconditions:['existing-contract'],declarativeTransformation:{kind:'CONNECT_EXISTING_ACTION'},dependencies});
  const options={engine:'web',genre:'rpg',sourceRevision};
  const combat=recipe('combat','systems/combat'),save=recipe('save','systems/save',['combat']);
  const plan=composeVerifiedCodingRecipes([save,combat],options);
  assert.equal(plan.verified,true);
  assert.deepEqual(plan.order,['combat','save']);
  assert.equal(plan.compositionPlanOnly,true);
  assert.equal(plan.combinedRuntimeVerified,false);
  assert.equal(plan.automaticCodePromotion,false);
  assert.ok(plan.requiredCombinedVerification.includes('INTEGRATED_RUNTIME'));
  for(const scope of ['systems/combat/hit','systems//combat','systems/combat/../save','systems/*','/systems/combat','']){
    const other=recipe('other',scope);
    assert.equal(composeVerifiedCodingRecipes([combat,other],options).verified,false);
    assert.equal(composeVerifiedCodingRecipes([other,combat],options).verified,false);
  }
  assert.equal(composeVerifiedCodingRecipes([combat,save],{...options,sourceRevision:''}).verified,false);
  const invalid={...recipe('invalid','systems/ui'),verified:false};
  assert.equal(assessVibeCodingCapabilities({...options,recipes:[combat,save,invalid]}).requirements.C02.verified,false);
  assert.equal(composeVerifiedCodingRecipes([combat,{...save,preconditions:[' ']}],options).verified,false);
});

test('C03 invalid evidence cannot squat on a later valid proof identifier',()=>{
  const sourceRevision='a'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const valid={sourceRevision,evidenceId:'shared-evidence-1',proof,domain:'COMBAT',genre:'survival',
    platform:'WEB',benchmarkVersion:'fixed-v1',independentQaRecorded:true,
    regressionRecorded:true,result:'PASS',modelCalls:0,holdout:true};
  const invalidRevision={...valid,sourceRevision:'not-a-git-sha'};
  const invalidProof={...valid,proof:{...proof,regression:'FAIL'}};
  const invalidBenchmark={...valid,benchmarkVersion:''};
  const results=buildVerifiedVibeCapabilityLedger([invalidRevision,invalidProof,invalidBenchmark,valid,valid]);
  assert.equal(results.length,1);
  assert.equal(results[0].attempts,1);
  assert.equal(results[0].pass,1);
  assert.equal(results[0].verifiedPassRate,1);
});

test('C06 all selection paths require matched evidence and retain a safe baseline without improvement',()=>{
  const sourceRevision='c'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const base={id:'baseline',sourceRevision,evidenceId:'base',proof,benchmarkKey:'fixed',deviceClass:'phone',
    modelFingerprint:'same@build',saveAndBalancePreserved:true,sameTaskBudget:true,
    regressionCount:0,runtimeMs:20,peakMemoryMb:100,modelCalls:2};
  const better={...base,id:'better',evidenceId:'better',runtimeMs:15};
  const worse={...base,id:'worse',evidenceId:'worse',runtimeMs:10,peakMemoryMb:101};
  const spec={sourceRevision,benchmarkKey:'fixed',deviceClass:'phone',modelFingerprint:'same@build',baselineId:'baseline'};
  const selected=chooseRegressionSafeVibeWinner([base,worse,better],spec);
  assert.equal(selected.winnerId,'better');
  assert.equal(selected.safeImprovementCount,1);
  assert.equal(selected.selectionDecision,'PREFER_VERIFIED_CANDIDATE');
  const retained=chooseRegressionSafeVibeWinner([base,worse],spec);
  assert.equal(retained.verified,false);
  assert.equal(retained.winnerId,null);
  assert.equal(retained.selectionDecision,'RETAIN_BASELINE');
  assert.equal(retained.safeImprovementCount,0);
  for(const candidates of [[base,{...better,id:7}],[base,{...better,id:' baseline '}],[base,{...better,evidenceId:'base'}]]){
    const invalid=chooseRegressionSafeVibeWinner(candidates,spec);
    assert.equal(invalid.verified,false);
    assert.equal(invalid.selectionDecision,'COLLECT_MATCHED_EVIDENCE');
    assert.equal(invalid.safeImprovementCount,null);
  }
  const missing=assessVibeCodingCapabilities({sourceRevision,candidates:[base,better]}).requirements.C06;
  assert.equal(missing.verified,false);
  assert.equal(missing.winnerId,null);
  assert.equal(missing.selectionDecision,'COLLECT_MATCHED_EVIDENCE');
});

test('C06 linear winner tournament is deterministic for large candidate sets',()=>{
  const sourceRevision='a'.repeat(40);
  const proof={independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true};
  const base={id:'baseline',sourceRevision,evidenceId:'baseline-proof',proof,
    benchmarkKey:'same-task-1',deviceClass:'phone-a',modelFingerprint:'model@exact-build',
    saveAndBalancePreserved:true,sameTaskBudget:true,regressionCount:0,
    runtimeMs:20,peakMemoryMb:100,modelCalls:3};
  const candidates=Array.from({length:5000},(_,i)=>({
    ...base,id:'candidate-'+String(i).padStart(5,'0'),evidenceId:'measured-'+i,
    runtimeMs:12,peakMemoryMb:90,modelCalls:2
  }));
  const special={...base,id:'candidate-best',evidenceId:'measured-best',
    runtimeMs:5,peakMemoryMb:80,modelCalls:1};
  const spec={sourceRevision,benchmarkKey:base.benchmarkKey,deviceClass:base.deviceClass,
    modelFingerprint:base.modelFingerprint,baselineId:base.id};
  const result=chooseRegressionSafeVibeWinner([base,...candidates,special],spec);
  assert.equal(result.verified,true);
  assert.equal(result.winnerId,'candidate-best');
  assert.equal(result.eligibleCandidates,5002);
  assert.equal(result.automaticCodePromotion,false);
  assert.equal(result.externalMeasurementVerified,false);
  const reordered=chooseRegressionSafeVibeWinner([special,...candidates.slice().reverse(),base],spec);
  assert.equal(reordered.winnerId,result.winnerId);
  const blocked=chooseRegressionSafeVibeWinner([base,{...special,peakMemoryMb:101}],spec);
  assert.equal(blocked.verified,false);
});


// [학습 회귀] 검증 전/오래된 플레이테스트는 WEB/ROBLOX 공통 개념으로 승격하지 않는다.
test('verified cross-platform algorithm concepts require actual matched game-play evidence',()=>{
 const revision='b'.repeat(40);
 const base={evidenceId:'qa-algorithm-1',gameId:'sample',platform:'WEB',domain:'AI',
  sourceRevision:revision,playtestSourceRevision:revision,actualGamePlaytest:true,
  gameSourceChanged:true,saveAndBalancePreserved:true,heldOutCases:3,
  regressionCount:0,result:'PASS',license:'MIT',playtestRunId:123456,
  searchStrategy:'BOUNDED_AST_EVOLUTION_CEGIS',
  ast:['max',['param',0],['param',1]],
  proof:{evidenceId:'qa-algorithm-1',sourceRevision:revision,independentQa:'PASS',
    regression:'PASS',runtime:'PASS',actualPlatformRuntime:true}};
 const blocked=applyVerifiedAlgorithmEvolution({},{
  algorithmEvolutionEvidence:[{...base,proof:{...base.proof,runtime:'PENDING'}}]});
 assert.equal(blocked.added,0);
 assert.equal(retrieveVerifiedAlgorithmConcepts({
   stateInput:blocked.state,platform:'ROBLOX',domain:'AI'}).length,0);
 const accepted=applyVerifiedAlgorithmEvolution(blocked.state,{
  algorithmEvolutionEvidence:[base]});
 assert.equal(accepted.added,1);
 assert.equal(accepted.state.algorithmEvolutionMemory.concepts.length,1);
 const transfer=retrieveVerifiedAlgorithmConcepts({
  stateInput:accepted.state,platform:'ROBLOX',domain:'AI'});
 assert.equal(transfer.length,1);
 assert.equal(transfer[0].requiresFreshHoldoutAndRuntimeQa,true);
 assert.equal(transfer[0].sourceWriteAuthorized,false);
 assert.equal(applyVerifiedAlgorithmEvolution(accepted.state,{
  algorithmEvolutionEvidence:[base]}).added,0);
 assert.equal(applyVerifiedAlgorithmEvolution(accepted.state,{
  algorithmEvolutionEvidence:[{...base,evidenceId:'qa-algorithm-old',
    playtestSourceRevision:'c'.repeat(40)}]}).added,0);
 assert.equal(applyVerifiedAlgorithmEvolution(accepted.state,{
  algorithmEvolutionEvidence:[{...base,evidenceId:'qa-algorithm-unlicensed',
    license:'GPL-3.0'}]}).added,0);
 const strategy=preferVerifiedAlgorithmStrategy({
  stateInput:accepted.state,platform:'WEB',domain:'AI'});
 assert.equal(strategy.eligible,false,'single success cannot self-certify strategy promotion');
});
test('algorithm concepts survive mastery refresh without becoming production or runtime PASS',()=>{
 const revision='c'.repeat(40);
 const evidence={evidenceId:'qa-roblox-algorithm',gameId:'demo',platform:'ROBLOX',
  domain:'AI',searchStrategy:'BOUNDED_AST_EVOLUTION_CEGIS',
  sourceRevision:revision,playtestSourceRevision:revision,
  gameSourceChanged:true,actualGamePlaytest:true,saveAndBalancePreserved:true,
  heldOutCases:2,regressionCount:0,playtestRunId:123457,result:'PASS',ast:['abs',['param',0]],
  proof:{evidenceId:'qa-roblox-algorithm',sourceRevision:revision,
   independentQa:'PASS',regression:'PASS',runtime:'PASS',actualPlatformRuntime:true}};
 const refreshed=refreshLearningMotor({queueInput:{tasks:[],algorithmEvolutionEvidence:[evidence]},
  companyQueueInput:{tasks:[]},roadmapInput:{}});
 assert.equal(refreshed.addedVerifiedAlgorithms,1);
 assert.equal(refreshed.state.algorithmEvolutionMemory.concepts.length,1);
 assert.equal(refreshed.state.authorityExpanded,false);
 const stable=refreshLearningMotor({stateInput:refreshed.state,
  queueInput:{tasks:[],algorithmEvolutionEvidence:[evidence]},
  companyQueueInput:{tasks:[]},roadmapInput:{}});
 assert.equal(stable.addedVerifiedAlgorithms,0);
 assert.equal(stable.state.algorithmEvolutionMemory.concepts.length,1);
});

 // [학습 회귀] 정식 실패 식별자만 있어도 같은 원인의 검증된 수리법을 우선 찾아야 한다.
test('exact current failure signature retrieves verified recovery before stale historical errors',()=>{
  const task={gameId:'ocean',target:'roblox',taskType:'bottleneck-repair',
    goal:'repair source preflight',failureStage:'F0_SOURCE_PREFLIGHT',
    failureSignature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
    evidence:['failure-cause:OLD_REMOTE_RUNTIME_FAILURE']};
  const memory={records:[
    {id:'current',gameId:'ocean',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
      problem:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',failureCause:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
      change:'repair the exact source preflight',reusablePatterns:['verify source revision and compiler'],
      evidence:['verified-f0-repair'],confirmations:2},
    {id:'stale',gameId:'ocean',engine:'roblox',verified:true,reusable:true,outcome:'PASS',
      problem:'runtime-failure:OLD_REMOTE_RUNTIME_FAILURE',failureCause:'runtime-failure:OLD_REMOTE_RUNTIME_FAILURE',
      change:'fix old remote event',reusablePatterns:['check old remote'],
      evidence:['verified-old-repair'],confirmations:10},
    {id:'unverified',gameId:'ocean',engine:'roblox',verified:false,reusable:true,outcome:'PASS',
      problem:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',failureCause:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
      change:'unsafe guess',reusablePatterns:['fake green QA']}
  ]};
  const result=retrieveUnifiedLearning({task,experienceInput:memory});
  assert.equal(failureFingerprintForTask(task),'roblox|ROBLOX_F0_SOURCE_PREFLIGHT_FAILED');
  assert.equal(result.failureLocalMemory[0].id,'current');
  assert.ok(result.failureLocalMemory[0].reasons.includes('same-game-same-failure'));
  assert.equal(result.failureLocalMemory.some(x=>x.id==='unverified'),false);
  assert.equal(result.failureLocalMemory.some(x=>x.id==='stale'),false);
  assert.match(learningGuidance(result),/verify source revision and compiler/);
  assert.doesNotMatch(learningGuidance(result),/fake green QA/);
});
test('explicit failure signature dominates stale evidence but free-form messages remain bounded',()=>{
  assert.equal(failureFingerprintForTask({target:'roblox',failureSignature:'ROBLOX_SCRIPT_RUNTIME_FAILED',
    evidence:['runtime-failure:OLD_STUDIO_ERROR']}),
    'roblox|ROBLOX_SCRIPT_RUNTIME_FAILED');
  const plain=failureFingerprintForTask({target:'web',failureSignature:'some casual words with spaces',
    evidence:['runtime-failure:STABLE_FAILURE_CODE']});
  assert.equal(plain,'web|STABLE_FAILURE_CODE');
});

test('verified recovery cause outranks its own stale evidence fingerprints',()=>{
  const context=retrieveUnifiedLearning({
    task:{target:'roblox',gameId:'ocean',failureSignature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
      goal:'repair exact F0 failure'},
    experienceInput:{records:[{
      id:'verified-current',engine:'roblox',gameId:'ocean',verified:true,reusable:true,
      outcome:'PASS',problem:'repair exact F0 failure',
      failureCause:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
      evidence:['runtime-failure:OLD_STUDIO_ERROR'],
      reusablePatterns:['rerun current F0 after source correction']
    }]}
  });
  assert.equal(context.failureLocalMemory[0]?.id,'verified-current');
  assert.ok(context.failureLocalMemory[0]?.reasons.includes('same-game-same-failure'));
});


// [전략 자가학습 회귀] 동일한 변경 증거의 중복과 실제 반례를 구분한다.
test('verified algorithm strategy ranking rejects duplicate, stale and failure-only histories',()=>{
 const evolution='BOUNDED_AST_EVOLUTION_CEGIS',enumerative='BOUNDED_ENUMERATIVE_CEGIS';
 const row=(id,revision,strategy,result='PASS',extra={})=>({
  evidenceId:id,gameId:'demo',platform:'WEB',domain:'AI',sourceRevision:revision,
  playtestSourceRevision:revision,playtestRunId:123456,actualGamePlaytest:true,
  gameSourceChanged:true,saveAndBalancePreserved:true,heldOutCases:3,
  regressionCount:0,result,searchStrategy:strategy,ast:['abs',['param',0]],
  reproduced:result==='FAIL',counterexampleId:'counter-'+id,failureSignature:'WRONG_ALGORITHM_RESULT',
  proof:{evidenceId:id,sourceRevision:revision,independentQa:'PASS',regression:'PASS',
   runtime:'PASS',actualPlatformRuntime:true},...extra});
 const a='a'.repeat(40),b='b'.repeat(40),c='c'.repeat(40),d='d'.repeat(40),e='e'.repeat(40);
 const choose=stateInput=>preferVerifiedAlgorithmStrategy({stateInput,platform:'WEB',domain:'AI'});
 const baseline=applyVerifiedAlgorithmEvolution({}, {algorithmEvolutionEvidence:[
  row('ast-a',a,evolution),row('enum-a',a,enumerative),row('ast-b',b,evolution),
  row('ast-c',c,evolution),row('enum-b',b,enumerative,'FAIL'),
  row('enum-c',c,enumerative,'FAIL'),row('infra',d,evolution,'FAIL',{infrastructureFailure:true}),
  row('runner',e,evolution,'FAIL',{failureClass:'RUNNER_OR_INFRASTRUCTURE_FAILURE'})
 ]});
 assert.equal(baseline.added,4,'both strategies at the same revision must survive');
 assert.equal(baseline.negative,2);
 assert.equal(baseline.rejected,2);
 const ranked=choose(baseline.state);
 assert.equal(ranked.strategy,evolution);
 assert.deepEqual(ranked.evidenceIds,['ast-a','ast-b','ast-c']);
 assert.equal(ranked.scores.find(x=>x.strategy===enumerative).failures,2);
 const memory=baseline.state.algorithmEvolutionMemory;
 const duplicate={...memory.concepts.find(x=>x.id==='ast-a'),id:'ast-duplicate'};
 duplicate.proof={...duplicate.proof,evidenceId:duplicate.id};
 const stale={...memory.concepts.find(x=>x.id==='ast-b')};
 stale.proof={...stale.proof,stale:true};
 const polluted={...baseline.state,algorithmEvolutionMemory:{...memory,
  concepts:[...memory.concepts.filter(x=>x.id!=='ast-b'),duplicate,stale,null]}};
 assert.equal(choose(polluted).eligible,false,'a repeated revision and stale record cannot reach three samples');
 const worse=applyVerifiedAlgorithmEvolution(baseline.state,{algorithmEvolutionEvidence:[
  row('ast-a-counter',a,evolution,'FAIL'),row('ast-d-counter',d,evolution,'FAIL'),
  row('ast-e-counter',e,evolution,'FAIL')
 ]});
 const after=choose(worse.state);
 assert.equal(after.eligible,false);
 assert.equal(after.strategy,null);
 assert.equal(after.scores.find(x=>x.strategy===evolution).success,2);
 assert.equal(after.scores.find(x=>x.strategy===evolution).failures,3);
 assert.equal(after.sourceWriteAuthorized,false);
 const reversed={...baseline.state,algorithmEvolutionMemory:{...memory,
  concepts:[...memory.concepts].reverse(),failures:[...memory.failures].reverse()}};
 assert.deepEqual(choose(reversed),ranked);
});


test('verified algorithm concept retrieval excludes only matching reproduced counterexamples',()=>{
 const revision='a'.repeat(40),strategy='BOUNDED_AST_EVOLUTION_CEGIS';
 const record=(id,gameId,benchmarkKey,result='PASS',extra={})=>({
  evidenceId:id,gameId,platform:'WEB',domain:'AI',sourceRevision:revision,
  playtestSourceRevision:revision,playtestRunId:123456,actualGamePlaytest:true,
  gameSourceChanged:true,saveAndBalancePreserved:true,heldOutCases:3,regressionCount:0,
  result,benchmarkKey,searchStrategy:strategy,ast:['abs',['param',0]],
  reproduced:result==='FAIL',counterexampleId:'counter-'+id,failureSignature:'WRONG_RESULT',
  proof:{evidenceId:id,sourceRevision:revision,independentQa:'PASS',regression:'PASS',
   runtime:'PASS',actualPlatformRuntime:true},...extra});
 const learned=applyVerifiedAlgorithmEvolution({}, {algorithmEvolutionEvidence:[
  record('blocked','demo','combat'),record('other-game','other','combat'),
  record('different-benchmark','third','movement'),record('local-safe','demo','safe','PASS',{
   sourceRevision:'b'.repeat(40),playtestSourceRevision:'b'.repeat(40),
   proof:{evidenceId:'local-safe',sourceRevision:'b'.repeat(40),independentQa:'PASS',
    regression:'PASS',runtime:'PASS',actualPlatformRuntime:true}}),
  record('real-counter','demo','combat','FAIL'),record('wrong-benchmark','third','combat','FAIL'),
  record('infra','other','combat','FAIL',{infrastructureFailure:true}),
  record('unverified','other','combat','FAIL',{proof:{evidenceId:'unverified',sourceRevision:revision,
   independentQa:'PASS',regression:'PASS',runtime:'PENDING',actualPlatformRuntime:true}})
 ]});
 assert.equal(learned.added,4);
 assert.equal(learned.negative,2);
 const result=retrieveVerifiedAlgorithmConcepts({stateInput:learned.state,platform:'WEB',domain:'AI',gameId:'demo',includeEvidence:true});
 assert.deepEqual(result.concepts.map(row=>row.evidenceId),['local-safe','different-benchmark','other-game']);
 assert.deepEqual(result.blocked,[{knowledgeId:'blocked',failureEvidenceIds:['real-counter']}]);
 assert(result.concepts.every(row=>row.requiresFreshHoldoutAndRuntimeQa&&!row.sourceWriteAuthorized));
 const stale=JSON.parse(JSON.stringify(learned.state));
 stale.algorithmEvolutionMemory.failures.find(row=>row.id==='real-counter').proof.stale=true;
 assert(retrieveVerifiedAlgorithmConcepts({stateInput:stale,platform:'WEB',domain:'AI'}).some(row=>row.evidenceId==='blocked'));
 assert.equal(retrieveVerifiedAlgorithmConcepts({stateInput:learned.state,platform:'WEB',domain:'OTHER'}).length,0);
});


// [학습 성장] 같은 과제·검증 계약의 실제 전후 관측만 지표에 넣고 향상을 자동 승격하지 않는다.
test('C03 growth compares matched runtime observations and excludes unmatched or infrastructure evidence',()=>{
 const contract='c'.repeat(64),beforeRevision='a'.repeat(40),afterRevision='b'.repeat(40);
 const row=(id,role,result,extra={})=>{
  const sourceRevision=role==='BEFORE'?beforeRevision:afterRevision;
  const comparisonId='pair-'+id,evidenceId=comparisonId+'-'+role;
  const proof={evidenceId,sourceRevision,outcome:result,comparisonId,comparisonRole:role,
   comparisonContractDigest:contract,independentQa:'PASS',regression:'PASS',
   runtime:'PASS',actualPlatformRuntime:true};
  return {sourceRevision,evidenceId,proof,comparisonId,comparisonRole:role,
   comparisonContractDigest:contract,taskClass:'REPAIR',taskFingerprint:'task-'+id,gameId:'demo',
   domain:'COMBAT',genre:'rpg',platform:'WEB',benchmarkVersion:'v1',result,
   independentQaRecorded:true,regressionRecorded:true,saveAndBalancePreserved:true,
   generationAttempts:role==='BEFORE'?3:1,firstCandidatePass:role==='AFTER'&&result==='PASS',
   repeatedFailure:role==='BEFORE'&&result==='FAIL',...extra};
 };
 const observations=[row(1,'BEFORE','FAIL'),row(1,'AFTER','PASS'),row(2,'BEFORE','PASS'),
  row(2,'AFTER','PASS'),row(3,'BEFORE','FAIL'),row(3,'AFTER','PASS'),
  row(4,'BEFORE','PASS'),row(4,'AFTER','FAIL',{infrastructureFailure:true}),
  row(5,'BEFORE','PASS'),row(5,'AFTER','PASS',{taskFingerprint:'other-task'}),
  row(6,'BEFORE','FAIL'),row(6,'AFTER','PASS',{saveAndBalancePreserved:false}),
  row(7,'BEFORE','PASS'),row(7,'AFTER','PASS',{comparisonContractDigest:'d'.repeat(64)})];
 const ledger=buildVerifiedVibeCapabilityLedger([...observations,observations[0]]);
 assert.equal(ledger.length,1);
 const growth=ledger[0].growth;
 assert.equal(growth.matchedPairs,3);
 assert.equal(growth.before.passRate,1/3);
 assert.equal(growth.after.passRate,1);
 assert.equal(growth.before.averageGenerationAttempts,3);
 assert.equal(growth.after.averageGenerationAttempts,1);
 assert.equal(growth.delta.averageGenerationAttempts,-2);
 assert.equal(growth.before.repeatedFailureRate,2/3);
 assert.equal(growth.after.repeatedFailureRate,0);
 assert.equal(growth.after.firstCandidatePassRate,1);
 assert.equal(growth.learningImprovementProven,false);
 assert.equal(growth.authorityExpanded,false);
 assert.equal(buildVerifiedVibeCapabilityLedger([observations[0]])[0].growth.before,null);
 const single=buildVerifiedVibeCapabilityLedger(observations.slice(0,2))[0].growth;
 assert.equal(single.status,'INSUFFICIENT_MATCHED_SAMPLES');
 const duplicate={...observations[0],evidenceId:'duplicate-before',
  proof:{...observations[0].proof,evidenceId:'duplicate-before'}};
 assert.equal(buildVerifiedVibeCapabilityLedger([...observations,duplicate])[0].growth.matchedPairs,2);
 const refreshed=refreshLearningMotor({queueInput:{tasks:[],capabilityEvidence:{attempts:observations}}});
 assert.equal(refreshed.benchmark.capabilityLedger[0].growth.matchedPairs,3);
});

test('verified coding strategy recovery attribution reuses current exact failure without trusting conflicting history',()=>{
 const fp='web|FAILED_SAVE',other='web|OTHER_FAILURE';
 const mk=(id,strategy,gameId,signature,marker,extra=[])=>({
  id,gameId,target:'web',failureSignature:signature,evidence:[
   'role-result:regression:PASS','role-result:review:PASS','candidate-identity:PASS',
   'coding-strategy:'+strategy,'coding-candidate-first-attempt:YES','coding-generation-attempts:1',
   ...(marker?['coding-failure-fingerprint:'+marker]:[]),...extra]
 });
 const tasks=Array.from({length:5},(_,i)=>mk('repair'+i,'CAUSAL_TRACE_FIRST',i%2?'g2':'g1','FAILED_SAVE',null));
 const rival=Array.from({length:5},(_,i)=>mk('other'+i,'RESPONSIBILITY_FIRST',i%2?'g2':'g3','OTHER_FAILURE',other));
 const learned=applyVerifiedCodingStrategyOutcomes({}, {tasks:[...tasks,...rival]});
 assert.equal(learned.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST.failureFingerprints[fp].verifiedApplications,5);
 const preferred=preferredCodingStrategyForTask({task:{gameId:'g3',target:'web',failureSignature:'FAILED_SAVE'},stateInput:learned.state});
 assert.equal(preferred.strategy,'CAUSAL_TRACE_FIRST');
 assert.equal(preferred.selectionReason,'SAME_FAILURE_VERIFIED');
 assert.equal(preferred.advisoryOnly,true);
 assert.equal(preferred.authorityExpanded,false);
 const conflict=applyVerifiedCodingStrategyOutcomes({}, {tasks:[mk('conflict','CAUSAL_TRACE_FIRST','g1','FAILED_SAVE',other)]});
 assert.equal(conflict.added,1);
 assert.deepEqual(conflict.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST.failureFingerprints,{});
 const legacy=applyVerifiedCodingStrategyOutcomes({}, {tasks:[mk('legacy','CAUSAL_TRACE_FIRST','g1',undefined,fp)]});
 assert.equal(legacy.state.codingStrategyMemory.strategies.CAUSAL_TRACE_FIRST.failureFingerprints[fp].verifiedApplications,1);
 assert.equal(applyVerifiedCodingStrategyOutcomes(learned.state,{tasks:[...tasks,...rival]}).added,0);
 assert.equal(applyVerifiedCodingStrategyOutcomes({}, {tasks:[
  mk('fail','CAUSAL_TRACE_FIRST','g1','FAILED_SAVE',fp,['failure-cause:fan-in-regression-failed'])
 ]}).added,0);
 assert.equal(applyVerifiedCodingStrategyOutcomes({}, {tasks:[{...tasks[0],target:'roblox'}]}).added,0);
});

test('verified cross-game algorithm seeds retain distinct feature benchmarks and match destination inputs',()=>{
 const revision='b'.repeat(40),strategy='BOUNDED_AST_EVOLUTION_CEGIS';
 const row=(id,gameId,benchmarkKey,ast,platform='WEB',result='PASS')=>({
  evidenceId:id,gameId,benchmarkKey,ast,platform,domain:'AI',sourceRevision:revision,
  playtestSourceRevision:revision,actualGamePlaytest:true,gameSourceChanged:true,
  saveAndBalancePreserved:true,heldOutCases:3,regressionCount:0,result,
  searchStrategy:strategy,playtestRunId:123456,reproduced:result==='FAIL',
  counterexampleId:'counter-'+id,failureSignature:'WRONG_ALGORITHM_RESULT',
  proof:{evidenceId:id,sourceRevision:revision,independentQa:'PASS',regression:'PASS',
   runtime:'PASS',actualPlatformRuntime:true}});
 const max=['max',['param',0],['param',1]],abs=['abs',['param',0]];
 const evidence=[row('max-origin','origin','combat',max),row('abs-origin','origin','movement',abs),
  row('too-many','other','combat',['+',['param',0],['param',2]]),
  row('duplicate-max','third','combat',max),
  row('native','destination','combat',['min',['param',0],['param',1]],'ROBLOX')];
 const learned=applyVerifiedAlgorithmEvolution({}, {algorithmEvolutionEvidence:evidence});
 assert.equal(learned.state.algorithmEvolutionMemory.concepts.filter(x=>x.gameId==='origin').length,2);
 const retrieve=(stateInput=learned.state,options={})=>retrieveVerifiedAlgorithmConcepts({
  stateInput,platform:'WEB',domain:'AI',gameId:'destination',benchmarkKey:'combat',parameterCount:2,...options});
 const concepts=retrieve();
 assert.deepEqual(concepts[0].ast,max);
 assert.equal(concepts[0].originPlatform,'WEB');
 assert.equal(concepts.filter(x=>JSON.stringify(x.ast)===JSON.stringify(max)).length,1);
 assert.ok(concepts.some(x=>x.evidenceId==='abs-origin'));
 assert.ok(!concepts.some(x=>x.evidenceId==='too-many'));
 assert.deepEqual(retrieve(learned.state,{parameterCount:1}).map(x=>x.evidenceId),['abs-origin']);
 assert.equal(retrieve(learned.state,{parameterCount:0}).length,0);
 assert.ok(concepts.every(x=>x.requiresFreshHoldoutAndRuntimeQa&&!x.sourceWriteAuthorized));
 const negative=applyVerifiedAlgorithmEvolution(learned.state,{algorithmEvolutionEvidence:[
  row('bad-max','origin','combat',max,'WEB','FAIL')]});
 const result=retrieve(negative.state,{includeEvidence:true});
 assert.ok(result.blocked.some(x=>x.knowledgeId==='max-origin'));
 assert.ok(result.concepts.some(x=>x.evidenceId==='duplicate-max'));
});


// [실패 재사용] 같은 기능의 반복 검증 실패만 다음 탐색의 순서에 영향을 준다.
test('algorithm strategy reuses repeated benchmark failures without granting alternative verification',()=>{
 const ast='BOUNDED_AST_EVOLUTION_CEGIS',enumerative='BOUNDED_ENUMERATIVE_CEGIS';
 const record=(id,revision,benchmarkKey,result='FAIL',strategy=ast,extra={})=>({
  evidenceId:id,gameId:'game',platform:'WEB',domain:'AI',sourceRevision:revision,
  playtestSourceRevision:revision,playtestRunId:123456,actualGamePlaytest:true,
  gameSourceChanged:true,saveAndBalancePreserved:true,heldOutCases:3,regressionCount:0,
  result,benchmarkKey,searchStrategy:strategy,ast:['abs',['param',0]],
  reproduced:result==='FAIL',counterexampleId:'case-'+id,failureSignature:'WRONG_RESULT',
  proof:{evidenceId:id,sourceRevision:revision,independentQa:'PASS',regression:'PASS',
   runtime:'PASS',actualPlatformRuntime:true},...extra});
 const rev=x=>x.repeat(40);
 const learned=applyVerifiedAlgorithmEvolution({}, {algorithmEvolutionEvidence:[
  record('bad-a',rev('a'),'combat'),record('duplicate-a',rev('a'),'combat'),
  record('bad-b',rev('b'),'combat'),record('unrelated',rev('c'),'movement'),
  record('pass-d',rev('d'),'movement','PASS'),record('pass-e',rev('e'),'movement','PASS'),
  record('pass-f',rev('f'),'movement','PASS'),
  record('infra',rev('9'),'combat','FAIL',ast,{failureClass:'RUNNER_OR_INFRASTRUCTURE_FAILURE'})
 ]});
 assert.equal(learned.negative,4);
 assert.equal(learned.rejected,1);
 const choose=(benchmarkKey,stateInput=learned.state)=>preferVerifiedAlgorithmStrategy({
  stateInput,platform:'WEB',domain:'AI',benchmarkKey});
 const result=choose('combat');
 assert.equal(result.strategy,null);
 assert.equal(result.eligible,false);
 assert.equal(result.advisoryStrategy,enumerative);
 assert.equal(result.selectionReason,'REPEATED_BENCHMARK_FAILURE');
 assert.deepEqual(result.repeatedFailures,[{strategy:ast,signature:'WRONG_RESULT',evidenceIds:['bad-a','bad-b']}]);
 assert.equal(result.sourceWriteAuthorized,false);
 assert.equal(choose('movement').strategy,ast);
 assert.equal(choose('unknown').advisoryStrategy,null);
 assert.equal(choose('').advisoryStrategy,null);
 const contaminated=JSON.parse(JSON.stringify(learned.state));
 contaminated.algorithmEvolutionMemory.failures.find(row=>row.id==='bad-b').failureClass='RUNNER_OR_INFRASTRUCTURE_FAILURE';
 assert.equal(choose('combat',contaminated).advisoryStrategy,null);
 const opposite=applyVerifiedAlgorithmEvolution(learned.state,{algorithmEvolutionEvidence:[
  record('enum-bad-c',rev('c'),'combat','FAIL',enumerative),
  record('enum-bad-d',rev('d'),'combat','FAIL',enumerative)]});
 assert.equal(choose('combat',opposite.state).advisoryStrategy,null);
});
