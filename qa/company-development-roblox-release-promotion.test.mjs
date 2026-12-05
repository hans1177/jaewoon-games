test('verified Roblox final publication restarts the same Vibe2 BUILD_UP planner as Web, after exact F0 dispatch',()=>{
  const source=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  const verify=source.indexOf('      - name: Check exact published version with Roblox Open Cloud');
  const persist=source.indexOf('      - name: Persist exact post-publish QA for this publication cycle',verify);
  const restart=source.indexOf("      - name: Restart this game's F0 from exact current main after verified publication",persist);
  const end=source.indexOf('  thumbnail-sync:',restart);
  assert.ok(verify>=0&&persist>verify&&restart>persist&&end>restart);
  const step=source.slice(restart,end);
  assert.match(step,/if: steps\.verify\.outputs\.pass == 'true'/);
  assert.match(step,/restart_from_f0=true/);
  assert.match(step,/ROBLOX_POST_PUBLISH_NEXT_BUILD_UP=PLANNER_AFTER_F0_RUNTIME_SYNC/);
  assert.doesNotMatch(step,/gh workflow run vibe2-24h-runner\.yml/);
  const sync=fs.readFileSync('.github/workflows/company-roblox-source-drift-sync.yml','utf8');
  assert.ok(sync.indexOf('Persist runtime synchronization')<sync.indexOf('Refill existing Web-style BUILD_UP planner'));
  assert.match(sync,/gh workflow run vibe2-24h-runner\.yml.*--ref main/);
  const planner=fs.readFileSync('.github/workflows/vibe2-24h-runner.yml','utf8');
  assert.match(planner,/tools\/vibe2-auto-planner\.mjs/);
  assert.match(planner,/uses: \.\/\.github\/workflows\/vibe2-continuous-core\.yml/);
});
import fs from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import {runInNewContext} from 'node:vm';
import crypto from 'node:crypto';
import {assembleRobloxDevelopmentReleaseEvidence,assertRobloxLatestPublishCandidate} from '../tools/vibe3-roblox-platform.mjs';

const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');

function canonicalItem(){
  const sourceRevision='a'.repeat(40);
  const artifactIdentity=`sha256:${'b'.repeat(64)}`;
  const artifactRunId=12345;
  return {
    gameId:'seed-test-roblox',
    productionClass:'DEVELOPMENT_CONFIRMED',
    selectedPlatform:'ROBLOX',
    robloxSourceCommit:sourceRevision,
    robloxSourceFingerprint:'fingerprint',
    robloxSourceBootstrapPassedAt:'2026-09-15T00:00:00Z',
    robloxBuildSourceRevision:sourceRevision,
    robloxBuildArtifactIdentity:artifactIdentity,
    robloxBuildOrPackagePassed:true,
    robloxBuildPreflightPassed:true,
    robloxBuildPreflightEvidence:{pass:true,sourceRevision,artifactIdentity,authority:'roblox-five-distinct-lead-build-preflight'},
    robloxRuntimePassed:true,
    robloxServerClientBoundaryPassed:true,
    robloxDatastoreRejoinPassed:true,
    robloxRuntimeEvidence:{sourceRevision,artifactIdentity,artifactRunId,runtimePassed:true,serverClientBoundaryPassed:true,saveExists:false,datastoreRejoinPassed:true,authority:'roblox-real-studio-runtime'},
    robloxMobileControlUiPassed:true,
    robloxIndependentQaPassed:true,
    robloxRegressionPassed:true,
    robloxExactRevisionPassed:true,
    robloxPostRuntimeQaEvidence:{sourceRevision,artifactIdentity,artifactRunId,exactRevision:true,mobileControlUiPassed:true,independentQaPassed:true,regressionPassed:true,authority:'roblox-real-studio-post-runtime-qa'},
    robloxMultiplayerMode:'COMPETITIVE',
    robloxMultiplayerApplicable:true,
    robloxMultiplayerQaPassed:true,
    robloxMultiplayerQaEvidence:{sourceRevision,artifactIdentity,artifactRunId,actualStudioRuntime:true,multiplayerClients:2,distinctPlayersPassed:true,serverAuthoritativeRoundtripPassed:true,peerVisibilityPassed:true,multiplayerQaPassed:true,authority:'roblox-real-studio-multiplayer-qa'},
    robloxFinalReviewPassed:true,
  };
}

test('development final release evidence is derived only from exact canonical prior evidence',()=>{
  const evidence=assembleRobloxDevelopmentReleaseEvidence(canonicalItem());
  assert.equal(evidence.pass,true);
  assert.equal(evidence.state,'PASS');
  assert.equal(evidence.sameRevision,true);
  assert.equal(evidence.sameArtifact,true);
  assert.equal(evidence.sameArtifactRun,true);
  assert.equal(evidence.protectedStatePreserved,true);
  assert.equal(evidence.multiplayerQaPassed,true);
  assert.equal(evidence.finalReviewPassed,true);
});

test('development final release evidence fails closed on final review, peer or artifact-run mismatch',()=>{
  const finalReviewMissing=canonicalItem();
  finalReviewMissing.robloxFinalReviewPassed=false;
  assert(assembleRobloxDevelopmentReleaseEvidence(finalReviewMissing).blockedReasons.includes('final-review-not-passed'));

  const peerMissing=canonicalItem();
  peerMissing.robloxMultiplayerQaEvidence.peerVisibilityPassed=false;
  assert(assembleRobloxDevelopmentReleaseEvidence(peerMissing).blockedReasons.includes('multiplayer-qa-not-passed'));

  const runMismatch=canonicalItem();
  runMismatch.robloxPostRuntimeQaEvidence.artifactRunId=99999;
  assert(assembleRobloxDevelopmentReleaseEvidence(runMismatch).blockedReasons.includes('development-artifact-run-mismatch'));

  const artifactMismatch=canonicalItem();
  artifactMismatch.robloxPostRuntimeQaEvidence.artifactIdentity=`sha256:${'c'.repeat(64)}`;
  assert.equal(assembleRobloxDevelopmentReleaseEvidence(artifactMismatch).exactRevision,false);
});

test('headless source preflight can never satisfy Roblox final release evidence',()=>{
  const item=canonicalItem();
  item.robloxValidationMode='HEADLESS_FAST_MVP';
  item.robloxFoundationF0Passed=true;
  item.robloxFoundationF0Evidence={
    sourcePreflightPassed:true,f0SourceIntegrityPassed:true,actualRuntimeEvidence:false,runtimeFoundationPassed:false,
    sourceRevision:item.robloxSourceCommit,artifactIdentity:item.robloxBuildArtifactIdentity,artifactRunId:12345
  };
  const evidence=assembleRobloxDevelopmentReleaseEvidence(item);
  assert.equal(evidence.pass,false);
  assert.equal(evidence.runtimePassed,false);
  assert.ok(evidence.blockedReasons.includes('headless-source-preflight-cannot-satisfy-runtime-release'));
});

test('pre-F9 publish is isolated while final private publish requires exact F9 identity and exact verified server-deployment eligibility',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/publish_stage:/);
  assert.match(candidate,/robloxValidationTarget/);
  assert.match(candidate,/canonicalGameTarget:false/);
  assert.match(candidate,/validationOnly:true/);
  assert.match(candidate,/publishStage==='final'/);
  assert.match(candidate,/finalEntry\?\.finalReviewPassed===true/);
  assert.match(candidate,/finalEntry\?\.f9ReleaseRegressionPassed===true/);
  assert.match(candidate,/finalEntry\?\.f9Evidence\?\.sourceRevision===revision/);
  assert.match(candidate,/finalEntry\?\.f9Evidence\?\.artifactIdentity===artifact/);
  assert.match(candidate,/evaluateInternalRelease/);
  assert.match(candidate,/ROBLOX_SERVER_PUBLICATION=BLOCKED_EXACT_F9/);
  assert.match(candidate,/ROBLOX_CANONICAL_PRIVATE_SERVER_PUBLICATION_GATE=EXACT_F9_SERVER_DEPLOYMENT/);
  assert.doesNotMatch(candidate,/development-game-server-publication-forbidden/);
  assert.match(candidate,/publishCycleId/);
});
test('existing post-runtime QA requires actual F1-F8 sentinel evidence on the exact candidate',()=>{
  const runtime=fs.readFileSync('.github/workflows/company-development-roblox-post-runtime-qa.yml','utf8');
  assert.match(runtime,/Roblox Runtime Foundation QA/);
  assert.match(runtime,/fetchRobloxRuntimeFoundationEvidence/);
  assert.match(runtime,/validateRobloxRuntimeFoundationEvidence/);
  assert.match(runtime,/candidate\.sourceRevision===sourceRevision/);
  assert.match(runtime,/candidate\.artifactIdentity===artifactIdentity/);
  assert.match(runtime,/runtimeAcceptancePassed===true/);
  assert.match(runtime,/GROUND_CONTACT_FAILURE/);
  assert.match(runtime,/ROBLOX_RUNTIME_ACCEPTANCE_PENDING/);
  assert.match(runtime,/item\.currentStep='ROBLOX_FINAL_REVIEW_REVALIDATION'/);
  assert.match(runtime,/actualRuntimeEvidence:true/);
  assert.doesNotMatch(runtime,/Studio QA \(Disabled\)/);
});

