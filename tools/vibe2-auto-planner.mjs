// 파일명: tools/vibe2-auto-planner.mjs
// 역할: 최신 회사 상태·게임 카탈로그·실제 소스에서 충돌 없는 작업을 계획한다.
// DEVELOPMENT_CONFIRMED Web은 기존 소스를 먼저 평가한 뒤 보존/부분수정/대규모개편/전체재구축 전략을 선택한다.

import fs from 'node:fs';
import crypto from 'node:crypto';
import { discoverExistingRobloxGames } from './company-development-queue-reconcile.mjs';
import { ownerDevelopmentHeld, synchronizeOwnerDevelopmentHolds, webSourceRetiredInCatalog, recoverStaleRunningReservations } from './vibe2-queue-control.mjs';
import {resolveActiveOwnerPolicy} from './company-policy-steward.mjs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createVibeContinuousQueue, DEFAULT_MAX_CONCURRENT_TASKS } from '../assets/vibe-continuous-queue.js';
import { generateVibe2Handoff } from './vibe2-handoff.mjs';
import { diagnoseGame, microTaskFromIssue, diagnosticResponsibleSystem } from './autonomous-diagnostics.mjs';
import { buildWorkPackage, computeWorkloadTelemetry, estimateTaskWorkUnits, resolveWorkPackagePolicy } from './vibe2-work-package.mjs';
import { buildNeuralDiagnosis } from './vibe2-neural-diagnosis.mjs';
import { simulateNeuralEventRoute, neuralEventRouteEvidence } from './vibe2-neural-event-router.mjs';
import { classifyVibePatchSaturation } from '../assets/vibe-quality-intelligence.js';
import { createRobloxVibe3LearningContext } from './vibe3-roblox-learning-context.mjs';
import { recombinationDesignAxes, transformativeRecipeCompatibility } from './vibe3-transformative-recombination.mjs';
import { latestVerifiedDesign } from './company-all-games-design-reset.mjs';
import { latestMinimumDesign } from './company-minimum-design-contract.mjs';
import { robloxDesignProfileFromBaseline } from './company-development-roblox-gameplay-product-readiness.mjs';
import { readUpperPlatformReadiness, nativeUpperPlatformAlreadyStarted } from './company-upper-platform-admission.mjs';
import { buildGameSpecificBuildUpDirective, directivePrompt, inspectGameSources, extractDesignContext } from './company-build-up-directive.mjs';
import { buildInterfaceBlueprintContract, INTERFACE_EXTERNAL_ALGORITHMS } from './company-roblox-production-plan.mjs';
import { hasCurrentRobloxPackageAssetRepair, currentSourceTreeSha } from './company-development-roblox-source-reconcile.mjs';
import { buildGameFlowArchitecture, buildFlowAssetRequirements } from './company-vibe2-game-flow-architect.mjs';
import { synchronizeSourceBoundAssetConsumers } from './vibe2-asset-production-plan.mjs';
import {resolveOwnerRobloxOnePatchFiles,mergeOwnerRobloxPatchIntoExistingBuildUp} from './vibe2-roblox-onepatch-scope.mjs';
import { detectRobloxStudioAssetSystems, robloxStudioAssetDetectionSourceFromRoot, robloxStudioAssetFamilyBoundInText } from './company-development-roblox-bootstrap.mjs';

const clean=value=>String(value??'').trim();
const posix=value=>clean(value).replaceAll('\\','/').replace(/^\.\//,'').replace(/\/+$/,'');
const stableHash=value=>{let h=2166136261;for(const ch of String(value??'')){h^=ch.charCodeAt(0);h=Math.imul(h,16777619);}return(h>>>0).toString(36);};
const RELEASE_RANK=Object.freeze({'release-confirmed':0,'development-confirmed':1,reviewing:2,other:3});
const ENGINE_RANK=Object.freeze({web:0,roblox:1,unity:1,unreal:3,godot:4});
const SEVERITY_PRIORITY=Object.freeze({critical:'critical',high:'high',medium:'normal',low:'low'});
const EXISTING_HOLISTIC_BACKFILL_PILLARS=Object.freeze(['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY']);
const currentAssetConsumerGameIds=asset=>[...new Set([...(asset?.consumerGameIds||[]),...(asset?.sourceBoundConsumerGameIds||[])].map(clean).filter(Boolean))];

function readJson(file,fallback={}){if(!file||!fs.existsSync(file))return fallback;return JSON.parse(fs.readFileSync(file,'utf8'));}
function writeJson(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});const compactQueue=/(?:^|\/)\.vibe2\/queue\.json$/.test(String(file).replaceAll('\\','/'));fs.writeFileSync(file,`${JSON.stringify(value,null,compactQueue?0:2)}\n`,'utf8');}
function parseArgs(argv=process.argv.slice(2)){const args={};for(const raw of argv){if(!raw.startsWith('--'))continue;const body=raw.slice(2),at=body.indexOf('=');if(at<0)args[body]=true;else args[body.slice(0,at)]=body.slice(at+1);}return args;}
function parallelLimit(value){
  const raw=Number(value);
  if(!Number.isFinite(raw)||raw<=0)return DEFAULT_MAX_CONCURRENT_TASKS;
  return Math.max(1,Math.floor(raw));
}
function releaseState(value){const normalized=clean(value).toLowerCase();return Object.hasOwn(RELEASE_RANK,normalized)?normalized:'other';}
function stateFromCatalog(game={}){const cls=clean(game.productionClass).toUpperCase();if(cls==='RELEASE_CONFIRMED')return'release-confirmed';if(cls==='DEVELOPMENT_CONFIRMED')return'development-confirmed';return releaseState(game.homepageCategory);}
function engineFromProject(project={}){const projectPath=posix(project.robloxProjectPath||project.unrealProjectPath||project.uefnProjectPath||project.projectPath||project.source),target=clean(project.selectedPlatform||project.targetPlatform||project.target).toLowerCase();if(projectPath.startsWith('roblox-games/')||target.startsWith('roblox'))return'roblox';if(projectPath.startsWith('unity-games/')||target.startsWith('unity'))return'unity';if(projectPath.startsWith('web-games/')||target==='web')return'web';if((projectPath.startsWith('uefn-games/')||projectPath.startsWith('unreal-games/'))||target.startsWith('unreal')||target.startsWith('fortnite')||target.startsWith('uefn'))return'unreal';if(projectPath.startsWith('godot-games/')||target.startsWith('godot'))return'godot';return null;}
function webRootFromCatalog(game={}){
 const webPath=posix(game.webPath||game?.canonical?.sources?.web?.path||game.ownerWebEntryFile||'')
   .replace(/^\//,'').replace(/\/index\.html$/,'');
 return /^web-games\/[a-zA-Z0-9._-]+$/.test(webPath)?webPath:null;
}
function robloxRootFromCatalog(game={}){const explicit=posix(game.robloxProjectPath||game.robloxPath||game?.canonical?.sources?.roblox?.projectPath||'');if(/^roblox-games\/[a-zA-Z0-9._-]+$/.test(explicit))return explicit;const id=clean(game.id);return id?`roblox-games/${id}`:null;}
function unityRootFromCatalog(game={}){const explicit=posix(game.unityProjectPath||game.unityPath||game?.canonical?.sources?.unity?.projectPath||'');if(/^unity-games\/[a-zA-Z0-9._-]+$/.test(explicit))return explicit;const id=clean(game.id);return id?`unity-games/${id}`:null;}
function uefnRootFromCatalog(game={}){const explicit=posix(game.uefnProjectPath||game.fortniteUefnProjectPath||game.unrealProjectPath||game?.canonical?.sources?.fortniteUefn?.projectPath||game?.canonical?.sources?.uefn?.projectPath||game?.canonical?.sources?.unreal?.projectPath||'');if(/^uefn-games\/[a-zA-Z0-9._-]+$/.test(explicit))return explicit;if(/^unreal-games\/[a-zA-Z0-9._-]+$/.test(explicit))return explicit;const id=clean(game.id);return id?`uefn-games/${id}`:null;}
function studioQualityLane(project={}){const engine=clean(project.engine).toLowerCase(),target=clean(project.selectedPlatform||project.targetPlatform||project.target).toLowerCase();if(engine==='unity'&&project.firstStageUnityWeb===true)return'unity-web';if(engine==='unity')return'unity-native';if(engine==='roblox')return'roblox';if(engine==='web')return'web';if(engine==='unreal')return /fortnite|uefn/.test(target)?'fortnite-uefn':'unreal-native';return engine||'unknown';}
function studioQualityTaskLane(item={}){const explicit=clean(item?.studioQualityEvolution?.platformLane).toLowerCase();if(explicit)return explicit;const evidence=new Set((item?.evidence||[]).map(value=>clean(value).toLowerCase()));const target=clean(item?.target).toLowerCase(),root=posix(item?.sourceRoot);if(evidence.has('unity-web-first-stage')||evidence.has('studio-quality-platform-lane:unity-web'))return'unity-web';if(target==='unity'||target.startsWith('unity-')||root.startsWith('unity-games/'))return'unity-native';if(target==='roblox'||root.startsWith('roblox-games/'))return'roblox';if(target==='web'||root.startsWith('web-games/'))return'web';if(target==='fortnite-uefn'||target==='uefn'||target==='unreal'||target.startsWith('fortnite')||(root.startsWith('uefn-games/')||root.startsWith('unreal-games/')))return target==='unreal'?'unreal-native':'fortnite-uefn';return target||'unknown';}
function buildUpPlatformToken(project={},platformLane=studioQualityLane(project)){if(platformLane==='unity-web')return'WEB';if(platformLane==='unity-native')return'UNITY';if(platformLane==='roblox')return'ROBLOX';if(platformLane==='web')return'WEB';if(platformLane==='fortnite-uefn'||platformLane==='unreal-native'||clean(project.engine).toLowerCase()==='unreal')return'FORTNITE_UEFN';return clean(project.engine).toUpperCase()||'COMMON';}
function menuPlatformBindingProfile(project={},platformLane=studioQualityLane(project)){
  const lane=clean(platformLane).toLowerCase();
  if(lane==='unity-web')return'UNITY_WEBGL_SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE';
  if(lane==='unity-native')return'UNITY_APP_SAME_CANONICAL_UNITY_PROJECT_WITH_WEBGL';
  if(lane==='roblox')return'ROBLOX_NATIVE_UI_RUNTIME';
  if(lane==='web')return'GENERIC_WEB_OR_LEGACY_VALIDATION_UI_RUNTIME';
  if(lane==='fortnite-uefn'||lane==='unreal-native'||clean(project.engine).toLowerCase()==='unreal')return'FORTNITE_UEFN_OWNER_HOLD_NO_BUILD_UP';
  return'UNKNOWN_EXISTING_UI_RESPONSIBILITY';
}
function sameStudioQualityLane(item={},project={}){return studioQualityTaskLane(item)===studioQualityLane(project);}
function catalogById(catalog={}){return new Map((Array.isArray(catalog.games)?catalog.games:[]).map(game=>[clean(game.id),game]));}
function permanentRemovalIds(catalog={}){return new Set((Array.isArray(catalog?.permanentRemovalPolicy?.ids)?catalog.permanentRemovalPolicy.ids:[]).map(clean).filter(Boolean));}
const CANONICAL_POLICY_PATH=String(process.env.COMPANY_VERIFIED_POLICY_PATH||'company-learning/platform-release-roadmap.json').trim();
const AUTONOMOUS_CONTENT_EXPANSION_POLICY_PATH='company-learning/vibe-autonomous-content-expansion-policy.json';
const COMPANY_ASSET_LIBRARY_PATH='company-asset-library.json';
// 파일명: tools/vibe2-auto-planner.mjs · F0부터 반복되는 표현 품질 상세 렌즈
// 기존 F0~F9 및 BUILD_UP/REPAIR 사이클만 사용한다. 새 단계·큐·독립 렌더러는 만들지 않는다.
const VISUAL_ITERATION_AXES=Object.freeze([
 'STYLE_LOCK_AND_LICENSED_RENDER_BINDING',
 'REGIONAL_BACKGROUND_TILE_VARIATION_AND_LANDMARKS',
 'PIXEL_GRID_AND_NEAREST_FILTER_ONLY_WHEN_PIXEL_STYLE',
 'CREATURE_SILHOUETTE_EQUIPMENT_AND_WEAPON_IDENTITY',
 'IDLE_WALK_RUN_BLEND_FOOT_CONTACT_AND_TURN',
 'ATTACK_WINDUP_CONTACT_RECOIL_RECOVERY',
 'HIT_TRAILS_PARTICLES_AUDIO_CAMERA_IMPACT_SYNC',
 'LIGHTING_MATERIAL_WEATHER_AND_SPATIAL_DEPTH',
 'TOUCH_CAMERA_FRAME_MEMORY_AND_EFFECT_BUDGET',
 'EXACT_SCENE_BEFORE_AFTER_VISUAL_SAVE_REGRESSION'
]);
const DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY=Object.freeze({
  status:'ACTIVE',
  growth:Object.freeze({
    detailDepthLevel:Object.freeze({base:1,stepEveryCycles:1,max:null}),
    connectedImprovements:Object.freeze({base:5,stepEveryCycles:2,max:8}),
    meaningfulDistinctAxes:Object.freeze({base:2,stepEveryCycles:3,max:5}),
    crossSystemConnections:Object.freeze({base:1,stepEveryCycles:2,max:4}),
    activeDetailDimensions:Object.freeze({base:2,stepEveryCycles:1,max:10}),
    playerFacingProofs:Object.freeze({base:1,stepEveryCycles:3,max:4}),
    connectedContentBundles:Object.freeze({base:0,stepEveryCycles:2,max:3}),
    sourceCompositionDepthLevel:Object.freeze({base:1,stepEveryCycles:1,max:null}),
    activeSourceCompositionDimensions:Object.freeze({base:2,stepEveryCycles:1,max:12})
  }),
  detailDimensions:Object.freeze([
    'CORE_INTERACTION_RESPONSE',
    'STATE_TRANSITIONS_AND_CONTINUITY',
    'EDGE_CASES_AND_RECOVERY',
    'DISCOVERABILITY_AND_INFORMATION',
    'PACING_AND_FRICTION',
    'CONTENT_CAUSALITY_AND_WORLD_LOGIC',
    'REWARD_AND_PROGRESSION_PURPOSE',
    'COUNTERPLAY_AND_REPLAY_VARIATION',
    'PRESENTATION_READABILITY_AND_FEEDBACK',
    'PERFORMANCE_AND_RUNTIME_STABILITY'
  ]),
  sourceCompositionDimensions:Object.freeze([
    'CORE_LOOP_ORCHESTRATION',
    'WORLD_STATE_AND_EVENT_CAUSALITY',
    'ENCOUNTER_BEHAVIOR_AND_COUNTERPLAY',
    'CONTENT_GRAPH_AND_PROGRESSION_NETWORK',
    'CINEMATIC_CUTSCENE_AND_EVENT_BINDING',
    'INTRO_LOADING_AND_SESSION_CONTINUITY',
    'MENU_HUB_AND_META_LOOP_INTEGRATION',
    'NPC_CHARACTER_REACTIVITY',
    'QUEST_STORY_AND_DISCOVERY_CHAINING',
    'MID_LATE_ENDGAME_AND_REPLAY_STRUCTURE',
    'PRESENTATION_AUDIO_VFX_MOTION_TIMING',
    'PERFORMANCE_STREAMING_SAVE_AND_NETWORK_RESILIENCE'
  ]),
  assetLibrarySourceParity:Object.freeze({
    status:'ACTIVE',
    libraryPath:COMPANY_ASSET_LIBRARY_PATH,
    target:'HIGH_END_STUDIO_ASSET_UNIVERSE',
    sourceMustKeepPaceWithApplicableAssetCapability:true,
    applicableOnly:true,
    assetOnlySwapCountsAsEvolution:false,
    actualGameplayOrPresentationBindingRequired:true
  }),
  tiers:Object.freeze([
    Object.freeze({minCycle:1,id:'FOUNDATION_COMPLETENESS',comparativeBaselineRequired:false,existingContentDeepeningRequired:false,coherentContentExpansionRequired:false,midLateEndgameOrReplayDepthRequired:false,secondOrderDetailRequired:false,requiredPractices:Object.freeze(['CLOSE_THE_HIGHEST_VALUE_PLAYER_FACING_COMPLETENESS_GAP','CONNECT_INPUT_STATE_CHANGE_FEEDBACK_AND_NEXT_CHOICE','PRESERVE_EXISTING_GAME_RULE_SAVE_BALANCE_AND_AUTHORITY'])}),
    Object.freeze({minCycle:2,id:'SYSTEM_DEPTH',comparativeBaselineRequired:true,existingContentDeepeningRequired:true,coherentContentExpansionRequired:false,midLateEndgameOrReplayDepthRequired:false,secondOrderDetailRequired:false,requiredPractices:Object.freeze(['DEEPEN_AT_LEAST_ONE_PREVIOUSLY_VERIFIED_SYSTEM_INSTEAD_OF_REPEATING_EQUIVALENT_WORK','ADD_ROLE_BEHAVIOR_FEEDBACK_OR_EXCEPTION_DEPTH','SHOW_MEASURABLE_OR_VISIBLE_IMPROVEMENT_AGAINST_THE_PREVIOUS_VERIFIED_BASELINE'])}),
    Object.freeze({minCycle:3,id:'COHERENT_CONTENT_EXPANSION',comparativeBaselineRequired:true,existingContentDeepeningRequired:true,coherentContentExpansionRequired:true,midLateEndgameOrReplayDepthRequired:false,secondOrderDetailRequired:false,requiredPractices:Object.freeze(['EXPAND_OR_DEEPEN_A_CONNECTED_CONTENT_SURFACE_WITH_REAL_PLAYER_DECISION_VALUE','CONNECT_WORLD_ENCOUNTER_REWARD_PROGRESSION_OR_STORY_INTO_ONE_PLAYABLE_FLOW','REJECT_NAME_COLOR_OR_STAT_ONLY_VARIANTS'])}),
    Object.freeze({minCycle:4,id:'MID_LATE_REPLAY_DEPTH',comparativeBaselineRequired:true,existingContentDeepeningRequired:true,coherentContentExpansionRequired:true,midLateEndgameOrReplayDepthRequired:true,secondOrderDetailRequired:false,requiredPractices:Object.freeze(['EXTEND_MID_LATE_ENDGAME_DISCOVERY_OR_REPLAY_DEPTH_WHERE_APPLICABLE','KEEP_EARLIER_CONTENT_RELEVANT_THROUGH_NEW_CONNECTIONS_OR_PURPOSE','ADD_VARIATION_THAT_CHANGES_PLAYER_STRATEGY_NOT_ONLY_CONTENT_COUNT'])}),
    Object.freeze({minCycle:5,id:'COMPOUND_DETAIL_EVOLUTION',comparativeBaselineRequired:true,existingContentDeepeningRequired:true,coherentContentExpansionRequired:true,midLateEndgameOrReplayDepthRequired:true,secondOrderDetailRequired:true,requiredPractices:Object.freeze(['DEEPEN_SECOND_ORDER_DETAILS_SUCH_AS_TRANSITIONS_EDGE_CASES_DISCOVERABILITY_PACING_AND_CROSS_SYSTEM_CONSEQUENCES','IMPROVE_MULTIPLE_CONNECTED_SURFACES_WITHOUT_RESETTING_OR_REBUILDING_VERIFIED_SYSTEMS','TREAT_EVERY_PRIOR_VERIFIED_RESULT_AS_THE_MINIMUM_FLOOR_FOR_THE_NEXT_ITERATION'])})
  ])
});
function expectationMetric(spec={},cycle=1,fallback={}){
  const base=Math.max(0,Number(spec?.base??fallback.base??0));
  const every=Math.max(1,Math.floor(Number(spec?.stepEveryCycles??fallback.stepEveryCycles??1)||1));
  const rawMax=spec?.max??fallback.max??null;
  const value=base+Math.floor(Math.max(0,cycle-1)/every);
  const max=rawMax==null?null:Number(rawMax);
  return Number.isFinite(max)&&max>0?Math.min(max,value):value;
}
const ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE=new Map();
const ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE_MAX_ENTRIES=64;
function assetLibrarySourceSnapshot(repoRoot,relativePath=COMPANY_ASSET_LIBRARY_PATH){
  const assetLibraryPath=clean(relativePath)||COMPANY_ASSET_LIBRARY_PATH;
  const file=path.resolve(repoRoot,assetLibraryPath);
  let stat=null;
  try{stat=fs.statSync(file);}catch{}
  const cached=ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.get(file);
  if(cached&&cached.mtimeMs===(stat?.mtimeMs??null)&&cached.size===(stat?.size??0)){
    // Retain frequently used repository snapshots without retaining every transient checkout.
    ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.delete(file);
    ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.set(file,cached);
    return cached.snapshot;
  }
  const assetLibrary=readJson(file,null);
  const assets=Array.isArray(assetLibrary?.assets)?assetLibrary.assets:[];
  const families=[...new Set(assets.map(row=>clean(row?.family||row?.category).toUpperCase()).filter(Boolean))].sort();
  const snapshot=Object.freeze({
    present:Boolean(assetLibrary&&((Number(assetLibrary?.version)||0)>0||assets.length)),
    path:assetLibraryPath,
    version:Number(assetLibrary?.version||0),
    assetCount:assets.length,
    families:Object.freeze(families),
    familyCount:families.length
  });
  ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.delete(file);
  ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.set(file,Object.freeze({mtimeMs:stat?.mtimeMs??null,size:stat?.size??0,snapshot}));
  while(ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.size>ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE_MAX_ENTRIES){
    ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.delete(ASSET_LIBRARY_SOURCE_SNAPSHOT_CACHE.keys().next().value);
  }
  return snapshot;
}
export function resolveBuildUpIterationExpectation({repoRoot=process.cwd(),cycle=1,phase='BUILD_UP',focusPillar=''}={}){
  const level=Math.max(1,Math.floor(Number(cycle)||1));
  const document=readJson(path.join(repoRoot,AUTONOMOUS_CONTENT_EXPANSION_POLICY_PATH),{});
  const configured=document?.iterationExpectationEscalation;
  const policy=configured?.status==='ACTIVE'?configured:DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY;
  const fallbackGrowth=DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY.growth;
  const growth=policy?.growth||fallbackGrowth;
  const tiers=(Array.isArray(policy?.tiers)&&policy.tiers.length?policy.tiers:DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY.tiers)
    .map(row=>({...row,minCycle:Math.max(1,Math.floor(Number(row?.minCycle)||1))}))
    .sort((a,b)=>a.minCycle-b.minCycle);
  const tier=tiers.filter(row=>row.minCycle<=level).at(-1)||tiers[0];
  const detailDimensions=(Array.isArray(policy?.detailDimensions)&&policy.detailDimensions.length?policy.detailDimensions:DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY.detailDimensions)
    .map(clean).filter(Boolean);
  const minimumActiveDetailDimensions=expectationMetric(growth?.activeDetailDimensions,level,fallbackGrowth.activeDetailDimensions);
  const activeDetailDimensions=detailDimensions.slice(0,Math.min(detailDimensions.length,minimumActiveDetailDimensions));
  const minimumPlayerFacingProofs=expectationMetric(growth?.playerFacingProofs,level,fallbackGrowth.playerFacingProofs);
  const minimumConnectedContentBundles=expectationMetric(growth?.connectedContentBundles,level,fallbackGrowth.connectedContentBundles);
  const sourceCompositionDimensions=(Array.isArray(policy?.sourceCompositionDimensions)&&policy.sourceCompositionDimensions.length?policy.sourceCompositionDimensions:DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY.sourceCompositionDimensions)
    .map(clean).filter(Boolean);
  const minimumActiveSourceCompositionDimensions=expectationMetric(growth?.activeSourceCompositionDimensions,level,fallbackGrowth.activeSourceCompositionDimensions);
  const activeSourceCompositionDimensions=sourceCompositionDimensions.slice(0,Math.min(sourceCompositionDimensions.length,minimumActiveSourceCompositionDimensions));
  const sourceCompositionDepthLevel=expectationMetric(growth?.sourceCompositionDepthLevel,level,fallbackGrowth.sourceCompositionDepthLevel);
  const sourceParity=policy?.assetLibrarySourceParity||DEFAULT_BUILD_UP_ITERATION_EXPECTATION_POLICY.assetLibrarySourceParity;
  const assetLibrarySnapshot=assetLibrarySourceSnapshot(repoRoot,sourceParity?.libraryPath);
  // 공통 BUILD_UP만 적용한다. 고장 수리는 원인 우선으로 처리하고, F0~F9 순서는 변경하지 않는다.
  const minimumPlayableImprovements=Math.max(5,Math.floor(Number(policy?.allGamesGameplayImprovementContract?.minimumPerBuildUp)||5));
  const baseMinimumConnectedImprovements=expectationMetric(growth?.connectedImprovements,level,fallbackGrowth.connectedImprovements);
  const sourceCompositionConnectedFloor=assetLibrarySnapshot.present&&clean(sourceParity?.status||'ACTIVE').toUpperCase()==='ACTIVE'
    ?minimumActiveSourceCompositionDimensions
    :0;
  const minimumConnectedImprovements=Math.max(minimumPlayableImprovements,baseMinimumConnectedImprovements,sourceCompositionConnectedFloor);
  const repair=clean(phase).toUpperCase()==='REPAIR';
  const activeVisualAxes=VISUAL_ITERATION_AXES.slice(0,Math.min(VISUAL_ITERATION_AXES.length,level+1));
  const visualFocus=VISUAL_ITERATION_AXES[(level-1)%VISUAL_ITERATION_AXES.length];
  return Object.freeze({
    version:1,
    policySource:AUTONOMOUS_CONTENT_EXPANSION_POLICY_PATH,
    expectationLevel:level,
    cycle:level,
    tier:clean(tier?.id)||'FOUNDATION_COMPLETENESS',
    phase:clean(phase).toUpperCase()||'BUILD_UP',
    focusPillar:clean(focusPillar).toUpperCase()||'GENERAL',
    detailDepthLevel:expectationMetric(growth?.detailDepthLevel,level,fallbackGrowth.detailDepthLevel),
    minimumConnectedImprovements,
    minimumPlayableImprovements,
    playableImprovementVerification:'SOURCE_CONNECTED_IMPROVEMENT_TARGET_ONLY_UNTIL_EXACT_PLATFORM_PLAY_EVIDENCE',
    minimumMeaningfulDistinctAxes:expectationMetric(growth?.meaningfulDistinctAxes,level,fallbackGrowth.meaningfulDistinctAxes),
    minimumCrossSystemConnections:expectationMetric(growth?.crossSystemConnections,level,fallbackGrowth.crossSystemConnections),
    minimumActiveDetailDimensions,
    activeDetailDimensions:Object.freeze([...activeDetailDimensions]),
    minimumPlayerFacingProofs,
    minimumConnectedContentBundles,
    sourceCompositionDepthLevel,
    minimumActiveSourceCompositionDimensions,
    activeSourceCompositionDimensions:Object.freeze([...activeSourceCompositionDimensions]),
    sourceCompositionDepthUnbounded:true,
    visualIteration:Object.freeze({
      version:1, startsAt:'F0_EXISTING_SOURCE_BIND', continuesThrough:'F9_AND_VERIFIED_NEXT_BUILD_UP',
      depthLevel:expectationMetric(growth?.detailDepthLevel,level,fallbackGrowth.detailDepthLevel),
      currentFocus:visualFocus,activeAxes:Object.freeze([...activeVisualAxes]),
      namedAxesCompletedDoesNotStop:true,pixelArtOnlyIfGameStyleRequires:true,
      preserveGameplaySaveAuthority:true,runtimeProofUsesExistingStage:true
    }),
    assetLibraryPresent:assetLibrarySnapshot.present,
    assetLibraryPath:assetLibrarySnapshot.path,
    assetLibraryVersion:assetLibrarySnapshot.version,
    assetLibraryAssetCount:assetLibrarySnapshot.assetCount,
    assetLibraryFamilyCount:assetLibrarySnapshot.familyCount,
    assetLibraryFamilies:assetLibrarySnapshot.families,
    assetLibrarySourceParityRequired:assetLibrarySnapshot.present&&sourceParity?.sourceMustKeepPaceWithApplicableAssetCapability!==false,
    assetOnlySwapCountsAsEvolution:sourceParity?.assetOnlySwapCountsAsEvolution===true,
    sourceCompositionApplicabilityRule:sourceParity?.applicableOnly===false?'ALL_DIMENSIONS_REQUIRED':'APPLICABLE_OR_REASONED_NOT_APPLICABLE',
    qualitativeDetailDepthUnbounded:true,
    comparativeBaselineRequired:tier?.comparativeBaselineRequired===true,
    existingContentDeepeningRequired:tier?.existingContentDeepeningRequired===true,
    coherentContentExpansionRequired:!repair&&tier?.coherentContentExpansionRequired===true,
    midLateEndgameOrReplayDepthRequired:!repair&&tier?.midLateEndgameOrReplayDepthRequired===true,
    secondOrderDetailRequired:tier?.secondOrderDetailRequired===true,
    requiredPractices:Object.freeze([...(Array.isArray(tier?.requiredPractices)?tier.requiredPractices:[])].map(clean).filter(Boolean)),
    previousVerifiedQualityBecomesFloor:configured?.previousVerifiedQualityBecomesNewFloor!==false,
    verifiedOnlyAdvancesExpectation:configured?.verifiedOnlyAdvancesExpectation!==false,
    repairKeepsExpectation:repair,
    queueAmplificationForbidden:configured?.queueAmplificationForbidden!==false,
    newWorkflowForbidden:configured?.newWorkflowForbidden!==false,
    newStageForbidden:configured?.newStageForbidden!==false,
    detailDepthContinuesAfterNamedTiers:true,
    studioRequired:false,
    internalAuditCanPassWithoutStudio:true,
    runtimeEvidenceRule:'USE_EXISTING_CANONICAL_RUNTIME_EVIDENCE_WHEN_REQUIRED_BY_THAT_STAGE_ONLY'
  });
}
function buildUpIterationExpectationPrompt(expectation={}){
  const flags=[
    expectation.comparativeBaselineRequired?'PREVIOUS_VERIFIED_BASELINE_COMPARISON_REQUIRED':null,
    expectation.existingContentDeepeningRequired?'EXISTING_CONTENT_DEEPENING_REQUIRED':null,
    expectation.coherentContentExpansionRequired?'COHERENT_CONTENT_EXPANSION_REQUIRED':null,
    expectation.midLateEndgameOrReplayDepthRequired?'MID_LATE_ENDGAME_OR_REPLAY_DEPTH_REQUIRED':null,
    expectation.secondOrderDetailRequired?'SECOND_ORDER_DETAIL_REQUIRED':null,
    expectation.repairKeepsExpectation?'REPAIR_DOES_NOT_RESET_EXPECTATION':null
  ].filter(Boolean);
  return `[ITERATION_EXPECTATION_ESCALATION] level=${expectation.expectationLevel}; tier=${expectation.tier}; detailDepth=${expectation.detailDepthLevel}
이 반복의 품질 기준은 이전 verified baseline보다 낮아질 수 없다. 실패 수리는 같은 기대치 레벨을 유지하고, 성공한 반복만 다음 기대치를 올린다. 새 workflow/stage/queue/worker를 만들지 말고 기존 BUILD_UP 책임 작업 안에서 충족한다. 내부 품질 감사와 기대치 상승 자체에는 Roblox Studio가 필수가 아니다. Studio/실런타임 증거는 기존 canonical 단계가 원래 요구하는 경우에만 별도로 사용한다.
전 게임 플레이 개선: 매 기존 BUILD_UP 세대에서 최소 ${expectation.minimumPlayableImprovements}개의 서로 다른 실제 플레이 개선을 목표로 하고, 각각 게임 고유 플레이어 입력→상태 변화→화면/모션/소리 피드백→다음 선택을 기존 책임 소스 및 해당 플랫폼의 동일 후보 검증 증거로 연결한다. 파일 수정 횟수, 주석, UI 색/이름, 모델 교체만으로 실제 플레이 5개 완료로 세지 않는다. 장애 복구 단계는 기존 원인부터 수리하되 기대 수준을 낮추거나 무관한 신규 기능을 발명하지 않는다. F0~F9 검증 순서와 승인된 디자인·세이브·밸런스·서버 권한은 유지한다.
최소 요구: 연결된 개선 ${expectation.minimumConnectedImprovements}개, 의미상 차별화 축 ${expectation.minimumMeaningfulDistinctAxes}개, 교차 시스템 연결 ${expectation.minimumCrossSystemConnections}개, 연결형 콘텐츠 묶음 ${expectation.minimumConnectedContentBundles}개, 플레이어가 확인 가능한 전후 근거 ${expectation.minimumPlayerFacingProofs}개. 같은 QA/체크 재통과만 반복하거나 이름/색/수치 복제·마커/문서만 추가한 변경은 성장으로 계산하지 않는다.
디테일 렌즈: ${(expectation.activeDetailDimensions||[]).join(' | ')||'CORE_INTERACTION_RESPONSE'}. 활성 렌즈 수는 반복할수록 늘어나고, 전부 활성화된 뒤에도 detailDepth가 계속 올라가므로 같은 항목을 더 깊은 전환·예외·발견성·페이싱·인과관계 수준으로 심화한다.
표현 품질 제작: F0에서 실제 대상 플랫폼의 그래픽/움직임 기반을 만들고, 기존 F0~F9 이후 검증된 빌드를 시작점으로 다음 BUILD_UP을 반복한다. visual-depth=${expectation.visualIteration?.depthLevel}; focus=${expectation.visualIteration?.currentFocus}; active=${(expectation.visualIteration?.activeAxes||[]).join('|')}. 매 반복의 약한 실측 표현 축만 기존 책임 함수에서 개선하며 이전 PASS 품질을 떨어뜨리지 않는다. 픽셀은 승인된 픽셀 스타일에만 그리드·nearest·지역 타일 변화를, 3D는 맞는 원본 리그·메시·재질/조명을 개선한다. 몹 종별 idle/move/turn, 무기별 windup/impact/recoil/recovery, 적중 이벤트 한 번에 동기화된 VFX/SFX/카메라, 모바일 터치·프레임/메모리·실측 동일 장면 전후 비교를 확인한다. 값·저장·드롭·판정·권한 변경은 금지하며 별도 QA 단계/파이프라인은 추가하지 않는다.
소스 구성 성장: depth=${expectation.sourceCompositionDepthLevel}; 최소 ${(expectation.activeSourceCompositionDimensions||[]).length}/${expectation.minimumActiveSourceCompositionDimensions}개 축을 실제 책임 소스에서 연결한다. 활성 축=${(expectation.activeSourceCompositionDimensions||[]).join(' | ')||'CORE_LOOP_ORCHESTRATION'}. 내부 자산 라이브러리=${expectation.assetLibraryPresent?`v${expectation.assetLibraryVersion}, assets=${expectation.assetLibraryAssetCount}, families=${expectation.assetLibraryFamilyCount}`:'NOT_OBSERVED'}. 적용 가능한 고급 자산·UI·모션·VFX·컷신·인트로·로딩·메뉴 표현이 생기면 실제 전투/AI/월드 상태/퀘스트/보상/세션 전환/중후반 콘텐츠 흐름과 소스에서 연결한다. 자산만 교체하고 상태·타이밍·플레이어 판단·콘텐츠 네트워크가 그대로면 source evolution으로 계산하지 않는다. 모든 축 활성화 이후에도 sourceCompositionDepth는 계속 상승하며, 비적용 축은 이유가 있어야 한다.
필수 심화: ${expectation.requiredPractices.join(' | ')||'CURRENT_TIER_REQUIREMENTS'}.
추가 요구: ${flags.join(' | ')||'FOUNDATION_COMPLETENESS'}. 반복이 오래될수록 detailDepth 레벨은 계속 상승하며, 완성형 이후에는 기존 콘텐츠 심화와 연결형 콘텐츠 확장·중후반/리플레이 깊이·전환/예외/발견성/페이싱 같은 2차 디테일까지 이전 기준 위에 누적한다.`;
}
const GAME_LIFECYCLE_STATES=new Set(['ACTIVE','PAUSED','REBUILD','RETIRED','REMOVED','OWNER_STOPPED','STOPPED']);
export function gameLifecycleState(game={}){if(game.ownerDevelopmentStopped===true)return 'OWNER_STOPPED';const raw=clean(game.lifecycleState||game.lifecycle?.state||'ACTIVE').toUpperCase();return GAME_LIFECYCLE_STATES.has(raw)?raw:'ACTIVE';}
function lifecycleAllowsDevelopment(game={}){return ['ACTIVE','REBUILD'].includes(gameLifecycleState(game));}
function isProductionImplementationTask(item={}){return clean(item.department).toLowerCase()==='development'&&clean(item.type).toLowerCase()==='implementation';}
const HISTORICAL_MAINTENANCE_REGISTRY_PATH='company-learning/roblox-sustained-maintenance.json';
function historicalMaintenanceById(registry={}){
  return new Map((Array.isArray(registry.assets)?registry.assets:[])
    .filter(entry=>entry?.maintenanceEligible===true&&entry?.currentReleaseClaim===false&&clean(entry?.recoveryState)==='HISTORICAL_PUBLICATION_TARGET_VERIFIED')
    .map(entry=>[clean(entry.gameId),entry])
    .filter(([gameId])=>Boolean(gameId)));
}
function registeredHistoricalMaintenanceTask(item={},registryById=new Map()){
  const entry=registryById.get(clean(item.gameId));if(!entry)return false;
  const evidence=new Set((Array.isArray(item.evidence)?item.evidence:[]).map(clean));
  return item.postReleaseFocused===true
    &&item.packageLongWorkProtected===true
    &&clean(item.packageRole)==='implementation-owner'
    &&clean(item.target).toLowerCase()==='roblox'
    &&clean(item.releaseState).toLowerCase()==='development-confirmed'
    &&posix(item.sourceRoot)===posix(entry.sourceRoot)
    &&evidence.has('historical-deployment-recovery:yes')
    &&evidence.has('historical-current-release-claim:NO')
    &&evidence.has('maintenance-registry:'+HISTORICAL_MAINTENANCE_REGISTRY_PATH);
}
function verifiedFocusedReleaseTask(item={}){
  const evidence=new Set((Array.isArray(item.evidence)?item.evidence:[]).map(clean));
  const releaseKind=[...evidence].find(value=>value.startsWith('focus-release-kind:'))?.slice('focus-release-kind:'.length)||'';
  return item.postReleaseFocused===true
    &&clean(item.target).toLowerCase()==='roblox'
    &&clean(item.releaseState).toLowerCase()==='release-confirmed'
    &&evidence.has('post-release-focused:yes')
    &&['INTERNAL_PLATFORM_RELEASE','PUBLIC_RELEASE','LEGACY_PUBLIC_RELEASE'].includes(releaseKind);
}
function synchronizeQueueLifecycle(queueInput={},catalog={},historicalRegistry={},repoRoot=process.cwd()){
  // 오너가 중지한 게임은 과거 F0~F9 체크포인트·역사 배포 복구보다 우선한다.
  const stopped=new Set((catalog.ownerStoppedGameIds||[]).map(clean));
  for(const game of catalog.games||[])if(stopped.has(clean(game.id)))game.ownerDevelopmentStopped=true;
  const byId=catalogById(catalog),historicalById=historicalMaintenanceById(historicalRegistry),removed=permanentRemovalIds(catalog);
  const tasks=(Array.isArray(queueInput?.tasks)?queueInput.tasks:[]).map(item=>{
    if(!isProductionImplementationTask(item))return item;
    const gameId=clean(item.gameId);
    if(removed.has(gameId)){
      return{...item,status:'cancelled',blocker:'lifecycle-inactive:REMOVED_PERMANENTLY',reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null,lastOutcome:'CANCELLED_BY_OWNER_PERMANENT_REMOVAL',postReleaseFocused:false,historicalDeploymentRecovery:false,evidence:[...new Set([...(item.evidence||[]),'lifecycle-sync:REMOVED_PERMANENTLY','owner-permanent-removal:yes'])]};
    }
    const game=byId.get(gameId);
    if(!game&&registeredHistoricalMaintenanceTask(item,historicalById)){
      const recovered={...item,historicalDeploymentRecovery:true};
      if(clean(item.status).toLowerCase()==='cancelled'&&clean(item.blocker)==='lifecycle-inactive:MISSING_FROM_CATALOG'){
        return{...recovered,status:'queued',blocker:null,reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null,lastOutcome:null,evidence:[...new Set([...(item.evidence||[]),'lifecycle-sync:HISTORICAL_REGISTRY_ACTIVE','self-recovery:HISTORICAL_DEPLOYMENT_FLAG_RESTORED'])]};
      }
      return recovered;
    }
    if(!game||!lifecycleAllowsDevelopment(game)){
      const state=game?gameLifecycleState(game):'MISSING_FROM_CATALOG';
      // 소유자 중지는 잠금 대기나 유휴가 아니라 격리 취소다. 복구는 오너 명시 해제 후에만.
      if(state==='OWNER_STOPPED'||state==='STOPPED')return{
        ...item,status:'cancelled',blocker:'lifecycle-inactive:OWNER_STOPPED',
        reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null,
        lastOutcome:'CANCELLED_BY_OWNER_STOP',postReleaseFocused:false,historicalDeploymentRecovery:false,
        evidence:[...new Set([...(item.evidence||[]),'lifecycle-sync:OWNER_STOPPED'])]};
      if(item.status==='queued')return{...item,status:'cancelled',blocker:`lifecycle-inactive:${state}`,evidence:[...new Set([...(item.evidence||[]),`lifecycle-sync:${state}`])]};
      if(item.status==='running')return{...item,blocker:`lifecycle-stop-requested:${state}`,evidence:[...new Set([...(item.evidence||[]),`lifecycle-stop-requested:${state}`])]};
      return item;
    }
    const catalogReleaseState=stateFromCatalog(game);
    const focusedReleaseAuthority=verifiedFocusedReleaseTask(item);
    const currentReleaseState=focusedReleaseAuthority?'release-confirmed':catalogReleaseState;
    const currentAuthority=focusedReleaseAuthority
      ?'VERIFIED_INTERNAL_OR_PUBLIC_RELEASE'
      :(clean(game.productionClass).toUpperCase()||currentReleaseState.toUpperCase()||'OTHER');
    const currentStatus=clean(item.status).toLowerCase();
    const currentBlocker=clean(item.blocker);
    const itemEvidence=(item.evidence||[]).map(clean);
    const centralAuthorityCancellation=currentStatus==='cancelled'
      &&/^production-authority-inactive:/.test(currentBlocker)
      &&(clean(item.lastOutcome)==='CANCELLED_BY_CENTRAL_PRODUCTION_AUTHORITY'||itemEvidence.some(value=>value.startsWith('production-authority-sync:')));
    if(['release-confirmed','development-confirmed'].includes(currentReleaseState)&&centralAuthorityCancellation){
      return{
        ...item,
        releaseState:currentReleaseState,
        status:'queued',
        blocker:null,
        reservationId:null,
        reservationRunId:null,
        reservationRunAttempt:0,
        reservedAt:null,
        lastOutcome:'RESTORED_BY_CENTRAL_PRODUCTION_AUTHORITY',
        evidence:[...new Set([
          ...(item.evidence||[]),
          `production-authority-restored:${currentAuthority}`,
          `release-state:${currentReleaseState}`,
          `restored-from:${currentBlocker}`,
          'event-driven-resume:central-production-authority-restored'
        ])]
      };
    }
    // [집중개발 복구] 이전 카탈로그에서 영구 삭제로 취소됐지만 현재 정식 카탈로그와
    // 최신 오너 집중 플랫폼에서 재승인된 작업만 기존 체크포인트로 되돌린다.
    // 현재 영구 삭제 대상/보류 플랫폼/다른 플랫폼/일반 취소 작업은 복구하지 않는다.
    const focusedPolicy=centralPresentationPolicy(repoRoot);
    const canonicalSourceRoot=`${clean(item.target).toLowerCase()}-games/${gameId}`;
    const staleFocusedLifecycleCancellation=currentStatus==='cancelled'
      &&/^lifecycle-inactive:(?:REMOVED_PERMANENTLY|REMOVED|RETIRED|PAUSED|MISSING_FROM_CATALOG)$/.test(currentBlocker)
      &&['release-confirmed','development-confirmed'].includes(currentReleaseState)
      &&posix(item.sourceRoot)===canonicalSourceRoot
      &&!(focusedPolicy?.permanentProjectRemoval?.ids||[]).includes(gameId)
      &&focusedCaretakerProject({gameId,engine:clean(item.target).toLowerCase()},repoRoot)
      &&!ownerDevelopmentHeld(focusedPolicy,gameId,item.target,item);
    if(staleFocusedLifecycleCancellation){
      return{
        ...item,
        releaseState:currentReleaseState,
        status:'queued',
        blocker:null,
        reservationId:null,
        reservationRunId:null,
        reservationRunAttempt:0,
        reservedAt:null,
        lastOutcome:'RESTORED_BY_CURRENT_OWNER_FOCUS',
        evidence:[...new Set([
          ...(item.evidence||[]),
          'owner-focused-lifecycle-restored:current-catalog-and-platform',
          `restored-from:${currentBlocker}`,
          `release-state:${currentReleaseState}`
        ])]
      };
    }
    if(!['release-confirmed','development-confirmed'].includes(currentReleaseState)&&['queued','running','blocked'].includes(currentStatus)){
      return{
        ...item,
        status:'cancelled',
        blocker:`production-authority-inactive:${currentAuthority}`,
        reservationId:null,
        reservationRunId:null,
        reservationRunAttempt:0,
        reservedAt:null,
        lastOutcome:'CANCELLED_BY_CENTRAL_PRODUCTION_AUTHORITY',
        evidence:[...new Set([...(item.evidence||[]),`production-authority-sync:${currentAuthority}`])]
      };
    }
    return item;
  });
  return{...(queueInput||{}),tasks};
}

// Keep previously approved focused work resumable even when a reserve ingress
// skips the full global planner. This never creates new tasks or bypasses QA.
export function restoreApprovedOwnerFocusedCancelledTasks({queue={},catalog={},repoRoot=process.cwd()}={}){
  if(queue?.queueStorage)throw new Error('FOCUSED_LIFECYCLE_RECOVERY_REQUIRES_UNPACKED_QUEUE');
  const tasks=Array.isArray(queue?.tasks)?queue.tasks:[];
  const candidates=tasks.filter(item=>isProductionImplementationTask(item)
    &&clean(item.status).toLowerCase()==='cancelled'
    &&/^lifecycle-inactive:(?:REMOVED_PERMANENTLY|REMOVED|RETIRED|PAUSED|MISSING_FROM_CATALOG)$/.test(clean(item.blocker)));
  if(!candidates.length)return{queue,restored:0,taskIds:[]};
  const synchronized=synchronizeQueueLifecycle({tasks:candidates},catalog,{},repoRoot);
  const restoredById=new Map(synchronized.tasks
    .filter(item=>item.status==='queued'&&item.lastOutcome==='RESTORED_BY_CURRENT_OWNER_FOCUS')
    .map(item=>[item.id,item]));
  const updated=restoredById.size?{...queue,tasks:tasks.map(item=>restoredById.get(item.id)||item)}:queue;
  return{queue:updated,restored:restoredById.size,taskIds:[...restoredById.keys()]};
}

export function latestDevelopmentBaselineEvidence(gameId,repoRoot=process.cwd()){const id=clean(gameId),root=path.join(repoRoot,'design',id),missing={ready:false,reason:'DEVELOPMENT_BASELINE_REQUIRED',source:null,gate:null,policySource:CANONICAL_POLICY_PATH};if(!id||!fs.existsSync(root))return missing;const policy=readJson(path.join(repoRoot,CANONICAL_POLICY_PATH),null);if(policy&&(clean(policy.authority)!=='MACHINE_EXECUTION_CONTRACT'||clean(policy.machineSourceOfTruth)!==CANONICAL_POLICY_PATH||policy.humanDocumentRequired!==false))return{...missing,reason:'CENTRAL_MACHINE_POLICY_INVALID'};let dates=[];try{dates=fs.readdirSync(root,{withFileTypes:true}).filter(e=>e.isDirectory()&&/^\d{4}-\d{2}-\d{2}$/.test(e.name)).map(e=>e.name).sort().reverse();}catch{return missing;}for(const date of dates){const file=path.join(root,date,'cycle-status.json'),status=readJson(file,null),gate=status?.baselineGate;if(!gate||gate.state!=='DEVELOPMENT_BASELINE_READY'||gate.ready!==true)continue;const e=gate.evidence||{};if(e.webGameplay?.pass!==true||e.unityProject?.present!==true||e.unityTechnical?.pass!==true)continue;return{ready:true,reason:'DEVELOPMENT_BASELINE_READY',source:posix(path.relative(repoRoot,file)),gate,policySource:CANONICAL_POLICY_PATH,historicalPolicyDocument:clean(gate.policyDocument)||null};}return missing;}
function latestDevelopmentValidationStatus(gameId,repoRoot=process.cwd()){const id=clean(gameId),root=path.join(repoRoot,'design',id),missing={state:'MISSING',score:null,blockers:[],path:null,evidence:null};if(!id||!fs.existsSync(root))return missing;let dates=[];try{dates=fs.readdirSync(root,{withFileTypes:true}).filter(e=>e.isDirectory()&&/^\d{4}-\d{2}-\d{2}$/.test(e.name)).map(e=>e.name).sort().reverse();}catch{return missing;}for(const date of dates){for(const name of ['development-validation-status.json','cycle-status.json']){const file=path.join(root,date,name);if(!fs.existsSync(file))continue;const data=readJson(file,null);if(!data||clean(data.gameId)!==id)continue;const score=Number(data.webStrictScore??data?.evidence?.web?.webStrictScore);return{state:clean(data.state).toUpperCase()||'MISSING',score:Number.isFinite(score)?score:null,blockers:Array.isArray(data.blockers)?data.blockers.map(clean).filter(Boolean):[],path:posix(path.relative(repoRoot,file)),evidence:data?.evidence||null,nextAction:clean(data.nextAction)};}}return missing;}
function bottleneckRank(project={}){const v=project.developmentValidation||{},score=Number(v.score),state=clean(v.state).toUpperCase(),blockers=Array.isArray(v.blockers)?v.blockers:[];if(project.engine==='roblox'&&project.queueRobloxPostF9ContinuousEvolution===true)return 0;if(project.engine==='web'&&score>=80&&score<=88)return 0;if(blockers.length===1)return 1;if(project.engine==='web'&&project.releaseState==='development-confirmed'&&state==='MISSING')return 2;if(/REVALIDATION|RETURN_TO_WEB_DEVELOPMENT/.test(state))return 3;if(clean(project.lifecycleState).toUpperCase()==='REBUILD')return 4;return 5;}

export function collectProjects(status={},catalog={},repoRoot=process.cwd(),developmentQueue={}){catalog=discoverExistingRobloxGames(catalog,repoRoot).catalog;const stopped=new Set((catalog.ownerStoppedGameIds||[]).map(clean));for(const game of catalog.games||[])if(stopped.has(clean(game.id)))game.ownerDevelopmentStopped=true;const byId=catalogById(catalog),removed=permanentRemovalIds(catalog),rows=[];for(const project of Array.isArray(status.projects)?status.projects:[]){const id=clean(project.gameId),engine=engineFromProject(project),root=posix(project.robloxProjectPath||project.projectPath||project.source);if(!id||removed.has(id)||!engine||!root||clean(project.ownerDecision).toUpperCase()!=='PASS')continue;const game=byId.get(id);if(!game||!lifecycleAllowsDevelopment(game)||(engine==='web'&&webSourceRetiredInCatalog(game)))continue;const state=stateFromCatalog(game),developmentBaseline=state==='release-confirmed'&&engine==='unity'?latestDevelopmentBaselineEvidence(id,repoRoot):null,developmentValidation=latestDevelopmentValidationStatus(id,repoRoot);rows.push({...project,gameId:id,engine,projectPath:root,lifecycleState:gameLifecycleState(game),releaseState:state,existing:true,source:'company-status',developmentBaseline,developmentValidation});}
for(const item of Array.isArray(developmentQueue?.items)?developmentQueue.items:[]){
  const id=clean(item?.gameId),game=byId.get(id);
  if(!id||removed.has(id)||!game||!lifecycleAllowsDevelopment(game))continue;
  if(clean(item?.status).toUpperCase()!=='ACTIVE'||stateFromCatalog(game)!=='development-confirmed')continue;
  const executionEvidence=item?.executionEvidence&&typeof item.executionEvidence==='object'?item.executionEvidence:{};
  const executionPlatform=clean(executionEvidence.platform).toUpperCase();
  const executionRuntimeObserved=Object.hasOwn(executionEvidence,'runtimePassed');
  const queueRuntimePatch=executionRuntimeObserved?{
    queueRuntimeEvidencePlatform:executionPlatform||null,
    queueRuntimeObserved:true,
    queueRuntimePassed:executionEvidence.runtimePassed===true,
    queueRuntimeFailureStage:clean(executionEvidence.failureStage),
    queueRuntimeFailureSignature:clean(executionEvidence.failureSignature),
    queueRuntimeSourceRevision:clean(executionEvidence.sourceRevision),
    queueRuntimeSourceTreeSha:clean(executionEvidence.sourceTreeSha),
    queueRuntimeArtifactIdentity:clean(executionEvidence.artifactIdentity),
    queueRuntimeRootCauseVerified:executionEvidence.rootCauseVerified===true,
    queueRuntimeResponsibleSystem:clean(executionEvidence.responsibleSystem||executionEvidence.rootCauseSystem),
    queueRuntimeResponsibleFile:executionEvidence.rootCauseVerified===true
      ?posix(executionEvidence.responsibleFile||executionEvidence.rootCauseFile):'',
    queueRuntimeIndependentQaPassed:executionEvidence.independentQaPassed===true,
    queueRuntimeRegressionPassed:executionEvidence.regressionPassed===true
  }:{};
  const centralPolicy=centralPresentationPolicy(repoRoot)||{};
  const firstStagePolicy=centralPolicy?.unityWebFirstStage||{};
  const legacyUnityWebFirstStage=clean(firstStagePolicy?.status).toUpperCase()==='OWNER_DIRECT_LOCKED'
    &&clean(firstStagePolicy?.scope)==='FIRST_WEB_GAME_STAGE_ONLY'
    &&firstStagePolicy?.appliesToAllGames===true;
  const unityWebDevelopmentFloor=clean(firstStagePolicy?.status).toUpperCase()==='OWNER_DIRECT_LOCKED'
    &&clean(firstStagePolicy?.scope)==='UPPER_PLATFORM_PREDEVELOPMENT_FULL_DEVELOPMENT_QA_FLOOR'
    &&firstStagePolicy?.enabled!==false
    &&firstStagePolicy?.validationSurfaceOnly===false;
  const grandfatherIds=new Set((centralPolicy?.directNativeDualPlatformDevelopment?.upperPlatformAdmissionMigration?.grandfatherGameIds||[]).map(clean).filter(Boolean));
  const unityWebGrandfathered=unityWebDevelopmentFloor&&grandfatherIds.has(id)&&nativeUpperPlatformAlreadyStarted(item);
  const unityWebFirstStage=legacyUnityWebFirstStage||unityWebDevelopmentFloor;
  if(unityWebFirstStage){
    const root=`unity-games/${id}`;
    const existingUnity=rows.find(r=>r.gameId===id&&r.engine==='unity');
    const queuePatch={
      ...queueRuntimePatch,
      queueCurrentStep:clean(item?.currentStep),
      queueCanonicalState:clean(item?.canonicalState),
      queueRoutingBlockers:(Array.isArray(item?.routingBlockers)?item.routingBlockers:[]).map(clean).filter(Boolean).slice(0,4),
      queueVibeWebRequestedStage:clean(item?.vibeWebRequestedStage),
      queueVibeWebImplementationReason:clean(item?.vibeWebImplementationReason),
      queueStrictImplementationHardFailures:(Array.isArray(item?.strictImplementationHardFailures)?item.strictImplementationHardFailures:[]).map(clean).filter(Boolean).slice(0,6),
      queueWebValidationLastAttemptAt:clean(item?.webValidationLastAttemptAt),
      queueWebFinalContentDepthLastAttemptAt:clean(item?.webFinalContentDepthLastAttemptAt),
      firstStageUnityWeb:true,
      firstStageEngine:'UNITY_WEB',
      unityWebDevelopmentFloor:unityWebDevelopmentFloor,
      unityWebPolicyScope:clean(firstStagePolicy?.scope),
      upperPlatformReadinessRequired:unityWebDevelopmentFloor,
      postWebSelectedPlatform:clean(item?.selectedPlatform||item?.targetPlatform),
      companyDevelopmentQueueSource:true
    };
    if(existingUnity){
      Object.assign(existingUnity,queuePatch,{projectPath:root,releaseState:'development-confirmed'});
    }else rows.push({
      gameId:id,
      name:clean(item?.gameName||game?.name||id),
      engine:'unity',
      target:'unity',
      projectPath:root,
      lifecycleState:gameLifecycleState(game),
      existing:fs.existsSync(path.join(repoRoot,root,'ProjectSettings','ProjectVersion.txt')),
      releaseState:'development-confirmed',
      progress:Number(item?.progress||0),
      source:'company-development-queue-unity-web-first-stage',
      developmentBaseline:null,
      developmentValidation:latestDevelopmentValidationStatus(id,repoRoot),
      ...queuePatch
    });
    // 유니티 선행 개발은 유지하되 이미 실행된 로블록스의 복구 증거를 잃지 않는다.
    const existingRobloxRuntime=item?.robloxBuildOrPackagePassed===true
      &&/^[0-9a-f]{40}$/i.test(clean(item?.robloxSourceCommit))
      &&/^sha256:[0-9a-f]{64}$/i.test(clean(item?.robloxBuildArtifactIdentity))
      &&/^roblox-games\//.test(posix(item?.robloxProjectPath));
    // Roblox F0를 통과한 기존 소스는 Unity Web 3D 재개발과 독립적으로 계속 계획한다.
    // F0는 런타임 PASS가 아니므로 runtimeVerified로 승격하지 않는다.
    const robloxSourcePath=posix(item?.robloxProjectPath);
    const independentlyStartedRoblox=item?.robloxFoundationF0Passed===true
      &&/^roblox-games\/[a-zA-Z0-9._-]+$/.test(robloxSourcePath)
      &&fs.existsSync(path.join(repoRoot,robloxSourcePath));
    if(!existingRobloxRuntime&&!independentlyStartedRoblox)continue;
  }

  const queueTarget=clean(item?.selectedPlatform||item?.targetPlatform).toUpperCase();
  const queueRobloxRoot=posix(item?.robloxProjectPath||item?.targetSourcePaths?.ROBLOX||(queueTarget==='ROBLOX'?item?.targetSourcePath:''));
  if(queueTarget==='ROBLOX'||/^roblox-games\//.test(queueRobloxRoot)){
    const root=/^roblox-games\/[a-zA-Z0-9._-]+$/.test(queueRobloxRoot)?queueRobloxRoot:'roblox-games/'+id;
    const minimumDesign=latestVerifiedDesign(repoRoot,id)||latestMinimumDesign(repoRoot,id);
    let robloxDesignProfile={};
    if(minimumDesign?.record){
      try{robloxDesignProfile=robloxDesignProfileFromBaseline(minimumDesign.record);}
      catch{robloxDesignProfile={};}
    }
    const existingRoblox=rows.find(r=>r.gameId===id&&r.engine==='roblox');
    const executionEvidenceMatchesRoblox=!executionPlatform||executionPlatform==='ROBLOX';
    const runtimeObserved=(executionEvidenceMatchesRoblox&&executionRuntimeObserved)||item?.robloxRuntimePassed===true;
    const queueRobloxSourceCommit=clean(item?.robloxSourceCommit||(executionEvidenceMatchesRoblox?executionEvidence.sourceRevision:''));
    const queueRobloxQualityBuildUpSourceRevision=clean(item?.robloxQualityBuildUpSourceRevision);
    const queueRobloxQualityBuildUpRequested=Boolean(
      item?.robloxQualityBuildUpRequired===true
      &&queueRobloxQualityBuildUpSourceRevision
      &&queueRobloxQualityBuildUpSourceRevision===queueRobloxSourceCommit
    );
    // 패키징 전 자산 검수 실패에는 새 artifact가 없다.
    // source-reconcile의 canonical exact 판정을 그대로 사용해 이미 바뀐 게임 트리에 옛 수리를 재발행하지 않는다.
    const packageAssetFailure=item?.robloxQualityBuildUpEvidence;
    const packageAssetFailureRequested=queueRobloxQualityBuildUpRequested
      &&['roblox-package-asset-binding-failure','roblox-source-static-contract-failure'].includes(clean(packageAssetFailure?.authority));
    const liveRobloxSourceTreeSha=currentSourceTreeSha({repoRoot,sourcePath:root});
    const currentPackageAssetFailure=Boolean(
      packageAssetFailureRequested
      &&minimumDesign?.record
      &&liveRobloxSourceTreeSha
      &&hasCurrentRobloxPackageAssetRepair({
        item,
        assetLibrary:readJson(path.join(repoRoot,COMPANY_ASSET_LIBRARY_PATH),{}),
        baseline:minimumDesign.record,
        sourceTreeSha:liveRobloxSourceTreeSha
      })
    );
    const queueRobloxQualityBuildUpRequired=packageAssetFailureRequested
      ?currentPackageAssetFailure
      :queueRobloxQualityBuildUpRequested;
    const queuePatch={
      ...queueRuntimePatch,
      queueCurrentStep:clean(item?.currentStep),
      queueCanonicalState:clean(item?.canonicalState),
      queueRoutingBlockers:(Array.isArray(item?.routingBlockers)?item.routingBlockers:[]).map(clean).filter(Boolean).slice(0,8),
      queueRobloxFailureStage:clean(item?.robloxFailureStage||(executionEvidenceMatchesRoblox?executionEvidence.failureStage:'')),
      queueRobloxFailureSignature:clean(item?.robloxFailureSignature||(executionEvidenceMatchesRoblox?executionEvidence.failureSignature:'')),
      queueRobloxQualityBuildUpRequired,
      queueRobloxQualityBuildUpSourceRevision,
      queueRobloxQualityFailureClass:clean(item?.robloxQualityFailureClass),
      queueRobloxQualityFailureKinds:(Array.isArray(item?.robloxQualityBuildUpEvidence?.qualityFailureKinds)?item.robloxQualityBuildUpEvidence.qualityFailureKinds:[]).map(clean).filter(Boolean).slice(0,24),
      queueRobloxQualityBuildUpEvidence:queueRobloxQualityBuildUpRequired
        &&clean(item?.robloxQualityBuildUpEvidence?.sourceRevision)===queueRobloxSourceCommit
        &&(currentPackageAssetFailure||(
          clean(item?.robloxQualityBuildUpEvidence?.artifactIdentity)===clean(item?.robloxBuildArtifactIdentity)
          &&['roblox-official-studio-mcp-product-quality-failure','roblox-f9-gameplay-product-readiness-failure','roblox-f0-gameplay-product-readiness-failure'].includes(clean(item?.robloxQualityBuildUpEvidence?.authority))
        ))
        ?{
          sourceRevision:queueRobloxSourceCommit,
          artifactIdentity:currentPackageAssetFailure?null:clean(item.robloxBuildArtifactIdentity),
          ...(currentPackageAssetFailure?{
            assetThreshold:packageAssetFailure.assetThreshold,
            staticContract:packageAssetFailure.staticContract,
            assetRepairPolicy:packageAssetFailure.assetRepairPolicy,
            runtimeVerified:false,productionVerified:false
          }:{}),
          authority:item.robloxQualityBuildUpEvidence.authority,
          workflowRunId:Number(item.robloxQualityBuildUpEvidence.workflowRunId)||null,
          testedAt:clean(item.robloxQualityBuildUpEvidence.testedAt),
          repairSurfaces:(item.robloxQualityBuildUpEvidence.repairSurfaces||[]).map(clean).slice(0,24),
          qualityFailureDetails:(item.robloxQualityBuildUpEvidence.qualityFailureDetails||[]).slice(0,24).map(row=>({
            id:clean(row.id),repairSurface:clean(row.repairSurface),priority:clean(row.priority),
            hint:clean(row.hint).slice(0,500),observed:JSON.stringify(row.observed??{}).slice(0,4000)
          }))
        }:null,
      queueRobloxPublicReleaseFailureSignature:clean(item?.robloxPublicReleaseFailureSignature),
      queueRobloxPublicReleaseRuntimeObservationPending:item?.robloxPublicReleaseRuntimeObservationPending===true,
      queueRobloxSourceCommit,
      queueRobloxArtifactIdentity:clean(item?.robloxBuildArtifactIdentity||(executionEvidenceMatchesRoblox?executionEvidence.artifactIdentity:'')),
      queueRobloxRuntimeObserved:runtimeObserved,
      queueRobloxRuntimePassed:item?.robloxRuntimePassed===true||(executionEvidenceMatchesRoblox&&executionEvidence.runtimePassed===true),
      queueRobloxRootCauseVerified:executionEvidenceMatchesRoblox&&executionEvidence.rootCauseVerified===true,
      queueRobloxResponsibleSystem:executionEvidenceMatchesRoblox?clean(executionEvidence.responsibleSystem||executionEvidence.rootCauseSystem):'',
      queueRobloxResponsibleFile:executionEvidenceMatchesRoblox&&executionEvidence.rootCauseVerified===true
        ?posix(executionEvidence.responsibleFile||executionEvidence.rootCauseFile):'',
      queueRobloxIndependentQaPassed:item?.robloxIndependentQaPassed===true||(executionEvidenceMatchesRoblox&&executionEvidence.independentQaPassed===true),
      queueRobloxRegressionPassed:item?.robloxRegressionPassed===true||(executionEvidenceMatchesRoblox&&executionEvidence.regressionPassed===true),
      queueRobloxInternalReleaseReady:item?.robloxInternalReleaseReady===true,
      queueRobloxInternalReleaseVersion:Number(item?.robloxInternalReleaseEvidence?.versionNumber||0)||null,
      queueRobloxInternalReleaseSource:clean(item?.robloxInternalReleaseEvidence?.sourceRevision),
      queueRobloxInternalReleaseArtifact:clean(item?.robloxInternalReleaseEvidence?.artifactIdentity),
      queueRobloxFinalReviewPassed:item?.robloxFinalReviewPassed===true,
      queueRobloxFinalReviewPassedAt:clean(item?.robloxFinalReviewPassedAt),
      queueRobloxF9SourceRevision:clean(item?.robloxF9ReleaseRegressionEvidence?.sourceRevision),
      queueRobloxF9ArtifactIdentity:clean(item?.robloxF9ReleaseRegressionEvidence?.artifactIdentity),
      queueRobloxPostF9ContinuousEvolution:Boolean(
        item?.robloxFinalReviewPassed===true
        &&['POST_F9_CONTINUOUS_EVOLUTION','F9_VERIFIED_DEVELOPMENT_CONTINUOUS_EVOLUTION'].includes(clean(item?.currentStep||item?.canonicalState).toUpperCase())
        &&clean(item?.robloxF9ReleaseRegressionEvidence?.sourceRevision)
        &&clean(item?.robloxF9ReleaseRegressionEvidence?.sourceRevision)===queueRobloxSourceCommit
      ),
      genre:clean(robloxDesignProfile.genre),
      subgenre:clean(robloxDesignProfile.subgenre),
      playMode:clean(robloxDesignProfile.playMode),
      designAxes:robloxDesignProfile.designAxes,
      styleLock:robloxDesignProfile.styleLock,
      robloxDesignProfileSource:minimumDesign?.file||null,
      companyDevelopmentQueueSource:true
    };
    if(existingRoblox)Object.assign(existingRoblox,queuePatch,{projectPath:root,releaseState:'development-confirmed'});
    else rows.push({gameId:id,name:clean(item?.gameName||game?.name||id),engine:'roblox',target:'roblox',projectPath:root,lifecycleState:gameLifecycleState(game),existing:fs.existsSync(path.join(repoRoot,root)),releaseState:'development-confirmed',progress:Number(item?.progress||0),source:'company-development-queue-roblox',developmentBaseline:null,...queuePatch});
    continue;
  }
  const queueUnrealRoot=posix(
    item?.uefnProjectPath||item?.fortniteUefnProjectPath||item?.unrealProjectPath||
    item?.targetSourcePaths?.FORTNITE_UEFN||item?.targetSourcePaths?.UEFN||item?.targetSourcePaths?.UNREAL||
    (['FORTNITE_UEFN','UEFN','UNREAL'].includes(queueTarget)?item?.targetSourcePath:'')
  );
  if(['FORTNITE_UEFN','UEFN','UNREAL'].includes(queueTarget)||/^(?:uefn-games|unreal-games)\//.test(queueUnrealRoot)){
    const root=/^(?:uefn-games|unreal-games)\/[a-zA-Z0-9._-]+$/.test(queueUnrealRoot)?queueUnrealRoot:'uefn-games/'+id;
    const existingUnreal=rows.find(r=>r.gameId===id&&r.engine==='unreal');
    const queuePatch={
      ...queueRuntimePatch,
      queueCurrentStep:clean(item?.currentStep),
      queueCanonicalState:clean(item?.canonicalState),
      queueRoutingBlockers:(Array.isArray(item?.routingBlockers)?item.routingBlockers:[]).map(clean).filter(Boolean).slice(0,8),
      companyDevelopmentQueueSource:true
    };
    if(existingUnreal)Object.assign(existingUnreal,queuePatch,{projectPath:root,target:'fortnite-uefn',releaseState:'development-confirmed'});
    else rows.push({
      gameId:id,name:clean(item?.gameName||game?.name||id),engine:'unreal',target:'fortnite-uefn',projectPath:root,
      lifecycleState:gameLifecycleState(game),existing:fs.existsSync(path.join(repoRoot,root)),releaseState:'development-confirmed',
      progress:Number(item?.progress||0),source:'company-development-queue-fortnite-uefn',developmentBaseline:null,
      developmentValidation:latestDevelopmentValidationStatus(id,repoRoot),...queuePatch
    });
    continue;
  }
  // [웹게임] 폐기된 구형 웹 경로는 다시 생성하지 않고, 동일 게임의 네이티브 경로는 보존한다.
  if(webSourceRetiredInCatalog(game))continue;
  const webRuntimePatch=executionPlatform==='WEB'?{...queueRuntimePatch,
    queueRuntimePlaytestFinding:clean(executionEvidence.playtestFinding),
    queueRuntimeResponsibleSource:posix(executionEvidence.responsibleSource)}:{};
  const existingWeb=rows.find(r=>r.gameId===id&&r.engine==='web');
  if(existingWeb){
    Object.assign(existingWeb,webRuntimePatch);
    existingWeb.queueCurrentStep=clean(item?.currentStep);
    existingWeb.queueCanonicalState=clean(item?.canonicalState);
    existingWeb.queueRoutingBlockers=(Array.isArray(item?.routingBlockers)?item.routingBlockers:[]).map(clean).filter(Boolean).slice(0,4);
    existingWeb.queueVibeWebRequestedStage=clean(item?.vibeWebRequestedStage);
    existingWeb.queueVibeWebImplementationReason=clean(item?.vibeWebImplementationReason);
    existingWeb.queueStrictImplementationHardFailures=(Array.isArray(item?.strictImplementationHardFailures)?item.strictImplementationHardFailures:[]).map(clean).filter(Boolean).slice(0,6);
    existingWeb.queueWebValidationLastAttemptAt=clean(item?.webValidationLastAttemptAt);
    existingWeb.queueWebFinalContentDepthLastAttemptAt=clean(item?.webFinalContentDepthLastAttemptAt);
    existingWeb.ownerPreservationPresentationUpgrade=item?.ownerPreservationPresentationUpgrade===true;
    existingWeb.presentationFirstPass=clean(item?.presentationFirstPass);
    existingWeb.companyDevelopmentQueueSource=true;
    continue;
  }
  const root=posix(item?.webSourcePath||item?.sourcePath||`web-games/${id}`);
  if(!/^web-games\/[a-zA-Z0-9._-]+$/.test(root))continue;
  rows.push({
    gameId:id,
    name:clean(item?.gameName||game?.name||id),
    engine:'web',
    target:'web',
    projectPath:root,
    lifecycleState:gameLifecycleState(game),
    existing:fs.existsSync(path.join(repoRoot,root,'index.html')),
    releaseState:'development-confirmed',
    progress:Number(item?.progress||0),
    source:'company-development-queue',
    ...webRuntimePatch,
    developmentBaseline:null,
    developmentValidation:latestDevelopmentValidationStatus(id,repoRoot),
    queueCurrentStep:clean(item?.currentStep),
    queueCanonicalState:clean(item?.canonicalState),
    queueRoutingBlockers:(Array.isArray(item?.routingBlockers)?item.routingBlockers:[]).map(clean).filter(Boolean).slice(0,4),
    queueVibeWebRequestedStage:clean(item?.vibeWebRequestedStage),
    queueVibeWebImplementationReason:clean(item?.vibeWebImplementationReason),
    queueStrictImplementationHardFailures:(Array.isArray(item?.strictImplementationHardFailures)?item.strictImplementationHardFailures:[]).map(clean).filter(Boolean).slice(0,6),
    queueWebValidationLastAttemptAt:clean(item?.webValidationLastAttemptAt),
    queueWebFinalContentDepthLastAttemptAt:clean(item?.webFinalContentDepthLastAttemptAt),
    ownerPreservationPresentationUpgrade:item?.ownerPreservationPresentationUpgrade===true,
    presentationFirstPass:clean(item?.presentationFirstPass)
  });
}
for(const game of Array.isArray(catalog.games)?catalog.games:[]){
  const id=clean(game.id);
  if(removed.has(id)||!lifecycleAllowsDevelopment(game))continue;
  const state=stateFromCatalog(game);
  const eligibleProduction=['release-confirmed','development-confirmed'].includes(state);

  const robloxRoot=robloxRootFromCatalog(game);
  if(id&&eligibleProduction&&robloxRoot&&fs.existsSync(path.join(repoRoot,robloxRoot))&&!rows.some(r=>r.gameId===id&&r.engine==='roblox')){
    rows.push({gameId:id,name:clean(game.name),engine:'roblox',target:'roblox',projectPath:robloxRoot,lifecycleState:gameLifecycleState(game),existing:true,releaseState:state,progress:0,source:'game-catalog',developmentBaseline:null});
  }

  const unityRoot=unityRootFromCatalog(game);
  const unityProjectExists=id&&unityRoot&&fs.existsSync(path.join(repoRoot,unityRoot,'ProjectSettings','ProjectVersion.txt'));
  const unityWebAlreadyPresent=rows.some(r=>r.gameId===id&&r.engine==='unity'&&r.firstStageUnityWeb===true);
  if(id&&eligibleProduction&&unityProjectExists&&!unityWebAlreadyPresent){
    rows.push({
      gameId:id,
      name:clean(game.name),
      engine:'unity',
      target:'unity',
      projectPath:unityRoot,
      lifecycleState:gameLifecycleState(game),
      existing:true,
      releaseState:state,
      progress:0,
      source:'game-catalog-existing-unity-web-backfill',
      developmentBaseline:null,
      developmentValidation:latestDevelopmentValidationStatus(id,repoRoot),
      firstStageUnityWeb:true,
      firstStageEngine:'UNITY_WEB',
      unityWebDevelopmentFloor:true,
      existingHolisticBackfillCatalog:true
    });
  }

  const unrealRoot=uefnRootFromCatalog(game);
  if(id&&eligibleProduction&&unrealRoot&&fs.existsSync(path.join(repoRoot,unrealRoot))&&!rows.some(r=>r.gameId===id&&r.engine==='unreal')){
    rows.push({gameId:id,name:clean(game.name),engine:'unreal',target:'fortnite-uefn',projectPath:unrealRoot,lifecycleState:gameLifecycleState(game),existing:true,releaseState:state,progress:0,source:'game-catalog',developmentBaseline:null,developmentValidation:latestDevelopmentValidationStatus(id,repoRoot)});
  }

  if(webSourceRetiredInCatalog(game))continue;
  const explicitWebRoot=webRootFromCatalog(game);
  const recentOwnerWebRoot=id&&game.ownerDirectWebUpload===true&&fs.existsSync(path.join(repoRoot,`web-games/${id}`))?`web-games/${id}`:null;
  const root=explicitWebRoot||recentOwnerWebRoot;
  // Normal HTML/JS sources start in DESIGN_ONLY, then enter WebGL 3D F0 only
  // after canonical verified design. Never treat intake as a playable F9 release.
  const generalWebSourceIntake=game.ownerWebIntakeEngine==='HTML_CSS_JAVASCRIPT'
    &&game.web3dRedevelopmentRequired===true
    &&clean(game.ownerWebSourceState)==='WEB_SOURCE_DEVELOPMENT_PENDING_QA';
  const verifiedGeneralWebDesign=generalWebSourceIntake&&Boolean(latestVerifiedDesign(repoRoot,id));
  const developmentWebEligible=state==='development-confirmed'||verifiedGeneralWebDesign,publishedWebEligible=game.homepageWebPlayable===true;
  const ownerRecentWebPriority=Boolean(
    developmentWebEligible
    &&recentOwnerWebRoot
    &&game.webDevelopmentResetRequired===true
    &&game.homepageWebPlayable!==true
  );
  if(!id||!root||(!fs.existsSync(path.join(repoRoot,root,'index.html'))&&game.hasWebArchive!==true)
    ||(!developmentWebEligible&&!publishedWebEligible))continue;
  if(rows.some(r=>r.gameId===id&&r.engine==='web'))continue;
  const exists=fs.existsSync(path.join(repoRoot,root));
  rows.push({
    gameId:id,name:clean(game.name),engine:'web',target:'web',projectPath:root,lifecycleState:gameLifecycleState(game),existing:exists,
    releaseState:state,progress:0,source:'game-catalog',developmentBaseline:null,developmentValidation:latestDevelopmentValidationStatus(id,repoRoot),
    ownerRecentWebPriority,
    ownerRecentWebPriorityReason:ownerRecentWebPriority?'RECENT_OWNER_WEB_SOURCE_AWAITING_FIRST_PLAYABLE_DEPLOY':null,
    generalWebSourceIntake,
    verifiedGeneralWebDesign,
    web3dRedevelopmentRequired:generalWebSourceIntake,
    targetWebEngine:generalWebSourceIntake?'HTML_CSS_JAVASCRIPT_WEBGL':'EXISTING_WEB',
    ownerWebSourceRevision:clean(game.ownerWebSourceRevision)
  });
}
// 기존 테스터 기록에서 웹 자신의 현재 Git 트리와 일치하는 실제 플레이 관측만 연결한다.
for(const project of rows){
  if(project.engine!=='web')continue;
  const observed=(developmentQueue.webPlaytestObservations||[]).find(row=>row.gameId===project.gameId&&row.target==='web');
  if(!observed||observed.sourceRoot!==project.projectPath||observed.runtimeObserved!==true
    ||! /^[a-f0-9]{40}$/.test(clean(observed.sourceTreeSha))
    ||currentSourceTreeSha({repoRoot,sourcePath:project.projectPath})!==observed.sourceTreeSha
    ||! /^[a-f0-9]{40}$/.test(clean(observed.sharedSourceTrees?.assets))
    ||Object.entries(observed.sharedSourceTrees).some(([root,tree])=>!['assets','multiplayer','web-games/_shared'].includes(root)
      ||currentSourceTreeSha({repoRoot,sourcePath:root})!==tree))continue;
  Object.assign(project,{queueRuntimeEvidencePlatform:'WEB',queueRuntimeObserved:true,
    queueRuntimePassed:observed.runtimePassed===true,queueRuntimeSourceRevision:clean(observed.sourceRevision),
    queueRuntimeFailureStage:observed.runtimePassed===true?'':clean(observed.failureStage),
    queueRuntimeFailureSignature:observed.runtimePassed===true?'':clean(observed.failureSignature),
    queueRuntimePlaytestFinding:clean(observed.failureSignature),queueRuntimeIndependentQaPassed:false,
    queueRuntimeRegressionPassed:false});
}
const ownerPolicy=centralPresentationPolicy(repoRoot)||{};
const enrichedRows=rows.map(project=>{
  const game=byId.get(clean(project.gameId))||{};
  if(!ownerResumableCatalogGame(game))return project;
  return{
    ...project,
    ownerResumableBuildUp:true,
    ownerResumableBuildUpReason:clean(game.developmentHandling)||clean(game.lifecycleReason)||'OWNER_DIRECT_EXISTING_GAME'
  };
});
// Unity Web 개발은 Unity Android 보류와 별개다. 같은 프로젝트의 WebGL 3D 작업 증거를 정책 게이트에 전달한다.
return enrichedRows.filter(project=>!ownerDevelopmentHeld(ownerPolicy,project.gameId,project.engine,{
  ...project,
  unityWebDevelopment:project.firstStageUnityWeb===true
}));
}
function ownerResumableCatalogGame(game={}){
  const handling=clean(game.developmentHandling).toUpperCase();
  const lifecycleReason=clean(game.lifecycleReason).toUpperCase();
  const productionState=stateFromCatalog(game);
  return lifecycleAllowsDevelopment(game)
    &&['development-confirmed','release-confirmed'].includes(productionState)
    &&(game.ownerDirectWebUpload===true||handling.startsWith('OWNER_DIRECT')||lifecycleReason.startsWith('OWNER_DIRECT'));
}
function focusedCaretakerPolicy(repoRoot=process.cwd()){
  const policy=centralPresentationPolicy(repoRoot)?.developmentLifecycleMachine?.focusedDevelopmentCaretakers||{};
  // [오너 집중 개발] 최신 중앙정책의 목표·최대 슬롯을 그대로 검증한다. 과거 고정 슬롯 수로 재해석하지 않는다.
  // 지정된 게임만 원래 승인된 플랫폼으로 작업하고 미배정 슬롯을 임의로 채우지 않는다.
  const selectedIds=Array.isArray(policy.ownerFocusedGameIds)?policy.ownerFocusedGameIds:[];
  const target=Number(policy.targetFocusedGames),max=Number(policy.maxFocusedGames);
  if(policy.enabled===true&&policy.completionPursuit?.enabled===true
    &&(!Number.isSafeInteger(target)||!Number.isSafeInteger(max)||target<1||max<target
      ||selectedIds.length<1||selectedIds.length>target||selectedIds.length>max
      ||new Set(selectedIds).size!==selectedIds.length))
    throw new Error('FOCUSED_BUILD_COMPLETION_OWNER_SELECTION_INVALID');
  const platforms=policy.ownerFocusedGamePlatforms||{};
  const ownerIds=new Set((Array.isArray(policy.ownerFocusedGameIds)?policy.ownerFocusedGameIds:[]).map(clean).filter(Boolean));
  if(policy.enabled===true&&policy.focusScope==='OWNER_EXACT_GAME_AND_PLATFORM_ONLY'){
    if(Object.keys(platforms).length!==ownerIds.size
      ||[...ownerIds].some(id=>!['ROBLOX','WEB'].includes(clean(platforms[id]).toUpperCase())))
      throw new Error('FOCUSED_GAME_PLATFORM_MAPPING_INCOMPLETE');
  }
  return{
    enabled:policy.enabled===true,
    ownerIds,
    platformByGame:platforms,
    exactPlatformScope:policy.focusScope==='OWNER_EXACT_GAME_AND_PLATFORM_ONLY',
    includeAllReleaseConfirmed:policy.includeAllReleaseConfirmed===true,
    completionPursuit:policy.completionPursuit?.enabled===true?policy.completionPursuit:null
  };
}
export function focusedCaretakerProject(project={},repoRoot=process.cwd()){
  const policy=focusedCaretakerPolicy(repoRoot);
  if(!policy.enabled)return false;
  const id=clean(project.gameId),engine=clean(project.engine).toUpperCase();
  if(policy.ownerIds.has(id)){
    if(!policy.exactPlatformScope)return true; // Existing isolated legacy tests may omit the new platform map.
    return policy.platformByGame[id]===engine;
  }
  return !policy.exactPlatformScope&&policy.includeAllReleaseConfirmed&&clean(project.releaseState).toLowerCase()==='release-confirmed';
}
export function projectSort(a,b){
  const focus=(b.ownerFocusedCaretaker===true?1:0)-(a.ownerFocusedCaretaker===true?1:0);if(focus)return focus;
  const ownerResume=(b.ownerResumableBuildUp===true?1:0)-(a.ownerResumableBuildUp===true?1:0);if(ownerResume)return ownerResume;
  const bottleneck=bottleneckRank(a)-bottleneckRank(b);if(bottleneck)return bottleneck;
  const engine=(ENGINE_RANK[a.engine]??9)-(ENGINE_RANK[b.engine]??9);if(engine)return engine;
  const release=(RELEASE_RANK[a.releaseState]??9)-(RELEASE_RANK[b.releaseState]??9);if(release)return release;
  if(a.engine==='web'&&b.engine==='web'){
    const recentWeb=(b.ownerRecentWebPriority===true?1:0)-(a.ownerRecentWebPriority===true?1:0);
    if(recentWeb)return recentWeb;
  }
  return Number(b.progress||0)-Number(a.progress||0)||a.gameId.localeCompare(b.gameId);
}
// 완성도/실제 처리율 기반 웹 개발 동시성: 기존 owner cap을 넘기지 않고,
// 아직 실행 중인 작업을 취소하지 않으며 다음 빈 슬롯 보충만 조절한다.
export function adaptiveWebDevelopmentTarget({maxTarget=0,projects=[],runnerPressure={}}={}){
  const ceiling=Math.max(0,Math.floor(Number(maxTarget)||0));
  if(!ceiling)return 0;
  const eligible=(Array.isArray(projects)?projects:[]).filter(project=>project?.engine==='web'
    &&project?.releaseState==='development-confirmed');
  if(!eligible.length)return 0;
  const closeout=eligible.filter(project=>{
    const v=project.developmentValidation||{};
    const score=v.score===null||v.score===undefined||v.score===''?NaN:Number(v.score);
    const state=clean(v.state).toUpperCase();
    return Number.isFinite(score)&&score>=89
      &&['PASS','VERIFIED','COMPLETED','COMPLETE'].includes(state)
      &&Array.isArray(v.blockers)&&v.blockers.length===0;
  }).length;
  // QA가 확인한 준완성 게임은 새 기능 슬롯 대신 검증/마무리로 전환한다.
  // 완성도 정보가 없으면 완료로 추측하지 않고 작업 미완료로 계산한다.
  const incomplete=eligible.length-closeout;
  const base=Math.max(Math.min(2,eligible.length),2+Math.ceil(Math.sqrt(incomplete)));
  // Keep the owner's two-distinct-game floor visible as a shortfall when only one eligible game remains.
  let target=Math.min(ceiling,Math.max(Math.min(2,ceiling),Math.min(eligible.length,base)));
  const telemetry=runnerPressure?.lastTelemetry||runnerPressure||{};
  const checkedAt=Date.parse(String(runnerPressure?.lastUpdatedAt||''));
  const fresh=!Number.isFinite(checkedAt)||Date.now()-checkedAt<=30*60*1000;
  if(fresh){
    const level=clean(telemetry.pressureLevel).toUpperCase();
    const failure=Number(telemetry.failureRatePct);
    if(level==='SEVERE'||(Number.isFinite(failure)&&failure>=80))target=Math.min(target,4);
    else if(level==='HIGH'||(Number.isFinite(failure)&&failure>=40))target=Math.min(target,6);
  }
  return Math.max(1,target);
}
// [중앙정책] 동기식 기획 1회 동안만 같은 main 정책 스냅샷을 공유한다.
let activePlanningPolicySnapshot=null;
function centralPresentationPolicy(repoRoot=process.cwd()){
  const file=path.resolve(repoRoot,CANONICAL_POLICY_PATH);
  if(activePlanningPolicySnapshot?.file===file)return activePlanningPolicySnapshot.value;
  return readJson(file,{});
}
// [오너 2026-10-30] 기존 게임 전체의 체력·공격·보상·밸런스·전투·전술 AI 등
// 게임플레이 품질 개선을 명시적으로 지시함. 중앙 권한의 "오너가 명시할 때만" 규칙을 유지하며
// 유효한 같은 게임 설계와 기존 개발 허용 플랫폼에 한하여 작업 후보를 생성한다.
const GAMEPLAY_OWNER_IMPROVEMENT_DIRECTIVE='OWNER_DIRECTIVE_2026-10-30_ALL_AUTHORIZED_VIBE_GAMES';
function ownerGameplayImprovementScope(repoRoot,project,designContext,focus){
  const policy=centralPresentationPolicy(repoRoot);
  const platform=clean(project?.engine).toUpperCase();
  const game=clean(project?.gameId);
  return Boolean(designContext&&clean(designContext.file)&&game
    &&['CORE_FUN','PROGRESSION'].includes(focus)
    &&['WEB','ROBLOX'].includes(platform)
    &&policy.status==='OWNER_DIRECT_LOCKED'
    &&policy.developmentAccess?.[platform]==='ALWAYS_ALLOWED'
    &&policy.ownerActiveDevelopmentScope20261009?.activeTargets?.includes(platform)
    &&policy.fixedAutonomousDevelopmentOperatingContract?.ownerRequestedVibeOneShotPatch?.preservation?.existingGameBalanceOrContentMayChangeOnlyByOwnerDirection===true
    &&policy.ownerCanonicalRules?.ownerExclusiveDevelopment?.rules?.existingGameplaySaveProgressionBalanceAndMultiplayerSemanticsMustBePreservedUnlessOwnerExplicitlyChangesThem===true
    &&project.ownerDevelopmentHold!==true&&project.ownerDevelopmentStopped!==true);
}

function assetProductionEnabled(repoRoot=process.cwd()){
  const policy=centralPresentationPolicy(repoRoot),contract=policy?.assetProductionParallelContract||{};
  return contract?.enabled===true;
}
function isAssetProductionPilot(project={},repoRoot=process.cwd()){
  const policy=centralPresentationPolicy(repoRoot),contract=policy?.assetProductionParallelContract||{},first=contract?.firstAdoption||{};
  return contract?.enabled===true&&clean(first.gameId)===clean(project.gameId)&&['unity','roblox','web'].includes(clean(project.engine).toLowerCase());
}
function isWeatherPresentationPilot(project={},repoRoot=process.cwd()){
  const policy=centralPresentationPolicy(repoRoot),contract=policy?.weatherPresentationContract||{},first=contract?.firstAdoption||{};
  return contract?.enabled===true&&clean(first.gameId)===clean(project.gameId)&&['unity','roblox','web'].includes(clean(project.engine).toLowerCase());
}
function isAutonomousProductionTarget(project={},repoRoot=process.cwd()){
  // [오너 웹 자동개발 중지] 기존 웹게임의 수동 수정 권한은 건드리지 않고 자율 기획만 제외한다.
  if(project.engine==='web'&&process.env.VIBE2_WEB_AUTO_DEV_DISABLED==='1')return false;
  const policy=centralPresentationPolicy(repoRoot);
  const ownerScope=resolveActiveOwnerPolicy(policy,{allowMissing:true});
  if(policy?.status==='OWNER_DIRECT_LOCKED'&&!ownerScope)throw new Error('VIBE2_APPROVED_OWNER_SCOPE_REQUIRED');
  const access=ownerScope?.effectiveDevelopmentAccess||policy?.developmentAccess||{};
  if(project.engine==='roblox')return access.ROBLOX!=='OWNER_HOLD'&&['release-confirmed','development-confirmed'].includes(project.releaseState);
  if(project.engine==='unity'){
    // Owner-held Unity cannot consume native production slots, including legacy Unity Web first stage.
    if(access.UNITY==='OWNER_HOLD'||(project.firstStageUnityWeb===true&&access.UNITY_WEB==='OWNER_HOLD'))return false;
    if(project.firstStageUnityWeb===true&&project.existingHolisticBackfillCatalog===true)return['release-confirmed','development-confirmed'].includes(project.releaseState);
    if(project.releaseState==='development-confirmed'&&project.firstStageUnityWeb===true)return true;
    return false; // Android owner hold: do not generate new native work.
  }
  if(project.engine==='unreal'){if(access.FORTNITE_UEFN==='OWNER_HOLD'||policy?.fortniteUefn?.developmentExecutionAllowed!==true)return false;return['release-confirmed','development-confirmed'].includes(project.releaseState);}
  if(project.releaseState==='development-confirmed'){
    if(project.engine!=='web')return false;
    // 승인된 최신 소유자 지시가 있으면 이전 필드/원시 권한은 개발 슬롯을 열 수 없다.
    if(!ownerScope)return true; // 격리된 레거시 설계 fixture; 실제 검증된 예약에는 ownerScope 필수.
    return access.WEB==='ALWAYS_ALLOWED'&&ownerScope.activeTargets.includes('WEB');
  }
  return false;
}
function sourceFile(root,relative){return path.join(root,...posix(relative).split('/'));}
function readText(file){try{return fs.readFileSync(file,'utf8');}catch{return'';}}
function hasTask(queue,id){return queue.tasks.some(item=>item.id===id);}
function taskVerified(queue,id){return queue.tasks.some(item=>item.id===id&&clean(item.status).toLowerCase()==='verified');}
function nextCausalGenerationId(queue,basePrefix){
  const prefix=`${basePrefix}-v`;
  const rows=(queue.tasks||[]).map(item=>{
    const id=clean(item.id);
    if(!id.startsWith(prefix))return null;
    const versionText=id.slice(prefix.length);
    if(!/^\d+$/.test(versionText))return null;
    return{item,version:Number(versionText)};
  }).filter(Boolean).sort((a,b)=>a.version-b.version);
  if(!rows.length)return `${basePrefix}-v1`;
  const latest=rows[rows.length-1];
  const status=clean(latest.item.status).toLowerCase();
  if(['queued','running'].includes(status))return null;
  return `${basePrefix}-v${latest.version+1}`;
}
function activeTasks(queue){return queue.tasks.filter(item=>['queued','running'].includes(clean(item.status).toLowerCase()));}
function isDevelopmentImplementation(item={}){return clean(item.department).toLowerCase()==='development'&&clean(item.type).toLowerCase()==='implementation';}
function isReleaseWait(item={}){return clean(item.status).toLowerCase()==='running'&&/candidate-awaiting-runtime-evidence|candidate-awaiting-qa-and-deployment|candidate-awaiting-supervised-review|awaiting.*qa|qa.*awaiting|awaiting.*supervised-review|slot-released.*fan-in/i.test(clean(item.blocker));}
function developmentPlanningPool(queue){return activeTasks(queue).filter(item=>isDevelopmentImplementation(item)&&!isReleaseWait(item)&&!item.ownerDevelopmentHold);}
function sameRootResponsibilityConflict(a={},b={}){const aRoot=posix(a.sourceRoot),bRoot=posix(b.sourceRoot);if(!aRoot||!bRoot||aRoot!==bRoot)return false;const aFiles=new Set((a.responsibleFiles||[]).map(posix).filter(Boolean)),bFiles=new Set((b.responsibleFiles||[]).map(posix).filter(Boolean));if(!aFiles.size||!bFiles.size)return false;for(const file of aFiles)if(bFiles.has(file))return true;return false;}
function plannerConflict(queue,task){
  const holistic=(task?.evidence||[]).map(clean).includes('existing-holistic-backfill:v1')||task?.studioQualityEvolution?.existingHolisticBackfillRequired===true;
  return activeTasks(queue).some(item=>{
    const deferredGeneric=clean(item.status).toLowerCase()==='queued'
      &&(item?.evidence||[]).map(clean).includes('deferred-behind:EXISTING_GAME_HOLISTIC_BACKFILL');
    if(holistic&&deferredGeneric)return false;
    const causalRepairRuntimeWait=isReleaseWait(item)
      &&/candidate-awaiting-runtime-evidence/i.test(clean(item.blocker))
      &&clean(item.buildUpNextAction).toUpperCase()==='CAUSAL_REPAIR';
    if(causalRepairRuntimeWait){
      const retained=(item.retainedResponsibleFileLocks||[]).map(posix).filter(Boolean);
      if(!retained.length)return false;
      return sameRootResponsibilityConflict({...item,responsibleFiles:retained},task);
    }
    return sameRootResponsibilityConflict(item,task);
  });
}
function supervisedWebBuildRequired(project={},goal=''){
  if(clean(project.engine).toLowerCase()!=='web')return false;
  const text=clean(goal);
  if(/\[(?:WEB_BASE_IMPLEMENTATION|EXISTING_WEB_ASSESS_AND_IMPLEMENT|EXISTING_WEB_DEVELOPMENT_CONTINUATION|WEB_STRICT_80_88_TO_89|PRESENTATION_PASS:[A-Z_]+)\]/.test(text))return true;
  return /\[WEB_REPAIR\]/.test(text)
    &&/REAL_PLAYABLE_WEB_GAME_REQUIRED|REAL_GAME_MECHANIC_COUNT_TOO_LOW|REAL_GAME_SYSTEM_COUNT_REQUIRED|WEB_TEST_HARNESS_FORBIDDEN|COMPLETE_PLAYABLE_GAMEPLAY_CYCLE_REQUIRED|STARTABILITY_AND_2_5D|STARTABILITY_AND_TRUE_3D|MINIMUM_2_5D_PRESENTATION_REQUIRED|REAL_3D_GAMEPLAY_IMPLEMENTATION_REQUIRED|START_CONTROL_NOT_WIRED|EMPTY_OR_MISSING_WEB_ENTRYPOINT|VALIDATION_PROXY_NOT_REAL_GAMEPLAY/.test(text);
}
function supervisedWebBuildContract(){
  return{
    version:3,
    mode:'ASSISTANT_SUPERVISED_VIBE_COAUTHORING',
    required:true,
    status:'REVIEW_REQUIRED',
    candidateGenerationAllowed:true,
    automaticPromotionAllowed:false,
    approvalField:'supervisionApproved',
    stages:[
      'SOURCE_AND_DESIGN_READ',
      'GAME_ART_DIRECTION_STYLE_LOCK',
      'GAMEPLAY_LOOP_DECOMPOSITION',
      'SAVE_INPUT_CORE_LOOP_INVARIANT_LOCK',
      'VIBE_IMPLEMENTATION_CANDIDATE',
      'PRESENTATION_IMPLEMENTATION',
      'SUPERVISOR_DIFF_AND_PLAYABILITY_REVIEW',
      'REAL_RUNTIME_VISUAL_EVIDENCE_REVIEW',
      'MOBILE_AND_RUNTIME_QA',
      'SUPERVISED_PROMOTION'
    ],
    protectedSemantics:['GAME_IDENTITY','SAVE_KEY_AND_SAVE_MEANING','CORE_LOOP','PROGRESSION','MOBILE_INPUT','EXISTING_VALID_FEATURES'],
    hardReject:['PLACEHOLDER_SOURCE','PLACEHOLDER_MONSTER_OR_CHARACTER','PRIMITIVE_ONLY_CHARACTER_OR_MONSTER','CONTEXT_MISMATCH_BACKGROUND','BACKGROUND_NOT_BOUND_TO_GAME_CONTEXT','INCOMPLETE_ACTION_MOTION_SET','MISSING_COMBAT_DEATH_MOTION','STATIC_PRESENTATION_EVIDENCE','MARKER_ONLY_PRESENTATION_PASS','COLOR_ONLY_ENEMY_VARIANT','GENERIC_CROSS_GENRE_HUD','COMMERCIAL_READINESS_INCOMPLETE','FAKE_GAMEPLAY','VALIDATION_ONLY_PATCH','UNRELATED_FULL_REWRITE','SAVE_RESET_WITHOUT_MIGRATION','BROKEN_MOBILE_INPUT'],
    completionRequirements:['GENRE_SPECIFIC_UI','GENRE_SPECIFIC_ANIMATION','STYLE_LOCK_CONSISTENCY','MOBILE_ACCESSIBILITY','AUDIO_CONTROLS','SAVE_STABILITY_WHEN_APPLICABLE','COMMERCIAL_READINESS_BEFORE_NATIVE_HANDOFF']
  };
}
function platformAdaptationInstruction(engine=''){
  if(engine==='roblox')return [
    '',
    '[PLATFORM_ADAPTATION:ROBLOX:SOCIAL_FAST_SESSION]',
    '핵심 게임 정체성·밸런스 의미·세이브 의미는 유지한다.',
    'Roblox 환경에 맞춰 빠른 진입, 모바일 우선 입력/UI, 친구 합류와 소셜/멀티 흐름, 짧고 반복 가능한 목표, 서버 권위 동기화, 저사양 기기 표현 밀도를 우선 최적화한다.',
    'Unity UI/카메라/렌더 구조를 문자 그대로 복사하지 않고 Roblox 네이티브 서비스와 표현으로 재구성한다.'
  ].join('\n');
  if(engine==='unity')return [
    '',
    '[PLATFORM_ADAPTATION:UNITY:DEEP_IMMERSIVE_SESSION]',
    '핵심 게임 정체성·밸런스 의미·세이브 의미는 유지한다.',
    'Unity 환경에 맞춰 깊은 시스템 표현, 긴 세션 지원, 세밀한 조작, 카메라/연출, 풍부한 그래픽·VFX·공간음향, 기기별 성능 스케일링을 우선 최적화한다.',
    'Roblox UI/소셜 가정을 문자 그대로 복사하지 않고 Unity 네이티브 입력·렌더·오디오 구조로 재구성한다.'
  ].join('\n');
  return'';
}
const DESIGN_IMPLEMENTATION_GOAL='\n[DESIGN_IMPLEMENTATION_FLOW] 구현 순서는 MAIN 첫 플레이→A↔B 공유 상태와 선택의 결과→c/@ 변형과 성장→해당 컨셉의 배경·연출이다. 이미 실측된 차단 오류는 먼저 수리하고, 필수 설계 항목의 GAP가 남았으면 무관한 장식 확장으로 회차를 소비하지 않는다. 오토 바이옴은 승인된 동일 게임 공간 설계의 지형·바이옴·기후·동선·랜드마크·예약 영역을 기존 생성 도구에 전달하고 전경/플레이 중경/원경을 실제 Luau 소스에 구현한다. 설계 공간 정보가 없으면 임의 기본 숲을 적용하지 말고 기존 설계 보완 경로로 돌린다. MAIN/A/B/c/@ 설계 원본의 규칙 ID와 기준선 버전을 실제 Luau 파일·책임 함수·입력/상태 전이/출력 및 같은 빌드의 플레이 시나리오에 대응시킨다. 장르 핵심 루프, 컨셉·세계·스토리 진행, 시스템 연결·실패 복구, 그래픽·모션·VFX·오디오·UI, 첫 플레이→세션 완료→재도전→필요한 저장 복구를 PASS/GAP/NOT_APPLICABLE로 근거와 함께 판정한다. 실제 플레이의 첫 진입·진행·실패·재도전 화면을 같은 소스/패키지에 묶고 기존 golden scene 및 runtimeVisualReview 픽셀 검사로 자산 누락·UI 겹침·잘림·가독성·스타일을 검수한다. 캐릭터 동작은 연속 프레임/실행 증거로 검증하고 정지 이미지로 동작 성공을 주장하지 않는다. 썸네일·생성 이미지·메타데이터는 실제 플레이 화면 증거를 대신하지 못한다. 발견한 문제는 기존 BUILD_UP 책임 소스에 연결해 수정한 뒤 같은 화면에서 재촬영한다. 현재 책임 범위의 GAP를 실제 구현하고 다음 GAP를 기존 BUILD_UP에 연결한다. 소스 검사·작업 시간·학습 기록만으로 실제 플레이 GAP를 닫지 않는다. 동일 소스/패키지의 기존 F0~F9 검증을 유지하고 검증 학습 재사용도 새 빌드에서 재검증한다.';
// [웹 사후실행] 실패 증거는 현재 게임/플랫폼/소스에만 결합한다.
// 단순 CI 실패나 오래된 공개본은 수리 완료나 작업 파일 소유권의 증거가 아니다.
export function webRuntimeFailureBuildUpInstruction(project={}){
  if(clean(project.engine).toLowerCase()!=='web'
    ||project.queueRuntimeObserved!==true||project.queueRuntimePassed!==false
    ||clean(project.queueRuntimeEvidencePlatform).toUpperCase()!=='WEB')return '';
  const revision=clean(project.queueRuntimeSourceRevision);
  const signature=clean(project.queueRuntimeFailureSignature).slice(0,320);
  const stage=clean(project.queueRuntimeFailureStage).slice(0,100);
  if(!/^[a-f0-9]{40}$/.test(revision)||!signature||!stage)return '';
  const verified=project.queueRuntimeRootCauseVerified===true;
  return [
    '',
    '[WEB_POST_PUBLICATION_CAUSAL_REPAIR]',
    'source-revision='+revision,
    'failure-stage='+JSON.stringify(stage),
    'failure-signature='+JSON.stringify(signature),
    'root-cause-verified='+(verified?'YES':'NO'),
    'GitHub Pages 공개본의 실제 실패 로그와 소스 트리 SHA를 현재 후보에 대조한다. 교체된 공개본·다른 게임·다른 플랫폼의 실패를 이 작업의 소스 원인으로 단정하지 않는다.',
    '첫 입력→실제 플레이어 좌표/상태 변화→3D 렌더→기존 세이브 복원까지 데스크톱 키보드와 모바일 터치를 각각 검증한다. 한 방향의 충돌은 반대/수직 이동 증거로 분리하고, 모든 방향 실패는 입력 수신·상태·지형 충돌·씬 준비·포커스 로그로 정확히 분류한다.',
    '원인이 확인된 책임 파일만 기존 Vibe BUILD_UP/REPAIR에서 수정한다. 게임 원본, 세이브 의미, 에셋 해시와 보안/오너/F0–F9 관문을 보존한다.',
    '정확히 같은 소스 후보의 실제 브라우저 검증과 독립 회귀가 모두 성공하기 전에는 PASS·배포 성공·다음 BUILD_UP 기대치 상승을 주장하지 않는다.'
  ].join('\n');
}
const FOCUSED_BUILD_COMPLETION_GOAL='\n[FOCUSED_BUILD_COMPLETION] 집중개발 3개 게임의 완성까지 같은 게임을 유지한다. 집중 여부와 관계없이 모든 게임은 같은 설계 구현·플레이 검증 규칙을 따른다.';
function task(id,project,goal,responsibleFiles,priority='normal',estimatedRisk='low',extraEvidence=[]){
  const baselineEvidence=project.releaseState==='release-confirmed'&&project.engine==='unity'&&project.developmentBaseline?.ready===true?[`development-baseline:${project.developmentBaseline.source}`]:[];
  const supervised=supervisedWebBuildRequired(project,goal);
  const adaptation=project.firstStageUnityWeb===true?'':platformAdaptationInstruction(project.engine);
  let adaptedGoal=adaptation?goal+adaptation:goal;
  if(project.engine==='roblox')adaptedGoal+=DESIGN_IMPLEMENTATION_GOAL;
  if(project.engine==='web')adaptedGoal+=webRuntimeFailureBuildUpInstruction(project);
  const focused=project.ownerFocusedCaretaker===true,ownerResume=project.ownerResumableBuildUp===true,recentOwnerWeb=project.ownerRecentWebPriority===true,unlimitedRepair=focused||ownerResume||project.engine==='roblox'||project.firstStageUnityWeb===true;
  const completion=focused&&project.engine==='roblox'?project.focusCompletionContract:null;
  if(focused)adaptedGoal+=FOCUSED_BUILD_COMPLETION_GOAL; // Web keeps its own verified browser/runtime gates.
  const portfolioValueScore=project.engine==='roblox'
    ? Math.min(100,(project.queueRobloxQualityBuildUpRequired?35:0)
      +(project.queueRobloxInternalReleaseReady?20:0)
      +(project.queueRuntimePassed?15:0)
      +Math.min(25,Math.max(0,Number(project.progress||0))/4)
      +(project.genre&&project.subgenre?5:0))
    : 0;
  const plannedTask={
    id,gameId:project.gameId,target:project.engine,unityWebDevelopment:project.engine==='unity'&&project.firstStageUnityWeb===true,department:'development',type:'implementation',goal:adaptedGoal,responsibleFiles,dependencies:[],priority:focused?'critical':(ownerResume&&!['critical','owner-immediate'].includes(clean(priority).toLowerCase())?'high':priority),
    releaseState:project.releaseState,portfolioValueScore,status:'queued',retries:0,maxRetries:unlimitedRepair?null:2,retryPolicy:unlimitedRepair?'UNLIMITED_CAUSAL_REPAIR':undefined,ownerDirective:focused,requiresOwnerDecision:false,protectedChange:false,
    paidResourceRequired:false,sourceRoot:posix(project.projectPath),estimatedRisk,speculativeEligible:estimatedRisk==='high',
    productionMode:supervised?'SUPERVISED_VIBE_COAUTHORING':'AUTONOMOUS_VIBE',
    supervisionApproved:false,
    supervisionContract:supervised?supervisedWebBuildContract():null,
    packageLongWorkProtected:(focused||ownerResume)||undefined,packageRole:focused?'implementation-owner':ownerResume?'owner-resumable-build-up':undefined,
    focusedCaretaker:focused||undefined,caretakerStickyOwnership:focused||undefined,ownerResumableBuildUp:ownerResume||undefined,
    focusCompletionContract:completion||undefined,
    evidence:[`central-policy:${CANONICAL_POLICY_PATH}`,`vibe2-auto-planner:${project.source}`,`release-state:${project.releaseState}`,`source-root:${posix(project.projectPath)}`,...(focused?['focused-caretaker:yes','focused-caretaker-role:implementation-owner']:[]),...(ownerResume?['owner-resumable-build-up:YES','owner-resumable-build-up-source:catalog-owner-direct','owner-resumable-build-up-perpetual:YES']:[]),...(recentOwnerWeb?['web-internal-priority:recent-owner-work','web-internal-priority-scope:WEB_ONLY','owner-recent-web-source-revision:'+clean(project.ownerWebSourceRevision)]:[]),...baselineEvidence,...(project.engine==='unity'&&project.firstStageUnityWeb===true?['unity-web-first-stage']:[]),...extraEvidence,...(adaptation?[`platform-adaptation:${project.engine==='roblox'?'SOCIAL_FAST_SESSION':'DEEP_IMMERSIVE_SESSION'}`]:[]),...(supervised?['supervised-web-build:required','automatic-promotion:blocked-until-supervised-approval']:[])]
  };
  plannedTask.neuralDiagnosis=buildNeuralDiagnosis({task:plannedTask,project});
  const runtimeNeural=compileRuntimeNeuralEvent(project,plannedTask.neuralDiagnosis);
  if(runtimeNeural){
    plannedTask.evidence=[...new Set([...plannedTask.evidence,...runtimeNeural.evidence])];
  }
  return plannedTask;
}

function transformativeTaskEligible(taskInput={}){
  const evidence=new Set((taskInput.evidence||[]).map(clean));
  if(evidence.has('adaptive-graphics-replacement:v1'))return true;
  if(evidence.has('full-web-game-rebuild')||evidence.has('existing-web-continuation')||evidence.has('existing-web-assessment-required'))return true;
  return /FULL_WEB_GAME_REBUILD|EXISTING_WEB_DEVELOPMENT_CONTINUATION|REBUILD_EXISTING_GAME|NEW_GAME_IMPLEMENTATION/i.test(clean(taskInput.goal));
}
function selectTransformativeRecipe(memory={},taskInput={},designAxes={}){
  const target=clean(taskInput.gameId);
  const recipes=Array.isArray(memory?.recipes)?memory.recipes.filter(recipe=>{
    const projects=[...new Set((recipe?.sourceProjects||[]).map(clean).filter(Boolean))];
    return recipe?.authority==='transformative-recombination-context-only'
      &&projects.length>=2
      &&!projects.includes(target)
      &&recipe?.assetStrategy?.newAssetRequired===true
      &&recipe?.assetStrategy?.outputMustBeNewExpression===true
      &&recipe?.codeStrategy?.newImplementationRequired===true
      &&recipe?.codeStrategy?.verbatimSourceReuseAllowed===false;
  }):[];
  if(!recipes.length)return null;
  const ranked=recipes.map(recipe=>({recipe,...transformativeRecipeCompatibility(recipe,{gameId:target,designAxes})}))
    .filter(row=>row.eligible&&row.score>0).sort((a,b)=>b.score-a.score||a.tie.localeCompare(b.tie));
  return ranked[0]?{...ranked[0].recipe,featureBlend:ranked[0].featureBlend}:null;
}
function applyTransformativeRecombination(taskInput={},memory={},project={},repoRoot=process.cwd()){
  if(!transformativeTaskEligible(taskInput))return taskInput;
  const verifiedDesign=latestVerifiedDesign(repoRoot,taskInput.gameId);
  const design=verifiedDesign?.record||{};
  const profile=design?.content?.robloxBuildProfile||project;
  const designAxes=recombinationDesignAxes({profile,design});
  const recipe=selectTransformativeRecipe(memory,taskInput,designAxes);
  if(!recipe)return taskInput;
  const features=(recipe.featureBlend||[]).map(clean).filter(Boolean).slice(0,8);
  const sources=(recipe.sourceProjects||[]).map(clean).filter(Boolean).slice(0,4);
  const operator=/^change-(?:core-goal|input-model|progression-cadence|risk-reward-relationship|session-structure)$/.test(clean(recipe.transformationOperator))?'adapt-within-approved-design':clean(recipe.transformationOperator)||'adapt-within-approved-design';
  const context=[
    '',
    '[TRANSFORMATIVE_RECOMBINATION_CONTEXT]',
    `recipe=${clean(recipe.id)||'unknown'}`,
    `source_projects=${sources.join(',')}`,
    `feature_blend=${features.join(',')}`,
    `transformation=${operator}`,
    `design_axes=${JSON.stringify(designAxes)}`,
    'Genre constrains play rules; style constrains visual and motion expression; concept constrains world and mood. Unobserved or undeclared values remain unknown.',
    'Use these as abstract design/implementation references only.',
    taskInput?.graphicsReplacementContract
      ?'For this graphics/presentation BUILD_UP, selectively blend compatible visual, motion, VFX, UI, material, environment, or interaction-presentation ideas into one concept-matched project-specific expression. Direct reuse is allowed only when already correct; otherwise adapt/re-style/re-target or recombine.'
      :'Create project-specific new code/asset expression within the current approved rules, balance, progression, save meaning and multiplayer authority.',
    'Do not emit raw source files, raw asset bytes, logos, source-specific identifiers, or verbatim implementation.',
    'Preserve the current game identity, approved design, gameplay authority, save meaning, and all existing QA/runtime/regression gates.'
  ].join('\n');
  return{
    ...taskInput,
    recombinationDesignAxes:designAxes,
    goal:`${taskInput.goal}${context}`,
    evidence:[...new Set([...(taskInput.evidence||[]),`recombination-recipe:${clean(recipe.id)||'unknown'}`,`recombination-sources:${sources.join('+')}`,`recombination-transform:${operator}`,'recombination-copy-mode:NO','recombination-original-modifier-required:YES'])]
  };
}

function compactRuntimeFailureEvidence({requestedStage='',implementationReason='',routingBlockers=[],strictHardFailures=[],developmentBlockers=[],lastValidationAt=''}={}){
  const reason=clean(implementationReason);
  const sameReasonBlocker=value=>{
    const raw=clean(value),payload=raw.replace(/^vibe-web-implementation-required:[^:]+:/i,'');
    if(!raw||!reason)return false;
    return payload===reason||reason.startsWith(payload)||payload.startsWith(reason);
  };
  return[
    clean(requestedStage)?`requested-stage=${clean(requestedStage)}`:'',
    reason?`implementation-reason=${reason}`:'',
    ...(Array.isArray(routingBlockers)?routingBlockers:[]).map(clean).filter(Boolean).filter(value=>!sameReasonBlocker(value)).slice(0,4).map(value=>`routing-blocker=${value.slice(0,900)}`),
    ...(Array.isArray(strictHardFailures)?strictHardFailures:[]).map(clean).filter(Boolean).slice(0,4).map(value=>`strict-hard-failure=${value.slice(0,500)}`),
    ...(Array.isArray(developmentBlockers)?developmentBlockers:[]).map(clean).filter(Boolean).slice(0,4).map(value=>`development-validation-blocker=${value.slice(0,500)}`),
    clean(lastValidationAt)?`last-validation-at=${clean(lastValidationAt)}`:''
  ].filter(Boolean);
}

export function compileRuntimeNeuralEvent(project={},diagnosis=null){
  // 소유자 보류/개발 중단 게임의 과거 실패는 자동 소스 수리 재예약 근거가 아니다.
  if(project?.ownerDevelopmentHold===true||project?.ownerDevelopmentStopped===true)return null;
  const genericObserved=project?.queueRuntimeObserved===true;
  const legacyRobloxObserved=project?.queueRobloxRuntimeObserved===true;
  if(!genericObserved&&!legacyRobloxObserved)return null;
  const projectPlatform=clean(project?.engine||project?.target).toUpperCase()||null;
  const platform=genericObserved
    ?(clean(project?.queueRuntimeEvidencePlatform).toUpperCase()||projectPlatform)
    :'ROBLOX';
  const platformMatchesProject=!platform||!projectPlatform||platform===projectPlatform;
  const passed=genericObserved?project?.queueRuntimePassed===true:project?.queueRobloxRuntimePassed===true;
  const rawStage=clean(genericObserved?project?.queueRuntimeFailureStage:project?.queueRobloxFailureStage).toUpperCase();
  // F0~F9 중 F2~F8의 런타임/독립 검증 장애도 정확한 게임별 실패 단계로 다룬다.
  // 단계명 자체가 검증 성공을 뜻하지 않으며, 기존 신경 게이트가 별도로
  // rootCauseVerified·기존 작업·권한·소스 버전을 확인해야만 재예약할 수 있다.
  const runtimeFailure=!passed&&(
    /(?:^|_)(?:TARGET_PLATFORM_)?RUNTIME(?:_|$)|SERVER_BOOT|PLAYTEST/.test(rawStage)
    ||/^(?:F[0-9](?:_|$)|TARGET_PLATFORM_F[0-9](?:_|$)|INDEPENDENT_QA(?:_|$)|TARGET_PLATFORM_INDEPENDENT_QA(?:_|$)|RELEASE_REGRESSION(?:_|$)|TARGET_PLATFORM_RELEASE_REGRESSION(?:_|$))/.test(rawStage)
  );
  if(!passed&&!runtimeFailure)return null;
  const stage=passed?'TARGET_PLATFORM_RUNTIME':(rawStage||'TARGET_PLATFORM_RUNTIME');
  const sourceRevision=clean(genericObserved?project?.queueRuntimeSourceRevision:project?.queueRobloxSourceCommit);
  const signature=clean(genericObserved?project?.queueRuntimeFailureSignature:project?.queueRobloxFailureSignature)||sourceRevision||null;
  const responsibleSystem=clean(genericObserved?project?.queueRuntimeResponsibleSystem:project?.queueRobloxResponsibleSystem);
  const rootCauseVerified=(genericObserved?project?.queueRuntimeRootCauseVerified===true:project?.queueRobloxRootCauseVerified===true)&&Boolean(responsibleSystem);
  // 검증된 근본 원인의 책임 파일은 기존 게임 소스 내부의 정확한 파일만 사용한다.
  // 오류 텍스트로 경로를 추정하거나 다른 게임의 쓰기 범위를 확보하지 않는다.
  const rawResponsibleFile=posix(genericObserved?project?.queueRuntimeResponsibleFile:project?.queueRobloxResponsibleFile);
  const authorizedPrefix=platform.toLowerCase()+'-games/'+clean(project?.gameId)+'/';
  const responsibleParts=rawResponsibleFile.startsWith(authorizedPrefix)
    ?rawResponsibleFile.slice(authorizedPrefix.length).split('/'):[];
  const verifiedResponsibleFile=rootCauseVerified&&responsibleParts.length>0
    &&responsibleParts.every(part=>/^[A-Za-z0-9._-]+$/.test(part)&&part!=='.'&&part!=='..')
    ?rawResponsibleFile:null;
  const failureIdentity=crypto.createHash('sha256')
    .update(JSON.stringify([signature,rootCauseVerified?responsibleSystem:null,verifiedResponsibleFile]))
    .digest('hex').slice(0,20);
  const rootCause=rootCauseVerified?{
    state:'ROOT_CAUSE_VERIFIED',
    rootCauseVerified:true,
    responsibleSystem
  }:null;
  const event={
    id:[clean(project?.gameId)||'unknown','RUNTIME_RESULT',platform||'UNKNOWN_PLATFORM',sourceRevision||stage,passed?'PASS':'FAIL',stage,passed?'':failureIdentity].filter(Boolean).join('|'),
    type:'RUNTIME_RESULT',
    gameId:clean(project?.gameId)||null,
    taskId:null,
    platform,
    outcome:passed?'PASS':'FAIL',
    stage,
    signature,
    verifiedResponsibleSystem:rootCauseVerified?responsibleSystem:null,
    verifiedResponsibleFile,
    evidence:[
      'runtime-result-source:company-runtime',
      `runtime-platform:${platform||'UNKNOWN'}`,
      `runtime-project-platform:${projectPlatform||'UNKNOWN'}`,
      `runtime-platform-match:${platformMatchesProject?'YES':'NO'}`,
      sourceRevision?`runtime-source-revision:${sourceRevision}`:'',
      rawStage?`runtime-observed-stage:${rawStage}`:'',
      signature?`runtime-signature:${signature}`:'',
      verifiedResponsibleFile?`runtime-responsible-file:${verifiedResponsibleFile}`:''
    ].filter(Boolean)
  };
  const route=simulateNeuralEventRoute({
    event,
    diagnosis,
    rootCause,
    policyFresh:true,
    lockConflict:false,
    securityBlocked:false,
    gatedExecutionEnabled:platformMatchesProject
  });
  return{
    version:2,
    event,
    route,
    rootCauseVerified,
    platformMatchesProject,
    evidence:[
      'runtime-neural-event:compiled',
      `runtime-neural-event-platform:${platform||'UNKNOWN'}`,
      `runtime-neural-event-platform-match:${platformMatchesProject?'YES':'NO'}`,
      `runtime-neural-event-outcome:${event.outcome}`,
      `runtime-neural-event-authority:${route.authorityMode}`,
      `runtime-neural-event-action:${clean(route?.proposedAction?.kind)||'OBSERVE_ONLY'}`,
      ...neuralEventRouteEvidence(route)
    ]
  };
}

function runtimeEventSourceRevision(event={}){
  const marker=(Array.isArray(event?.evidence)?event.evidence:[])
    .map(clean)
    .find(value=>value.startsWith('runtime-source-revision:'));
  return marker?clean(marker.slice('runtime-source-revision:'.length)):'';
}

export function applyRuntimeNeuralEventsToQueue(queueInput={},compiledEvents=[]){
  let queue=createVibeContinuousQueue(queueInput);
  const applied=[];
  const seen=new Set();
  for(const compiled of Array.isArray(compiledEvents)?compiledEvents:[]){
    const event=compiled?.event||{},route=compiled?.route||{};
    const eventId=clean(event.id),gameId=clean(event.gameId),platform=clean(event.platform).toLowerCase();
    if(!eventId||seen.has(eventId))continue;
    seen.add(eventId);
    const outcome=clean(event.outcome).toUpperCase();
    if(clean(event.type).toUpperCase()!=='RUNTIME_RESULT'){applied.push({eventId,mutated:false,reason:'NOT_RUNTIME_RESULT'});continue;}
    if(outcome!=='FAIL'){applied.push({eventId,mutated:false,reason:'SUCCESS_OBSERVE_ONLY'});continue;}
    if(compiled?.platformMatchesProject===false){applied.push({eventId,mutated:false,reason:'PLATFORM_MISMATCH'});continue;}
    if(compiled?.rootCauseVerified!==true){applied.push({eventId,mutated:false,reason:'ROOT_CAUSE_NOT_VERIFIED'});continue;}
    if(route.fireAllowed!==true||route.queueMutationAllowed!==true){applied.push({eventId,mutated:false,reason:'GATED_QUEUE_MUTATION_NOT_ALLOWED'});continue;}
    if(!gameId||!platform){applied.push({eventId,mutated:false,reason:'EVENT_IDENTITY_INCOMPLETE'});continue;}

    const candidates=queue.tasks
      .map((task,index)=>({task,index}))
      .filter(({task})=>
        clean(task.gameId)===gameId
        &&clean(task.target).toLowerCase()===platform
        &&clean(task.department).toLowerCase()==='development'
        &&clean(task.type||'implementation').toLowerCase()==='implementation'
        &&['queued','blocked','failed'].includes(clean(task.status).toLowerCase())
        &&task.requiresOwnerDecision!==true
        &&task.protectedChange!==true
        &&task.paidResourceRequired!==true
        &&task.ownerDevelopmentHold!==true
        &&task.ownerDevelopmentStopped!==true
      );
    // 게임·플랫폼·소스 버전이 정확한 실패만 기존 작업으로 복구한다.
    // 버전이 불일치하면 다른 게임 빌드에 구형 실패를 적용하지 않는다.
    const sourceRevision=runtimeEventSourceRevision(event);
    const declaredRevisions=new Map(candidates.map(({task})=>{
      const evidenceRevisions=(task.evidence||[]).map(clean).map(value=>
        value.match(/^(?:source-revision|runtime-source-revision|source-commit|build-source-revision):([0-9a-f]{40})$/i)?.[1]||'');
      const revisions=[...new Set([
        task.sourceRevision,task.sourceCommit,task.sourceSha,task.buildSourceRevision,
        ...evidenceRevisions
      ].map(clean).filter(value=>/^[0-9a-f]{40}$/i.test(value)))];
      return[clean(task.id),revisions];
    }));
    const compatible=candidates.filter(({task})=>{
      const revisions=declaredRevisions.get(clean(task.id))||[];
      return revisions.length<=1&&(!sourceRevision||!revisions.length||revisions.includes(sourceRevision));
    });
    const exact=compatible.filter(({task})=>sourceRevision
      &&(declaredRevisions.get(clean(task.id))||[]).includes(sourceRevision));
    const unknown=compatible.filter(({task})=>!(declaredRevisions.get(clean(task.id))||[]).length);
    // 실패 근거에 검증된 정확한 파일이 있다면, 기존 승인된 책임 파일이 그 파일을
    // 이미 소유하는 작업만 선택한다. 다른 파일이나 추가 쓰기 권한을 추정하지 않는다.
    const responsibleFile=posix(event.verifiedResponsibleFile);
    const taskOwnsFailure=({task})=>!responsibleFile
      ||(task.responsibleFiles||[]).map(posix).includes(responsibleFile);
    const ownedExact=exact.filter(taskOwnsFailure),ownedUnknown=unknown.filter(taskOwnsFailure);
    const selected=ownedExact.length===1?ownedExact[0]
      :(ownedExact.length===0&&ownedUnknown.length===1?ownedUnknown[0]:null);
    if(!selected){
      applied.push({
        eventId,gameId,platform:platform.toUpperCase(),mutated:false,
        reason:responsibleFile&&compatible.length>0&&!ownedExact.length&&!ownedUnknown.length
          ?'VERIFIED_RESPONSIBLE_FILE_NOT_RESERVED'
          :ownedExact.length>1||ownedUnknown.length>1?'AMBIGUOUS_EXISTING_TASK'
          :candidates.length&&compatible.length===0?'SOURCE_REVISION_MISMATCH':'NO_EXISTING_TASK'
      });
      continue;
    }

    const eventMarker='runtime-neural-ingress-event:'+eventId;
    if((selected.task.evidence||[]).map(clean).includes(eventMarker)){
      applied.push({eventId,gameId,platform:platform.toUpperCase(),taskId:selected.task.id,
        mutated:false,reason:'SAME_GAME_FAILURE_ALREADY_ROUTED'});
      continue;
    }
    const taskId=selected.task.id;
    // 재예약만으로 끝내지 않고 검증된 해당 게임 오류를 기존 소스 작업자의 직접 수정 계약에 제공한다.
    // 같은 작업의 다른 오류가 발견되면 앞선 진단 지시만 교체하고 원래 목표는 보존한다.
    const currentGoal=clean(selected.task.goal).replace(/^\[VERIFIED_GAME_RUNTIME_BOTTLENECK\]\n[\s\S]*?\n\[\/VERIFIED_GAME_RUNTIME_BOTTLENECK\]\n?/, '');
    const causalGoal=[
      '[VERIFIED_GAME_RUNTIME_BOTTLENECK]',
      '게임: '+gameId+' / 플랫폼: '+platform.toUpperCase(),
      '검증된 책임 시스템: '+clean(event.verifiedResponsibleSystem||'UNKNOWN').slice(0,120),
      responsibleFile?'검증된 책임 파일: '+responsibleFile:'',
      '실패 단계: '+clean(event.stage).slice(0,120),
      '실패 식별자: '+clean(event.signature).slice(0,200),
      sourceRevision?'실패한 소스 버전: '+sourceRevision:'',
      '현재 책임 함수와 직접 의존 함수에서 관측 실패를 재현하고 기존 함수를 직접 수정한다.',
      '실패 단계와 영향받은 저장/이벤트/타이머/모바일 입력의 회귀 검사를 요구한다.',
      '소스 변경·실제 런타임 검증 전에는 성공으로 판단하지 않는다. 기존 밸런스·저장·서버 권한·릴리스 게이트를 유지한다.',
      '[/VERIFIED_GAME_RUNTIME_BOTTLENECK]',
      currentGoal
    ].filter(Boolean).join('\n');
    queue=createVibeContinuousQueue({
      maxConcurrentTasks:queue.maxConcurrentTasks,
      tasks:queue.tasks.map(task=>task.id===taskId?{
        ...task,
        goal:causalGoal,
        status:'queued',
        priority:task.priority==='owner-immediate'?'owner-immediate':'high',
        blocker:null,
        reservationId:null,
        reservationRunId:null,
        reservationRunAttempt:0,
        reservedAt:null,
        lastOutcome:'RUNTIME_RESULT_GATED_REQUEUE',
        evidence:[...new Set([
          ...(task.evidence||[]),
          ...(compiled?.evidence||[]),
          'runtime-neural-ingress:gated-existing-task-requeue',
          eventMarker,
          'runtime-neural-ingress-failed-stage:'+clean(event.stage).slice(0,100),
          'runtime-neural-ingress-failure-signature:'+clean(event.signature).slice(0,200),
          'runtime-neural-ingress-responsible-system:'+clean(event.verifiedResponsibleSystem||'UNKNOWN').slice(0,120),
          responsibleFile?'runtime-neural-ingress-responsible-file:'+responsibleFile:'',
          sourceRevision?'runtime-neural-ingress-source-revision:'+sourceRevision:'',
          'neural-gated-queue-mutation:REQUEUE_REPRIORITIZE',
          'neural-gated-worker-refill-eligible'
        ])]
      }:task)
    });
    applied.push({
      eventId,gameId,platform:platform.toUpperCase(),taskId,mutated:true,
      action:'REQUEUE_REPRIORITIZE_EXISTING_TASK'
    });
  }
  return{queue,applied,mutationCount:applied.filter(row=>row.mutated===true).length};
}

function webStartupSpatialAudit(project={},repoRoot=process.cwd()){
  if(clean(project.engine).toLowerCase()!=='web')return{pass:true,blockers:[],relative:null};
  const relative=`${posix(project.projectPath)}/index.html`;
  const file=sourceFile(repoRoot,relative);
  const text=readText(file);
  const blockers=[],responsibleFiles=[relative];
  if(!fs.existsSync(file)||!text.trim())blockers.push('EMPTY_OR_MISSING_WEB_ENTRYPOINT');
  if(text){
    for(const match of text.matchAll(/<script\b[^>]*\bsrc=["']([^"']+)["']/gi)){
      const src=clean(match[1]);
      if(!src||/^(?:https?:|\/\/|data:|blob:)/i.test(src))continue;
      const resolved=src.startsWith('/')?sourceFile(repoRoot,src.replace(/^\/+/,'')):path.resolve(path.dirname(file),src.split(/[?#]/)[0]);
      if(!fs.existsSync(resolved))blockers.push(`LOCAL_RUNTIME_DEPENDENCY_MISSING:${src}`);
    }
    const validationProxy=/<button\b[^>]*(?:data-session-stage|data-content-depth-stage|data-validation-stage|data-test-stage)|\bid=["']scope-control-/i.test(text);
    const realGameplay=/data-web-artifact-type=["']REAL_PLAYABLE_GAME["']|data-gameplay-action=|data-playable-cycle-contract=|<canvas\b/i.test(text);
    if(validationProxy&&!realGameplay)blockers.push('VALIDATION_PROXY_NOT_REAL_GAMEPLAY');
    // 실제 진입점에서 연결된 게임 책임 모듈을 검사한다. 표시 문구·CSS 깊이는 3D 근거가 아니다.
    const sourceFiles=[relative],pending=[file],visited=new Set(),contents=[];
    const gameRoot=fs.realpathSync(path.dirname(file))+path.sep;
    while(pending.length){
      const current=pending.pop();
      if(visited.has(current))continue;
      visited.add(current);
      const source=readText(current);contents.push(source);
      const scriptSources=new Set([...source.matchAll(/<script\b[^>]*\bsrc=["']([^"']+)["']/gi)].map(match=>match[1]));
      const references=[
        ...source.matchAll(/<script\b[^>]*\bsrc=["']([^"']+)["']/gi),
        ...source.matchAll(/\b(?:import|export)\s+(?:[^;'"\n]*?\s+from\s*)?["']([^"']+)["']/g),
        ...source.matchAll(/\bimport\s*\(\s*["']([^"']+)["']\s*\)/g)
      ];
      for(const match of references){
        const src=clean(match[1]).split(/[?#]/)[0];
        if(!src||/^(?:[a-z]+:|\/\/)/i.test(src)||(!src.startsWith('.')&&!src.startsWith('/')&&!scriptSources.has(match[1])))continue;
        const dependency=src.startsWith('/')?sourceFile(repoRoot,src.replace(/^\/+/, '')):path.resolve(path.dirname(current),src);
        if(!/\.(?:m?js|html?)$/i.test(dependency))continue;
        if(!fs.existsSync(dependency)){blockers.push(`LOCAL_RUNTIME_DEPENDENCY_MISSING:${src}`);continue;}
        const actual=fs.realpathSync(dependency);
        // 공용 엔진 자체의 클래스 선언을 실제 게임 구현으로 오인하지 않는다.
        if(!actual.startsWith(gameRoot))continue;
        sourceFiles.push(posix(path.relative(repoRoot,actual)));pending.push(actual);
      }
    }
    const runtimeSource=contents.join('\n');
    const startMatch=text.match(/<button\b([^>]*)>([\s\S]{0,160}?)<\/button>/gi)||[];
    const startButtons=startMatch.filter(value=>/(?:게임\s*시작|시작하기|start\s*game|play\s*now|놀이공원\s*열기)/i.test(value));
    if(startButtons.length){
      const ids=startButtons.map(value=>clean(value.match(/\bid=["']([^"']+)["']/i)?.[1])).filter(Boolean);
      const direct=startButtons.some(value=>/\bonclick\s*=/i.test(value));
      const wired=direct||ids.some(id=>new RegExp(`(?:getElementById\\s*\\(\\s*['"]${id}['"]|querySelector\\s*\\(\\s*['"]#${id}['"]|\\b${id}\\s*\\.\\s*(?:onclick|addEventListener))`,'i').test(runtimeSource));
      if(!wired)blockers.push('START_CONTROL_NOT_WIRED');
    }

    const camera=/new\s+(?:THREE\.|BABYLON\.)?(?:PerspectiveCamera|OrthographicCamera|ArcRotateCamera|FreeCamera|UniversalCamera)\s*\(/.test(runtimeSource);
    const meshes=/new\s+(?:THREE\.)?(?:Mesh|InstancedMesh|SkinnedMesh)\s*\(|\b(?:GLTFLoader|SceneLoader|MeshBuilder)\b/.test(runtimeSource);
    const renderer=/new\s+(?:THREE\.)?WebGLRenderer\s*\(|new\s+BABYLON\.Engine\s*\(/.test(runtimeSource);
    const draw=/\.render\s*\(/.test(runtimeSource);
    const playCanvas=/new\s+pc\.Application\s*\(/.test(runtimeSource)&&/addComponent\s*\(\s*['"]camera['"]/.test(runtimeSource)&&/addComponent\s*\(\s*['"](?:render|model)['"]/.test(runtimeSource)&&/\.start\s*\(/.test(runtimeSource);
    const nativeWebGL=/getContext\s*\(\s*['"]webgl2?['"]/.test(runtimeSource)&&/\.draw(?:Elements|Arrays)(?:Instanced)?\s*\(/.test(runtimeSource)&&/\b(?:perspective|lookAt|projectionMatrix)\b/.test(runtimeSource);
    if(!((camera&&meshes&&renderer&&draw)||playCanvas||nativeWebGL))blockers.push('REAL_3D_GAMEPLAY_IMPLEMENTATION_REQUIRED');
    responsibleFiles.push(...sourceFiles);
    if(runtimeSource.length<800&&!/\/web-games\/_shared\/vibe2-final\.js/i.test(text))blockers.push(`WEB_ENTRYPOINT_TOO_SMALL:${text.length}`);
  }
  return{pass:blockers.length===0,blockers:[...new Set(blockers)],relative,responsibleFiles:[...new Set(responsibleFiles)]};
}
function findWebStartupSpatialRepairTask(project,repoRoot,queue){
  if(clean(project.engine).toLowerCase()!=='web')return null;
  const audit=webStartupSpatialAudit(project,repoRoot);
  if(audit.pass)return null;
  const id=nextCausalGenerationId(queue,`${project.gameId}-web-startup-spatial-repair`);if(!id)return null;
  const blockers=audit.blockers.join(' | ');
  const goal=`[WEB_REPAIR] [STARTABILITY_AND_TRUE_3D] 게임: ${project.name||project.gameId}
현재 Web 게임을 실제 브라우저에서 바로 시작 가능한 상태로 수리하고, 최종 게임플레이를 깊이 있는 3D 메시·실제 WebGL 렌더·3D 카메라와 상호작용으로 구현한다.
확인된 실패: ${blockers}
빈 화면·검증 단계 버튼·scope 테스트 컨트롤·시작 버튼 무반응을 실제 게임 시작으로 인정하지 않는다. 첫 실제 입력이 플레이어/월드/전투/진행 상태를 바꾸게 연결한다.
평면 2D 단독 월드, 이모지 그리드, 카드형 검증 화면은 prototype 외 최종 표현으로 금지한다. 장르에 맞춰 실제 3D 월드 메시·원근 카메라·깊이 버퍼·WebGL 삼각형 렌더와 공간 상호작용을 구현한다. CSS 원근 효과·등각·parallax·2.5D는 최종 통과 금지한다. UI 오버레이만 2D를 유지할 수 있다.
기존 게임 규칙·세이브·밸런스·진행·경제·판정 의미는 보존하고 책임 소스를 직접 수정한다. 공용 템플릿이 게임 정체성을 평준화하면 게임 전용 구현으로 분리한다. 회사/홈페이지 정책 파일은 수정하지 않는다.`;
  const out=task(id,project,goal,audit.responsibleFiles,'owner-immediate','high',[
    'owner-directive:all-web-games-must-start',
    'owner-directive:real-3d-final-gameplay',
    'web-stage:WEB_REPAIR',
    'startup-spatial-audit:FAIL',
    ...audit.blockers.map(value=>`startup-spatial-blocker:${value}`)
  ]);
  out.ownerDirective=true;
  out.speculativeEligible=false;
  out.maxRetries=null;
  out.retryPolicy='UNLIMITED_CAUSAL_REPAIR';
  return out;
}

function webRepairImplementationHints(evidence=[]){
  const text=(evidence||[]).map(clean).filter(Boolean).join('|').toUpperCase();
  const hints=[];
  const add=(pattern,hint)=>{if(pattern.test(text))hints.push(hint);};
  add(/APPROVED_SCOPE_TOWER_POSITION_INPUT_REQUIRED/,'실제 플레이어의 pointer/touch 좌표를 받아 배치·타워 위치를 결정하고 고정 좌표나 테스트 전용 배치를 사용하지 않는다.');
  add(/MOBILE_TOUCH_ACTION_NOT_CONNECTED/,'모바일 touch/pointer 입력을 실제 게임 액션 함수와 상태 변화에 직접 연결한다.');
  add(/EMPTY_OR_MISSING_WEB_ENTRYPOINT/,'빈 index.html을 실제 게임 진입 화면과 런타임으로 복구한다.');
  add(/LOCAL_RUNTIME_DEPENDENCY_MISSING/,'누락된 로컬 script/asset 의존을 실제 파일과 경로에 맞게 복구한다.');
  add(/VALIDATION_PROXY_NOT_REAL_GAMEPLAY/,'검증 단계·scope 버튼을 실제 gameplay UI로 사용하지 말고 진짜 게임 시작/입력/상태 진행 화면으로 교체한다.');
  add(/START_CONTROL_NOT_WIRED/,'시작 버튼을 실제 게임 초기화·입력 활성화·게임 상태 전환 함수에 직접 연결한다.');
  add(/MINIMUM_2_5D_PRESENTATION_REQUIRED|REAL_3D_GAMEPLAY_IMPLEMENTATION_REQUIRED/,'기존 책임 소스에서 실제 3D 메시·카메라·WebGL 렌더를 연결한다. CSS 원근·등각·parallax·2.5D와 표시 문구는 최종 3D 증거가 아니다. UI만 2D로 유지하고 같은 빌드의 모바일 런타임과 저장 호환을 검증한다.');
  add(/APPROVED_SCOPE_REAL_SPATIAL_STATE_REQUIRED/,'카운터나 가짜 상태 대신 실제 엔티티 x/y 위치와 공간 상태를 런타임 게임 루프에 연결한다.');
  add(/APPROVED_SCOPE_REAL_ENTITY_INTERACTION_REQUIRED/,'실제 런타임 엔티티가 이동·타게팅·충돌·공격 등 승인된 상호작용을 수행하게 연결한다.');
  add(/REAL_GAME_MECHANIC_COUNT_TOO_LOW/,'누락된 승인 gameplay mechanic을 실제 입력과 상태 변화가 있는 기능으로 구현하고 라벨·테스트 버튼으로 대체하지 않는다.');
  add(/REAL_GAME_SYSTEM_COUNT_REQUIRED/,'누락된 런타임 시스템을 실제 핵심 루프에 연결하고 단순 표시용 객체로 추가하지 않는다.');
  add(/COMPLETE_PLAYABLE_GAMEPLAY_CYCLE_REQUIRED/,'플레이어 입력 → 게임 상태 진행 → 결과·보상 또는 실패 → 재시작·다음 진행으로 이어지는 완전한 플레이 사이클을 만든다.');
  add(/RUN_RESULT_STATE_REQUIRED/,'런타임에 명시적인 playing/win/loss 결과 상태를 두고 실제 조건에서 전환되게 한다.');
  add(/WIN_CONDITION_REQUIRED/,'실제 플레이로 도달 가능한 승리 조건과 승리 상태 전환을 구현한다.');
  add(/LOSS_CONDITION_REQUIRED/,'실제 플레이에서 발생 가능한 패배 조건과 패배 상태 전환을 구현한다.');
  add(/INITIAL_30_MINUTE_PROXY_FORBIDDEN/,'시간 프록시나 검증용 우회 상태 대신 실제 gameplay 진행 상태로 초기 플레이 구간을 구성한다.');
  add(/WEB_TEST_HARNESS_FORBIDDEN|TEST_HARNESS_SCOPE_CONTROL_ID_FORBIDDEN/,'테스트 하네스·검증 전용 버튼·scope 제어 ID를 gameplay UI로 쓰지 말고 실제 플레이 입력 UI로 교체한다.');
  add(/MUSIC_MUTE_CONTROL_REQUIRED/,'실제 오디오 재생 상태에 연결된 mute 토글을 제공한다.');
  add(/MUSIC_VOLUME_CONTROL_REQUIRED/,'실제 오디오 볼륨에 연결된 사용자 volume control을 제공한다.');
  add(/PRESENTATION_RUNTIME_QUALITY_REQUIRED/,'승인 설계와 최신 아트북에서 게임별 아트 방향과 Style Lock을 먼저 확정한 뒤 플레이어·몬스터·배경을 컨셉과 지역 맥락에 맞게 실제 렌더링하고 idle/move/death를 포함한 연속 모션을 구현한다. 이모지·단순 도형·임시 모형 몹·무맥락 배경은 사용하지 않는다.');
  add(/ACTION_PRESENTATION_QUALITY_REQUIRED/,'액션·전투 게임은 idle/move/attack/hit/death를 실제 상태에 연결하고 공격을 anticipation/windup → active/contact → recovery/follow-through로 이어지게 하며 피격 VFX·SFX·화면/카메라 반응을 동일 impact 이벤트에 동기화한다.');
  add(/GENRE_PRESENTATION_IDENTITY_REQUIRED/,'현재 장르와 실제 규칙에서 HUD·아이콘·정보 우선순위·UI Motion Language를 다시 만들고 unrelated 장르의 공용 HUD 복사나 색만 다른 적을 제거한다.');
  add(/ENEMY_PRESENTATION_DISTINCTIVENESS_REQUIRED/,'적 종류별 실루엣·이동·공격·피격·사망·전투 역할 중 최소 하나 이상의 실제 차이를 만들고 색상만 다른 동일 모델을 별도 타입으로 인정하지 않는다.');
  add(/ACCESSIBILITY_RUNTIME_REQUIRED/,'핵심 텍스트 크기/대비/44px 터치 영역을 보장하고 색 하나만으로 상태를 구분하지 않으며 화면 흔들림·번쩍임·진동을 줄이는 접근성 제어를 실제 UI에 연결한다.');
  add(/COMMERCIAL_READINESS_REQUIRED/,'기존 POLISH_MOBILE과 runtime validation 안에서 첫 10분/장르 UI/아트/애니/피드백/오디오/성능/접근성/저장/콘텐츠 구조/수익화 UI 분리를 수리하고 별도 우회 파이프를 만들지 않는다.');
  add(/SCRIPT_SRC_FORBIDDEN/,'외부 script src 의존을 제거하고 허용된 기존 index.html 내부 런타임 코드로 유지한다.');
  add(/REAL_GAME_FOOTPRINT_TOO_SMALL|REAL_GAME_LOGIC_TOO_SMALL/,'문자 수를 채우지 말고 위 검증 실패를 해결하는 실제 gameplay 로직·상태·입력 연결을 추가한다.');
  return [...new Set(hints)].slice(0,12);
}
function inheritedDiagnosticEvidence(gameId='',relative='',queue={tasks:[]}){
  const prefix=`web-games/${clean(gameId)}/`,localFile=posix(relative).startsWith(prefix)?posix(relative).slice(prefix.length):posix(relative);
  for(const item of Array.isArray(queue?.tasks)?queue.tasks:[]){
    if(clean(item?.gameId)!==clean(gameId))continue;
    const evidence=(item?.evidence||[]).map(clean).filter(Boolean);
    const key=evidence.find(value=>value.startsWith('diagnostic-key:')&&value.endsWith(`:${localFile}`));
    if(!key)continue;
    const type=clean(key.slice('diagnostic-key:'.length,-(`:${localFile}`.length))).toUpperCase();
    const system=diagnosticResponsibleSystem(type);
    if(!system||!evidence.includes(`diagnostic:${type}`))continue;
    return[`diagnostic:${type}`,`diagnostic-key:${type}:${localFile}`,`diagnostic-responsibility-shadow:${system}`,'diagnostic-carryover:EXACT_WEB_REPAIR'];
  }
  return[];
}

function findWebAssessmentTask(project,repoRoot,queue){
  if(project.engine!=='web'||project.releaseState!=='development-confirmed')return null;
  const relative=`${posix(project.projectPath)}/index.html`,file=sourceFile(repoRoot,relative),missing=!fs.existsSync(file);
  if(missing){
    const id=nextCausalGenerationId(queue,`${project.gameId}-web-base-implementation`);if(!id)return null;
    const goal=`[WEB_BASE_IMPLEMENTATION] FULL_WEB_GAME_REBUILD SOURCE_ROOT_BOOTSTRAP_ALLOWED\n게임: ${project.name||project.gameId}\n승인 설계와 scope를 읽고 게임별 아트 방향과 Style Lock을 먼저 확정한 뒤 Vibe가 실제 플레이 가능한 모바일 Web 1차 baseline을 새로 구현한다. Web 단계에서 플레이어·몬스터·배경을 컨셉과 지역 맥락에 맞는 실제 표현으로 만들고 그래픽을 후순위로 미루지 않는다. 최종 게임플레이 공간은 최소 2.5D 이상으로 제작하며 평면 2D 단독 월드·이모지 그리드·검증 카드 화면은 완성 상태로 인정하지 않는다. 액션·전투가 있는 게임은 idle/move/attack/hit/death를 실제 상태에 연결하고 공격·피격·사망 모션과 VFX/SFX를 실제 판정 시점에 동기화한다. 이모지·단순 도형·임시 모형 몹·무맥락 배경은 PASS 근거로 인정하지 않으며, 장르와 실제 규칙에서 UI/애니메이션을 별도로 만들고 첫 10분·오디오·모바일 성능·접근성·저장 안정성·콘텐츠 구조까지 Commercial Readiness를 기존 검증 파이프 안에서 만족해야 한다. 이 Web 표현 기준이 런타임에서 성립한 뒤에만 Roblox/Unity/UEFN 이관 대상으로 본다. 검증된 경험과 transformative recombination context는 참고하되 원본 코드·원본 에셋·식별자를 복사하지 않는다. 회사/홈페이지 정책 파일은 수정하지 않는다.`;
    const out=task(id,project,goal,[relative],'owner-immediate','medium',['owner-directive:webgame-first','web-stage:WEB_BASE_IMPLEMENTATION','source-root-bootstrap-required','full-web-game-rebuild','existing-web-source:MISSING']);out.ownerDirective=true;out.speculativeEligible=false;return out;
  }
  const queueState=clean(project.queueCanonicalState).toUpperCase(),queueStep=clean(project.queueCurrentStep).toUpperCase();
  if(queueState==='WEB_VIBE_REPAIR_REQUIRED'||queueStep==='VIBE_WEB_REPAIR'){
    const id=nextCausalGenerationId(queue,`${project.gameId}-web-runtime-repair`);if(!id)return null;
    const runtimeFailureEvidence=compactRuntimeFailureEvidence({
      requestedStage:project.queueVibeWebRequestedStage,
      implementationReason:project.queueVibeWebImplementationReason,
      routingBlockers:project.queueRoutingBlockers,
      strictHardFailures:project.queueStrictImplementationHardFailures,
      developmentBlockers:project.developmentValidation?.blockers,
      lastValidationAt:project.queueWebValidationLastAttemptAt
    });
    const runtimeRepairHints=webRepairImplementationHints(runtimeFailureEvidence);
    const runtimeHintContext=runtimeRepairHints.length?`\n[WEB_REPAIR_IMPLEMENTATION_HINTS]\n- ${runtimeRepairHints.join('\n- ')}`:'';
    const runtimeFailureContext=runtimeFailureEvidence.length
      ?`\n[COMPANY_RUNTIME_FAILURE_EVIDENCE]\n${runtimeFailureEvidence.join('\n')}${runtimeHintContext}\n위 실패 증거와 현재 index.html을 직접 대조해서 실제 누락/오동작 책임 영역을 최소 범위로 수정한다. no-op 수정은 금지한다.`
      :'\n[COMPANY_RUNTIME_FAILURE_EVIDENCE]\n구체 실패 증거가 아직 비어 있으면 현재 Web validation 계약과 index.html을 대조해 실제 검증 실패를 만드는 가장 작은 누락 기능을 찾아 최소 1개 이상 실질 수정한다. no-op 수정은 금지한다.';
    const goal=`[WEB_REPAIR] 게임: ${project.name||project.gameId}\ncompany-runtime이 WEB_VIBE_REPAIR_REQUIRED로 반환한 기존 Web 소스를 현재 승인 설계와 검증 근거에 맞춰 직접 수리한다. 기존 게임 정체성·세이브·핵심 루프를 보존하고 실패 원인 책임 영역만 수정한다. 그래픽 결함이 원인이면 승인 설계/아트북의 게임별 아트 방향과 Style Lock을 기준으로 플레이어·몬스터·배경·모션을 실제 화면에서 직접 고치며 임시 모형 몹이나 컨셉과 맞지 않는 배경을 남긴 채 PASS 처리하지 않는다. 액션·전투 게임은 idle/move/attack/hit/death와 공격·피격·사망 전환을 실제 상태에 연결한다. Web gameplay/runtime/strict/promotion 게이트는 약화하지 않으며 회사/홈페이지 정책 파일은 수정하지 않는다.${runtimeFailureContext}`;
    const diagnosticEvidence=inheritedDiagnosticEvidence(project.gameId,relative,queue);
    const out=task(id,project,goal,[relative],'owner-immediate','medium',['owner-directive:webgame-first','web-stage:WEB_REPAIR','company-runtime-state:WEB_VIBE_REPAIR_REQUIRED','recovery-exact-stage:WEB_REPAIR','preserve-existing-game',...diagnosticEvidence]);out.ownerDirective=true;out.speculativeEligible=false;return out;
  }
  const id=`${project.gameId}-existing-web-assessment-v1`;if(hasTask(queue,id))return null;
  const goal=`[EXISTING_WEB_ASSESS_AND_IMPLEMENT]\n게임: ${project.name||project.gameId}\n기존 Web 소스를 먼저 읽고 승인 설계와 비교하며 게임별 아트 방향과 Style Lock도 함께 확정한다. exploration의 EXISTING_WEB_STRATEGY가 KEEP_AND_CONTINUE면 현재 구조를 보존하며 필요한 개발만 이어가고, PARTIAL_REPAIR면 문제 책임 영역만 수정하고, MAJOR_REWORK면 쓸 수 있는 시스템·세이브·핵심 루프를 보존한 채 큰 결함을 재구성한다. FULL_REBUILD는 exploration이 실제 게임성 신호와 승인 scope 근거가 부족하다고 판정한 경우에만 허용한다. 파일 존재 여부나 프로토타입 문구 하나만으로 전체 재구축을 결정하지 않는다. KEEP 여부와 무관하게 Web에서 플레이어·몬스터·배경·모션 표현을 실제 컨셉과 대조하고, 임시 도형/모형 몹/무맥락 배경을 완성 상태로 인정하지 않는다. 액션·전투 게임은 idle/move/attack/hit/death와 공격·피격·사망 애니메이션이 실제 상태에 연결돼야 하며 이 Web 표현 기준이 런타임에서 성립한 뒤에만 Roblox/Unity/UEFN 이관 대상으로 본다. 검증된 학습은 새 코드·새 에셋 표현으로 재조합하고 기존 게임 정체성과 승인 설계를 유지한다.`;
  let out=task(id,project,goal,[relative],'owner-immediate','medium',['owner-directive:webgame-first','web-stage:WEB_BASE_IMPLEMENTATION','existing-web-assessment-required','strategy-decision:EXPLORATION','prototype-marker-alone-cannot-force-rebuild']);
  out.ownerDirective=true;
  out.speculativeEligible=false;
  out=attachGameSpecificBuildUpDirective(out,project,repoRoot,queue);
  if(clean(out?.buildUpDirective?.primaryFocus).toUpperCase()==='PRESENTATION'){
    out=applyAdaptiveGraphicsReplacementContract(out,project,'ASSET_ADAPTATION',repoRoot);
  }
  return out;
}
function findUnityWebFirstStageTask(project,repoRoot,queue){
  if(project.firstStageUnityWeb!==true||!['development-confirmed','release-confirmed'].includes(project.releaseState))return null;
  const root=posix(project.projectPath);
  if(root!==`unity-games/${project.gameId}`)return null;
  const readiness=readUpperPlatformReadiness(repoRoot,project.gameId);
  if(readiness.pass===true)return null;
  const readinessReason=clean(readiness.reason)||'READINESS_EVIDENCE_MISSING';
  const floorSource=readJson(sourceFile(repoRoot,`${root}/unity-web-floor-source.json`),{});
  const bootstrapGraphicsBlocked=floorSource?.presentationState==='BOOTSTRAP_REQUIRES_GRAPHICS_BUILDUP'||floorSource?.upperPlatformReady===false;
  const multiplayerRepairRequired=readiness?.data?.criteria?.qa?.multiplayerRequired===true&&readiness?.data?.criteria?.qa?.multiplayerPass!==true;
  const coreRel=`${root}/Assets/Scripts/GameCore.cs`;
  const runtimeRel=`${root}/Assets/Scripts/RuntimeBootstrap.cs`;
  const floorRuntimeRel=`${root}/Assets/Scripts/UnityWebFloorGame.cs`;
  const nativeVisualRel=`${root}/Assets/Scripts/PrototypeAnimatedVisuals.cs`;
  const projectVersionRel=`${root}/ProjectSettings/ProjectVersion.txt`;
  const manifestRel=`${root}/Packages/manifest.json`;
  const projectReady=fs.existsSync(sourceFile(repoRoot,projectVersionRel))
    &&fs.existsSync(sourceFile(repoRoot,manifestRel))
    &&((fs.existsSync(sourceFile(repoRoot,coreRel))&&fs.existsSync(sourceFile(repoRoot,runtimeRel)))
      ||fs.existsSync(sourceFile(repoRoot,floorRuntimeRel)));
  const runtime=readText(sourceFile(repoRoot,
    fs.existsSync(sourceFile(repoRoot,runtimeRel))?runtimeRel:floorRuntimeRel));
  const qaSource=[runtime,readText(sourceFile(repoRoot,nativeVisualRel))].join('\n');
  let buildWebReady=false;
  const editorRoot=sourceFile(repoRoot,`${root}/Assets/Editor`);
  if(fs.existsSync(editorRoot)){
    const stack=[editorRoot];
    while(stack.length&&!buildWebReady){
      const current=stack.pop();
      for(const entry of fs.readdirSync(current,{withFileTypes:true})){
        const full=path.join(current,entry.name);
        if(entry.isDirectory()){stack.push(full);continue;}
        if(entry.isFile()&&entry.name.endsWith('.cs')&&/\bBuildWeb\s*\(/.test(readText(full))){buildWebReady=true;break;}
      }
    }
  }
  const qaReady=/JAEWOON_UNITY_WEB_QA\s+BOOT/.test(runtime)
    &&/JAEWOON_UNITY_WEB_QA\s+STATE/.test(runtime)
    &&/JAEWOON_UNITY_WEB_QA\s+MOBILE_TARGET/.test(runtime)
    &&/JAEWOON_UNITY_WEB_QA\s+MOBILE_INPUT/.test(runtime)
    &&/JAEWOON_UNITY_WEB_QA\s+CORE_FUN/.test(runtime)
    &&/Application\.absoluteURL\.Contains\("qa=1"\)/.test(runtime)
    &&/JAEWOON_UNITY_WEB_QA\s+MESH_INTEGRITY/.test(qaSource)
    &&/JAEWOON_UNITY_WEB_QA\s+SPATIAL_DEPTH/.test(qaSource);
  const repairState=clean(project.queueCanonicalState).toUpperCase()==='WEB_VIBE_REPAIR_REQUIRED'
    ||clean(project.queueCurrentStep).toUpperCase()==='VIBE_WEB_REPAIR';

  if(!projectReady){
    const id=nextCausalGenerationId(queue,`${project.gameId}-unity-web-base-implementation`);if(!id)return null;
    const goal=`[UNITY_WEB_BASE_IMPLEMENTATION] UNITY_PROJECT_SOURCE_ROOT_BOOTSTRAP_ALLOWED
게임: ${project.name||project.gameId}
1차 Web 게임 원본을 unity-games/${project.gameId}/ Unity 프로젝트로 제작한다. HTML/Canvas/PlayCanvas 신규 게임을 만들지 않는다.
승인 설계의 핵심 게임 규칙·수치·맵·전투·퀘스트·아이템·멀티 규칙·저장 의미를 보존하고 실제 Unity C# 게임으로 구현한다.
GameCore.cs에는 게임 상태/데이터/규칙 책임을 두고 RuntimeBootstrap.cs에는 실제 실행/입력/UI/씬 연결 책임을 둔다. 한 파일에 모든 책임을 몰아넣지 않는다.
Unity Input System 기반 모바일 입력을 사용하고, ?qa=1에서는 Digit1=실제 첫 플레이 진입, Space=실제 핵심 행동, KeyR=실제 안전 복귀/리셋을 기존 게임 함수에 연결한다. QA 전용 가짜 보상/승리/상태 덮어쓰기는 금지한다.
실제 화면의 모바일 핵심 액션 컨트롤 위치를 JAEWOON_UNITY_WEB_QA MOBILE_TARGET role=action x=<0..1> y=<0..1>로 내보내고, 그 실제 컨트롤이 Pointer/Touch 입력으로 작동했을 때만 MOBILE_INPUT role=action status=PASS를 남긴다. 키보드 QA 입력으로 MOBILE_INPUT을 찍으면 안 된다.
JAEWOON_UNITY_WEB_QA BOOT/STATE와 장르에 맞는 START 또는 REGION, ACTION 또는 ATTACK, PROGRESS 또는 REWARD 실제 런타임 증거를 남긴다.
장르 핵심 루프가 실제 게임 상태로 완료된 순간에만 CORE_FUN status=PASS loop=<genre-specific-loop>를 남긴다. 단순 시작/버튼 클릭/문구 표시만으로 CORE_FUN을 찍지 않는다.
실제 게임 화면은 2D·2.5D나 평면 스프라이트를 최종 장면으로 사용하지 않고 Unity의 3D Scene·MeshFilter/MeshRenderer(또는 SkinnedMeshRenderer)·입체 공간/카메라/조명을 구현한다. placeholder primitive 중심 화면도 완료로 인정하지 않는다. 게임 개체는 company-asset-library.json에 등록된 내부 공용 3D 모델만 사용하고, 장르·다른 게임·원본 플랫폼별 인위적 사용 상한을 두지 않는다. 다른 플랫폼 모델은 Unity 네이티브로 변환하며, 재질·파츠·실루엣·모션으로 게임별 개성을 보존한다. 외부 미등록 자산 직접 사용을 금지하며 2D UI/텍스처/오디오만 보조로 허용한다.
시스템이 생성하는 Packages/ProjectSettings/WebBuild.cs는 빌드 뼈대일 뿐 게임 구현이 아니다. 게임플레이 소스는 Vibe가 직접 구현한다.
모든 게임에서 실제 MeshFilter 삼각형·재질을 검사한 Unity 런타임 MESH_INTEGRITY 증거(inspected>0, validMeshes=inspected, triangles>0, materialPass=1, texturePass=1)를 계산해서 출력해야 한다. SPATIAL_DEPTH 증거도 실제 Unity 컴포넌트에서 cameraPerspective=1, worldMeshes3d>=2, worldDepthCm>=50, gameplayActors3d>=1, spriteGameplayActors=0을 측정해 출력한다. 숫자 하드코딩·가짜 PASS는 금지한다. Unity Web에서 실제 3D 첫 플레이 사이클을 완성한 뒤 모바일 브라우저/저장/독립 QA·회귀검증으로 넘긴다.`;
    const out=task(id,{...project,engine:'unity',target:'unity'},goal,[coreRel,runtimeRel],'owner-immediate','high',[
      'owner-directive:webgame-first',
      'web-stage:WEB_BASE_IMPLEMENTATION',
      'unity-web-first-stage',
      'owner-unity-web-native-3d-required',
      'source-root-bootstrap-required',
      'unity-web-source-root-bootstrap-required',
      'canonical-source:unity-games',
      'web-build-output:web-games',
      'post-web-platform-pipeline:unchanged'
    ]);
    out.ownerDirective=true;
    out.speculativeEligible=false;
    out.workUnits=6;
    return attachGameSpecificBuildUpDirective(out,project,repoRoot,queue);
  }

  if(repairState||!buildWebReady||!qaReady||readiness.pass!==true){
    // 소스에서 실제 2D 컴포넌트 참조를 확인해, 런타임 실패로 오인하기 전에 원본 시각 책임 파일을 지정한다.
    // 주석·문자열은 기존 Unity Web 소스 검증기와 동일하게 판정에서 제외한다.
    const nativeVisualSource=readText(sourceFile(repoRoot,nativeVisualRel));
    const executableVisualSource=nativeVisualSource.replace(/@?"(?:""|\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\/\*[\s\S]*?\*\/|\/\/[^\n]*/g,' ');
    const native2dGameplayDetected=/\b(?:Rigidbody2D|Collider2D|BoxCollider2D|CircleCollider2D|PolygonCollider2D|CapsuleCollider2D|EdgeCollider2D|CompositeCollider2D|Physics2D|SpriteRenderer|Tilemap|TilemapRenderer|TilemapCollider2D|SpriteShapeRenderer)\b/u.test(executableVisualSource);
    const id=nextCausalGenerationId(queue,`${project.gameId}-unity-web-repair`);if(!id)return null;
    const reasons=[
      repairState?'company-runtime:WEB_VIBE_REPAIR_REQUIRED':'',
      !buildWebReady?'BUILD_WEB_METHOD_MISSING':'',
      !qaReady?'UNITY_WEB_QA_CONTRACT_MISSING':'',
      native2dGameplayDetected?'UNITY_WEB_2D_GAMEPLAY_FORBIDDEN_REDEVELOP_3D':'',
      readiness.pass!==true?'UPPER_PLATFORM_READINESS:'+readinessReason:'',
      bootstrapGraphicsBlocked?'GRAPHICS_BUILDUP_REQUIRED':'',
      multiplayerRepairRequired?'MULTIPLAYER_2PLUS_AUTHORITATIVE_SYNC_REQUIRED':''
    ].filter(Boolean).join('|');
    const goal=`[UNITY_WEB_DEVELOPMENT_FLOOR_REPAIR] 게임: ${project.name||project.gameId}
기존 unity-games/${project.gameId}/ canonical Unity 프로젝트를 직접 읽고 UPPER_PLATFORM_DEVELOPMENT_READY 실패 원인을 실제 코드·그래픽에서 수정한다. 기존 게임 규칙·수치·저장·핵심 루프를 임의로 바꾸지 않는다.
이 Unity Web 수리는 기존 GameCore/RuntimeBootstrap/필요한 Editor 빌드 파일을 우선 수정하고, 실제 3D 메시 검증 결함이 확인되면 현존하는 PrototypeAnimatedVisuals 책임 C#도 같은 작업에서 직접 수정한다. 그 외 native asset은 기존 ASSET_DEVELOPMENT 제작 루프가 담당하며 같은 파일 수정 충돌은 기존 Work Lock으로 직렬화한다.
필수 수리 근거: ${reasons||'UPPER_PLATFORM_READINESS_REPAIR'}.
코드: 시작→플레이→진행/보상→종료 또는 재시도 핵심 루프가 실제 상태 변화로 이어지고 치명 오류·진행 소프트락이 없어야 한다.
그래픽: 기존 2D·2.5D 플레이 화면은 전부 기존 Unity C# 책임 소스 안에서 3D 장면/입체 메시/공간 카메라로 재개발한다. 캐릭터·적·환경·장비는 company-asset-library.json에 등록된 내부 3D 원본만 실제 사용한다. 다른 장르/기존 게임에서 사용한 모델도 컨셉에 맞으면 재활용하고, 모듈 파츠·비율·재질·실루엣·애니메이션을 변경해 시각 중복을 막는다. 신규 외부 모델을 직접 바인딩하지 않는다. 기존 게임 규칙·세이브·보상은 그대로 둔다. MESH_INTEGRITY 외에 SPATIAL_DEPTH source=UNITY_WORLD_MESH_DEPTH를 실제 카메라·깊이·배우 메시로 측정하고 2D SpriteRenderer 배우를 차단한다. 가짜 계측/PASS는 금지한다.
브라우저: WebGL 빌드 후 실제 모바일 브라우저 입력·핵심 행동·진행·저장복구가 다시 검증 가능해야 한다.
QA: Independent QA와 Regression을 약화하지 않는다. 설계상 멀티가 필요하면 실제 2명 이상 상태 동기화와 authoritative sync 증거 없이는 PASS 처리하지 않는다.
MOBILE_TARGET은 실제 화면 컨트롤 위치여야 하고 MOBILE_INPUT은 브라우저 Pointer/Touch가 그 실제 컨트롤을 작동시킨 뒤에만 기록한다. CORE_FUN은 장르 핵심 루프가 실제 진행/보상까지 완료된 뒤에만 PASS로 기록한다.
UPPER_PLATFORM_DEVELOPMENT_READY의 DESIGN/CODE/GRAPHICS/WEBGL_BUILD/ACTUAL_PLAY/QA/PORTABILITY 7개 기준을 우회하거나 boolean만 조작하는 수정은 금지한다. 회사/홈페이지 정책 파일은 수정하지 않는다.`;
    // 기존 Unity 게임의 2D·2.5D 게임플레이 표현은 원본 시각 책임 파일에서 직접 3D로 교체한다.
    // 관련 없는 UI 스프라이트와 저장·전투 로직은 그대로 둔다.
    const nativeVisualNeeded=Boolean(nativeVisualSource)
      &&(readinessReason==='READINESS_NATIVE_3D_MESH_EVIDENCE_REQUIRED'
        ||readiness?.data?.criteria?.graphics?.native3dVerified===false
        ||native2dGameplayDetected
        ||/\b2[._]?5D\b|\b2D\s*(?:player|enemy|actor|character|NPC|몬스터|캐릭터)/i.test(nativeVisualSource));
    const files=[coreRel,runtimeRel,floorRuntimeRel,...(nativeVisualNeeded?[nativeVisualRel]:[])]
      .filter(relative=>fs.existsSync(sourceFile(repoRoot,relative)));
    if(!buildWebReady){
      const editorDir=sourceFile(repoRoot,`${root}/Assets/Editor`);
      if(fs.existsSync(editorDir)&&fs.statSync(editorDir).isDirectory()){
        const stack=[editorDir];
        while(stack.length&&files.length<8){
          const current=stack.pop();
          let entries=[];
          try{entries=fs.readdirSync(current,{withFileTypes:true});}catch{continue;}
          for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
            const full=path.join(current,entry.name);
            if(entry.isDirectory()){stack.push(full);continue;}
            if(entry.isFile()&&/\.cs$/i.test(entry.name))files.push(posix(path.relative(repoRoot,full)));
            if(files.length>=8)break;
          }
        }
      }
    }
    if(!files.length)return null;
    const out=task(id,{...project,engine:'unity',target:'unity'},goal,files,'owner-immediate','medium',[
      'owner-directive:webgame-first',
      'web-stage:WEB_REPAIR',
      'unity-web-first-stage',
      'owner-unity-web-native-3d-required',
      'unity-web-development-floor:v1',
      ...(native2dGameplayDetected?['unity-web-native-2d-source-confirmed:YES',
        'unity-web-source-failure:UNITY_WEB_2D_GAMEPLAY_FORBIDDEN_REDEVELOP_3D']:[]),
      'platform-responsibility-split:unity-web-core-runtime',
      'same-game-cross-platform-parallel:responsible-files-only',
      'upper-platform-readiness:'+readinessReason,
      bootstrapGraphicsBlocked?'graphics-buildup-required':'graphics-buildup-evaluate',
      multiplayerRepairRequired?'multiplayer-2plus-authoritative-sync-required':'multiplayer-gate-context-evaluated',
      'company-runtime-state:'+clean(project.queueCanonicalState||'UNKNOWN'),
      'preserve-existing-game'
    ]);
    out.ownerDirective=true;
    out.speculativeEligible=false;
    return attachGameSpecificBuildUpDirective(out,project,repoRoot,queue);
  }
  return null;
}

function findUnityTask(project,repoRoot,queue){const projectPath=posix(project.projectPath),runtimeRel=`${projectPath}/Assets/Scripts/RuntimeBootstrap.cs`,coreRel=`${projectPath}/Assets/Scripts/GameCore.cs`,motionRel=`${projectPath}/Assets/Scripts/PrototypeAnimatedVisuals.cs`,runtime=readText(sourceFile(repoRoot,runtimeRel)),core=readText(sourceFile(repoRoot,coreRel)),motion=readText(sourceFile(repoRoot,motionRel));if(runtime&&core&&core.includes('["field-4"]')&&!runtime.includes('FIELD 4')&&!hasTask(queue,`${project.gameId}-region-controls-4-7`))return task(`${project.gameId}-region-controls-4-7`,project,'GameCatalog에 이미 존재하는 field-4, field-5, field-6, jungle 지역을 RuntimeBootstrap 이동 UI에 연결한다. 기존 RegionDefinition.recommendedLevelMin을 사용하고 전투 수치·보상·세이브·지역 데이터는 변경하지 않는다.',[runtimeRel],'high');if(core&&core.includes('public List<string> ownedWeapons')&&!core.includes('Player.ownedWeapons ??=')&&!hasTask(queue,`${project.gameId}-save-null-guards`))return task(`${project.gameId}-save-null-guards`,project,'GameCore.Load 직후 오래되거나 불완전한 JSON 세이브에서 ownedWeapons, ownedArmors, completedHiddenQuests가 null이면 빈 목록으로 복구한다. SaveKey, 데이터 버전, 수치와 소유 의미는 변경하지 않는다.',[coreRel]);if(motion&&motion.includes('public void PlayTravelToBattle()')&&!/PlayTravelToBattle\(\)[\s\S]{0,500}StopCoroutine\(_combatRoutine\)/.test(motion)&&!hasTask(queue,`${project.gameId}-motion-routine-safety`))return task(`${project.gameId}-motion-routine-safety`,project,'PrototypeAnimatedVisuals에서 전투 코루틴 중 새 이동 모션을 시작할 때 이전 combat routine을 안전하게 중지해 애니메이션 상태 덮어쓰기를 막는다. 전투 판정 타이밍·데미지·보상·에셋은 변경하지 않는다.',[motionRel]);return null;}
function diagnosticKey(issue,micro){return`${clean(issue?.type)||'UNKNOWN'}:${posix(micro?.file)||'unknown'}`;}
function diagnosticSeen(queue,key){return queue.tasks.some(item=>(item.evidence||[]).some(e=>clean(e)===`diagnostic-key:${key}`));}
function diagnosticTaskId(project,rows){const token=rows.map(({issue,micro})=>`${clean(issue?.type)}-${posix(micro?.file)}`).join('-').replace(/[^a-zA-Z0-9]+/g,'-').replace(/^-|-$/g,'').slice(-72)||'issues';return`${project.gameId}-diagnostic-bundle-${token}`;}
function findWebDiagnosticTask(project,repoRoot,queue){
  if(project.engine!=='web'||project.releaseState!=='development-confirmed')return null;
  const root=sourceFile(repoRoot,project.projectPath);if(!fs.existsSync(root))return null;
  let report;try{report=diagnoseGame(root,{maxIssues:20});}catch{return null;}
  const rows=[];
  for(const issue of report.issues||[]){
    const micro=microTaskFromIssue(issue);if(!micro?.file||!micro?.goal)continue;
    const key=diagnosticKey(issue,micro);if(diagnosticSeen(queue,key))continue;
    rows.push({issue,micro,key});if(rows.length>=4)break;
  }
  if(!rows.length)return null;
  const id=diagnosticTaskId(project,rows);if(hasTask(queue,id))return null;
  const files=[...new Set(rows.map(({micro})=>`${posix(project.projectPath)}/${posix(micro.file)}`))];
  const priorities=rows.map(({issue})=>SEVERITY_PRIORITY[clean(issue.severity).toLowerCase()]||'normal');
  const priority=priorities.includes('critical')?'critical':priorities.includes('high')?'high':priorities.includes('normal')?'normal':'low';
  const estimatedRisk=rows.some(({micro})=>micro.repairMode!=='RULE_PATCH')?'medium':'low';
  const goals=rows.map(({micro},i)=>`${i+1}. ${micro.goal}`);
  const evidence=rows.flatMap(({issue,micro,key})=>[`diagnostic:${clean(issue.type)||'UNKNOWN'}`,`diagnostic-key:${key}`,`diagnostic-severity:${clean(issue.severity)||'unknown'}`,`repair-mode:${clean(micro.repairMode)||'MODEL'}`]);
  const out=task(id,project,`[DIAGNOSTIC_BUNDLE] 같은 기능 경계의 관련 문제를 한 번에 해결한다.\n${goals.join('\n')}\n각 수정 후 해당 파일의 접근성/모바일 입력/기본 성능·문법 안정성도 함께 확인한다.`,files,priority,estimatedRisk,evidence);
  out.workUnits=Math.max(3,Math.min(6,rows.length+1));
  return out;
}
const ADAPTIVE_GRAPHICS_REPLACEMENT_SURFACES=Object.freeze([
  'BACKGROUND','TERRAIN','ENVIRONMENT','BUILDING','PROP','LANDMARK',
  'CHARACTER','MONSTER','CREATURE','WEAPON','ITEM','EQUIPMENT','MATERIAL','TEXTURE',
  'VFX','MOTION','ANIMATION','MENU','MAIN_MENU','LOBBY_OR_HUB','LOADING_TRANSITION','FIRST_PLAY_GUIDANCE','HUD','INVENTORY_UI','SHOP_UI','CRAFT_UI','QUEST_UI','SETTINGS_UI','RESULT_UI','ICON','TYPOGRAPHY',
  'CAMERA_PRESENTATION','ENVIRONMENTAL_PRESENTATION','AUDIO_PRESENTATION_WHEN_RELEVANT'
]);
const ADAPTIVE_GRAPHICS_REUSE_MODES=Object.freeze([
  'DIRECT_REUSE_WHEN_ALREADY_CONCEPT_MATCHED',
  'ADAPT_RESTYLE_AND_RETARGET',
  'TRANSFORMATIVE_RECOMBINATION_FROM_MULTIPLE_COMPATIBLE_REFERENCES',
  'NEW_PROJECT_SPECIFIC_EXPRESSION_WHEN_REUSE_WOULD_BE_WEAKER'
]);
const MENU_EXPERIENCE_SURFACES=Object.freeze(['MAIN_MENU','LOBBY_OR_HUB','LOADING_TRANSITION','FIRST_PLAY_GUIDANCE','INVENTORY_UI','SHOP_UI','CRAFT_UI','QUEST_UI','SETTINGS_UI','RESULT_UI']);
const MENU_EXPERIENCE_PATTERN_FAMILIES=Object.freeze({
  MAIN_MENU:Object.freeze(['CINEMATIC_HERO','WORLD_INTEGRATED_HUB','COMPACT_ACTION','PROJECT_SPECIFIC_HYBRID']),
  LOBBY_OR_HUB:Object.freeze(['WORLD_SPACE_SOCIAL_LOBBY','SESSION_READY_ROOM','COMPACT_SOLO_HUB','PROJECT_SPECIFIC_HYBRID']),
  LOADING_TRANSITION:Object.freeze(['ASSET_READINESS_PROGRESS','WORLD_STREAMING_STATUS','SESSION_JOIN_STATUS','PROJECT_SPECIFIC_HYBRID']),
  FIRST_PLAY_GUIDANCE:Object.freeze(['ACTION_FIRST_TUTORIAL','CONTEXTUAL_HELP','GENRE_SPECIFIC_CONTENT_NOTICE','PROJECT_SPECIFIC_HYBRID']),
  INVENTORY_UI:Object.freeze(['GRID_LOADOUT','CATEGORY_LIST_DETAIL','QUICKSLOT_FIRST','PROJECT_SPECIFIC_HYBRID']),
  SHOP_UI:Object.freeze(['CATALOG_COMPARE','MERCHANT_CONTEXT','UPGRADE_FIRST','PROJECT_SPECIFIC_HYBRID']),
  CRAFT_UI:Object.freeze(['RECIPE_TREE','STATION_CONTEXT','MATERIAL_FIRST','PROJECT_SPECIFIC_HYBRID']),
  QUEST_UI:Object.freeze(['TRACKER_BOARD','JOURNAL_CHAIN','WORLD_OBJECTIVE','PROJECT_SPECIFIC_HYBRID']),
  SETTINGS_UI:Object.freeze(['TAB_PANEL','QUICK_OVERLAY','ACCESSIBILITY_FIRST','PROJECT_SPECIFIC_HYBRID']),
  RESULT_UI:Object.freeze(['RUN_SUMMARY','REWARD_BREAKDOWN','NEXT_OBJECTIVE','PROJECT_SPECIFIC_HYBRID'])
});

function buildAdaptiveGraphicsReplacementContract(project={},pass='ASSET_ADAPTATION',repoRoot=process.cwd()){
  // 기존 게임 소스에 있는 UI 동작만 외부 UX 원칙 및 내부 라이브러리와 선택적으로 매칭한다.
  const gameRoot=posix(project.projectPath);
  const uiSources=presentationSourcesForProject(project,repoRoot)
    .filter(file=>gameRoot&&file.startsWith(gameRoot+'/')&&!file.split('/').includes('..'))
    .map(file=>{
      const content=readText(sourceFile(repoRoot,file)).slice(0,64000);
      const hits=content.split(/\r?\n/).filter(line=>{
        const v=line.trim();
        return v&&!/^(?:\/\/|--|#|\/\*)/.test(v)
          &&/(?:ScreenGui|ScrollingFrame|TextButton|ImageButton|Button|UI|HUD|Menu|Inventory|Craft|Shop|Quest|Panel|Canvas|GUILayout|UIDocument|VisualElement|SetActive|addEventListener|onclick|Activated|OnClick|메뉴|인벤|제작|퀘스트|상점|장비)/i.test(v);
      }).slice(0,42);
      const actionable=hits.some(row=>/(?:\(|=>|=|<button|ScreenGui|Canvas|GUILayout|VisualElement|SetActive|addEventListener|onclick|Activated)/i.test(row));
      return{file,context:actionable?hits.join(' ').slice(0,8000):'',sourceHash:stableHash(content)};
    }).filter(row=>row.context);
  // 현재 UI 책임 소스는 경량 조사한다. 전체 게임 분석은 기존 BUILD_UP 경로만 수행한다.
  // 반복 화면 작업이 같은 게임의 전체 리소스를 중복 스캔하지 않는다.
  let availableLibraryPaths=[];
  try{
    availableLibraryPaths=fs.readdirSync(sourceFile(repoRoot,'assets'),{withFileTypes:true})
      .filter(row=>row.isFile()&&/^[a-z][a-z0-9-]*\.js$/i.test(row.name))
      .map(row=>'assets/'+row.name).sort();
  }catch{}
  const nativeUI=clean(project.engine).toLowerCase()==='unity'?(studioQualityLane(project)==='unity-web'?'UNITY_WEB':'UNITY_APP'):clean(project.engine).toUpperCase();
  const uiContract=uiSources.length?buildInterfaceBlueprintContract({
    design:{identity:project.name||project.gameId,genre:project.genre||project.category||''},
    source:{sourceAnchors:uiSources.map(row=>({file:row.file,symbol:row.file.split('/').at(-1),context:row.context}))},
    files:uiSources.map(row=>row.file),
    mode:'EXISTING_PLAY_PRESENTATION',focus:'PRESENTATION',enabled:true,platform:nativeUI,availableLibraryPaths
  }):null;
  const algorithms=(uiContract?.externalAlgorithms||[])
    .filter(row=>uiSources.some(src=>INTERFACE_EXTERNAL_ALGORITHMS.some(candidate=>candidate.id===row.id&&candidate.match.test(src.context))))
    .map(row=>({
    id:row.id,principle:row.principle,sourceUrl:row.sourceUrl,
    sourceFiles:uiSources.filter(source=>INTERFACE_EXTERNAL_ALGORITHMS.some(candidate=>candidate.id===row.id&&candidate.match.test(source.context))).map(source=>source.file),
    optional:true,runtimeVerified:false
  }));
  const internalTools=(uiContract?.internalToolMatches||[]).filter(row=>row.status==='SOURCE_SIGNAL_MATCH_UNVERIFIED').map(row=>({
    id:row.id,library:row.library,screens:row.screens,integration:row.integration,optional:true,automaticImport:false,runtimeVerified:false
  }));
  const internalLibraryMatches=(uiContract?.internalLibraryMatches||[]).filter(row=>row.status==='SOURCE_SIGNAL_MATCH_UNVERIFIED')
    .map(row=>({id:row.id,library:row.library,sourceFiles:row.sourceFiles,
      integration:row.integration,optional:true,automaticImport:false,runtimeVerified:false}));
  const existingGameInterfaceSync=Object.freeze({
    version:1,mode:'OPTIONAL_EXISTING_GAME_INTERFACE_AUTO_MATCH',sourceFingerprint:stableHash(uiSources.map(row=>row.file+':'+row.sourceHash).join('|')),
    sourceFiles:uiSources.map(row=>row.file),platformBinding:menuPlatformBindingProfile(project),
    externalAlgorithms:algorithms,internalToolMatches:internalTools,
    internalLibraryMatches,firstPartyLibraryCount:uiContract?.firstPartyLibraryCount||0,
    assetLibrarySelection:'EXISTING_CANONICAL_ASSET_LIBRARY_WITH_LICENSE_GATE',
    status:algorithms.length||internalTools.length||internalLibraryMatches.length?'SOURCE_MATCH_CANDIDATES_NOT_APPLIED':'NO_SOURCE_MATCH',
    optional:true,designMutation:false,noNewGameplaySystem:true,noShadowUiPipeline:true,nativeUiOnly:true,runtimeVerified:false,
    applicationRule:'APPLY_ONLY_ON_CONFIRMED_EXISTING_UI_FRICTION_AND_OWNED_HANDLER'
  });

  const platformLane=studioQualityLane(project);
  const platform=buildUpPlatformToken(project,platformLane);
  const activeMenuBindingProfile=menuPlatformBindingProfile(project,platformLane);
  return Object.freeze({
    version:1,
    executionBoundary:'EXISTING_PRESENTATION_OR_BUILD_UP_ONLY',
    decisionOwner:'VIBE',
    platforms:Object.freeze(['WEB','ROBLOX','UNITY']),
    pausedPlatforms:Object.freeze(['FORTNITE_UEFN']),
    platform,
    pass:clean(pass).toUpperCase()||'ASSET_ADAPTATION',
    adaptiveCount:Object.freeze({
      minimumActual:1,
      maximumActual:null,
      noArtificialApplicationCountCap:true,
      bandsArePlanningEstimatesOnly:true,
      fixedQuotaForbidden:true,
      chooseOnlyWhatActuallyNeedsImprovement:true,
      bands:Object.freeze({micro:Object.freeze([1,10]),normal:Object.freeze([10,30]),major:Object.freeze([30,60])}),
      examples:Object.freeze(['3_BAD_MENU_ELEMENTS_CAN_MEAN_3_REPLACEMENTS','8_BAD_MONSTER_MOTIONS_CAN_MEAN_8_REPLACEMENTS','WHOLE_REGION_REFRESH_MAY_USE_30_TO_60'])
    }),
    surfaces:ADAPTIVE_GRAPHICS_REPLACEMENT_SURFACES,
    priorityOrder:Object.freeze(['PLACEHOLDER','LOW_QUALITY','STYLE_MISMATCH','DUPLICATE_OR_OVERREUSED','POOR_READABILITY','WEAK_VFX_OR_MOTION','OTHER_VERIFIED_PRESENTATION_GAP']),
    reuseModes:ADAPTIVE_GRAPHICS_REUSE_MODES,
    menuDiversity:Object.freeze({
      version:4,
      existingGameInterfaceSync,
      executionBoundary:'EXISTING_GAME_UI_AND_MISSING_ENTRY_FLOW_BUILD_UP',
      unityWebIsUnityBuildTargetNotIndependentPlatform:true,
      activePlatformBindingProfile:activeMenuBindingProfile,
      activePlatforms:Object.freeze(['WEB','ROBLOX','UNITY']),
      pausedPlatforms:Object.freeze(['FORTNITE_UEFN']),
      surfaces:MENU_EXPERIENCE_SURFACES,
      genericOneTemplateForAllGamesForbidden:true,
      colorOrBackgroundOnlyVariationDoesNotCount:true,
      chooseAdaptOrHybridizePatterns:true,
      projectSpecificPatternAllowed:true,
      genreGuidance:genreCommercialGuidance(project),
      patternFamilies:MENU_EXPERIENCE_PATTERN_FAMILIES,
      platformBinding:Object.freeze({
        sharedExperienceContract:true,
        sharedExperienceDoesNotImplySharedRuntimeCode:true,
        ROBLOX:'SEPARATE_ROBLOX_NATIVE_UI_RUNTIME',
        UNITY_APP_AND_WEBGL:'SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE',
        UNITY_CANONICAL_SOURCE_ROOT:'unity-games/<gameId>/',
        UNITY_WEBGL_SEPARATE_HTML_CSS_JS_GAMEPLAY_UI:'FORBIDDEN',
        GENERIC_WEB_OR_LEGACY_VALIDATION:'EXISTING_WEB_UI_ONLY_NOT_A_UNITY_WEBGL_SUBSTITUTE',
        FORTNITE_UEFN:'PAUSED_OWNER_HOLD_NO_BUILD_UP',
        FORTNITE_UEFN_RESUME_BINDING:'SEPARATE_UEFN_NATIVE_UI_RUNTIME'
      }),
      mobileFirst:Object.freeze({touchTargetMinimumPx:44,safeAreaRequired:true,narrowScreenNoClipping:true,scrollReachabilityRequired:true,thumbReachabilityRequired:true}),
      preservation:Object.freeze({reuseExistingUiSystemAndResponsibleFiles:true,inventMissingGameplaySystemOnlyToFillMenuForbidden:true,gameplayEconomySaveQuestAndProgressionMeaningUnchanged:true,sameGameStyleLockRequired:true})
    }),
    compositionRule:'DO_NOT_LIMIT_TO_READY_MADE_ASSETS. VIBE MAY DIRECTLY_REUSE_WHEN_ALREADY_CORRECT, ADAPT_OR_RESTYLE, OR RECOMBINE_MULTIPLE_COMPATIBLE_ASSET_MOTION_VFX_UI_IDEAS INTO_A_NEW_PROJECT_SPECIFIC_EXPRESSION.',
    conceptRule:'EVERY_APPLIED_RESULT_MUST_MATCH_CURRENT_GAME_IDENTITY_STYLE_LOCK_WORLD_CONTEXT_REGION_ROLE_AND_GAMEPLAY_READABILITY.',
    antiMashupRule:'RAW_UNPROCESSED_ASSET_PACK_MIXING_OR_STYLE_COLLISION_IS_FORBIDDEN; RECOMBINATION_MUST_BE_NORMALIZED_INTO_ONE_GAME_SPECIFIC_VISUAL_LANGUAGE.',
    copyRule:'DO_NOT_COPY_FOREIGN_RAW_SOURCE_ASSET_BYTES_PROTECTED_IDENTIFIERS_OR_VERBATIM_IMPLEMENTATION; TRANSFORM_REFERENCES_INTO_NEW_PROJECT_SPECIFIC_EXPRESSION.',
    implementation:Object.freeze({
      actualSourceOrBindingDeltaRequired:true,
      selectionOnlyDoesNotCount:true,
      markerOnlyDoesNotCount:true,
      actualReplacementCountMustBeRecorded:true,
      changedSurfacesMustBeRecorded:true,
      reuseModesUsedMustBeRecorded:true,
      perReplacementSourceEvidenceRequired:true,
      actualReplacementCountMustEqualGroundedEvidenceCount:true,
      replacementEvidenceMustReferenceTouchedSourcePath:true,
      replacementEvidenceSnippetMustExistInChangedSource:true,
      duplicateReplacementEvidenceCannotInflateCount:true,
      selfReportedCountWithoutGroundedSourceEvidenceCannotPass:true,
      zeroActualReplacementCannotPass:true,
      beforeAfterEvidenceRequired:true,
      preserveGameplayBalanceSaveProgressionHitSemanticsAndNetworkAuthority:true
    })
  });
}

export function applyWorldLobbyFirst(taskInput,project={},repoRoot=process.cwd()){
  if(!taskInput||!['roblox','unity','web'].includes(clean(project.engine).toLowerCase()))return taskInput;
  if(!(taskInput.evidence||[]).some(value=>[
    'studio-quality-loop:v1','presentation-quality-pipeline:v1',
    'second-platform-gate-rebuild:required','post-release-focused:yes',
    'existing-web-continuation','full-web-game-rebuild'
  ].includes(value)))return taskInput;
  if((taskInput.evidence||[]).includes('world-lobby-first:v1'))return taskInput;
  const identity=[project.gameId,project.name,project.genre,project.subgenre].map(clean).join(' ');
  const text=identity.toLowerCase();
  const idea=/horror|escape|심야|공포|탈출/.test(text)
    ?'불길한 대기 공간, 제한된 따뜻한 빛과 어두운 출구의 대비, 실제 목적지를 안내하는 문이나 승강기'
    :/rpg|알피지|던전|판타지/.test(text)
      ?'모험가 거점, 직업별 개성을 읽을 수 있는 훈련 공간, 현재 임무와 연결된 출정 입구'
      :/race|racing|레이싱/.test(text)
        ?'차고나 출발 피트, 코스 분위기를 예고하는 조망, 실제 출발 구역'
        :/farm|farming|농장|힐링/.test(text)
          ?'마을 쉼터나 작업장, 계절과 생활 소품, 실제 농장이나 활동 장소로 이어지는 길'
          :/defense|strategy|디펜스|전략/.test(text)
            ?'작전 거점, 진행 중인 위협을 보여주는 월드 장치, 실제 전장 진입 동선'
            :'현재 게임 세계의 출발 거점, 핵심 행동을 예고하는 고유 랜드마크, 실제 첫 목표로 이어지는 길';
  const guidance=`[WORLD_LOBBY_FIRST]\n게임=${identity}\n첫 구현 순서는 F2 월드 로비·안전 스폰 → F5 안내·입력·시작 전환 → F8 기존 핵심 플레이 연결 → F9 시작·복귀 회귀 확인이다. 치명적 부팅/저장 오류를 수리하되 빌드업은 계속한다.
현재 소스와 설계에서 이미 완성된 로비는 보존·재사용한다. 미완성 부분만 먼저 채우고 같은 사이클에 원래 기능 작업을 이어간다. 로비를 매번 다시 짓거나 완료 확인만 반복하지 않는다.
컨셉 후보(현재 게임 규칙과 실제 월드에 맞게 선택·변형): ${idea}. 심야대탈출의 호텔이나 UI를 다른 게임에 복제하지 않는다. 색만 바꾼 공통 로비는 금지한다.
월드 공간의 형태·동선, 대표 랜드마크, 재질·조명, 가벼운 환경음·카메라 연출을 하나의 게임 정체성으로 맞춘다. 안전 스폰과 바닥 충돌, 첫 목표 안내, 모바일 도달 가능한 실제 시작 행동, 플레이 후 복귀를 연결한다. 없는 상점·파티·경제 기능을 장식 버튼으로 만들지 않는다.
UI는 로비→선택→플레이 상태와 연결한다. 직업 선택은 서버 확정 후 닫고, 이미 선택한 캐릭터는 매번 다시 묻지 않는다. 기존 저장 키·진행·전투 규칙을 보존하고 오래된 이벤트 연결과 겹친 화면을 정리한다.
저사양 기준으로 로비 생성은 한 번, 이벤트 연결은 중복 없이, 반복 탐색·과도한 파티클·매 프레임 UI 갱신을 줄인다. Studio는 한 창에서 현재 프로세스 준비를 기다린다. 멀티는 소스 계약 검사로 기록하고 실제 다인 실행 성공으로 쓰지 않는다.
소스/정적 통과와 Studio 실측을 구분해 기록한다. 로비 생성·시작·복귀의 책임 파일과 실제 변경 근거를 남기며, 사진/문구/마커만으로 구현 완료를 주장하지 않는다.\n[/WORLD_LOBBY_FIRST]\n`;
  const responsible=[...(taskInput.responsibleFiles||[])];
  if(project.engine==='roblox')for(const relative of ['server/Game.server.luau','client/Game.client.luau']){
    const file=posix(project.projectPath)+'/'+relative;
    if(fs.existsSync(path.join(repoRoot,file))&&!responsible.includes(file))responsible.push(file);
  }
  return{...taskInput,goal:guidance+taskInput.goal,sourceRoot:taskInput.sourceRoot||posix(project.projectPath),responsibleFiles:responsible,
    evidence:[...(taskInput.evidence||[]),'world-lobby-first:v1','world-lobby-theme:CURRENT_GAME_SOURCE_AND_DESIGN','world-lobby-source-preservation:REQUIRED']};
}

function adaptiveGraphicsReplacementSupported(project={}){
  return ['web','roblox','unity'].includes(clean(project?.engine).toLowerCase());
}

function applyAdaptiveGraphicsReplacementContract(taskInput,project,pass='ASSET_ADAPTATION',repoRoot=process.cwd()){
  if(!taskInput)return taskInput;
  if(!adaptiveGraphicsReplacementSupported(project))return taskInput;
  const normalizedPass=clean(pass).toUpperCase()||'ASSET_ADAPTATION';
  const existingEvidence=new Set((taskInput.evidence||[]).map(clean));
  const contract=buildAdaptiveGraphicsReplacementContract(project,normalizedPass,repoRoot);
  const sync=contract.menuDiversity.existingGameInterfaceSync;
  const matched=[...new Set([...sync.externalAlgorithms.map(row=>row.id),...sync.internalToolMatches.map(row=>row.id),...sync.internalLibraryMatches.map(row=>row.id)])];
  const marker='[EXISTING_GAME_INTERFACE_AUTO_MATCH]';
  const hint=matched.length?'\n'+marker+'\n현재 게임 소스 '+sync.sourceFiles.join(', ')+'에서 외부 UX 및 내부 라이브러리 후보 '+matched.join(', ')+'를 자동 매칭했다. 실제 불편이 확인되고 현 작업의 기존 UI 핸들러에 적용 가능할 때만 직접 개선하며 관련 없으면 건너뛴다. 설계·저장·경제·전투·권한은 유지하고 Unity WebGL은 Unity C# UI를 공유한다. 후보만으로 적용/검증 완료라 표시하지 않는다.\n[/EXISTING_GAME_INTERFACE_AUTO_MATCH]':'';
  if(taskInput.graphicsReplacementContract&&existingEvidence.has('adaptive-graphics-replacement:v1')){
    const old=taskInput.graphicsReplacementContract;
    return{
      ...taskInput,
      goal:hint&&!String(taskInput.goal||'').includes(marker)?clean(taskInput.goal)+hint:taskInput.goal,
      graphicsReplacementContract:{...old,menuDiversity:{...old.menuDiversity,existingGameInterfaceSync:sync}},
      presentationPass:normalizedPass,
      evidence:[...new Set([...(taskInput.evidence||[]),'presentation-quality-pipeline:v1','presentation-pass:'+normalizedPass,'existing-game-interface-auto-match:v1'])]
    };
  }
  const guidance=[
    '',
    '[ADAPTIVE_GRAPHICS_REPLACEMENT_CONTRACT]',
    'Vibe가 현재 실제 화면과 소스를 보고 필요한 교체 수를 스스로 정한다. 고정 30개를 채우지 않는다.',
    '가변 교체와 메뉴 경험 계약은 현재 개발 활성 플랫폼인 WEB / ROBLOX / UNITY에 공통으로 쓰되 공통 계약이 동일 런타임 코드를 뜻하지는 않는다. FORTNITE_UEFN은 개발보류 상태라 자동 BUILD_UP 대상에서 제외한다.',
    'Unity 앱과 Unity Web은 별도 웹 게임으로 갈라지지 않는다. 둘 다 unity-games/<gameId>/의 같은 canonical Unity 프로젝트와 같은 UI 소스를 기본으로 쓰고 Unity Web은 그 프로젝트의 WebGL 빌드다. Unity Web 전용 HTML/CSS/JS gameplay UI를 따로 만들어 대체하지 않는다.',
    'Roblox는 기존 Roblox 네이티브 UI 책임 구조로 구현한다. 기존 generic/legacy Web UI가 있더라도 그것으로 Unity WebGL 구현을 대신하지 않는다. Fortnite UEFN은 OWNER_HOLD/개발보류가 해제되기 전에는 이 자동 표현 작업을 생성하지 않는다.',
    `현재 메뉴 platform binding profile은 ${contract.menuDiversity.activePlatformBindingProfile}이다. Unity Web 작업이 WEB 토큰을 쓰더라도 GENERIC_WEB_OR_LEGACY_VALIDATION_UI_RUNTIME이 아니라 UNITY_WEBGL_SAME_CANONICAL_UNITY_PROJECT_AND_UI_SOURCE를 사용한다.`,
    '자산 사용은 필수이며 실제 적용·교체 개수에는 상한이 없다. 현재 책임 범위에서 필요한 호환 자산을 모두 사용하고 각 적용의 실제 소스 근거를 기록한다. 계획용 규모 구간은 적용 상한이나 고정 할당량이 아니다.',
    '대상에는 배경·지형·환경·건물·소품·랜드마크·캐릭터·몬스터·무기·아이템·장비·재질·텍스처·VFX·모션/애니메이션·메뉴·로비/허브·실제 준비 상태 로딩·첫 플레이 안내·HUD·인벤토리·상점·제작·퀘스트·설정·결과 UI·아이콘·타이포·카메라·환경 연출이 포함된다. 오디오 표현도 관련 있을 때 함께 연결할 수 있다.',
    '메뉴/UI를 이번 작업에서 건드릴 때는 실제 게임의 메인메뉴·로비/허브·로딩 전환·첫 플레이 안내·인벤토리·상점·제작·퀘스트·설정·결과창을 현재 장르와 규칙에 맞게 선택하거나 혼합한다. 빠진 진입 흐름은 기존 플레이와 연결해 새로 만들되 같은 화면을 중복 생성하지 않는다.',
    '로비/허브는 세션 시작·파티·목표 선택 등 실제 게임에 있는 행동으로 이어지고, 로딩은 애셋·월드·세션 준비 상태를 반영하며, 시작/뒤로가기/도움말/설정은 실제 동작해야 한다. 주의 문구는 검증된 게임 내용과 접근성 안내만 표시한다. 시간만 흐르는 가짜 진행률이나 장식용 버튼은 완료로 인정하지 않는다.',
    '모든 게임에 같은 카드/그리드/탭 템플릿을 복사한 뒤 색이나 배경만 바꾸는 방식은 메뉴 다양화로 인정하지 않는다. 정해진 장르별 단일 템플릿도 금지하며 Vibe가 기존 UI 책임 구조와 플레이 흐름을 보고 패턴을 선택·응용·혼합하거나 프로젝트 전용 구성을 만든다.',
    '없는 게임플레이 시스템을 메뉴를 채우려고 새로 만들지 않는다. 기존 경제·저장·퀘스트·진행 의미를 보존하고 모바일 44px 터치, safe area, 좁은 화면 잘림 방지, 스크롤 도달성, 엄지 도달성을 지킨다.',
    '우선순위는 placeholder → 저품질 → 컨셉/Style Lock 불일치 → 중복/과다 재사용 → 가독성 저하 → 약한 VFX/모션 → 그 밖의 검증된 표현 gap 순이다.',
    '이미 만들어진 것을 그대로 쓰는 것만 고집하지 않는다. 현재 컨셉에 이미 정확히 맞으면 직접 재사용하고, 더 맞게 만들 수 있으면 변형/재질·색·비율·타이밍·레이아웃을 재설계하며, 여러 호환 후보의 장점이 필요하면 모델/재질/모션/VFX/UI 아이디어를 응용·재조합해 현재 게임 전용 새 표현으로 만든다.',
    '서로 다른 에셋팩을 무가공으로 짬뽕하지 않는다. 재조합 결과는 하나의 게임별 Style Lock과 세계/지역 맥락으로 정규화해야 한다.',
    '완료 시 실제 교체 개수, 변경한 표현 계열, DIRECT_REUSE/ADAPT_RESTYLE/TRANSFORMATIVE_RECOMBINATION/NEW_EXPRESSION 중 사용 방식을 결과 근거에 기록한다.',
    '선택만 하고 미적용, 마커/주석만 변경, 실제 교체 0개는 이 presentation/graphics 작업의 PASS가 아니다. 실제 source/binding과 플레이 화면이 바뀌어야 한다.'
  ].join('\n');
  return{
    ...taskInput,
    goal:clean(taskInput.goal)+guidance+hint,
    presentationPass:normalizedPass,
    graphicsReplacementContract:contract,
    completionCriteria:[...new Set([
      ...(taskInput.completionCriteria||[]),
      'GRAPHICS_REPLACEMENT_ACTUAL_COUNT_BETWEEN_1_AND_60',
      'GRAPHICS_REPLACEMENT_REAL_SOURCE_OR_BINDING_DELTA',
      'GRAPHICS_REPLACEMENT_COUNT_AND_SURFACES_RECORDED',
      'GRAPHICS_REPLACEMENT_PER_ITEM_SOURCE_GROUNDING_REQUIRED',
      'GRAPHICS_REPLACEMENT_ACTUAL_COUNT_EQUALS_GROUNDED_EVIDENCE_COUNT',
      'GRAPHICS_REUSE_ADAPT_RECOMBINE_DECISION_RECORDED',
      'GRAPHICS_CONCEPT_STYLE_LOCK_COHERENCE_PRESERVED',
      'MENU_UI_CHANGE_IF_SELECTED_MUST_BE_GAME_GENRE_SPECIFIC',
      'ENTRY_LOBBY_LOADING_IF_MISSING_MUST_CONNECT_TO_REAL_GAME_STATE',
      'ENTRY_UI_NO_DUPLICATE_SCREENS_OR_FAKE_PROGRESS',
      'MENU_COLOR_OR_BACKGROUND_ONLY_VARIATION_FORBIDDEN_IF_CHANGED',
      'MENU_MOBILE_FLOW_AND_GAMEPLAY_SEMANTICS_PRESERVED',
      'UNITY_WEB_MENU_SAME_CANONICAL_UNITY_SOURCE_IF_APPLICABLE',
      'UNITY_WEB_SEPARATE_HTML_CSS_JS_GAMEPLAY_UI_FORBIDDEN',
      'ROBLOX_MENU_NATIVE_RUNTIME_REQUIRED_IF_APPLICABLE',
      'GRAPHICS_ZERO_REPLACEMENT_PASS_FORBIDDEN'
    ])],
    evidence:[...new Set([
      ...(taskInput.evidence||[]),
      'presentation-quality-pipeline:v1',
      'presentation-pass:'+normalizedPass,
      'adaptive-graphics-replacement:v1',
      'adaptive-graphics-replacement-range:1-unlimited',
      'adaptive-graphics-replacement-platforms:WEB,ROBLOX,UNITY',
      'adaptive-graphics-replacement-fixed-quota:FORBIDDEN',
      'adaptive-graphics-replacement-zero-pass:FORBIDDEN',
      'adaptive-graphics-replacement-real-source-binding:REQUIRED',
      'adaptive-graphics-replacement-grounded-evidence:REQUIRED',
      'adaptive-graphics-replacement-count-equals-grounded-evidence:REQUIRED',
      'adaptive-graphics-replacement-surfaces:'+ADAPTIVE_GRAPHICS_REPLACEMENT_SURFACES.join(','),
      'adaptive-graphics-reuse-modes:'+ADAPTIVE_GRAPHICS_REUSE_MODES.join(','),
      'menu-experience-diversity:v1',
      'existing-game-interface-auto-match:v1',
      'menu-platform-binding:v1',
      'menu-active-platform-binding:'+contract.menuDiversity.activePlatformBindingProfile,
      'unity-web-menu-source:SAME_CANONICAL_UNITY_PROJECT',
      'unity-web-separate-html-css-js-gameplay-ui:FORBIDDEN',
      'menu-one-template-for-all:FORBIDDEN',
      'menu-experience-surfaces:'+MENU_EXPERIENCE_SURFACES.join(',')
    ])]
  };
}

function presentationSourcesForProject(project,repoRoot){
  const root=posix(project.projectPath),engine=clean(project.engine).toLowerCase();
  let candidates=[];
  if(engine==='web'){
    candidates=[`${root}/index.html`,`${root}/style.css`,`${root}/game.js`];
    const dir=sourceFile(repoRoot,root);
    if(fs.existsSync(dir)&&fs.statSync(dir).isDirectory()){
      let entries=[];
      try{entries=fs.readdirSync(dir,{withFileTypes:true});}catch{}
      const gameToken=clean(project.gameId).toLowerCase().replace(/[^a-z0-9]+/g,'');
      const discovered=entries
        .filter(entry=>entry.isFile()&&/\.(?:html?|css|js|mjs)$/i.test(entry.name)&&!/(?:backup|archive|\.bak\b|validation|report|test)/i.test(entry.name))
        .map(entry=>{
          const name=entry.name.toLowerCase(),normalized=name.replace(/[^a-z0-9]+/g,'');
          let score=/^index\.html?$/.test(name)?100:/\.html?$/.test(name)?70:40;
          if(gameToken&&normalized.includes(gameToken))score+=25;
          if(/(?:game|main|play|runtime)/i.test(name))score+=10;
          return{relative:`${root}/${entry.name}`,score};
        })
        .sort((a,b)=>b.score-a.score||a.relative.localeCompare(b.relative))
        .map(row=>row.relative);
      candidates=[...candidates,...discovered];
    }
  }else if(engine==='unity'){
    const scriptsDir=sourceFile(repoRoot,`${root}/Assets/Scripts`);
    const dedicated=[];
    const embeddedVisualOwners=[];
    const preferred=[
      `${root}/Assets/Scripts/PrototypeAnimatedVisuals.cs`,
      `${root}/Assets/Scripts/Presentation.cs`,
      `${root}/Assets/Scripts/Visuals.cs`,
      `${root}/Assets/Scripts/AssetPresentation.cs`
    ];
    for(const relative of preferred)if(fs.existsSync(sourceFile(repoRoot,relative)))dedicated.push(relative);
    if(fs.existsSync(scriptsDir)&&fs.statSync(scriptsDir).isDirectory()){
      const stack=[scriptsDir];
      while(stack.length&&dedicated.length<12){
        const current=stack.pop();
        let entries=[];
        try{entries=fs.readdirSync(current,{withFileTypes:true});}catch{continue;}
        for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
          const full=path.join(current,entry.name);
          if(entry.isDirectory()){stack.push(full);continue;}
          if(!entry.isFile()||!/\.cs$/i.test(entry.name))continue;
          if(/(?:GameObject\.CreatePrimitive|AddComponent\s*<\s*(?:MeshRenderer|SkinnedMeshRenderer|SpriteRenderer)|Resources\.Load\s*<\s*(?:GameObject|Material|Mesh)|\bInstantiate\s*\()/i.test(readText(full)))embeddedVisualOwners.push(posix(path.relative(repoRoot,full)));
          if(/^(?:GameCore|RuntimeBootstrap)\.cs$/i.test(entry.name))continue;
          if(!/(?:Visual|Presentation|Render|View|Animation|Motion|Vfx|Effect|Particle|Camera|Hud|Ui|Audio)/i.test(entry.name))continue;
          dedicated.push(posix(path.relative(repoRoot,full)));
          if(dedicated.length>=12)break;
        }
      }
    }
    candidates=[...new Set(dedicated)];
    if(!candidates.length)candidates=embeddedVisualOwners.length?[...new Set(embeddedVisualOwners)]:[`${root}/Assets/Scripts/RuntimeBootstrap.cs`];
  }else if(engine==='roblox'){
    candidates=[`${root}/client/Game.client.luau`,`${root}/server/Game.server.luau`,`${root}/shared/GameConfig.luau`,`${root}/shared/VisualStyle.luau`,`${root}/client/BattleVisual.luau`];
  }else if(engine==='unreal'){
    candidates=[
      `${root}/Game.verse`,`${root}/Island.verse`,`${root}/Main.verse`,`${root}/Presentation.verse`,`${root}/UI.verse`,
      `${root}/Verse/Game.verse`,`${root}/Verse/Main.verse`,`${root}/Verse/Presentation.verse`,`${root}/Verse/UI.verse`
    ];
    const dir=sourceFile(repoRoot,root),discovered=[];
    if(fs.existsSync(dir)&&fs.statSync(dir).isDirectory()){
      const stack=[dir];
      while(stack.length&&discovered.length<12){
        const current=stack.pop();
        let entries=[];
        try{entries=fs.readdirSync(current,{withFileTypes:true});}catch{continue;}
        for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
          if(['Binaries','Intermediate','Saved','DerivedDataCache','.git'].includes(entry.name))continue;
          const full=path.join(current,entry.name);
          if(entry.isDirectory()){stack.push(full);continue;}
          if(!/\.verse$/i.test(entry.name))continue;
          discovered.push(posix(path.relative(repoRoot,full)));
          if(discovered.length>=12)break;
        }
      }
    }
    candidates=[...candidates,...discovered];
  }
  return [...new Set(candidates)].filter(relative=>fs.existsSync(sourceFile(repoRoot,relative))).slice(0,6);
}
function presentationSourceForProject(project,repoRoot){
  return presentationSourcesForProject(project,repoRoot)[0]||null;
}
function genreCommercialGuidance(project={}){
  const text=clean([project.genre,project.category,project.gameCategory,project.name,project.gameId].filter(Boolean).join(' ')).toLowerCase();
  const common='UI는 장르와 실제 게임 규칙에서 새로 구성하고 unrelated 장르의 동일 HUD를 복사하지 않는다. Style Lock의 UI Motion Language/아이콘/타이포와 모바일 엄지 도달성을 지킨다. 적 종류는 색만 바꿔 구분하지 않고 실루엣·이동·공격·피격·사망·전투 역할 중 하나 이상을 실제로 다르게 구현한다.';
  if(/survival|생존/.test(text))return common+' 생존 장르는 HP와 실제 설계에 존재하는 허기·체온·위험·자원·제작 정보를 우선하고 채집/제작/생물 생태/날씨 반응 모션을 연결한다.';
  if(/defense|tower|디펜스|타워/.test(text))return common+' 디펜스는 웨이브·재화·기지 HP·설치 정보를 우선하고 타워별 발사/투사체와 적 역할별 이동·피격을 구분한다.';
  if(/tycoon|simulator|simulation|경영|타이쿤|시뮬/.test(text))return common+' 타이쿤/시뮬레이션은 돈·만족도·건설·업그레이드와 손님/대기열/작업자/시설 작동을 실제 월드 애니메이션으로 보여준다.';
  if(/shooter|fps|tps|shoot|슈터|사격|총/.test(text))return common+' 슈터는 탄약·조준점·재장전·HP를 우선하고 반동·발사·재장전·피격·적 조준/엄폐/추격 반응을 분리한다.';
  if(/puzzle|퍼즐/.test(text))return common+' 퍼즐은 규칙·목표·조작 결과를 즉시 읽히게 하고 정답/오답/연쇄/완료 애니메이션을 구분한다.';
  if(/horror|공포/.test(text))return common+' 공포는 최소 UI와 위협 가독성을 유지하면서 탐색→발견→추적 상태, 조명·시야·음향 변화를 실제 상태와 동기화한다.';
  if(/racing|race|레이싱/.test(text))return common+' 레이싱은 속도·순위·랩/경로를 우선하고 가속·감속·드리프트·충돌과 속도감/카메라 반응을 연결한다.';
  if(/strategy|전략|tactic/.test(text))return common+' 전략은 선택·자원·생산·명령 정보를 우선하고 유닛 이동·공격·건설·생산을 실제 월드 상태에 연결한다.';
  if(/life|healing|cozy|생활|힐링|농사|낚시/.test(text))return common+' 생활/힐링은 활동·인벤토리·시간/날씨를 우선하고 낚시·농사·요리·채집·NPC 일상 모션을 활동별로 구분한다.';
  if(/action|rogue|combat|액션|로그|전투/.test(text))return common+' 액션/로그라이크는 HP/자원/스킬 쿨다운/런 진행을 우선하고 무기별 anticipation→active/contact→recovery와 hit/death 반응을 분리한다.';
  return common+' RPG/어드벤처 계열은 HP·마나/자원·경험치·퀵슬롯·퀘스트 등 실제 설계에 존재하는 핵심 정보를 우선하고 무기/스킬/NPC 상호작용 모션을 역할별로 구분한다.';
}
function commercialReadinessGuidance(){
  return '상업용 준비 기준: 첫 10분 안에 핵심 재미와 학습 흐름이 실제 플레이로 드러나야 하며, 버튼/보상/피격/구매/제작/레벨업/퀘스트 완료 피드백을 실제 이벤트와 연결한다. BGM/SFX/UI/환경음은 역할을 분리하고 mute/volume 및 반복음 변형을 제공한다. 모바일 핵심 조작은 44px 이상과 엄지 도달성을 지키고, 과도한 흔들림·번쩍임·진동은 조절 가능해야 하며 텍스트/상태를 색 하나만으로 구분하지 않는다. 저장이 있는 게임은 업데이트 후 기존 저장 의미를 보존하고 실패 시 전체 데이터 손실을 피한다. 초반/중반/후반 목표와 반복 플레이 이유를 만들고, 수익화가 있으면 일반 게임 UI와 구매/광고 UI를 분리하며 결제 없이는 핵심 루프가 막히지 않게 한다. 이 기준이 실패하면 기존 repair/revalidation으로 되돌린다.';
}

function presentationStagesForProject(project={}){
  const engine=clean(project.engine).toLowerCase();
  const finalMarker=engine==='web'
    ?'gameplay root 또는 body에 data-presentation-quality-version="2"와 data-commercial-readiness-version="1"을 실제 품질 계약 선언으로 기록한다.'
    :engine==='unity'
      ?'표현 책임 C# 소스에 public const int PresentationQualityVersion = 2 형태의 실제 품질 계약 마커를 기록한다.'
      :engine==='unreal'
        ?'표현 책임 Verse 소스에 PRESENTATION_QUALITY_VERSION := 2 또는 동등한 실제 품질 계약 상태를 기록한다.'
        :'표현 책임 Luau 소스에 local PRESENTATION_QUALITY_VERSION = 2 형태의 실제 품질 계약 마커를 기록한다.';
  const stages=[
    {key:'asset-adaptation',pass:'ASSET_ADAPTATION',goal:'[PRESENTATION_PASS:ASSET_ADAPTATION] 기존 게임 로직·저장·밸런스·진행 의미를 그대로 보존하면서 실제 플레이 화면의 그래픽을 게임 정체성에 맞게 개선한다. 컨셉에 맞는 배경·지형·환경 레이어를 실제 렌더에 연결하고, 검증된 기존 에셋을 재사용하거나 현재 엔진의 텍스트 소스에서 최종 품질의 저폴리 모델·재질·조명·UI 표현을 직접 제작한다. 단일 primitive/원/사각형/임시 placeholder만으로 된 몬스터·캐릭터는 완료로 인정하지 않고 Style Lock을 일관되게 적용한다. UI·아이콘·타이포·배경·캐릭터·몬스터·VFX가 같은 게임의 표현 언어를 사용해야 하며 서로 다른 에셋팩을 무가공으로 섞거나 색만 바꾼 동일 몬스터를 별도 타입으로 완료 처리하지 않는다. 그래픽 검토 문장만 남기지 말고 실제 렌더 소스를 변경한다.'},
    {key:'living-motion',pass:'LIVING_MOTION',goal:'[PRESENTATION_PASS:LIVING_MOTION] 캐릭터와 주요 엔티티가 정지 상태에서도 살아 움직이도록 미세 호흡/자세 변화를 넣고, Idle↔Walk↔Run 또는 현재 게임의 등가 이동 상태를 속도 기반으로 부드럽게 연결한다. 가속·감속·회전 후행·무기/장식 secondary motion을 적용하고 순간 스냅과 끊긴 상태 전환을 줄인다. 몬스터/유닛 종류별로 체형·생태·전투 역할에 맞는 이동/대기 차이를 만들고 발 미끄러짐·이동속도와 모션 불일치를 줄인다. 장식용 무한 애니메이션만 추가해서 PASS하지 말고 gameplay state가 바뀔 때 실제 모션 상태도 바뀌게 한다. 판정·이동속도·밸런스는 변경하지 않는다.'},
    {key:'animation-feel',pass:'ANIMATION_FEEL',goal:'[PRESENTATION_PASS:ANIMATION_FEEL] 주요 공격/상호작용 하나 이상을 준비→가속→impact→짧은 표현용 hit-stop→반동→복귀 흐름으로 다듬는다. 공격/피격/사망 모션은 실제 attack/hit/death gameplay event에 각각 연결하고 적 제거가 발생하면 사망 모션 근거가 런타임에서 관찰돼야 한다. 빠른 동작은 smear/trail, 무거운 동작은 overshoot/settle을 검토한다. idle/move/attack/hit/death를 실제 상태와 연결하고 게임 핵심이면 equip/interact/use-item/skill/celebrate도 전용 전환으로 구현한다. 무기·캐릭터 체형·몬스터 공격 방식이 다르면 같은 공격 애니메이션을 기계적으로 복제하지 않는다. 실제 데미지/쿨다운/판정 시점은 기존 authoritative gameplay event를 보존하고 표현만 동기화한다.'},
    {key:'vfx',pass:'VFX',goal:'[PRESENTATION_PASS:VFX] 핵심 행동의 시각 피드백을 hit flash, trail/afterimage, impact wave/particle, danger telegraph, reward emphasis 중 게임에 맞는 방식으로 강화한다. 공격 성공·피격·구매·제작·레벨업·보상·퀘스트 완료 등 실제 이벤트는 상황에 맞는 화면/UI/VFX 피드백을 가지며 같은 이펙트를 모든 상황에 무차별 재사용하지 않는다. 효과는 모바일 입력과 위험 정보를 가리지 않게 제한하고 무제한 파티클 생성이나 매 프레임 불필요한 객체 생성을 피한다.'},
    {key:'camera-language',pass:'CAMERA_LANGUAGE',goal:'[PRESENTATION_PASS:CAMERA_LANGUAGE] 일반 행동은 미세한 카메라 반응, 강한 행동은 짧고 강한 반응, 보스/중요 순간은 통제된 hero moment가 되도록 카메라 언어를 정리하고 실제 runtime state에 연결한다. 줌/흔들림/추적은 모바일 가독성과 조작을 해치지 않고 멀미를 유발할 정도로 지속되지 않게 하며 화면 흔들림/번쩍임을 줄일 수 있는 접근성 설정과 충돌하지 않아야 한다.'},
    {key:'polish-mobile',pass:'POLISH_MOBILE',goal:`[PRESENTATION_PASS:POLISH_MOBILE] 모션 시작/끝 팝, 이펙트 과밀, UI 모션 불일치, 모바일 프레임/터치 간섭을 최종 정리한다. 가능한 기기에서 60FPS를 목표로 하고 저사양에서는 표현 비용만 낮추며 게임 의미·입력·저장·밸런스는 그대로 유지한다. 첫 10분의 핵심 재미/학습 흐름, 장르별 UI, 아트 일관성, 애니메이션 연속성, 피드백, 오디오 제어/반복 변형, 모바일 성능, 접근성, 저장/업데이트 안정성, 초중후반 목표/반복 동기, 수익화 UI 분리까지 Commercial Readiness를 확인하고 실제 runtime presentation hard gate를 통과해야 한다. 앞선 ASSET_ADAPTATION→LIVING_MOTION→ANIMATION_FEEL→VFX→CAMERA_LANGUAGE 패스가 실제 구현된 상태를 보존한 뒤 ${finalMarker}`}
  ];
  const audioEngineGuidance=engine==='web'
    ?'Web은 첫 사용자 제스처 이후 오디오를 시작하고 mute/volume을 유지하며 백그라운드 복귀 중복 재생을 막는다.'
    :engine==='unity'
      ?'Unity는 기존 AudioSource/AudioMixer 또는 책임 오디오 시스템을 사용해 BGM/SFX/UI/환경 버스를 분리하고, 씬/전투/보스/보상 상태 전환을 실제 게임 이벤트에 연결한다. 중복 AudioSource 생성과 씬 재진입 중복 재생을 막는다.'
      :engine==='unreal'
        ?'Fortnite UEFN은 Verse/device/audio player 및 현재 섬의 네이티브 표현 책임을 사용해 상태 전환에 맞는 오디오를 연결하고 장치 중복 재생을 막는다.'
        :'Roblox는 기존 SoundService/Sound 또는 책임 오디오 시스템을 사용해 Music/SFX/UI/Ambient 역할을 분리하고, 전투/보스/보상 상태를 실제 서버·클라이언트 이벤트에 맞춰 전환한다. 중복 Sound 생성과 Respawn/재접속 중복 재생을 막는다.';
  stages.splice(4,0,{key:'audio-feel',pass:'AUDIO_FEEL',goal:`[PRESENTATION_PASS:AUDIO_FEEL] 기존 오디오 구조를 먼저 재사용해서 탐험/긴장/전투/보스/보상 중 실제 필요한 상태의 음악 전환과 핵심 효과음을 자연스럽게 연결한다. ${audioEngineGuidance} BGM·전투음·UI음·환경음의 역할을 분리하고 타격음은 기존 authoritative impact event와 맞추며 반복음은 pitch/sample/volume 미세 변형 등으로 기계적인 반복감을 줄인다. 오디오는 표현 계층이며 데미지·쿨다운·드랍·저장·진행 의미를 바꾸면 안 된다.`});
  const genreGuide=genreCommercialGuidance(project),commercialGuide=commercialReadinessGuidance();
  return stages.map(stage=>({...stage,goal:`${stage.goal}\n[GENRE_PRESENTATION_GUIDANCE] ${genreGuide}\n[COMMERCIAL_READINESS_GUIDANCE] ${commercialGuide}`}));
}
const PRESENTATION_EVOLUTION_SIGNAL_PRIORITY=Object.freeze({OWNER_CHANGE_REQUEST:0,RUNTIME_CAPTURE_COMPARISON:1,GOLDEN_SCENE_OR_VISUAL_TARGET_GAP:2,VISUAL_DEBT:3,PLATFORM_PRESENTATION_PERFORMANCE_EVIDENCE:4,INTERNAL_OR_POST_RELEASE_PLAYTEST_PRESENTATION_FEEDBACK:5});
const PRESENTATION_EVOLUTION_PASSES=Object.freeze(['ASSET_ADAPTATION','LIVING_MOTION','ANIMATION_FEEL','VFX','AUDIO_FEEL','CAMERA_LANGUAGE','POLISH_MOBILE']);
function presentationRelevantText(value=''){
  return /(?:graphics?|visual|presentation|asset|model|environment|background|terrain|material|lighting|animation|motion|idle|walk|run|turn|impact|vfx|effect|particle|trail|audio|music|bgm|sound|sfx|camera|frame|fps|performance|mobile|readability|placeholder|primitive|silhouette|style|cinematic|art.?direction|design|detail|그래픽|비주얼|연출|에셋|모델|환경|배경|재질|조명|애니|움직임|모션|공격 ?모션|이펙트|효과|음악|브금|사운드|카메라|프레임|성능|가독성|플레이스홀더|실루엣|스타일|시네마틱|디자인|외형|묘사|디테일|컨셉)/i.test(clean(value));
}
function graphicsEvolutionAffectedPasses(text=''){
  const value=clean(text).replace(/[_:-]+/g,' '),passes=[];
  const add=pass=>{if(PRESENTATION_EVOLUTION_PASSES.includes(pass)&&!passes.includes(pass))passes.push(pass);};
  if(/(?:\b(?:asset|model|environment|background|terrain|material|lighting|placeholder|primitive|silhouette|style|landmark|art)\b|에셋|모델|환경|배경|재질|조명|실루엣|외형|디자인|디테일|컨셉)/i.test(value))add('ASSET_ADAPTATION');
  if(/(?:\b(?:motion|animation|move|movement|idle|walk|run|turn|smooth|blend|weight|locomotion|secondary|procedural)\b|애니|움직임|모션|걷|달리|회전|부드럽|체중|보조모션)/i.test(value))add('LIVING_MOTION');
  if(/(?:attack|hit|death|impact|recoil|anticipat|recover|combat.?feel|attack.?motion|피격|사망|타격|공격모션|공격 모션|반동|후딜|전투연출)/i.test(value))add('ANIMATION_FEEL');
  if(/(?:vfx|effect|particle|trail|flash|telegraph|shockwave|spark|이펙트|효과|파티클|트레일|섬광)/i.test(value))add('VFX');
  if(/(?:audio|music|bgm|sound|sfx|ambient|음악|브금|사운드|효과음|환경음)/i.test(value))add('AUDIO_FEEL');
  if(/(?:camera|shake|zoom|shot|cinematic|카메라|줌|화면흔들|시네마틱)/i.test(value))add('CAMERA_LANGUAGE');
  if(/(?:mobile|frame|fps|performance|clutter|readability|accessib|touch|ui|모바일|프레임|성능|가독성|접근성|터치|화면가림)/i.test(value))add('POLISH_MOBILE');
  if(!passes.length&&presentationRelevantText(value))add('POLISH_MOBILE');
  return passes;
}
function normalizedOwnerPresentationIntent(value=''){
  return clean(value).toLowerCase().replace(/\s+/g,' ').replace(/[^a-z0-9가-힣 _-]+/g,'').trim();
}
function ownerPresentationEventIdentity(item={},evidence=[]){
  const markers=(evidence||[]).map(clean);
  return clean(markers.find(value=>value.startsWith('owner-request-instance:'))?.slice('owner-request-instance:'.length))
    ||clean(item.ownerRequestInstanceId)
    ||clean(item.ownerDirectiveRevision)
    ||clean(item.id)
    ||clean(markers.find(value=>value.startsWith('owner-directive-event:'))?.slice('owner-directive-event:'.length));
}
function graphicsEvolutionSignalFingerprint(signal={}){
  if(clean(signal.source)==='OWNER_CHANGE_REQUEST'){
    const eventId=clean(signal.eventId||signal.key);
    return stableHash(['OWNER_REQUEST_EVENT_INSTANCE',eventId].join('|'));
  }
  return stableHash([clean(signal.source),clean(signal.key),clean(signal.text).replace(/\s+/g,' ').toLowerCase()].join('|'));
}
function ownerPresentationRepeatCount(queue={},project={},intent=''){
  const target=normalizedOwnerPresentationIntent(intent);
  if(!target)return 0;
  let count=0;
  for(const item of Array.isArray(queue?.tasks)?queue.tasks:[]){
    if(clean(item.gameId)!==clean(project.gameId)||isPresentationTaskRecord(item))continue;
    if(item.ownerDirective!==true||clean(item.status).toLowerCase()!=='verified')continue;
    const evidence=(item.evidence||[]).map(clean).filter(Boolean);
    const marker=evidence.find(value=>value.startsWith('owner-presentation-change:'));
    const value=marker?marker.slice('owner-presentation-change:'.length):clean(item.goal);
    if(normalizedOwnerPresentationIntent(value)===target)count+=1;
  }
  return count;
}
function graphicsEvolutionHistory(queue={},project={},affectedPasses=[]){
  let verified=0,failed=0;
  const passes=new Set(affectedPasses);
  for(const item of Array.isArray(queue?.tasks)?queue.tasks:[]){
    if(clean(item.gameId)!==clean(project.gameId)||!(item.evidence||[]).some(value=>clean(value)==='graphics-evolution:evidence-driven'))continue;
    const pass=(item.evidence||[]).map(clean).find(value=>value.startsWith('presentation-pass:'))?.slice('presentation-pass:'.length).toUpperCase();
    if(pass&&!passes.has(pass))continue;
    const status=clean(item.status).toLowerCase(),evidence=(item.evidence||[]).map(clean);
    if(status==='verified')verified+=1;
    if(status==='failed'||evidence.some(value=>/regression.*fail|failure-cause:fan-in-regression-failed/i.test(value)))failed+=1;
  }
  return{verified,failed};
}
function graphicsEvolutionOpportunityScore(signal={},history={}){
  const base={OWNER_CHANGE_REQUEST:120,RUNTIME_CAPTURE_COMPARISON:92,GOLDEN_SCENE_OR_VISUAL_TARGET_GAP:88,VISUAL_DEBT:80,PLATFORM_PRESENTATION_PERFORMANCE_EVIDENCE:86,INTERNAL_OR_POST_RELEASE_PLAYTEST_PRESENTATION_FEEDBACK:76}[clean(signal.source)]||60;
  const text=clean(signal.text);
  const coreVisibility=/(?:player|character|hero|boss|combat|core|hud|플레이어|캐릭터|주인공|보스|전투|핵심)/i.test(text)?12:0;
  const severity=/(?:broken|regression|failure|failed|unreadable|clutter|placeholder|primitive|심각|깨짐|퇴보|실패|가독성|플레이스홀더)/i.test(text)?12:0;
  const platformImpact=/(?:mobile|frame|fps|performance|touch|모바일|프레임|성능|터치)/i.test(text)?8:0;
  const ownerRepeat=Math.max(0,Number(signal.ownerRepeatCount)||0);
  const repeatBoost=clean(signal.source)==='OWNER_CHANGE_REQUEST'?Math.max(0,ownerRepeat-1)*18:0;
  const expectedGain=Math.min(15,Math.max(0,(signal.affectedPasses||[]).length*4));
  const changeCost=Math.max(0,((signal.affectedPasses||[]).length-1)*2);
  const regressionRisk=Math.min(18,Math.max(0,Number(history.failed)||0)*6);
  const score=Math.max(0,base+coreVisibility+severity+platformImpact+repeatBoost+expectedGain-changeCost-regressionRisk);
  return{score,components:{base,coreVisibility,severity,platformImpact,repeatBoost,expectedGain,changeCost:-changeCost,regressionRisk:-regressionRisk}};
}
function presentationPrefix(project={}){
  return clean(project.engine).toLowerCase()==='web'?clean(project.gameId):`${clean(project.gameId)}-${clean(project.engine).toLowerCase()}`;
}
function isPresentationTaskRecord(item={}){
  const evidence=(item.evidence||[]).map(clean);
  return evidence.some(value=>value.startsWith('presentation-pass:'))||/-presentation-[a-z-]+-v\d+$/.test(clean(item.id));
}
function collectGraphicsEvolutionSignals(project={},queue={tasks:[]}){
  const signals=[];
  const push=(source,key,text,meta={})=>{
    const value=clean(text);
    if(!value||!presentationRelevantText(value))return;
    const affectedPasses=graphicsEvolutionAffectedPasses(value);
    if(!affectedPasses.length)return;
    const signal={source,key:clean(key)||source,text:value,affectedPasses,eventId:clean(meta.eventId)||null,ownerRepeatCount:Number(meta.ownerRepeatCount)||0};
    signal.fingerprint=graphicsEvolutionSignalFingerprint(signal);
    signal.priority=PRESENTATION_EVOLUTION_SIGNAL_PRIORITY[source]??99;
    const history=graphicsEvolutionHistory(queue,project,affectedPasses);
    signal.history=history;
    const scored=graphicsEvolutionOpportunityScore(signal,history);
    signal.score=scored.score;
    signal.scoreComponents=scored.components;
    if(!signals.some(row=>row.fingerprint===signal.fingerprint))signals.push(signal);
  };
  const runtimeEvidence=[
    clean(project.queueVibeWebImplementationReason),
    ...(project.queueStrictImplementationHardFailures||[]),
    ...(project.queueRoutingBlockers||[]),
    ...(project.developmentValidation?.blockers||[])
  ].filter(Boolean);
  for(const value of runtimeEvidence){
    if(/(?:golden.?scene|visual.?target|presentation.?quality.?gap|quality.?gap|target.?frame)/i.test(value))push('GOLDEN_SCENE_OR_VISUAL_TARGET_GAP','runtime-quality-gap',value);
    else if(/(?:frame|fps|performance|mobile.*(?:visual|effect|presentation)|presentation.*performance)/i.test(value))push('PLATFORM_PRESENTATION_PERFORMANCE_EVIDENCE','runtime-performance',value);
    else if(/(?:placeholder|primitive|asset|model|background|silhouette|style|visual.?debt)/i.test(value))push('VISUAL_DEBT','runtime-visual-debt',value);
    else push('RUNTIME_CAPTURE_COMPARISON','runtime-presentation',value);
  }
  for(const item of Array.isArray(queue?.tasks)?queue.tasks:[]){
    if(clean(item.gameId)!==clean(project.gameId))continue;
    const status=clean(item.status).toLowerCase();
    if(isPresentationTaskRecord(item))continue;
    const evidence=(item.evidence||[]).map(clean).filter(Boolean);
    if(item.ownerDirective===true&&status==='verified'&&presentationRelevantText(item.goal)){
      const eventId=ownerPresentationEventIdentity(item,evidence);
      const repeat=ownerPresentationRepeatCount(queue,project,item.goal);
      push('OWNER_CHANGE_REQUEST',eventId,clean(item.goal),{eventId,ownerRepeatCount:repeat});
    }
    if(status!=='verified')continue;
    for(const marker of evidence){
      if(!presentationRelevantText(marker))continue;
      if(/^owner-presentation-change:/i.test(marker)){
        const intent=marker.slice('owner-presentation-change:'.length),eventId=ownerPresentationEventIdentity(item,evidence),repeat=ownerPresentationRepeatCount(queue,project,intent);
        push('OWNER_CHANGE_REQUEST',eventId,intent,{eventId,ownerRepeatCount:repeat});
      }else if(/(?:golden.?scene|visual.?target|presentation.?quality.?gap|quality.?gap|target.?frame)/i.test(marker))push('GOLDEN_SCENE_OR_VISUAL_TARGET_GAP',clean(item.id),marker);
      else if(/(?:visual.?debt|placeholder|primitive)/i.test(marker))push('VISUAL_DEBT',clean(item.id),marker);
      else if(/(?:frame|fps|performance)/i.test(marker))push('PLATFORM_PRESENTATION_PERFORMANCE_EVIDENCE',clean(item.id),marker);
      else if(/(?:playtest|feedback)/i.test(marker))push('INTERNAL_OR_POST_RELEASE_PLAYTEST_PRESENTATION_FEEDBACK',clean(item.id),marker);
      else if(/(?:runtime|regression|failure|failed|issue|readability|clutter)/i.test(marker))push('RUNTIME_CAPTURE_COMPARISON',clean(item.id),marker);
    }
  }
  return signals.sort((a,b)=>b.score-a.score||a.priority-b.priority||a.fingerprint.localeCompare(b.fingerprint));
}
function presentationEvolutionTasksForFingerprint(queue={},fingerprint=''){
  return (Array.isArray(queue?.tasks)?queue.tasks:[]).filter(item=>(item.evidence||[]).some(value=>clean(value)===`graphics-evolution-trigger:${fingerprint}`));
}
function presentationEvolutionCycleNumber(queue={},prefix=''){
  let max=1;
  for(const item of Array.isArray(queue?.tasks)?queue.tasks:[]){
    const id=clean(item.id);
    if(!id.startsWith(`${prefix}-presentation-`))continue;
    const match=/-v(\d+)$/.exec(id);
    if(match)max=Math.max(max,Number(match[1])||1);
  }
  return max+1;
}
function nextGraphicsEvolutionTask(project,repoRoot,queue,relatives,stages){
  const signals=collectGraphicsEvolutionSignals(project,queue);
  if(!signals.length)return null;
  const prefix=presentationPrefix(project);
  for(const signal of signals){
    const existing=presentationEvolutionTasksForFingerprint(queue,signal.fingerprint);
    if(existing.some(item=>['queued','running','blocked','failed'].includes(clean(item.status).toLowerCase())))return null;
    const completedPasses=new Set(existing.filter(item=>clean(item.status).toLowerCase()==='verified').flatMap(item=>(item.evidence||[]).filter(value=>clean(value).startsWith('presentation-pass:')).map(value=>clean(value).slice('presentation-pass:'.length).toUpperCase())));
    const remaining=signal.affectedPasses.filter(pass=>!completedPasses.has(pass));
    if(!remaining.length)continue;
    const cycle=existing.length
      ?Math.max(...existing.map(item=>Number(/-v(\d+)$/.exec(clean(item.id))?.[1]||0)),2)
      :presentationEvolutionCycleNumber(queue,prefix);
    const pass=remaining[0],stage=stages.find(row=>row.pass===pass);
    if(!stage)continue;
    const id=`${prefix}-presentation-${stage.key}-v${cycle}`;
    if(hasTask(queue,id)){
      if(!taskVerified(queue,id))return null;
      continue;
    }
    const signalText=clean(signal.text).slice(0,800);
    const alternativesRequired=signal.score>=100||signal.ownerRepeatCount>=2||Number(signal.history?.failed||0)>0||signal.affectedPasses.length>=3;
    const alternativeInstruction=alternativesRequired
      ?'이 작업은 고영향 또는 반복 요청이므로 구현 전 최소 2개 접근을 비교하고, 기존 구조 보존·예상 표현 개선폭·회귀 위험을 기준으로 하나를 선택한다. 이전 접근을 이유 없이 그대로 반복하지 않는다.'
      :'영향 범위를 최소화하고 기존 책임 시스템을 직접 수정한다.';
    const goal=`${stage.goal}\n[INTELLIGENT_GRAPHICS_EVOLUTION] OBSERVE→SCORE→CHOOSE→IMPROVE→COMPARE→LEARN→REPLAN\n[GRAPHICS_EVOLUTION_CYCLE] cycle=${cycle}; trigger=${signal.source}; event=${signal.eventId||'AUTO'}; fingerprint=${signal.fingerprint}; score=${signal.score}; ownerRepeat=${signal.ownerRepeatCount}; affected=${signal.affectedPasses.join(',')}\n새 근거: ${signalText}\n${alternativeInstruction}\n수정 후 마지막 PASS checkpoint와 실제 전후 비교를 수행하고, 좋아진 결과와 실패/퇴보 결과 모두 기존 learning-motor로 반환한다. 영향 없는 게임플레이·저장·밸런스·판정은 보존한다.`;
    const out=task(id,project,goal,(Array.isArray(relatives)?relatives:[relatives]).filter(Boolean),signal.source==='OWNER_CHANGE_REQUEST'?'owner-immediate':'normal','medium',[
      'asset-production-parallel:v1',
      'presentation-quality-pipeline:v1',
      `presentation-pass:${stage.pass}`,
      'graphics-evolution:evidence-driven',
      `graphics-evolution-cycle:${cycle}`,
      `graphics-evolution-trigger-source:${signal.source}`,
      `graphics-evolution-trigger:${signal.fingerprint}`,
      `graphics-evolution-affected-passes:${signal.affectedPasses.join(',')}`,
      `graphics-evolution-signal-event:${signal.eventId||'AUTO'}`,
      `graphics-evolution-priority-score:${signal.score}`,
      `graphics-evolution-owner-repeat-count:${signal.ownerRepeatCount}`,
      `graphics-evolution-score-components:${encodeURIComponent(JSON.stringify(signal.scoreComponents))}`,
      `graphics-evolution-alternatives-required:${alternativesRequired?'YES':'NO'}`,
      'graphics-evolution-before-after-comparison-required',
      'graphics-evolution-verified-result-return-to-learning-required',
      'graphics-evolution-replan-after-checkpoint',
      'graphics-evolution-unlimited-generations:yes',
      'graphics-evolution-pass-alone-does-not-requeue',
      'graphics-evolution-same-signal-duplicate-forbidden',
      'presentation-preserve-gameplay-semantics',
      'presentation-runtime-qa-required',
      'graphics-pass-real-asset-binding-runtime-required',
      'mobile-performance-qa-required',
      'presentation-marker-only-pass:forbidden'
    ]);
    out.workUnits=7;
    out.assetProductionLane=true;
    out.estimatedRisk='high';
    out.speculativeEligible=true;
    out.atomicNeuronMode='PER_TASK_MICRO_FANIN';
    out.atomicCompletionRequired=true;
    out.graphicsEvolutionCycle=cycle;
    out.graphicsEvolutionTrigger={source:signal.source,eventId:signal.eventId||null,fingerprint:signal.fingerprint,score:signal.score,scoreComponents:{...signal.scoreComponents},ownerRepeatCount:signal.ownerRepeatCount,affectedPasses:[...signal.affectedPasses]};
    out.graphicsEvolutionDecision={loop:['OBSERVE','SCORE','CHOOSE','IMPROVE','COMPARE','LEARN','REPLAN'],alternativesRequired,minimumAlternatives:alternativesRequired?2:1,history:{...signal.history},releaseAuthority:false};
    if(signal.source==='OWNER_CHANGE_REQUEST')out.ownerDirective=true;
    out.evidence=[...new Set([...(out.evidence||[]),'atomic-neuron-stream:presentation','atomic-neuron-micro-fanin:per-task','graphics-atomic-candidate-isolation-required'])];
    return applyAdaptiveGraphicsReplacementContract(out,project,stage.pass,repoRoot);
  }
  return null;
}
export function findDeclaredDccAuthoringTask(project,repoRoot,queue,sharedAssetRegistry=null){
  const engine=clean(project?.engine).toLowerCase();
  if(!['roblox','unity'].includes(engine))return null;
  if(!['development-confirmed','release-confirmed'].includes(clean(project?.releaseState).toLowerCase()))return null;
  if(!assetProductionEnabled(repoRoot))return null;
  const responsibleFiles=presentationSourcesForProject(project,repoRoot);
  if(!responsibleFiles.length)return null;
  const targetPlatform=engine.toUpperCase(),gameId=clean(project?.gameId);
  // [내부 라이브러리] 동일 기획 실행에서 이미 검증된 현재 게임의 소스 바인딩 결과를 재사용한다.
  const registry=(typeof sharedAssetRegistry==='function'?sharedAssetRegistry():sharedAssetRegistry)
    ||synchronizeSourceBoundAssetConsumers({
      repoRoot,
      registry:readJson(path.join(repoRoot,'company-asset-library.json'),{assets:[]}),
      gameCatalog:{games:[{
        id:gameId,
        lifecycleState:'ACTIVE',
        productionClass:project.releaseState,
        robloxProjectPath:engine==='roblox'?(project.projectPath||('roblox-games/'+gameId)):undefined,
        unityProjectPath:engine==='unity'?(project.projectPath||('unity-games/'+gameId)):undefined
      }]}
    }).registry;
  const safeRelative=value=>{
    const normalized=posix(value);
    return Boolean(normalized&&!path.isAbsolute(normalized)&&!normalized.split('/').includes('..'));
  };
  const licenseAllowed=value=>{
    const license=clean(value),lower=license.toLowerCase();
    return Boolean(license)
      &&!/(?:^|[^a-z0-9])nc(?:[^a-z0-9]|$)/i.test(license)
      &&!lower.includes('unknown')
      &&!lower.includes('출처 불명')
      &&!lower.includes('재배포 제한');
  };
  const rows=[];
  for(const asset of Array.isArray(registry?.assets)?registry.assets:[]){
    if(!currentAssetConsumerGameIds(asset).includes(gameId))continue;
    if(!licenseAllowed(asset?.license||asset?.policy))continue;
    for(const recipe of Array.isArray(asset?.authoringRecipes)?asset.authoringRecipes:[]){
      const targets=(Array.isArray(recipe?.targetPlatforms)?recipe.targetPlatforms:[]).map(value=>clean(value).toUpperCase()).filter(Boolean);
      const outputs=(Array.isArray(recipe?.outputs)?recipe.outputs:[]).map(posix).filter(Boolean);
      const script=posix(recipe?.script);
      const recipeId=clean(recipe?.id);
      if(!recipeId||clean(recipe?.executor).toUpperCase()!=='BLENDER_PYTHON')continue;
      if(targets.length&&!targets.includes(targetPlatform))continue;
      if(!/\.py$/i.test(script)||!safeRelative(script)||!fs.existsSync(sourceFile(repoRoot,script)))continue;
      if(!outputs.length||outputs.some(file=>!safeRelative(file)))continue;
      if(recipe?.evidenceJson&&!safeRelative(recipe.evidenceJson))continue;
      if(recipe?.preview&&!safeRelative(recipe.preview))continue;
      rows.push({asset,recipe,script,outputs});
    }
  }
  rows.sort((a,b)=>clean(a.asset?.id).localeCompare(clean(b.asset?.id))||clean(a.recipe?.id).localeCompare(clean(b.recipe?.id)));
  for(const row of rows){
    const slug=clean(row.recipe.id).toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-+|-+$/g,'').slice(0,64)||'recipe';
    const id=`${gameId}-${engine}-declared-dcc-${slug}-v1`;
    if(hasTask(queue,id))continue;
    const family=clean(row.asset?.family||row.asset?.category).toUpperCase()||null;
    const license=clean(row.asset?.license||row.asset?.policy);
    const types=(Array.isArray(row.recipe?.types)?row.recipe.types:[]).map(value=>clean(value).toLowerCase()).filter(Boolean);
    const exactRecipe={
      ...row.recipe,
      id:clean(row.recipe.id),
      assetId:clean(row.asset?.id),
      family,
      license,
      targetPlatforms:[...(Array.isArray(row.recipe?.targetPlatforms)?row.recipe.targetPlatforms:[])],
      types:[...types],
      outputs:[...row.outputs],
      script:row.script,
      evidenceJson:row.recipe?.evidenceJson?posix(row.recipe.evidenceJson):null,
      preview:row.recipe?.preview?posix(row.recipe.preview):null,
      editableSource:row.recipe?.editableSource?posix(row.recipe.editableSource):row.script
    };
    const goal=[
      '[GRAPHICS_PRODUCTION] [DECLARED_DCC_AUTHORING]',
      `게임: ${project.name||gameId}; 플랫폼: ${targetPlatform}; declared recipe: ${exactRecipe.id}; source asset: ${exactRecipe.assetId}.`,
      '회사 자산 레지스트리에 이미 선언된 Blender/Python authoring recipe를 새 파이프라인 없이 기존 Vibe2 asset-development worker에서 실행한다.',
      `candidate 브랜치의 기존 Work Lock 안에 exact outputs를 실제 저장한다: ${row.outputs.join(', ')}.`,
      '게임의 기존 책임 소스는 생성 native artifact의 정확한 repository path와 artifact SHA256을 엔진 네이티브 표현과 함께 실제 바인딩해야 한다.',
      '미검증 source asset 자체를 VERIFIED 재사용 자산으로 간주하지 않는다. 생성 파일 존재만으로 PASS하지 않고 target runtime, mobile performance, independent QA, regression을 기존 흐름에서 통과해야 한다.',
      'Web 렌더 산출물을 복사하지 말고 플랫폼 네이티브 재제작 원칙을 유지한다.',
      '게임 규칙·데미지·체력·밸런스·경제·저장·진행·멀티플레이 권한은 변경하지 않는다.'
    ].join('\n');
    const out=task(id,project,goal,responsibleFiles,'high','high',[
      'asset-production-parallel:v1',
      'graphics-production:DECLARED_DCC_AUTHORING',
      'declared-dcc-authoring:v1',
      `declared-dcc-recipe:${exactRecipe.id}`,
      `declared-dcc-asset:${exactRecipe.assetId}`,
      `declared-dcc-platform:${targetPlatform}`,
      'declared-dcc-candidate-persistence:required',
      'declared-dcc-work-lock:existing-single-lock',
      'declared-dcc-exact-path-sha-binding:required',
      'declared-dcc-runtime-verification:required',
      'presentation-preserve-gameplay-semantics',
      'web-native-direct-asset-reuse:FORBIDDEN'
    ]);
    out.assetProductionLane=true;
    out.declaredDccAuthoring=true;
    out.assetAuthoring={recipes:[exactRecipe]};
    out.workUnits=6;
    out.speculativeEligible=false;
    out.atomicNeuronMode='PER_TASK_MICRO_FANIN';
    out.atomicCompletionRequired=true;
    return out;
  }
  return null;
}

export function findRobloxStudioAssetBackfillTask(project,repoRoot,queue){
  if(clean(project?.engine).toLowerCase()!=='roblox')return null;
  if(!['development-confirmed','release-confirmed'].includes(clean(project?.releaseState).toLowerCase()))return null;
  if(!assetProductionEnabled(repoRoot))return null;
  const root=posix(project.projectPath);
  if(root!==`roblox-games/${project.gameId}`)return null;
  const owners=[];
  const sourceText=robloxStudioAssetDetectionSourceFromRoot(sourceFile(repoRoot,root),{onSource:({relative,text})=>{
    if(Object.values(detectRobloxStudioAssetSystems({sourceText:text})).some(Boolean))owners.push(`${root}/${relative}`);
  }});
  const config=`${root}/shared/GameConfig.luau`;
  const candidates=[...(fs.existsSync(sourceFile(repoRoot,config))?[config]:[]),...owners];
  if(!candidates.length)return null;
  const systems=detectRobloxStudioAssetSystems({sourceText});
  const applicable=Object.keys(systems).filter(family=>systems[family]);
  const missing=applicable.filter(family=>!robloxStudioAssetFamilyBoundInText(sourceText,family));
  // 버전·속성 표시가 아니라 실제 기존 시스템의 렌더 소비를 확인한다.
  if(applicable.length&&!missing.length)return null;
  const baseId=`${project.gameId}-roblox-studio-asset-backfill-v1`;
  const prior=(queue.tasks||[]).filter(item=>item.id===baseId||clean(item.id).startsWith(baseId+'-'));
  if(prior.some(item=>!['verified','cancelled','completed','failed'].includes(clean(item.status).toLowerCase())))return null;
  const id=prior.length?`${baseId}-${stableHash(sourceText)}-${prior.length+1}`:baseId;
  if(hasTask(queue,id))return null;
  const goal=`[PRESENTATION_PASS:ASSET_ADAPTATION] [ROBLOX_STUDIO_ASSET_BACKFILL]
게임: ${project.name||project.gameId}
현재 Roblox 소스에는 실제 Studio Asset Library 소비가 부족하다. 누락 계열: ${missing.join(', ')||'실제 시스템과 적용 근거 확인 필요'}.
기존 GRAPHICS_PRODUCTION 입력 플래너가 선택한 Game Base Material Loadout과 검증 재사용 후보를 받아 Vibe2/Vibe3가 현재 책임 Luau 소스에 실제 적용한다.
플래너는 선택·전달만 하며 게임 소스를 직접 수정하지 않는다.
적용은 현재 게임의 아트 방향, Style Lock, 기존 실루엣/재질/환경/UI 언어를 보존하고 실제 Instance/Model/MeshPart/Material/Sound/Particle/Trail/UI/Animator 표현에 연결한다.
CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP 12개 계열을 전부 평가하고, 기존 시스템은 APPLIED, 실제로 없는 시스템만 근거와 함께 NOT_APPLICABLE로 기록한다.
local STUDIO_ASSET_BINDING_VERSION = 2, STUDIO_ASSET_SELECTION, STUDIO_ASSET_FAMILY_STATUS를 실제 바인딩과 함께 남기며 마커/주석/상수만 추가하는 no-op은 금지한다.
배경·지형·마을·집·학교·상점·랜드마크·나무·바위·가구·표지판 등 현재 맵 구성은 ENVIRONMENT/BUILDING/PROP 실제 에셋을 사용한다.
데미지·체력·쿨다운·히트박스·경제·진행·저장 의미·네트워크 권한은 변경하지 않는다.
적용 후 incremental static binding QA → 정확한 Roblox target-engine atom selection match → F5 UI/input + F8 core loop + runtime acceptance → fan-in/security 순으로 검증한다.
실제 Roblox 런타임 PASS 전에는 회사 VERIFIED 자산이나 positive mastery로 승격하지 않는다.`;
  const out=task(id,project,goal,candidates,project.gameId==='fantasy-survival'?'owner-immediate':'high','high',[
    'asset-production-parallel:v1',
    'presentation-quality-pipeline:v1',
    'presentation-pass:ASSET_ADAPTATION',
    'roblox-studio-asset-backfill:v1',
    'roblox-studio-asset-selection-handoff:required',
    'roblox-studio-asset-planner-source-mutation:forbidden',
    'roblox-studio-asset-vibe-application:required',
    'roblox-studio-asset-static-binding-qa:required',
    'roblox-studio-asset-target-engine-selection-match:required',
    'roblox-studio-asset-runtime-promotion:blocked-until-pass',
    'presentation-preserve-gameplay-semantics',
    'graphics-pass-real-asset-binding-runtime-required'
  ]);
  out.assetProductionLane=true;
  out.presentationPass='ASSET_ADAPTATION';
  out.studioAssetBackfill=true;
  out.workUnits=4;
  out.speculativeEligible=true;
  out.atomicNeuronMode='PER_TASK_MICRO_FANIN';
  out.atomicCompletionRequired=true;
  out.evidence=[...new Set([
    ...(out.evidence||[]),
    'atomic-neuron-stream:presentation',
    'atomic-neuron-micro-fanin:per-task',
    'graphics-atomic-candidate-isolation-required'
  ])];
  return applyAdaptiveGraphicsReplacementContract(out,project,'ASSET_ADAPTATION',repoRoot);
}

export function findPresentationQualityTask(project,repoRoot,queue){
  const engine=clean(project.engine).toLowerCase();
  if(!['web','unity','roblox','unreal'].includes(engine))return null;
  if(engine==='unreal'){const policy=centralPresentationPolicy(repoRoot);if(policy?.developmentAccess?.FORTNITE_UEFN==='OWNER_HOLD'||policy?.fortniteUefn?.developmentExecutionAllowed!==true)return null;}
  if(!['development-confirmed','release-confirmed'].includes(clean(project.releaseState).toLowerCase()))return null;
  if(engine!=='web'&&!assetProductionEnabled(repoRoot))return null;
  const relatives=presentationSourcesForProject(project,repoRoot);
  const relative=relatives[0]||null;
  if(!relative)return null;
  // 전 플랫폼 CC0 교체: 기존 등록 게임·기존 그래픽 책임 파일만 사용한다.
  const central=centralPresentationPolicy(repoRoot);
  const replacement=central?.ownerCanonicalRules?.rule5;
  const catalog=readJson(path.join(repoRoot,'game-catalog.json'),{games:[]});
  const registered=(catalog.games||[]).find(row=>clean(row.id)===clean(project.gameId));
  const replacementId=clean(project.gameId)+'-'+engine+'-library-cc0-replacement-v1';
  if(replacement?.enabled===true&&registered&&isAutonomousProductionTarget(project,repoRoot)
    &&!ownerDevelopmentHeld(central,project.gameId,engine)
    &&!(engine==='web'&&(webSourceRetiredInCatalog(registered)||clean(project.queueCanonicalState).toUpperCase()==='WEB_VIBE_REPAIR_REQUIRED'))&&!hasTask(queue,replacementId)){
    const goal='[ALL_PLATFORM_LIBRARY_CC0_REPLACEMENT] 현재 게임의 승인 설계와 실제 책임 소스를 먼저 읽고 모델·크리처·모션·장비·건물·환경·재질·VFX·UI·오디오의 실제 사용 바인딩을 조사한다. 등록 라이브러리와 assets/asset-license-ledger.json의 출처·CC0 라이선스·원본 SHA256을 검증한 원본 및 추적 가능한 게임별 파생만 사용하도록 교체한다. 같은 자산도 이 게임의 실루엣·역할·비율·재질·모션·조명·UI에 맞게 변형하고 공용 원본은 덮어쓰지 않는다. 다른 플랫폼 원본은 승인된 리그·접점·클립·텍스처 호환성을 검증한 네이티브 파생으로 기존 렌더·모션 책임 함수에 연결한다. 상업 이용 가능·회사 소유·플랫폼 기본 제공은 CC0 증거가 아니다. 부족한 자산은 기존 공급 요구에 연결하고 자체 제작 fallback이나 무관한 종으로 채우지 않는다. 비액션 게임에 전투를 추가하지 않는다. 현재 책임 범위의 교체만 구현하고 나머지 소비처·미호환·미확인 자산은 구체 GAP로 다음 기존 BUILD_UP에 연결한다. 게임 판정·밸런스·진행·저장·네트워크 권한을 보존한다. 교체한 같은 빌드의 전후 화면·모션 연속 프레임·모바일 조작·성능·저장 회귀와 기존 F0~F9 증거를 확보한 뒤에만 완료로 판정한다. 구형 자산은 모든 소비처가 검증된 대체로 연결된 뒤에만 제거한다. 보류 플랫폼이나 삭제 게임을 임의 재개하지 않는다.';
    const out=task(replacementId,project,goal,relatives,'owner-immediate','medium',[
      'owner-directive:'+replacement.authority,'owner-library-cc0-replacement:v1',
      'presentation-pass:ASSET_ADAPTATION','presentation-preserve-gameplay-semantics',
      'presentation-runtime-qa-required','cc0-original-hash-and-license-required'
    ]);
    out.ownerDirective=true;out.speculativeEligible=false;
    return out;
  }
  const stages=presentationStagesForProject(project);
  let previousId=null;
  for(const stage of stages){
    const prefix=presentationPrefix(project);
    const id=`${prefix}-presentation-${stage.key}-v1`;
    if(hasTask(queue,id)){
      if(!taskVerified(queue,id))return null;
      previousId=id;
      continue;
    }
    if(previousId&&!taskVerified(queue,previousId))return null;
    const out=task(id,project,stage.goal,relatives,project.gameId==='fantasy-survival'?'owner-immediate':'normal','medium',[
      'asset-production-parallel:v1',
      'presentation-quality-pipeline:v1',
      `presentation-pass:${stage.pass}`,
      'quality-contract:livingMotionVisualQualityContract',
      'quality-contract:assetProductionParallelContract',
      'quality-contract:genrePresentationQualityContract',
      'quality-contract:commercialReadinessGate',
      'presentation-canonical-order-preserved',
      'presentation-preserve-gameplay-semantics',
      'presentation-runtime-qa-required',
      'graphics-pass-real-asset-binding-runtime-required',
      'mobile-performance-qa-required',
      'presentation-real-runtime-graphics:v2',
      'presentation-marker-only-pass:forbidden',
      'presentation-placeholder-primitives:forbidden'
    ]);
    out.workUnits=7;
    out.assetProductionLane=true;
    out.estimatedRisk='high';
    out.speculativeEligible=true;
    out.atomicNeuronMode='PER_TASK_MICRO_FANIN';
    out.atomicCompletionRequired=true;
    out.evidence=[...new Set([
      ...(out.evidence||[]),
      'atomic-neuron-stream:presentation',
      'atomic-neuron-micro-fanin:per-task',
      'graphics-atomic-candidate-isolation-required'
    ])];
    return applyAdaptiveGraphicsReplacementContract(out,project,stage.pass,repoRoot);
  }
  return nextGraphicsEvolutionTask(project,repoRoot,queue,relatives,stages);
}
export function findWebPresentationQualityTask(project,repoRoot,queue){
  if(clean(project?.engine).toLowerCase()!=='web')return null;
  if(centralPresentationPolicy(repoRoot)?.ownerCanonicalRules?.rule5?.enabled===true)
    return findPresentationQualityTask(project,repoRoot,queue);
  // 소유자 CC0 모션 교체: 모든 개발 중 웹 게임을 기존 그래픽 작업·검증 경로로 인계한다.
  const replacement=centralPresentationPolicy(repoRoot)?.assetProductionParallelContract?.assetAcquisitionAndReuse?.webActionMotionReplacement;
  const id=clean(project.gameId)+'-web-cc0-action-motion-v1';
  const catalog=readJson(path.join(repoRoot,'game-catalog.json'),{games:[]});
  const game=(catalog.games||[]).find(row=>clean(row.id)===clean(project.gameId));
  const root=posix(project.projectPath);
  if(replacement?.enabled===true&&clean(project.releaseState).toLowerCase()==='development-confirmed'
    &&root==='web-games/'+clean(project.gameId)&&game&&!webSourceRetiredInCatalog(game)
    &&clean(project.queueCanonicalState).toUpperCase()!=='WEB_VIBE_REPAIR_REQUIRED'
    &&fs.existsSync(sourceFile(repoRoot,root+'/index.html'))&&!hasTask(queue,id)){
    const relatives=presentationSourcesForProject(project,repoRoot);
    const goal='[WEB_CC0_ACTION_MOTION_REPLACEMENT] 현재 승인 설계와 실제 실행 소스를 먼저 읽고 이 게임의 플레이어·NPC·적 액션 모션을 출처·CC0 라이선스·원본 SHA256이 확인된 기존 모션 라이브러리 클립으로 교체한다. assets/asset-license-ledger.json과 company-asset-library.json을 확인하고 KayKit 원본 리그의 Idle/Walking_A/Running_A/공격/방어/회피/피격/사망 클립을 장비·종·리그에 맞게 선택한다. 인간용 리그를 동물·곤충에 강제 적용하지 않는다. 원래 모델·실루엣·장비 접점은 보존하며 호환 리그를 검증해 리타게팅한다. 기존 THREE.AnimationMixer 또는 해당 게임의 실제 렌더러 책임 함수를 직접 수정하고 새 wrapper나 덧붙이기식 override는 만들지 않는다. 이미 CC0를 쓰면 실제 클립·상태 연결과 누락 동작을 검사해 필요한 부분만 고친다. 비액션 장르에는 전투 기능을 만들지 않는다. 기존 판정·공격 주기·이동 속도·저장·진행·밸런스·히트박스·서버 권한은 바꾸지 않는다. 한 번 재생할 액션은 LoopOnce, 반복 이동은 LoopRepeat로 구분하고 연속 공격·중단·재시작·사망 후 정지를 검증한다. 기존 2D나 호환 불가 리그는 임의 단순 도형 모션으로 완료 처리하지 말고 기존 3D 전환 책임 경로에서 호환 자산과 연결한다. CC0 원본 또는 호환 클립이 없으면 정확한 GAP를 기록하고 기존 동작은 검증된 교체 전까지 보존한다. 같은 빌드에서 모바일 이동·액션·피격·사망·재시작의 연속 프레임과 전후 비교를 남기고 기존 독립 QA·회귀·F0~F9를 통과한 뒤에만 교체 완료로 판정한다.';
    const out=task(id,project,goal,relatives,'owner-immediate','medium',[
      'owner-directive:'+replacement.requestId,'web-cc0-action-motion-replacement:v1',
      'presentation-pass:ASSET_ADAPTATION','presentation-preserve-gameplay-semantics',
      'presentation-runtime-qa-required','cc0-original-hash-and-license-required'
    ]);
    out.ownerDirective=true;out.speculativeEligible=false;
    return out;
  }
  return findPresentationQualityTask(project,repoRoot,queue);
}

function weatherPresentationSource(project,repoRoot){
  const root=posix(project.projectPath),engine=clean(project.engine).toLowerCase();
  const candidates=engine==='web'
    ?[`${root}/index.html`]
    :engine==='unity'
      ?[`${root}/Assets/Scripts/PrototypeAnimatedVisuals.cs`,`${root}/Assets/Scripts/RuntimeBootstrap.cs`]
      :engine==='roblox'
        ?[`${root}/client/Game.client.luau`,`${root}/shared/GameConfig.luau`]
        :[];
  return candidates.find(relative=>fs.existsSync(sourceFile(repoRoot,relative)))||null;
}
export function findWeatherPresentationTask(project,repoRoot,queue){
  if(!isWeatherPresentationPilot(project,repoRoot))return null;
  if(!['development-confirmed','release-confirmed'].includes(clean(project.releaseState).toLowerCase()))return null;
  const relative=weatherPresentationSource(project,repoRoot);if(!relative)return null;
  const text=readText(sourceFile(repoRoot,relative));
  if(/WEATHER_PRESENTATION_VERSION\s*=\s*1|WeatherPresentationVersion\s*=\s*1/i.test(text))return null;
  const engine=clean(project.engine).toLowerCase(),id=`${project.gameId}-${engine}-weather-presentation-v1`;
  if(hasTask(queue,id))return null;
  const native=engine==='unity'
    ?'Unity 네이티브 Particle System/Fog/Lighting/Material/Audio로 구현하고 Web 렌더 자산을 복사하지 않는다.'
    :engine==='roblox'
      ?'Roblox 네이티브 ParticleEmitter/Atmosphere/Lighting/ColorCorrection/Sound로 구현하고 Web 렌더 자산을 복사하지 않는다.'
      :'현재 Web 렌더/Canvas/CSS/WebAudio 책임 시스템을 직접 사용한다.';
  const goal=`[WEATHER_PRESENTATION] 마력숲에 CLEAR/RAIN/FOG/SNOW/STORM 날씨 표현과 화산 지역 VOLCANIC_ASH/HEAT_HAZE 대기 표현을 구현한다. ${native} 공격력·체력·이동속도·드랍률·경제·진행·저장 의미는 변경하지 않는다. 멀티에서는 authoritative weather state 하나를 모든 플레이어가 공유하고 join-in-progress도 현재 상태를 받게 한다. 저사양에서는 파티클 밀도만 낮추고 날씨 의미는 바꾸지 않는다. 실제 런타임 시각/오디오·멀티 동기화·모바일 성능 QA가 가능해야 하며 완료 소스에 WEATHER_PRESENTATION_VERSION=1 또는 엔진 언어 등가 마커를 둔다.`;
  const out=task(id,project,goal,[relative],'owner-immediate','medium',[
    'weather-presentation:v1',
    'weather-states:CLEAR,RAIN,FOG,SNOW,STORM',
    'weather-regional:VOLCANIC_ASH,HEAT_HAZE',
    'weather-presentation-only',
    'weather-multiplayer-authoritative-sync',
    'weather-mobile-adaptive-density',
    'weather-runtime-evidence-required',
    'platform-native-presentation-required',
    'web-native-direct-asset-reuse:FORBIDDEN'
  ]);
  out.workUnits=5;
  out.assetProductionLane=true;
  out.weatherPresentationLane=true;
  out.estimatedRisk='high';
  out.speculativeEligible=true;
  out.atomicNeuronMode='PER_TASK_MICRO_FANIN';
  out.atomicCompletionRequired=true;
  out.evidence=[...new Set([
    ...(out.evidence||[]),
    'atomic-neuron-stream:presentation',
    'atomic-neuron-micro-fanin:per-task',
    'graphics-atomic-candidate-isolation-required'
  ])];
  return out;
}

function scanExplicitMarkerTask(project,repoRoot,queue){
  const root=sourceFile(repoRoot,project.projectPath);if(!fs.existsSync(root))return null;
  const extensions=project.engine==='roblox'?new Set(['.luau','.lua','.json']):project.engine==='web'?new Set(['.html','.css','.js','.mjs','.json']):project.engine==='unity'?new Set(['.cs']):project.engine==='unreal'?new Set(['.verse','.cpp','.h','.hpp','.ini']):new Set(['.gd']);
  const stack=[root],rows=[];
  while(stack.length&&rows.length<3){
    const current=stack.pop();
    for(const entry of fs.readdirSync(current,{withFileTypes:true}).sort((a,b)=>a.name.localeCompare(b.name))){
      if(['node_modules','dist','build','.rbxcloud','Library','Temp','Logs','Binaries','Intermediate','Saved','DerivedDataCache','.git'].includes(entry.name))continue;
      const full=path.join(current,entry.name);
      if(entry.isDirectory()){stack.push(full);continue;}
      if(!extensions.has(path.extname(entry.name).toLowerCase()))continue;
      const text=readText(full);if(!/(TODO|FIXME|NotImplementedException)/.test(text))continue;
      const relative=posix(path.relative(repoRoot,full));
      if(queue.tasks.some(item=>(item.evidence||[]).includes(`maintenance-file:${relative}`)))continue;
      rows.push(relative);if(rows.length>=3)break;
    }
  }
  if(!rows.length)return null;
  const token=rows.map(x=>x.replace(/[^a-zA-Z0-9]+/g,'-')).join('-').slice(-64),id=`${project.gameId}-maintenance-bundle-${token}`;
  if(hasTask(queue,id))return null;
  const out=task(id,project,`[MAINTENANCE_BUNDLE] ${rows.join(', ')}에 이미 표시된 TODO/FIXME/NotImplementedException을 같은 기능 경계 안에서 가능한 만큼 함께 해결한다. 단순 한 줄 제거로 끝내지 말고 관련 안전성·오류 처리·기본 QA까지 책임 파일 범위에서 마무리한다. 핵심 규칙·밸런스·세이브 의미·유료 의존성은 바꾸지 않는다.`,rows,'low','medium',rows.map(x=>`maintenance-file:${x}`));
  out.workUnits=Math.max(3,rows.length+1);
  return out;
}
function expandTaskToMinimumWorkload(taskInput,project,policy){
  if(!taskInput)return null;
  const min=Math.max(2,Number(policy?.minWorkUnitsPerPackage||3));
  const substantial=Math.max(2,Number(policy?.substantialSingleTaskWorkUnits||3));
  const relatedMinimum=Math.max(2,Number(policy?.minRelatedImprovementsPerPackage||3));
  const current=estimateTaskWorkUnits(taskInput);
  if(taskInput.ownerDirective===true)return taskInput;
  const requiredByMinimum=Math.max(0,min-current);
  const requiredByQuantity=current>=substantial?0:relatedMinimum;
  const requiredScopeCount=Math.max(requiredByMinimum,requiredByQuantity);
  if(requiredScopeCount<=0)return taskInput;
  const catalog=[
    ['bug-hardening','직접 관련 오류 처리·예외 경로와 실패 피드백을 보강한다.'],
    ['system-connection','현재 책임 시스템과 인벤토리·진행·전투·상호작용 중 실제 연결된 경로의 상태 일치를 확인하고 발견 문제를 수정한다.'],
    ['feedback-polish','성공·실패·상태 변화 피드백을 실제 판정 시점과 맞추고 누락된 피드백을 보강한다.'],
    ['ux-mobile-readability','모바일 입력·가독성·메뉴 흐름을 점검하고 현재 책임 범위의 발견 문제를 수정한다.'],
    ['qa-regression','변경 책임 범위와 직접 의존 경로의 incremental QA를 통과한다.'],
    ['performance-sanity','같은 책임 범위에서 반복 업데이트·객체·이펙트·메모리의 기본 성능 퇴행을 점검하고 발견 문제를 수정한다.'],
    ['contract-safety','기존 규칙·밸런스·세이브 키와 의미·네트워크 권한을 보존하고 회귀를 점검한다.']
  ];
  const selected=catalog.slice(0,Math.min(catalog.length,requiredScopeCount));
  const scopes=selected.map(([scope])=>scope);
  const scopeText=selected.map(([,description],index)=>`${index+1}. ${description}`).join('\n');
  const evidence=[
    ...(taskInput.evidence||[]),
    'work-package-auto-expanded',
    `work-package-expanded-to-minimum:${min}`,
    ...scopes.map(scope=>`work-package-scope:${scope}`)
  ];
  return{
    ...taskInput,
    goal:`${taskInput.goal}\n\n[WORK PACKAGE AUTO-EXPANSION]\n${scopeText}`,
    evidence:[...new Set(evidence)]
  };
}
function uniqueTaskCandidates(rows=[]){const seen=new Set();return rows.filter(task=>{if(!task||seen.has(task.id))return false;seen.add(task.id);return true;});}
function findWebStrictImprovementTask(project,repoRoot,queue){if(project.engine!=='web'||project.releaseState!=='development-confirmed')return null;const v=project.developmentValidation||{},score=Number(v.score);if(!Number.isFinite(score)||score<80||score>88)return null;const relative=`${posix(project.projectPath)}/index.html`,file=sourceFile(repoRoot,relative);if(!fs.existsSync(file))return null;const id=`${project.gameId}-web-strict-improvement-to-89`;if(hasTask(queue,id))return null;const blockerText=(v.blockers||[]).join(' | ')||'latest validation weak axes';const goal=`[WEB_STRICT_80_88_TO_89] 현재 Web Strict 점수 ${score}점이다. 기존 실제 게임과 승인 설계는 보존하고 최신 development validation의 약한 축/차단 근거를 직접 수정해 89점 목표까지 품질을 올린다. 검증 근거: ${v.path||"unknown"}. blockers=${blockerText}. 숫자·라벨·검증 버튼만 바꾸는 점수 조작은 금지한다. 실제 플레이 변화, 시스템 연결, 장르 품질, Web 플랫폼 품질 중 근거가 약한 책임 영역을 구현하고 모바일/저장/회귀 QA를 다시 통과시킨다. 90점 승격 게이트나 독립 재검증 규칙은 변경하지 않는다.`;return task(id,project,goal,[relative],'high','medium',[`web-strict-score:${score}`,`development-validation:${v.path||"missing"}`,...(v.blockers||[]).map(x=>`validation-blocker:${x}`)]);}
function findExistingWebDevelopmentContinuationTask(project,repoRoot,queue){
  if(project.engine!=='web'||project.releaseState!=='development-confirmed')return null;
  const validation=project.developmentValidation||{};
  const score=Number(validation.score);
  if(clean(validation.state).toUpperCase()!=='MISSING'||Number.isFinite(score))return null;
  const relative=`${posix(project.projectPath)}/index.html`,file=sourceFile(repoRoot,relative);
  if(!fs.existsSync(file))return null;
  const id=`${project.gameId}-existing-web-development-continuation-v1`;
  if(hasTask(queue,id))return null;
  const goal=`[EXISTING_WEB_DEVELOPMENT_CONTINUATION] ${project.name||project.gameId}는 ACTIVE DEVELOPMENT_CONFIRMED 기존 실제 Web 게임이지만 최신 development validation이 아직 없다. 기존 게임/세이브/핵심 루프를 재생성하거나 초기화하지 말고 현재 소스를 기준으로 개발을 계속한다. 실제 플레이에서 체감되는 하나의 일관된 기능 패키지를 구현하거나 현재 끊긴 시스템 연결을 완성하고, 모바일 입력·상태 일치·저장 호환·실패/재시도·회귀 안정성을 함께 확인한다. 검증용 숫자/라벨/버튼만 추가하는 작업은 금지한다. 변경 후 다음 Web 실제 플레이 검증이 가능한 상태로 만든다. 회사/홈페이지 정책 파일은 수정하지 않는다.`;
  return task(id,project,goal,[relative],'high','medium',['existing-web-continuation','development-validation:missing','preserve-existing-game']);
}

// 메인: 기존 개발→F0~F9 검증 완료 뒤 새 아이디어를 기존 책임 코드에서 계속 구현한다.
export function findWebRecurringBuildUpTask(project,repoRoot,queue){
 if(project.engine!=='web'||project.releaseState!=='development-confirmed'
   ||project.ownerDevelopmentHold===true||project.ownerDevelopmentStopped===true)return null;
 const root=posix(project.projectPath);
 if(!/^web-games\/[a-zA-Z0-9._-]+$/.test(root)||!fs.existsSync(sourceFile(repoRoot,root+'/index.html')))return null;
 // 미완성 변경이 있으면 다음 세대를 시작하지 않는다. 검증·저장·배포 단계도 건너뛰지 않는다.
 if((queue.tasks||[]).some(t=>clean(t.gameId)===project.gameId&&clean(t.target).toLowerCase()==='web'
   &&isDevelopmentImplementation(t)&&['queued','running'].includes(clean(t.status).toLowerCase())))return null;
 const prefix=project.gameId+'-web-autonomous-build-up-v';
 const history=(queue.tasks||[]).filter(t=>clean(t.id).startsWith(prefix)&&/^\d+$/.test(clean(t.id).slice(prefix.length)))
   .sort((a,b)=>Number(a.id.slice(prefix.length))-Number(b.id.slice(prefix.length)));
 const prev=history.at(-1)||null,last=clean(prev?.status).toLowerCase();
 if(prev&&!['verified','done','completed','failed','error','rejected'].includes(last))return null;
 const version=prev?Number(prev.id.slice(prefix.length))+1:1;
 if(!Number.isSafeInteger(version)||version<1)return null;
 const previousFailed=['failed','error','rejected'].includes(last);
 const pendingFailure=!prev?(queue.tasks||[]).filter(t=>clean(t.gameId)===project.gameId
   &&clean(t.target).toLowerCase()==='web'&&isDevelopmentImplementation(t)
   &&['failed','error','rejected'].includes(clean(t.status).toLowerCase())).at(-1):null;
 const previousSource=clean(prev?.buildUpSourceTree||prev?.buildUpDirective?.sourceTreeFingerprint||prev?.recurringSourceTreeFingerprint);
 const sourceNow=previousSource?inspectGameSources({repoRoot,sourceRoots:[root]}).sourceTreeFingerprint:'';
 const noSourceGrowth=Boolean(prev&&['verified','done','completed'].includes(last)&&previousSource&&sourceNow===previousSource);
 const ownPlaytest=project.queueRuntimeObserved===true&&clean(project.queueRuntimeEvidencePlatform).toUpperCase()==='WEB';
 const playtestFailure=ownPlaytest&&project.queueRuntimePassed!==true&&Boolean(clean(project.queueRuntimeFailureSignature));
 const failed=previousFailed||Boolean(pendingFailure)||noSourceGrowth||playtestFailure;
 const cause=playtestFailure?{id:'recorded-web-playtest',blocker:clean(project.queueRuntimeFailureSignature)}
   :noSourceGrowth?{id:prev.id,blocker:'NO_GAME_SOURCE_DELTA_AFTER_VERIFIED_CYCLE'}:previousFailed?prev:pendingFailure;
 const verifiedGrowthCount=history.filter(t=>['verified','done','completed'].includes(clean(t.status).toLowerCase())
   &&!clean(t.goal).includes('[WEB_CAUSAL_REPAIR]')).length;
 const passed=Math.max(0,verifiedGrowthCount-(noSourceGrowth&&!clean(prev?.goal).includes('[WEB_CAUSAL_REPAIR]')?1:0));
 const domains=[
  ['CORE_FUN','핵심 조작→행동→결과의 재미와 적 대응을 기존 게임 규칙 안에서 강화한다. 적·보스·NPC AI가 실제 존재하는 게임에서는 인식·거리 유지·추격·회피·측면 이동·협동·공격 시점의 실패를 기존 AI 책임 함수에서 수리하고 실제 플레이로 검증한다. 체력·공격력·드롭·보상·밸런스 수치·엔진 판정·저장은 변경하지 않는다.'],
  ['PROGRESSION','현재 존재하는 경제·성장·퀘스트·연구 중 막힌 해금·보상 연결을 실제 구현한다.'],
  ['WORLD_CONTENT','현재 게임의 지역·인물·건물·장르 시스템에서 파생된 새 사건과 상호작용을 승인 설계 안에서 구현한다.'],
  ['GRAPHICS_AUDIO','해당 게임 고유의 3D 모델·모션·음악·전투 피드백을 실제 렌더 함수에서 개선한다.'],
  ['MOBILE_SAVE','모바일 터치·성능·화면 잘림·진행막힘·세이브/복구와 시작 경험을 고친다.']
 ];
 const [focus,idea]=domains[passed%domains.length];
 const verifiedGameplayDesign=latestVerifiedDesign(repoRoot,project.gameId);
 const approvedGameplayTuning=!failed&&ownerGameplayImprovementScope(repoRoot,project,verifiedGameplayDesign,focus);
 const approvedGameplayDesignPath=approvedGameplayTuning?posix(path.relative(repoRoot,verifiedGameplayDesign.file)):'';
 const gameplayTuningInstruction=approvedGameplayTuning
   ?' [OWNER_APPROVED_CONTINUOUS_GAMEPLAY_IMPROVEMENT_20261030] 오너는 허용된 모든 기존 게임의 체력·공격력·피해·스킬·전투 기능·적 AI·보상/드롭·경제/난이도 밸런스를 반복 개선하도록 명시 지시했다. 현재 게임의 검증 설계와 실제 플레이·원인 근거를 먼저 확인하고, 필요성이 입증된 해당 게임의 원래 엔진 책임 코드만 조정한다. 전후 생존율·적 처치 시간·난이도 곡선·보상/자원 수지·전략 차이를 비교하고 저장 호환/중복보상/불가능한 진행/모바일 입력을 회귀검사한다. 실제 QA와 F0~F9 검증 전에 PASS나 배포 성공을 주장하지 않는다. 오너 지시는 엔진 서버 권한·세이브 스키마·보안·유료 API·타 플랫폼 보류를 해제하지 않는다.'
   :'';
 const tunedIdea=approvedGameplayTuning
   ?idea.replace('체력·공격력·드롭·보상·밸런스 수치·엔진 판정·저장은 변경하지 않는다.','수치·보상은 오너 승인 범위의 실제 게임 엔진 원본에서만 개선하며 기존 저장·엔진 판정 권한을 보존한다.')
   :idea;
 // 큰 게임은 index.html을 장식하지 않고 실제 게임 모듈을 우선 수정한다.
 const owner=['game-v3.js','game.js','main.js','script.js','app.js','index.js','index.html']
   .map(name=>root+'/'+name).find(file=>fs.existsSync(sourceFile(repoRoot,file)))||root+'/index.html';
 // 그래픽 회차에는 기존 렌더 파일을 실제 쓰기 책임 범위에 넣는다. 다른 게임·공용 자산으로 권한을 넓히지 않는다.
 const presentationFiles=focus==='GRAPHICS_AUDIO'
   ?['render-v3.js','world3d.mjs','gem3d.mjs','render.js','renderer.js','render.mjs','style.css']
     .map(name=>root+'/'+name).filter(file=>fs.existsSync(sourceFile(repoRoot,file))):[];
 const responsible=[...new Set([...presentationFiles,owner])];
 const playtestContext=ownPlaytest
   ?'\n기존 자동 플레이테스트 관측: '+JSON.stringify({sourceRevision:project.queueRuntimeSourceRevision||null,
     runtimePassed:project.queueRuntimePassed===true,failureSignature:project.queueRuntimeFailureSignature||null,
     finding:project.queueRuntimePlaytestFinding||null,responsibleSource:project.queueRuntimeResponsibleSource||null})
   :'\n현재 회차 실제 플레이 효과는 미검증이다. 예측·정적 검사·타 게임 관측을 이 게임의 실제 플레이 통과로 기록하지 않는다.';
 const goal=failed
   ?'[WEB_CAUSAL_REPAIR] '+project.gameId+' 이전 '+cause.id+' 실패 원인과 정확한 QA 근거를 조사하고 같은 책임 함수에서 수정해 동일 검증을 재실행한다: '+[cause.blocker,cause.lastOutcome].map(clean).filter(Boolean).join(' | ').slice(0,300)
   :'[WEB_AUTONOMOUS_BUILD_UP] '+project.gameId+' 세대 '+version+' / '+focus+'\n'+tunedIdea+gameplayTuningInstruction+
     '\n검증된 전 세대·현재 소스·승인 설계·실제 플레이 문제를 비교해 한 가지 일관된 게임 기능 아이디어를 선택하고 기존 함수에 실제 구현한다. 문서·라벨·검증 버튼만 변경해 완료 처리하지 않는다. 기존 게임 정체성·밸런스·성벽/경제/동맹 같은 핵심 기능·저장 키와 저장 의미를 임의로 변경하지 않는다. 승인 근거 없는 신규 밸런스 변경은 금지한다. 해당 게임의 기존 BUILD_UP→F0~F9 후보·모바일 브라우저·저장·회귀·정확한 소스 revision 검증 후에만 다음 세대로 이어간다. 새 큐·워크플로·래퍼·우회 배포를 만들지 않는다.';
 let out=task(prefix+version,project,goal+playtestContext,responsible,failed?'high':'normal','medium',[
   'web-autonomous-recurring-build-up:v1','web-recurring-focus:'+focus,
   ...(approvedGameplayTuning?['owner-continuous-gameplay-improvement:'+GAMEPLAY_OWNER_IMPROVEMENT_DIRECTIVE,'owner-continuous-gameplay-design:'+approvedGameplayDesignPath,'owner-continuous-gameplay-regression-required']:[]),
   'web-loop:EXISTING_BUILD_UP_F0_F9','real-source-diff-required','preserve-existing-save-and-rules',
   'web-playtest-feedback:'+(ownPlaytest?'OBSERVED':'UNVERIFIED'),
   ...(noSourceGrowth?['web-source-growth:NO_DELTA_REPAIR_REQUIRED']:[]),
   ...(failed?['failed-generation-repair:'+cause.id]:[])
 ]);
 out=attachGameSpecificBuildUpDirective(out,project,repoRoot,queue);
 return {...out,recurringSourceTreeFingerprint:clean(out.buildUpSourceTree)||sourceNow
   ||inspectGameSources({repoRoot,sourceRoots:[root]}).sourceTreeFingerprint,
   autonomousEvolution:{existingLoopOnly:true,sourceMutationRequired:true,playtestAfterPublicationRequired:true,
     preserveSaveAndRules:true,focus,observedFeedback:ownPlaytest,nextCycleUsesVerifiedEffect:true}};
}
function findRobloxInternalPlaytestTask(project,repoRoot,queue){
  if(project.engine!=='roblox'||project.releaseState!=='development-confirmed')return null;
  if(project.queueRobloxQualityBuildUpRequired===true)return null;
  const state=clean(project.queueCanonicalState).toUpperCase(),step=clean(project.queueCurrentStep).toUpperCase();
  if(state!=='INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG'&&step!=='INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG')return null;
  if(project.queueRobloxInternalReleaseReady!==true)return null;
  const root=posix(project.projectPath),sourceDir=sourceFile(repoRoot,root);if(!fs.existsSync(sourceDir))return null;
  const exactSource=clean(project.queueRobloxInternalReleaseSource||project.queueRobloxSourceCommit);
  const exactArtifact=clean(project.queueRobloxInternalReleaseArtifact||project.queueRobloxArtifactIdentity);
  const version=Number(project.queueRobloxInternalReleaseVersion||0);
  if(!exactSource||!exactArtifact||!version)return null;
  const core=['shared/GameConfig.luau','server/Game.server.luau','client/Game.client.luau'].map(rel=>root+'/'+rel).filter(rel=>fs.existsSync(sourceFile(repoRoot,rel)));
  if(!core.length)return null;
  const id=project.gameId+'-roblox-internal-playtest-debug-'+exactSource.slice(0,12);
  if(hasTask(queue,id))return null;
  const failures=[...new Set([...(project.queueRoutingBlockers||[]),project.queueRobloxFailureStage,project.queueRobloxFailureSignature].map(clean).filter(Boolean))];
  const prior=(queue.tasks||[]).filter(row=>row.gameId===project.gameId&&(row.evidence||[]).includes('internal-playtest-co-development:yes')&&['failed','blocked'].includes(clean(row.status).toLowerCase()));
  const saturation=classifyVibePatchSaturation({attempts:prior.map(row=>({status:row.status,responsibleFiles:row.responsibleFiles||[],failureSignature:clean(row.blocker)})),responsibleFiles:core,threshold:3});
  const failureContext=failures.length?failures.join(' | '):'NO_REPRODUCIBLE_RUNTIME_FAILURE_RECORDED';
  const mode=saturation.saturated?'ROOT_CAUSE_MODE':'FOCUSED_REPAIR';
  const goal='[ROBLOX_INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG] game='+String(project.name||project.gameId)+'\nexact source='+exactSource+' artifact='+exactArtifact+' version='+version+' mode='+mode+'\nUse the already-published internal build as the current Candidate. Consume reproducible internal playtest evidence and Owner feedback when present, trace the first failure to the original responsible source, and preserve working gameplay, save meaning, and core loop. Never fabricate an observed runtime PASS and never satisfy acceptance by adding marker strings. If no reproducible runtime failure is recorded, do not invent a gameplay change; only repair concrete static defects, duplicate declarations, or broken bindings that are directly evidenced by the current source. After three repeated failures on the same responsibility, stop micro-patch accumulation and repair or redesign the original responsible system under ROOT_CAUSE_MODE. failure-evidence='+failureContext;
  const out=task(id,project,goal,core,'critical','medium',[
    'roblox-stage:INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG','internal-playtest-co-development:yes','repair-mode:'+mode,
    'internal-roblox-version:'+version,'internal-release-source:'+exactSource,'internal-release-artifact:'+exactArtifact,
    'acceptance:OBSERVED_INTERNAL_PLAYTEST_EVIDENCE_REQUIRED',...failures.map(value=>'runtime-failure:'+value)
  ]);
  out.changeSetId=id;out.baseSourceRevision=exactSource;out.sourceRevision=exactSource;out.internalRobloxVersion=version;
  out.acceptanceContract={observable:['EXACT_INTERNAL_RELEASE_SOURCE_BOUND','NO_FABRICATED_RUNTIME_PASS','AFFECTED_CORE_LOOP_REVALIDATED_WHEN_CHANGED','EXISTING_VALID_FEATURES_PRESERVED'],markerOnlyPassForbidden:true,preserveExistingBehaviorRequired:true,exactRevisionRequired:true,runtimeObservationRequired:true};
  out.failureEvidence=failures;out.currentStep='INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG';out.patchSaturation=saturation;
  return out;
}
export function attachRobloxDistilledLearning(taskInput={},project={}, {playbooks={},distillation={}}={}){
  if(!taskInput||clean(project?.engine).toLowerCase()!=='roblox')return taskInput;
  const context=createRobloxVibe3LearningContext({
    gameId:clean(project.gameId),
    profile:{genre:clean(project.genre),subgenre:clean(project.subgenre),playMode:clean(project.playMode),designAxes:project.designAxes,styleLock:project.styleLock},
    playbooks,
    distillation
  });
  if(!context.applied||(!(context.distilledPatterns||[]).length&&!(context.distilledPrinciples||[]).length))return taskInput;
  const contextText=[
    '',
    '[VERIFIED_ROBLOX_DISTILLED_CONTEXT]',
    'Use these as transferable implementation principles only; do not copy external game code, assets, identifiers, layout, or protected expression.',
    ...(context.distilledPatterns||[]).map(value=>'pattern='+value),
    ...(context.distilledPrinciples||[]).map(value=>'principle='+value),
    'Fresh task QA and current-game acceptance remain mandatory; this context cannot satisfy a runtime or visual PASS by itself.'
  ].join('\n');
  return{
    ...taskInput,
    goal:clean(taskInput.goal)+contextText,
    robloxLearningContext:context,
    evidence:[...new Set([...(taskInput.evidence||[]),...(context.distilledSourceIds||[]).map(id=>'roblox-distilled-source:'+id),'roblox-distilled-context:advisory','roblox-distilled-transfer-fresh-qa-required'])]
  };
}


// A source-preflight failure is a source-stage repair, not a Studio runtime observation.
// Require the same active game, the canonical F0 stage/signature and a recorded
// source SHA before changing the existing build-up worker's next action.
function exactRobloxF0PreflightFailure(project={}){
  const id=clean(project.gameId),source=clean(project.queueRobloxSourceCommit);
  return clean(project.engine).toLowerCase()==='roblox'
    &&/^[a-z0-9][a-z0-9-]{1,63}$/.test(id)
    &&posix(project.projectPath)===`roblox-games/${id}`
    &&project.ownerDevelopmentHold!==true&&project.ownerDevelopmentStopped!==true
    &&clean(project.queueCanonicalState).toUpperCase()==='F0_SOURCE_PREFLIGHT_REPAIR_REQUIRED'
    &&clean(project.queueCurrentStep).toUpperCase()==='ROBLOX_F0_SOURCE_PREFLIGHT'
    &&clean(project.queueRobloxFailureStage).toUpperCase()==='F0_SOURCE_INTEGRITY'
    &&clean(project.queueRobloxFailureSignature)==='ROBLOX_F0_SOURCE_PREFLIGHT_FAILED'
    &&(project.queueRoutingBlockers||[]).map(clean).includes('roblox-f0-source-preflight-failed')
    &&/^[0-9a-f]{40}$/i.test(source);
}

function applyRobloxF0PreflightRepairDirective(directive,project,platformLane){
  if(platformLane!=='roblox'||!exactRobloxF0PreflightFailure(project)
    ||project.queueRobloxQualityBuildUpRequired===true)return directive;
  const sourceRevision=clean(project.queueRobloxSourceCommit);
  const reason='exact same-game F0_SOURCE_INTEGRITY / ROBLOX_F0_SOURCE_PREFLIGHT_FAILED source preflight failed at '+sourceRevision+'; investigate and repair responsible source, then rerun canonical F0 before F1 or publication';
  return{
    ...directive,
    nextActionDecision:{action:'CAUSAL_REPAIR',reason},
    playtestRuntimeFindings:{...directive.playtestRuntimeFindings,
      runtimeObserved:false,runtimePassed:false,
      f0SourcePreflightFailure:{sourceRevision,stage:'F0_SOURCE_INTEGRITY',
        signature:'ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',runtimeObserved:false}},
    effectivenessMeasurement:{...directive.effectivenessMeasurement,
      previousGeneration:{classification:'SOURCE_PREFLIGHT_FAILED',reason,runtimeObserved:false}}
  };
}

function applyRobloxQualityRepairDirective(directive,project,platformLane,repoRoot=process.cwd()){
  if(platformLane!=='roblox'||project.queueRobloxQualityBuildUpRequired!==true)return directive;
  const studioQualityFailure=project.queueRobloxQualityBuildUpEvidence||null;
  const packageFailure=studioQualityFailure?.authority==='roblox-package-asset-binding-failure';
  const f0Failure=studioQualityFailure?.authority==='roblox-f0-gameplay-product-readiness-failure';
  const contractFailure=studioQualityFailure?.authority==='roblox-source-static-contract-failure';
  const runtimeObserved=!packageFailure&&!f0Failure&&!contractFailure;
  const reason=packageFailure
    ?'current source package asset binding failure requires game-side source repair; internal assets must remain unchanged'
    :contractFailure?'current approved design and source contract failure requires actual source repair; preserve gameplay rules and use the existing design flow for unresolved conflicts'
    :f0Failure?'current source F0 design-bound gameplay gaps require source repair before real runtime testing'
    :'current source Studio product-quality failure requires source repair before another observation';
  // [자동 개선 판단 갱신] 동일 소스의 기존 BUILD_UP 지시를 재사용해도 신규 실측 실패가 우선한다.
  // 기존 검증된 책임 소스 선택만 재사용하며, 실패 원인을 확인했다고 주장하거나 새 쓰기 권한을 만들지 않는다.
  const previousQuality=directive.robloxHolisticQualityPlan;
  const repairFiles=previousQuality?robloxQualityRepairFiles(project,repoRoot):[];
  const work=previousQuality?.autonomousWorkUnit||{};
  const qualityPlan=previousQuality?{
    ...previousQuality,
    autonomousWorkUnit:{
      ...work,id:'CURRENT_CAUSAL_FAILURE',priority:'P0',mode:'REPAIR_CURRENT_CAUSAL_FAILURE_FIRST',
      sourceFiles:repairFiles,sourceAsset:null,ownerDiscoveryRequired:true,
      failureSignature:clean(project.queueRobloxFailureSignature)||null,
      evidence:runtimeObserved?'EXISTING_RUNTIME_QUALITY_FAILURE':'EXISTING_SOURCE_QUALITY_FAILURE',
      verifiedRuntime:false,
      workScope:{authorizedSourceFiles:repairFiles,authorizedFileCount:repairFiles.length,
        writableScopeExpanded:false,directMutationAuthorized:false,exactOwnerCauseVerified:false},
      action:'INSPECT_CANDIDATE_OWNERS_IDENTIFY_EXACT_CAUSE_REPAIR_AND_RERUN_FAILED_GATE'
    }
  }:null;
  return{
    ...directive,
    ...(qualityPlan?{robloxHolisticQualityPlan:qualityPlan}:{}),
    playtestRuntimeFindings:{...directive.playtestRuntimeFindings,studioQualityFailure,runtimeObserved,runtimePassed:false},
    nextActionDecision:{action:'CAUSAL_REPAIR',reason},
    effectivenessMeasurement:{...directive.effectivenessMeasurement,previousGeneration:{classification:'REGRESSION',reason,runtimeObserved}}
  };
}

function buildUpDesignRecordForProject(rawDesignRecord,project,platformLane=studioQualityLane(project)){
  const effectiveDesignRecord=JSON.parse(JSON.stringify(rawDesignRecord||{}));
  effectiveDesignRecord.content=effectiveDesignRecord.content&&typeof effectiveDesignRecord.content==='object'?effectiveDesignRecord.content:{};
  if(platformLane==='roblox'){
    const mode=clean(project?.playMode).toUpperCase();
    const genre=clean(project?.genre),subgenre=clean(project?.subgenre);
    if(mode)effectiveDesignRecord.content.multiplayerMode=mode;
    effectiveDesignRecord.content.robloxBuildProfile={
      ...(effectiveDesignRecord.content.robloxBuildProfile||{}),
      ...(genre?{genre}:{}),
      ...(subgenre?{subgenre}:{}),
      ...(mode?{playMode:mode,multiplayerRequired:mode!=='SINGLE',networkingRequired:mode!=='SINGLE',multiplayerQaRequired:mode!=='SINGLE'}:{})
    };
  }
  return effectiveDesignRecord;
}
function approvedDesignFingerprintForProject(designRecord,project,platformLane=studioQualityLane(project)){
  return crypto.createHash('sha256')
    .update(JSON.stringify(extractDesignContext(buildUpDesignRecordForProject(designRecord,project,platformLane))))
    .digest('hex');
}

export function robloxQualityRepairFiles(project,repoRoot){
  if(project?.queueRobloxQualityBuildUpRequired!==true)return [];
  const failure=project.queueRobloxQualityBuildUpEvidence;
  let files=[];
  if(failure?.authority==='roblox-package-asset-binding-failure'){
    const threshold=failure.assetThreshold||{};
    const failedFamilies=new Set((threshold.blockers||[]).map(value=>clean(value).split(':').at(-1)));
    files=(threshold.familyResults||[]).filter(row=>failedFamilies.has(row.family))
      .flatMap(row=>row.responsibleFiles||[]);
  }else if(failure?.authority==='roblox-source-static-contract-failure'){
    files=['shared/GameConfig.luau','server/Game.server.luau','client/Game.client.luau'];
  }else if(failure?.authority==='roblox-official-studio-mcp-product-quality-failure'){
    // Observed Studio failures must reach the same game's real source repair lane,
    // not be silently reduced to mobile UI alone. These are file triage candidates,
    // NOT a verified root-cause claim or permission to bypass release QA.
    const revision=clean(failure.sourceRevision),artifact=clean(failure.artifactIdentity);
    const exact=/^[0-9a-f]{40}$/i.test(revision)&&revision===clean(project.queueRobloxSourceCommit)
      &&/^sha256:[0-9a-f]{64}$/i.test(artifact)&&artifact===clean(project.queueRobloxArtifactIdentity)
      &&project.ownerDevelopmentHold!==true&&project.ownerDevelopmentStopped!==true;
    const surfaces=[...(failure.repairSurfaces||[]),
      ...(failure.qualityFailureDetails||[]).map(row=>row?.repairSurface)].map(value=>clean(value).toUpperCase());
    const kinds=new Set((failure.qualityFailureKinds||[]).map(value=>clean(value).toLowerCase()));
    // Each repair surface stays on the original Roblox game; no generic
    // game-wide lock and no additional external assets or writable roots.
    const bySurface={
      MOBILE_UI:['client/Game.client.luau','shared/RobloxCommonUI.luau'],
      GAME_START:['client/Game.client.luau','server/Game.server.luau'],
      MAP_ROUTEABILITY:['server/Game.server.luau','shared/GameConfig.luau'],
      WORLD_GEOMETRY:['server/Game.server.luau','shared/GameConfig.luau'],
      SAVE_REJOIN:['server/Game.server.luau','shared/GameConfig.luau'],
      ACTION_IMPLEMENTATION:['server/Game.server.luau','client/Game.client.luau'],
      ROBLOX_OBSERVED_INTERACTION:['server/Game.server.luau','client/Game.client.luau'],
      VFX_FEEDBACK:['client/Game.client.luau','shared/RobloxCommonUI.luau'],
      VISUAL_ASSET_LOADING:['client/Game.client.luau','server/Game.server.luau'],
      PERFORMANCE:['server/Game.server.luau','client/Game.client.luau']
    };
    if(exact){
      const observedSurfaces=new Set(surfaces);
      if(kinds.has('adaptive-ui-commercial-quality'))observedSurfaces.add('MOBILE_UI');
      if(kinds.has('adaptive-start-playability'))observedSurfaces.add('GAME_START');
      if(kinds.has('adaptive-map-route-coverage'))observedSurfaces.add('MAP_ROUTEABILITY');
      if(kinds.has('adaptive-save-rejoin-persistence'))observedSurfaces.add('SAVE_REJOIN');
      if(kinds.has('adaptive-performance-budget'))observedSurfaces.add('PERFORMANCE');
      if(kinds.has('visual-asset-load-integrity'))observedSurfaces.add('VISUAL_ASSET_LOADING');
      files=[...new Set([...observedSurfaces].flatMap(surface=>bySurface[surface]||[]))];
    }
  }
  const root=sourceFile(repoRoot,`roblox-games/${project.gameId}`);
  return [...new Set(files.map(posix)
    .filter(file=>/^(?:client|server|shared)\/(?!.*(?:^|\/)\.\.(?:\/|$)).+\.(?:lua|luau)$/.test(file))
    .map(file=>`roblox-games/${project.gameId}/${file}`)
    .filter(file=>{
      try{
        const actual=fs.realpathSync(sourceFile(repoRoot,file));
        const relative=path.relative(fs.realpathSync(root),actual);
        return relative!==''&&!relative.startsWith('..'+path.sep)&&relative!=='..'
          &&!path.isAbsolute(relative)&&fs.statSync(actual).isFile();
      }catch{return false;}
    }))];
}

function attachGameSpecificBuildUpDirective(taskInput,project,repoRoot,queue,designContextOverride=null){
  if(!taskInput||!project?.gameId)return taskInput;
  const verified=designContextOverride||latestVerifiedDesign(repoRoot,project.gameId);
  const minimum=verified?null:latestMinimumDesign(repoRoot,project.gameId);
  const designContext=verified||minimum;
  const requestedFocus=clean(taskInput?.studioQualityEvolution?.focusPillar).toUpperCase();
  const sourceSafeNoDesign=Boolean(
    !designContext
    &&clean(project.engine).toLowerCase()==='web'
    &&['PRESENTATION','USABILITY','STABILITY'].includes(requestedFocus)
  );
  if(!designContext&&!sourceSafeNoDesign){
    return{
      ...taskInput,
      evidence:[...new Set([...(taskInput.evidence||[]),'build-up-directive:DESIGN_PENDING','build-up-directive:auto-design-enrollment-required'])]
    };
  }
  const platformLane=studioQualityLane(project);
  const sourceRoots=[project.projectPath]
    .map(posix).filter((value,index,array)=>value&&array.indexOf(value)===index&&fs.existsSync(sourceFile(repoRoot,value)));
  const sourceObservation=inspectGameSources({repoRoot,sourceRoots});
  const taskHistory=[...(queue?.tasks||[])].filter(item=>
    clean(item?.gameId)===clean(project.gameId)
    &&sameStudioQualityLane(item,project)
    &&item?.buildUpDirective
    &&typeof item.buildUpDirective==='object'
  );
  const successDirectiveStatuses=new Set(['verified','done','completed']);
  const failedDirectiveStatuses=new Set(['failed','error','rejected']);
  const inactiveDirectiveStatuses=new Set([...successDirectiveStatuses,...failedDirectiveStatuses,'cancelled','superseded']);
  const postF9Exact=Boolean(
    platformLane==='roblox'
    &&project?.queueRobloxPostF9ContinuousEvolution===true
    &&project?.queueRobloxFinalReviewPassed===true
    &&clean(project?.queueRobloxF9SourceRevision)
    &&clean(project?.queueRobloxF9SourceRevision)===clean(project?.queueRobloxSourceCommit)
  );
  const latestGeneration=taskHistory.reduce((max,item)=>Math.max(max,Number(item?.buildUpDirective?.generation||0)),0);
  const latestGenerationTask=[...taskHistory].reverse().find(item=>Number(item?.buildUpDirective?.generation||0)===latestGeneration)||null;
  const latestDirectiveId=clean(latestGenerationTask?.buildUpDirective?.directiveId);
  const latestDirectiveTasks=latestDirectiveId
    ?taskHistory.filter(item=>clean(item?.buildUpDirective?.directiveId)===latestDirectiveId)
    :[];
  const activeDirectiveTask=[...latestDirectiveTasks].reverse().find(item=>
    !inactiveDirectiveStatuses.has(clean(item.status).toLowerCase())
    &&!(postF9Exact&&isReleaseWait(item))
  );
  const activeDirectiveMultiplayerState=clean((activeDirectiveTask?.buildUpDirective?.qualityGapMap||[]).find(row=>clean(row?.domain).toUpperCase()==='MULTIPLAYER_AND_SYNC')?.state).toUpperCase();
  const projectPlayMode=clean(project?.playMode).toUpperCase();
  const sharedDesignPolicy=readJson(sourceFile(repoRoot,CANONICAL_POLICY_PATH||'__policy_not_configured__'),{})?.directNativeDualPlatformDevelopment||{};
  const multiplayerPolicy=sharedDesignPolicy.multiplayerImplementation||{};
  const singleOriginalRequired=sharedDesignPolicy.design?.singleOriginalContract?.originalsPerGame===1;
  const projectRequiresMultiplayer=multiplayerPolicy.required===true||Boolean(projectPlayMode&&projectPlayMode!=='SINGLE');
  const activeDirectivePlatformCompatible=platformLane!=='roblox'||clean(activeDirectiveTask?.buildUpDirective?.platform).toUpperCase()==='ROBLOX';
  const activeDirectiveSemanticCompatible=(!projectRequiresMultiplayer||activeDirectiveMultiplayerState!=='NOT_APPLICABLE')
    &&(multiplayerPolicy.required!==true||activeDirectiveTask?.buildUpDirective?.multiplayerImplementation?.policyVersion===multiplayerPolicy.version)
    &&(!singleOriginalRequired||activeDirectiveTask?.buildUpDirective?.designImplementationContext?.platformExpansionPolicy?.mode==='SINGLE_ORIGINAL_PLATFORM_IMPLEMENTATION');
  const productionPolicy=readJson(sourceFile(repoRoot,CANONICAL_POLICY_PATH||'__policy_not_configured__'),{})?.robloxStudioProductionFlowContract||{};
  const productionTarget=platformLane.startsWith('unity')||posix(project.projectPath).startsWith('unity-games/')?'UNITY':platformLane.toUpperCase();
  const productionRequired=productionPolicy.status==='ACTIVE_EXECUTABLE_CONTRACT'&&(productionPolicy.platforms||[]).includes(productionTarget);
  const priorProduction=activeDirectiveTask?.buildUpDirective?.productionPlan||activeDirectiveTask?.buildUpDirective?.robloxProductionPlan;
  const activeProductionCompatible=!productionRequired||(Number(priorProduction?.version)>=2&&priorProduction?.platform===productionTarget);
  const currentApprovedDesignFingerprint=designContext?.record
    ?approvedDesignFingerprintForProject(designContext.record,project,platformLane):null;
  const activeDirectiveMatchesCurrentSource=Boolean(
    activeDirectiveTask?.buildUpDirective
    // A running source task can be reused only when its approved design is still current.
    // An updated design must reach queued native implementation even if source is unchanged.
    &&(!currentApprovedDesignFingerprint
      ||clean(activeDirectiveTask.buildUpDirective.designFingerprint)===currentApprovedDesignFingerprint)
    &&clean(activeDirectiveTask.buildUpDirective.sourceTreeFingerprint)
    &&clean(activeDirectiveTask.buildUpDirective.sourceTreeFingerprint)===clean(sourceObservation.sourceTreeFingerprint)
    &&activeDirectivePlatformCompatible
    &&activeDirectiveSemanticCompatible
    &&activeProductionCompatible
    // Legacy in-flight directives lack the owner-wide five-play contract; don't keep recycling them.
    &&Number(activeDirectiveTask.buildUpDirective.playableImprovementContract?.minimumPerGeneration||0)>=5
  );
  if(activeDirectiveMatchesCurrentSource){
    const directive=applyRobloxQualityRepairDirective({
      ...activeDirectiveTask.buildUpDirective,
      playtestRuntimeFindings:{...activeDirectiveTask.buildUpDirective.playtestRuntimeFindings,
        studioQualityFailure:platformLane==='roblox'?project.queueRobloxQualityBuildUpEvidence||null:null}
    },project,platformLane,repoRoot);
    return{
      ...taskInput,
      goal:clean(taskInput.goal)+'\n\n'+directivePrompt(directive),
      buildUpDirective:directive,
      buildUpDirectiveId:directive.directiveId,
      buildUpGeneration:directive.generation,
      buildUpGoal:directive.thisLoopPrimaryGoal,
      buildUpSourceTree:directive.sourceTreeFingerprint,
      buildUpStatus:'DIRECTIVE_BOUND',
      buildUpPlatformLane:platformLane,
      previousGoal:clean(directive?.previousVersionDelta?.previousGoal)||null,
      lastAchievedGoal:clean(directive?.effectivenessMeasurement?.previousGeneration?.classification).toUpperCase()==='EFFECT_CONFIRMED'?clean(directive?.previousVersionDelta?.previousGoal)||null:null,
      developmentDepth:Number(directive.developmentDepth||1),
      escalationStage:clean(directive.escalationStage)||null,
      buildUpNextAction:clean(directive?.nextActionDecision?.action)||null,
      buildUpNextActionReason:clean(directive?.nextActionDecision?.reason)||null,
      nextEscalationRequired:true,
      evidence:[...new Set([
        ...(taskInput.evidence||[]),
        'game-specific-build-up-directive:v1',
        'game-specific-build-up-directive:v2',
      'game-specific-build-up-directive:v3',
      'experience-build-up-contract:v1',
        'build-up-source-anchor-count:'+String((directive.responsibleSystemsAndFiles?.sourceAnchors||[]).length),
        'build-up-previous-effectiveness:'+clean(directive.effectivenessMeasurement?.previousGeneration?.classification),
        'build-up-next-vibe-action:'+clean(directive.nextActionDecision?.action),
        'build-up-next-vibe-action-reason:'+clean(directive.nextActionDecision?.reason),
        'build-up-directive-reused-active-generation:YES',
        'build-up-directive-generation-fan-in:INCOMPLETE_NO_ESCALATION',
        'build-up-directive-id:'+directive.directiveId,
        'build-up-generation:'+directive.generation,
        'build-up-focus:'+directive.primaryFocus,
        'build-up-source-tree:'+directive.sourceTreeFingerprint,
        'build-up-platform-common-goal:YES',
      'experience-build-up-platform:'+clean(directive.experienceBuildUpContract?.platform||'COMMON'),
      ...(directive.experienceBuildUpContract?.platform==='ROBLOX'?['experience-build-up-roblox-extra-attention:YES']:[]),
      'experience-build-up-owner-disabled-audio-preserved:YES',
      'autonomous-content-expansion-build-up:v1',
      'autonomous-content-expansion-existing-build-up-only:YES',
      'autonomous-content-expansion-platforms:WEB,ROBLOX,UNITY',
      'autonomous-content-expansion-theme:'+clean(directive.autonomousContentExpansion?.selectedTheme),
      'autonomous-content-expansion-anti-clone:YES',
      'autonomous-content-expansion-continuity:YES'
      ])]
    };
  }
  const previous=latestGenerationTask?.buildUpDirective||null;
  const latestStatuses=latestDirectiveTasks.map(item=>clean(item.status).toLowerCase()).filter(Boolean);
  const postF9SettledRuntimeWaiter=Boolean(postF9Exact&&latestDirectiveTasks.some(item=>isReleaseWait(item)));
  const previousDirectiveOutcome=postF9SettledRuntimeWaiter
    ?'verified'
    :latestStatuses.some(status=>failedDirectiveStatuses.has(status))
      ?'failed'
      :latestStatuses.length&&latestStatuses.every(status=>successDirectiveStatuses.has(status))
        ?'verified'
        :latestStatuses.some(status=>status==='cancelled'||status==='superseded')
          ?'cancelled'
          :clean(latestGenerationTask?.status).toLowerCase();
  const qualitySignals=[
    ...(project?.developmentValidation?.blockers||[]),
    clean(project?.developmentValidation?.nextAction),
    clean(project?.queueVibeWebImplementationReason),
    clean(project?.queueRobloxFailureStage),
    clean(project?.queueRobloxFailureSignature),
    ...(project?.queueRoutingBlockers||[])
  ].map(clean).filter(Boolean);
  // 플랫폼별 실측 결과만 보강 효과 판정에 사용한다. 공통 기획은 통과 증거를 공유하지 않는다.
  const platform=buildUpPlatformToken(project,platformLane);
  const evidencePlatform=clean(project?.queueRuntimeEvidencePlatform).toUpperCase();
  const samePlatform=!evidencePlatform||evidencePlatform===platform
    ||(platform==='WEB'&&evidencePlatform==='UNITY_WEB');
  const roblox=platform==='ROBLOX';
  const qualityFailure=roblox&&project?.queueRobloxQualityBuildUpRequired===true;
  const packageAssetFailure=qualityFailure&&project.queueRobloxQualityBuildUpEvidence?.authority==='roblox-package-asset-binding-failure';
  // 패키지 실패의 실제 책임 소스를 기존 바이브 작업 범위에 연결한다.
  // 내부 자산 원본이나 다른 게임 파일은 수리 범위로 확장하지 않는다.
  if(qualityFailure){
    taskInput={...taskInput,responsibleFiles:[...new Set([
      ...(taskInput.responsibleFiles||[]),...robloxQualityRepairFiles(project,repoRoot)
    ])]};
  }
  const sourceOnlyQualityFailure=qualityFailure&&['roblox-package-asset-binding-failure','roblox-f0-gameplay-product-readiness-failure','roblox-source-static-contract-failure'].includes(project.queueRobloxQualityBuildUpEvidence?.authority);
  const runtimeEvidence={
    platform,
    ...(platform==='WEB'?{
      sourceRevision:samePlatform?clean(project?.queueRuntimeSourceRevision):'',
      playtestFinding:samePlatform?clean(project?.queueRuntimePlaytestFinding):'',
      responsibleSource:samePlatform?posix(project?.queueRuntimeResponsibleSource):''}:{}),
    studioQualityFailure:qualityFailure?project.queueRobloxQualityBuildUpEvidence||null:null,
    failureStage:clean((samePlatform?project?.queueRuntimeFailureStage:'')||(roblox?project?.queueRobloxFailureStage:'')),
    failureSignature:clean((samePlatform?project?.queueRuntimeFailureSignature:'')||(roblox?project?.queueRobloxFailureSignature:'')),
    blockers:[
      ...(samePlatform?project?.queueRoutingBlockers||[]:[]),
      ...(qualityFailure?project?.queueRobloxQualityFailureKinds||[]:[])
    ].map(clean).filter(Boolean),
    runtimeObserved:!sourceOnlyQualityFailure&&((samePlatform&&project?.queueRuntimeObserved===true)
      ||(roblox&&project?.queueRobloxRuntimeObserved===true)||qualityFailure),
    runtimePassed:!qualityFailure&&(samePlatform&&project?.queueRuntimeObserved===true
      ?project?.queueRuntimePassed===true:(roblox&&project?.queueRobloxRuntimePassed===true)),
    independentQaPassed:(samePlatform&&project?.queueRuntimeIndependentQaPassed===true)
      ||(roblox&&project?.queueRobloxIndependentQaPassed===true),
    regressionPassed:(samePlatform&&project?.queueRuntimeRegressionPassed===true)
      ||(roblox&&project?.queueRobloxRegressionPassed===true)
  };
  const effectiveDesignRecord=buildUpDesignRecordForProject(
    designContext?.record||{content:{identity:project.name||project.gameId}},project,platformLane);
  const directive=applyRobloxF0PreflightRepairDirective(applyRobloxQualityRepairDirective(buildGameSpecificBuildUpDirective({
    gameId:project.gameId,
    gameName:project.name||project.gameId,
    platform:buildUpPlatformToken(project,platformLane),
    designRecord:effectiveDesignRecord,
    sourceObservation,
    repoRoot,
    sourceRoot:sourceRoots.join('|'),
    previousDirective:previous,
    previousDirectiveOutcome:packageAssetFailure?'repair_required':previousDirectiveOutcome,
    runtimeEvidence,
    qualitySignals,
    responsibleFiles:(taskInput?.responsibleFiles||[]).map(posix).filter(Boolean),
    requestedFocus:sourceSafeNoDesign?requestedFocus:'',
    safeDesignlessMode:sourceSafeNoDesign
  }),project,platformLane,repoRoot),project,platformLane);
  return{
    ...taskInput,
    goal:clean(taskInput.goal)+'\n\n'+directivePrompt(directive),
    buildUpDirective:directive,
    buildUpDirectiveId:directive.directiveId,
    buildUpGeneration:directive.generation,
    buildUpGoal:directive.thisLoopPrimaryGoal,
    buildUpSourceTree:directive.sourceTreeFingerprint,
    buildUpStatus:'DIRECTIVE_BOUND',
    buildUpPlatformLane:studioQualityTaskLane(taskInput),
    previousGoal:clean(directive?.previousVersionDelta?.previousGoal)||null,
    lastAchievedGoal:clean(directive?.effectivenessMeasurement?.previousGeneration?.classification).toUpperCase()==='EFFECT_CONFIRMED'?clean(directive?.previousVersionDelta?.previousGoal)||null:null,
    developmentDepth:Number(directive.developmentDepth||1),
    escalationStage:clean(directive.escalationStage)||null,
    buildUpNextAction:clean(directive?.nextActionDecision?.action)||null,
    buildUpNextActionReason:clean(directive?.nextActionDecision?.reason)||null,
    nextEscalationRequired:true,
    evidence:[...new Set([
      ...(taskInput.evidence||[]),
      'game-specific-build-up-directive:v1',
      'game-specific-build-up-directive:v2',
      'game-specific-build-up-directive:v3',
      'experience-build-up-contract:v1',
      'build-up-source-anchor-count:'+String((directive.responsibleSystemsAndFiles?.sourceAnchors||[]).length),
      'build-up-previous-effectiveness:'+clean(directive.effectivenessMeasurement?.previousGeneration?.classification),
      'build-up-next-vibe-action:'+clean(directive.nextActionDecision?.action),
      'build-up-next-vibe-action-reason:'+clean(directive.nextActionDecision?.reason),
      'build-up-directive-id:'+directive.directiveId,
      'build-up-generation:'+directive.generation,
      'build-up-focus:'+directive.primaryFocus,
      'build-up-source-tree:'+directive.sourceTreeFingerprint,
      'build-up-every-loop-regenerate:YES',
      'build-up-all-domain-coverage:YES',
      'build-up-platform-common-goal:YES',
      ...(platformLane==='roblox'?['build-up-roblox-design-profile-grounded:YES']:[]),
      ...(postF9Exact?[
        'post-f9-continuous-evolution:EXACT_F9_VERIFIED',
        'post-f9-source-revision:'+clean(project.queueRobloxF9SourceRevision),
        'post-f9-new-build-up-generation:REQUIRED'
      ]:[]),
      'experience-build-up-platform:'+clean(directive.experienceBuildUpContract?.platform||'COMMON'),
      ...(directive.experienceBuildUpContract?.platform==='ROBLOX'?['experience-build-up-roblox-extra-attention:YES']:[]),
      'experience-build-up-owner-disabled-audio-preserved:YES',
      sourceSafeNoDesign?'build-up-design-context:SOURCE_SAFE_NO_DESIGN':'build-up-design-context:APPROVED_OR_MINIMUM_DESIGN',
      ...(sourceSafeNoDesign?['build-up-designless-gameplay-expansion:FORBIDDEN']:[]),
      'autonomous-content-expansion-build-up:v1',
      'autonomous-content-expansion-existing-build-up-only:YES',
      'autonomous-content-expansion-platforms:WEB,ROBLOX,UNITY',
      'autonomous-content-expansion-theme:'+clean(directive.autonomousContentExpansion?.selectedTheme),
      'autonomous-content-expansion-anti-clone:YES',
      'autonomous-content-expansion-continuity:YES'
    ])]
  };
}


export function findStudioContinuousImprovementTask(project,repoRoot,queue,forcedFocusPillar=''){
  if(!project?.gameId||!project?.projectPath)return null;
  if(clean(project.engine).toLowerCase()==='unreal'){const policy=centralPresentationPolicy(repoRoot);if(policy?.developmentAccess?.FORTNITE_UEFN==='OWNER_HOLD'||policy?.fortniteUefn?.developmentExecutionAllowed!==true)return null;}
  const sourceRoot=posix(project.projectPath),sourceDir=sourceFile(repoRoot,sourceRoot);
  if(!fs.existsSync(sourceDir)||!fs.statSync(sourceDir).isDirectory())return null;
  const requestedFocus=clean(forcedFocusPillar).toUpperCase();
  const platformLane=studioQualityLane(project);
  const laneToken=platformLane==='web'?'':'-'+platformLane;
  const generationBase=requestedFocus
    ?`${project.gameId}-studio-evolution${laneToken}-${requestedFocus.toLowerCase().replaceAll('_','-')}`
    :`${project.gameId}-studio-evolution${laneToken}`;
  const history=(queue.tasks||[]).filter(item=>
    clean(item.gameId)===clean(project.gameId)
    &&sameStudioQualityLane(item,project)
    &&(item.evidence||[]).map(clean).includes('studio-quality-loop:v1')
    &&(!requestedFocus||clean(item?.studioQualityEvolution?.focusPillar).toUpperCase()===requestedFocus)
  );
  const postF9Exact=Boolean(
    platformLane==='roblox'
    &&project?.queueRobloxPostF9ContinuousEvolution===true
    &&project?.queueRobloxFinalReviewPassed===true
    &&clean(project?.queueRobloxF9SourceRevision)
    &&clean(project?.queueRobloxF9SourceRevision)===clean(project?.queueRobloxSourceCommit)
  );
  const unsettledActive=history.filter(item=>['queued','running'].includes(clean(item.status).toLowerCase())&&!(postF9Exact&&isReleaseWait(item)));
  if(unsettledActive.length)return null;
  const effectiveHistory=postF9Exact
    ?history.map(item=>isReleaseWait(item)?{...item,status:'verified',lastOutcome:'F9_EXACT_RUNTIME_WAITER_SETTLED_FOR_NEXT_GENERATION'}:item)
    :history;
  const id=nextCausalGenerationId({tasks:effectiveHistory},generationBase);
  if(!id)return null;
  const verified=effectiveHistory.filter(item=>clean(item.status).toLowerCase()==='verified');
  const previous=verified.at(-1)||null;
  const previousPhase=clean(previous?.studioQualityEvolution?.phase).toUpperCase();
  const previousIndex=previous?effectiveHistory.findIndex(item=>clean(item.id)===clean(previous.id)):-1;
  const latestFailed=[...effectiveHistory.slice(previousIndex+1)].reverse().find(item=>['failed','blocked'].includes(clean(item.status).toLowerCase()))||null;
  const qualityBuildUpRequired=project?.queueRobloxQualityBuildUpRequired===true;
  const f0RepairRequired=exactRobloxF0PreflightFailure(project);
  const cycle=verified.length+1;
  const phase=qualityBuildUpRequired||f0RepairRequired||latestFailed?'REPAIR':previousPhase==='BUILD_UP'?'OPTIMIZE':'BUILD_UP';

  const knownSignals=[
    ...(project?.developmentValidation?.blockers||[]),
    clean(project?.developmentValidation?.nextAction),
    clean(project?.queueVibeWebImplementationReason),
    ...(project?.queueRobloxQualityFailureKinds||[]),
    clean(project?.queueRobloxFailureStage),
    ...(clean(project?.queueRobloxFailureSignature)==='ROBLOX_RUNTIME_FOUNDATION_AWAITING_REAL_SERVER_BOOT'?[]:[clean(project?.queueRobloxFailureSignature)]),
    ...(project?.queueRoutingBlockers||[]).filter(value=>clean(value)!=='roblox-runtime-foundation-awaiting-real-server-boot')
  ].map(clean).filter(Boolean);
  const signalText=knownSignals.join(' | ').toLowerCase();
  let signalFocus=null;
  if(/visual|graphic|render|animation|vfx|camera|audio|presentation|silhouette|style|lighting|environment/.test(signalText))signalFocus='PRESENTATION';
  else if(/mobile|touch|input|readability|navigation|tutorial|accessib|hud|ui/.test(signalText))signalFocus='USABILITY';
  else if(/progress|reward|unlock|quest|goal|economy|content depth/.test(signalText))signalFocus='PROGRESSION';
  else if(/combat|core.?loop|feedback|interaction|fun|feel|gameplay/.test(signalText))signalFocus='CORE_FUN';
  const studioRotation=['PRESENTATION','CORE_FUN','USABILITY','PRESENTATION','PROGRESSION','STABILITY'];
  let focusPillar=studioRotation[Math.max(0,cycle-1)%studioRotation.length];
  if(phase==='REPAIR')focusPillar=signalFocus||'STABILITY';
  else if(signalFocus==='PRESENTATION')focusPillar='PRESENTATION';
  else if(cycle>1&&signalFocus&&cycle%2===0)focusPillar=signalFocus;
  const hasVerifiedPresentation=verified.some(item=>clean(item?.studioQualityEvolution?.focusPillar).toUpperCase()==='PRESENTATION');
  if(!requestedFocus&&phase!=='REPAIR'&&!hasVerifiedPresentation)focusPillar='PRESENTATION';
  if(requestedFocus)focusPillar=requestedFocus;

  const existingHolisticVerifiedFocuses=new Set((queue.tasks||[]).filter(item=>
    clean(item?.gameId)===clean(project.gameId)
    &&sameStudioQualityLane(item,project)
    &&clean(item?.status).toLowerCase()==='verified'
    &&(item?.evidence||[]).map(clean).includes('existing-holistic-backfill:v1')
  ).map(item=>clean(item?.studioQualityEvolution?.focusPillar).toUpperCase()).filter(value=>EXISTING_HOLISTIC_BACKFILL_PILLARS.includes(value)));
  const existingHolisticMissingFocuses=EXISTING_HOLISTIC_BACKFILL_PILLARS.filter(value=>!existingHolisticVerifiedFocuses.has(value));
  const existingHolisticBaselineVerified=project?.existing===true&&existingHolisticMissingFocuses.length===0;
  const existingHolisticBackfillRequired=project?.existing===true&&existingHolisticMissingFocuses.includes(focusPillar);

  const designContext=latestVerifiedDesign(repoRoot,project.gameId);
  const approvedGameplayTuning=ownerGameplayImprovementScope(repoRoot,project,designContext,focusPillar);
  const gameplayDesignRequired=['CORE_FUN','PROGRESSION'].includes(focusPillar);
  if(gameplayDesignRequired&&!designContext)return null;
  const designContent=designContext?.record?.content&&typeof designContext.record.content==='object'
    ?designContext.record.content
    :(designContext?.record||{});
  const designSource=designContext?posix(path.relative(repoRoot,designContext.file)):null;
  const designCoreLoop=Array.isArray(designContent?.coreLoop)?designContent.coreLoop.map(clean).filter(Boolean).slice(0,8):[];
  const designSystems=Array.isArray(designContent?.signatureSystems)?designContent.signatureSystems
    .map(system=>({
      name:clean(system?.name),
      purpose:clean(system?.purpose),
      playerChoice:clean(system?.playerChoice)
    })).filter(system=>system.name||system.purpose||system.playerChoice).slice(0,8):[];
  const designSummary={
    source:designSource,
    identity:clean(designContent?.identity),
    coreFun:clean(designContent?.coreFun),
    coreLoop:designCoreLoop,
    signatureSystems:designSystems,
    progressionDirection:clean(designContent?.progressionDirection)
  };
  // --- 기존 소스 구조 검색: 새로운 작업 단계를 만들지 않고 기존 스캔을 설계 앞에서 재사용 ---
  const extensions=project.engine==='roblox'?new Set(['.luau','.lua'])
    :project.engine==='unity'?new Set(['.cs','.uxml','.uss'])
    :project.engine==='web'?new Set(['.html','.htm','.js','.mjs','.css'])
    :project.engine==='unreal'?new Set(['.verse','.cpp','.h','.hpp','.ini'])
    :new Set(['.gd','.tscn']);
  const candidates=[],stack=[sourceDir];
  while(stack.length){
    const current=stack.pop();
    let entries=[];
    try{entries=fs.readdirSync(current,{withFileTypes:true});}catch{continue;}
    for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
      if(['node_modules','Library','Temp','Logs','Binaries','Intermediate','Saved','DerivedDataCache','.git','build','dist'].includes(entry.name))continue;
      const full=path.join(current,entry.name);
      if(entry.isSymbolicLink())continue;
      if(entry.isDirectory()){stack.push(full);continue;}
      if(!extensions.has(path.extname(entry.name).toLowerCase()))continue;
      candidates.push(posix(path.relative(repoRoot,full)));
    }
  }
  if(!candidates.length)return null;

  const flowBaseline=designContext?{...designContext.record,content:designContent}:{content:{}};
  const flowArchitecture=designContext?buildGameFlowArchitecture({
    gameId:project.gameId,
    genre:project.genre||project.category||project.gameCategory||'',
    baseline:flowBaseline,
    inventory:[]
  }):null;
  const flowAssetRequirements=flowArchitecture?buildFlowAssetRequirements({
    architecture:flowArchitecture,
    genre:project.genre||project.category||project.gameCategory||'',
    baseline:flowBaseline
  }):[];
  const flowSystemBlueprint=flowArchitecture?.systemBlueprint||null;
  // --- 공용 소스 인덱스: 현재 존재하는 파일의 실제 내용 지문만 증거로 전달 ---
  const sourceLibraryHints=flowSystemBlueprint?.libraryReusePolicy?.knownReusableLibraries||[];
  const availableLibrarySources=sourceLibraryHints.map(hint=>{
    if(!hint.startsWith('assets/'))return null;
    const file=path.resolve(repoRoot,hint),assetRoot=path.resolve(repoRoot,'assets')+path.sep;
    if(!file.startsWith(assetRoot))return null;
    try{
      // 저장소 외부로 연결되는 링크는 내부 자산의 검증 근거로 취급하지 않는다.
      const actualRoot=fs.realpathSync(path.resolve(repoRoot,'assets'))+path.sep;
      if(!fs.realpathSync(file).startsWith(actualRoot)||!fs.statSync(file).isFile())return null;
      const contents=fs.readFileSync(file);
      return{path:hint,bytes:contents.length,sha256:crypto.createHash('sha256').update(contents).digest('hex')};
    }catch{return null;}
  }).filter(Boolean);
  const presentLibraryHints=availableLibrarySources.map(row=>row.path);
  const absentLibraryHints=sourceLibraryHints.filter(hint=>!presentLibraryHints.includes(hint));
  const systemRequirements=flowSystemBlueprint?[
    ...(flowSystemBlueprint.requiredSystems||[]).map(row=>({...row,stage:'REQUIRED'})),
    ...(flowSystemBlueprint.expansionSystems||[]).map(row=>({...row,stage:'EXPANSION'}))
  ]:[];
  const systemBlueprintSummary=flowSystemBlueprint?{
    profile:flowSystemBlueprint.profile,
    target:flowSystemBlueprint.target,
    required:(flowSystemBlueprint.requiredSystems||[]).map(row=>row.id),
    expansion:(flowSystemBlueprint.expansionSystems||[]).map(row=>row.id),
    phasePlan:flowSystemBlueprint.phasePlan||{},
    interconnectionChains:flowSystemBlueprint.interconnectionChains||[],
    reusableLibraries:sourceLibraryHints,
    repositoryPresentLibraries:presentLibraryHints,
    repositoryMissingLibraries:absentLibraryHints,
    awardCaliberPrinciples:flowSystemBlueprint.awardCaliberPrinciples||[]
  }:null;
  const flowAssetInstruction=flowAssetRequirements.length
    ?' FLOW_ASSET_REQUIREMENTS는 플로우 단계의 시각 역할 요구다. 특정 내부 자산 ID를 고정하지 말고 실행 시점 최신 회사 자산 라이브러리에서 호환 자산을 다시 조회한다. USE_AS_IS→LIGHT_THEME_ADAPT→STYLE_ADAPT→RECOMBINE_PARTS→NATIVE_REAUTHOR_BASE 중 가장 작은 적합 변경을 사용하고, 자산 계층은 게임 규칙·밸런스·세이브·진행·네트워크 권한을 소유하지 않는다.'
    :'';

  const relevance=file=>{
    const value=file.toLowerCase();
    let score=0;
    const roblox=clean(project.engine).toLowerCase()==='roblox';
    const robloxGameplayFocus=roblox&&['CORE_FUN','PROGRESSION','STABILITY'].includes(focusPillar);
    if(/game|core|runtime|main|controller|player|client|server/.test(value))score+=10;
    if(focusPillar==='PRESENTATION'&&/visual|render|ui|hud|effect|vfx|camera|audio|anim|style|scene/.test(value))score+=18;
    if(roblox&&focusPillar==='PRESENTATION'&&file.includes('/client/')&&(file.endsWith('.client.luau')||file.endsWith('.lua')))score+=30;
    if(focusPillar==='USABILITY'&&/ui|hud|input|controller|client|menu/.test(value))score+=18;
    if(focusPillar==='PROGRESSION'&&/progress|quest|reward|inventory|economy|save|unlock|goal|wave|content/.test(value))score+=18;
    if(focusPillar==='CORE_FUN'&&/game|combat|enemy|player|world|core|controller|interaction|ability|weapon/.test(value))score+=18;
    if(focusPillar==='STABILITY'&&/game|core|runtime|server|save|network|state/.test(value))score+=18;
    if(robloxGameplayFocus&&/(?:^|\/)server\//.test(value))score+=40;
    if(robloxGameplayFocus&&/(?:^|\/)shared\//.test(value))score+=24;
    return score;
  };
  // 집중 작업은 게임의 실제 책임 범위를 개수로 자르지 않는다.
  const rankedResponsibleFiles=candidates.sort((a,b)=>relevance(b)-relevance(a)||a.localeCompare(b));
  const responsibleFiles=requestedFocus?rankedResponsibleFiles:rankedResponsibleFiles.slice(0,6);
  const responsibleFileFingerprints=responsibleFiles.map(file=>{
    try{
      const sourcePath=path.join(repoRoot,file);
      if(!fs.lstatSync(sourcePath).isFile())return{path:file,readStatus:'UNAVAILABLE_NOT_VERIFIED'};
      const contents=fs.readFileSync(sourcePath);
      return{path:file,bytes:contents.length,sha256:crypto.createHash('sha256').update(contents).digest('hex')};
    }catch{return{path:file,readStatus:'UNAVAILABLE_NOT_VERIFIED'};}
  });
  const baselineId=clean(previous?.id)||`source:${sourceRoot}`;
  const explicitGap=f0RepairRequired
    ?'F0_SOURCE_INTEGRITY: ROBLOX_F0_SOURCE_PREFLIGHT_FAILED; source-revision:'+clean(project.queueRobloxSourceCommit)
    :knownSignals[0]||(existingHolisticBackfillRequired?`EXISTING_GAME_HOLISTIC_BACKFILL:${focusPillar}`:`${focusPillar}에서 현재 소스가 가진 가장 큰 실제 품질/완성도 빈틈`);
  const iterationExpectation=resolveBuildUpIterationExpectation({repoRoot,cycle,phase,focusPillar});
  const expectationInstruction=buildUpIterationExpectationPrompt(iterationExpectation);
  const phaseInstruction=phase==='BUILD_UP'
    ?`설계 문장에 적힌 항목 수를 구현 상한으로 취급하지 않는다. 승인된 게임 의미 안에서 기존 시스템을 실제 플레이 기준으로 더 완성한다. 서로 연결된 구현을 최소 ${iterationExpectation.minimumConnectedImprovements}개 이상 필요한 만큼 한 패키지에서 완성하고, 의미상 차별화 축 ${iterationExpectation.minimumMeaningfulDistinctAxes}개와 교차 시스템 연결 ${iterationExpectation.minimumCrossSystemConnections}개 이상을 만족하며 기능 연결·피드백·연출·예외 처리를 체감 가능하게 개선한다.`
    :phase==='REPAIR'
      ?'최근 실패/차단 근거를 먼저 재현하고 원인 책임 시스템을 직접 수리한다. 같은 증상을 다른 wrapper나 임시 override로 덮지 말고 원인을 제거한 뒤 동일 시나리오를 다시 검증한다. 수리 범위 안에서 작은 품질 개선도 함께 남긴다.'
      :'새 기능을 억지로 늘리지 말고 현재 구현의 병목을 최적화한다. 중복/불필요한 처리, 모바일 입력 지연, 렌더/업데이트 비용, 상태 불일치, UI 가독성, 코드 책임 혼선을 기존 구조 안에서 직접 줄이고 실제 플레이 품질을 한 단계 올린다.';
  const gameplayTuningInstruction=approvedGameplayTuning
    ?' [OWNER_APPROVED_CONTINUOUS_GAMEPLAY_IMPROVEMENT_20261030] 이 게임의 체력·공격력·피해·보상/드롭·경제·난이도 밸런스·전투 기능·몬스터/보스/NPC 전술 AI까지 오너가 반복 개선을 명시 승인했다. 이 게임의 현재 원래 책임 소스·검증 설계·실제 플레이/텔레메트리의 문제에 근거해 필요한 게임플레이 기능 또는 수치만 개선하고, 전후 생존율/전투 시간/획득률/진행 가능성/전략 차이를 비교한다. 저장 키·스키마·과거 진행·엔진/서버 피해 및 보상 판정 권한·보안·모바일 입력은 보호한다. 새 프리패브나 그래픽 계층에 게임 판정 권한을 넣지 않는다. 실제 F0~F9/독립 플레이·보안·배포 검증은 반드시 유지한다. 추가 유료 AI·러너 사용 금지.'
    :'';
  const visualInstruction=focusPillar==='PRESENTATION'
    ?' 그래픽은 마커/상수/파티클 존재만으로 완료하지 않는다. 캐릭터·적 실루엣, 환경 깊이와 랜드마크, 애니메이션 상태, 공격/피격/사망 반응, VFX, 조명, UI 계층, 카메라/오디오 타이밍 중 현재 약한 부분을 실제 렌더 소스에서 여러 요소 함께 개선하고 전후 차이가 눈에 보여야 한다.'
    :'';
  const designInstruction=focusPillar==='CORE_FUN'
    ?` 승인 설계의 coreFun/coreLoop/signatureSystems를 실제 입력→판단→상태 변화→피드백→다음 선택으로 구현·심화한다. [APPROVED_TACTICAL_AI_DEEPENING] 이 게임 기존 몬스터·보스/NPC의 적 인식, 추격·회피, 거리·위치 선택, 집단 협동, 공격 타이밍, 전투 상태 반응에서 실제 플레이 근거로 약한 부분을 찾아 기존 AI 책임 함수에서 직접 개선한다. 적이 없는 게임에는 적용하지 않는다. 엔진의 체력·공격력·쿨다운·드롭·보상·밸런스 수치 및 서버 판정·저장은 바꾸지 않는다. A/B 전투 시나리오, 동일 소스 회귀검사, 배포 후 실제 플레이 증거를 확보한다. APPROVED_DESIGN=${JSON.stringify(designSummary)}`
    :focusPillar==='PROGRESSION'
      ?` 승인 설계의 progressionDirection/coreLoop/signatureSystems를 실제 목표·보상·해금·웨이브·퀘스트·인벤토리·경제·콘텐츠 깊이 중 해당 게임에 존재하는 책임 시스템으로 구현·심화한다. APPROVED_DESIGN=${JSON.stringify(designSummary)}`
      :(designContext?` 승인 설계 맥락을 모든 작업 축에서 실제 구현 기준으로 보존한다. APPROVED_DESIGN=${JSON.stringify(designSummary)}`:'');
  const flowQualityInstruction=flowArchitecture
    ?` FLOW_QUALITY_CONTRACT=${JSON.stringify(flowArchitecture.qualityGrowthContract||{})}; FLOW_SYSTEM_BLUEPRINT=${JSON.stringify(systemBlueprintSummary||{})}; FLOW_ASSET_REQUIREMENTS=${JSON.stringify(flowAssetRequirements)}. 시스템은 컨셉에 맞는 묶음으로만 사용하고 서로 인과적으로 연결한다. 기존 inventory/crafting/quest/economy/skill/targeting/AI 등 호환 라이브러리가 있으면 먼저 재사용하고, 플랫폼이 다르면 소스 복사가 아니라 같은 의미를 현재 네이티브 책임 구조에 재구현한다. 생존은 채집→제작→하우징/장비→탐험/위험, RPG는 NPC/동료→퀘스트→전투/아이템→관계/지역 변화처럼 핵심 판타지와 연결한다. 메뉴만 존재하거나 시스템이 서로 단절되면 완성도로 인정하지 않는다.${flowAssetInstruction}`
    :'';
  const existingBackfillInstruction=existingHolisticBackfillRequired
    ?' 기존 게임 품질 백필 세대다. 현재 구현을 새 게임처럼 초기화하지 말고 기존 기능·세이브·진행·권한·핵심 규칙을 보존한다. 현재 BUILD_UP의 전체 PASS/GAP/NOT_APPLICABLE 도메인을 다시 판정하고, 이 focus에 속한 실제 GAP를 기존 책임 소스에서 직접 닫는다. 기존 게임이라는 이유로 맵·게임플레이·인벤토리·UI·편의성·세션 흐름·중후반 깊이·성능 결함을 grandfather 처리하지 않는다.'
    :'';
  const goal=`[STUDIO_QUALITY_EVOLUTION] cycle=${cycle}; phase=${phase}; focus=${focusPillar}; baseline=${baselineId}
${existingBackfillInstruction}${phaseInstruction}${visualInstruction}${designInstruction}${gameplayTuningInstruction}${flowQualityInstruction}${flowArchitecture?` CURRENT_GAME_SOURCE_INVENTORY=${JSON.stringify({count:candidates.length,paths:candidates.slice(0,24),responsibleSourceFingerprints:responsibleFileFingerprints})}; LIBRARY_PATH_CHECK=${JSON.stringify({found:presentLibraryHints,missing:absentLibraryHints,sourceFingerprints:availableLibrarySources})}. 실제 소스 위치와 존재하는 라이브러리를 먼저 대조하고, 동일 이름이어도 버전·내용·저장 계약을 확인하기 전에는 덮어쓰거나 신규 중복 시스템을 생성하지 않는다.`:''}${platformLane==='unity-web'?' Unity Web 백필은 같은 Unity 프로젝트를 사용하더라도 WebGL 브라우저에서 Pointer/Touch 입력, HUD/메뉴 흐름, 로딩/저장복구, 프레임·메모리 예산, 핵심 루프 실제 진행을 독립 검증한다. Unity Native PASS나 Roblox PASS로 대체하지 않는다.':''}
${expectationInstruction}
현재 근거=${explicitGap}
설계는 게임 의미/제약의 기준선이지 구현 분량의 상한이 아니다. Vibe가 기존 책임 시스템을 읽고 현재 게임에 필요한 완성도·연결·폴리시·오류 복구·최적화를 설계 문장보다 더 깊게 구현할 수 있다. 단 새 핵심 규칙, 밸런스 수치, 경제/진행 의미, 세이브 스키마, 네트워크 권한은 승인 없이 바꾸지 않는다.
작업 뒤에는 이전 verified baseline과 비교해 최소 하나의 실제 품질 gap이 닫혔거나 체감 가능한 품질 축이 좋아졌다는 근거를 남긴다. 그대로면 evolution 완료가 아니다. 다음 사이클은 다시 BUILD_UP→REPAIR(오류가 있을 때)→OPTIMIZE→COMPARE→BUILD_UP로 이어진다.`;

  const designEvidence=designContext?[
    `studio-quality-design-source:${designSource}`,
    `studio-quality-design-grounded:${focusPillar}`
  ]:[];
  const out=task(id,project,goal,responsibleFiles,project.ownerFocusedCaretaker?'critical':'high','medium',[
    'studio-quality-loop:v1',
    ...(postF9Exact?[
      'post-f9-continuous-evolution:EXACT_F9_VERIFIED',
      'post-f9-source-revision:'+clean(project.queueRobloxF9SourceRevision),
      'post-f9-runtime-waiter-settlement:ALLOWED_FOR_NEXT_GENERATION'
    ]:[]),
    'studio-quality-platform-lane:'+platformLane,
    `studio-quality-cycle:${cycle}`,
    `studio-quality-phase:${phase}`,
    `studio-quality-focus:${focusPillar}`,
    `studio-quality-baseline:${baselineId}`,
    'studio-quality-design-is-not-implementation-ceiling',
    'studio-quality-real-source-delta-required',
    'studio-quality-next-cycle-required:YES',
    ...(approvedGameplayTuning?['owner-continuous-gameplay-improvement:'+GAMEPLAY_OWNER_IMPROVEMENT_DIRECTIVE,'owner-continuous-gameplay-design:'+designSource,'owner-continuous-gameplay-regression-required']:[]),
    'studio-quality-expectation-level:'+String(iterationExpectation.expectationLevel),
    'studio-quality-expectation-tier:'+iterationExpectation.tier,
    'studio-quality-detail-depth:'+String(iterationExpectation.detailDepthLevel),
    'studio-quality-min-connected-improvements:'+String(iterationExpectation.minimumConnectedImprovements),
    'studio-quality-min-playable-improvements:'+String(iterationExpectation.minimumPlayableImprovements),
    'studio-quality-five-play-evidence:EXACT_CANDIDATE_UNVERIFIED_UNTIL_RUNTIME',
    'studio-quality-min-distinct-axes:'+String(iterationExpectation.minimumMeaningfulDistinctAxes),
    'studio-quality-min-cross-system-connections:'+String(iterationExpectation.minimumCrossSystemConnections),
    'studio-quality-min-active-detail-dimensions:'+String(iterationExpectation.minimumActiveDetailDimensions),
    'studio-quality-active-detail-dimensions:'+iterationExpectation.activeDetailDimensions.join(','),
    'studio-quality-min-player-facing-proofs:'+String(iterationExpectation.minimumPlayerFacingProofs),
    'studio-quality-min-connected-content-bundles:'+String(iterationExpectation.minimumConnectedContentBundles),
    'studio-quality-source-composition-depth:'+String(iterationExpectation.sourceCompositionDepthLevel),
    'studio-quality-min-active-source-composition-dimensions:'+String(iterationExpectation.minimumActiveSourceCompositionDimensions),
    'studio-quality-active-source-composition-dimensions:'+iterationExpectation.activeSourceCompositionDimensions.join(','),
    'studio-quality-source-composition-depth:UNBOUNDED',
    'studio-quality-asset-library-version:'+String(iterationExpectation.assetLibraryVersion),
    'studio-quality-asset-library-family-count:'+String(iterationExpectation.assetLibraryFamilyCount),
    'studio-quality-asset-source-parity:'+(iterationExpectation.assetLibrarySourceParityRequired?'REQUIRED':'NOT_OBSERVED'),
    'studio-quality-asset-only-source-growth:ZERO',
    'studio-quality-qualitative-detail-depth:UNBOUNDED',
    'studio-quality-queue-amplification:FORBIDDEN',
    'studio-quality-studio-required:NO',
    'studio-quality-internal-audit-without-studio:ALLOWED',
    ...(existingHolisticBackfillRequired?[
      'existing-holistic-backfill:v1',
      'existing-holistic-backfill-focus:'+focusPillar,
      'existing-holistic-backfill-verified-focus-count:'+String(existingHolisticVerifiedFocuses.size),
      'existing-holistic-backfill-missing-focuses:'+existingHolisticMissingFocuses.join(','),
      'existing-game-source-preserve:YES',
      'holistic-domain-tristate-required:YES',
      'existing-game-grandfather-exemption:NO'
    ]:[]),
    ...(existingHolisticBaselineVerified?['EXISTING_GAME_HOLISTIC_BASELINE_VERIFIED']:[]),
    'work-package-scope:implementation-completeness',
    'work-package-scope:quality-delta',
    'work-package-scope:optimization',
    ...designEvidence,
    ...(systemRequirements.length?[
      'flow-system-blueprint:v1',
      'flow-system-profile:'+clean(flowSystemBlueprint?.profile),
      'flow-system-required-count:'+String(flowSystemBlueprint?.requiredSystems?.length||0),
      'flow-system-expansion-count:'+String(flowSystemBlueprint?.expansionSystems?.length||0),
      'flow-system-interconnection-count:'+String(flowSystemBlueprint?.interconnectionChains?.length||0),
      'flow-system-existing-library-first:YES',
      'flow-system-shadow-authority:FORBIDDEN',
      'flow-system-disconnected-checklist:FORBIDDEN'
    ]:[]),
    ...(flowAssetRequirements.length?[
      'flow-asset-requirements:v1',
      'flow-asset-requirement-count:'+String(flowAssetRequirements.length),
      'flow-asset-resolution:LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME',
      'flow-asset-id-pinning:FORBIDDEN',
      'flow-asset-gameplay-authority:NO'
    ]:[]),
    ...(focusPillar==='PRESENTATION'?['work-package-scope:visual-runtime-delta']:[]),
    ...(gameplayDesignRequired?['work-package-scope:design-grounded-gameplay-evolution']:[])
  ]);
  out.assetRequirements=flowAssetRequirements;
  out.systemRequirements=systemRequirements;
  out.systemInterconnectionChains=flowSystemBlueprint?.interconnectionChains||[];
  out.flowArchitecture=flowArchitecture;
  out.workUnits=7;
  out.maxRetries=null;
  out.retryPolicy='UNLIMITED_CAUSAL_REPAIR';
  if(focusPillar==='PRESENTATION'){
    out.assetProductionLane=true;
    out.estimatedRisk='high';
    out.speculativeEligible=true;
    out.evidence=[...new Set([...(out.evidence||[]),
      'presentation-quality-pipeline:v1',
      'presentation-pass:ASSET_ADAPTATION',
      'presentation-runtime-qa-required',
      'graphics-pass-real-asset-binding-runtime-required',
      'graphics-evolution-before-after-comparison-required',
      'presentation-marker-only-pass:forbidden',
      'presentation-placeholder-primitives:forbidden'
    ])];
  }
  out.studioQualityEvolution={
    version:4,cycle,phase,focusPillar,baselineId,platformLane,
    laneIndependentVerificationRequired:true,
    siblingPlatformPassCannotSubstitute:true,
    baselineSource:previous?.id?'VERIFIED_QUEUE_TASK':'CURRENT_SOURCE',
    explicitGap,
    designSource,
    designGrounded:gameplayDesignRequired,
    designVerified:gameplayDesignRequired,
    designContextAvailable:Boolean(designContext),
    strictDesignScore:designContext?.strictScore??null,
    approvedDesignElements:gameplayDesignRequired?designSummary:null,
    designIsImplementationCeiling:false,
    expectationPolicySource:AUTONOMOUS_CONTENT_EXPANSION_POLICY_PATH,
    qualityExpectation:iterationExpectation,
    visualIteration:iterationExpectation.visualIteration,
    requiredConnectedImprovements:{min:iterationExpectation.minimumConnectedImprovements,max:null},
    requiredPlayableImprovements:{
      min:iterationExpectation.minimumPlayableImprovements,
      scope:'ALL_ACTIVE_APPROVED_GAMES',
      evidence:'DISTINCT_GAME_ACTION_STATE_FEEDBACK_AND_SAME_BUILD_PLATFORM_PROOF',
      sourceOnlyPassForbidden:true,
      f0ToF9SequenceUnchanged:true
    },
    requiredMeaningfulDistinctAxes:{min:iterationExpectation.minimumMeaningfulDistinctAxes,max:null},
    requiredCrossSystemConnections:{min:iterationExpectation.minimumCrossSystemConnections,max:null},
    requiredActiveDetailDimensions:{min:iterationExpectation.minimumActiveDetailDimensions,dimensions:[...iterationExpectation.activeDetailDimensions]},
    requiredPlayerFacingProofs:{min:iterationExpectation.minimumPlayerFacingProofs,max:null},
    requiredConnectedContentBundles:{min:iterationExpectation.minimumConnectedContentBundles,max:null},
    sourceCompositionContractVersion:1,
    sourceCompositionDepthLevel:iterationExpectation.sourceCompositionDepthLevel,
    requiredActiveSourceCompositionDimensions:{min:iterationExpectation.minimumActiveSourceCompositionDimensions,dimensions:[...iterationExpectation.activeSourceCompositionDimensions]},
    assetLibrarySourceParity:{
      required:iterationExpectation.assetLibrarySourceParityRequired,
      libraryPath:iterationExpectation.assetLibraryPath,
      libraryVersion:iterationExpectation.assetLibraryVersion,
      assetCount:iterationExpectation.assetLibraryAssetCount,
      familyCount:iterationExpectation.assetLibraryFamilyCount,
      families:[...iterationExpectation.assetLibraryFamilies],
      applicabilityRule:iterationExpectation.sourceCompositionApplicabilityRule,
      assetOnlySwapCountsAsEvolution:iterationExpectation.assetOnlySwapCountsAsEvolution,
      actualGameplayOrPresentationBindingRequired:true
    },
    flowArchitectureVersion:Number(flowArchitecture?.version||0),
    flowQualityTarget:clean(flowArchitecture?.qualityGrowthContract?.target)||null,
    flowSystemBlueprintVersion:Number(flowSystemBlueprint?.version||0),
    flowSystemProfile:clean(flowSystemBlueprint?.profile)||null,
    flowRequiredSystemCount:Number(flowSystemBlueprint?.requiredSystems?.length||0),
    flowExpansionSystemCount:Number(flowSystemBlueprint?.expansionSystems?.length||0),
    flowSystemInterconnectionCount:Number(flowSystemBlueprint?.interconnectionChains?.length||0),
    flowSystemExistingLibraryFirst:flowSystemBlueprint?.libraryReusePolicy?.existingCompatibleLibraryFirst===true,
    flowSystemShadowAuthorityForbidden:flowSystemBlueprint?.libraryReusePolicy?.wrapperOrShadowSystemForbidden===true,
    flowAssetRequirementsVersion:flowAssetRequirements.length?1:0,
    flowAssetRequirementCount:flowAssetRequirements.length,
    flowAssetResolutionMode:flowAssetRequirements.length?'LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME':null,
    flowAssetSpecificIdPinned:false,
    flowAssetGameplayAuthority:false,
    existingHolisticBackfillRequired,
    existingHolisticBackfillVersion:project?.existing===true?1:null,
    existingHolisticBackfillFocus:existingHolisticBackfillRequired?focusPillar:null,
    existingHolisticBackfillVerifiedFocuses:[...existingHolisticVerifiedFocuses],
    existingHolisticBackfillMissingFocuses:existingHolisticMissingFocuses,
    existingHolisticBaselineVerified,
    existingGameGrandfatherExemption:false,
    holisticDomainStatesRequired:['PASS','GAP','NOT_APPLICABLE'],
    realSourceDeltaRequired:true,
    gameplaySourceDeltaRequired:gameplayDesignRequired,
    visibleRenderDeltaRequired:focusPillar==='PRESENTATION',
    protectedRegressionForbidden:true,
    nextCycleRequired:true
  };
  const presentationBound=focusPillar==='PRESENTATION'
    ?applyAdaptiveGraphicsReplacementContract(out,project,'ASSET_ADAPTATION',repoRoot)
    :out;
  return attachGameSpecificBuildUpDirective(applyWorldLobbyFirst(presentationBound,project,repoRoot),project,repoRoot,queue,designContext);
}
function bindSharedBuildUpDirective(taskInput,directive){
  if(!taskInput||!directive?.directiveId)return taskInput;
  const rawGoal=String(taskInput.goal||'');
  const marker='\n\n[GAME_SPECIFIC_BUILD_UP_DIRECTIVE]';
  const at=rawGoal.indexOf(marker);
  const baseGoal=(at>=0?rawGoal.slice(0,at):rawGoal).trimEnd();
  const presentationFocus=clean(directive.primaryFocus).toUpperCase()==='PRESENTATION';
  return{
    ...taskInput,
    assetProductionLane:presentationFocus?true:taskInput.assetProductionLane,
    goal:baseGoal+'\n\n'+directivePrompt(directive),
    buildUpDirective:directive,
    buildUpDirectiveId:directive.directiveId,
    buildUpGeneration:directive.generation,
    buildUpGoal:directive.thisLoopPrimaryGoal,
    buildUpSourceTree:directive.sourceTreeFingerprint,
    buildUpStatus:'DIRECTIVE_BOUND',
    buildUpPlatformLane:studioQualityTaskLane(taskInput),
    previousGoal:clean(directive?.previousVersionDelta?.previousGoal)||null,
    lastAchievedGoal:clean(directive?.effectivenessMeasurement?.previousGeneration?.classification).toUpperCase()==='EFFECT_CONFIRMED'?clean(directive?.previousVersionDelta?.previousGoal)||null:null,
    developmentDepth:Number(directive.developmentDepth||1),
    escalationStage:clean(directive.escalationStage)||null,
    buildUpNextAction:clean(directive?.nextActionDecision?.action)||null,
    buildUpNextActionReason:clean(directive?.nextActionDecision?.reason)||null,
    nextEscalationRequired:true,
    evidence:[...new Set([
      ...(taskInput.evidence||[]),
      'game-specific-build-up-directive:v2',
      'game-specific-build-up-directive:v3',
      'experience-build-up-contract:v1',
      'build-up-shared-generation-exact-object:YES',
      'build-up-source-anchor-count:'+String((directive.responsibleSystemsAndFiles?.sourceAnchors||[]).length),
      'build-up-previous-effectiveness:'+clean(directive.effectivenessMeasurement?.previousGeneration?.classification),
      'build-up-next-vibe-action:'+clean(directive.nextActionDecision?.action),
      'build-up-next-vibe-action-reason:'+clean(directive.nextActionDecision?.reason),
      'build-up-directive-id:'+directive.directiveId,
      'build-up-generation:'+directive.generation,
      'build-up-focus:'+directive.primaryFocus,
      'build-up-source-tree:'+directive.sourceTreeFingerprint,
      'build-up-platform-common-goal:YES',
      ...(presentationFocus?[
        'asset-production-parallel:v1',
        'atomic-neuron-stream:presentation',
        'atomic-neuron-micro-fanin:per-task',
        'graphics-atomic-candidate-isolation-required'
      ]:[]),
      'experience-build-up-platform:'+clean(directive.experienceBuildUpContract?.platform||'COMMON'),
      ...(directive.experienceBuildUpContract?.platform==='ROBLOX'?['experience-build-up-roblox-extra-attention:YES']:[]),
      'experience-build-up-owner-disabled-audio-preserved:YES',
      'autonomous-content-expansion-build-up:v1',
      'autonomous-content-expansion-existing-build-up-only:YES',
      'autonomous-content-expansion-platforms:WEB,ROBLOX,UNITY',
      'autonomous-content-expansion-theme:'+clean(directive.autonomousContentExpansion?.selectedTheme),
      'autonomous-content-expansion-anti-clone:YES',
      'autonomous-content-expansion-continuity:YES'
    ])]
  };
}

function hasCurrentAutonomousContentExpansionDirective(directive={},productionPolicy={}){
  const expansion=directive?.autonomousContentExpansion;
  const ledger=expansion?.themeCoverageLedger;
  const platform=clean(directive?.platform).toUpperCase();
  const target=platform.startsWith('UNITY')||clean(directive?.sourceRoot).split('|').some(root=>posix(root).startsWith('unity-games/'))?'UNITY':platform;
  const productionRequired=productionPolicy.status==='ACTIVE_EXECUTABLE_CONTRACT'&&(productionPolicy.platforms||[]).includes(target);
  const plan=directive?.productionPlan||directive?.robloxProductionPlan;
  return Boolean(
    clean(directive?.directiveId)
    &&(!productionRequired||(Number(plan?.version)>=2&&plan?.platform===target&&plan?.gameId===directive?.gameId))
    &&Number(expansion?.version||0)>=2
    &&clean(expansion?.executionBoundary).toUpperCase()==='EXISTING_BUILD_UP_ONLY'
    &&expansion?.autonomousDecisionOwner==='VIBE'
    &&Number(ledger?.version||0)>=1
    &&Array.isArray(ledger?.requiredThemes)
    &&ledger.requiredThemes.length>=7
  );
}

export function synchronizeQueuedBuildUpDirectives(queue,projects,repoRoot){
  const centralPolicy=readJson(sourceFile(repoRoot,CANONICAL_POLICY_PATH||'__policy_not_configured__'),{});
  const productionPolicy=centralPolicy?.robloxStudioProductionFlowContract||{};
  const projectByScope=new Map();
  for(const project of projects||[]){
    const gameId=clean(project?.gameId);
    if(!gameId)continue;
    projectByScope.set(gameId+'|'+studioQualityLane(project),project);
  }
  // Approved designs may evolve independently of the source tree. Cache each
  // currently verified same-game design once per planning cycle, so queued
  // implementation cannot keep an obsolete design directive indefinitely.
  const verifiedDesignByGame=new Map(),approvedDesignFingerprintByScope=new Map();
  for(const project of projects||[]){
    const gameId=clean(project?.gameId);
    if(!gameId)continue;
    if(!verifiedDesignByGame.has(gameId))verifiedDesignByGame.set(gameId,latestVerifiedDesign(repoRoot,gameId)||null);
    const approved=verifiedDesignByGame.get(gameId);
    if(approved?.record){
      approvedDesignFingerprintByScope.set(gameId+'|'+studioQualityLane(project),
        approvedDesignFingerprintForProject(approved.record,project));
    }
  }
  const supportedTarget=item=>{
    const target=clean(item?.target).toLowerCase();
    return target==='web'||target==='roblox'||target==='unity'||target.startsWith('unity-')||target==='fortnite-uefn'||target==='uefn'||target==='unreal'||target.startsWith('fortnite');
  };
  const terminalStatuses=new Set(['verified','done','completed','failed','error','rejected','cancelled','superseded']);
  const tasks=[...(queue?.tasks||[])];
  const sourceFingerprintByScope=new Map();
  for(const [scope,project] of projectByScope.entries()){
    const sourceRoots=[project.projectPath]
      .map(posix).filter((value,index,array)=>value&&array.indexOf(value)===index&&fs.existsSync(sourceFile(repoRoot,value)));
    sourceFingerprintByScope.set(scope,clean(inspectGameSources({repoRoot,sourceRoots}).sourceTreeFingerprint));
  }
  const canonicalByScope=new Map();
  for(const row of tasks){
    const gameId=clean(row?.gameId),directive=row?.buildUpDirective,lane=studioQualityTaskLane(row),scope=gameId+'|'+lane;
    if(!gameId||!clean(directive?.directiveId)||clean(row?.status).toLowerCase()!=='running'||!hasCurrentAutonomousContentExpansionDirective(directive,productionPolicy))continue;
    const approvedFingerprint=approvedDesignFingerprintByScope.get(scope)||'';
    if(approvedFingerprint&&clean(directive.designFingerprint)!==approvedFingerprint)continue;
    const currentSourceFingerprint=sourceFingerprintByScope.get(scope)||'';
    if(currentSourceFingerprint&&clean(directive.sourceTreeFingerprint)!==currentSourceFingerprint)continue;
    const current=canonicalByScope.get(scope);
    if(!current||Number(directive?.generation||0)>Number(current?.generation||0))canonicalByScope.set(scope,directive);
  }
  let changed=0,mutated=0,attached=0,rebound=0,designPending=0,checked=0;
  const preReserveStatuses=new Set(['queued','failed','blocked']);
  for(let index=0;index<tasks.length;index+=1){
    const item=tasks[index];
    if(!preReserveStatuses.has(clean(item?.status).toLowerCase())||!isDevelopmentImplementation(item)||!supportedTarget(item))continue;
    const gameId=clean(item?.gameId),lane=studioQualityTaskLane(item),scope=gameId+'|'+lane,project=projectByScope.get(scope);
    if(!gameId||!project)continue;
    checked+=1;
    const history=tasks.filter((row,rowIndex)=>rowIndex!==index&&clean(row?.gameId)===gameId&&studioQualityTaskLane(row)===lane&&clean(row?.buildUpDirective?.directiveId));
    const byGeneration=(a,b)=>Number(b?.buildUpDirective?.generation||0)-Number(a?.buildUpDirective?.generation||0);
    const currentSourceFingerprint=sourceFingerprintByScope.get(scope)||'';
    const approvedFingerprint=approvedDesignFingerprintByScope.get(scope)||'';
    const mappedCanonical=canonicalByScope.get(scope)||null;
    const activeCanonical=mappedCanonical
      ?{buildUpDirective:mappedCanonical,status:'queued'}
      :history.filter(row=>!terminalStatuses.has(clean(row?.status).toLowerCase())
        &&hasCurrentAutonomousContentExpansionDirective(row?.buildUpDirective,productionPolicy)
        &&(!approvedFingerprint||clean(row?.buildUpDirective?.designFingerprint)===approvedFingerprint)
        &&(!currentSourceFingerprint||clean(row?.buildUpDirective?.sourceTreeFingerprint)===currentSourceFingerprint)
      ).sort(byGeneration)[0]||null;
    const latestHistorical=history.slice().sort(byGeneration)[0]||null;
    const currentId=clean(item?.buildUpDirective?.directiveId||item?.buildUpDirectiveId);
    const currentGeneration=Number(item?.buildUpDirective?.generation||item?.buildUpGeneration||0);
    const currentDirectiveDesignStale=Boolean(currentId&&approvedFingerprint
      &&clean(item?.buildUpDirective?.designFingerprint)!==approvedFingerprint);
    const currentDirectiveSourceStale=Boolean(
      currentId&&currentSourceFingerprint
      &&clean(item?.buildUpDirective?.sourceTreeFingerprint)!==currentSourceFingerprint
    );
    const currentDirectiveNeedsContractMigration=Boolean(currentId&&!hasCurrentAutonomousContentExpansionDirective(item?.buildUpDirective,productionPolicy));
    const latestHistoricalGeneration=Number(latestHistorical?.buildUpDirective?.generation||0);
    let candidate=item,freshness='CURRENT_NO_NEWER_ACTIVE_GENERATION';
    if(activeCanonical?.buildUpDirective&&clean(activeCanonical.buildUpDirective.directiveId)!==currentId){
      candidate=bindSharedBuildUpDirective(item,activeCanonical.buildUpDirective);
      canonicalByScope.set(scope,activeCanonical.buildUpDirective);
      if(!currentId){
        candidate={...candidate,evidence:[...new Set([...(candidate.evidence||[]),'build-up-directive-backfill:queued-existing-work'])]};
      }
      rebound+=1;changed+=1;
      freshness=currentDirectiveNeedsContractMigration?'RECONCILED_LEGACY_DIRECTIVE_TO_ACTIVE_AUTONOMOUS_GENERATION':'RECONCILED_TO_ACTIVE_GENERATION';
    }else if(currentDirectiveSourceStale||currentDirectiveDesignStale){
      const verifiedDesign=verifiedDesignByGame.get(gameId)||null;
      if(!verifiedDesign){
        designPending+=1;
        freshness='STALE_SOURCE_DESIGN_PENDING';
        candidate={...item,buildUpStatus:'DESIGN_PENDING',evidence:[...new Set([
          ...(item.evidence||[]),'build-up-directive:DESIGN_PENDING',
          ...(currentDirectiveSourceStale?['build-up-directive:STALE_SOURCE_TREE']:[]),
          ...(currentDirectiveDesignStale?['build-up-directive:STALE_APPROVED_DESIGN']:[])
        ])]};
      }else{
        const queueWithoutCurrent={...queue,tasks:tasks.filter((_,rowIndex)=>rowIndex!==index)};
        const refreshed=attachGameSpecificBuildUpDirective(item,project,repoRoot,queueWithoutCurrent,verifiedDesign);
        if(clean(refreshed?.buildUpDirective?.directiveId)){
          const newerTerminalGeneration=latestHistoricalGeneration>currentGeneration;
          candidate=bindSharedBuildUpDirective(item,refreshed.buildUpDirective);
          canonicalByScope.set(scope,refreshed.buildUpDirective);
          candidate={...candidate,evidence:[...new Set([
            ...(candidate.evidence||[]),...(refreshed.evidence||[]),
            ...(currentDirectiveSourceStale?['build-up-directive-source-refresh:CURRENT_SOURCE_TREE']:[]),
            ...(currentDirectiveDesignStale?['build-up-directive-design-refresh:CURRENT_APPROVED_REVISION']:[]),
            ...(newerTerminalGeneration?['build-up-directive-stale-refresh:queued-existing-work']:[])
          ])]};
          rebound+=1;changed+=1;
          freshness=currentDirectiveDesignStale?'REGENERATED_AFTER_APPROVED_DESIGN_REVISION'
            :newerTerminalGeneration?'REGENERATED_AFTER_NEWER_TERMINAL_GENERATION':'REGENERATED_AFTER_SOURCE_TREE_CHANGE';
        }else{
          designPending+=1;
          freshness='STALE_SOURCE_REGENERATION_FAILED';
        }
      }
    }else if(currentDirectiveNeedsContractMigration){
      const verifiedDesign=latestVerifiedDesign(repoRoot,gameId);
      if(!verifiedDesign){
        designPending+=1;
        freshness='LEGACY_AUTONOMOUS_EXPANSION_MIGRATION_DESIGN_PENDING';
        candidate={...item,evidence:[...new Set([...(item.evidence||[]),'build-up-directive-contract-migration:DESIGN_PENDING'])]};
      }else{
        const legacyGeneration=Math.max(1,currentGeneration||1);
        const syntheticPreviousGeneration=Math.max(0,legacyGeneration-1);
        const migrationHistory=tasks.filter((row,rowIndex)=>{
          if(rowIndex===index)return false;
          const sameScope=clean(row?.gameId)===gameId&&studioQualityTaskLane(row)===lane;
          if(!sameScope)return true;
          return !clean(row?.buildUpDirective?.directiveId)||hasCurrentAutonomousContentExpansionDirective(row?.buildUpDirective,productionPolicy);
        });
        const syntheticPrevious={
          ...item,
          id:item.id+'-legacy-contract-baseline',
          status:'superseded',
          blocker:'superseded-by:AUTONOMOUS_CONTENT_EXPANSION_CONTRACT_BACKFILL',
          buildUpDirective:{...item.buildUpDirective,generation:syntheticPreviousGeneration},
          buildUpGeneration:syntheticPreviousGeneration
        };
        const refreshed=attachGameSpecificBuildUpDirective(
          item,project,repoRoot,{...queue,tasks:[...migrationHistory,syntheticPrevious]},verifiedDesign
        );
        if(clean(refreshed?.buildUpDirective?.directiveId)){
          candidate=bindSharedBuildUpDirective(item,refreshed.buildUpDirective);
          candidate={...candidate,evidence:[...new Set([
            ...(candidate.evidence||[]),...(refreshed.evidence||[]),
            'build-up-directive-contract-migration:AUTONOMOUS_CONTENT_EXPANSION_V2',
            'build-up-directive-contract-migration-generation:PRESERVED'
          ])]};
          canonicalByScope.set(scope,refreshed.buildUpDirective);
          rebound+=1;changed+=1;
          freshness='MIGRATED_LEGACY_DIRECTIVE_TO_AUTONOMOUS_CONTENT_EXPANSION_SAME_GENERATION';
        }else{
          designPending+=1;
          freshness='LEGACY_AUTONOMOUS_EXPANSION_MIGRATION_FAILED';
        }
      }
    }else if(!currentId){
      const verifiedDesign=latestVerifiedDesign(repoRoot,gameId);
      const safeWebFocus=clean(item?.studioQualityEvolution?.focusPillar).toUpperCase();
      const sourceSafeNoDesign=Boolean(
        !verifiedDesign
        &&clean(project.engine).toLowerCase()==='web'
        &&['PRESENTATION','USABILITY','STABILITY'].includes(safeWebFocus)
      );
      if(!verifiedDesign&&!sourceSafeNoDesign){
        designPending+=1;
        freshness='DESIGN_PENDING';
        candidate={...item,buildUpStatus:'DESIGN_PENDING',evidence:[...new Set([...(item.evidence||[]),'build-up-directive:DESIGN_PENDING','build-up-directive:auto-design-enrollment-required'])]};
      }else{
        candidate=attachGameSpecificBuildUpDirective(item,project,repoRoot,{...queue,tasks},verifiedDesign);
        if(clean(candidate?.buildUpDirective?.directiveId)){
          attached+=1;changed+=1;
          canonicalByScope.set(scope,candidate.buildUpDirective);
          freshness=sourceSafeNoDesign?'CURRENT_SOURCE_SAFE_NO_DESIGN':'CURRENT_OR_RECONCILED';
          candidate={...candidate,evidence:[...new Set([...(candidate.evidence||[]),'build-up-directive-backfill:queued-existing-work'])]};
        }else{
          designPending+=1;
          freshness='DESIGN_PENDING';
        }
      }
    }else if(!activeCanonical?.buildUpDirective&&latestHistoricalGeneration>currentGeneration){
      const verifiedDesign=latestVerifiedDesign(repoRoot,gameId);
      if(!verifiedDesign){
        designPending+=1;
        freshness='STALE_DESIGN_PENDING';
        candidate={...item,buildUpStatus:'DESIGN_PENDING',evidence:[...new Set([...(item.evidence||[]),'build-up-directive:DESIGN_PENDING','build-up-directive:auto-design-enrollment-required'])]};
      }else{
        const queueWithoutCurrent={...queue,tasks:tasks.filter((_,rowIndex)=>rowIndex!==index)};
        const refreshed=attachGameSpecificBuildUpDirective(item,project,repoRoot,queueWithoutCurrent,verifiedDesign);
        if(clean(refreshed?.buildUpDirective?.directiveId)){
          candidate=bindSharedBuildUpDirective(item,refreshed.buildUpDirective);
          canonicalByScope.set(scope,refreshed.buildUpDirective);
          candidate={...candidate,evidence:[...new Set([...(candidate.evidence||[]),...(refreshed.evidence||[]),'build-up-directive-stale-refresh:queued-existing-work'])]};
          rebound+=1;changed+=1;
          freshness='REGENERATED_AFTER_NEWER_TERMINAL_GENERATION';
        }
      }
    }else if(activeCanonical?.buildUpDirective){
      canonicalByScope.set(scope,activeCanonical.buildUpDirective);
      freshness='CURRENT_ACTIVE_GENERATION';
    }else if(currentId&&item?.buildUpDirective){
      canonicalByScope.set(scope,item.buildUpDirective);
      freshness='CURRENT_NO_NEWER_GENERATION';
    }
    // 최신 소스·빌드의 실측 실패를 대기 작업에도 갱신하고 이전 소스 증거는 제거한다.
    if(candidate?.buildUpDirective&&lane==='roblox'){
      const studioQualityFailure=project.queueRobloxQualityBuildUpEvidence||null;
      const repairRequired=project.queueRobloxQualityBuildUpRequired===true;
      const staleDecision=repairRequired&&(candidate.buildUpDirective.nextActionDecision?.action!=='CAUSAL_REPAIR'
        ||candidate.buildUpDirective.effectivenessMeasurement?.previousGeneration?.classification!=='REGRESSION');
      const staleSourceObservation=repairRequired&&['roblox-package-asset-binding-failure','roblox-f0-gameplay-product-readiness-failure','roblox-source-static-contract-failure'].includes(studioQualityFailure?.authority)
        &&candidate.buildUpDirective.playtestRuntimeFindings?.runtimeObserved!==false;
      if(staleDecision||staleSourceObservation||JSON.stringify(candidate.buildUpDirective.playtestRuntimeFindings?.studioQualityFailure??null)!==JSON.stringify(studioQualityFailure)){
        candidate=bindSharedBuildUpDirective(candidate,applyRobloxQualityRepairDirective({
          ...candidate.buildUpDirective,
          playtestRuntimeFindings:{...candidate.buildUpDirective.playtestRuntimeFindings,studioQualityFailure}
        },project,lane,repoRoot));
        changed+=1;
      }
      // 예약 전 작업도 새 작업과 같은 실제 수리 범위를 받는다.
      // 실행 중 작업은 위 preReserveStatuses 검사에서 제외되어 잠금을 확장하지 않는다.
      const repairFiles=robloxQualityRepairFiles(project,repoRoot);
      if(repairFiles.length){
        const responsibleFiles=[...new Set([...(candidate.responsibleFiles||[]),...repairFiles])];
        const directiveFiles=[...new Set([...(candidate.buildUpDirective.responsibleSystemsAndFiles?.files||[]),...repairFiles])];
        if(JSON.stringify(responsibleFiles)!==JSON.stringify(candidate.responsibleFiles||[])
          ||JSON.stringify(directiveFiles)!==JSON.stringify(candidate.buildUpDirective.responsibleSystemsAndFiles?.files||[])){
          candidate=bindSharedBuildUpDirective({...candidate,responsibleFiles},{
            ...candidate.buildUpDirective,
            responsibleSystemsAndFiles:{...candidate.buildUpDirective.responsibleSystemsAndFiles,files:directiveFiles}
          });
          changed+=1;
        }
      }
    }
    // Route the canonical F0 source failure through an already-owned GAME_PRIMARY
    // task, including legacy tasks whose sharded record has no buildUpDirective.
    // An ASSET_DEVELOPMENT task cannot independently execute the source repair.
    const f0Marker='roblox-f0-preflight-causal-repair:EXACT_GAME_STAGE';
    const hadF0=(candidate.evidence||[]).includes(f0Marker);
    const f0SourceRoot='roblox-games/'+gameId;
    const f0OwnedSource=clean(candidate.sourceRoot)===f0SourceRoot
      &&(candidate.responsibleFiles||[]).some(raw=>{
        const file=posix(raw);
        if(!file.startsWith(f0SourceRoot+'/'))return false;
        const parts=file.slice(f0SourceRoot.length+1).split('/');
        if(parts.length<2||!['client','server','shared'].includes(parts[0])
          ||parts.some(part=>!part||part==='.'||part==='..')
          ||!(/\.(?:lua|luau)$/i.test(file)))return false;
        try{
          const root=fs.realpathSync(sourceFile(repoRoot,f0SourceRoot));
          const actual=fs.realpathSync(sourceFile(repoRoot,file));
          const relative=path.relative(root,actual);
          return relative!==''&&!relative.startsWith('..'+path.sep)
            &&relative!=='..'&&!path.isAbsolute(relative)&&fs.statSync(actual).isFile();
        }catch{return false;}
      });
    const eligibleF0=exactRobloxF0PreflightFailure(project)&&f0OwnedSource
      &&candidate.requiresOwnerDecision!==true
      &&candidate.protectedChange!==true
      &&candidate.paidResourceRequired!==true;
    // Do not create duplicate game tasks or modify a running reservation.
    if(lane==='roblox'&&(candidate?.buildUpDirective||eligibleF0||hadF0)){
      const currentF0=exactRobloxF0PreflightFailure(project);
      const repairStart='[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR]';
      const repairEnd='[/ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR]';
      const stripF0=goal=>clean(goal).replace(/\[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]\n[\s\S]*?\n\[\/ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR\]\n?/g,'').trim();
      const originalGoal=clean(candidate.goal),restoredGoal=stripF0(originalGoal);
      if(currentF0&&eligibleF0&&!project.queueRobloxQualityBuildUpRequired){
        if(candidate.buildUpDirective){
          const updated=applyRobloxF0PreflightRepairDirective(candidate.buildUpDirective,project,lane);
          if(JSON.stringify(updated)!==JSON.stringify(candidate.buildUpDirective)){
            candidate=bindSharedBuildUpDirective(candidate,updated);
            changed+=1;
          }
        }
        const f0Goal=[repairStart,
          '게임: '+gameId+' / F0_SOURCE_INTEGRITY / ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
          '실패한 소스 버전: '+clean(project.queueRobloxSourceCommit),
          '현재 승인된 이 게임의 원래 책임 파일에서 소스 사전검사 실패 원인을 조사하고 수정한다.',
          '게임 원본 소스가 변경되었으면 구형 오류를 재사용하지 말고 최신 F0을 다시 검증한다.',
          '기존 F0→F1→F9 순서, 저장·밸런스·보안·출시 QA를 유지하고 성공 증거를 조작하지 않는다.',
          repairEnd].join('\n');
        const baseGoal=stripF0(candidate.goal);
        const expectedGoal=f0Goal+'\n'+baseGoal;
        if(clean(candidate.goal)!==expectedGoal){
          candidate={...candidate,goal:expectedGoal};changed+=1;
        }
        const evidence=[...new Set([...(candidate.evidence||[]),
          'roblox-f0-preflight-causal-repair:EXACT_GAME_STAGE',
          'roblox-f0-preflight-failure-stage:F0_SOURCE_INTEGRITY',
          'roblox-f0-preflight-failure-signature:ROBLOX_F0_SOURCE_PREFLIGHT_FAILED',
          'roblox-f0-preflight-source-revision:'+clean(project.queueRobloxSourceCommit)])];
        const priority=['owner-immediate','critical'].includes(clean(candidate.priority).toLowerCase())
          ?candidate.priority:'high';
        if(priority!==candidate.priority||evidence.length!==(candidate.evidence||[]).length){
          candidate={...candidate,priority,evidence};changed+=1;
        }
        if(candidate.assetProductionLane===true
          ||(candidate.evidence||[]).includes('asset-production-parallel:v1')){
          candidate={...candidate,
            assetProductionLane:false,
            executionLane:'GAME_PRIMARY',
            evidence:[...new Set([...(candidate.evidence||[]).filter(value=>
              value!=='asset-production-parallel:v1'),
              'roblox-f0-preflight-original-asset-lane:YES'])]};
          changed+=1;
        }
      }else if(hadF0||originalGoal!==restoredGoal){
        // The current source no longer carries this exact F0 failure.
        // Remove the stale diagnosis without converting it into a QA pass.
        candidate={...candidate,goal:restoredGoal};
        changed+=1;
        if((candidate.evidence||[]).includes('roblox-f0-preflight-original-asset-lane:YES')){
          candidate={...candidate,assetProductionLane:true,executionLane:'ASSET_DEVELOPMENT',
            evidence:[...new Set([...(candidate.evidence||[]).filter(value=>
              value!=='roblox-f0-preflight-original-asset-lane:YES'), 'asset-production-parallel:v1'])]};
          changed+=1;
        }
        if(!project.queueRobloxQualityBuildUpRequired
          &&candidate.buildUpDirective?.playtestRuntimeFindings?.f0SourcePreflightFailure){
          const old=candidate.buildUpDirective;
          candidate=bindSharedBuildUpDirective(candidate,{
            ...old,nextActionDecision:{
              action:'REQUEST_REQUIRED_RUNTIME_OBSERVATION',
              reason:'previous F0 source failure is no longer the active canonical game-stage observation'
            },
            playtestRuntimeFindings:{...old.playtestRuntimeFindings,f0SourcePreflightFailure:null}
          });
          changed+=1;
        }
      }
    }
    const candidateEvidence=(candidate?.evidence||[]).map(clean);
    const webPresentationBuildUpCarrier=lane==='web'
      &&clean(candidate?.buildUpDirective?.primaryFocus).toUpperCase()==='PRESENTATION'
      &&candidateEvidence.some(value=>
        value==='existing-web-assessment-required'
        ||value==='existing-web-continuation'
        ||value==='full-web-game-rebuild'
        ||value==='web-stage:WEB_BASE_IMPLEMENTATION'
      );
    const webPresentationContractIncomplete=webPresentationBuildUpCarrier&&(
      candidate?.assetProductionLane!==true
      ||!candidateEvidence.includes('asset-production-parallel:v1')
      ||!candidate?.graphicsReplacementContract
      ||clean(candidate?.presentationPass).toUpperCase()!=='ASSET_ADAPTATION'
      ||!candidateEvidence.includes('presentation-pass:ASSET_ADAPTATION')
    );
    if(webPresentationContractIncomplete){
      const graphicsBound=applyAdaptiveGraphicsReplacementContract(candidate,project,'ASSET_ADAPTATION',repoRoot);
      candidate={
        ...graphicsBound,
        assetProductionLane:true,
        evidence:[...new Set([
          ...(graphicsBound.evidence||[]),
          'asset-production-parallel:v1',
          'atomic-neuron-stream:presentation',
          'atomic-neuron-micro-fanin:per-task',
          'graphics-atomic-candidate-isolation-required'
        ])]
      };
      changed+=1;
      freshness=freshness==='CURRENT_NO_NEWER_GENERATION'
        ?'CURRENT_PRESENTATION_CONTRACT_REPAIRED'
        :freshness;
    }

    // 기존 대기 작업도 별도 단계 없이 최신 UI 매칭 증거를 받는다.
    if(candidate?.graphicsReplacementContract&&candidate?.assetProductionLane===true
      &&['web','roblox','unity'].includes(clean(project.engine).toLowerCase())){
      const refreshed=applyAdaptiveGraphicsReplacementContract(candidate,project,candidate.presentationPass||'ASSET_ADAPTATION',repoRoot);
      if(refreshed.goal!==candidate.goal
        ||JSON.stringify(refreshed.graphicsReplacementContract?.menuDiversity?.existingGameInterfaceSync)
        !==JSON.stringify(candidate.graphicsReplacementContract?.menuDiversity?.existingGameInterfaceSync)){
        candidate=refreshed;changed+=1;
      }
    }
    if(lane==='roblox'&&!clean(candidate.goal).includes('[DESIGN_IMPLEMENTATION_FLOW]')){
      candidate={...candidate,goal:clean(candidate.goal)+DESIGN_IMPLEMENTATION_GOAL};
    }
    if(lane==='roblox'&&project.ownerFocusedCaretaker===true&&project.focusCompletionContract?.enabled===true){
      candidate={...candidate,priority:'critical',focusedCaretaker:true,caretakerStickyOwnership:true,
        packageLongWorkProtected:true,packageRole:'implementation-owner',focusCompletionContract:project.focusCompletionContract,
        goal:clean(candidate.goal).includes('[FOCUSED_BUILD_COMPLETION]')?candidate.goal:clean(candidate.goal)+FOCUSED_BUILD_COMPLETION_GOAL};
    }
    // [게임별 병목 자율수리] 이미 대기 중인 동일 게임의 원본 개발 작업만 사용한다.
    // 원인이 미확정이면 진단·재현 계약만 제공한다. 신경 게이트의 검증된 원인 재예약과
    // 혼동하지 않고, 소스 버전·게임 트리·오너 보류가 불확실하면 아무것도 승격하지 않는다.
    const activeBottleneckStart='[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS]';
    const activeBottleneckEnd='[/GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS]';
    const platform=clean(project.engine).toUpperCase();
    const root=posix(project.projectPath);
    const revision=clean(project.queueRuntimeSourceRevision);
    const tree=clean(project.queueRuntimeSourceTreeSha);
    const failureStage=clean(project.queueRuntimeFailureStage).slice(0,100);
    const failureSignature=clean(project.queueRuntimeFailureSignature).replace(/[\r\n]+/g,' ').slice(0,320);
    const existingEvidence=(candidate.evidence||[]).map(clean);
    const declaredRevisions=[...new Set([
      candidate.sourceRevision,candidate.sourceCommit,candidate.sourceSha,candidate.buildSourceRevision,
      ...existingEvidence.map(row=>row.match(/^(?:source-revision|runtime-source-revision|source-commit|build-source-revision):([0-9a-f]{40})$/i)?.[1]||'')
    ].map(clean).filter(row=>/^[0-9a-f]{40}$/i.test(row)))];
    const sameSource=project.queueRuntimeObserved===true
      &&/^[0-9a-f]{40}$/i.test(revision)
      &&(declaredRevisions.length>0
        ?declaredRevisions.every(row=>row===revision)
        :/^[0-9a-f]{40}$/i.test(tree)&&currentSourceTreeSha({repoRoot,sourcePath:root})===tree);
    const ownerHeld=project.ownerDevelopmentHold===true||project.ownerDevelopmentStopped===true
      ||clean(centralPolicy?.developmentAccess?.[platform])==='OWNER_HOLD';
    const workOwned=clean(candidate.executionLane)==='GAME_PRIMARY'
      &&candidate.assetProductionLane!==true
      &&candidate.requiresOwnerDecision!==true&&candidate.protectedChange!==true
      &&candidate.paidResourceRequired!==true
      &&candidate.ownerDevelopmentHold!==true&&candidate.ownerDevelopmentStopped!==true
      &&root===platform.toLowerCase()+'-games/'+gameId
      &&posix(candidate.sourceRoot)===root
      &&clean(candidate.target).toUpperCase()===platform
      &&(candidate.responsibleFiles||[]).length>0
      &&(candidate.responsibleFiles||[]).every(file=>posix(file).startsWith(root+'/')
        &&!posix(file).split('/').some(part=>part==='.'||part==='..'))
      &&!clean(candidate.goal).includes('[VERIFIED_GAME_RUNTIME_BOTTLENECK]')
      &&!clean(candidate.goal).includes('[ROBLOX_F0_PREFLIGHT_CAUSAL_REPAIR]');
    // Preserve diagnosis for temporarily blocked source workers too. This is
    // evidence-only routing: no cooldown, blocker, retry count or lease is cleared.
    const originalTaskStatus=clean(item.status).toLowerCase();
    const sourceWorkerHeld=['OFFLINE_RECIPE_UNAVAILABLE','SOURCE_MODEL_UNAVAILABLE','EXTERNAL_AI_QUOTA_COOLDOWN'].includes(clean(item.blocker));
    const diagnosedTaskEligible=originalTaskStatus==='queued'
      ||(originalTaskStatus==='blocked'&&sourceWorkerHeld);
    const currentFailure=diagnosedTaskEligible&&!ownerHeld&&workOwned
      &&project.queueRuntimeObserved===true&&project.queueRuntimePassed===false
      &&clean(project.queueRuntimeEvidencePlatform).toUpperCase()===platform
      &&/^[0-9a-f]{40}$/i.test(revision)&&sameSource
      &&failureStage&&failureSignature
      &&/(?:RUNTIME|PLAYTEST|INDEPENDENT_QA|REGRESSION|(?:^|_)F[0-9](?:_|$))/.test(failureStage)
      &&project.queueRuntimeRootCauseVerified!==true;
    if(currentFailure){
      const baseGoal=clean(candidate.goal).replace(/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]\n[\s\S]*?\n\[\/GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]\n?/g,'').trim();
      const evidencePrefix='game-bottleneck-current:';
      const diagnosis=[
        activeBottleneckStart,
        '게임: '+gameId+' / 플랫폼: '+platform,
        '관측 실패 단계: '+failureStage,
        '관측 실패 식별자: '+failureSignature,
        '검증할 소스 버전: '+revision,
        tree?'검증할 게임 트리: '+tree:'',
        '근본 원인: 미검증. 기존 담당 함수와 원본 소스에서 같은 실패를 먼저 재현·관측한다.',
        originalTaskStatus==='blocked'
          ?'현재 소스 생성 기능이 차단되어 있다. 기존 오프라인 레시피/모델 복구 조건이 충족되기 전에는 이 작업을 재예약하거나 PASS로 취급하지 않는다.':'',
        '입력·충돌·렌더 프레임·진행·저장·서버 권한 중 증거로 확인된 책임만 직접 수정한다.',
        '원래 개발 작업과 저장·밸런스·기존 게임 기능을 보존하고 새 큐·워크플로·우회패치를 만들지 않는다.',
        '같은 소스의 실제 런타임·모바일·독립 QA·회귀와 실패 단계 재검증 전에는 PASS 또는 출시에 승격하지 않는다.',
        activeBottleneckEnd,
        baseGoal
      ].filter(Boolean).join('\n');
      const priority=originalTaskStatus==='blocked'
        ?candidate.priority
        :['owner-immediate','critical'].includes(clean(candidate.priority).toLowerCase())
          ?candidate.priority:'high';
      const evidence=[...new Set([...existingEvidence.filter(row=>!row.startsWith(evidencePrefix)),
        evidencePrefix+[gameId,platform,failureStage,revision].join('|')])];
      if(candidate.goal!==diagnosis||candidate.priority!==priority
        ||JSON.stringify(candidate.evidence||[])!==JSON.stringify(evidence)){
        candidate={...candidate,goal:diagnosis,priority,evidence};
        changed+=1;
      }
    }else if(['queued','blocked'].includes(clean(item.status).toLowerCase())
      &&project.queueRuntimeObserved===true&&project.queueRuntimePassed===true
      &&sameSource&&workOwned&&!ownerHeld
      &&clean(project.queueRuntimeEvidencePlatform).toUpperCase()===platform
      &&clean(candidate.goal).includes(activeBottleneckStart)){
      // 같은 게임·소스의 새 성공 관측은 낡은 진단 목표만 걷어낸다.
      // 성공한 실제 플랫폼 게이트 판정과 릴리스 상태는 여기서 변경하지 않는다.
      const goal=clean(candidate.goal).replace(/\[GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]\n[\s\S]*?\n\[\/GAME_SPECIFIC_BOTTLENECK_DIAGNOSIS\]\n?/g,'').trim();
      const evidence=existingEvidence.filter(row=>!row.startsWith('game-bottleneck-current:'));
      candidate={...candidate,goal,evidence};
      changed+=1;
    }
    const checkedCandidate={
      ...candidate,
      evidence:[...new Set([
        ...(candidate.evidence||[]),
        'build-up-pre-reserve-binding:CHECKED',
        'build-up-directive-freshness:'+freshness
      ])]
    };
    if(JSON.stringify(checkedCandidate)!==JSON.stringify(item)){
      tasks[index]=checkedCandidate;
      mutated+=1;
    }
  }
  return{
    changed,mutated,attached,rebound,designPending,checked,
    queue:mutated?createVibeContinuousQueue({tasks,maxConcurrentTasks:queue.maxConcurrentTasks}):queue
  };
}
function studioBuildUpTask(taskInput={}){
  return Boolean(taskInput?.buildUpDirective?.directiveId)
    &&(taskInput.evidence||[]).map(clean).includes('studio-quality-loop:v1');
}

export function applyBuildUpNextActionController(tasks=[]){
  const rows=(tasks||[]).filter(Boolean);
  if(!rows.length)return rows;
  const canonical=rows.find(row=>studioBuildUpTask(row)&&clean(row?.buildUpDirective?.nextActionDecision?.action))?.buildUpDirective||null;
  if(!canonical)return rows;
  const action=clean(canonical?.nextActionDecision?.action).toUpperCase();
  const reason=clean(canonical?.nextActionDecision?.reason);
  const primary=clean(canonical?.primaryFocus).toUpperCase();
  const waitActions=new Set([
    'REQUEST_REQUIRED_RUNTIME_OBSERVATION',
    'MAINTAIN_VERIFIED_BASELINE_WHILE_WAITING_FOR_REQUIRED_EXTERNAL_EVIDENCE'
  ]);
  if(waitActions.has(action)){
    return rows.filter(row=>!studioBuildUpTask(row));
  }
  return rows.map(row=>{
    if(!studioBuildUpTask(row))return row;
    const focus=clean(row?.studioQualityEvolution?.focusPillar).toUpperCase();
    const primaryTask=Boolean(primary&&focus===primary);
    const next={...row,
      buildUpNextAction:action||null,
      buildUpNextActionReason:reason||null,
      evidence:[...new Set([
        ...(row.evidence||[]),
        'build-up-next-action-controller:APPLIED',
        'build-up-next-vibe-action:'+action,
        'build-up-next-vibe-action-reason:'+reason
      ])]
    };
    if(action==='CAUSAL_REPAIR'){
      next.priority=primaryTask?'critical':next.priority;
      next.maxRetries=null;
      next.retryPolicy='UNLIMITED_CAUSAL_REPAIR';
      next.goal='[BUILD_UP_NEXT_ACTION=CAUSAL_REPAIR] '+reason+'\n'+clean(next.goal);
      if(next.studioQualityEvolution)next.studioQualityEvolution={...next.studioQualityEvolution,phase:'REPAIR',nextActionControlled:true};
    }else if(action==='OPTIMIZE_VERIFIED_BOTTLENECK'){
      next.priority=primaryTask?'critical':next.priority;
      next.goal='[BUILD_UP_NEXT_ACTION=OPTIMIZE_VERIFIED_BOTTLENECK] '+reason+'\n'+clean(next.goal);
      if(next.studioQualityEvolution)next.studioQualityEvolution={...next.studioQualityEvolution,phase:'OPTIMIZE',nextActionControlled:true};
    }else if(next.studioQualityEvolution){
      next.studioQualityEvolution={...next.studioQualityEvolution,nextActionControlled:true};
    }
    return next;
  });
}

export function findStudioContinuousImprovementTasks(project,repoRoot,queue){
  // A same-game owner patch belongs to BUILD_UP, not a detached lifecycle.
  // Do not plan the next generation while this patch is still changing source.
  const sourceRoot=posix(project?.projectPath);
  const roblox=clean(project?.engine).toLowerCase()==='roblox';
  const patchHistory=roblox?(queue?.tasks||[]).filter(row=>
    clean(row.gameId)===clean(project?.gameId)
    &&clean(row.target).toLowerCase()==='roblox'
    &&posix(row.sourceRoot)===sourceRoot
    &&(row.evidence||[]).some(value=>clean(value).startsWith('owner-request-instance:'))):[];
  if(patchHistory.some(row=>['queued','running','blocked'].includes(clean(row.status).toLowerCase())))
    return [];
  const carried=[...patchHistory].reverse().find(row=>clean(row.status).toLowerCase()==='verified')||null;
  const tasks=['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY']
    .map(focus=>findStudioContinuousImprovementTask(project,repoRoot,queue,focus))
    .filter(Boolean);
  const canonical=tasks.find(row=>row?.buildUpDirective?.directiveId)?.buildUpDirective||null;
  if(!canonical)return tasks;
  const bound=tasks.map(row=>{
    const current=bindSharedBuildUpDirective(row,canonical);
    if(!carried)return current;
    const marker='build-up-owner-onepatch-carried:'+carried.id;
    const existing=(current.evidence||[]).map(clean);
    if(existing.includes(marker))return current;
    const ownerRequest=clean(carried.goal).match(/(?:^|\n)요청:\s*([^\n]+)/)?.[1]||'';
    return {...current,
      goal:clean(current.goal)+'\n[PREVIOUS_VERIFIED_OWNER_ONEPATCH]\n'+
        '같은 게임의 기존 한방패치 결과를 소스에서 확인하고 다음 빌드업에 이어 적용한다. '+
        '이전 요청: '+ownerRequest.slice(0,320)+
        '\n기존 저장/게임플레이/검증 증거를 유지하며 새 소스 변경은 독립 검증한다.',
      evidence:[...new Set([...existing,marker,'build-up-owner-onepatch-verified-history:source-recheck-required',
        'build-up-owner-onepatch-parent-directive:'+clean(carried.buildUpDirectiveId),
        'build-up-owner-onepatch-parent-generation:'+Number(carried.buildUpGeneration||0)])]
    };
  });
  const primary=clean(canonical.primaryFocus).toUpperCase();
  const stableOrder=['CORE_FUN','PROGRESSION','PRESENTATION','USABILITY','STABILITY'];
  const ordered=bound.sort((a,b)=>{
    const af=clean(a?.studioQualityEvolution?.focusPillar).toUpperCase();
    const bf=clean(b?.studioQualityEvolution?.focusPillar).toUpperCase();
    const ap=af===primary?0:1,bp=bf===primary?0:1;
    if(ap!==bp)return ap-bp;
    return stableOrder.indexOf(af)-stableOrder.indexOf(bf);
  });
  return applyBuildUpNextActionController(ordered);
}

export function findSafeTasks(project,repoRoot,queue,assetRegistryCache=null){
  const focus=centralPresentationPolicy(repoRoot)?.assetProductionParallelContract?.parallelism?.internalAssetFocus;
  // [바이브-내부 라이브러리] 단일 planning cycle 내 원장 파싱/실사용 소스 스캔을 게임별 1회로 묶는다.
  // 원본/바인딩 캐시는 외부에서 넘긴 이번 기획 호출의 Map에만 보관한다. 다음 기획 호출은 항상 다시 읽는다.
  let boundAssetRegistry=null;
  const sourceBoundRegistry=()=>{
    if(boundAssetRegistry)return boundAssetRegistry;
    const gameId=clean(project.gameId),engine=clean(project.engine).toLowerCase();
    const cacheKey=['BOUND',path.resolve(repoRoot),gameId,engine,posix(project.projectPath),clean(project.releaseState).toLowerCase()].join('|');
    const cached=assetRegistryCache?.get(cacheKey);
    if(cached){boundAssetRegistry=cached;return cached;}
    const rawKey='RAW|'+path.resolve(repoRoot,'company-asset-library.json');
    let raw=assetRegistryCache?.get(rawKey);
    if(!raw){
      raw=readJson(path.join(repoRoot,'company-asset-library.json'),{assets:[]});
      assetRegistryCache?.set(rawKey,raw);
    }
    boundAssetRegistry=synchronizeSourceBoundAssetConsumers({
      repoRoot,registry:raw,gameCatalog:{games:[{
        id:gameId,lifecycleState:'ACTIVE',productionClass:project.releaseState,
        robloxProjectPath:engine==='roblox'?(project.projectPath||('roblox-games/'+gameId)):undefined,
        unityProjectPath:engine==='unity'?(project.projectPath||('unity-games/'+gameId)):undefined
      }]}
    }).registry;
    assetRegistryCache?.set(cacheKey,boundAssetRegistry);
    return boundAssetRegistry;
  };
  // [지역 카드 원화] 기존 ASSET_DEVELOPMENT에서 등록된 CC0 수요를 실제 작업으로 연결한다.
  // 별도 큐·워커·유료 API를 만들지 않으며, 권리/소스 검증 전에는 원화를 생성·승인하지 않는다.
  let regionalCardArtTask=null;
  if(project.engine==='roblox'&&project.gameId==='mare-essentia'
    &&posix(project.projectPath)==='roblox-games/mare-essentia'
    &&assetProductionEnabled(repoRoot)){
    const assetRoot='roblox-games/mare-essentia';
    const order=readJson(sourceFile(repoRoot,assetRoot+'/assets-wanted.json'),{wanted:[]});
    const demand=(order.wanted||[]).find(row=>row?.id==='regional-naval-gwent-150'
      &&row?.kind==='CardArt'&&row?.status==='requested-vibe-production-execution-unverified'
      &&row?.productionVerified===false&&row?.deploymentRequested===false);
    const art=readJson(sourceFile(repoRoot,assetRoot+'/assets/cardart/region-art.json'),null);
    const target=art?.cards?.find(row=>row?.id==='eu_03'&&row?.category==='선박');
    const requestId='mare-essentia-roblox-cardart-cc0-production-v1';
    if(demand&&demand.targetCount===150&&art?.count===150&&art.cards.length===150
      &&target?.name==='갈레온'&&!hasTask(queue,requestId)
      &&fs.existsSync(sourceFile(repoRoot,assetRoot+'/assets/cardart/src/eu_03.svg'))){
      const goal=[
        '[GRAPHICS_PRODUCTION] [ASSET_DEVELOPMENT] [CARD_ART_CC0_PRODUCTION]',
        '대항해시대 해상전투 카드 5개 지역 × 30장, 총 150장. 유럽/동아시아/중동/신대륙/아프리카별 선박 10·유물 7·동물 6·지형/원더 7장. 인물·초상화 제외.',
        '현재 assets/cardart/region-art.json의 고유 카드 ID/지역/설명/스킬/모션과 BoardingCards.luau의 실제 전투 스킬을 먼저 대조한다.',
        '첫 실물 제작·검증 대상은 eu_03 갈레온. 역사적으로 맞는 CC0 사진/회화 원본 URL, 명시된 CC0 라이선스, 다운로드 원본 SHA256을 확보한 후 기존 바이브 그래픽 제작기가 게임별 회화풍 색·질감·구도·레벨을 변형한다.',
        '현재 assets/cardart/src의 기존 자체 제작 SVG 150장은 참조 수요 목록일 뿐 CC0 원본이나 고품질 완료 자산으로 승격하지 않는다. 자체 제작 fallback·불분명한 권리·유료 API·무관한 배/동물 대용을 금지한다.',
        '갈레온 선체/돛/깃발/파도/연기/포구 섬광은 검증된 원본에서 분리 가능한 실제 계층만 사용하고, 기존 Vibe 모션 디렉터와 NavalBattle.luau의 렌더 책임 경로에서 포격 스킬에 맞는 자연스러운 키프레임·보간·후행 움직임을 제작한다. 단순 이미지 전체 흔들기는 완료로 인정하지 않는다.',
        '실제 원화 파일·레이어·모션 소스와 전후 화면·모바일 연속 프레임 근거가 확보된 경우에만 같은 승인 경로로 후속 149장을 확장한다. 소재별 중복 구도·애매한 문화권·인물 자산 금지.',
        '원본 및 가공 해시·CC0 권리·기존 소비자·파일 경로를 검증한다. 부족한 CC0 원본은 정확한 GAP로 기록하고 기존 자산/전투 표현은 보존한다.',
        '기존 카드 번호·덱 최대 30·포격 판정·데미지·세이브 구조·보상·기존 탭 확대는 변경하지 않는다. 오너는 배포를 요청하지 않았다. 실측 전 PASS 또는 배포 성공을 주장하지 않는다.'
      ].join('\n');
      const files=[
        assetRoot+'/assets-wanted.json',
        assetRoot+'/assets/cardart/region-art.json',
        assetRoot+'/assets/cardart/src/eu_03.svg'
      ];
      const out=task(requestId,project,goal,files,'high','medium',[
        'asset-production-parallel:v1',
        'graphics-production:REGIONAL_CARDART',
        'asset-production-no-paid-api:YES',
        'asset-production-cc0-original-and-modification-only',
        'owner-source-request:issue-13011',
        'cc0-original-license-hash-required',
        'graphics-pass-real-asset-binding-runtime-required',
        'presentation-preserve-gameplay-semantics',
        'mobile-performance-qa-required',
        'asset-production-candidate-not-release',
        'card-art-source-manifest:region-art.json'
      ]);
      out.assetProductionLane=true;
      out.executionLane='ASSET_DEVELOPMENT';
      out.workUnits=6;
      out.speculativeEligible=false;
      out.atomicNeuronMode='PER_TASK_MICRO_FANIN';
      out.atomicCompletionRequired=true;
      regionalCardArtTask=out;
    }
  }
  if(focus?.enabled===true&&project.engine==='roblox'&&(project.gameId===focus.gameId||focus.allRobloxConsumers===true)){
    const motionRoot='assets/roblox/world-ghosts/motions';
    const registry=sourceBoundRegistry();
    const tasks=[];
    for(const asset of registry.assets||[]){
      const currentConsumers=currentAssetConsumerGameIds(asset);
      if(!/^roblox-world-ghost-[a-z0-9-]+$/.test(asset.id)||(focus.requireCurrentGameUse===true?currentConsumers:asset.intendedConsumerGameIds||[]).includes(project.gameId)!==true)continue;
      const object=asset.id.slice('roblox-world-ghost-'.length),sourcePath='init.luau',sourceRoot=motionRoot+'/'+object;
      const taskId='internal-motion-'+object+'-walk-v1';
      if((queue.tasks||[]).some(row=>row.id===taskId))continue;
      const file=path.join(repoRoot,sourceRoot,sourcePath);
      if(!fs.existsSync(file)||!fs.statSync(file).isFile())continue;
      const source=fs.readFileSync(file,'utf8');
      const clipBindingEvidence='function Motion.walk(form,bones,time)';
      const objectBindingEvidence='Motion.AssetId = "'+object+'"';
      const start=source.indexOf(clipBindingEvidence),end=source.lastIndexOf('\nreturn Motion');
      if(start<0||end<=start||source.indexOf(clipBindingEvidence,start+1)>=0||!source.includes(objectBindingEvidence))continue;
      const sourceWindow=source.slice(start,end);
      if(Buffer.byteLength(sourceWindow)>24000)continue;
      tasks.push({id:taskId,gameId:project.gameId,target:'roblox',department:'graphics',type:'implementation',
        sourceRoot,responsibleFiles:[sourceRoot+'/'+sourcePath],ownerDirective:true,priority:'critical',
        releaseState:project.releaseState,assetProductionLane:true,speculativeEligible:false,
        status:'queued',retries:0,retryPolicy:'UNLIMITED',estimatedRisk:'medium',taskWorkUnits:6,
        atomicNeuronMode:'PER_TASK_MICRO_FANIN',atomicCompletionRequired:true,
        goal:'[INTERNAL ASSET MOTION REPAIR] '+asset.id+'의 기존 walk 동작 하나를 약 60분의 실제 수정 작업량으로 깊게 개선한다. 원본을 읽고 자세·중심 이동·관절 곡선·접촉·후행 움직임·복귀와 루프를 검토한다. 같은 오브젝트와 같은 동작만 수정하며 다른 모션, 루트 이동, 판정, 게임 소스는 변경하지 않는다. 변경하지 않는 축은 소스 근거로 보존한다. 전후 실제 native 재생과 검수 전에는 품질 통과를 주장하지 않는다. 실패는 같은 대상의 기존 수리 흐름에서 반복 수정한다.',
        completionCriteria:['ONE_OBJECT_ONE_MOTION','SIX_DIMENSION_SOURCE_EVIDENCE','NATIVE_BEFORE_AFTER_QA_REQUIRED'],
        motionRepairWorkUnit:{scope:'INTERNAL_ASSET_LIBRARY',objectId:asset.id,clipId:'walk',sourcePath,
          sourceHash:crypto.createHash('sha256').update(source).digest('hex'),sourceWindow,
          objectBindingEvidence,clipBindingEvidence,objectCount:1,motionCount:1,estimatedModificationMinutes:60,
          lockedSource:[objectBindingEvidence,clipBindingEvidence,'local state="walk"'],preservedAxes:{}},
        evidence:[...(currentConsumers.includes(project.gameId)?['asset-current-consumer:'+project.gameId]:[]),'asset-production-parallel:v1','single-object-motion-repair:v1','internal-asset-only:v1','owner-motion-depth-request:2026-10-05','native-before-after-qa:required']});
    }
    if(tasks.length)return uniqueTaskCandidates([regionalCardArtTask,...tasks]);
  }
  const pilot=isAssetProductionPilot(project,repoRoot);
  const weatherPilot=isWeatherPresentationPilot(project,repoRoot);
  const studioTasks=findStudioContinuousImprovementTasks(project,repoRoot,queue);
  const holisticBackfillTasks=studioTasks.filter(task=>task?.studioQualityEvolution?.existingHolisticBackfillRequired===true);
  const normalStudioTasks=studioTasks.filter(task=>task?.studioQualityEvolution?.existingHolisticBackfillRequired!==true);
  if(project.engine==='roblox'){
    if(project.queueRobloxQualityBuildUpRequired===true)return uniqueTaskCandidates([
      regionalCardArtTask,
      ...holisticBackfillTasks,
      findDeclaredDccAuthoringTask(project,repoRoot,queue,sourceBoundRegistry),
      ...normalStudioTasks,
      findRobloxStudioAssetBackfillTask(project,repoRoot,queue),
      findPresentationQualityTask(project,repoRoot,queue),
      findWeatherPresentationTask(project,repoRoot,queue),
      scanExplicitMarkerTask(project,repoRoot,queue)
    ]);
    return uniqueTaskCandidates([
      findRobloxInternalPlaytestTask(project,repoRoot,queue),
      regionalCardArtTask,
      ...holisticBackfillTasks,
      findDeclaredDccAuthoringTask(project,repoRoot,queue,sourceBoundRegistry),
      findRobloxStudioAssetBackfillTask(project,repoRoot,queue),
      findWeatherPresentationTask(project,repoRoot,queue),
      findPresentationQualityTask(project,repoRoot,queue),
      ...normalStudioTasks,
      scanExplicitMarkerTask(project,repoRoot,queue)
    ]);
  }
  if(project.engine==='unity'){
    // WebGL work continues from the canonical Unity source; Android-only work is held.
    if(project.firstStageUnityWeb!==true)return [];
    if(project.firstStageUnityWeb===true){
      const firstStage=findUnityWebFirstStageTask(project,repoRoot,queue);
      if(firstStage){
        // 기존 Unity 3D 원본 수리와 책임 파일이 다른 에셋 제작은 같은 개발 주기에 진행한다.
        // 진행 중 작업과의 파일 충돌은 기존 plannerConflict 및 예약 검사를 그대로 따른다.
        const independentAssetTasks=uniqueTaskCandidates([
          ...holisticBackfillTasks,
          findDeclaredDccAuthoringTask(project,repoRoot,queue,sourceBoundRegistry),
          findPresentationQualityTask(project,repoRoot,queue),
          ...normalStudioTasks
        ]).filter(task=>task?.assetProductionLane===true
          &&Array.isArray(task.responsibleFiles)&&task.responsibleFiles.length>0
          &&!sameRootResponsibilityConflict(firstStage,task));
        return uniqueTaskCandidates([firstStage,...independentAssetTasks]);
      }
      return uniqueTaskCandidates([
        ...holisticBackfillTasks,
        findDeclaredDccAuthoringTask(project,repoRoot,queue,sourceBoundRegistry),
        findPresentationQualityTask(project,repoRoot,queue),
        ...normalStudioTasks,
        scanExplicitMarkerTask(project,repoRoot,queue)
      ]);
    }
    if(project.releaseState==='development-confirmed'&&!pilot)return uniqueTaskCandidates([
      ...holisticBackfillTasks,
      findDeclaredDccAuthoringTask(project,repoRoot,queue,sourceBoundRegistry),
      findPresentationQualityTask(project,repoRoot,queue),
      ...normalStudioTasks,
      scanExplicitMarkerTask(project,repoRoot,queue)
    ]);
    return uniqueTaskCandidates([
      findUnityTask(project,repoRoot,queue),
      ...(weatherPilot?[findWeatherPresentationTask(project,repoRoot,queue)]:[]),
      ...holisticBackfillTasks,
      ...(!weatherPilot?[findWeatherPresentationTask(project,repoRoot,queue)]:[]),
      findDeclaredDccAuthoringTask(project,repoRoot,queue,sourceBoundRegistry),
      findPresentationQualityTask(project,repoRoot,queue),
      ...normalStudioTasks,
      scanExplicitMarkerTask(project,repoRoot,queue)
    ]);
  }
  if(project.engine==='web'){
    if(project.ownerPreservationPresentationUpgrade===true){
      const startupSpatialRepair=findWebStartupSpatialRepairTask(project,repoRoot,queue);
      if(startupSpatialRepair)return[startupSpatialRepair];
      return uniqueTaskCandidates([findPresentationQualityTask(project,repoRoot,queue),findWeatherPresentationTask(project,repoRoot,queue),startupSpatialRepair,findWebDiagnosticTask(project,repoRoot,queue),...holisticBackfillTasks,...normalStudioTasks,scanExplicitMarkerTask(project,repoRoot,queue),findWebRecurringBuildUpTask(project,repoRoot,queue)]);
    }
    // Preserve canonical Web bootstrap/exact-repair authority before quality backfill.
    const owner=findWebAssessmentTask(project,repoRoot,queue);
    if(owner)return[owner];
    const startupSpatialRepair=findWebStartupSpatialRepairTask(project,repoRoot,queue);
    if(startupSpatialRepair)return[startupSpatialRepair];
    const cc0Replacement=findWebPresentationQualityTask(project,repoRoot,queue);
    if(cc0Replacement?.evidence?.some(value=>['web-cc0-action-motion-replacement:v1','owner-library-cc0-replacement:v1'].includes(value)))return[cc0Replacement];
    return uniqueTaskCandidates([findWebStrictImprovementTask(project,repoRoot,queue),findWebDiagnosticTask(project,repoRoot,queue),findExistingWebDevelopmentContinuationTask(project,repoRoot,queue),...holisticBackfillTasks,findPresentationQualityTask(project,repoRoot,queue),...normalStudioTasks,findWeatherPresentationTask(project,repoRoot,queue),scanExplicitMarkerTask(project,repoRoot,queue),findWebRecurringBuildUpTask(project,repoRoot,queue)]);
  }
  return[];
}
function selectPackageCandidates(candidates,queue,remaining,policy){
  const selected=[];
  const limit=Math.max(1,remaining);
  for(const candidate of candidates){
    if(!candidate||plannerConflict(queue,candidate))continue;
    if(selected.some(other=>sameRootResponsibilityConflict(other,candidate)))continue;
    selected.push(candidate);
    if(selected.length>=limit)break;
  }
  return selected;
}

function existingHolisticBackfillMissingForProject(project={},queue={tasks:[]}){
  if(project?.existing!==true)return false;
  const verified=new Set((queue.tasks||[]).filter(item=>
    clean(item?.gameId)===clean(project.gameId)
    &&sameStudioQualityLane(item,project)
    &&clean(item?.status).toLowerCase()==='verified'
    &&(item?.evidence||[]).map(clean).includes('existing-holistic-backfill:v1')
  ).map(item=>clean(item?.studioQualityEvolution?.focusPillar).toUpperCase()).filter(value=>EXISTING_HOLISTIC_BACKFILL_PILLARS.includes(value)));
  return EXISTING_HOLISTIC_BACKFILL_PILLARS.some(focus=>!verified.has(focus));
}

function queuedGenericPolishYieldEligible(task={}){
  const status=clean(task.status).toLowerCase();
  if(status!=='queued'||task.ownerDirective===true||task.postReleaseFocused===true||!isDevelopmentImplementation(task))return false;
  const evidence=(task.evidence||[]).map(clean);
  if(evidence.includes('existing-holistic-backfill:v1'))return false;
  if(clean(task?.studioQualityEvolution?.phase).toUpperCase()==='REPAIR')return false;
  if(evidence.some(value=>/^(company-runtime-state:|recovery-exact-stage:|runtime-failure:|internal-playtest-co-development:yes|runtime-neural-event:compiled|exact-causal-repair:)/i.test(value)))return false;
  const focus=clean(task?.studioQualityEvolution?.focusPillar).toUpperCase();
  const text=[clean(task.id),clean(task.goal),...evidence].join(' ');
  return focus==='PRESENTATION'
    ||isPresentationTaskRecord(task)
    ||/(?:presentation-asset-adaptation|studio-asset-backfill|weather-presentation|presentation-quality-pipeline)/i.test(text);
}

function deprioritizeQueuedGenericPolishForHolisticBackfill(queueInput,projects=[],repoRoot=process.cwd()){
  const queue=createVibeContinuousQueue(queueInput);
  const eligibleLaneKeys=new Set((projects||[])
    .filter(project=>isAutonomousProductionTarget(project,repoRoot)&&existingHolisticBackfillMissingForProject(project,queue))
    .map(project=>clean(project.gameId)+'|'+studioQualityLane(project)));
  if(!eligibleLaneKeys.size)return{count:0,queue};
  let count=0;
  const tasks=queue.tasks.map(item=>{
    if(!queuedGenericPolishYieldEligible(item))return item;
    const key=clean(item.gameId)+'|'+studioQualityTaskLane(item);
    if(!eligibleLaneKeys.has(key))return item;
    const evidence=(item.evidence||[]).map(clean);
    const alreadyDeferred=evidence.includes('deferred-behind:EXISTING_GAME_HOLISTIC_BACKFILL')&&clean(item.priority).toLowerCase()==='low';
    if(alreadyDeferred)return item;
    count+=1;
    return{
      ...item,
      priority:'low',
      evidence:[...new Set([
        ...(item.evidence||[]),
        'deferred-behind:EXISTING_GAME_HOLISTIC_BACKFILL',
        'existing-holistic-priority-before-generic-polish:YES'
      ])]
    };
  });
  return{count,queue:count?createVibeContinuousQueue({tasks,maxConcurrentTasks:queue.maxConcurrentTasks}):queue};
}

function legacyMicroTaskSupersedeEligible(task={}){
  const status=clean(task.status).toLowerCase();
  const priority=clean(task.priority).toLowerCase();
  const evidence=(task.evidence||[]).map(clean);
  if(status!=='queued'||task.ownerDirective===true||['critical','high','owner-immediate'].includes(priority))return false;
  if(clean(task.department).toLowerCase()!=='development'||clean(task.type||'implementation').toLowerCase()!=='implementation')return false;
  if(evidence.some(value=>/^company-runtime-state:|^recovery-exact-stage:|^runtime-failure:|^internal-playtest-co-development:yes$/i.test(value)))return false;
  const text=[clean(task.id),clean(task.goal),...evidence].join(' ');
  return evidence.some(value=>/^diagnostic:|^maintenance-file:/i.test(value))
    ||/(?:TOUCH_ACTION_UNSPECIFIED|\[MAINTENANCE_BUNDLE\]|TODO|FIXME|NotImplementedException|대형 파일 전체를 다시 쓰지 말고|항목 1개를 직접 구현)/i.test(text);
}
function supersedeLegacyMicroTasksForStudioQuality(queueInput){
  const queue=createVibeContinuousQueue(queueInput);
  let count=0;
  const tasks=queue.tasks.map(task=>{
    if(!legacyMicroTaskSupersedeEligible(task))return task;
    count+=1;
    return{
      ...task,
      status:'cancelled',
      blocker:'superseded-by:STUDIO_QUALITY_PACKAGE',
      reservationId:null,
      reservationRunId:null,
      reservationRunAttempt:0,
      reservedAt:null,
      lastOutcome:'SUPERSEDED_BY_STUDIO_QUALITY_PACKAGE',
      evidence:[...new Set([...(task.evidence||[]),'superseded-by:STUDIO_QUALITY_PACKAGE','studio-quality-micro-task-consolidation:v1'])]
    };
  });
  return{count,queue:count?createVibeContinuousQueue({tasks,maxConcurrentTasks:queue.maxConcurrentTasks}):queue};
}

export function planVibe2AutonomousTasks({status={},catalog={},developmentQueue={},queue:queueInput={},repoRoot=process.cwd(),maxConcurrentTasks=DEFAULT_MAX_CONCURRENT_TASKS,queueMaxConcurrentTasks=maxConcurrentTasks,planningBacklogTarget=maxConcurrentTasks,planningBacklogMinimum=Math.min(40,Number(planningBacklogTarget)||0),workPackagePolicy={},recombinationMemory={},historicalRegistry={},robloxDistillationLedger={},robloxPlaybooks={},runnerPressure=null}={}){
  // 기획 도중의 반복 정책 파싱을 제거한다. 다음 계획/독립 호출은 언제나 파일을 재확인한다.
  const previousPlanningPolicySnapshot=activePlanningPolicySnapshot;
  const policyFile=path.resolve(repoRoot,CANONICAL_POLICY_PATH);
  activePlanningPolicySnapshot={file:policyFile,value:readJson(policyFile,{})};
  try{
  catalog=discoverExistingRobloxGames(catalog,repoRoot).catalog;
  const executionWaveMax=parallelLimit(maxConcurrentTasks);
  const persistentQueueMax=parallelLimit(queueMaxConcurrentTasks);
  const backlogTarget=Math.max(1,Math.min(persistentQueueMax,Number(planningBacklogTarget)||executionWaveMax));
  const backlogMinimum=Math.max(0,Math.min(backlogTarget,Number(planningBacklogMinimum)||0));
  let queue=createVibeContinuousQueue({...synchronizeQueueLifecycle(queueInput||{},catalog,historicalRegistry,repoRoot),maxConcurrentTasks:persistentQueueMax});
  queue=synchronizeOwnerDevelopmentHolds(queue,centralPresentationPolicy(repoRoot)||{});
  const catalogGames=catalogById(catalog);
  // [자산 자동충원] 기존 예약 복구를 기획에서도 적용해 대기열 0건일 때의 영구 대기를 방지한다.
  // 현재 생산 승인 게임의 자산 생성 실패만 재검토하며 실제 예약은 기존 실행기가 담당한다.
  const assetSourceGameIds=[...catalogGames.values()].filter(game=>lifecycleAllowsDevelopment(game)
    &&['release-confirmed','development-confirmed'].includes(stateFromCatalog(game))).map(game=>clean(game.id));
  queue=recoverStaleRunningReservations(queue,{assetSourceGameIds}).queue;
  const exactWebRepairItems=(Array.isArray(developmentQueue?.items)?developmentQueue.items:[])
    .filter(item=>{
      const gameId=clean(item?.gameId),game=catalogGames.get(gameId);
      const exactState=clean(item?.canonicalState).toUpperCase()==='WEB_VIBE_REPAIR_REQUIRED'||clean(item?.currentStep).toUpperCase()==='VIBE_WEB_REPAIR';
      return Boolean(gameId&&game&&exactState&&clean(item?.status).toUpperCase()==='ACTIVE'&&stateFromCatalog(game)==='development-confirmed'&&lifecycleAllowsDevelopment(game));
    });
  const exactWebRepairByGameId=new Map(exactWebRepairItems.map(item=>[clean(item?.gameId),item]));
  const exactWebRepairGameIds=new Set(exactWebRepairByGameId.keys());
  if(exactWebRepairGameIds.size){
    const tasks=queue.tasks.map(item=>{
      const gameId=clean(item?.gameId);
      if(!exactWebRepairGameIds.has(gameId))return item;
      const status=clean(item?.status).toLowerCase();
      const indexPath=`web-games/${gameId}/index.html`;
      const sourceMissing=!fs.existsSync(sourceFile(repoRoot,indexPath));
      const runtimeItem=exactWebRepairByGameId.get(gameId)||{};
      const ownerPreservationPresentation=runtimeItem?.ownerPreservationPresentationUpgrade===true
        &&(item?.evidence||[]).some(value=>clean(value)==='presentation-quality-pipeline:v1');
      if(ownerPreservationPresentation){
        const blocker=clean(item?.blocker);
        if(status==='cancelled'&&/^superseded-by:VIBE_WEB_(?:BASE_IMPLEMENTATION|REPAIR)$/.test(blocker)){
          return{
            ...item,
            status:'queued',
            retries:0,
            blocker:null,
            reservationId:null,
            reservationRunId:null,
            reservationRunAttempt:0,
            reservedAt:null,
            lastOutcome:'RESTORED_OWNER_PRESERVATION_PRESENTATION',
            evidence:[...new Set([...(item.evidence||[]),'owner-preservation-presentation-preempts-generic-web-repair',`restored-from:${blocker}`])]
          };
        }
        return item;
      }
      const exactTaskId=sourceMissing?`${gameId}-web-base-implementation-v1`:`${gameId}-web-runtime-repair-v1`;
      if(clean(item?.id)===exactTaskId){
        const blocker=clean(item?.blocker);
        const staleExactBaseCancellation=blocker==='superseded-by:VIBE_WEB_REPAIR'||/^production-authority-inactive:/.test(blocker);
        if(sourceMissing&&status==='cancelled'&&staleExactBaseCancellation){
          return{...item,status:'queued',retries:0,blocker:null,reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null,lastOutcome:'RESTORED_BY_EXACT_WEB_BASE_IMPLEMENTATION',evidence:[...new Set([...(item.evidence||[]),'restored-exact-stage:WEB_BASE_IMPLEMENTATION',`restored-from:${blocker}`,'company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'])]};
        }
        if(!sourceMissing&&['queued','failed','blocked'].includes(status)){
          const diagnosticEvidence=inheritedDiagnosticEvidence(gameId,indexPath,queue);
          const game=catalogGames.get(gameId)||{};
          const runtimeFailureEvidence=compactRuntimeFailureEvidence({
            requestedStage:runtimeItem?.vibeWebRequestedStage,
            implementationReason:runtimeItem?.vibeWebImplementationReason,
            routingBlockers:runtimeItem?.routingBlockers,
            strictHardFailures:runtimeItem?.strictImplementationHardFailures,
            lastValidationAt:runtimeItem?.webValidationLastAttemptAt||runtimeItem?.webFinalContentDepthLastAttemptAt
          });
          const runtimeRepairHints=webRepairImplementationHints(runtimeFailureEvidence);
          const runtimeHintContext=runtimeRepairHints.length?`\n[WEB_REPAIR_IMPLEMENTATION_HINTS]\n- ${runtimeRepairHints.join('\n- ')}`:'';
          const runtimeFailureContext=runtimeFailureEvidence.length
            ?`\n[COMPANY_RUNTIME_FAILURE_EVIDENCE]\n${runtimeFailureEvidence.join('\n')}${runtimeHintContext}\n위 실패 증거와 현재 index.html을 직접 대조해서 실제 누락/오동작 책임 영역을 최소 범위로 수정한다. no-op 수정은 금지한다.`
            :'\n[COMPANY_RUNTIME_FAILURE_EVIDENCE]\n구체 실패 증거가 아직 비어 있으면 현재 Web validation 계약과 index.html을 대조해 실제 검증 실패를 만드는 가장 작은 누락 기능을 찾아 최소 1개 이상 실질 수정한다. no-op 수정은 금지한다.';
          const refreshedGoal=`[WEB_REPAIR] 게임: ${clean(runtimeItem?.gameName||game?.name||gameId)}\ncompany-runtime이 WEB_VIBE_REPAIR_REQUIRED로 반환한 기존 Web 소스를 현재 승인 설계와 검증 근거에 맞춰 직접 수리한다. 기존 게임 정체성·세이브·핵심 루프를 보존하고 실패 원인 책임 영역만 수정한다. Web gameplay/runtime/strict/promotion 게이트는 약화하지 않으며 회사/홈페이지 정책 파일은 수정하지 않는다.${runtimeFailureContext}`;
          if(clean(item.goal)!==clean(refreshedGoal)){
            const supervised=(item?.supervisionContract?.required===true)
              ||clean(item?.productionMode)==='SUPERVISED_VIBE_COAUTHORING'
              ||(item?.evidence||[]).map(clean).includes('supervised-web-build:required');
            if(supervised){
              return{...item,evidence:[...new Set([...(item.evidence||[]),...diagnosticEvidence,'company-runtime-failure-evidence:refreshed','company-runtime-failure-evidence:supervised-goal-preserved','company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'])]};
            }
            return{...item,goal:refreshedGoal,evidence:[...new Set([...(item.evidence||[]),...diagnosticEvidence,'company-runtime-failure-evidence:refreshed','company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'])]};
          }
          if(diagnosticEvidence.length)return{...item,evidence:[...new Set([...(item.evidence||[]),...diagnosticEvidence,'company-runtime-diagnostic-bridge:refreshed'])]};
        }
        return item;
      }
      const implementation=clean(item?.target).toLowerCase()==='web'&&clean(item?.department).toLowerCase()==='development'&&clean(item?.type).toLowerCase()==='implementation';
      const overlapsIndex=posix(item?.sourceRoot)===`web-games/${gameId}`&&(item?.responsibleFiles||[]).map(posix).includes(indexPath);
      if(!implementation||!overlapsIndex||!['queued','failed','blocked'].includes(status))return item;
      const exactStage=sourceMissing?'VIBE_WEB_BASE_IMPLEMENTATION':'VIBE_WEB_REPAIR';
      const exactOutcome=sourceMissing?'SUPERSEDED_BY_EXACT_WEB_BASE_IMPLEMENTATION':'SUPERSEDED_BY_EXACT_WEB_REPAIR';
      return{...item,status:'cancelled',blocker:`superseded-by:${exactStage}`,reservationId:null,reservationRunId:null,reservationRunAttempt:0,reservedAt:null,lastOutcome:exactOutcome,evidence:[...new Set([...(item.evidence||[]),`superseded-by:${exactStage}`,'company-runtime-state:WEB_VIBE_REPAIR_REQUIRED'])]};
    });
    queue=createVibeContinuousQueue({tasks,maxConcurrentTasks:queue.maxConcurrentTasks});
  }
  const microSupersede=supersedeLegacyMicroTasksForStudioQuality(queue);
  queue=microSupersede.queue;
  const focusCompletionContract=focusedCaretakerPolicy(repoRoot).completionPursuit;
  const allProjects=collectProjects(status,catalog,repoRoot,developmentQueue).map(project=>({...project,ownerFocusedCaretaker:focusedCaretakerProject(project,repoRoot),focusCompletionContract}));
  const holisticPriorityDeferral=deprioritizeQueuedGenericPolishForHolisticBackfill(queue,allProjects,repoRoot);
  queue=holisticPriorityDeferral.queue;
  const buildUpDirectiveBackfill=synchronizeQueuedBuildUpDirectives(queue,allProjects,repoRoot);
  queue=buildUpDirectiveBackfill.queue;
  const repairedPresentationTasks=queue.tasks.map(item=>{
    if(clean(item?.status).toLowerCase()==='queued'&&!item.ownerDevelopmentHold){
      const project=allProjects.find(row=>row.gameId===item.gameId&&row.engine===item.target);
      if(project)item=applyWorldLobbyFirst(item,project,repoRoot);
    }
    if(clean(item?.status).toLowerCase()!=='queued'
      ||clean(item?.target).toLowerCase()!=='roblox'
      ||clean(item?.studioQualityEvolution?.focusPillar).toUpperCase()!=='PRESENTATION')return item;
    const responsible=(item.responsibleFiles||[]).map(posix).filter(Boolean);
    if(responsible.some(file=>file.includes('/client/')&&(file.endsWith('.client.luau')||file.endsWith('.lua'))))return item;
    const clientPath=`roblox-games/${clean(item.gameId)}/client/Game.client.luau`;
    if(!fs.existsSync(path.join(repoRoot,clientPath)))return item;
    const remaining=responsible.filter(file=>!file.endsWith('/shared/QACamera.luau'));
    return{...item,responsibleFiles:[clientPath,...remaining].slice(0,Math.max(1,responsible.length)),
      evidence:[...new Set([...(item.evidence||[]),'studio-presentation-client-responsibility:REPAIRED'])]};
  });
  if(repairedPresentationTasks.some((item,index)=>item!==queue.tasks[index])){
    queue=createVibeContinuousQueue({tasks:repairedPresentationTasks,maxConcurrentTasks:queue.maxConcurrentTasks});
  }
  const active=activeTasks(queue);
  const ownerActive=active.filter(item=>item.ownerDirective);
  const runtimeNeuralEvents=[...new Map(allProjects
    .map(project=>compileRuntimeNeuralEvent(project,null))
    .filter(Boolean)
    .map(compiled=>[clean(compiled?.event?.id),compiled])).values()];
  const runtimeNeuralIngress=applyRuntimeNeuralEventsToQueue(queue,runtimeNeuralEvents);
  queue=runtimeNeuralIngress.queue;
  const developmentPool=developmentPlanningPool(queue);
  const ownerResumableProjects=allProjects
    .filter(project=>project.ownerResumableBuildUp===true&&isAutonomousProductionTarget(project,repoRoot))
    .sort(projectSort);
  const activeOwnerResumableLaneKeys=new Set(developmentPool.map(item=>clean(item.gameId)+'|'+studioQualityTaskLane(item)));
  const ownerResumableMissingLaneKeys=new Set(ownerResumableProjects
    .map(project=>clean(project.gameId)+'|'+studioQualityLane(project))
    .filter(key=>!activeOwnerResumableLaneKeys.has(key)));
  const normalCapacity=Math.max(0,backlogTarget-developmentPool.length);
  const persistentCapacity=Math.max(0,persistentQueueMax-developmentPool.length);
  const ownerResumableSeedCapacity=Math.min(ownerResumableMissingLaneKeys.size,persistentCapacity);
  // The owner-selected three exact platform lanes must have an entry even when
  // generic backlog and wide Web/distinct-game quotas are already full.
  // Never interrupt independent active work or exceed persistent queue capacity.
  const focusedProjects=allProjects
    .filter(project=>project.ownerFocusedCaretaker===true&&isAutonomousProductionTarget(project,repoRoot))
    .sort(projectSort);
  const focusedMissingLaneKeys=new Set(focusedProjects
    .map(project=>clean(project.gameId)+'|'+studioQualityLane(project))
    .filter(key=>!activeOwnerResumableLaneKeys.has(key)));
  const focusedSeedCapacity=Math.min(focusedMissingLaneKeys.size,persistentCapacity);
  // 예약 단계에 넘길 서로 다른 웹 게임 후보를 기존 기획기에서 먼저 채운다.
  // 일반 대기 목표가 차도 총 큐 용량·소유자 보류·실제 소스 충돌은 그대로 지킨다.
  const flowOwnerPolicy=centralPresentationPolicy(repoRoot)||{};
  const webFlowPolicy=flowOwnerPolicy?.developmentSpeedExecution?.webGameFlow;
  const ownerScope=resolveActiveOwnerPolicy(flowOwnerPolicy,{allowMissing:true});
  if(flowOwnerPolicy?.status==='OWNER_DIRECT_LOCKED'&&!ownerScope)throw new Error('VIBE2_APPROVED_WEB_FLOW_SCOPE_REQUIRED');
  // 실제 활성 웹 슬롯은 폐기된 지시 대신 최신 승인된 소유자 권한에서 판정한다.
  const webFlowUnityOnly=webFlowPolicy?.scope==='UNITY_WEB_SAME_CANONICAL_UNITY_PROJECT';
  const activeTargets=ownerScope?.activeTargets||[];
  const effectiveAccess=ownerScope?.effectiveDevelopmentAccess||flowOwnerPolicy?.developmentAccess||{};
  const authorizedWebFlow=!ownerScope
    ||(webFlowUnityOnly
      ?activeTargets.includes('UNITY_WEB')&&effectiveAccess.UNITY_WEB==='ALWAYS_ALLOWED'
      :activeTargets.includes('WEB')&&effectiveAccess.WEB==='ALWAYS_ALLOWED');
  const webFlowMax=webFlowPolicy?.enabled===true&&authorizedWebFlow?Math.max(0,Math.floor(Number(webFlowPolicy.targetConcurrentGames)||0)):0;
  const webFlowTarget=webFlowUnityOnly?webFlowMax:adaptiveWebDevelopmentTarget({
    maxTarget:webFlowMax,
    projects:allProjects.filter(project=>isAutonomousProductionTarget(project,repoRoot)),
    runnerPressure:runnerPressure||readJson(path.join(repoRoot,'.vibe2/parallelism-control.json'),{})
  });
  const webFlowMatches=item=>webFlowUnityOnly
    ?(item.unityWebDevelopment===true||(item.evidence||[]).includes('unity-web-first-stage'))
    :(clean(item.target).toLowerCase()==='web'&&posix(item.sourceRoot).startsWith('web-games/')&&item.unityWebDevelopment!==true);
  const webFlowGames=new Set(developmentPool.filter(item=>webFlowMatches(item)&&item.executionLane==='GAME_PRIMARY').map(item=>clean(item.gameId)));
  const webSeedCapacity=Math.min(Math.max(0,webFlowTarget-webFlowGames.size),persistentCapacity);
  const distinctTarget=Math.max(0,Math.floor(Number(centralPresentationPolicy(repoRoot)?.developmentSpeedExecution?.distinctGameDevelopmentTarget)||0));
  const activeGameIds=new Set(developmentPool.filter(item=>item.executionLane==='GAME_PRIMARY').map(item=>clean(item.gameId)).filter(Boolean));
  const eligibleMissingGameIds=new Set(allProjects.filter(project=>isAutonomousProductionTarget(project,repoRoot)).map(project=>clean(project.gameId)).filter(gameId=>gameId&&!activeGameIds.has(gameId)));
  const distinctSeedCapacity=Math.min(eligibleMissingGameIds.size,Math.max(0,distinctTarget-activeGameIds.size),persistentCapacity);
  const internalAssetFocus=centralPresentationPolicy(repoRoot)?.assetProductionParallelContract?.parallelism?.internalAssetFocus;
  const internalMotionActive=queue.tasks.filter(row=>row.motionRepairWorkUnit?.scope==='INTERNAL_ASSET_LIBRARY'&&['queued','running'].includes(row.status)).length;
  const assetLaneMax=Number(centralPresentationPolicy(repoRoot)?.assetProductionParallelContract?.parallelism?.assetDevelopmentLaneMax)||63;
  const internalMotionCapacity=internalAssetFocus?.enabled===true?Math.max(0,assetLaneMax-internalMotionActive):0;
  const capacity=Math.max(normalCapacity,ownerResumableSeedCapacity,focusedSeedCapacity,internalMotionCapacity,webSeedCapacity,distinctSeedCapacity);
  const planningBacklog={
    target:backlogTarget,
    supersededLegacyMicroTasks:microSupersede.count,
    minimum:backlogMinimum,
    current:developmentPool.length,
    queued:developmentPool.filter(item=>clean(item.status).toLowerCase()==='queued').length,
    running:developmentPool.filter(item=>clean(item.status).toLowerCase()==='running').length,
    releaseWaitExcluded:active.filter(item=>isDevelopmentImplementation(item)&&isReleaseWait(item)).length,
    capacity,
    normalCapacity,
    persistentCapacity,
    ownerResumableMissingLaneCount:ownerResumableMissingLaneKeys.size,
    ownerResumableSeedCapacity,
    focusedMissingLaneCount:focusedMissingLaneKeys.size,
    focusedMissingLanes:[...focusedMissingLaneKeys].sort(),
    focusedSeedCapacity,
    focusedTargetBypass:normalCapacity===0&&focusedSeedCapacity>0,
    ownerResumableTargetBypass:normalCapacity===0&&ownerResumableSeedCapacity>0,
    webGameFlow:{target:webFlowTarget,gameIds:[...webFlowGames],shortfall:Math.max(0,webFlowTarget-webFlowGames.size),seedCapacity:webSeedCapacity,normalBacklogBypass:normalCapacity===0&&webSeedCapacity>0},
    distinctGameFlow:{target:distinctTarget,gameIds:[...activeGameIds],shortfall:Math.max(0,distinctTarget-activeGameIds.size),seedCapacity:distinctSeedCapacity},
    executionWaveMax,
    persistentQueueMax
  };
  if(!capacity)return{planned:false,count:0,reason:'DEVELOPMENT_BACKLOG_TARGET_REACHED',queue,tasks:[],packages:[],planningBacklog,holisticPriorityDeferralCount:holisticPriorityDeferral.count,buildUpDirectiveBackfillCount:buildUpDirectiveBackfill.changed,runtimeNeuralEvents,runtimeNeuralMutations:runtimeNeuralIngress.applied,workloadTelemetry:computeWorkloadTelemetry(queue,[])};
  const policy=resolveWorkPackagePolicy(workPackagePolicy,queue);
  const blockedTier1=allProjects.filter(project=>project.releaseState==='release-confirmed'&&project.engine==='unity'&&project.developmentBaseline?.ready!==true),projects=allProjects.filter(project=>isAutonomousProductionTarget(project,repoRoot)).sort(projectSort);
  if(!projects.length)return{planned:false,count:0,reason:blockedTier1.length?'DEVELOPMENT_BASELINE_REQUIRED':'NO_CONFIRMED_PRODUCTION_PROJECT',queue,tasks:[],packages:[],planningBacklog,holisticPriorityDeferralCount:holisticPriorityDeferral.count,buildUpDirectiveBackfillCount:buildUpDirectiveBackfill.changed,runtimeNeuralEvents,runtimeNeuralMutations:runtimeNeuralIngress.applied,workPackagePolicy:policy,workloadTelemetry:computeWorkloadTelemetry(queue,[]),blockedTier1GameIds:blockedTier1.map(p=>p.gameId)};
  const planned=[],packages=[],deferredSmallPackages=[];
  // 이 Map은 매 기획 호출마다 새로 만든다. 병렬 게임 간 파일 책임/보안/런타임 게이트에는 관여하지 않는다.
  const assetRegistryCache=new Map();
  let sequence=0;
  const planningProjects=[
    ...focusedProjects.filter(project=>focusedMissingLaneKeys.has(clean(project.gameId)+'|'+studioQualityLane(project)))
      .map(project=>({project,webSeed:false,distinctSeed:false,focusedSeed:true})),
    ...(webSeedCapacity?projects.filter(project=>(webFlowUnityOnly?(project.engine==='unity'&&project.firstStageUnityWeb===true):project.engine==='web')&&!webFlowGames.has(project.gameId))
    .sort((a,b)=>{
      const count=id=>(queue.tasks||[]).filter(t=>clean(t.gameId)===id
        &&/web-autonomous-build-up-v\d+$/.test(clean(t.id))
        &&['verified','done','completed'].includes(clean(t.status).toLowerCase())
        &&!clean(t.goal).includes('[WEB_CAUSAL_REPAIR]')).length;
      return count(a.gameId)-count(b.gameId)||projectSort(a,b);
    }).map(project=>({project,webSeed:true,distinctSeed:false,focusedSeed:false})):[]),
    ...(distinctSeedCapacity?projects.filter(project=>eligibleMissingGameIds.has(project.gameId)).map(project=>({project,webSeed:false,distinctSeed:true,focusedSeed:false})):[]),
    ...projects.map(project=>({project,webSeed:false,distinctSeed:false,focusedSeed:false}))
  ];
  for(const {project,webSeed,distinctSeed,focusedSeed} of planningProjects){
    if(planned.length>=capacity)break;
    if(webSeed&&(webFlowGames.size>=webFlowTarget||webFlowGames.has(project.gameId)))continue;
    // 전체 기획 대기열이 커도 웹 개발의 실질적 서로 다른 게임 수는 적정 목표를 초과해 신규 배정하지 않는다.
    // 이미 진행 중인 게임, 오너 집중 게임, 기존 검증·복구 작업은 중단하지 않는다.
    if(!webFlowUnityOnly&&webFlowMax>0&&project.engine==='web'&&!webFlowGames.has(project.gameId)
      &&webFlowGames.size>=webFlowTarget&&!focusedSeed)continue;
    if(distinctSeed&&(activeGameIds.size>=distinctTarget||activeGameIds.has(project.gameId)))continue;
    if(!webSeed&&!distinctSeed&&!focusedSeed&&normalCapacity===0&&ownerResumableSeedCapacity===0&&internalMotionCapacity===0)continue;
    const ownerResumableLaneKey=clean(project.gameId)+'|'+studioQualityLane(project);
    const ownerResumableSeedRequired=ownerResumableMissingLaneKeys.has(ownerResumableLaneKey);
    const remaining=webSeed||distinctSeed||ownerResumableSeedRequired?1:Math.max(1,capacity-planned.length);
    const candidates=findSafeTasks(project,repoRoot,queue,assetRegistryCache).filter(candidate=>!webSeed||(webFlowMatches(candidate)&&isDevelopmentImplementation(candidate)&&!candidate.assetProductionLane));
    let packageTasks=selectPackageCandidates(candidates.map(candidate=>applyWorldLobbyFirst(candidate,project,repoRoot)),queue,remaining,policy);
    if(!packageTasks.length)continue;
    if(packageTasks.every(task=>task.motionRepairWorkUnit?.scope==='INTERNAL_ASSET_LIBRARY')){
      for(const candidate of packageTasks){
        const pkg=buildWorkPackage({tasks:[candidate],project:{...project,projectPath:candidate.sourceRoot},sequence:++sequence,policy});
        if(!pkg.accepted)throw new Error('INTERNAL_MOTION_WORK_PACKAGE_REJECTED:'+candidate.id);
        // [메인] 신규 패키지만 기존 정규화기로 검증하고, 현재 기획 큐에 이어 붙인다.
        // 전체 이력의 반복 정규화/복제는 마지막에 한 번 수행한다.
        const normalizedMotionTasks=createVibeContinuousQueue({tasks:pkg.tasks,maxConcurrentTasks:queue.maxConcurrentTasks}).tasks;
        queue={...queue,tasks:[...queue.tasks,...normalizedMotionTasks]};
        planned.push(...pkg.tasks);packages.push(pkg);
      }
      continue;
    }
    packageTasks=packageTasks.map(candidate=>applyTransformativeRecombination(candidate,recombinationMemory,project,repoRoot));
    packageTasks=packageTasks.map(candidate=>attachRobloxDistilledLearning(candidate,project,{playbooks:robloxPlaybooks,distillation:robloxDistillationLedger}));
    sequence+=1;
    let pkg=buildWorkPackage({tasks:packageTasks,project,sequence,policy});
    if(!pkg.accepted){
      packageTasks=[expandTaskToMinimumWorkload(packageTasks[0],project,policy),...packageTasks.slice(1)];
      pkg=buildWorkPackage({tasks:packageTasks,project,sequence,policy});
    }
    if(!pkg.accepted){
      deferredSmallPackages.push({gameId:project.gameId,taskIds:packageTasks.map(task=>task.id),workUnits:pkg.packageWorkUnits,reason:pkg.rejectionReason});
      continue;
    }
    // 기존 소유자 재개발은 작업 패키징 이후에도 무제한 인과 재시도 계약을 보존한다.
    const acceptedTasks=project.ownerResumableBuildUp===true
      ?pkg.tasks.map(task=>({...task,maxRetries:null,retryPolicy:'UNLIMITED_CAUSAL_REPAIR'}))
      :pkg.tasks;
    // [메인] 책임 파일·DAG 충돌 판정은 기존 전체 작업 배열을 계속 참조한다.
    // 신규 작업은 정규화하되 매 패키지마다 수백 MB의 기존 이력을 재복제하지 않는다.
    const normalizedAcceptedTasks=createVibeContinuousQueue({tasks:acceptedTasks,maxConcurrentTasks:queue.maxConcurrentTasks}).tasks;
    queue={...queue,tasks:[...queue.tasks,...normalizedAcceptedTasks]};
    planned.push(...acceptedTasks);
    packages.push({...pkg,tasks:acceptedTasks});
    if(acceptedTasks.some(task=>task.executionLane==='GAME_PRIMARY'))activeGameIds.add(project.gameId);
    planningBacklog.distinctGameFlow.gameIds=[...activeGameIds];
    planningBacklog.distinctGameFlow.shortfall=Math.max(0,distinctTarget-activeGameIds.size);
    for(const task of developmentPlanningPool(queue))if(webFlowMatches(task)&&task.executionLane==='GAME_PRIMARY')webFlowGames.add(clean(task.gameId));
    planningBacklog.webGameFlow.gameIds=[...webFlowGames];
    planningBacklog.webGameFlow.shortfall=Math.max(0,webFlowTarget-webFlowGames.size);
    if(ownerResumableSeedRequired)ownerResumableMissingLaneKeys.delete(ownerResumableLaneKey);
    if(focusedSeed)focusedMissingLaneKeys.delete(ownerResumableLaneKey);
  }
  // [저장] 기존 완전 정규화·동결 계약을 마지막에 한 번 적용한다.
  queue=createVibeContinuousQueue(queue);
  const workloadTelemetry=computeWorkloadTelemetry(queue,packages);
  const quantityTargetMet=workloadTelemetry.plannedFeaturePackageCount>=policy.targetFeaturePackagesPerCycle||workloadTelemetry.plannedRelatedImprovementCount>=policy.minRelatedImprovementsPerPackage;
  const cycleTarget={
    targetWorkUnits:policy.targetWorkUnitsPerCycle,
    targetFeaturePackages:policy.targetFeaturePackagesPerCycle,
    minRelatedImprovements:policy.minRelatedImprovementsPerPackage,
    plannedWorkUnits:workloadTelemetry.plannedWorkUnits,
    plannedPackages:packages.length,
    plannedFeaturePackages:workloadTelemetry.plannedFeaturePackageCount,
    plannedRelatedImprovements:workloadTelemetry.plannedRelatedImprovementCount,
    workUnitsTargetMet:workloadTelemetry.plannedWorkUnits>=policy.targetWorkUnitsPerCycle,
    quantityTargetMet,
    met:quantityTargetMet
  };
  if(!planned.length)return{planned:false,count:0,reason:deferredSmallPackages.length?'MINIMUM_WORKLOAD_GATE':active.length?'AWAITING_INDEPENDENT_CAUSAL_SIGNAL':'CAUSAL_REPLAN_REQUIRED',brainLive:true,causalReplanRequired:true,queue,tasks:[],packages:[],planningBacklog,holisticPriorityDeferralCount:holisticPriorityDeferral.count,buildUpDirectiveBackfillCount:buildUpDirectiveBackfill.changed,projectId:projects[0]?.gameId||null,blockedTier1GameIds:blockedTier1.map(p=>p.gameId),runtimeNeuralEvents,runtimeNeuralMutations:runtimeNeuralIngress.applied,deferredSmallPackages,workPackagePolicy:policy,cycleTarget,workloadTelemetry};
  return{planned:true,count:planned.length,reason:ownerActive.length?'WORK_PACKAGES_PLANNED_AROUND_OWNER_DIRECTIVES':'WORK_PACKAGES_PLANNED',queue,tasks:planned,packages,planningBacklog:{...planningBacklog,after:developmentPlanningPool(queue).length,remainingToTarget:Math.max(0,backlogTarget-developmentPlanningPool(queue).length)},holisticPriorityDeferralCount:holisticPriorityDeferral.count,buildUpDirectiveBackfillCount:buildUpDirectiveBackfill.changed,task:planned[0],projectId:planned[0].gameId,projectReleaseState:planned[0].releaseState,projectEngine:planned[0].target,blockedTier1GameIds:blockedTier1.map(p=>p.gameId),runtimeNeuralEvents,runtimeNeuralMutations:runtimeNeuralIngress.applied,ownerDirectiveActiveCount:ownerActive.length,projectPriorityPolicy:'OWNER_DIRECTIVES_KEEP_PRIORITY_BUT_INDEPENDENT_FREE_SLOTS_REFILL;WEB_80_88_TO_89_THEN_SINGLE_BLOCKER_THEN_REWORK_THEN_REBUILD_THEN_NEW_DEVELOPMENT',deferredSmallPackages,workPackagePolicy:policy,cycleTarget,workloadTelemetry};
  }finally{
    activePlanningPolicySnapshot=previousPlanningPolicySnapshot;
  }
}

export function planVibe2AutonomousTask(args={}){return planVibe2AutonomousTasks(args);}
function buildUpDirectivePersistenceLane(directive={}){
  const raw=clean(directive?.platform).toUpperCase();
  if(raw==='UNITY_WEB')return'WEB';
  if(raw==='UNITY_APP')return'UNITY';
  if(raw==='UEFN'||raw==='UNREAL')return'FORTNITE_UEFN';
  if(['WEB','ROBLOX','UNITY','FORTNITE_UEFN'].includes(raw))return raw;
  return raw||'COMMON';
}

function comparePersistedBuildUpDirectives(a={},b={}){
  const aCurrent=hasCurrentAutonomousContentExpansionDirective(a)?1:0;
  const bCurrent=hasCurrentAutonomousContentExpansionDirective(b)?1:0;
  if(aCurrent!==bCurrent)return bCurrent-aCurrent;
  const aGeneration=Number(a?.generation||0),bGeneration=Number(b?.generation||0);
  if(aGeneration!==bGeneration)return bGeneration-aGeneration;
  const aTime=Date.parse(clean(a?.generatedAt))||0,bTime=Date.parse(clean(b?.generatedAt))||0;
  if(aTime!==bTime)return bTime-aTime;
  return clean(b?.directiveId).localeCompare(clean(a?.directiveId));
}

export function selectBuildUpDirectivePersistence(directives=[]){
  const directivesByGame=new Map();
  for(const directive of directives||[]){
    if(!clean(directive?.directiveId)||!clean(directive?.gameId))continue;
    const rows=directivesByGame.get(directive.gameId)||[];
    rows.push(directive);
    directivesByGame.set(directive.gameId,rows);
  }
  const games=[];
  for(const [gameId,gameDirectives] of directivesByGame.entries()){
    const byLane=new Map();
    for(const directive of gameDirectives){
      const lane=buildUpDirectivePersistenceLane(directive);
      const rows=byLane.get(lane)||[];
      rows.push(directive);
      byLane.set(lane,rows);
    }
    const laneWinners=[];
    for(const [lane,laneDirectives] of byLane.entries()){
      const directive=laneDirectives.slice().sort(comparePersistedBuildUpDirectives)[0]||null;
      if(directive)laneWinners.push({lane,directive});
    }
    const compatibilityWinner=laneWinners.map(row=>row.directive).sort(comparePersistedBuildUpDirectives)[0]
      ||gameDirectives.slice().sort(comparePersistedBuildUpDirectives)[0]
      ||null;
    games.push({gameId,laneWinners,compatibilityWinner});
  }
  return games;
}

// 파일명: tools/vibe2-auto-planner.mjs / 로블조직 GitHub 한방패치
// 오너가 GitHub에서 지정한 로블 소스만 기존 Vibe2 큐에 등록한다. 새 작업 큐나 배포 절차는 없다.
export function enqueueOwnerRobloxOnePatch({queue={},catalog={},request={},repoRoot=process.cwd(),policy={}}={}){
  const fail=reason=>{throw new Error('ROBLOX_ONEPATCH_'+reason);};
  const gameId=clean(request.gameId),goal=clean(request.goal),runId=clean(request.requestId);
  const file=request.files??request.file;
  if(!/^[a-z0-9][a-z0-9-]{1,63}$/.test(gameId))fail('INVALID_GAME_ID');
  if(!/^[0-9]{1,20}$/.test(runId))fail('INVALID_REQUEST_ID');
  if(!goal||goal.length>2000||/[\x00-\x08\x0b-\x1f]/.test(goal))fail('INVALID_GOAL');
  if(policy.developmentAccess?.ROBLOX!=='ALWAYS_ALLOWED'||
      !policy.ownerActiveDevelopmentScope20261009?.activeTargets?.includes('ROBLOX')||
      policy.robloxNativeCodingQualityContract?.architecture?.existingPipelineOnly!==true||
      policy.robloxNativeCodingQualityContract?.architecture?.newQueueForbidden!==true)
    fail('CENTRAL_POLICY_NOT_AUTHORIZED');
  if((policy.permanentProjectRemoval?.ids||[]).includes(gameId))fail('PERMANENTLY_REMOVED_GAME');
  const sourceRoot='roblox-games/'+gameId;
  const game=(catalog.games||[]).find(row=>row?.id===gameId);
  const canonicalRoot=clean(game?.targetSourcePaths?.ROBLOX||game?.robloxProjectPath||
    game?.canonical?.sources?.roblox?.projectPath).replaceAll('\\','/').replace(/^\/+|\/+$/g,'');
  if(!game||canonicalRoot!==sourceRoot||clean(game.lifecycleState).toUpperCase()==='REMOVED')
    fail('CATALOG_ROBLOX_SOURCE_REQUIRED');
  // No artificial file count limit. Includes real in-game graphics, motion and UI assets.
  const files=resolveOwnerRobloxOnePatchFiles({repoRoot,sourceRoot,file});
  const taskId='owner-roblox-onepatch-'+runId;
  const initial=createVibeContinuousQueue(queue);
  const previous=initial.tasks.find(row=>row.id===taskId);
  if(previous){
    if(previous.gameId!==gameId||previous.target!=='roblox'||
        JSON.stringify([...previous.responsibleFiles].sort())!==JSON.stringify(files)||
        !previous.goal?.includes('요청: '+goal))
      fail('REQUEST_COLLISION');
    return {queue:initial,taskId,added:false};
  }
  const alreadyMerged=initial.tasks.find(row=>(row.evidence||[]).includes('owner-request-instance:'+taskId));
  if(alreadyMerged){
    if(alreadyMerged.gameId!==gameId||!alreadyMerged.goal.includes('요청: '+goal)||
        !files.every(file=>alreadyMerged.responsibleFiles.includes(file)))fail('REQUEST_COLLISION');
    return {queue:initial,taskId:alreadyMerged.id,added:false,merged:true,resume:'ALREADY_MERGED'};
  }
  const task={
    id:taskId,gameId,target:'roblox',department:'development',type:'implementation',
    goal:'[OWNER_ROBLOX_ONEPATCH]\n요청: '+goal+
      '\n요청 영향 분석 후 client/server/shared/에셋 연결·그래픽·모션·UI의 실제 책임 소스를 함께 수정한다. 파일 수는 제한하지 않는다.'+
      '\n기존 빌드업 중에는 단계·검증 증거를 보존하고 변경 영향 단계부터 계속한다. 내용 해시가 정확히 같은 유효 검사는 재사용한다.'+
      '\n반복 실패 시 같은 부분에 임시 패치를 쌓지 말고 기존 책임 함수의 원인을 직접 수정한다.'+
      '\n기존 규칙·세이브·수치·서버 권위·모바일 입력을 보존한다. 명시적으로 요청하지 않은 변경은 금지한다.'+
      '\n그래픽·모션·UI 요청은 먼저 기존 Roblox CC0 원본 장부와 14종 공용 라이브러리, 게임별 실제 적용 경로를 모두 감사한다.'+
      '\n외부 자산은 확인된 CC0만, 소스 SHA와 게임별 Roblox Universe Use 권한 검증 후 기존 Vibe2 자산/출시 경로로 연결한다.'+
      '\n단순 원본 등록과 실제 화면 반영은 구별하며 해당 게임의 모바일·모션·품질 증거 없이 적용 완료라고 주장하지 않는다.'+
      '\n기존 F0~F9/보안/런타임/출시 검증을 유지한다. 검증 전 PASS 또는 배포 성공이라고 주장하지 않는다.',
    sourceRoot,responsibleFiles:files,dependencies:[],priority:'owner-immediate',
    releaseState:clean(game.homepageCategory)||'development-confirmed',
    status:'queued',retries:0,retryPolicy:'UNLIMITED_CAUSAL_REPAIR',maxRetries:null,
    ownerDirective:true,requiresOwnerDecision:false,protectedChange:false,
    paidResourceRequired:false,speculativeEligible:false,estimatedRisk:'medium',
    executionLane:'GAME_PRIMARY',
    evidence:['roblox-organization:github-only','owner-roblox-onepatch:workflow-dispatch',
      'owner-request-instance:'+taskId,...files.map(file=>'scope-only:'+file),
      'owner-onepatch-no-file-count-limit','owner-onepatch-unchanged-qa-cache-exact-hash',
      'owner-onepatch-publish-exact-f9-verified-artifact',
      'existing-canonical-vibe2-queue','existing-f0-f9-qa-required']
  };
  const attached=mergeOwnerRobloxPatchIntoExistingBuildUp({queue:initial,gameId,task,requestId:taskId});
  return {...attached,queue:createVibeContinuousQueue({...attached.queue,
    maxConcurrentTasks:initial.maxConcurrentTasks})};
}

export function runVibe2AutoPlanner({
  statusFile='.vibe2/main-company-status.json', catalogFile='.vibe2/main-game-catalog.json', developmentQueueFile='', queueFile='', runtimeFile='vibe2-runtime.json',
  controlFile='', experienceFile='', recombinationFile='', historicalRegistryFile='', robloxDistillationFile='', repoRoot=process.cwd(), ownerRobloxPatch=null, maxConcurrentTasks=process.env.VIBE2_MAX_CONCURRENT_GAME_TASKS||DEFAULT_MAX_CONCURRENT_GAME_TASKS
}={}) {
  const runtime=readJson(runtimeFile,{});
  const resolvedQueueFile=clean(queueFile)||clean(runtime.sources?.queue)||'.vibe2/queue.json';
  const resolvedControlFile=clean(controlFile)||clean(runtime.sources?.parallelism)||clean(runtime.adaptiveBackpressure?.stateFile)||'.vibe2/parallelism-control.json';
  const resolvedExperienceFile=clean(experienceFile)||clean(runtime.sources?.experience)||'.vibe2/experience.json';
  const handoff=generateVibe2Handoff({runtimeFile,queueFile:resolvedQueueFile,controlFile:resolvedControlFile,experienceFile:resolvedExperienceFile});
  const machineHandoff={used:true,kind:handoff.kind,sourceOfTruth:handoff.sourceOfTruth,consistency:handoff.consistency,currentPersistentMax:handoff.parallelism.currentPersistentMax,lastDecision:handoff.parallelism.lastDecision};
  if(handoff.consistency?.ok!==true)return{planned:false,reason:'MACHINE_STATE_INCONSISTENT',machineHandoff,effectivePlannerMax:0};
  const configuredQueueMax=parallelLimit(runtime.continuous?.maxConcurrentGameTasks||runtime.continuous?.externalMatrixBatchMax||maxConcurrentTasks||DEFAULT_MAX_CONCURRENT_TASKS);
  const effectivePlannerMax=Math.min(parallelLimit(maxConcurrentTasks),parallelLimit(handoff.parallelism.currentPersistentMax));
  const resolvedRecombinationFile=clean(recombinationFile)||path.join(repoRoot,'company-learning','vibe3-recombination-memory.json');
  const recombinationMemory=readJson(resolvedRecombinationFile,{version:1,recipes:[]});
  const resolvedHistoricalRegistryFile=clean(historicalRegistryFile)||path.join(repoRoot,HISTORICAL_MAINTENANCE_REGISTRY_PATH);
  const historicalRegistry=readJson(resolvedHistoricalRegistryFile,{version:1,assets:[]});
  const resolvedRobloxDistillationFile=clean(robloxDistillationFile)||path.join(repoRoot,'company-learning','vibe3-roblox-distillation-ledger.json');
  const robloxDistillationLedger=readJson(resolvedRobloxDistillationFile,{version:1,records:[]});
  const robloxPlaybooks=readJson(path.join(repoRoot,'company-learning','vibe3-task-playbooks.json'),{});
  const queueBefore=readJson(resolvedQueueFile,{tasks:[]});
  // [오너 웹 자동개발 중지] 무거운 작업 계획보다 먼저 기존 큐의 불필요한 웹 자동개발을 덜어낸다.
  // 원래 queueBefore와 마지막 계획 결과의 차이는 기존 저장 비교기에서 검증·영속화한다.
  const planningQueue=process.env.VIBE2_WEB_AUTO_DEV_DISABLED==='1'
    ?synchronizeOwnerDevelopmentHolds(queueBefore,centralPresentationPolicy(repoRoot)||{})
    :queueBefore;
  const webTesterState=readJson(path.join(path.dirname(path.resolve(resolvedQueueFile)),'tester-debug-tickets.json'),{});
  let result=planVibe2AutonomousTasks({status:readJson(statusFile,{}),catalog:readJson(catalogFile,{}),developmentQueue:{...readJson(developmentQueueFile,{items:[]}),webPlaytestObservations:webTesterState.webPlaytestObservations||[]},queue:planningQueue,repoRoot,maxConcurrentTasks:effectivePlannerMax,queueMaxConcurrentTasks:configuredQueueMax,planningBacklogTarget:Number(runtime.continuous?.planningBacklog?.target||60),planningBacklogMinimum:Number(runtime.continuous?.planningBacklog?.minimum||40),workPackagePolicy:runtime.workPackages||{},recombinationMemory,historicalRegistry,robloxDistillationLedger,robloxPlaybooks,runnerPressure:readJson(resolvedControlFile,{})});
  if(ownerRobloxPatch){
    // 기존 중앙 문서 네 개가 검증되기 전에는 큐도 변경하지 않는다.
    const centralFiles=['platform-release-roadmap.json','company-log-map.json',
      'company-architecture-map.json','security-immune-system.json'];
    const docs=centralFiles.map(name=>readJson(path.join(repoRoot,'company-learning',name),null));
    if(docs.some(doc=>!doc||typeof doc!=='object'||Array.isArray(doc))||
        docs[1].retained?.unknownOrMissingPolicy!=='FAIL_CLOSED'||
        docs[2].constitutionalEnforcement?.mode!=='FAIL_CLOSED'||
        docs[3].defaultTrust!=='DENY_OR_QUARANTINE_UNTIL_VERIFIED')
      throw new Error('ROBLOX_ONEPATCH_CENTRAL_POLICY_UNVERIFIED');
    const owned=enqueueOwnerRobloxOnePatch({queue:result.queue,request:ownerRobloxPatch,
      catalog:readJson(catalogFile,{}),repoRoot,policy:docs[0]});
    result={...result,queue:owned.queue,ownerRobloxPatch:{taskId:owned.taskId,added:owned.added,merged:owned.merged===true,resume:owned.resume||null}};
  }
  // [저장] 원래와 똑같이 모든 작업 필드를 비교하되, 두 대형 JSON 문자열을 한 번에 만들지 않는다.
  const previousTasks=createVibeContinuousQueue(queueBefore).tasks;
  const nextTasks=result.queue?.tasks||[];
  let queueSynchronized=previousTasks.length!==nextTasks.length;
  if(!queueSynchronized){
    for(let index=0;index<previousTasks.length;index++){
      if(JSON.stringify(previousTasks[index])!==JSON.stringify(nextTasks[index])){
        queueSynchronized=true;
        break;
      }
    }
  }
  const directiveRoot=path.join(path.dirname(path.resolve(resolvedQueueFile)),'build-up-directives');
  const directiveWrites=[];
  const directivesById=new Map();
  for(const task of result.queue?.tasks||[]){
    const directive=task?.buildUpDirective;
    if(!directive?.directiveId||!directive?.gameId)continue;
    directivesById.set(directive.directiveId,directive);
  }
  const persistence=selectBuildUpDirectivePersistence([...directivesById.values()]);
  for(const game of persistence){
    const gameRoot=path.join(directiveRoot,game.gameId);
    const currentRoot=path.join(gameRoot,'current');
    const historyRoot=path.join(gameRoot,'history');
    fs.mkdirSync(currentRoot,{recursive:true});
    fs.mkdirSync(historyRoot,{recursive:true});
    const gameDirectives=[...directivesById.values()].filter(directive=>directive.gameId===game.gameId);
    for(const directive of gameDirectives){
      const historyFile=path.join(historyRoot,String(directive.generation).padStart(4,'0')+'-'+directive.directiveId+'.json');
      if(!fs.existsSync(historyFile))writeJson(historyFile,directive);
    }
    for(const row of game.laneWinners){
      const laneFile=path.join(currentRoot,row.lane.toLowerCase().replaceAll('_','-')+'.json');
      writeJson(laneFile,row.directive);
      directiveWrites.push(posix(path.relative(path.dirname(path.resolve(resolvedQueueFile)),laneFile)));
    }
    if(game.compatibilityWinner){
      const currentFile=path.join(gameRoot,'current.json');
      writeJson(currentFile,game.compatibilityWinner);
      directiveWrites.push(posix(path.relative(path.dirname(path.resolve(resolvedQueueFile)),currentFile)));
    }
  }
  if(result.planned||queueSynchronized)writeJson(resolvedQueueFile,result.queue);
  return{...result,queueSynchronized,directiveWrites,machineHandoff,effectivePlannerMax,recombinationContext:{file:posix(resolvedRecombinationFile),recipes:Array.isArray(recombinationMemory?.recipes)?recombinationMemory.recipes.length:0,applied:(result.tasks||[]).filter(task=>(task.evidence||[]).some(value=>clean(value).startsWith('recombination-recipe:'))).length},robloxDistillationContext:{file:posix(resolvedRobloxDistillationFile),records:Array.isArray(robloxDistillationLedger?.records)?robloxDistillationLedger.records.length:0,applied:(result.tasks||[]).filter(task=>(task.evidence||[]).includes('roblox-distilled-context:advisory')).length}};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const args=parseArgs();
  if(args['restore-owner-focus']===true){
    const file=clean(args.queue),catalogFile=clean(args.catalog),root=clean(args.root)||process.cwd();
    if(!file||!catalogFile||!fs.existsSync(file)||!fs.existsSync(catalogFile))
      throw new Error('FOCUSED_LIFECYCLE_RECOVERY_CANONICAL_INPUT_REQUIRED');
    const input=readJson(file,null),catalog=readJson(catalogFile,null);
    if(!input||!catalog||!Array.isArray(input.tasks)||!Array.isArray(catalog.games))
      throw new Error('FOCUSED_LIFECYCLE_RECOVERY_INVALID_INPUT');
    const recovered=restoreApprovedOwnerFocusedCancelledTasks({queue:input,catalog,repoRoot:root});
    if(recovered.restored)writeJson(file,recovered.queue);
    console.log('VIBE2_OWNER_FOCUS_LIFECYCLE_RESTORED='+recovered.restored);
    console.log('VIBE2_OWNER_FOCUS_RESTORED_IDS='+recovered.taskIds.join(','));
  }else{
  const onePatchKeys=['VIBE2_ROBLOX_ONEPATCH_GAME','VIBE2_ROBLOX_ONEPATCH_FILE','VIBE2_ROBLOX_ONEPATCH_GOAL'];
  const onePatchInput=onePatchKeys.map(key=>clean(process.env[key]));
  if(onePatchInput[0]&&onePatchInput[2]&&!onePatchInput[1])onePatchInput[1]='*';
  const onePatchRequested=onePatchInput.some(Boolean);
  if(onePatchRequested&&(onePatchInput.some(value=>!value)||
      process.env.GITHUB_EVENT_NAME!=='workflow_dispatch'||
      process.env.GITHUB_ACTOR!=='hans1177'||
      process.env.GITHUB_REPOSITORY!=='hans1177/jaewoon-games'||
      process.env.GITHUB_REF!=='refs/heads/main'))
    throw new Error('ROBLOX_ONEPATCH_OWNER_MAIN_DISPATCH_REQUIRED');
  const result=runVibe2AutoPlanner({ownerRobloxPatch:onePatchRequested?
    {gameId:onePatchInput[0],file:onePatchInput[1],goal:onePatchInput[2],
      requestId:clean(process.env.GITHUB_RUN_ID)}:null,statusFile:clean(args.status)||'.vibe2/main-company-status.json',catalogFile:clean(args.catalog)||'.vibe2/main-game-catalog.json',developmentQueueFile:clean(args['development-queue']),queueFile:clean(args.queue),runtimeFile:clean(args.runtime)||'vibe2-runtime.json',controlFile:clean(args.control),experienceFile:clean(args.experience),recombinationFile:clean(args.recombination),historicalRegistryFile:clean(args['historical-registry']),robloxDistillationFile:clean(args['roblox-distillation']),repoRoot:clean(args.root)||process.cwd(),maxConcurrentTasks:clean(args.max)||process.env.VIBE2_MAX_CONCURRENT_GAME_TASKS||DEFAULT_MAX_CONCURRENT_TASKS});
  if(result.ownerRobloxPatch){
    console.log('ROBLOX_ONEPATCH_CANONICAL_QUEUE='+result.ownerRobloxPatch.taskId+':'+(result.ownerRobloxPatch.added?'QUEUED':result.ownerRobloxPatch.merged?'MERGED':'ALREADY_QUEUED'));
    console.log('ROBLOX_ONEPATCH_BUILD_UP_RESUME='+String(result.ownerRobloxPatch.resume||'NONE'));
    console.log('ROBLOX_ONEPATCH_QA_REUSE=EXACT_CONTENT_HASH_ONLY');
    console.log('ROBLOX_ONEPATCH_PUBLISH=EXACT_F9_ARTIFACT_AFTER_PASS');
  }
  console.log(`VIBE2_MACHINE_HANDOFF=${result.machineHandoff?.used?'USED':'NOT_USED'}`);
  console.log(`VIBE2_MACHINE_STATE=${result.machineHandoff?.consistency?.ok?'CONSISTENT':'INCONSISTENT'}`);
  console.log(`VIBE2_PLANNER_PERSISTENT_MAX=${result.machineHandoff?.currentPersistentMax||0}`);
  console.log(`VIBE2_PLANNER_EFFECTIVE_MAX=${result.effectivePlannerMax||0}`);
  console.log(`VIBE2_PLANNING_BACKLOG_TARGET=${result.planningBacklog?.target||0}`);
  console.log(`VIBE2_PLANNING_BACKLOG_CURRENT=${result.planningBacklog?.current||0}`);
  console.log(`VIBE2_PLANNING_BACKLOG_AFTER=${result.planningBacklog?.after??result.planningBacklog?.current??0}`);
  console.log(`VIBE2_PLANNING_BACKLOG_RELEASE_WAIT_EXCLUDED=${result.planningBacklog?.releaseWaitExcluded||0}`);
  // Report exact owner-focus work that remains unscheduled; never fabricate QA success.
  const focusMissing=result.planningBacklog?.focusedMissingLanes||[];
  const focusDeferred=(result.deferredSmallPackages||[]).filter(row=>
    focusMissing.some(lane=>lane.startsWith(clean(row.gameId)+'|')));
  console.log(`VIBE2_FOCUS_MISSING_LANES=${focusMissing.join(',')||'NONE'}`);
  console.log(`VIBE2_FOCUS_SEED_CAPACITY=${result.planningBacklog?.focusedSeedCapacity||0}`);
  console.log(`VIBE2_FOCUS_MINIMUM_WORKLOAD_DEFERRED=${focusDeferred.length}`);
  for(const row of focusDeferred.slice(0,3)){
    console.log(`VIBE2_FOCUS_DEFERRED=${row.gameId}|${row.reason}|${(row.taskIds||[]).join(',')}`);
  }
  console.log(`VIBE2_AUTO_PLAN=${result.planned?'YES':'NO'}`);
  console.log(`VIBE2_DEVELOPMENT_QUEUE_SOURCE=${clean(args['development-queue'])||'NONE'}`);
  console.log(`VIBE2_AUTO_PLAN_QUEUE_SYNC=${result.queueSynchronized?'YES':'NO'}`);
  console.log(`VIBE2_BUILD_UP_DIRECTIVES_WRITTEN=${Array.isArray(result.directiveWrites)?result.directiveWrites.length:0}`);
  console.log(`VIBE2_BUILD_UP_BACKFILL_COUNT=${Number(result.buildUpDirectiveBackfillCount||0)}`);
  console.log(`VIBE2_HOLISTIC_GENERIC_POLISH_DEFERRED=${Number(result.holisticPriorityDeferralCount||0)}`);
  console.log(`VIBE2_AUTO_PLAN_REASON=${result.reason}`);
  console.log(`VIBE2_AUTO_PLAN_COUNT=${result.count||0}`);
  console.log(`VIBE2_AUTO_PLAN_PROJECT=${result.projectId||'NONE'}`);
  console.log(`VIBE2_AUTO_PLAN_RELEASE_STATE=${result.projectReleaseState||'NONE'}`);
  console.log(`VIBE2_AUTO_PLAN_ENGINE=${result.projectEngine||'NONE'}`);
  console.log(`VIBE2_AUTO_PLAN_PRIORITY=${result.projectPriorityPolicy||'NONE'}`);
  console.log(`VIBE2_AUTO_PLAN_TASK=${result.task?.id||'NONE'}`);
  console.log(`VIBE2_AUTO_PLAN_TASKS=${(result.tasks||[]).map(t=>t.id).join(',')||'NONE'}`);
  console.log(`VIBE2_WORLD_LOBBY_QUEUED=${(result.queue?.tasks||[]).filter(t=>t.status==='queued'&&!t.ownerDevelopmentHold&&(t.evidence||[]).includes('world-lobby-first:v1')).length}`);
  console.log(`VIBE2_RUNTIME_NEURAL_EVENT_COUNT=${result.runtimeNeuralEvents?.length||0}`);
  console.log(`VIBE2_RUNTIME_NEURAL_MUTATION_COUNT=${(result.runtimeNeuralMutations||[]).filter(row=>row?.mutated===true).length}`);
  for(const mutation of result.runtimeNeuralMutations||[]){
    console.log(`VIBE2_RUNTIME_NEURAL_MUTATION=${encodeURIComponent(JSON.stringify(mutation))}`);
  }
  for(const compiled of result.runtimeNeuralEvents||[]){
    const event=compiled?.event||{},route=compiled?.route||{};
    const live={
      version:1,
      eventId:clean(event.id)||null,
      eventType:clean(event.type)||null,
      gameId:clean(event.gameId)||null,
      platform:clean(event.platform).toUpperCase()||null,
      outcome:clean(event.outcome).toUpperCase()||null,
      stage:clean(event.stage).toUpperCase()||null,
      platformMatchesProject:compiled?.platformMatchesProject!==false,
      rootCauseVerified:compiled?.rootCauseVerified===true,
      authorityMode:clean(route.authorityMode)||null,
      actionKind:clean(route?.proposedAction?.kind)||'OBSERVE_ONLY',
      fireAllowed:route.fireAllowed===true
    };
    console.log(`VIBE2_RUNTIME_NEURAL_EVENT=${encodeURIComponent(JSON.stringify(live))}`);
  }
  console.log(`VIBE2_RECOMBINATION_APPLIED=${(result.tasks||[]).filter(t=>(t.evidence||[]).some(e=>String(e).startsWith('recombination-recipe:'))).length}`);
  console.log(`VIBE2_AUTO_PLAN_BLOCKED_TIER1=${(result.blockedTier1GameIds||[]).join(',')||'NONE'}`);
  console.log(`VIBE2_WORK_PACKAGE_COUNT=${result.packages?.length||0}`);
  console.log(`VIBE2_WORK_PACKAGE_UNITS=${result.workloadTelemetry?.plannedWorkUnits||0}`);
  console.log(`VIBE2_WORK_PACKAGE_FEATURES=${result.workloadTelemetry?.plannedFeaturePackageCount||0}`);
  console.log(`VIBE2_WORK_PACKAGE_IMPROVEMENTS=${result.workloadTelemetry?.plannedRelatedImprovementCount||0}`);
  console.log(`VIBE2_WORK_PACKAGE_CYCLE_TARGET=${result.cycleTarget?.met?'MET':'NOT_MET'}`);
  console.log(`VIBE2_WORK_PACKAGE_MICRO_RATE=${result.workloadTelemetry?.historicalMicroTaskRatePct||0}`);
  console.log(`VIBE2_WORK_PACKAGE_REWORK_RATE=${result.workloadTelemetry?.historicalReworkRatePct||0}`);
  console.log(`VIBE2_WORK_PACKAGE_QA_DUPLICATE_RATE=${result.workloadTelemetry?.historicalQaDuplicateRatePct||0}`);
  console.log(`VIBE2_WORK_PACKAGE_LOW_EFFICIENCY_STREAK=${result.workloadTelemetry?.lowEfficiencyStreak||0}`);
  console.log(`VIBE3_RECOMBINATION_RECIPES_AVAILABLE=${result.recombinationContext?.recipes||0}`);
  console.log(`VIBE3_RECOMBINATION_TASKS_APPLIED=${result.recombinationContext?.applied||0}`);
  console.log(`VIBE3_ROBLOX_DISTILLATION_RECORDS_AVAILABLE=${result.robloxDistillationContext?.records||0}`);
  console.log(`VIBE3_ROBLOX_DISTILLATION_TASKS_APPLIED=${result.robloxDistillationContext?.applied||0}`);
}
}
