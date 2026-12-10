import fs from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import {runInNewContext} from 'node:vm';
import {createHash} from 'node:crypto';

const workflow=fs.readFileSync('.github/workflows/company-development-roblox-post-runtime-qa.yml','utf8');

test('official Studio MCP reclaims only old isolated QA sessions and refuses low disk capacity',()=>{
  const start=workflow.indexOf('\n  studio-mcp-auto-play:');
  const after=workflow.indexOf('\n      - name: Checkout central policy and helper',start);
  const block=workflow.slice(start,after);
  assert.ok(start>0&&after>start);
  assert.match(block,/roblox-studio-shared-host/);
  assert.match(block,/\$oldSessions = Join-Path \$env:RUNNER_TEMP 'studio-qa'/);
  assert.match(block,/\$previous\.Name -notmatch/);
  assert.match(block,/Remove-Item -LiteralPath \$previous\.FullName -Recurse -Force/);
  assert.match(block,/ROBLOX_STUDIO_MCP_OLD_TEMP_CLEARED/);
  assert.match(block,/ROBLOX_STUDIO_MCP_RUNNER_DISK_FREE_GIB/);
  assert.match(block,/\$volume\.AvailableFreeSpace -lt 8GB/);
  assert.match(block,/ROBLOX_STUDIO_MCP_DISK_SPACE_REQUIRED/);
  assert.ok(block.indexOf('ROBLOX_STUDIO_MCP_RUNNER_DISK_FREE_GIB')<block.indexOf('$sessionId = '));
  assert.doesNotMatch(block,/Remove-Item.*\\Roblox\\Versions|Remove-Item.*E:\\jaewoon-games|Stop-Process/);
});

test('all-game multiplayer policy overrides legacy SINGLE design before static source validation',()=>{
  assert.match(workflow,/multiplayerPolicy\.required===true&&multiplayerPolicy\.scope==='ALL_ACTIVE_AND_NEW_GAMES'/);
  assert.match(workflow,/return\{known:true,required:true,mode:'POLICY_REQUIRED_STATIC_CODE'\}/);
  assert.match(workflow,/const staticMultiplayerCodePass=multiplayer\.required===true&&multiplayerSourceContract\.passed===true/);
});

test('private-published exact unfinished QA consumes observations despite internal-release-ready state',()=>{
  const marker="const candidate=candidateForItem(item);\n            if(isSharedCandidate(candidate)";
  const at=workflow.indexOf(marker);
  assert.ok(at>0);
  const start=workflow.lastIndexOf('const candidates=(q.items||[]).filter(item=>{',at);
  const end=workflow.indexOf('const f9Ids=[];',at);
  const selector=workflow.slice(start,end)+'\n candidates.map(item=>item.gameId)';
  const source='b'.repeat(40),artifact='sha256:'+ 'e'.repeat(64);
  const item={gameId:'daechung-rpg',productionClass:'DEVELOPMENT_CONFIRMED',robloxSourceCommit:source,robloxBuildSourceRevision:source,robloxBuildArtifactIdentity:artifact,
    robloxBuildOrPackagePassed:true,robloxBuildPreflightPassed:true,robloxFoundationF0Passed:true,robloxFoundationF0Evidence:{pass:true,sourceRevision:source,artifactIdentity:artifact},
    robloxInternalReleaseReady:true,robloxFailureStage:'INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG',robloxRuntimeCandidateEvidence:{published:true,sourceRevision:source,artifactIdentity:artifact,versionNumber:38,universeId:'123',placeId:'456'}};
  const select=(rows,requested='daechung-rpg')=>Array.from(runInNewContext(selector,{q:{items:rows},requested,transientRetryIds:new Set(),candidateForItem:i=>i.robloxRuntimeCandidateEvidence||{},isSharedCandidate:()=>false,console:{log(){}}}));
  assert.deepEqual(select([item]),['daechung-rpg']);
  const cases=[
    {robloxFoundationF0Evidence:{...item.robloxFoundationF0Evidence,pass:false}},
    {robloxFoundationF0Evidence:{...item.robloxFoundationF0Evidence,sourceRevision:'c'.repeat(40)}},
    {robloxRuntimeCandidateEvidence:{...item.robloxRuntimeCandidateEvidence,artifactIdentity:'sha256:'+ 'd'.repeat(64)}},
    {robloxRuntimeCandidateEvidence:{...item.robloxRuntimeCandidateEvidence,published:false}},
    {robloxBuildPreflightPassed:false},{robloxBuildSourceRevision:'c'.repeat(40)},
    {robloxPublicRelease:true},{productionClass:'DESIGN_ONLY'},
    {robloxQualityBuildUpRequired:true,robloxQualityBuildUpSourceRevision:source},
    {robloxRuntimeFoundationPassed:true,robloxRuntimePassed:true,robloxIndependentQaPassed:true,robloxRegressionPassed:true}
  ];
  for(const change of cases)assert.deepEqual(select([{...item,...change}]),[],JSON.stringify(change));
  const other={...item,gameId:'other'};
  assert.deepEqual(select([other,item]),['daechung-rpg']);
  assert.deepEqual(select([other,item],''),['other','daechung-rpg']);
});