test('F9 is nonterminal and dispatches exact artifacts for every exact verified cycle',()=>{
  const finalReview=fs.readFileSync('.github/workflows/company-development-roblox-final-review-revalidation.yml','utf8');
  assert.match(finalReview,/Roblox F9 Final Review/);
  assert.match(finalReview,/item\.robloxFinalReviewPassed=true/);
  assert.match(finalReview,/item\.robloxF9ReleaseRegressionPassed=true/);
  assert.match(finalReview,/evaluateInternalRelease/);
  assert.match(finalReview,/releaseReadiness\.ready===true/);
  assert.match(finalReview,/item\.robloxInternalReleaseReady=serverPublishEligible/);
  assert.match(finalReview,/item\.robloxCanonicalPublishPending=serverPublishEligible/);
  assert.match(finalReview,/item\.currentStep='POST_F9_CONTINUOUS_EVOLUTION'/);
  assert.match(finalReview,/item\.canonicalState=serverPublishEligible\?'F9_VERIFIED_PUBLISH_DISPATCHED_CONTINUOUS_EVOLUTION':'F9_VERIFIED_DEVELOPMENT_CONTINUOUS_EVOLUTION'/);
  assert.match(finalReview,/if\(serverPublishEligible&&!publishQueue/);
  assert.match(finalReview,/robloxCanonicalPublishQueue/);
  assert.match(finalReview,/publish_stage=final/);
  assert.match(finalReview,/ROBLOX_F9_CANONICAL_PUBLISH_DISPATCHED=/);
});

// [마력숲 정식 배포 기본 검증] 삭제된 다른 게임 파일에 의존하지 않고 현재 활성 서버의 저장/입장 권한을 검증한다.
test('fantasy-survival foundation waits for actual meadow and gates core loop on verified profile',()=>{
  const server=fs.readFileSync('roblox-games/fantasy-survival/server/Game.server.luau','utf8');
  const worldIndex=server.indexOf('local gameWorld = workspace:FindFirstChild("FantasySurvivalWorld")');
  const bindIndex=server.indexOf('Players.PlayerAdded:Connect(onSurvivalPlayerAdded)');
  const remoteIndex=server.indexOf('local remote = ReplicatedStorage:FindFirstChild(Config.RemoteName)');
  assert.ok(remoteIndex>=0&&worldIndex>remoteIndex&&bindIndex>worldIndex,
    'live server must bind the world, remote, and player state before input approval');
  assert.match(server,/while player.Parent==Players and gameWorld:GetAttribute\("MeadowOuterRegionReady"\)~=true/);
  assert.match(server,/player:SetAttribute\("ProfileReady", true\)/);
  assert.match(server,/if typeof\(actionId\)\s*~=\s*"string" then return end/);
  assert.match(server,/if actionId=="meadow:profile:retry" then[\s\S]*?task\.defer\(onSurvivalPlayerAdded,player\)\s+return\s+end\s+if player:GetAttribute\("ProfileReady"\)\s*~=\s*true then return end\s+if actionId=="meadow:enter-world" then/);
  assert.match(server,/if actionId=="meadow:enter-world" then/);
  assert.match(server,/player:SetAttribute\("MeadowEnteredWorld",true\)/);
  assert.match(server,/if player:GetAttribute\("MeadowEnteredWorld"\)~=true then return false end/);
  assert.match(server,/GetDataStore\("fantasy-survival-development-v1"\)/);
  assert.match(server,/ray.FilterDescendantsInstances=\{meadowTerrain\}/);
});

test('new Roblox runtime candidate atomically invalidates stale release and QA pass state',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  for(const pattern of [
    /item\.robloxInternalReleaseEvidence=null/,
    /item\.robloxReleaseEvidence=null/,
    /item\.robloxFinalReviewPassed=false/,
    /item\.robloxF9ReleaseRegressionPassed=false/,
    /item\.robloxInternalVibePlayEvidence=null/,
    /item\.robloxGameCompletionEvidence=null/,
    /item\.robloxPlatformAdaptationEvidence=null/,
    /item\.robloxSecurityReleaseEvidence=null/,
    /item\.robloxPresentationCompletionEvidence=null/,
    /item\.robloxReleaseStabilityEvidence=null/,
    /item\.robloxPublicReleaseFinalEvidence=null/,
    /item\.robloxPostRuntimeQaEvidence=null/,
    /item\.robloxRuntimeEvidence=null/,
    /item\.robloxRuntimeFoundationEvidence=null/,
    /item\.robloxIndependentQaPassed=false/,
    /item\.robloxRegressionPassed=false/,
    /item\.robloxMultiplayerQaPassed=false/,
    /item\.robloxRuntimePassed=false/,
    /item\.robloxRuntimeFoundationPassed=false/,
  ]) assert.match(candidate,pattern);
});

test('F9 binds the promoted candidate to source artifact universe place and exact version runtime evidence',()=>{
  const finalReview=fs.readFileSync('.github/workflows/company-development-roblox-final-review-revalidation.yml','utf8');
  assert.match(finalReview,/candidate\.sourceRevision===sourceRevision/);
  assert.match(finalReview,/candidate\.artifactIdentity===artifactIdentity/);
  assert.match(finalReview,/String\(runtime\.universeId\|\|''\)===String\(candidate\.universeId\|\|''\)/);
  assert.match(finalReview,/String\(runtime\.placeId\|\|''\)===String\(candidate\.placeId\|\|''\)/);
  assert.match(finalReview,/runtime\.exactGame===true/);
  assert.match(finalReview,/runtime\.exactPlace===true/);
  assert.match(finalReview,/runtime\.exactVersion===true/);
  assert.match(finalReview,/Number\(runtime\.candidateVersionNumber\)===Number\(candidate\.versionNumber\)/);
  assert.match(finalReview,/post\.actualRuntimeEvidence===true/);
});


test('Roblox metadata scope failure cannot invalidate a successfully published runtime candidate',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(workflow,/name: Apply and verify Roblox title description and server size[\s\S]*?id: metadata[\s\S]*?continue-on-error: true/);
  assert.match(workflow,/METADATA_OUTCOME: \$\{\{ steps\.metadata\.outcome \}\}/);
  const metadata=workflow.slice(workflow.indexOf('      - name: Apply and verify Roblox title description and server size'),
    workflow.indexOf('      - name: Private runtime candidate deployment summary'));
  assert.ok(metadata.includes('git cat-file -e "$SOURCE_REVISION:$SOURCE_ROOT/launch-mvp.json"'));
  assert.match(metadata,/ROBLOX_EXPERIENCE_METADATA_UPDATE=NOT_APPLICABLE_NO_DECLARED_METADATA/);
  assert.ok(metadata.indexOf('NOT_APPLICABLE_NO_DECLARED_METADATA')<metadata.indexOf("node --input-type=module"),
    'no optional metadata source means no PATCH or invented metadata');
  assert.match(workflow,/ROBLOX_METADATA_SYNC=REPAIR_REQUIRED_NON_BLOCKING/);
  assert.match(workflow,/ROBLOX_METADATA_REQUIRED_OPEN_CLOUD_SCOPE=universe\.place:write/);
  assert.match(workflow,/ROBLOX_RUNTIME_CANDIDATE_INVALIDATED_BY_METADATA_FAILURE=NO/);
});

test('central foundation contract records the implemented atomic repair invariants',()=>{
  const roadmap=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const stack=roadmap.developmentLifecycleMachine.nativeGameFoundationValidationStack;
  assert.equal(stack.governingPrinciples.safeSpawnMustExistBeforePlayerBinding,true);
  assert.equal(stack.governingPrinciples.coreLoopRuntimeCheckpointRequiresSuccessfulGameStateTransition,true);
  assert.equal(stack.governingPrinciples.newRuntimeCandidateInvalidatesPriorReleasePassState,true);
  assert.equal(stack.governingPrinciples.f9ExactCandidateMustBindSourceArtifactUniversePlaceAndVersion,true);
});

test('central F0 contract pins official Luau compiler and exact source workflow requires compile evidence',()=>{
  const roadmap=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const f0=roadmap.developmentLifecycleMachine.nativeGameFoundationValidationStack.f0NativeCompiler;
  assert.equal(f0.required,true);
  assert.equal(f0.implementation,'OFFICIAL_LUAU_COMPILER');
  assert.equal(f0.version,'0.739');
  assert.equal(f0.sha256,'8a9b4b381021722c82d6e6cda0964b5c9e7f354ec1035fcd8b657acc22e49247');
  assert.equal(f0.allLuauFilesUnderGameSourceMustCompile,true);
  assert.equal(f0.structuralMarkersCannotSubstituteCompile,true);
  assert.equal(f0.missingCompilerEvidenceAction,'F0_BLOCKED');

  const preflight=fs.readFileSync('.github/workflows/company-development-roblox-headless-fast-mvp.yml','utf8');
  assert.match(preflight,/luau-lang\/luau\/releases\/download\/0\.739\/luau-ubuntu\.zip/);
  assert.match(preflight,/8a9b4b381021722c82d6e6cda0964b5c9e7f354ec1035fcd8b657acc22e49247/);
  assert.match(preflight,/git archive "\$SOURCE_REVISION" "\$SOURCE_PATH"/);
  assert.match(preflight,/luau-compile "\$file"/);
  assert.match(preflight,/--native-language-compile-passed=true/);
  assert.match(preflight,/--native-compiler-version=0\.739/);
});

test('central native foundation policy locks spawn ordering candidate invalidation and exact F9 identity',()=>{
  const roadmap=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const foundation=roadmap.developmentLifecycleMachine.nativeGameFoundationValidationStack;
  assert.equal(foundation.governingPrinciples.safeSpawnMustExistBeforePlayerBinding,true);
  assert.equal(foundation.governingPrinciples.coreLoopRuntimeCheckpointRequiresSuccessfulGameStateTransition,true);
  assert.equal(foundation.governingPrinciples.newRuntimeCandidateInvalidatesPriorReleasePassState,true);
  assert.equal(foundation.governingPrinciples.f9ExactCandidateMustBindSourceArtifactUniversePlaceAndVersion,true);
  assert.equal(foundation.robloxContract.spawnOrdering.safeSpawnLocationRequiredBeforePlayerBinding,true);
  assert.equal(foundation.robloxContract.coreLoopProof.failedOrRejectedActionMayNotEmitCoreLoopReady,true);
  assert.equal(foundation.releaseGate.newCandidateInvalidation.clearPriorFinalReviewPass,true);
  assert.deepEqual(foundation.releaseGate.f9ExactBinding,[
    'SOURCE_REVISION','ARTIFACT_IDENTITY','UNIVERSE_ID','PLACE_ID',
    'CANDIDATE_VERSION_NUMBER','POST_RUNTIME_QA','CODE_AND_STATIC_QA',
    'OFFICIAL_STUDIO_MCP_EXACT_ACTUAL_PLAY'
  ]);
  assert.equal(foundation.releaseGate.internalRuntimeValidationRequiredForInternalRelease,false);
  assert.equal(foundation.releaseGate.studioRequiredForInternalRelease,true);
});


test('Roblox runtime batch wakes when private candidate routing implementation changes',()=>{
  const runtime=fs.readFileSync('.github/workflows/company-development-roblox-runtime.yml','utf8');
  assert.match(runtime,/- '\.github\/workflows\/company-development-roblox-release-promotion\.yml'/);
  assert.match(runtime,/- 'tools\/vibe3-roblox-platform\.mjs'/);
  assert.match(runtime,/- 'qa\/company-development-roblox-release-promotion\.test\.mjs'/);
});


test('private runtime candidate uses the same shallow checkout contract while preserving ancestry proof',()=>{
  assert.match(workflow,/Checkout current canonical implementation[\s\S]*fetch-depth:\s*1[\s\S]*fetch-tags:\s*false[\s\S]*filter:\s*blob:none/);
  assert.doesNotMatch(workflow,/fetch-depth:\s*0/);
  assert.match(workflow,/git fetch --no-tags --depth=1 origin "\$SOURCE_REVISION"/);
  assert.match(workflow,/gh api "repos\/\$GITHUB_REPOSITORY\/compare\/\$SOURCE_REVISION\.\.\.\$\(git rev-parse HEAD\)"/);
  // [현행 소스] 후보와 현재 main의 실행 트리(shared/server/client)를 같은 경로로 비교한다.
  assert.ok(workflow.includes('git ls-tree -r "$SOURCE_REVISION" -- "$SOURCE_ROOT/default.project.json" "$SOURCE_ROOT/shared" "$SOURCE_ROOT/server" "$SOURCE_ROOT/client" | sha256sum'));
  assert.ok(workflow.includes('git ls-tree -r origin/main -- "$SOURCE_ROOT/default.project.json" "$SOURCE_ROOT/shared" "$SOURCE_ROOT/server" "$SOURCE_ROOT/client" | sha256sum'));
  assert.doesNotMatch(workflow,/git diff --quiet "\$SOURCE_REVISION" HEAD -- "\$SOURCE_ROOT"/);
});


test('public release rejects static-only multiplayer evidence and requires the same actual two-client sync proof',()=>{
  const item=canonicalItem();
  item.robloxMultiplayerQaPassed=false;
  item.robloxMultiplayerQaEvidence={...item.robloxMultiplayerQaEvidence,multiplayerQaPassed:false,peerVisibilityPassed:false};
  item.robloxInternalMultiplayerSimplifiedPassed=true;
  item.robloxInternalReleaseReady=true;
  item.robloxInternalReleaseEvidence={multiplayerVerificationMode:'TWO_CLIENT_ONE_SYNC',twoClientOneSyncPassed:false,publicRelease:false};
  const evidence=assembleRobloxDevelopmentReleaseEvidence(item);
  assert.equal(evidence.pass,false);
  assert.ok(evidence.blockedReasons.includes('multiplayer-qa-not-passed'));
});

test('Roblox candidate persistence never overwrites Unity execution evidence on a concurrent game',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  const start=workflow.indexOf('      - name: Persist proven internal release state only');
  const end=workflow.indexOf('      - name: Dispatch existing game tester runtime foundation QA',start);
  const block=workflow.slice(start,end);
  assert.match(block,/item\.executionEvidence&&String\(item\.executionEvidence\.platform\|\|''\)\.toUpperCase\(\)==='ROBLOX'/);
  assert.doesNotMatch(block,/if\(item\.executionEvidence\)\{/);
});

test('private runtime persistence retries from fresh company-runtime state instead of rebasing shared JSON',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  const start=workflow.indexOf('      - name: Persist proven internal release state only');
  const end=workflow.indexOf('      - name: Dispatch existing game tester runtime foundation QA',start);
  const block=workflow.slice(start,end);
  assert.ok(start>=0&&end>start);
  assert.match(block,/ROBLOX_RELEASE_RUNTIME_PERSIST_OPTIMISTIC_ATTEMPT=\$attempt\/5/);
  assert.match(block,/for attempt in 1 2 3 4 5; do/);
  assert.match(block,/git reset --hard "origin\/\$COMPANY_RUNTIME_BRANCH"/);
  assert.match(block,/ROBLOX_RELEASE_RUNTIME_PERSIST_CONFLICT_RETRY=/);
  assert.match(block,/ROBLOX_RELEASE_RUNTIME_PERSIST_WRITE=PUSHED/);
  assert.doesNotMatch(block,/git rebase /);
  assert.doesNotMatch(block,/git cherry-pick /);
});