test('Roblox runtime foundation lane remains Open Cloud only while post-release actual play is a separate Studio MCP lane',()=>{
  const foundation=workflow.split('\n  studio-local-plan:')[0];
  const runtimeFoundation=foundation.slice(foundation.indexOf('\n  runtime-foundation-qa:'),foundation.length);
  assert.match(foundation,/name: Company DEVELOPMENT_CONFIRMED Roblox Runtime Foundation QA/);
  assert.match(foundation,/\n  dedupe:[\s\S]*?runs-on: ubuntu-slim/);
  assert.match(runtimeFoundation,/runs-on: ubuntu-24\.04/);
  assert.doesNotMatch(runtimeFoundation,/runs-on: ubuntu-slim/);
  assert.doesNotMatch(runtimeFoundation,/runs-on: ubuntu-latest/);
  assert.match(runtimeFoundation,/ROBLOX_OPEN_CLOUD_API_KEY/);
  assert.match(foundation,/fetchRobloxRuntimeFoundationEvidence/);
  assert.match(foundation,/validateRobloxRuntimeFoundationEvidence/);
  assert.match(foundation,/native-foundation-sentinel-v1|company-development-roblox-runtime-foundation\.mjs/);
  assert.doesNotMatch(foundation,/roblox-studio-authenticated/);
  assert.doesNotMatch(foundation,/RobloxStudioBeta\.exe/);
  assert.doesNotMatch(foundation,/ExecuteMultiplayerTestAsync/);
  assert.match(workflow,/studio-mcp-auto-play:/);
  assert.match(workflow,/Roblox\\mcp\.bat/);
  assert.doesNotMatch(workflow,/RobloxPlayerBeta|roblox:\/\//i);
  assert.doesNotMatch(workflow,/vibe2-roblox-studio-cli-runner|--task\s+RunScript|--runScriptFile/);
});

test('final Roblox F9 rejects missing official Studio MCP actual play evidence for the exact candidate',()=>{
  const finalWorkflow=fs.readFileSync('.github/workflows/company-development-roblox-final-review-revalidation.yml','utf8');
  assert.match(finalWorkflow,/const mandatoryStudioMcpActualPlay=/);
  assert.match(finalWorkflow,/studioPlay\.pass===true/);
  assert.match(finalWorkflow,/studioPlay\.actualPlay===true/);
  assert.match(finalWorkflow,/studioPlay\.runtimeVerified===true/);
  assert.match(finalWorkflow,/studioPlay\.officialStudioMcp===true/);
  assert.match(finalWorkflow,/studioPlay\.sourceRevision===sourceRevision/);
  assert.match(finalWorkflow,/studioPlay\.artifactIdentity===artifactIdentity/);
  assert.match(finalWorkflow,/Number\(studioPlay\.versionNumber\)===Number\(candidate\.versionNumber\)/);
  assert.match(finalWorkflow,/&&mandatoryStudioMcpActualPlay===true/);
  assert.match(finalWorkflow,/ROBLOX_F9_OFFICIAL_STUDIO_MCP_ACTUAL_PLAY_REQUIRED/);
  assert.match(finalWorkflow,/item\.robloxCanonicalPublishPending=false/);
});
test('runtime QA rescans when the private candidate producer workflow changes',()=>{
  assert.match(workflow,/\.github\/workflows\/company-development-roblox-release-promotion\.yml/);
});

test('Studio asset binding promotion waits for exact accepted Roblox runtime',()=>{
  assert.match(workflow,/const studioAssetBindingRequired=\(item\.robloxStudioAssetBindingApplied===true\|\|item\.robloxStudioAssetBinding\?\.required===true\)/);
  assert.match(workflow,/&&runtimeAcceptanceForRelease/);
  assert.match(workflow,/result\.f5InputCameraUiPassed===true/);
  assert.match(workflow,/result\.f8GameplaySystemsPassed===true/);
  assert.match(workflow,/ROBLOX_STUDIO_ASSET_RUNTIME_BINDING_PASS/);
  assert.match(workflow,/sourceRevision/);
  assert.match(workflow,/artifactIdentity/);
  assert.match(workflow,/candidateVersionNumber:Number\(candidate\.versionNumber\)/);
  assert.match(workflow,/actualPlatformRuntime:true/);
  assert.match(workflow,/studioAssetRuntimeBindingPassed/);
});

test('verified company asset promotion requires exact Studio runtime performance QA and reviewed PR',()=>{
  assert.match(workflow,/\n  verified-asset-promotion:/);
  assert.match(workflow,/needs: \[studio-mcp-auto-play\]/);
  assert.match(workflow,/inputs\.candidate_context == ''/);
  assert.match(workflow,/promoteVerifiedCompanyAssetsFromRuntimeEvidence/);
  assert.match(workflow,/plan\.status!=='PENDING_EXACT_NATIVE_RUNTIME'/);
  assert.match(workflow,/plan\.promotedMainSha!==sourceRevision/);
  assert.match(workflow,/studio\.currentSourceArtifactBinding===true/);
  assert.match(workflow,/adaptive-performance-budget/);
  assert.match(workflow,/item\.robloxIndependentQaPassed!==true/);
  assert.match(workflow,/item\.robloxRegressionPassed!==true/);
  assert.match(workflow,/item\.robloxStudioAssetRuntimeBindingPassed===true/);
  assert.match(workflow,/row\?\.generatedByDeclaredRecipe===true/);
  assert.match(workflow,/row\?\.persistedForCandidate===true/);
  assert.match(workflow,/generatedByDeclaredRecipe:declaredGenerated/);
  assert.match(workflow,/licenseProvenancePass:asset/);
  assert.match(workflow,/gh pr create[\s\S]*company-asset-library\.json|company-asset-library\.json[\s\S]*gh pr create/);
  assert.match(workflow,/gh pr checks "\$pr_url" --watch --fail-fast/);
  assert.match(workflow,/gh pr merge "\$pr_url"/);
  assert.match(workflow,/continue-on-error: true[\s\S]{0,220}working-directory: main/);
  assert.match(workflow,/ROBLOX_VERIFIED_COMPANY_ASSET_PROMOTION_RELEASE_AUTHORITY=NONE/);
});
test('missing actual runtime observation remains on the same gate with unlimited causal retry',()=>{
  assert.match(workflow,/robloxRuntimeRetryCount=attempts/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_PENDING/);
  assert.match(workflow,/ROBLOX_FOUNDATION_AWAITING_FIRST_RUNTIME=.*retry=UNLIMITED_CAUSAL_REPAIR/);
  assert.doesNotMatch(workflow,/ROBLOX_ACTUAL_RUNTIME_EXECUTOR_UNAVAILABLE/);
  assert.doesNotMatch(workflow,/roblox-actual-runtime-executor-unavailable/);
  assert.doesNotMatch(workflow,/attempts>=3/);
});

test('foundation QA remains fail-closed and exact-candidate bound',()=>{
  assert.match(workflow,/candidate\.sourceRevision===sourceRevision/);
  assert.match(workflow,/candidate\.artifactIdentity===artifactIdentity/);
  assert.match(workflow,/candidate\.versionNumber/);
  assert.match(workflow,/runtimeAcceptancePassed/);
  assert.match(workflow,/robloxDatastoreRejoinPassed/);
  assert.match(workflow,/robloxMultiplayerQaPassed/);
  assert.match(workflow,/ROBLOX_FINAL_REVIEW_PENDING/);
});


test('foundation workflow edits self-trigger exact current game revalidation',()=>{
  assert.match(workflow,/push:\s*\n\s*branches: \[main\][\s\S]*company-development-roblox-post-runtime-qa\.yml/);
  assert.match(workflow,/paths:[\s\S]*company-development-roblox-post-runtime-qa\.yml[\s\S]*roblox-games\/\.company-runtime-trigger/);
  assert.match(workflow,/EVENT_NAME: \$\{\{ github\.event_name \}\}/);
  assert.match(workflow,/PUSH_BEFORE: \$\{\{ github\.event\.before \|\| '' \}\}/);
  assert.ok((workflow.match(/trigger_changed=false/g)||[]).length>=3);
  assert.ok((workflow.match(/git diff --quiet "\$PUSH_BEFORE" HEAD -- roblox-games\/\.company-runtime-trigger/g)||[]).length>=3);
  assert.doesNotMatch(workflow,/TRIGGER_CHANGED: .*github\.event\.commits/);
  assert.match(workflow,/process\.env\.EVENT_NAME==='push'&&String\(process\.env\.TRIGGER_CHANGED\|\|''\)\.toLowerCase\(\)==='true'/);
  assert.match(workflow,/export TRIGGER_CHANGED="\$trigger_changed"/);
  assert.match(workflow,/roblox-games\/\.company-runtime-trigger/);
  assert.match(workflow,/ROBLOX_FOUNDATION_REQUESTED_GAME_ID=/);
  assert.match(workflow,/ROBLOX_FOUNDATION_REQUESTED_GAME_ID_INVALID/);
});


test('foundation QA emits machine-readable exact blocker evidence',()=>{
  assert.match(workflow,/ROBLOX_FOUNDATION_RESULT=/);
  assert.match(workflow,/exactVersion:result\.exactVersion/);
  assert.match(workflow,/checkpointPass:result\.checkpointPass/);
  assert.match(workflow,/checkpointOrderPassed:result\.checkpointOrderPassed/);
  assert.match(workflow,/blockers:result\.blockers/);
});


test('stale published Roblox version preserves the exact failed stage and retries without a fixed cap',()=>{
  assert.match(workflow,/result\.exactGame===true[\s\S]*?&&result\.exactPlace===true[\s\S]*?result\.exactVersion!==true/);
  assert.match(workflow,/result\.runtimeFoundationPassed!==true&&exactEngineVersionAwaitingRealServerBoot/);
  assert.match(workflow,/ROBLOX_FOUNDATION_STALE_RUNTIME=.*retry=UNLIMITED_CAUSAL_REPAIR/);
  assert.match(workflow,/stale-runtime-sentinel-observation/);
  assert.match(workflow,/roblox-runtime-foundation-stale-version/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_PENDING/);
  assert.doesNotMatch(workflow,/attempts>=3/);
});


test('exact Roblox foundation QA keeps active runs independent while merging unrelated runtime writes optimistically',()=>{
  const jobsAt=workflow.indexOf('\njobs:\n');
  assert.ok(jobsAt>0);
  assert.match(workflow,/run-name: Roblox runtime foundation QA · \$\{\{ inputs\.game_id \|\| 'scan' \}\}/);
  assert.match(workflow.slice(0,jobsAt),/\nconcurrency:\n\s+group: roblox-runtime-foundation-\$\{\{ github\.run_id \}\}\n\s+cancel-in-progress: false/);
  assert.match(workflow,/inputs\.game_id/);
  assert.match(workflow,/title='Roblox runtime foundation QA · '\+\(game\|\|'scan'\)/);
  assert.match(workflow,/process\.stdout\.write\(String\(ids\[ids\.length-1\]\)\)/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_QA_EXACT_DEDUPED=/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_QA_SCAN_DEDUPED_NEWER=/);
  assert.match(workflow,/strategy:[\s\S]{0,180}fail-fast: false[\s\S]{0,180}matrix:/);
  assert.match(workflow,/ROBLOX_FOUNDATION_PERSIST_OPTIMISTIC_ATTEMPT=\$attempt\/5/);
  assert.match(workflow,/SAME_GAME_ATOMIC_STATE/);
  assert.doesNotMatch(workflow,/git rebase "origin\/\$COMPANY_RUNTIME_BRANCH"/);
});

test('F7 multiplayer checks the exact Roblox source contract before F9',()=>{
  assert.match(workflow,/validateRobloxMultiplayerSourceContract/);
  assert.match(workflow,/const staticMultiplayerCodePass=multiplayer\.required===true&&multiplayerSourceContract\.passed===true/);
  assert.match(workflow,/ROBLOX_F7_MULTIPLAYER_CODE_CONTRACT_PASS=/);
  assert.match(workflow,/item\.robloxMultiplayerQaPassed=true/);
  assert.match(workflow,/runtimeTwoClientExecutionRequired:false/);
  assert.match(workflow,/ROBLOX_FINAL_REVIEW_PENDING/);
});

test('shared fallback QA only probes the one current candidate and marks older duplicate-current entries superseded',()=>{
  assert.match(workflow,/sharedFastMvpRotationAllowed/);
  assert.match(workflow,/item\.robloxSharedTargetCurrent===false/);
  assert.match(workflow,/ROBLOX_SHARED_TARGET_SUPERSEDED=/);
  assert.match(workflow,/item\.currentStep='PRIVATE_RUNTIME_CANDIDATE_DEPLOY'/);
  assert.match(workflow,/ROBLOX_RUNTIME_CANDIDATE_DEPLOY_PENDING/);
  assert.match(workflow,/roblox-shared-runtime-target-capacity-republish-required/);
});


test('foundation runtime write contention merges unrelated games and revalidates only same-game conflicts',()=>{
  assert.match(workflow,/ROBLOX_FOUNDATION_PERSIST_SAME_FIELD_CONFLICT_COUNT=/);
  assert.match(workflow,/EXACT_SOURCE_REVISION/);
  assert.match(workflow,/EXACT_ARTIFACT_IDENTITY/);
  assert.match(workflow,/EXACT_CANDIDATE_VERSION/);
  assert.match(workflow,/SAME_GAME_ATOMIC_STATE/);
  assert.match(workflow,/ROBLOX_FOUNDATION_CONFLICT_REVALIDATION_DISPATCHED=\$id/);
  assert.match(workflow,/ROBLOX_FOUNDATION_DOWNSTREAM_CONFLICT_FILTER_COUNT=/);
  assert.doesNotMatch(workflow,/ROBLOX_FOUNDATION_RUNTIME_WRITE_CONFLICT=DEFERRED_TO_NEXT_CYCLE/);
});


test('post-runtime QA deduplicates heavy scans while Studio planning avoids the shared Windows host',()=>{
  const jobsAt=workflow.indexOf('\njobs:\n');
  assert.ok(jobsAt>0);
  assert.match(workflow,/run-name: Roblox runtime foundation QA · \$\{\{ inputs\.game_id \|\| 'scan' \}\}/);
  assert.match(workflow.slice(0,jobsAt),/\nconcurrency:\n\s+group: roblox-runtime-foundation-\$\{\{ github\.run_id \}\}\n\s+cancel-in-progress: false/);
  assert.match(workflow,/CURRENT_CONTROL_SHA: \$\{\{ github\.sha \}\}/);
  assert.match(workflow,/String\(r\.head_sha\|\|''\)===controlSha/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_QA_CONTROL_SHA=/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_QA_ACTIVE_WINNER=/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_QA_EXACT_DEDUPED=/);
  assert.match(workflow,/ROBLOX_RUNTIME_FOUNDATION_QA_SCAN_DEDUPED_NEWER=/);
  assert.match(workflow,/runtime-foundation-qa:\n\s+needs: dedupe\n\s+if: needs\.dedupe\.outputs\.run == 'true'/);
  const studioPlanAt=workflow.indexOf('\n  studio-local-plan:');
  const studioAutoPlayAt=workflow.indexOf('\n  studio-mcp-auto-play:',studioPlanAt);
  assert.ok(studioPlanAt>0&&studioAutoPlayAt>studioPlanAt);
  const studioPlan=workflow.slice(studioPlanAt,studioAutoPlayAt);
  assert.doesNotMatch(studioPlan,/\n\s+needs:\s+dedupe(?:\s|$)/);
  assert.match(studioPlan,/concurrency:\n\s+group: roblox-studio-mcp-plan-/);
  assert.match(studioPlan,/runs-on: ubuntu-24\.04/);
  assert.match(studioPlan,/Prepare exact Place artifacts on hosted runner/);
  assert.match(studioPlan,/ROBLOX_STUDIO_CLOUD_PLACE_HASH_MISMATCH/);
  assert.match(studioPlan,/--mode=validate-place/);
  assert.match(studioPlan,/ROBLOX_STUDIO_MCP_PLAN_RUNNER=HOSTED_CONTROL/);
  assert.match(studioPlan,/ROBLOX_STUDIO_SHARED_HOST_CONSUMED_BY_PLANNER=NO/);
  assert.doesNotMatch(studioPlan,/runs-on:[^\n]*roblox-studio-authenticated/);
});


test('Studio MCP actual play passes each game launch contract into the official helper',()=>{
  assert.match(workflow,/--actual-play-contract=main\/roblox-games\/\$\{\{ matrix\.gameId \}\}\/launch-mvp\.json/);
});

test('active product-quality buildup suppresses Open Cloud and downstream foundation processing for the same source',()=>{
  assert.match(workflow,/item\.robloxQualityBuildUpRequired===true/);
  assert.match(workflow,/item\.robloxQualityBuildUpSourceRevision/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_ENGINE_PROBE_SKIPPED_ACTIVE_QUALITY_BUILDUP=/);
  assert.match(workflow,/ROBLOX_FOUNDATION_PROCESSING_SKIPPED_ACTIVE_QUALITY_BUILDUP=/);
  assert.match(workflow,/QUALITY_FIRST_BUILDUP_SHORT_CIRCUIT=ACTIVE/);
  assert.match(workflow,/QUALITY_FAILURE_CLASS=PRODUCT/);
  assert.match(workflow,/QUALITY_BUILDUP_AUTO_REQUEUE=YES/);
  assert.match(workflow,/EXTERNAL_RELEASE_PROBE_SUPPRESSED=YES/);
  assert.match(workflow,/RESUME_STAGE=REPAIR_REQUIRED/);
});

test('quality-first release-probe suppression is exact-source scoped rather than a permanent game hold',()=>{
  assert.match(workflow,/String\(item\.robloxQualityBuildUpSourceRevision\|\|''\)\.trim\(\)===sourceRevision/);
  assert.doesNotMatch(workflow,/robloxQualityBuildUpRequired===true[\s\S]{0,120}process\.exit\(1\)/);
});


test('active internal product-quality buildup suppresses same-source Open Cloud and foundation processing',()=>{
  assert.match(workflow,/robloxQualityBuildUpRequired===true/);
  assert.match(workflow,/robloxQualityBuildUpSourceRevision/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_ENGINE_PROBE_SKIPPED_ACTIVE_QUALITY_BUILDUP=/);
  assert.match(workflow,/ROBLOX_FOUNDATION_PROCESSING_SKIPPED_ACTIVE_QUALITY_BUILDUP=/);
  assert.match(workflow,/QUALITY_FIRST_BUILDUP_SHORT_CIRCUIT=ACTIVE/);
  assert.match(workflow,/QUALITY_FAILURE_CLASS=PRODUCT/);
  assert.match(workflow,/QUALITY_BUILDUP_AUTO_REQUEUE=YES/);
  assert.match(workflow,/EXTERNAL_RELEASE_PROBE_SUPPRESSED=YES/);
  assert.match(workflow,/RESUME_STAGE=REPAIR_REQUIRED/);
});

test('quality-first suppression keeps public release and exact candidate gates intact',()=>{
  assert.match(workflow,/item\.robloxPublicRelease!==true/);
  assert.match(workflow,/candidate\.sourceRevision===sourceRevision/);
  assert.match(workflow,/candidate\.artifactIdentity===artifactIdentity/);
  assert.match(workflow,/candidate\.versionNumber/);
  assert.match(workflow,/ROBLOX_FINAL_REVIEW_PENDING/);
  assert.doesNotMatch(workflow,/robloxQualityBuildUpRequired\s*=\s*false/);
});

test('active same-source product quality buildup suppresses Open Cloud and downstream foundation processing',()=>{
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_ENGINE_PROBE_SKIPPED_ACTIVE_QUALITY_BUILDUP=/);
  assert.match(workflow,/ROBLOX_FOUNDATION_PROCESSING_SKIPPED_ACTIVE_QUALITY_BUILDUP=/);
  assert.match(workflow,/item\.robloxQualityBuildUpRequired===true/);
  assert.match(workflow,/item\.robloxQualityBuildUpSourceRevision/);
  assert.match(workflow,/QUALITY_FIRST_BUILDUP_SHORT_CIRCUIT=ACTIVE/);
  assert.match(workflow,/EXTERNAL_RELEASE_PROBE_SUPPRESSED=YES/);
  assert.match(workflow,/RESUME_STAGE=REPAIR_REQUIRED/);
});


test('transient Open Cloud failures stay inside the bounded runtime-foundation scan without source rebuild or workflow fanout',()=>{
  assert.match(workflow,/retry_open_cloud_only:/);
  assert.match(workflow,/type: boolean/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_TRANSIENT_RETRY_CANDIDATES=/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_TRANSIENT_RETRY_MODE=IN_SCAN_BOUNDED/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_ENGINE_PROBE_RETRY_IN_CURRENT_SCAN=/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_RUNTIME_STATE_RETRY_IN_CURRENT_SCAN=/);
  assert.doesNotMatch(workflow,/gh workflow run company-development-roblox-post-runtime-qa\.yml[\s\S]{0,240}-f retry_open_cloud_only=true/);
  assert.match(workflow,/Verify only runtime-foundation executable syntax[\s\S]{0,120}if: \$\{\{ inputs\.retry_open_cloud_only != true \}\}/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_EXACT_GATE_RETRY_PENDING=/);
  assert.match(workflow,/QUALITY_FAILURE_CLASS=INFRASTRUCTURE_OR_EVIDENCE_ONLY/);
  assert.match(workflow,/QUALITY_BUILDUP_AUTO_REQUEUE=NO/);
  assert.match(workflow,/RESUME_STAGE=TARGET_PLATFORM_RUNTIME_FOUNDATION/);
});