test('validation and final publish dedupe same-game stage without workflow-level pending cancellation',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(workflow,/run-name: Roblox publish · \$\{\{ inputs\.game_id \|\| 'push' \}\} · \$\{\{ github\.event_name == 'workflow_dispatch' && \(inputs\.publish_stage \|\| 'validation'\) \|\| 'sync-only' \}\}/);
  const jobsAt=workflow.indexOf('\njobs:\n');
  assert.ok(jobsAt>0);
  const header=workflow.slice(0,jobsAt);
  // Push/schedule media refreshes coalesce, but validation/final publish remains
  // scoped to gameId, publish stage, exact SHA and immutable F9 cycle.
  assert.match(header,/roblox-media-main-latest/);
  assert.match(header,/format\('roblox-publish-exact-\{0\}-\{1\}-\{2\}-\{3\}', inputs\.game_id, inputs\.publish_stage, github\.sha, inputs\.publish_cycle_id\)/);
  assert.match(header,/cancel-in-progress: false/);
  assert.match(workflow,/release-dedupe:/);
  assert.match(workflow,/PUBLISH_STAGE: \$\{\{ inputs\.publish_stage \|\| 'validation' \}\}/);
  assert.match(workflow,/CURRENT_CONTROL_SHA: \$\{\{ github\.sha \}\}/);
  assert.match(workflow,/String\(r\.head_sha\|\|''\)===controlSha/);
  assert.match(workflow,/ROBLOX_PRIVATE_RUNTIME_DEDUPE_CONTROL_SHA=/);
  assert.match(workflow,/\['validation','final'\]\.includes\(publishStage\)/);
  assert.match(workflow,/const title='Roblox publish · '/);
});

test('central policy requires perpetual F0-F9 cycles and canonical publish only after F9',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  const roadmap=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const cycle=roadmap.roblox.deploymentControl.verifiedCyclePublication;
  assert.equal(cycle.f9Terminal,false);
  assert.equal(cycle.perpetualRepeat,true);
  assert.equal(cycle.canonicalGameTargetPublishBeforeF9Forbidden,true);
  assert.equal(cycle.preF9ValidationMustUseSeparateTarget,true);
  assert.equal(cycle.nextCycleMayStartOnlyAfterCanonicalPublishSuccess,true);
  assert.equal(cycle.nextCycleStartsAfterPublishDispatch,false);
  assert.equal(cycle.publicationOutcomeBlocksEvolution,true);
  assert.equal(cycle.publicationFailureMustRemainRetryTracked,true);
  assert.equal(cycle.publicationRetryMode,'AUTOMATIC_UNBOUNDED_CAUSAL_REDISPATCH');
  assert.equal(cycle.publicationRetryMustPreserveExactFailedCycleIdentity,true);
  assert.match(candidate,/const publicationTarget=publishStage==='final'\?\(item\.robloxPublicationTarget\|\|\{\}\):\(item\.robloxValidationTarget\|\|\{\}\)/);
  assert.match(candidate,/ROBLOX_VALIDATION_TARGET_PUBLISH=PASS/);
  assert.match(candidate,/ROBLOX_CANONICAL_FINAL_PUBLISH=PASS/);
});

test('Roblox publication failure remains retry-tracked without blocking the next evolution cycle',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(workflow,/entry\.status='RETRY_REQUIRED'/);
  assert.match(workflow,/item\.robloxCanonicalPublishPending=true/);
  assert.match(workflow,/robloxCanonicalPublishRepairCycleId/);
  assert.match(workflow,/ROBLOX_RELEASE_AUTOMATIC_REDISPATCH=YES_EXISTING_F9_REPAIR/);
  assert.match(workflow,/company-development-roblox-final-review-revalidation\.yml --repo "\$GITHUB_REPOSITORY" --ref main -f game_id="\$GAME_ID"/);
  assert.match(workflow,/ROBLOX_PUBLICATION_RETRY_BLOCKS_NEXT_EVOLUTION=NO/);
  assert.doesNotMatch(workflow,/ROBLOX_RELEASE_AUTOMATIC_REDISPATCH=NO/);
});

test('every rebuilt Roblox candidate invalidates prior Vibe play and external-public evidence before revalidation',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  for(const pattern of [
    /item\.robloxInternalVibePlayEvidence=null/,
    /item\.robloxGameCompletionEvidence=null/,
    /item\.robloxPlatformAdaptationEvidence=null/,
    /item\.robloxSecurityReleaseEvidence=null/,
    /item\.robloxPresentationCompletionEvidence=null/,
    /item\.robloxReleaseStabilityEvidence=null/,
    /item\.robloxPublicReleaseFinalEvidence=null/,
    /item\.currentStep='TARGET_PLATFORM_RUNTIME_FOUNDATION'/
  ]) assert.match(candidate,pattern);
});


test('pre-F9 validation target cannot fall back to the canonical game target',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/ROBLOX_VALIDATION_TARGET_MISSING_OR_INVALID/);
  assert.match(candidate,/ROBLOX_CANONICAL_PUBLICATION_TARGET_MISSING_OR_INVALID/);
  assert.match(candidate,/const selectedUsesSharedFallback=false/);
  assert.match(candidate,/company-runtime-pre-f9-validation-target/);
  assert.match(candidate,/company-runtime-canonical-publication-target/);
});


test('validation target collision with canonical target is repaired before pre-F9 publish',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/const validationCollision=publishStage==='validation'/);
  assert.match(candidate,/ROBLOX_VALIDATION_TARGET_COLLISION_REPAIR=/);
  assert.match(candidate,/const validationTargetCollision=publishStage==='validation'/);
  assert.match(candidate,/ROBLOX_VALIDATION_TARGET_COLLIDES_WITH_CANONICAL:/);
  assert.match(candidate,/validationCollision!==true/);
});

test('validation and canonical targets are separate persisted fields',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/item\.robloxValidationTarget=\{/);
  assert.match(candidate,/item\.robloxPublicationTarget=\{\.\.\.existingTarget/);
  assert.match(candidate,/authority:'roblox-pre-f9-validation-target'/);
  assert.match(candidate,/authority:'roblox-canonical-publication-target'/);
});



test('publish-stage target provisioning separates private validation from canonical final target',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/name: Ensure game-specific private Roblox target for current publish stage/);
  assert.match(candidate,/PUBLISH_STAGE: \$\{\{ inputs\.publish_stage \|\| 'validation' \}\}/);
  assert.match(candidate,/\['validation','final'\]\.includes\(publishStage\)/);
  assert.match(candidate,/const current=publishStage==='final'\?\(item\.robloxPublicationTarget\|\|\{\}\):\(item\.robloxValidationTarget\|\|\{\}\)/);
  assert.match(candidate,/createRobloxDedicatedExperience/);
  assert.match(candidate,/configureRobloxExperience/);
  assert.match(candidate,/ensureRobloxExperiencePrivate/);
  assert.match(candidate,/const targetField=r\.publishStage==='final'\?'robloxPublicationTarget':'robloxValidationTarget'/);
  assert.match(candidate,/const authority=r\.publishStage==='final'\?'roblox-canonical-publication-target':'roblox-pre-f9-validation-target'/);
  assert.match(candidate,/bootstrapState:'CREATED_PRIVATE_UNPUBLISHED'/);
});

test('publish stage selects validation target before F9 and canonical target after F9',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/const publicationTarget=publishStage==='final'\?\(item\.robloxPublicationTarget\|\|\{\}\):\(item\.robloxValidationTarget\|\|\{\}\)/);
  assert.match(candidate,/const currentValidationCandidate=publishStage==='validation'/);
  assert.match(candidate,/const currentFinalPublish=publishStage==='final'/);
});


test('canonical final publish requires exact F9 and central exact verified server-deployment eligibility',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  const targetAt=candidate.indexOf('Resolve exact canonical release target');
  const publishAt=candidate.indexOf('Publish exact package to validation target or F9-verified canonical target');
  const block=candidate.slice(targetAt,publishAt);
  assert.match(block,/ROBLOX_FINAL_PUBLISH_EXACT_F9_IDENTITY_REQUIRED/);
  assert.match(block,/evaluateInternalRelease/);
  assert.match(block,/releaseReadiness\?\.ready!==true/);
  assert.match(block,/ROBLOX_SERVER_PUBLICATION=BLOCKED_EXACT_F9/);
  assert.match(block,/ROBLOX_CANONICAL_PRIVATE_SERVER_PUBLICATION_GATE=EXACT_F9_SERVER_DEPLOYMENT/);
  assert.match(block,/'SERVER_DEPLOYMENT'/);
  const privateAt=candidate.indexOf('Ensure Roblox universe is private before runtime candidate publish');
  const privateStep=candidate.slice(privateAt,candidate.indexOf('working-directory: main',privateAt));
  assert.match(privateStep,/steps\.target\.outputs\.publish_stage == 'validation'/);
});