test('transient 429 does not fail the whole workflow while non-transient persistent probe failures remain blocking',()=>{
  assert.match(workflow,/transientProbeStatuses=new Set\(\[408,429,500,502,503,504\]\)/);
  assert.match(workflow,/roblox-open-cloud-engine-probe-transient-retry/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_TRANSIENT_PROBE_RETRY=IN_SCAN_BOUNDED/);
  const classifyAt=workflow.indexOf('Enforce persistent Open Cloud probe failures after evidence persistence');
  assert.ok(classifyAt>0);
  const classify=workflow.slice(classifyAt,workflow.indexOf('\n  studio-local-plan:',classifyAt));
  assert.match(classify,/if \[ -s "\$transient_file" \]; then[\s\S]*ROBLOX_OPEN_CLOUD_TRANSIENT_PROBE_RETRY=IN_SCAN_BOUNDED[\s\S]*fi/);
  assert.doesNotMatch(classify,/transient_file[\s\S]{0,500}exit 1/);
  assert.match(classify,/if \[ -s "\$blocking_file" \]; then[\s\S]*exit 1/);
});

test('runtime foundation critical path reuses current-main contract QA instead of replaying repository tests per candidate',()=>{
  const foundationJob=workflow.slice(
    workflow.indexOf('\n  runtime-foundation-qa:'),
    workflow.indexOf('\n  studio-local-plan:')
  );
  const vibe3=fs.readFileSync('.github/workflows/vibe3-engine-contract.yml','utf8');
  assert.match(foundationJob,/Verify only runtime-foundation executable syntax/);
  assert.match(foundationJob,/node --input-type=module --check < tools\/company-development-roblox-runtime-foundation\.mjs/);
  assert.match(foundationJob,/node --input-type=module --check < tools\/company-tester-debug-intake\.mjs/);
  assert.match(foundationJob,/ROBLOX_FOUNDATION_CONTRACT_QA=REUSED_CURRENT_MAIN_CI/);
  assert.match(foundationJob,/ROBLOX_FOUNDATION_CRITICAL_PATH_DUPLICATE_TESTS=0/);
  assert.doesNotMatch(foundationJob,/node --test/);
  assert.match(vibe3,/qa\/company-development-roblox-runtime-foundation\.test\.mjs/);
  assert.match(vibe3,/qa\/company-development-roblox-headless-fast-mvp\.test\.mjs/);
  assert.match(vibe3,/qa\/company-tester-debug-intake\.test\.mjs/);
});


test('Roblox foundation preflight binds full canonical validation to all four documents and compiled fingerprints',()=>{
  const start=workflow.indexOf("const integrity=JSON.parse(fs.readFileSync('/tmp/roblox-foundation-worker-context.json','utf8'));");
  const end=workflow.indexOf("console.log('ROBLOX_FOUNDATION_CANONICAL_CONSTITUTION=VERIFIED:'",start);
  assert.ok(start>=0&&end>start);
  const guard=workflow.slice(start,end);
  const files={policy:'company-learning/platform-release-roadmap.json',logMap:'company-learning/company-log-map.json',architecture:'company-learning/company-architecture-map.json',securityPolicy:'company-learning/security-immune-system.json'};
  const policy={version:611,developmentLifecycleMachine:{sharedWorkerContext:{workerLauncherWorkflows:['launcher']}},finalDevelopmentLock:{status:'LOCKED',sequenceLock:{status:'LOCKED'}}};
  const data=Object.fromEntries(Object.values(files).map(file=>[file,file===files.policy?JSON.stringify(policy):file]));
  const digest=value=>createHash('sha256').update(value).digest('hex');
  const hashes=Object.fromEntries(Object.entries(files).map(([key,file])=>[key+'Sha256',digest(data[file])]));
  const evidence={pass:true,version:2,documentIsCode:true,roadmapSynchronized:true,completionAuthority:'DETERMINISTIC_EVIDENCE_AND_CANONICAL_MACHINE_GATES',policyVersion:611,workerLaunchersValidated:1,files,hashes,constitution:{fingerprint:'constitution'},architectureProjection:{valid:true,fingerprint:'architecture'}};
  const check=(value,contents=data)=>runInNewContext(guard,{
    fs:{readFileSync:file=>file==='/tmp/roblox-foundation-worker-context.json'?JSON.stringify(value):contents[file]},
    createHash,compileOwnerCanonicalConstitution:()=>({valid:true,fingerprint:'constitution'}),
    compileCentralArchitectureProjection:()=>({valid:true,fingerprint:'architecture'})
  });
  assert.doesNotThrow(()=>check(evidence));
  for(const key of Object.keys(hashes))assert.throws(()=>check({...evidence,hashes:{...hashes,[key]:'wrong'}}),/ROBLOX_FOUNDATION_RETAINED_DOCUMENT_INTEGRITY_INVALID/);
  assert.throws(()=>check({...evidence,verificationMode:'PINNED_HASH_REUSE'}),/ROBLOX_FOUNDATION_RETAINED_DOCUMENT_INTEGRITY_INVALID/);
  assert.throws(()=>check({...evidence,workerLaunchersValidated:0}),/ROBLOX_FOUNDATION_RETAINED_DOCUMENT_INTEGRITY_INVALID/);
  assert.throws(()=>check({...evidence,pass:false}),/ROBLOX_FOUNDATION_RETAINED_DOCUMENT_INTEGRITY_INVALID/);
  assert.throws(()=>check({...evidence,constitution:{fingerprint:'wrong'}}),/ROBLOX_FOUNDATION_COMPILED_CONTEXT_MISMATCH/);
  assert.throws(()=>check({...evidence,architectureProjection:{valid:true,fingerprint:'wrong'}}),/ROBLOX_FOUNDATION_COMPILED_CONTEXT_MISMATCH/);
});