test('internal Roblox modification loop uses isolated validation before F9 and canonical publish only after F9',()=>{
  const drift=fs.readFileSync('tools/company-roblox-source-drift-sync.mjs','utf8');
  const runtime=fs.readFileSync('.github/workflows/company-development-roblox-runtime.yml','utf8');
  const finalReview=fs.readFileSync('.github/workflows/company-development-roblox-final-review-revalidation.yml','utf8');
  assert.match(drift,/validateExistingRobloxSourceTree/);
  assert.match(runtime,/publish_stage=validation/);
  assert.match(runtime,/ROBLOX_PRE_F9_VALIDATION_TARGET=PRIVATE_DEDICATED/);
  assert.match(runtime,/ROBLOX_CANONICAL_GAME_TARGET_MUTATED=NO/);
  assert.match(finalReview,/publish_stage=final/);
  assert.match(finalReview,/ROBLOX_F9_VIBE_REFILL_DISPATCHED=/);
  assert.match(finalReview,/ROBLOX_NEXT_EVOLUTION_CYCLE_DEPENDS_ON_PUBLICATION_OUTCOME=YES/);
});

test('push-triggered candidate deployment selects any canonical pending Roblox candidate without legacy releaseStrategy',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(candidate,/String\(row\.productionClass\|\|''\)\.toUpperCase\(\)==='DEVELOPMENT_CONFIRMED'/);
  assert.match(candidate,/row\.robloxFoundationF0Passed===true/);
  assert.match(candidate,/row\.robloxBuildPreflightPassed===true/);
  assert.match(candidate,/row\.robloxBuildOrPackagePassed===true/);
  assert.doesNotMatch(candidate,/row\.releaseStrategy==='FAST_MVP'/);
  assert.match(candidate,/skip_reason','no-pending-runtime-candidate'|no-pending-runtime-candidate/);
});

test('dedicated target bootstrap and place publication never use an old account cookie',()=>{
  const candidate=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.doesNotMatch(candidate,/ROBLOX_ROBLOSECURITY:\s*\$\{\{ secrets\.ROBLOX_ROBLOSECURITY \}\}/);
  assert.doesNotMatch(candidate,/ROBLOX_SECURITY_COOKIE:\s*\$\{\{ secrets\.ROBLOX_SECURITY_COOKIE \}\}/);
  assert.match(candidate,/const cookie='';/);
  assert.match(candidate,/createRobloxDedicatedExperience\([\s\S]*cookie/);
  assert.match(candidate,/publishRobloxPlace\(\{plan,retryDelaysMs:\[\]\}\)/);
});

test('Forest publication, metadata and thumbnail use the deploy credential, not the legacy key',()=>{
 const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
 const target=workflow.slice(workflow.indexOf('      - name: Ensure game-specific private Roblox target'),workflow.indexOf('      - name: Persist dedicated private target reservation'));
 assert.match(target,/const apiKey=gameId==='fantasy-survival'/);
 assert.match(target,/process\.env\.ROBLOX_DEPLOY_API_KEY/);
 assert.match(target,/ROBLOX_REQUIRED_DEPLOY_CREDENTIAL_MISSING/);
 assert.match(target,/ROBLOX_OPEN_CLOUD_CREDENTIAL_ROUTE=/);
 const publish=workflow.slice(workflow.indexOf('      - name: Publish exact package to validation target'),workflow.indexOf('      - name:',workflow.indexOf('      - name: Publish exact package to validation target')+20));
 assert.ok(publish.includes("steps.target.outputs.game_id == 'fantasy-survival' && secrets.ROBLOX_DEPLOY_API_KEY"));
 assert.ok(workflow.includes("inputs.game_id == 'fantasy-survival' && secrets.ROBLOX_DEPLOY_API_KEY"));
 const thumbnails=workflow.slice(workflow.indexOf('      - name: Render upload and verify shared thumbnails'));
 assert.ok(thumbnails.includes('ROBLOX_DEPLOY_API_KEY: ${{ secrets.ROBLOX_DEPLOY_API_KEY }}'));
 assert.match(thumbnails,/if \[ "\$game_id" = 'fantasy-survival' \]/);
 assert.match(thumbnails,/ROBLOX_OPEN_CLOUD_API_KEY="\$scoped_key" node tools\/company-roblox-thumbnail-sync\.mjs/);
});

test('private runtime dedupe job itself never waits behind a same-game runner lock',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  const start=workflow.indexOf('  release-dedupe:');
  const end=workflow.indexOf('\n  release:',start);
  const block=workflow.slice(start,end);
  assert.match(block,/runs-on:\s*ubuntu-24\.04/);
  assert.doesNotMatch(block,/concurrency:/);
  assert.doesNotMatch(block,/runs-on:\s*ubuntu-latest/);
  assert.match(block,/ROBLOX_PRIVATE_RUNTIME_DEDUPE_WINNER=/);
});

test('private runtime guard uses standard control runner while publish remains on a full runner',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
  assert.match(workflow,/\n  release-dedupe:\n[\s\S]*?runs-on:\s*ubuntu-24\.04/);
  assert.match(workflow,/\n  release:\n[\s\S]*?runs-on:\s*ubuntu-latest/);
});


test('validation publish compares canonical Rojo inputs and never treats unbound cinematic art as source drift',()=>{
  const publish=workflow.slice(workflow.indexOf('      - name: Verify unchanged source and exact F0 candidate evidence'),workflow.indexOf('      - name: Resolve retained immutable internal-release package'));
  const execution=workflow.slice(workflow.indexOf('      - name: Publish exact package to validation target or F9-verified canonical target'),workflow.indexOf('      - name:',workflow.indexOf('      - name: Publish exact package to validation target or F9-verified canonical target')+20));
  assert.match(publish,/\$SOURCE_ROOT\/default\.project\.json/);
  assert.match(publish,/\$SOURCE_ROOT\/shared/);
  assert.match(publish,/\$SOURCE_ROOT\/server/);
  assert.match(publish,/\$SOURCE_ROOT\/client/);
  assert.doesNotMatch(publish,/git ls-tree -r [^\n]*-- "\$SOURCE_ROOT" \|/);
  assert.match(execution,/robloxBuildSourceChangedBetween\(/);
  assert.match(execution,/ROBLOX_PUBLISH_STALE_BUILD_INPUTS/);
  assert.match(execution,/PUBLISH_LATEST_MAIN_REVISION/);
  assert.match(execution,/assertRobloxLatestPublishCandidate\(/);
  assert.doesNotMatch(execution,/git ls-tree -r [^\n]*-- "\$SOURCE_ROOT" \|/);
});

test('pre-F9 validation publish requires exact F0 but never current F9',()=>{
  const sourceRevision='a'.repeat(40),artifactIdentity='sha256:build';
  const item={
    robloxSourceCommit:sourceRevision,
    robloxBuildSourceRevision:sourceRevision,
    robloxBuildArtifactIdentity:artifactIdentity,
    robloxBuildOrPackagePassed:true,
    robloxBuildPreflightPassed:true,
    robloxFoundationF0Passed:true,
    robloxFoundationF0Evidence:{
      sourcePreflightPassed:true,
      f0SourceIntegrityPassed:true,
      sourceRevision,
      artifactIdentity
    },
    robloxFinalReviewPassed:false,
    robloxF9ReleaseRegressionPassed:false
  };
  const candidate={item,sourceRevision,artifactIdentity,sourceTree:'tree',latestSourceTree:'tree',publishStage:'validation'};
  assert.equal(assertRobloxLatestPublishCandidate(candidate),true);
  assert.equal(assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxQualityBuildUpRequired:true,robloxQualityBuildUpSourceRevision:'c'.repeat(40)}}),true);
  // [Studio 실기 실패 이력] 오래된 버전의 실제 실패는 유지하되 새 검증용 게시를 막지 않는다.
  // 같은 버전이나 원본 버전이 불명확한 실패, 그리고 최종 F9 문턱은 계속 차단한다.
  const staleStudio={...item,robloxStudioLocalPlayRepairRequired:true,
    robloxStudioRuntimeSession:{sourceRevision:'c'.repeat(40),status:'COMPLETED_PRODUCT_FAILURE',resultPass:false}};
  assert.equal(assertRobloxLatestPublishCandidate({...candidate,item:staleStudio}),true);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...staleStudio,
    robloxStudioRuntimeSession:{sourceRevision,status:'COMPLETED_PRODUCT_FAILURE',resultPass:false}}}),
    /ROBLOX_PUBLISH_CURRENT_QUALITY_REPAIR_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxStudioLocalPlayRepairRequired:true}}),
    /ROBLOX_PUBLISH_CURRENT_QUALITY_REPAIR_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...staleStudio,robloxFoundationF0Passed:false}}),
    /ROBLOX_PUBLISH_CURRENT_F0_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:staleStudio,publishStage:'final'}),
    /ROBLOX_PUBLISH_CURRENT_F9_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxQualityBuildUpRequired:true,robloxQualityBuildUpSourceRevision:sourceRevision}}),/ROBLOX_PUBLISH_CURRENT_QUALITY_REPAIR_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxQualityBuildUpRequired:true}}),/ROBLOX_PUBLISH_CURRENT_QUALITY_REPAIR_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxFoundationF0Passed:false}}),/ROBLOX_PUBLISH_CURRENT_F0_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,publishStage:'final'}),/ROBLOX_PUBLISH_CURRENT_F9_REQUIRED/);
  assert.match(workflow,/PUBLISH_STAGE: \$\{\{ inputs\.publish_stage \|\| 'validation' \}\}/);
  assert.match(workflow,/publishStage:process\.env\.PUBLISH_STAGE/);
  assert.match(workflow,/ROBLOX_PUBLISH_LATEST_SOURCE_GATE=PASS:/);
});