test('Open Cloud runtime stays automatic while official Studio is mandatory for F9',()=>{
  const studioPlanAt=workflow.indexOf('\n  studio-local-plan:');
  const studioAutoPlayAt=workflow.indexOf('\n  studio-mcp-auto-play:',studioPlanAt);
  assert.ok(studioPlanAt>0&&studioAutoPlayAt>studioPlanAt);
  const foundation=workflow.slice(0,studioPlanAt);
  const studioPlan=workflow.slice(studioPlanAt,studioAutoPlayAt);
  assert.match(foundation,/name: Probe exact Roblox Open Cloud engine execution/);
  assert.doesNotMatch(foundation,/name: Probe exact Roblox Open Cloud engine execution\n\s+if: \$\{\{ inputs\.retry_open_cloud_only == true \}\}/);
  assert.match(foundation,/SERVER_DIAGNOSTIC_ENABLED: true/);
  const policy=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'));
  const focus=policy.developmentLifecycleMachine.focusedDevelopmentCaretakers;
  assert.equal(focus.completionPursuit.nonFocusedDevelopmentContinues,false);
  assert.equal(focus.ownerFocusedGameIds.length,1);
  assert.equal(policy.roblox.deploymentControl.studioRuntimeRequired,true);
  const expectedPlanCondition="    if: ${{ !cancelled() && (inputs.game_id == '' || inputs.game_id == '"+focus.ownerFocusedGameIds[0]+"') }}";
  assert.ok(studioPlan.split('\n').includes(expectedPlanCondition),'Studio plan must follow current owner focus without treating a skipped job as a pass');
  assert.ok(studioPlan.includes('ROBLOX_STUDIO_MCP_PLAN_IS_ACTUAL_PLAY_PASS=NO'));
  const studioPlay=workflow.slice(studioAutoPlayAt);
  assert.ok(studioPlay.includes("if: always() && needs.studio-local-plan.result == 'success' && needs.studio-local-plan.outputs.count != '0'"));
});


test('F9 dispatch pre-scan ignores active runs from stale main revisions',()=>{
  const start=workflow.indexOf('Dispatch exact F9 review for every runtime-accepted candidate');
  const end=workflow.indexOf('Dispatch exact Studio MCP follow-up after new runtime foundation evidence',start);
  const block=workflow.slice(start,end);
  assert.ok(start>=0&&end>start);
  assert.match(block,/const currentSha=String\(process\.env\.GITHUB_SHA\|\|''\)\.trim\(\)/);
  assert.match(block,/String\(run\.head_sha\|\|''\)!==currentSha/);
  assert.match(block,/ROBLOX_F9_EXACT_DISPATCH=DEDUPED_CURRENT_MAIN:/);
  assert.match(block,/ROBLOX_F9_EXACT_DISPATCHED=/);
});


test('exact transient Open Cloud retry is cancelled when source or artifact changed after dispatch',()=>{
  assert.match(workflow,/RETRY_OPEN_CLOUD_ONLY: \$\{\{ inputs\.retry_open_cloud_only \|\| false \}\}/);
  assert.match(workflow,/const retryOpenCloudOnly=String\(process\.env\.RETRY_OPEN_CLOUD_ONLY\|\|''\)\.toLowerCase\(\)==='true'/);
  assert.match(workflow,/retryOpenCloudOnly&&requested/);
  assert.match(workflow,/c\.sourceRevision===sourceRevision/);
  assert.match(workflow,/c\.artifactIdentity===artifactIdentity/);
  assert.match(workflow,/transientEvidence\.authority==='roblox-open-cloud-engine-probe-failure'/);
  assert.match(workflow,/transientRetryStatuses\.has\(Number\(transientEvidence\.httpStatus\|\|0\)\)/);
  assert.match(workflow,/transientEvidence\.sourceRevision===sourceRevision/);
  assert.match(workflow,/transientEvidence\.artifactIdentity===artifactIdentity/);
  assert.match(workflow,/Number\(transientEvidence\.candidateVersionNumber\|\|0\)===Number\(c\.versionNumber\|\|0\)/);
  assert.match(workflow,/ROBLOX_OPEN_CLOUD_EXACT_GATE_RETRY_SUPERSEDED_BY_CURRENT_SOURCE=/);
});