test('final publication retains exact F9 cycle while next BUILD_UP advances and rejects revoked or mixed evidence',()=>{
  const sourceRevision='a'.repeat(40),artifactIdentity='sha256:'+ 'b'.repeat(64),publishCycleId=sourceRevision+':'+artifactIdentity;
  const entry={
    gameId:'horror-escape-room',cycleId:publishCycleId,sourceRevision,artifactIdentity,artifactRunId:21,
    validationUniverseId:'101',validationPlaceId:'202',validationVersionNumber:7,
    status:'PENDING',enqueuedAt:'2026-10-05T00:00:00Z',authority:'roblox-f9-immutable-canonical-publish-queue',
    finalReviewPassed:true,f9ReleaseRegressionPassed:true,
    f9Evidence:{sourceRevision,artifactIdentity},
    f0Evidence:{sourceRevision,artifactIdentity,artifactRunId:21,sourcePreflightPassed:true,f0SourceIntegrityPassed:true},
    releaseSnapshot:{robloxRuntimeCandidateEvidence:{sourceRevision,artifactIdentity,published:true,universeId:'101',placeId:'202',versionNumber:7}}
  };
  const item={gameId:entry.gameId,robloxSourceCommit:'c'.repeat(40),robloxBuildArtifactIdentity:'sha256:'+ 'd'.repeat(64),
    robloxQualityBuildUpRequired:true,robloxFinalReviewPassed:false,robloxFoundationF0Passed:false,robloxCanonicalPublishQueue:[entry]};
  const candidate={item,sourceRevision,artifactIdentity,sourceTree:'verified-old-tree',latestSourceTree:'next-tree',publishCycleId,publishStage:'final'};
  assert.equal(assertRobloxLatestPublishCandidate(candidate),true);
  const local=structuredClone(entry);
  local.validationUniverseId='';local.validationPlaceId='';local.validationVersionNumber=21;
  local.f9Evidence.candidateVersionNumber=21;
  local.releaseSnapshot.robloxRuntimeCandidateEvidence={sourceRevision,artifactIdentity,published:false,releaseClaim:false,authority:'roblox-local-f0-pre-f9-artifact',artifactRunId:21,universeId:'',placeId:'',versionNumber:21};
  assert.equal(assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxCanonicalPublishQueue:[local]}}),true);
  const staleLocal=structuredClone(local);staleLocal.releaseSnapshot.robloxRuntimeCandidateEvidence.artifactRunId=99;
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxCanonicalPublishQueue:[staleLocal]}}),/EXACT_CYCLE_EVIDENCE_REQUIRED/);
  for(const change of [
    {sourceRevision:'e'.repeat(40)}, {artifactIdentity:'sha256:'+ 'f'.repeat(64)},
    {finalReviewPassed:false}, {f9ReleaseRegressionPassed:false}, {status:'REVOKED'},
    {artifactRunId:99}, {validationVersionNumber:8}, {f9Evidence:{sourceRevision:'old',artifactIdentity}},
    {releaseSnapshot:{robloxRuntimeCandidateEvidence:{}}}
  ]) assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxCanonicalPublishQueue:[{...entry,...change}]}}),/ROBLOX_PUBLISH_/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,publishCycleId:'unknown'}),/CURRENT_F9_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxSourceCommit:sourceRevision,robloxBuildArtifactIdentity:artifactIdentity}}),/CURRENT_QUALITY_REPAIR_REQUIRED/);
  assert.throws(()=>assertRobloxLatestPublishCandidate({...candidate,item:{...item,robloxCanonicalPublishQueue:[entry,{...entry,cycleId:'newer',status:'PUBLISHED',enqueuedAt:'2026-10-05T01:00:00Z'}]}}),/NEWER_CYCLE_ALREADY_PUBLISHED/);
  const upload=workflow.slice(workflow.indexOf('      - name: Publish exact package'),workflow.indexOf('      - name:',workflow.indexOf('      - name: Publish exact package')+15));
  assert.ok(upload.indexOf('while true; do')<upload.indexOf('git fetch --no-tags --depth=1 origin main'));
  assert.ok(upload.indexOf('assertRobloxLatestPublishCandidate({')<upload.indexOf('await publishRobloxPlace('));
  assert.match(upload,/publishCycleId:process.env.PUBLISH_CYCLE_ID/);
});

test('F9 dispatch retries exact queued cycles independently of the next current BUILD_UP',()=>{
  const finalReview=fs.readFileSync('.github/workflows/company-development-roblox-final-review-revalidation.yml','utf8');
  const dispatch=finalReview.slice(finalReview.indexOf('      - name: Dispatch exact F9-verified artifact'),finalReview.indexOf('      - name: Immediately continue each successfully persisted Roblox F9 game'));
  assert.match(dispatch,/row\.f9Evidence\?\.sourceRevision!==row\.sourceRevision/);
  assert.match(dispatch,/currentCycle&&\(item\.robloxQualityBuildUpRequired===true/);
  assert.doesNotMatch(dispatch,/if\(item\.robloxFinalReviewPassed!==true\|\|item\.robloxF9ReleaseRegressionPassed!==true\)continue/);
});


test('F0 checkpoint becomes dispatchable only after preflight and artifact upload',()=>{
  const runtime=fs.readFileSync('.github/workflows/company-development-roblox-runtime.yml','utf8');
  const review=runtime.indexOf('      - name: Enforce fused package preflight and F0 result before checkpoint publication');
  const upload=runtime.indexOf('      - name: Upload immutable Roblox package checkpoint');
  const persist=runtime.indexOf('      - name: Persist successful F0 checkpoint immediately per game');
  const dispatch=runtime.indexOf('ROBLOX_F0_PER_GAME_PRIVATE_VALIDATION_DISPATCH=YES:');
  assert.ok(review>0&&review<upload&&upload<persist&&persist<dispatch);
  assert.match(runtime.slice(persist,persist+550),/steps\.checkpoint\.outcome == 'success'/);
});

test('final publication dedupe keeps distinct immutable cycles independent',()=>{
  const header=workflow.slice(0,workflow.indexOf('\njobs:\n'));
  assert.match(header,/format\(' · \{0\}', inputs\.publish_cycle_id\)/);
  assert.match(header,/format\('roblox-publish-exact-\{0\}-\{1\}-\{2\}-\{3\}', inputs\.game_id, inputs\.publish_stage, github\.sha, inputs\.publish_cycle_id\)/);
  const guard=workflow.slice(workflow.indexOf('  release-dedupe:'),workflow.indexOf('\n  release:'));
  assert.match(guard,/PUBLISH_CYCLE_ID: \$\{\{ inputs\.publish_cycle_id/);
  assert.match(guard,/stage==='final'\?' · '\+cycle:''/);
  assert.match(guard,/String\(r\.display_title\|\|''\)===title/);
});


test('Roblox F9 canonical deploy, post-publish QA, and next F0 run in this exact order',()=>{
 const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
 const final=fs.readFileSync('.github/workflows/company-development-roblox-final-review-revalidation.yml','utf8');
 const sync=fs.readFileSync('.github/workflows/company-roblox-source-drift-sync.yml','utf8');
 const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
 assert.match(final,/Immediately continue each successfully persisted Roblox F9 game\n        if: false/);
 assert.match(workflow,/name: Verify canonical Place after publish then restart Roblox F0/);
 assert.match(workflow,/needs: release/);
 assert.match(workflow,/cycle.status!=='PUBLISHED'/);
 assert.match(workflow,/probeRobloxOpenCloudEngine/);
 assert.match(workflow,/proof.exactPlace===true/);
 assert.match(workflow,/proof.exactVersion===true/);
 assert.match(workflow,/roblox-post-publish-qa\.json/);
 assert.match(workflow,/entry.postPublishQaPassed=result.pass|cycle.postPublishQaPassed=result.pass/);
 assert.match(workflow,/steps.verify.outputs.pass == 'true'/);
 assert.match(workflow,/gh workflow run company-roblox-source-drift-sync\.yml[^\n]*restart_from_f0=true/);
 assert.match(sync,/FORCE_F0_RESTART/);
 const p=policy.roblox.deploymentControl.verifiedCyclePublication;
 assert.equal(p.postPublishQaRequiredForNextF0,true);
 assert.equal(p.nextCycleMayStartOnlyAfterCanonicalPublishSuccess,true);
 assert.equal(p.perpetualRepeat,true);
 assert.equal(policy.fixedAutonomousDevelopmentOperatingContract.ownerRequestedVibeOneShotPatch.robloxExecution.postPublishQaBeforeNextF0,true);
});

test('next F0 is issued only when published Place version matches the exact current Roblox source',()=>{
 const workflow=fs.readFileSync('.github/workflows/company-development-roblox-release-promotion.yml','utf8');
 assert.match(workflow,/const stillCurrent=item\.robloxSourceCommit===cycle\.sourceRevision&&item\.robloxBuildArtifactIdentity===cycle\.artifactIdentity/);
 assert.match(workflow,/pass&&stillCurrent\?'true':'false'/);
 assert.match(workflow,/steps\.verify\.outputs\.pass == 'true'/);
 assert.match(workflow,/source-drift-sync\.yml.*restart_from_f0=true/);
 const start=workflow.indexOf('      - name: Persist exact post-publish QA for this publication cycle');
 const next=workflow.indexOf('      - name: Restart this game\'s F0 from exact current main after verified publication');
 assert.ok(start>=0&&next>start);
 assert.match(workflow,/entry|cycle/);
});

test('CC0 registered models receive per-target Universe grants only after exact F9 candidate gate',()=>{
 const publish=workflow.slice(workflow.indexOf('      - name: Publish exact package'),
  workflow.indexOf('      - name: Persist publication retry requirement'));
 assert.match(publish,/import crypto from 'node:crypto';[\s\S]*const sha256=bytes=>crypto\.createHash\('sha256'\)/,
  'exact-model hash validation must import Node crypto in the ESM publish step');
 assert.ok(publish.includes('assertRobloxLatestPublishCandidate({'));
 const identity=publish.indexOf('assertRobloxLatestPublishCandidate({');
 const registry=publish.indexOf("revision+':assets/roblox/common-registered-external-assets-v1.json'");
 const blob=publish.indexOf("git('rev-parse',revision+':'+row.originalPath)");
 const patch=publish.indexOf("'https://apis.roblox.com/asset-permissions-api/v1/assets/permissions'");
 const actualPublish=publish.indexOf('const result=await publishRobloxPlace(');
 assert.ok(identity>=0&&registry>identity&&blob>registry&&patch>blob&&actualPublish>patch,
  'register, hash verification, Universe permission and exact publish must be ordered');
 assert.match(publish,/sourceRoot=String\(process\.env\.SOURCE_ROOT\|\|''\)/);
 assert.match(publish,/revision=String\(process\.env\.SOURCE_REVISION\|\|''\)/);
 assert.match(publish,/git\('show',revision\+':assets\/roblox\/common-registered-external-assets-v1\.json'\)/);
 assert.match(publish,/sourceVerification!=='git-blob-sha'/);
 assert.match(publish,/row\.gitBlobSha\.toLowerCase\(\)/);
 assert.match(publish,/sourceRoot\+'\/'/);
 assert.match(publish,/subjectType:'Universe',subjectId:String\(process\.env\.ROBLOX_UNIVERSE_ID\)/);
 assert.match(publish,/action:'Use',requests:assetIds\.map/);
 assert.match(publish,/const complete=\(result,answer\)=>\{/);
 assert.match(publish,/answer\.successAssetIds\.map\(String\)/);
 assert.match(publish,/assetIds\.every\(assetId=>granted\.has\(String\(assetId\)\)\)/);
 assert.match(publish,/ROBLOX_CC0_UNIVERSE_GRANT_INCOMPLETE_HTTP_/);
 assert.match(publish,/ROBLOX_CC0_GRANT_OPEN_CLOUD_API_KEY_REQUIRED/);
 assert.doesNotMatch(publish,/OWNER_COOKIE_CSRF/);
 assert.match(publish,/ROBLOX_CC0_UNIVERSE_GRANT_AUTHORITY=/);
 assert.ok(publish.indexOf('if(!complete(grant,answer))')<actualPublish,
   'all per-asset grants must be confirmed before the source-locked Roblox upload');
 assert.match(publish,/ROBLOX_CC0_UNIVERSE_GRANT_DENIAL_CODE=/);
 assert.match(publish,/ROBLOX_CC0_GRANT_RIGHTS_REQUIRED=ASSET_PERMISSIONS_WRITE_AND_ASSET_SUBJECT_ACCESS/);
 const repair=workflow.slice(workflow.indexOf('      - name: Persist publication retry requirement'),
   workflow.indexOf('      - name: Persist proven internal release state only'));
 assert.match(repair,/ROBLOX_CC0_UNIVERSE_GRANT_INCOMPLETE_HTTP_403/);
 assert.match(repair,/ROBLOX_RELEASE_AUTOMATIC_REDISPATCH=DEFERRED_PERMISSION_REPAIR:/);
 assert.match(repair,/OWNER_ASSET_GRANT_OR_API_KEY_SCOPE/);
 assert.match(repair,/ROBLOX_PUBLICATION_RETRY_BLOCKS_NEXT_EVOLUTION=NO/);
 assert.doesNotMatch(publish,/\bautoActivate\b|\bactivateUniverse\b/,
  'automatically regranting an actor must not increase public exposure');
 const restart=workflow.indexOf("      - name: Restart this game's F0 from exact current main");
 assert.ok(restart>actualPublish,'subsequent F0 must remain behind exact post-publish QA');
});


test('429 scheduler executes exact private candidate predicate without admitting public or stale releases',()=>{
 const start=workflow.indexOf('const eligible=(queue.items||[]).filter(item=>{');
 const end=workflow.indexOf('}).sort((a,b)=>{',start);
 assert.ok(start>=0&&end>start,'429 retry predicate must be executable');
 const predicate=workflow.slice(start,end+2)+';';
 const select=new Function('queue','allowed',predicate+'return eligible.map(item=>item.gameId);');
 const source='1'.repeat(40),artifact='sha256:'+'2'.repeat(64);
 const make=(overrides={})=>({
   gameId:'horror-escape-room',
   currentStep:'TARGET_PLATFORM_RUNTIME_FOUNDATION',
   robloxFoundationF0Passed:true,robloxRuntimeFoundationPassed:false,
   robloxSourceCommit:source,robloxBuildArtifactIdentity:artifact,
   robloxRuntimeCandidateEvidence:{
     gameId:'horror-escape-room',published:true,dedicated:true,
     authority:'roblox-open-cloud-dedicated-private-runtime-candidate',
     exposure:'PRIVATE_OR_RESTRICTED_RUNTIME_CANDIDATE',
     visibilityIntent:'PRIVATE_OR_RESTRICTED_TEST_EXPERIENCE',
     versionNumber:139
   },
   robloxRuntimeFoundationEvidence:{
     authority:'roblox-open-cloud-engine-probe-failure',
     httpStatus:429,sourceRevision:source,artifactIdentity:artifact,
     candidateVersionNumber:139,retryNotBefore:'2020-01-01T00:00:00Z'
   },
   ...overrides
 });
 const accepted=make();
 const publicAttempt=make({robloxRuntimeCandidateEvidence:{
   ...accepted.robloxRuntimeCandidateEvidence,
   exposure:'PUBLIC',visibilityIntent:'PUBLIC_DISCOVERY'
 }});
 const wrongArtifact=make({robloxRuntimeFoundationEvidence:{
   ...accepted.robloxRuntimeFoundationEvidence,
   artifactIdentity:'sha256:'+'0'.repeat(64)
 }});
 const notYetDue=make({robloxRuntimeFoundationEvidence:{
   ...accepted.robloxRuntimeFoundationEvidence,
   retryNotBefore:'2099-01-01T00:00:00Z'
 }});
 const allowed=new Set(['horror-escape-room']);
 assert.deepEqual(select({items:[accepted]},allowed),['horror-escape-room']);
 assert.deepEqual(select({items:[publicAttempt,wrongArtifact,notYetDue]},allowed),[]);
 const traditionalValidation=make({robloxRuntimeCandidateEvidence:{
   ...accepted.robloxRuntimeCandidateEvidence,validationOnly:true,dedicated:false,
   authority:'roblox-open-cloud-validation'
 }});
 assert.deepEqual(select({items:[traditionalValidation]},allowed),['horror-escape-room']);
});


test('429 retry quota gate waits for Cloud QA to be scheduled, but ignores Studio-only backlog',()=>{
 const start=workflow.indexOf("const cloudJob='existing game tester and QA validate exact Roblox runtime candidate'");
 const end=workflow.indexOf("if(cloudBusy)fs.appendFileSync",start);
 assert.ok(start>0&&end>start,'cloud quota decision must be extracted from retry job');
 const code=workflow.slice(start,end);
 const isBusy=new Function('jobs',
   "const active=new Set(['queued','pending','in_progress','requested','waiting']);\n"+
   code+"\nreturn cloudBusy;");
 const cloudName='existing game tester and QA validate exact Roblox runtime candidate';
 const studioName='Official Studio MCP actual play horror-escape-room';
 assert.equal(isBusy([]),true,'unknown jobs must not reserve another Cloud task');
 assert.equal(isBusy([{name:'plan exact local Studio MCP playtests',status:'in_progress'}]),true,
   'planner-only response could still create Cloud QA and must fail closed');
 assert.equal(isBusy([{name:cloudName,status:'queued'}]),true);
 assert.equal(isBusy([{name:cloudName,status:'in_progress'}]),true);
 assert.equal(isBusy([{name:cloudName,status:'completed',conclusion:'success'},
   {name:studioName,status:'pending'}]),false,'Studio waiting must not starve due Cloud retry');
 assert.equal(isBusy([{name:cloudName,status:'completed',conclusion:'cancelled'},
   {name:studioName,status:'queued'}]),false);
});

test('approved Roblox games including exact fantasy candidate auto-retry only due private 429 QA without republishing',()=>{
 const head=workflow.slice(0,workflow.indexOf('\n'+'jobs:\n'));
 assert.ok(head.includes("cron: '17 2 * * *'"));
 assert.ok(head.includes("cron: '*/10 * * * *'"));
 const start=workflow.indexOf('  roblox-capacity-retry:');
 const end=workflow.indexOf('\n  release-dedupe:',start);
 assert.ok(start>0&&end>start,'reuse existing canonical workflow without duplicate pipeline');
 const retry=workflow.slice(start,end);
 assert.ok(retry.includes('runs-on: ubuntu-slim'));
 assert.ok(retry.includes("github.event.schedule == '*/10 * * * *'"));
 assert.ok(retry.includes("new Set(['cozy-island','baeksu-war','daechung-rpg','fantasy-survival'])"));
 assert.ok(retry.includes('[[ "$GAME_ID" =~ ^(cozy-island|baeksu-war|daechung-rpg|fantasy-survival)$ ]]'));
 assert.ok(retry.includes('Number(failure.candidateVersionNumber)===Number(candidate.versionNumber)'));
 assert.ok(retry.includes("item.robloxFoundationF0Passed===true"));
 assert.ok(retry.includes("candidate.published===true&&(candidate.validationOnly===true||("));
 assert.ok(retry.includes("candidate.dedicated===true"));
 assert.ok(retry.includes("candidate.authority==='roblox-open-cloud-dedicated-private-runtime-candidate'"));
 assert.ok(retry.includes("candidate.exposure==='PRIVATE_OR_RESTRICTED_RUNTIME_CANDIDATE'"));
 assert.ok(retry.includes("candidate.visibilityIntent==='PRIVATE_OR_RESTRICTED_TEST_EXPERIENCE'"));
 assert.doesNotMatch(retry,/candidate\.published===true&&candidate\.validationOnly===true/);
 assert.ok(retry.includes("failure.authority==='roblox-open-cloud-engine-probe-failure'"));
 assert.ok(retry.includes("Number(failure.httpStatus)===429"));
 assert.ok(retry.includes("failure.sourceRevision===item.robloxSourceCommit"));
 assert.ok(retry.includes("failure.artifactIdentity===item.robloxBuildArtifactIdentity"));
 assert.ok(retry.includes("Number(failure.candidateVersionNumber)===Number(candidate.versionNumber)"));
 assert.ok(retry.includes("dueAt<=Date.now()"));
 assert.ok(retry.includes("startsWith('Roblox runtime foundation QA · ')"));
 assert.match(retry,/actions\/runs\/\$run_id\/jobs\?per_page=100/);
 assert.match(retry,/const cloudJob='existing game tester and QA validate exact Roblox runtime candidate'/);
 assert.match(retry,/const cloudBusy=cloudJobs\.length===0\|\|cloudJobs\.some/);
 assert.match(retry,/const busy=activeCloudRuns\.length>0/);
 assert.match(retry,/ROBLOX_OPEN_CLOUD_429_RETRY_STUDIO_ONLY_RUNS_IGNORED=YES/);
 assert.doesNotMatch(retry,/const busy=\(runs\.workflow_runs\|\|\[\]\)\.some/);
 assert.ok(retry.includes("const gameId=!busy&&eligible.length?eligible[0].gameId:''"));
 assert.ok(retry.includes("at-bt||a.gameId.localeCompare(b.gameId)"));
 assert.ok(retry.includes("gh workflow run company-development-roblox-post-runtime-qa.yml"));
 assert.ok(retry.includes('-f game_id="$GAME_ID" -f retry_open_cloud_only=true'));
 assert.doesNotMatch(retry,/gh workflow run (?:company-development-roblox-runtime|company-development-roblox-release-promotion)\.yml/);
 assert.doesNotMatch(retry,/publishRobloxPlace|ROBLOX_PUBLISHED_VERSION_NUMBER|autoActivate/);
 const thumbnail=workflow.slice(workflow.indexOf('  thumbnail-sync:'));
 assert.ok(thumbnail.includes("github.event.schedule == '17 2 * * *'"));
});

// 기존 등록 장부를 현재 게임의 정확한 소스와 대상에 결합한다. 실물 업로드는 하지 않는다.
test('per-game registered model grants require exact source and canonical Universe',()=>{
 const start=workflow.indexOf('          const gameRegistryPath=');
 const end=workflow.indexOf('          const selectedIds=',start);
 assert.ok(start>=0&&end>start);
 const code=workflow.slice(start,end)+'\nselected;';
 const sourceRoot='roblox-games/test-game',revision='a'.repeat(40),file=sourceRoot+'/assets/prop.glb';
 const data=Buffer.from('verified bytes'),sha=crypto.createHash('sha256').update(data).digest('hex');
 const row={assetType:'Model',license:'CC0-1.0',usePermissionGranted:true,assetId:'1234567',source:file,sourceSha256:sha};
 const target={gameId:'test-game',universeId:'101',placeId:'202'};
 const ledger={schema:1,universeId:'101',assets:{prop:row}};
 const run=({registry=ledger,gameTarget=target,body=data,gameCode='local model=1234567',universe='101',paths=[sourceRoot+'/assets-registered.json',file]}={})=>runInNewContext(code,{
  sourceRoot,revision,gameTreePaths:paths,gameCode,selected:[],crypto,console:{log(){}},
  process:{env:{GAME_ID:'test-game',ROBLOX_UNIVERSE_ID:universe,ROBLOX_PLACE_ID:'202'}},
  git:(verb,arg)=>JSON.stringify(arg.endsWith('assets-registered.json')?registry:gameTarget),execFileSync:()=>body
 });
 assert.deepEqual(Array.from(run()),[1234567]);
 assert.deepEqual(Array.from(run({gameCode:'local model=999'})),[]);
 assert.deepEqual(Array.from(run({paths:[]})),[]);
 assert.deepEqual(Array.from(run({registry:{...ledger,assets:{prop:{...row,sourceSha256:null}}}})),[]);
 assert.throws(()=>run({universe:'999'}),/ROBLOX_GAME_ASSET_REGISTRY_TARGET_MISMATCH/);
 assert.throws(()=>run({body:Buffer.from('changed')}),/ROBLOX_GAME_ASSET_REGISTRY_SOURCE_HASH_MISMATCH/);
 assert.throws(()=>run({registry:{...ledger,assets:{prop:{...row,source:'roblox-games/other/assets/prop.glb'}}}}),/ROBLOX_GAME_ASSET_REGISTRY_SOURCE_INVALID/);
 assert.match(workflow,/for\(let offset=0;offset<selectedIds.length;offset\+=50\)/);
});