test('cloud-only runtime reuse excludes cached local Studio proof',()=>{
  assert.match(workflow,/const exactExternalRuntimeEvidenceReusable=/);
  assert.match(workflow,/const exactStudioRuntimeEvidenceReusable=/);
  assert.match(workflow,/const exactRuntimeEvidenceReusable=exactExternalRuntimeEvidenceReusable;/);
  assert.match(workflow,/reusedServerBootEvidence:exactExternalRuntimeEvidenceReusable/);
  assert.match(workflow,/reusedStudioInternalEvidence:exactStudioRuntimeEvidenceReusable/);
  assert.match(workflow,/EXACT_SOURCE_ARTIFACT_VERSION_STUDIO_INTERNAL_EVIDENCE_ALREADY_VERIFIED/);
  assert.match(workflow,/item\.robloxRuntimeFoundationPassed=false;[\s\S]{0,100}item\.robloxRuntimePassed=false;/);
  assert.match(workflow,/externalServerBootRequired:false/);
});


test('F7 reuses exact artifact evidence or the current source contract',()=>{
  const priorAt=workflow.indexOf('const exactPriorMultiplayerValidation=Boolean(');
  const reuseAt=workflow.indexOf('const exactMultiplayerValidationReusable=',priorAt);
  assert.ok(priorAt>0&&reuseAt>priorAt);
  const priorBlock=workflow.slice(priorAt,reuseAt);
  assert.match(priorBlock,/priorMultiplayer\.passed===true/);
  assert.match(priorBlock,/priorMultiplayer\.artifactIdentity===artifactIdentity/);
  assert.doesNotMatch(priorBlock,/sourceRevision|placeId|candidateVersionNumber/);
  assert.match(workflow,/const exactMultiplayerValidationReusable=exactPriorMultiplayerValidation\|\|staticMultiplayerCodePass/);
  assert.match(workflow,/item\.robloxMultiplayerQaPassed=true/);
  assert.match(workflow,/ROBLOX_F7_MULTIPLAYER_EVIDENCE_REUSED=/);
});

test('exact local F0 artifact rebinds prior Studio evidence instead of replaying identical bytes',()=>{
  assert.match(workflow,/const reusableLocalStudioArtifactEvidence=Boolean\(/);
  assert.match(workflow,/studioPlay\.artifactIdentity===artifactIdentity/);
  assert.match(workflow,/reusedFromExactArtifactIdentity:true/);
  assert.match(workflow,/historicalSourceRevision/);
  assert.match(workflow,/historicalVersionNumber/);
  assert.match(workflow,/ROBLOX_STUDIO_EXACT_ARTIFACT_EVIDENCE_REBOUND=/);
});


test('foundation QA has no periodic cron fanout and preserves active same-game work',()=>{
  const head=workflow.slice(0,workflow.indexOf('\njobs:\n'));
  assert.doesNotMatch(head,/schedule:/);
  assert.match(head,/cancel-in-progress: false/);
  assert.match(workflow,/process\.stdout\.write\(String\(ids\[ids\.length-1\]\)\)/);
});


test('batch scan cancels stale queued foundation runs and preserves active validation',()=>{
  const head=workflow.slice(0,workflow.indexOf('\njobs:\n'));
  const dedupe=workflow.slice(workflow.indexOf('\n  dedupe:'),workflow.indexOf('\n  runtime-foundation-qa:'));
  const cleanup=dedupe.slice(dedupe.indexOf('Cancel stale queued foundation runs before batch scan'),dedupe.indexOf('Select newest same-identity runtime foundation run'));
  assert.match(head,/group: roblox-runtime-foundation-\$\{\{ github\.run_id \}\}/);
  assert.match(dedupe,/runs-on: ubuntu-slim/);
  assert.match(dedupe,/concurrency:\n\s+group: roblox-runtime-foundation-dedupe-\$\{\{ inputs\.game_id \|\| 'batch' \}\}\n\s+cancel-in-progress: true/);
  assert.match(cleanup,/Cancel stale queued foundation runs before batch scan/);
  assert.match(cleanup,/github\.event_name != 'workflow_dispatch' \|\| inputs\.game_id == ''/);
  assert.match(cleanup,/const states=new Set\(\['queued','pending','requested','in_progress'\]\)/);
  assert.match(cleanup,/ROBLOX_PENDING_STUDIO_RUN_PRESERVED=/);
  assert.match(cleanup,/ROBLOX_PENDING_STUDIO_PLANNER_PRESERVED=/);
  assert.match(cleanup,/select\(\.status == "queued" or \.status == "pending" or \.status == "requested" or \.status == "waiting" or \.status == "in_progress"\)/);
  assert.match(cleanup,/ROBLOX_OBSOLETE_RUN_ONLY_WAITING_FOR_RUNNER=/);
  assert.ok(cleanup.indexOf('ROBLOX_PENDING_STUDIO_RUN_PRESERVED=') < cleanup.indexOf('actions/runs/$run_id/cancel'));
  assert.match(dedupe,/head_sha/);
  assert.match(dedupe,/actions\/runs\/\$run_id\/cancel/);
  assert.match(dedupe,/ROBLOX_STALE_FOUNDATION_RUN_CANCELLED=/);
  assert.match(dedupe,/ROBLOX_STALE_FOUNDATION_RUN_CANCEL_COUNT=/);
});


test('runtime foundation workflow retriggers when its deterministic QA contract changes',()=>{
  const head=workflow.slice(0,workflow.indexOf('\njobs:\n'));
  for(const path of [
    'qa/company-development-roblox-runtime-foundation.test.mjs',
    'qa/company-development-roblox-headless-fast-mvp.test.mjs',
    'qa/company-development-roblox-studio-local-play.test.mjs',
    'qa/company-tester-debug-intake.test.mjs',
  ]) assert.ok(head.includes(path),path);
});


test('runtime-state persistence defines its local F0 candidate resolver in the same Node scope',()=>{
  const start=workflow.indexOf('      - name: Read exact runtime sentinel and persist tester QA evidence');
  const end=workflow.indexOf('\n      - name:',start+20);
  assert.ok(start>=0&&end>start);
  const block=workflow.slice(start,end);
  const helperAt=block.indexOf('const candidateForItem=item=>');
  const useAt=block.indexOf('const candidate=candidateForItem(item)');
  assert.ok(helperAt>0&&useAt>helperAt);
  assert.match(block,/authority:'roblox-local-f0-pre-f9-artifact'/);
  assert.match(block,/f0\.artifactIdentity===artifactIdentity/);
  assert.match(block,/versionNumber:artifactRunId/);
});


test('runtime QA dispatches every F9-ready game independently while deduping exact active reviews',()=>{
  const workflow=fs.readFileSync('.github/workflows/company-development-roblox-post-runtime-qa.yml','utf8');
  const start=workflow.indexOf('Dispatch exact F9 review for every runtime-accepted candidate');
  const end=workflow.indexOf('Dispatch exact Studio MCP follow-up',start);
  const block=workflow.slice(start,end);
  assert.ok(start>0&&end>start);
  assert.match(block,/company-development-roblox-final-review-revalidation\.yml --repo "\$GITHUB_REPOSITORY" --ref main -f game_id="\$id"/);
  assert.match(block,/ROBLOX_F9_EXACT_DISPATCH=DEDUPED_CURRENT_MAIN:/);
  assert.match(block,/ROBLOX_F9_EXACT_DISPATCHED=\$id/);
  assert.match(block,/while read -r id/);
  assert.doesNotMatch(block,/ROBLOX_F9_SCAN_DISPATCHED=/);
});

/* ── 공식 Open Cloud 최초 실행 실패 증거: 기존 단계와 배포 게이트를 유지 ── */
test('exact private candidate first-frame diagnostics retain server simulation state without faking runtime PASS',()=>{
  assert.match(workflow,/item\.robloxFirstFrameGroundingEvidence=\{/);
  for(const fact of [
    'sourceRevision,','artifactIdentity,',"placeId:String(candidate.placeId||'')",
    'candidateVersionNumber:Number(candidate.versionNumber||0)',
    'simulationRunningAfter:engineProbe.serverBootEvidence?.simulationRunningAfter===true',
    'simulationStartCapabilityDenied,',
    'serverContextExecuted:engineProbe.serverContextExecuted===true'
  ])assert.ok(workflow.includes(fact),'missing exact first-frame causal evidence: '+fact);
  assert.ok(workflow.includes("const simulationStartCapabilityDenied=engineProbe.serverBootEvidence?.simulationStartCapabilityDenied===true"));
  assert.ok(workflow.includes("'roblox-open-cloud-simulation-plugin-capability-denied'"));
  assert.ok(workflow.includes('ROBLOX_FIRST_FRAME_SIMULATION_DIAGNOSTIC='));
  assert.ok(workflow.includes("item.robloxRuntimeFoundationPassed=false;"));
  assert.ok(workflow.includes("item.robloxRuntimePassed=false;"));
  assert.ok(workflow.includes("item.robloxIndependentQaPassed=false;"));
  assert.ok(workflow.includes("item.robloxRegressionPassed=false;"));
  assert.ok(workflow.includes("item.robloxFailureSignature=groundingObserved?'ROBLOX_FIRST_FRAME_GROUNDING_FAILED':'ROBLOX_FIRST_FRAME_GROUNDING_EVIDENCE_REQUIRED'"));
  assert.ok(workflow.includes('item.canonicalState=\'TARGET_PLATFORM_REPAIR_REQUIRED\''));
});
 // [자동 실행 회귀] 기존 Studio MCP 실행기만 사용하며, 정적/클라우드 검사를 실제 플레이로 승격하지 않는다.
test('post-foundation Studio follow-up dispatch uses existing authenticated executor and dedupes active runs',()=>{
  const step=workflow.slice(
    workflow.indexOf('      - name: Dispatch exact Studio MCP follow-up after new runtime foundation evidence'),
    workflow.indexOf('      - name: Enforce persistent Open Cloud probe failures after evidence persistence')
  );
  assert.ok(step.includes("if: ${{ !cancelled() && inputs.candidate_context == '' }}"));
  assert.ok(!step.includes("if: ${{ false }}"));
  assert.ok(step.includes('sort -u /tmp/roblox-studio-followup-ids'));
  assert.ok(step.includes('ROBLOX_STUDIO_MCP_POST_FOUNDATION_DISPATCH=DEDUPED_ACTIVE'));
  assert.ok(step.includes('gh workflow run company-development-roblox-post-runtime-qa.yml'));
  assert.ok(step.includes('run_studio=true'));
  assert.ok(workflow.includes('runs-on: [self-hosted, Windows, X64, roblox-studio-authenticated]'));
});
test('post-foundation Studio follow-up reuses canonical candidate planner and exact identity',()=>{
  const start=workflow.indexOf('const queueStudioFollowupIfEligible=item=>');
  const end=workflow.indexOf('\n\n          for(const item of candidates)',start);
  assert.ok(start>0&&end>start);
  const statement=workflow.slice(start,end);
  assert.ok(statement.includes('planLocalStudioCandidates({'));
  const revision='a'.repeat(40),artifact='sha256:'+'b'.repeat(64);
  const queue=[],calls=[];
  let eligible=true;
  const planLocalStudioCandidates=({queue:source,requestedGameId,repoRoot})=>{
    calls.push([source.items[0].gameId,requestedGameId,repoRoot]);
    return{include:eligible?[{gameId:requestedGameId,sourceRevision:revision,
      artifactIdentity:artifact,versionNumber:19}]:[]};
  };
  const callback=runInNewContext(statement+';queueStudioFollowupIfEligible',
    {studioFollowupIds:queue,planLocalStudioCandidates,roadmap:{},process:{cwd:()=>'.'}});
  const base={gameId:'ocean',robloxSourceCommit:revision,
    robloxBuildArtifactIdentity:artifact,robloxRuntimeCandidateEvidence:{
      published:true,sourceRevision:revision,artifactIdentity:artifact,versionNumber:19}};
  callback(base);
  assert.deepEqual(queue,['ocean']);
  callback({...base,robloxSourceCommit:'c'.repeat(40)});
  callback({...base,robloxBuildArtifactIdentity:'sha256:'+'d'.repeat(64)});
  callback({...base,robloxRuntimeCandidateEvidence:{...base.robloxRuntimeCandidateEvidence,published:false}});
  eligible=false;
  callback(base);
  assert.deepEqual(queue,['ocean']);
  assert.equal(calls.length,4);
});
